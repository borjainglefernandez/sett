import Foundation
import SwiftData
import SwiftUI
import SettCore

// MARK: - Service root (injected via .environment)

@MainActor
@Observable
public final class AppServices {
    public let container: ModelContainer
    public let session: WorkoutSessionStore
    public let progression: ProgressionStore
    public let settings: UserSettingsStore

    public init(container: ModelContainer) {
        self.container = container
        let settings = UserSettingsStore()
        let progression = ProgressionStore(settings: settings)
        self.settings = settings
        self.progression = progression
        self.session = WorkoutSessionStore(container: container, settings: settings, progression: progression)
        // Runs synchronously at boot, BEFORE the seed/recompute task in SettApp,
        // so legacy rows are re-bucketed before anything reads or seeds them.
        Self.runLegsSplitMigrationIfNeeded(context: container.mainContext)
    }
}

// MARK: - One-time legs-split migration

extension AppServices {
    /// One-time store pass for the legs split: legacy `.legs` rows are re-bucketed
    /// into glutes / hamstrings / quadriceps / calves by exercise NAME, so the
    /// Progress charts split HISTORY retroactively — not just new logs. PL cannot
    /// move: the Strength Score's lower-body bucket spans `.legs` plus all four
    /// split groups (see `ProgressionEngine.strengthBuckets`), so a re-tagged set
    /// scores exactly as before.
    static func runLegsSplitMigrationIfNeeded(context: ModelContext) {
        let defaults = UserDefaults.standard
        let flag = "sett.migration.legsSplit"
        guard !defaults.bool(forKey: flag) else { return }
        let legacy = Muscle.legs.rawValue
        let now = Date.now
        do {
            // (a) Catalog rows — remap by their live name.
            let exercises = try context.fetch(FetchDescriptor<Exercise>(
                predicate: #Predicate { $0.muscleRaw == legacy }))
            for exercise in exercises {
                exercise.muscleRaw = LegsMigration.remap(exerciseName: exercise.name).rawValue
                exercise.updatedAt = now
                exercise.needsPush = true
            }
            // (b) Denormalized history — remap by the name snapshot the row froze,
            // so a later catalog rename can never mis-bucket an old session.
            let history = try context.fetch(FetchDescriptor<WorkoutExercise>(
                predicate: #Predicate { $0.muscleRaw == legacy }))
            for entry in history {
                entry.muscleRaw = LegsMigration.remap(exerciseName: entry.exerciseNameSnapshot).rawValue
                entry.updatedAt = now
                entry.needsPush = true
            }
            // (c) Routine templates carry the same denormalized muscleRaw — remap
            // them too, or their chips would read "Legs (legacy)" forever.
            let plans = try context.fetch(FetchDescriptor<RoutineExercise>(
                predicate: #Predicate { $0.muscleRaw == legacy }))
            for plan in plans {
                plan.muscleRaw = LegsMigration.remap(exerciseName: plan.exerciseNameSnapshot).rawValue
                plan.updatedAt = now
                plan.needsPush = true
            }
            try context.save()
            // Stamp only after a clean save — a failed pass retries next boot.
            defaults.set(true, forKey: flag)
        } catch {
            // Nothing was saved; the store is untouched and the next boot retries.
        }
    }

    /// Backfill the SECONDARY muscle onto denormalized history/template snapshots
    /// that froze before the field existed, resolving each from the catalog by
    /// `exerciseID`. MUST run AFTER `SeedLoader.seedExercises` (which backfills the
    /// catalog's own secondary), so a set logged long ago earns its secondary-muscle
    /// weekly-volume credit too. Idempotent + one-shot via a UserDefaults flag.
    static func runSecondaryMuscleBackfillIfNeeded(context: ModelContext) {
        let defaults = UserDefaults.standard
        let flag = "sett.migration.secondaryMuscle"
        guard !defaults.bool(forKey: flag) else { return }
        let now = Date.now
        do {
            let catalog = try context.fetch(FetchDescriptor<Exercise>())
            let secondaryByID = Dictionary(catalog.map { ($0.id, $0.secondaryMuscleRaw) },
                                           uniquingKeysWith: { first, _ in first })
            let history = try context.fetch(FetchDescriptor<WorkoutExercise>())
            for entry in history where entry.secondaryMuscleRaw == nil {
                if let secondary = secondaryByID[entry.exerciseID], let secondary {
                    entry.secondaryMuscleRaw = secondary
                    entry.updatedAt = now
                    entry.needsPush = true
                }
            }
            let plans = try context.fetch(FetchDescriptor<RoutineExercise>())
            for plan in plans where plan.secondaryMuscleRaw == nil {
                if let secondary = secondaryByID[plan.exerciseID], let secondary {
                    plan.secondaryMuscleRaw = secondary
                    plan.updatedAt = now
                    plan.needsPush = true
                }
            }
            try context.save()
            defaults.set(true, forKey: flag)
        } catch {
            // Nothing saved; the next boot retries.
        }
    }
}

// MARK: - User settings (local-only prefs)

@MainActor
@Observable
public final class UserSettingsStore {
    private static let trackedMusclesKey = "sett.volume.trackedMuscles"
    private static let untrackedSinceKey = "sett.volume.untrackedSince"

    /// The user-owned list of muscle groups that shapes volume tracking and
    /// completeness badges. Mutations go through `setMuscle(_:tracked:)` so the
    /// six-group + push/pull/lower guard cannot be bypassed by UI callers.
    public private(set) var trackedMuscleGroups: Set<Muscle>
    /// When each currently-untracked group was removed. Badge evaluation uses this
    /// to enforce the four-week stability gate before narrowing coverage.
    public private(set) var muscleUntrackedSince: [Muscle: Date]

    public var unit: WeightUnit {
        didSet { UserDefaults.standard.set(unit.rawValue, forKey: "sett.unit") }
    }
    public var incrementGrams: Int {
        didSet { UserDefaults.standard.set(incrementGrams, forKey: "sett.incrementGrams") }
    }
    public var defaultRestSeconds: Int {
        didSet { UserDefaults.standard.set(defaultRestSeconds, forKey: "sett.defaultRest") }
    }
    public var hasOnboarded: Bool {
        didSet { UserDefaults.standard.set(hasOnboarded, forKey: "sett.hasOnboarded") }
    }
    /// The selected Time Chamber backdrop (`ChamberBackground.rawValue`).
    public var chamberBackground: String {
        didSet { UserDefaults.standard.set(chamberBackground, forKey: "sett.chamberBackground") }
    }
    /// The current training phase (`TrainingPhase.rawValue`) — the scoring lens
    /// stamped onto each new workout.
    public var trainingPhase: String {
        didSet { UserDefaults.standard.set(trainingPhase, forKey: "sett.trainingPhase") }
    }
    /// Whether the user has picked a phase yet (drives the first-launch prompt).
    public var hasChosenPhase: Bool {
        didSet { UserDefaults.standard.set(hasChosenPhase, forKey: "sett.hasChosenPhase") }
    }
    /// Which surface a workout opens on: the full-screen Scanner (false, default) or
    /// the Overview list (true).
    public var startsInList: Bool {
        didSet { UserDefaults.standard.set(startsInList, forKey: "sett.startsInList") }
    }
    /// How routines are scheduled: `.weekday` (fixed days) or `.rotation` (an ordered
    /// split that advances one step per completed workout, day-agnostic).
    public var scheduleMode: ScheduleMode {
        didSet { UserDefaults.standard.set(scheduleMode.rawValue, forKey: "sett.scheduleMode") }
    }
    /// The rotation pointer — LEGACY positional index, kept only to migrate old installs.
    public var rotationIndex: Int {
        didSet { UserDefaults.standard.set(rotationIndex, forKey: "sett.rotationIndex") }
    }
    /// The next-up routine in rotation mode, by id. Identity-based so reordering or
    /// deleting routines never drifts the cursor to the wrong plan (nil ⇒ start of order).
    public var rotationRoutineID: String? {
        didSet { UserDefaults.standard.set(rotationRoutineID, forKey: "sett.rotationRoutineID") }
    }

    /// Resolved current phase (defaults to maintaining).
    public var phase: TrainingPhase {
        TrainingPhase(rawValue: trainingPhase) ?? .maintaining
    }

    public init() {
        let defaults = UserDefaults.standard
        let storedMuscles = defaults.stringArray(forKey: Self.trackedMusclesKey)?
            .compactMap(Muscle.init(rawValue:)) ?? []
        let proposed = Set(storedMuscles).intersection(Muscle.volumeGroups)
        let resolvedTracked = Self.trackingValidationMessage(for: proposed) == nil
            ? proposed
            : Set(Muscle.volumeGroups)
        self.trackedMuscleGroups = resolvedTracked
        let storedDates = defaults.dictionary(forKey: Self.untrackedSinceKey) as? [String: Double] ?? [:]
        self.muscleUntrackedSince = Dictionary(uniqueKeysWithValues: storedDates.compactMap { raw, seconds in
            guard let muscle = Muscle(rawValue: raw), Muscle.volumeGroups.contains(muscle),
                  !resolvedTracked.contains(muscle) else { return nil }
            return (muscle, Date(timeIntervalSince1970: seconds))
        })
        let unit = WeightUnit(rawValue: defaults.string(forKey: "sett.unit") ?? "") ?? .lb
        self.unit = unit
        let increment = defaults.integer(forKey: "sett.incrementGrams")
        self.incrementGrams = increment > 0 ? increment : unit.defaultIncrementGrams
        let rest = defaults.integer(forKey: "sett.defaultRest")
        self.defaultRestSeconds = rest > 0 ? rest : 90
        self.hasOnboarded = defaults.bool(forKey: "sett.hasOnboarded")
        self.chamberBackground = defaults.string(forKey: "sett.chamberBackground") ?? "nebula"
        self.trainingPhase = defaults.string(forKey: "sett.trainingPhase") ?? TrainingPhase.maintaining.rawValue
        self.hasChosenPhase = defaults.bool(forKey: "sett.hasChosenPhase")
        self.startsInList = defaults.bool(forKey: "sett.startsInList")
        self.scheduleMode = ScheduleMode(rawValue: defaults.string(forKey: "sett.scheduleMode") ?? "") ?? .weekday
        self.rotationIndex = defaults.integer(forKey: "sett.rotationIndex")
        self.rotationRoutineID = defaults.string(forKey: "sett.rotationRoutineID")
    }

    /// Add or remove one of the ten evidence-backed volume groups. Returns a short
    /// explanation when a removal would violate the catalog's honesty floor.
    @discardableResult
    public func setMuscle(_ muscle: Muscle, tracked: Bool, at date: Date = .now) -> String? {
        guard Muscle.volumeGroups.contains(muscle) else { return "Only volume landmark groups can be tracked." }
        var next = trackedMuscleGroups
        if tracked { next.insert(muscle) } else { next.remove(muscle) }
        if let message = Self.trackingValidationMessage(for: next) { return message }

        trackedMuscleGroups = next
        if tracked {
            muscleUntrackedSince.removeValue(forKey: muscle)
        } else if muscleUntrackedSince[muscle] == nil {
            muscleUntrackedSince[muscle] = date
        }
        persistMuscleTracking()
        return nil
    }

    public func canStopTracking(_ muscle: Muscle) -> Bool {
        var next = trackedMuscleGroups
        next.remove(muscle)
        return Self.trackingValidationMessage(for: next) == nil
    }

    /// The catalog floor: at least six groups, including one push, one pull and one
    /// lower-body group. Core is intentionally neutral and can be kept or removed.
    public static func trackingValidationMessage(for groups: Set<Muscle>) -> String? {
        guard groups.count >= 6 else { return "Keep at least six muscle groups." }
        let push: Set<Muscle> = [.chest, .shoulders, .triceps]
        let pull: Set<Muscle> = [.back, .biceps]
        let lower = Muscle.lowerBody.intersection(Muscle.volumeGroups)
        guard !groups.isDisjoint(with: push) else { return "Keep at least one push group." }
        guard !groups.isDisjoint(with: pull) else { return "Keep at least one pull group." }
        guard !groups.isDisjoint(with: lower) else { return "Keep at least one lower-body group." }
        return nil
    }

    private func persistMuscleTracking() {
        let ordered = Muscle.volumeGroups.filter(trackedMuscleGroups.contains).map(\.rawValue)
        UserDefaults.standard.set(ordered, forKey: Self.trackedMusclesKey)
        let dates = Dictionary(uniqueKeysWithValues: muscleUntrackedSince.map {
            ($0.key.rawValue, $0.value.timeIntervalSince1970)
        })
        UserDefaults.standard.set(dates, forKey: Self.untrackedSinceKey)
    }

    public func displayWeight(_ grams: Int) -> String {
        WeightFormat.compactWithUnit(grams: grams, unit: unit)
    }
}

// MARK: - Routine scheduling

public enum ScheduleMode: String, CaseIterable, Identifiable, Sendable {
    case weekday   // fixed days of the week (daysOfWeekMask)
    case rotation  // an ordered split that advances one step per completed workout
    public var id: String { rawValue }
    public var title: String { self == .weekday ? "Weekday" : "Rotation" }
}

/// Resolves "the routine you'd start now" for both schedule modes, so Home, the
/// directive panel, and the rotation advance can't disagree. `routines` should be the
/// active set; ordering is by `orderIndex`.
public enum Scheduling {
    public static func orderedActive(_ routines: [Routine]) -> [Routine] {
        routines.filter { $0.deletedAt == nil && !$0.isArchived }
            .sorted { $0.orderIndex < $1.orderIndex }
    }

    @MainActor
    public static func nextRoutine(_ routines: [Routine], settings: UserSettingsStore) -> Routine? {
        let active = orderedActive(routines)
        guard !active.isEmpty else { return nil }
        switch settings.scheduleMode {
        case .rotation:
            // Identity-based: return the routine the cursor names. If it was never set
            // or its routine was deleted, fall back to the migrated positional index,
            // then the start of the order — never a wrong-but-present routine.
            if let id = settings.rotationRoutineID,
               let match = active.first(where: { $0.id.uuidString == id }) {
                return match
            }
            let i = ((settings.rotationIndex % active.count) + active.count) % active.count
            return active[i]
        case .weekday:
            let weekday = Calendar.current.component(.weekday, from: .now) // 1=Sun … 7=Sat
            let mondayIndex = (weekday + 5) % 7                            // 0=Mon … 6=Sun
            return active.first { ($0.daysOfWeekMask >> mondayIndex) & 1 == 1 }
        }
    }

    /// Planned hard sets still COMING this ISO week, per muscle — the projection the
    /// Progress volume card ghosts past each logged bar so the week reads as "here's
    /// where the plan lands you". Weekday mode only: for every active routine whose
    /// `daysOfWeekMask` fires on a day from TODAY through Sunday (Monday-index
    /// `(weekday+5)%7`, today included), sum `plannedSetCount` grouped by the routine
    /// exercise's muscle. A routine scheduled on two remaining days counts twice.
    /// Rotation mode has no fixed weekday map, so it returns `[:]` for now.
    @MainActor
    public static func plannedRemainingSetsByMuscle(_ routines: [Routine], settings: UserSettingsStore,
                                                    asOf: Date, calendar: Calendar) -> [Muscle: Int] {
        guard settings.scheduleMode == .weekday else { return [:] }   // TODO rotation projection
        let active = orderedActive(routines)
        let weekday = calendar.component(.weekday, from: asOf)   // 1=Sun … 7=Sat
        let todayIndex = (weekday + 5) % 7                       // 0=Mon … 6=Sun
        var projected: [Muscle: Int] = [:]
        for dayIndex in todayIndex...6 {
            for routine in active where (routine.daysOfWeekMask >> dayIndex) & 1 == 1 {
                for re in routine.orderedExercises {
                    let muscle = Muscle(rawValue: re.muscleRaw) ?? .other
                    projected[muscle, default: 0] += re.plannedSetCount
                }
            }
        }
        return projected
    }
}

// MARK: - Summary payload handed from session end to the Power Scan sheet

public struct WorkoutSummaryData: Identifiable, Sendable {
    public let id: UUID                 // workout id
    public let title: String
    public let durationSeconds: Int
    public let powerLevelBefore: Int
    public let powerLevelAfter: Int
    /// Active character's `TransformationTier.rawValue` before/after this workout's
    /// recompute — the summary's ceiling-break stage fires when `tierAfter > tierBefore`.
    public let tierBefore: Int
    public let tierAfter: Int
    public let netReps: Int
    public let netVolumeGrams: Int
    public let netIsNew: Bool
    public let newBadgeKeys: [String]
    /// XP gained by this workout, per character — only characters with a positive delta.
    public let xpEarned: [CharacterKey: Int]
    public let commentary: String
    public let commentarySource: InsightSource
    /// "Off the record" — the summary swaps the Net Progress card for a quiet
    /// OFF THE RECORD system message; PL/XP/badge stages are unchanged.
    public let isCasual: Bool
    /// The realm this workout ran in (ChamberBackground.rawValue); nil ⇒ default.
    public let domainRaw: String?
    /// PL receipt inputs — ALL THREE levers, before/after, so the summary can show
    /// WHERE the delta came from instead of a bare number.
    public let strengthScoreBefore: Int
    public let strengthScoreAfter: Int
    public let weeklyVolumeLbBefore: Int
    public let weeklyVolumeLbAfter: Int
    /// The streak lever (consistency multiplier ×N) before/after — the third
    /// advertised lever, previously missing from the receipt.
    public let consistencyBefore: Double
    public let consistencyAfter: Double
    /// False when the workout missed the qualifying bar (min effective sets /
    /// min duration) — the receipt then explains the +0 instead of staying silent.
    public let didQualify: Bool
    /// The rested surge was armed for this workout — its volume counts extra in
    /// the scanner window; receipted as a SURGE line.
    public let surgeActive: Bool
    /// Goals whose completion flipped true during this workout's recompute.
    public let completedGoalTitles: [String]
    /// The phase this workout was scored under — the receipt reads net drops
    /// through it (a retained-but-negative cut is neutral, not alarm-red).
    public let phase: TrainingPhase

    public init(id: UUID, title: String, durationSeconds: Int,
                powerLevelBefore: Int, powerLevelAfter: Int,
                tierBefore: Int, tierAfter: Int,
                netReps: Int, netVolumeGrams: Int, netIsNew: Bool,
                newBadgeKeys: [String], xpEarned: [CharacterKey: Int],
                commentary: String, commentarySource: InsightSource,
                isCasual: Bool = false, domainRaw: String? = nil,
                strengthScoreBefore: Int = 0, strengthScoreAfter: Int = 0,
                weeklyVolumeLbBefore: Int = 0, weeklyVolumeLbAfter: Int = 0,
                consistencyBefore: Double = 1.0, consistencyAfter: Double = 1.0,
                didQualify: Bool = true, surgeActive: Bool = false,
                completedGoalTitles: [String] = [],
                phase: TrainingPhase = .maintaining) {
        self.id = id
        self.title = title
        self.durationSeconds = durationSeconds
        self.powerLevelBefore = powerLevelBefore
        self.powerLevelAfter = powerLevelAfter
        self.tierBefore = tierBefore
        self.tierAfter = tierAfter
        self.netReps = netReps
        self.netVolumeGrams = netVolumeGrams
        self.netIsNew = netIsNew
        self.newBadgeKeys = newBadgeKeys
        self.xpEarned = xpEarned
        self.commentary = commentary
        self.commentarySource = commentarySource
        self.isCasual = isCasual
        self.domainRaw = domainRaw
        self.strengthScoreBefore = strengthScoreBefore
        self.strengthScoreAfter = strengthScoreAfter
        self.weeklyVolumeLbBefore = weeklyVolumeLbBefore
        self.weeklyVolumeLbAfter = weeklyVolumeLbAfter
        self.consistencyBefore = consistencyBefore
        self.consistencyAfter = consistencyAfter
        self.didQualify = didQualify
        self.surgeActive = surgeActive
        self.completedGoalTitles = completedGoalTitles
        self.phase = phase
    }
}
