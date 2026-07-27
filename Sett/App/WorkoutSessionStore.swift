import Foundation
import SwiftData
import SwiftUI
import SettCore
@preconcurrency import ActivityKit

/// Owns the active workout lifecycle: start, log, rest timer, finish → Power Scan summary.
/// Presented app-wide as a fullScreenCover so it survives tab switches.
@MainActor
@Observable
public final class WorkoutSessionStore {
    public private(set) var activeWorkout: Workout?
    public var isPresentingWorkout: Bool = false
    public var completedSummary: WorkoutSummaryData?
    /// A SwiftData write on the session path failed — drives a diegetic "write fault"
    /// banner so a lost set is visible, not silent. Cleared by the next good save.
    public private(set) var saveFault = false
    /// The most recent log's readback payload, staged at LOG time for the REST
    /// overlay (or the zero-rest in-place overlay) to render. Internal — its type
    /// lives in the app module, not SettCore.
    private(set) var lastReadback: LoggedReadback?
    /// Monotonic trigger kept separate from payload equality: logging the exact same
    /// numbers twice must still replay the overview's readback presentation.
    private(set) var readbackSequence = 0

    // Rest timer (tenet 1: rest runs itself)
    public private(set) var restEndsAt: Date?
    public private(set) var restTotalSeconds: Int = 0
    public var isResting: Bool { restEndsAt.map { $0 > .now } ?? false }
    /// Advances only when a countdown expires naturally. Manual skip keeps this
    /// unchanged, letting the player distinguish "time is up, advance the queue"
    /// from "the caller already handled where to go next."
    public private(set) var restCompletionSequence = 0
    /// The label carried into the rest-complete notification, kept so a ±time
    /// adjustment can reschedule the alert without the caller re-supplying it.
    public private(set) var restNextUp: String?
    /// The live rest countdown on the Dynamic Island + lock screen (stage 2).
    private var restActivity: Activity<RestActivityAttributes>?

    /// The wall-clock deadline is durable state; this task is only the inexpensive
    /// in-process wake-up that clears an expired rest even when no TimelineView is
    /// currently mounted (for example while the set list covers the scanner).
    @ObservationIgnored private var restExpiryTask: Task<Void, Never>?

    /// One history fetch feeds every ghost, comparison, readback, and prior-best
    /// lookup for the lifetime of the active session. The old path fetched and walked
    /// every workout independently for each slot (often three times while opening a
    /// single set), all on the main actor.
    private struct HistoricalExerciseReference {
        let workoutID: UUID
        let startedAt: Date
        let gymID: UUID?
        let workoutExercise: WorkoutExercise
        let isSupersetted: Bool
        let bestE1RMGrams: Int
    }

    private struct HistoryReferenceIndex {
        var byExerciseID: [UUID: [HistoricalExerciseReference]]
        var gymByWorkoutID: [UUID: UUID]
    }

    @ObservationIgnored private var historyReferenceIndex: HistoryReferenceIndex?

    private let container: ModelContainer
    private let settings: UserSettingsStore
    private let progression: ProgressionStore

    private var context: ModelContext { container.mainContext }

    public init(container: ModelContainer, settings: UserSettingsStore, progression: ProgressionStore) {
        self.container = container
        self.settings = settings
        self.progression = progression
        resumeOngoingWorkoutIfAny()
    }

    // MARK: Lifecycle

    private func resumeOngoingWorkoutIfAny() {
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        // A NORMAL launch (no SETT_DEBUG_* env at all) sweeps any workouts a
        // previous harness run fabricated — before the ongoing fetch below, so a
        // live demo session is tombstoned rather than resumed as a real one.
        if !env.keys.contains(where: { $0.hasPrefix("SETT_DEBUG_") }) {
            purgeDebugDemoWorkouts()
        }
        // Screenshot harness: a resurrected demo workout's fullScreenCover was
        // occluding every SETT_DEBUG_SURFACE / SETT_DEBUG_TAB capture.
        if !(env["SETT_DEBUG_SURFACE"] ?? "").isEmpty || !(env["SETT_DEBUG_TAB"] ?? "").isEmpty {
            return
        }
        #endif
        let descriptor = FetchDescriptor<Workout>(predicate: #Predicate { $0.endedAt == nil && $0.deletedAt == nil })
        guard let ongoing = (try? context.fetch(descriptor))?.first else { return }
        // Abandoned? A workout with no activity for 6h+ was almost certainly left when
        // the app was killed mid-session. Seal it at its last logged set (or discard if
        // empty) instead of resuming a multi-day "session" that records a 72h duration.
        let lastActivity = ongoing.orderedExercises.flatMap { $0.orderedSets }.map(\.completedAt).max()
        let anchor = lastActivity ?? ongoing.startedAt
        if Date.now.timeIntervalSince(anchor) > 6 * 3600 {
            if lastActivity == nil {
                ongoing.deletedAt = .now          // empty + abandoned → discard
            } else {
                ongoing.endedAt = anchor          // seal at the last real activity
            }
            ongoing.updatedAt = .now
            ongoing.needsPush = true
            persist()
            return
        }
        activeWorkout = ongoing
        isPresentingWorkout = true
        // The phase may have changed since this workout began (or since a previous
        // launch) — an in-progress session always scores through the CURRENT lens.
        syncActiveWorkoutPhase()
    }

    /// The lifter's most recent logged bodyweight, in grams — snapshotted onto each new
    /// workout so bodyweight lifts (pull-ups/dips) score against real mass rather than
    /// the 80 kg default. nil when they've never logged one (LoadMath then falls back).
    private func latestBodyweightGrams() -> Int? {
        var descriptor = FetchDescriptor<BodyweightEntry>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.loggedAt, order: .reverse)])
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first?.weightGrams
    }

    /// Resolve availability from the durable badge ledger instead of relying only on
    /// ProgressionStore's launch-time cache. A workout can be started before the async
    /// boot recompute finishes, and that race must never silently replace an awakened
    /// planned patron with Vego.
    private func unlockedPatronsFromLedger() -> Set<CharacterKey> {
        let awards = (try? context.fetch(FetchDescriptor<BadgeAward>())) ?? []
        let liveKeys = awards.lazy.filter { $0.deletedAt == nil }.map(\.badgeKey)
        return PatronUnlocks.unlockedPatrons(badgeKeys: liveKeys)
    }

    /// A routine's explicit plan wins; legacy routines (nil) inherit the global Power
    /// selection at start. Either way the result is snapshotted onto the Workout, so a
    /// later global change cannot mutate a session already under way.
    private func resolvedPatron(preferred: CharacterKey? = nil,
                                for routine: Routine? = nil) -> CharacterKey {
        let unlocked = unlockedPatronsFromLedger()
        if let preferred, unlocked.contains(preferred) {
            return preferred
        }
        if let planned = routine?.plannedPatron, unlocked.contains(planned) {
            return planned
        }
        let selected = context.saiyanState().characterKey
        return unlocked.contains(selected) ? selected : .vego
    }

    /// Resolve the rested surge at the moment a workout starts. Launch previously
    /// raced ProgressionStore's asynchronous boot recompute, and the snapshot's
    /// eligibility intentionally looks only at the prior trained day — so it stayed
    /// true for a second workout on the same day. Ensure a launch-time snapshot exists,
    /// then explicitly disarm once today already contains a qualifying session.
    private func shouldArmRestedSurge(now: Date = .now) -> Bool {
        // This is synchronous only when history is dirty or no snapshot exists; a
        // clean start is a no-op. It closes both the boot race and an immediate
        // start-after-delete/correction race.
        progression.recomputeIfNeeded(context: context)
        guard let snapshot = progression.snapshot, snapshot.restedBonusActive else {
            return false
        }
        let calendar = canonicalProgressionCalendar
        let todayKey = calendar.dateKey(for: now)
        return !snapshot.qualifyingDayStarts.contains {
            calendar.dateKey(for: $0) == todayKey
        }
    }

    private var canonicalProgressionCalendar: Calendar {
        let zone = context.saiyanState().progressionTimeZoneIdentifier
            .flatMap(TimeZone.init(identifier:)) ?? .current
        return Calendar.settISO(timeZone: zone)
    }

    public func quickStart(title: String = "Workout", patron: CharacterKey? = nil) {
        // Never orphan an in-progress workout: if one is live, resume it rather than
        // silently creating a second (which would vanish from every history query).
        if activeWorkout != nil { isPresentingWorkout = true; Haptics.medium(); return }
        let workout = Workout(title: title)
        workout.patron = resolvedPatron(preferred: patron)
        workout.phaseRaw = settings.trainingPhase
        workout.bodyweightGrams = latestBodyweightGrams()
        // Arm the rested surge: this session's volume counts extra in the scanner
        // window (stamped once so recomputes stay reproducible).
        workout.restedSurge = shouldArmRestedSurge()
        context.insert(workout)
        persist()
        activeWorkout = workout
        isPresentingWorkout = true
        Haptics.medium()
    }

    /// Start the empty shell used by Workout History's repeat flow. Unlike quickStart,
    /// this reports whether a new workout was actually created, so the caller never
    /// appends historical exercises into an unrelated session that is already active.
    @discardableResult
    public func startRepeat(title: String, patron: CharacterKey) -> Bool {
        guard activeWorkout == nil else {
            isPresentingWorkout = true
            Haptics.medium()
            return false
        }
        quickStart(title: title, patron: patron)
        return activeWorkout != nil
    }

    public func start(routine: Routine) {
        if activeWorkout != nil { isPresentingWorkout = true; Haptics.medium(); return }
        let workout = Workout(title: routine.name)
        workout.routineID = routine.id
        workout.routineNameSnapshot = routine.name
        workout.patron = resolvedPatron(for: routine)
        workout.domainRaw = routine.domainRaw   // the routine's realm (nil ⇒ app default)
        workout.gymID = routine.defaultGymID    // the routine's home gym (nil ⇒ unset)
        // Gym renames no longer rewrite every historical workout/routine on the UI
        // actor. Resolve the current name when the planned session actually starts;
        // retain the routine snapshot only as a sync/offline fallback.
        workout.gymNameSnapshot = currentGymName(id: routine.defaultGymID)
            ?? routine.defaultGymNameSnapshot
        workout.phaseRaw = settings.trainingPhase
        workout.bodyweightGrams = latestBodyweightGrams()
        // Arm the rested surge: this session's volume counts extra in the scanner
        // window (stamped once so recomputes stay reproducible).
        workout.restedSurge = shouldArmRestedSurge()
        context.insert(workout)

        for (index, routineExercise) in routine.orderedExercises.enumerated() {
            guard let exercise = fetchExercise(id: routineExercise.exerciseID) else { continue }
            let workoutExercise = WorkoutExercise(orderIndex: index, exercise: exercise)
            workoutExercise.restSeconds = routineExercise.restSeconds
            workoutExercise.supersetGroupRaw = routineExercise.supersetGroupRaw
            // Snapshot the routine's planned set count into a SESSION-OWNED target, so
            // adding/removing planned sets mid-workout never rewrites the routine template.
            workoutExercise.targetSets = routineExercise.plannedSetCount > 0
                ? routineExercise.plannedSetCount
                : routineExercise.orderedPlannedSets.count
            workoutExercise.workout = workout
            context.insert(workoutExercise)
        }
        persist()
        activeWorkout = workout
        isPresentingWorkout = true
        Haptics.medium()
    }

    private func currentGymName(id: UUID?) -> String? {
        guard let id else { return nil }
        var descriptor = FetchDescriptor<Gym>(
            predicate: #Predicate { $0.id == id && $0.deletedAt == nil })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first?.name
    }

    /// Minimize the active workout: drop the full-screen cover but KEEP the session
    /// running — the rest timer, its notification, and the Live Activity all live on,
    /// and a resume bar on the tabs brings it back. Only discard/finish actually end
    /// the workout. No-op when nothing is active.
    public func minimizeWorkout() {
        guard activeWorkout != nil else { return }
        isPresentingWorkout = false
        Haptics.selection()
    }

    #if DEBUG
    /// DEBUG hook (env `SETT_DEBUG_OVERVIEW=1`): start the first routine and log a
    /// couple of sets — one noted — so the overview shows logged + planned + note rows
    /// for screenshotting. No-op if a workout is already live.
    public func debugStartOverviewDemo() {
        guard activeWorkout == nil else { isPresentingWorkout = true; return }
        let routines = (try? context.fetch(
            FetchDescriptor<Routine>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        guard let routine = routines.first else { return }
        start(routine: routine)
        // Tag the fabricated session so the next NORMAL launch sweeps it — harness
        // captures must never leave a phantom 2-set workout in the real week's ledger.
        if let id = activeWorkout?.id { recordDebugDemoWorkout(id) }
        // Insert directly (not logSet) so no rest timer / notification prompt fires.
        if let first = activeWorkout?.orderedExercises.first {
            let grams = Units.grams(fromDisplay: 135, unit: settings.unit)
            debugInsertSet(on: first, grams: grams, reps: 10, notes: "felt heavy, left side weaker")
            debugInsertSet(on: first, grams: grams, reps: 8, notes: nil)
            if let workout = activeWorkout { touchAndSave(workout) }
        }
        // Screenshot harness: SETT_DEBUG_REST=<seconds> arms the rest countdown so the
        // overview's pinned rest strip can be captured (no notification is scheduled).
        if let raw = ProcessInfo.processInfo.environment["SETT_DEBUG_REST"], let secs = Int(raw) {
            restEndsAt = Date.now.addingTimeInterval(TimeInterval(secs))
            restTotalSeconds = secs
        }
    }

    private func debugInsertSet(on workoutExercise: WorkoutExercise, grams: Int, reps: Int, notes: String?) {
        let index = (workoutExercise.orderedSets.last?.orderIndex ?? -1) + 1
        let set = SetEntry(orderIndex: index, weightGrams: grams,
                           entryUnit: settings.unit, reps: reps, isWarmup: false)
        set.notes = notes
        set.workoutExercise = workoutExercise
        context.insert(set)
    }

    /// UserDefaults key: UUIDs of workouts fabricated by `debugStartOverviewDemo`,
    /// pending sweep by the next launch without any `SETT_DEBUG_*` env.
    private static let demoWorkoutIDsKey = "sett.debug.demoWorkoutIDs"

    private func recordDebugDemoWorkout(_ id: UUID) {
        let defaults = UserDefaults.standard
        var ids = defaults.stringArray(forKey: Self.demoWorkoutIDsKey) ?? []
        ids.append(id.uuidString)
        defaults.set(ids, forKey: Self.demoWorkoutIDsKey)
    }

    /// Harness hygiene: demo sessions the screenshot harness fabricated were
    /// polluting the sim ledger as phantom 2-set workouts. On a normal launch,
    /// soft-delete every recorded demo workout still live — tombstoning children
    /// too, mirroring `deleteWorkout`'s sync discipline — then clear the list.
    private func purgeDebugDemoWorkouts() {
        let defaults = UserDefaults.standard
        guard let stored = defaults.stringArray(forKey: Self.demoWorkoutIDsKey),
              !stored.isEmpty else { return }
        defaults.removeObject(forKey: Self.demoWorkoutIDsKey)
        let ids = Set(stored.compactMap(UUID.init(uuidString:)))
        guard !ids.isEmpty else { return }
        let workouts = (try? context.fetch(FetchDescriptor<Workout>())) ?? []
        let now = Date.now
        var swept = false
        for workout in workouts where ids.contains(workout.id) && workout.deletedAt == nil {
            for we in workout.exercises {
                for set in we.sets where set.deletedAt == nil {
                    set.deletedAt = now; set.updatedAt = now; set.needsPush = true
                }
                if we.deletedAt == nil {
                    we.deletedAt = now; we.updatedAt = now; we.needsPush = true
                }
            }
            workout.deletedAt = now
            workout.updatedAt = now
            workout.needsPush = true
            swept = true
        }
        if swept { persist() }
    }
    #endif

    /// Default working-set target for a plan-less exercise (quick start / mid-session
    /// add), so the scanner reads "SET 1/3" and the exercise has a definitive end
    /// instead of opening new sets forever. The user can still add more past it.
    public static let quickAddTargetSets = 3

    public func addExercise(_ exercise: Exercise) {
        guard let workout = activeWorkout else { return }
        let index = (workout.orderedExercises.last?.orderIndex ?? -1) + 1
        let workoutExercise = WorkoutExercise(orderIndex: index, exercise: exercise)
        // No routine plan stands behind a mid-session add — give it its own target so
        // the queue advances past it instead of looping the same lift indefinitely.
        workoutExercise.targetSets = Self.quickAddTargetSets
        workoutExercise.workout = workout
        context.insert(workoutExercise)
        touchAndSave(workout)
    }

    /// Commit a set (tenet 2: one tap of the checkmark) and auto-start rest (tenet 1).
    /// `notes` is the optional per-set note staged in the entry row's note sheet.
    public func logSet(on workoutExercise: WorkoutExercise, weightGrams: Int, reps: Int,
                       isWarmup: Bool = false, notes: String? = nil, setting: String? = nil) {
        let index = (workoutExercise.orderedSets.last?.orderIndex ?? -1) + 1
        let set = SetEntry(orderIndex: index, weightGrams: weightGrams,
                           entryUnit: settings.unit, reps: reps, isWarmup: isWarmup)
        set.notes = notes
        set.setting = setting
        set.workoutExercise = workoutExercise
        context.insert(set)
        if let workout = activeWorkout { touchAndSave(workout) }
        startRest(seconds: workoutExercise.restSeconds ?? settings.defaultRestSeconds,
                  nextUp: workoutExercise.exerciseNameSnapshot)
        Haptics.light()
    }

    /// Fix a mis-logged set (wrong weight/reps/warmup). Mutates in place under the
    /// sync rules — the next progression recompute + reference fetch pick it up.
    public func editSet(_ set: SetEntry, weightGrams: Int, reps: Int, isWarmup: Bool) {
        set.weightGrams = weightGrams
        set.reps = reps
        set.isWarmup = isWarmup
        set.updatedAt = .now
        set.needsPush = true
        if let workout = set.workoutExercise?.workout ?? activeWorkout { touchAndSave(workout) }
        Haptics.selection()
    }

    /// The training phase changed while a workout is live: restamp the ACTIVE workout
    /// so live scoring follows the lifter's CURRENT lens (a maintainer shouldn't see
    /// bulk-mode "PUSH — NOT ENOUGH" because the session opened under an old phase).
    /// Finished workouts keep their stamp — recompute stays reproducible.
    public func syncActiveWorkoutPhase() {
        guard let workout = activeWorkout,
              workout.phaseRaw != settings.trainingPhase else { return }
        workout.phaseRaw = settings.trainingPhase
        touchAndSave(workout)
    }

    /// Stamp a workout's location — active session and finished history alike. The
    /// gym name is snapshotted so deleting the gym later can't blank old workouts.
    public func setGym(_ gym: Gym?, for workout: Workout) {
        workout.gymID = gym?.id
        workout.gymNameSnapshot = gym?.name
        touchAndSave(workout)
        Haptics.selection()
    }

    // MARK: Finished-workout metadata (title/date/rating/casual/notes — all were
    // write-once before; history is now correctable like everything else)

    public func renameWorkout(_ title: String, for workout: Workout) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        workout.title = trimmed
        touchAndSave(workout)
        Haptics.selection()
    }

    /// Change a finished workout's start date. Callers should follow with
    /// `recomputeAfterCorrection` — date moves reorder history and references.
    public func setStartDate(_ date: Date, for workout: Workout) {
        // Keep the duration intact by shifting the end with the start.
        if let ended = workout.endedAt {
            workout.endedAt = ended.addingTimeInterval(date.timeIntervalSince(workout.startedAt))
        }
        workout.startedAt = date
        touchAndSave(workout)
        Haptics.selection()
    }

    /// Toggle "off the record" on a FINISHED workout (the activeWorkout-only setCasual
    /// can't reach history). Callers should follow with `recomputeAfterCorrection` —
    /// the casual flag gates net-progress inclusion.
    public func setCasual(_ casual: Bool, for workout: Workout) {
        workout.isCasual = casual
        touchAndSave(workout)
        Haptics.selection()
    }

    public func setRating(_ halfStars: Int?, for workout: Workout) {
        workout.ratingHalfStars = halfStars
        touchAndSave(workout)
        Haptics.selection()
    }

    public func setWorkoutNotes(_ notes: String?, for workout: Workout) {
        let trimmed = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        workout.notes = (trimmed?.isEmpty ?? true) ? nil : trimmed
        touchAndSave(workout)
        Haptics.selection()
    }

    /// Correct a finished workout's end time (the ENDED clock-out) — this is how the
    /// duration gets fixed. Clamped to never precede the start, so duration can't go
    /// negative. Duration is part of qualifying-workout evidence, so a correction must
    /// invalidate Power immediately. Guarded so it can never turn an ongoing workout
    /// into a finished one from here.
    public func setEndDate(_ date: Date, for workout: Workout) {
        guard workout.endedAt != nil else { return }
        workout.endedAt = max(date, workout.startedAt)
        if touchAndSave(workout) {
            progression.invalidate(context: context)
        }
        Haptics.selection()
    }

    /// Set a finished workout's bodyweight snapshot in grams (nil clears it). Callers
    /// should follow with `recomputeAfterCorrection` — bodyweight is the effective load
    /// for bodyweight-equipment sets, so changing it moves their scored output. Clamped
    /// to the bodyweight logger's sane range.
    public func setBodyweight(_ grams: Int?, for workout: Workout) {
        workout.bodyweightGrams = grams.map { min(300_000, max(20_000, $0)) }
        touchAndSave(workout)
        Haptics.selection()
    }

    /// Soft-delete a logged set (a fat-fingered 500 lb entry poisoned ghost autofill
    /// and the power level forever with no way to remove it).
    public func deleteSet(_ set: SetEntry) {
        set.deletedAt = .now
        set.updatedAt = .now
        set.needsPush = true
        if let workout = set.workoutExercise?.workout ?? activeWorkout { touchAndSave(workout) }
        Haptics.medium()
    }

    /// Duplicate a logged set (right-swipe / "Duplicate set"): clone it into the slot
    /// right after the original. Opens the slot FIRST — every sibling at or past the
    /// clone's index shifts +1 — so the clone and its old neighbour never collide, and
    /// `logSet`'s `last.orderIndex + 1` next-set assumption still holds after a
    /// mid-exercise copy. Clones `entryUnit` (NOT settings.unit — that would relabel an
    /// old kg set as lb) and `completedAt` (NOT .now — duplicating from a REVIEWED old
    /// workout would drop a set dated today into a session weeks back), plus
    /// notes/setting/warm-up.
    public func duplicateSet(_ set: SetEntry) {
        guard let we = set.workoutExercise else { return }
        let insertIndex = set.orderIndex + 1
        for sibling in we.orderedSets where sibling.orderIndex >= insertIndex {
            sibling.orderIndex += 1
            sibling.updatedAt = .now
            sibling.needsPush = true
        }
        let copy = SetEntry(orderIndex: insertIndex, weightGrams: set.weightGrams,
                            entryUnit: set.entryUnit, reps: set.reps, isWarmup: set.isWarmup,
                            completedAt: set.completedAt)
        copy.notes = set.notes
        copy.setting = set.setting
        copy.workoutExercise = we
        context.insert(copy)
        if let workout = we.workout ?? activeWorkout { touchAndSave(workout) }
        Haptics.medium()
    }

    /// Review: append a forgotten set to a FINISHED workout, after the last one, ghosting
    /// its numbers so a correction starts from something plausible instead of zero.
    /// `completedAt` rides the last set's clock (+1s to keep completedAt order agreeing
    /// with orderIndex order) — never `.now`, which would bucket a remembered set into
    /// THIS week's volume, PRs and badges while the rest of its workout sits weeks back.
    /// Clones `entryUnit` for the same reason `duplicateSet` does; notes/setting belonged
    /// to that set alone.
    public func appendSet(to workoutExercise: WorkoutExercise) {
        let last = workoutExercise.orderedSets.last
        let set = SetEntry(orderIndex: (last?.orderIndex ?? -1) + 1,
                           weightGrams: last?.weightGrams ?? 0,
                           entryUnit: last?.entryUnit ?? settings.unit,
                           reps: last?.reps ?? 0,
                           completedAt: last.map { $0.completedAt.addingTimeInterval(1) }
                               ?? workoutExercise.workout?.startedAt ?? .now)
        set.workoutExercise = workoutExercise
        context.insert(set)
        if let workout = workoutExercise.workout { touchAndSave(workout) }
        Haptics.light()
    }

    /// Reorder sets WITHIN an exercise (`.onMove`). Densifies `orderIndex` 0..<n over the
    /// filtered/sorted `orderedSets`, stamping only rows whose index actually moved
    /// (which also self-heals any prior gaps).
    public func moveSet(in workoutExercise: WorkoutExercise, from source: IndexSet, to destination: Int) {
        var ordered = workoutExercise.orderedSets
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, set) in ordered.enumerated() where set.orderIndex != index {
            set.orderIndex = index
            set.updatedAt = .now
            set.needsPush = true
        }
        if let workout = workoutExercise.workout ?? activeWorkout { touchAndSave(workout) }
        Haptics.selection()
    }

    /// Reorder exercise rows. When the source belongs to a superset, route the move
    /// through the block API so native row reordering can never split the pair.
    public func moveExercise(in workout: Workout, from source: IndexSet, to destination: Int) {
        let ordered = workout.orderedExercises
        let blocks = workout.supersetBlocks
        guard let sourceRow = source.first, sourceRow < ordered.count,
              let sourceBlock = blocks.firstIndex(where: { block in
                  block.contains { $0.id == ordered[sourceRow].id }
              }) else { return }
        let destinationBlock: Int
        if destination >= ordered.count {
            destinationBlock = blocks.count
        } else {
            let targetID = ordered[max(0, destination)].id
            let target = blocks.firstIndex { $0.contains { $0.id == targetID } } ?? blocks.count
            destinationBlock = destination > sourceRow ? target + 1 : target
        }
        moveExerciseBlocks(in: workout, from: IndexSet(integer: sourceBlock), to: destinationBlock)
    }

    /// Reorder the overview's derived exercise blocks. Every member is flattened back
    /// to dense order indexes in one save, preserving adjacency for pairs and future
    /// giant sets alike.
    public func moveExerciseBlocks(in workout: Workout, from source: IndexSet, to destination: Int) {
        var blocks = workout.supersetBlocks
        guard source.allSatisfy({ blocks.indices.contains($0) }) else { return }
        blocks.move(fromOffsets: source, toOffset: min(max(0, destination), blocks.count))
        let ordered = blocks.flatMap { $0 }
        for (index, exercise) in ordered.enumerated() where exercise.orderIndex != index {
            exercise.orderIndex = index
            exercise.updatedAt = .now
            exercise.needsPush = true
        }
        touchAndSave(workout)
        Haptics.selection()
    }

    /// Remove an exercise from the session (a mistaken pick no longer squats in the
    /// queue): tombstone the card AND its live sets so sync never pushes a live child
    /// under a deleted parent. The shell's cursor reconciler handles the shrunken list.
    public func removeExercise(_ workoutExercise: WorkoutExercise) {
        let now = Date.now
        workoutExercise.deletedAt = now
        workoutExercise.updatedAt = now
        workoutExercise.needsPush = true
        for set in workoutExercise.sets where set.deletedAt == nil {
            set.deletedAt = now
            set.updatedAt = now
            set.needsPush = true
        }
        if let workout = workoutExercise.workout ?? activeWorkout { touchAndSave(workout) }
        Haptics.medium()
    }

    /// Soft-delete a whole workout AND tombstone every child exercise + set, so no live
    /// child is left orphaned under a deleted parent (which sync would otherwise push
    /// under a tombstone). Mirrors finishWorkout's discipline for the delete path.
    public func deleteWorkout(_ workout: Workout) {
        let now = Date.now
        for we in workout.exercises {
            for set in we.sets where set.deletedAt == nil {
                set.deletedAt = now; set.updatedAt = now; set.needsPush = true
            }
            if we.deletedAt == nil {
                we.deletedAt = now; we.updatedAt = now; we.needsPush = true
            }
        }
        workout.deletedAt = now
        workout.updatedAt = now
        workout.needsPush = true
        guard persist() else { return }
        invalidateHistoryReferenceIndex()
        progression.invalidate(context: context)
        Haptics.rigid()
    }

    public func startRest(seconds: Int, nextUp: String? = nil) {
        let duration = max(0, seconds)
        restTotalSeconds = duration
        let ends = Date.now.addingTimeInterval(TimeInterval(duration))
        restEndsAt = ends
        restNextUp = nextUp
        // Beyond the app boundary (tenet 1): schedule a lock-screen alert for when
        // rest ends. Auth is requested lazily here so the prompt lands in context.
        RestNotifier.requestAuthorizationIfNeeded()
        RestNotifier.scheduleRestComplete(at: ends, nextUp: nextUp)
        startOrUpdateRestActivity(endsAt: ends, nextUp: nextUp)
        armRestExpiry(at: ends)
        Haptics.rigid()
    }

    /// Retarget an already-running rest without restarting its clock. `logSet` must
    /// arm rest immediately, before the view-layer queue has resolved whether B, A2,
    /// an unequal tail, or the next exercise is actually next.
    public func retargetRest(nextUp: String?) {
        guard let ends = restEndsAt else { return }
        restNextUp = nextUp
        RestNotifier.scheduleRestComplete(at: ends, nextUp: nextUp)
        startOrUpdateRestActivity(endsAt: ends, nextUp: nextUp)
    }

    // MARK: Rest Live Activity (Dynamic Island + lock-screen countdown)

    private func startOrUpdateRestActivity(endsAt: Date, nextUp: String?) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let content = ActivityContent(
            state: RestActivityAttributes.ContentState(endsAt: endsAt, nextUp: nextUp),
            staleDate: endsAt)
        if let activity = restActivity {
            Task { await activity.update(content) }
        } else {
            let attributes = RestActivityAttributes(workoutTitle: activeWorkout?.title ?? "Workout")
            restActivity = try? Activity.request(attributes: attributes, content: content)
        }
    }

    private func endRestActivity() {
        guard let activity = restActivity else { return }
        restActivity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    public func adjustRest(by delta: Int) {
        guard let ends = restEndsAt else { return }
        let newEnds = ends.addingTimeInterval(TimeInterval(delta))
        restEndsAt = newEnds
        restTotalSeconds = max(0, restTotalSeconds + delta)
        RestNotifier.scheduleRestComplete(at: newEnds, nextUp: restNextUp)   // reschedule
        startOrUpdateRestActivity(endsAt: newEnds, nextUp: restNextUp)
        armRestExpiry(at: newEnds)
        Haptics.selection()
    }

    public func skipRest() {
        clearRest(didComplete: false)
    }

    /// Called by the deadline task and may also be called by a visible countdown on
    /// its zero frame. The expected deadline makes the operation idempotent when both
    /// arrive together or when an adjustment replaced the old timer.
    public func completeRestIfNeeded(expectedEnd: Date? = nil) {
        guard let liveEnd = restEndsAt,
              expectedEnd == nil || abs(liveEnd.timeIntervalSince(expectedEnd!)) < 0.001,
              liveEnd <= .now else { return }
        clearRest(didComplete: true)
    }

    private func armRestExpiry(at deadline: Date) {
        restExpiryTask?.cancel()
        let delay = max(0, deadline.timeIntervalSinceNow)
        restExpiryTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.completeRestIfNeeded(expectedEnd: deadline)
        }
    }

    private func clearRest(didComplete: Bool) {
        restExpiryTask?.cancel()
        restExpiryTask = nil
        restEndsAt = nil
        restTotalSeconds = 0
        restNextUp = nil
        RestNotifier.cancelRestComplete()
        endRestActivity()
        if didComplete { restCompletionSequence &+= 1 }
    }

    // MARK: Set Player queue support (v3.1 — all derived, nothing stored)

    /// Ghost values for `slot` of `workoutExercise` — the ONE resolution order shared
    /// by the Set Player and the legacy `SetEntryRow`. Routines carry NO targets, so
    /// this is pure history: reference set at the same index (most recent finished
    /// workout with this exercise), else the last set logged this session, else the
    /// last reference set, else a bare 0 g × 10 default. Nothing to beat but yourself.
    public func ghostValues(for workoutExercise: WorkoutExercise, slot: Int) -> (weightGrams: Int, reps: Int) {
        slotSetup(for: workoutExercise, slot: slot).ghost
    }

    /// Everything the Set Player needs about the previous session's set at this slot:
    /// the reference weight/reps (for the live aura preview), the note and machine
    /// setting to AUTO-POPULATE, and the all-time prior best e1RM (for the PR line).
    /// One resolution, fetched once when the pane loads. `weightGrams == nil` ⇒ no
    /// reference at this slot; note/setting still fall back to the most recent set.
    struct SlotReference: Equatable {
        var weightGrams: Int?
        var reps: Int?
        var note: String?
        var setting: String?
        var priorBestE1RMGrams: Int
        var contextMatches: Bool = true
        var hasReference: Bool { weightGrams != nil && contextMatches }
    }

    struct SlotSetup {
        var reference: SlotReference
        var ghost: (weightGrams: Int, reps: Int)
    }

    func slotReference(for workoutExercise: WorkoutExercise, slot: Int) -> SlotReference {
        slotSetup(for: workoutExercise, slot: slot).reference
    }

    /// Resolve the live slot's comparison metadata and ghost input in one indexed
    /// lookup. SetPlayer used to call slotReference and ghostValues back-to-back,
    /// which duplicated the full-history fetch and relationship walk.
    func slotSetup(for workoutExercise: WorkoutExercise, slot: Int) -> SlotSetup {
        let candidate = previousReference(
            exerciseID: workoutExercise.exerciseID,
            excluding: workoutExercise.workout?.id)
        let references = candidate?.workoutExercise.orderedSets.filter { !$0.isWarmup } ?? []
        let contextMatches = candidate.map {
            isEffectivelySupersetted(workoutExercise) == $0.isSupersetted
        } ?? true
        let priorBest = bestPriorE1RMGrams(exerciseID: workoutExercise.exerciseID,
                                           excluding: workoutExercise.workout?.id)
        let reference: SlotReference
        if slot >= 0 && slot < references.count {
            let r = references[slot]
            reference = SlotReference(weightGrams: r.weightGrams, reps: r.reps,
                                      note: r.notes, setting: r.setting,
                                      priorBestE1RMGrams: priorBest,
                                      contextMatches: contextMatches)
        } else {
            let last = references.last
            reference = SlotReference(weightGrams: nil, reps: nil,
                                      note: last?.notes, setting: last?.setting,
                                      priorBestE1RMGrams: priorBest,
                                      contextMatches: contextMatches)
        }
        let ghost: (weightGrams: Int, reps: Int)
        if slot >= 0 && slot < references.count {
            ghost = (references[slot].weightGrams, references[slot].reps)
        } else if let last = workoutExercise.orderedSets.last {
            ghost = (last.weightGrams, last.reps)
        } else if let last = references.last {
            ghost = (last.weightGrams, last.reps)
        } else {
            ghost = (0, 10)
        }
        return SlotSetup(reference: reference, ghost: ghost)
    }

    /// The number of sets the source routine plans for this exercise — the authoritative
    /// `RoutineExercise.plannedSetCount`. 0 for quick-start workouts or exercises added
    /// mid-session that the routine never planned (the queue then follows logged+1).
    public func plannedSetCount(for workoutExercise: WorkoutExercise) -> Int {
        // A self-target (quick-start / mid-session add) wins — there's no routine behind it.
        if workoutExercise.targetSets > 0 { return workoutExercise.targetSets }
        guard let re = routineExercise(for: workoutExercise) else { return 0 }
        // Legacy rows may predate plannedSetCount; fall back to old PlannedSet rows.
        return re.plannedSetCount > 0 ? re.plannedSetCount : re.orderedPlannedSets.count
    }

    /// Sets already logged for this exercise (warm-ups excluded).
    private func loggedWorkingCount(_ workoutExercise: WorkoutExercise) -> Int {
        workoutExercise.orderedSets.filter { !$0.isWarmup }.count
    }

    /// Add one set to this exercise's session plan (both quick-start and routine-seeded
    /// workouts). Session-owned via `targetSets`, so it never rewrites the routine.
    public func addPlannedSet(to workoutExercise: WorkoutExercise) {
        setTargetSets(plannedSetCount(for: workoutExercise) + 1, on: workoutExercise)
    }

    /// Remove one planned (not-yet-logged) set. Floors at the number already logged — you
    /// can't un-plan work you've done — and at 1, so the queue always has a next set.
    public func removePlannedSet(from workoutExercise: WorkoutExercise) {
        let floor = max(1, loggedWorkingCount(workoutExercise))
        setTargetSets(max(floor, plannedSetCount(for: workoutExercise) - 1), on: workoutExercise)
    }

    /// Can this exercise's plan shrink further (a planned, not-yet-logged set remains)?
    public func canRemovePlannedSet(from workoutExercise: WorkoutExercise) -> Bool {
        plannedSetCount(for: workoutExercise) > max(1, loggedWorkingCount(workoutExercise))
    }

    private func setTargetSets(_ n: Int, on workoutExercise: WorkoutExercise) {
        let clamped = min(20, max(1, n))
        guard clamped != workoutExercise.targetSets else { return }
        workoutExercise.targetSets = clamped
        workoutExercise.updatedAt = .now
        workoutExercise.needsPush = true
        if let workout = workoutExercise.workout ?? activeWorkout { touchAndSave(workout) }
        Haptics.selection()
    }

    /// Resolve the RoutineExercise behind a WorkoutExercise: fetch the Routine by the
    /// workout's loose `routineID`, match by exerciseID (orderIndex as fallback).
    private func routineExercise(for workoutExercise: WorkoutExercise) -> RoutineExercise? {
        guard let workout = workoutExercise.workout,
              let routineID = workout.routineID else { return nil }
        var descriptor = FetchDescriptor<Routine>(
            predicate: #Predicate { $0.id == routineID && $0.deletedAt == nil }
        )
        descriptor.fetchLimit = 1
        guard let routine = (try? context.fetch(descriptor))?.first else { return nil }

        let exerciseID = workoutExercise.exerciseID
        let orderIndex = workoutExercise.orderIndex
        return routine.orderedExercises.first { $0.exerciseID == exerciseID }
            ?? routine.orderedExercises.first { $0.orderIndex == orderIndex }
    }

    /// The reference workout for ghost autofill: the most recent finished workout
    /// containing this exercise — preferring the SAME gym you're training at now (gym A's
    /// machine A compares against the last time you were at gym A). With no location set
    /// on the current workout, or no same-gym history, it falls back to the most recent
    /// session regardless of gym.
    ///
    /// `before` scopes the search to sessions that started earlier — required when
    /// REVIEWING an old workout, whose reference is what came before IT, not whatever
    /// was logged since. nil (the live default) searches all history.
    public func previousSets(exerciseID: UUID, excluding workoutID: UUID?,
                             before: Date? = nil) -> [SetEntry] {
        previousReference(exerciseID: exerciseID, excluding: workoutID, before: before)?
            .workoutExercise.orderedSets.filter { !$0.isWarmup } ?? []
    }

    /// Comparison references use the same history selection as ghost values, but they
    /// disappear for the one transition session where paired/unpaired context changed.
    /// The old numbers may still ghost-fill input; they simply cannot paint a false loss.
    public func comparisonSets(for workoutExercise: WorkoutExercise,
                               before: Date? = nil) -> [SetEntry] {
        guard let reference = previousReference(
            exerciseID: workoutExercise.exerciseID,
            excluding: workoutExercise.workout?.id,
            before: before),
              isEffectivelySupersetted(workoutExercise) == reference.isSupersetted
        else { return [] }
        return reference.workoutExercise.orderedSets.filter { !$0.isWarmup }
    }

    /// A stored group id counts only when another live ADJACENT member shares it.
    /// This makes a one-member group left by mid-session deletion behave normally.
    public func isEffectivelySupersetted(_ workoutExercise: WorkoutExercise) -> Bool {
        guard let workout = workoutExercise.workout else { return false }
        return workout.supersetBlocks.contains { block in
            block.count > 1 && block.contains { $0.id == workoutExercise.id }
        }
    }

    private func previousReference(exerciseID: UUID, excluding workoutID: UUID?,
                                   before: Date? = nil) -> HistoricalExerciseReference? {
        let index = referenceIndex()
        let candidates = (index.byExerciseID[exerciseID] ?? []).filter {
            $0.workoutID != workoutID && (before == nil || $0.startedAt < before!)
        }
        // The gym we're training at now. The activeWorkout fallback only covers a nil/unknown
        // workoutID on the LIVE path — a review lookup (`before` set) must never borrow the
        // live session's gym, or a reviewed workout with no gym would score against
        // gym-filtered history instead of the documented most-recent-regardless-of-gym path.
        let currentGymID = workoutID.flatMap { index.gymByWorkoutID[$0] }
            ?? (before == nil ? activeWorkout?.gymID : nil)
        if let gym = currentGymID,
           let sameGym = candidates.first(where: { $0.gymID == gym }) {
            return sameGym
        }
        return candidates.first
    }

    // MARK: Set readback (item 4 — delta vs the reference set at the same slot)

    /// A just-logged set's delta against the reference (previous same-exercise
    /// session) set at the same slot — the mirror of the crit reference rule.
    /// `isBaseline` when there is no reference at that slot. Compute BEFORE logging.
    func readback(for workoutExercise: WorkoutExercise, slot: Int,
                  weightGrams: Int, reps: Int) -> SetReadback {
        // e1RM scores EFFECTIVE load (bodyweight exercises add the lifter's bodyweight);
        // the weight/reps delta chips stay in ADDED terms (they narrate the plate change).
        let bw = workoutExercise.workout?.bodyweightGrams
        let equipment = workoutExercise.equipment
        let e1RM = ProgressEngine.e1RMGrams(
            weightGrams: LoadMath.effectiveWeightGrams(addedGrams: weightGrams, equipment: equipment, bodyweightGrams: bw),
            reps: reps)
        let priorBest = bestPriorE1RMGrams(exerciseID: workoutExercise.exerciseID,
                                           excluding: workoutExercise.workout?.id)
        let isPR = e1RM > priorBest
        let reference = previousReference(
            exerciseID: workoutExercise.exerciseID,
            excluding: workoutExercise.workout?.id)
        let references = reference?.workoutExercise.orderedSets.filter { !$0.isWarmup } ?? []
        guard let reference else {
            return SetReadback(weightDeltaGrams: nil, repsDelta: nil, isBaseline: true,
                               e1RMGrams: e1RM, referenceE1RMGrams: nil,
                               e1RMDeltaGrams: nil, isPersonalBest: isPR,
                               baselineReason: .noReference)
        }
        guard isEffectivelySupersetted(workoutExercise) == reference.isSupersetted else {
            return SetReadback(weightDeltaGrams: nil, repsDelta: nil, isBaseline: true,
                               e1RMGrams: e1RM, referenceE1RMGrams: nil,
                               e1RMDeltaGrams: nil, isPersonalBest: isPR,
                               baselineReason: .supersetContextChanged)
        }
        guard slot >= 0 && slot < references.count else {
            return SetReadback(weightDeltaGrams: nil, repsDelta: nil, isBaseline: true,
                               e1RMGrams: e1RM, referenceE1RMGrams: nil,
                               e1RMDeltaGrams: nil, isPersonalBest: isPR,
                               baselineReason: .noReference)
        }
        let referenceSet = references[slot]
        let refEquip = referenceSet.workoutExercise?.equipment ?? equipment
        let refBW = referenceSet.workoutExercise?.workout?.bodyweightGrams ?? bw
        let refE1RM = ProgressEngine.e1RMGrams(
            weightGrams: LoadMath.effectiveWeightGrams(addedGrams: referenceSet.weightGrams, equipment: refEquip, bodyweightGrams: refBW),
            reps: referenceSet.reps)
        return SetReadback(weightDeltaGrams: weightGrams - referenceSet.weightGrams,
                           repsDelta: reps - referenceSet.reps,
                           isBaseline: false,
                           e1RMGrams: e1RM, referenceE1RMGrams: refE1RM,
                           e1RMDeltaGrams: e1RM - refE1RM, isPersonalBest: isPR)
    }

    /// The single readback construction path for scanner and overview commits.
    /// Call before `logSet` so slot comparison cannot see the set being committed;
    /// the deterministic message seed includes that imminent write.
    func loggedReadback(for workoutExercise: WorkoutExercise, slot: Int,
                        weightGrams: Int, reps: Int, isWarmup: Bool,
                        patron: CharacterKey?, isSupersetSecond: Bool) -> LoggedReadback {
        let comparison = readback(for: workoutExercise, slot: slot,
                                  weightGrams: weightGrams, reps: reps)
        let phase = activeWorkout?.phase ?? .maintaining
        let outcome = LogOutcome.classify(
            readback: comparison,
            phase: phase,
            isWarmup: isWarmup,
            isCasual: activeWorkout?.isCasual ?? false)
        let loggedSetCount = (activeWorkout?.orderedExercises.reduce(0) {
            $0 + $1.orderedSets.count
        } ?? 0) + 1
        let message = ScannerMessages.line(
            for: outcome,
            phase: phase,
            loggedSetCount: loggedSetCount,
            patron: patron,
            baselineReason: comparison.baselineReason,
            isSupersetSecond: isSupersetSecond)
        return LoggedReadback(weightGrams: weightGrams, reps: reps,
                              readback: comparison, outcome: outcome,
                              message: message, phase: phase)
    }

    func stageReadback(_ payload: LoggedReadback) {
        lastReadback = payload
        readbackSequence &+= 1
    }

    /// Best e1RM ever recorded for this exercise across finished, non-casual,
    /// non-warmup sets (excluding the in-progress workout) — the PR baseline.
    /// 0 when the exercise has no prior history.
    private func bestPriorE1RMGrams(exerciseID: UUID, excluding workoutID: UUID?) -> Int {
        (referenceIndex().byExerciseID[exerciseID] ?? [])
            .lazy
            .filter { $0.workoutID != workoutID }
            .map(\.bestE1RMGrams)
            .max() ?? 0
    }

    /// Build the session-scoped history index in one fetch and one relationship pass.
    /// Candidates stay newest-first, with UUID as a stable tie-breaker so equal
    /// timestamps cannot change the chosen reference between launches.
    private func referenceIndex() -> HistoryReferenceIndex {
        if let historyReferenceIndex { return historyReferenceIndex }

        let descriptor = FetchDescriptor<Workout>(
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        let workouts = ((try? context.fetch(descriptor)) ?? [])
            .filter { $0.deletedAt == nil && $0.endedAt != nil && !$0.isCasual }
            .sorted {
                if $0.startedAt != $1.startedAt { return $0.startedAt > $1.startedAt }
                return $0.id.uuidString < $1.id.uuidString
            }
        var byExerciseID: [UUID: [HistoricalExerciseReference]] = [:]
        var gymByWorkoutID: [UUID: UUID] = [:]
        byExerciseID.reserveCapacity(workouts.count * 2)
        gymByWorkoutID.reserveCapacity(workouts.count)

        for workout in workouts {
            if let gymID = workout.gymID { gymByWorkoutID[workout.id] = gymID }
            let supersettedIDs = Set(workout.supersetBlocks
                .filter { $0.count > 1 }
                .flatMap { $0.map(\.id) })
            for workoutExercise in workout.orderedExercises {
                let working = workoutExercise.orderedSets.filter { !$0.isWarmup }
                guard !working.isEmpty else { continue }
                var best = 0
                for set in working {
                    let effective = LoadMath.effectiveWeightGrams(
                        addedGrams: set.weightGrams,
                        equipment: workoutExercise.equipment,
                        bodyweightGrams: workout.bodyweightGrams)
                    best = max(best, ProgressEngine.e1RMGrams(
                        weightGrams: effective, reps: set.reps))
                }
                byExerciseID[workoutExercise.exerciseID, default: []].append(
                    HistoricalExerciseReference(
                        workoutID: workout.id,
                        startedAt: workout.startedAt,
                        gymID: workout.gymID,
                        workoutExercise: workoutExercise,
                        isSupersetted: supersettedIDs.contains(workoutExercise.id),
                        bestE1RMGrams: best))
            }
        }
        let built = HistoryReferenceIndex(byExerciseID: byExerciseID,
                                          gymByWorkoutID: gymByWorkoutID)
        historyReferenceIndex = built
        return built
    }

    private func invalidateHistoryReferenceIndex() {
        historyReferenceIndex = nil
    }

    // MARK: Motivation context (between-exercise quotes)

    /// Reads the lifter's situation for a between-exercise line: a long layoff,
    /// short sleep, low readiness, or a session that's grinding — else just push.
    func motivationContext() -> MotivationContext {
        guard let workout = activeWorkout else { return .push }

        // Comeback: > 14 days since the last finished, non-casual workout.
        if let prevEnd = lastFinishedWorkoutEnd(before: workout),
           workout.startedAt.timeIntervalSince(prevEnd) > 14 * 86_400 {
            return .comeback
        }

        // A cut reframes the whole session — its lines also cover low-energy days.
        if workout.phase == .cutting { return .cutting }

        // Sleep / readiness (Oura), keyed to the workout's day.
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let key = cal.dateKey(for: workout.startedAt)
        var descriptor = FetchDescriptor<SleepDay>(predicate: #Predicate { $0.dateKey == key })
        descriptor.fetchLimit = 1
        if let sleep = (try? context.fetch(descriptor))?.first {
            if let score = sleep.sleepScore, score < 60 { return .lowSleep }
            if let readiness = sleep.readinessScore, readiness < 60 { return .offDay }
        }

        // The session itself is grinding — majority of scored sets down vs last time.
        if isSessionUnderperforming(workout) { return .offDay }
        return .push
    }

    private func lastFinishedWorkoutEnd(before workout: Workout) -> Date? {
        let descriptor = FetchDescriptor<Workout>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        let workouts = (try? context.fetch(descriptor)) ?? []
        for candidate in workouts
        where candidate.deletedAt == nil && candidate.endedAt != nil && !candidate.isCasual
            && candidate.id != workout.id && candidate.startedAt < workout.startedAt {
            return candidate.endedAt
        }
        return nil
    }

    private func isSessionUnderperforming(_ workout: Workout) -> Bool {
        var scored = 0, down = 0
        for we in workout.orderedExercises {
            let refs = previousSets(exerciseID: we.exerciseID, excluding: workout.id)
            let working = we.orderedSets.filter { !$0.isWarmup }
            for (index, set) in working.enumerated() where index < refs.count {
                scored += 1
                let e1RM = ProgressEngine.e1RMGrams(
                    weightGrams: LoadMath.effectiveWeightGrams(addedGrams: set.weightGrams, equipment: we.equipment, bodyweightGrams: workout.bodyweightGrams),
                    reps: set.reps)
                let ref = refs[index]
                let refE1RM = ProgressEngine.e1RMGrams(
                    weightGrams: LoadMath.effectiveWeightGrams(addedGrams: ref.weightGrams, equipment: ref.workoutExercise?.equipment ?? we.equipment, bodyweightGrams: ref.workoutExercise?.workout?.bodyweightGrams ?? workout.bodyweightGrams),
                    reps: ref.reps)
                if e1RM < refE1RM { down += 1 }
            }
        }
        return scored >= 2 && down * 2 > scored
    }

    // MARK: Off the record (item 6 — casual toggle)

    /// Change the scanner chassis + voice for this workout only. The global Power-tab
    /// selection and the source routine stay untouched, which makes an in-session switch
    /// reversible and keeps the next planned workout predictable.
    func setPatron(_ patron: CharacterKey) {
        guard unlockedPatronsFromLedger().contains(patron),
              let workout = activeWorkout,
              workout.patron != patron else { return }
        workout.patron = patron
        touchAndSave(workout)
        Haptics.selection()
    }

    /// Flip the active workout's casual flag under the standard sync rules. Turning
    /// on is confirmed by the caller; turning off is silent.
    func setCasual(_ isCasual: Bool) {
        guard let workout = activeWorkout, workout.isCasual != isCasual else { return }
        workout.isCasual = isCasual
        touchAndSave(workout)
        Haptics.selection()
    }

    /// In rotation mode, completing the routine that was "next up" advances the split
    /// pointer to the next routine (day-agnostic). Off-rotation workouts don't advance.
    private func advanceRotationIfNeeded(finished workout: Workout) {
        guard settings.scheduleMode == .rotation, let routineID = workout.routineID else { return }
        let all = (try? context.fetch(FetchDescriptor<Routine>(
            predicate: #Predicate { $0.deletedAt == nil && !$0.isArchived }))) ?? []
        let active = Scheduling.orderedActive(all)
        guard !active.isEmpty else { return }
        // Only advance when the completed workout WAS the routine the cursor pointed at;
        // then move the identity cursor to the next routine in order (wrapping).
        guard Scheduling.nextRoutine(all, settings: settings)?.id == routineID,
              let idx = active.firstIndex(where: { $0.id == routineID }) else { return }
        settings.rotationRoutineID = active[(idx + 1) % active.count].id.uuidString
        // Finishing the LAST routine of the cycle wraps the cursor to the top — a full
        // lap of the split. Home shows a one-shot gold seal banner for it.
        if active.count > 1, idx == active.count - 1 {
            rotationCycleSealed = true
        }
    }

    /// One-shot "full rotation lap" flag — set when the cycle wraps, cleared when the
    /// user acknowledges home's seal banner. Deliberately in-memory: the hype is for
    /// the moment, not a persistent badge.
    public private(set) var rotationCycleSealed = false

    public func acknowledgeRotationSeal() {
        rotationCycleSealed = false
    }

    // MARK: Commentary persona (domain-routed patron voice)

    /// Whose voice narrates this session's Power Scan recap. Cast law: patrons only
    /// REACT inside their badge domain, and only once AWAKENED — a sealed patron is
    /// never voiced, so every branch is gated on `progression.unlockedPatrons` and
    /// falls through to Vego, who walks with the lifter from the first scan.
    ///
    /// Priority mirrors how loud the headline is: a long layoff reframes the whole
    /// session (Zyn) before any tally; then a freshly-minted badge routes to its
    /// owner; then the softer domain signals for events that didn't happen to mint a
    /// new badge (trained rested → Luma, a streak-extending day → Nyra, a goal met →
    /// Torren, reaching for new lifts → Gosi).
    private func commentaryPersona(for workout: Workout, newBadges: [String],
                                   completedGoalCount: Int) -> CharacterKey {
        let awake = progression.unlockedPatrons
        func ready(_ patron: CharacterKey) -> Bool { awake.contains(patron) }

        // New workouts carry an explicit operator chosen before or during the session.
        // Keep the older domain-routing rules below for migration-era rows whose raw
        // value is nil; they preserve historical behavior without overriding a choice.
        if let raw = workout.patronKeyRaw,
           let selected = CharacterKey(rawValue: raw), ready(selected) {
            return selected
        }

        // A comeback after 21+ days is the biggest story in the room — Zyn owns the return.
        if let prevEnd = lastFinishedWorkoutEnd(before: workout),
           workout.startedAt.timeIntervalSince(prevEnd) >= 21 * 86_400, ready(.zyn) {
            return .zyn
        }

        // A new badge is the loudest thing the scanner prints — route to its owner.
        // Sorted for a stable pick; a Vego badge (a plain PR) falls through so a softer
        // domain signal can still speak.
        for key in newBadges.sorted() {
            if let patron = PatronUnlocks.patron(forBadgeKey: key), patron != .vego, ready(patron) {
                return patron
            }
        }

        // No badge this time — the softer domain signals, in cast order.
        if workout.restedSurge, ready(.luma) { return .luma }                       // trained rested
        if distinctTrainingDaysThisWeek(including: workout) >= 3, ready(.nyra) { return .nyra }
        if completedGoalCount > 0, ready(.torren) { return .torren }                 // a goal fell today
        if newExerciseCount(in: workout) >= 2, ready(.gosi) { return .gosi }         // reached for new lifts

        return .vego
    }

    /// Distinct calendar days with a finished, non-casual workout in the ISO week of
    /// `workout` (this session included) — the streak-extending "3rd day" signal.
    private func distinctTrainingDaysThisWeek(including workout: Workout) -> Int {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        guard let week = cal.dateInterval(of: .weekOfYear, for: workout.startedAt) else { return 1 }
        let workouts = (try? context.fetch(FetchDescriptor<Workout>())) ?? []
        var days = Set<Int>()
        for w in workouts
        where w.deletedAt == nil && w.endedAt != nil && !w.isCasual && week.contains(w.startedAt) {
            days.insert(cal.dateKey(for: w.startedAt))
        }
        days.insert(cal.dateKey(for: workout.startedAt))   // count this session even if the fetch lagged
        return days.count
    }

    /// How many of this workout's exercises had no prior finished, non-casual history —
    /// the "first-of-many-new-exercises" breadth signal (Gosi's domain).
    private func newExerciseCount(in workout: Workout) -> Int {
        var count = 0
        for we in workout.orderedExercises where we.deletedAt == nil {
            if previousSets(exerciseID: we.exerciseID, excluding: workout.id).isEmpty { count += 1 }
        }
        return count
    }

    public func finishWorkout() {
        guard let workout = activeWorkout else { return }
        // Prune exercises opened but never logged into — they'd clutter history and
        // the recap with empty entries.
        for we in workout.orderedExercises where we.orderedSets.isEmpty {
            we.deletedAt = .now
            we.updatedAt = .now
            we.needsPush = true
        }
        let plBefore = progression.snapshotPowerLevel
        let ssBefore = progression.snapshot?.strengthScore ?? 0
        let wvlBefore = progression.snapshot?.weeklyVolumeLb ?? 0
        let cmBefore = progression.snapshot?.consistencyMultiplier ?? 1.0
        // Goals not yet complete BEFORE this workout's recompute — anything in this
        // set that evaluates complete afterwards was completed BY this workout.
        let openGoalsBefore = openGoals()

        // Seal the workout FIRST and require the write to land. If it fails, keep the
        // session presented so the write-fault banner offers retrySave — do NOT credit
        // PL/XP/badges or present the summary against a workout whose endedAt never
        // persisted (which resumeOngoingWorkoutIfAny would otherwise resurrect).
        workout.endedAt = .now
        workout.updatedAt = .now
        workout.needsPush = true
        guard persist() else { return }
        // This sealed session becomes the reference for the next workout. Drop the
        // session-scoped index now; any finish-time narration still excludes this
        // workout explicitly, while the next session rebuilds with it included.
        invalidateHistoryReferenceIndex()
        advanceRotationIfNeeded(finished: workout)

        // Cast collapse: the ceiling-break stage now keys off the USER's Forms
        // ladder (a pure function of PL) — tierBefore/After carry form INDICES.
        let formBefore = UserForm.form(forPL: plBefore).index

        let badgesBefore = earnedBadgeKeys()
        // Stamp goals this workout completed (completedAt/updatedAt/needsPush) — the
        // evaluator honors completedAt, and goal-completion badges require the stamp
        // to exist before reconciliation. This ordering lets finish run one complete
        // history pass instead of recomputing once before and once after goal stamps.
        let completedGoals = stampCompletedGoals(among: openGoalsBefore)
        progression.recompute(context: context)
        let badgesAfter = earnedBadgeKeys()
        let newBadges = badgesAfter.subtracting(badgesBefore).sorted()
        let formAfter = UserForm.form(forPL: progression.snapshotPowerLevel).index
        let xpEarned: [CharacterKey: Int] = [:]   // the XP economy is gone

        // Net vs previous same-exercise sessions (workout-level rollup). Casual
        // ("off the record") workouts skip net computation entirely — no nets of
        // their own, never a baseline for another workout.
        let isCasual = workout.isCasual
        let netReps: Int
        let netVolumeGrams: Int
        let netIsNew: Bool
        if isCasual {
            netReps = 0
            netVolumeGrams = 0
            netIsNew = false
        } else {
            let samples = SampleExtractor.setSamples(context: context)
            let net = ProgressEngine.workoutNet(samples: samples, workoutID: workout.id)
            netReps = net.reps
            netVolumeGrams = net.volumeGrams
            netIsNew = net.isNew
        }

        // An explicitly selected workout patron owns its scanner AND its voice, even
        // off the record. Migration-era casual rows have no saved operator, so they
        // retain the original Vego fallback.
        let persona: CharacterKey = isCasual && workout.patronKeyRaw == nil
            ? .vego
            : commentaryPersona(for: workout, newBadges: newBadges,
                                completedGoalCount: completedGoals.count)

        let facts = CommentaryFacts(
            title: workout.title,
            netReps: netReps,
            netVolumeGrams: netVolumeGrams,
            netIsNew: netIsNew,
            newBadgeCount: newBadges.count,
            powerLevelDelta: progression.snapshotPowerLevel - plBefore,
            isCasual: isCasual,
            phase: workout.phase,   // so the line reframes a cut dip / maintain hold, never shames it
            persona: persona        // routes to an awakened patron in their domain
        )
        let (commentary, source) = CommentaryFallback.generate(facts: facts)

        let insight = AIInsight(kind: .postWorkout, periodStart: workout.startedAt,
                                periodEnd: workout.endedAt ?? .now, workoutID: workout.id,
                                body: commentary, source: source)
        context.insert(insight)
        persist()

        let duration = Int((workout.endedAt ?? .now).timeIntervalSince(workout.startedAt)) - workout.pausedSeconds

        completedSummary = WorkoutSummaryData(
            id: workout.id,
            title: workout.title,
            durationSeconds: max(0, duration),
            powerLevelBefore: plBefore,
            powerLevelAfter: progression.snapshotPowerLevel,
            tierBefore: formBefore,
            tierAfter: formAfter,
            netReps: netReps,
            netVolumeGrams: netVolumeGrams,
            netIsNew: netIsNew,
            newBadgeKeys: newBadges,
            xpEarned: xpEarned,
            commentary: commentary,
            commentarySource: source,
            isCasual: isCasual,
            domainRaw: workout.domainRaw,
            strengthScoreBefore: ssBefore,
            strengthScoreAfter: progression.snapshot?.strengthScore ?? ssBefore,
            weeklyVolumeLbBefore: wvlBefore,
            weeklyVolumeLbAfter: progression.snapshot?.weeklyVolumeLb ?? wvlBefore,
            consistencyBefore: cmBefore,
            consistencyAfter: progression.snapshot?.consistencyMultiplier ?? cmBefore,
            didQualify: workoutQualifies(workout),
            surgeActive: workout.restedSurge,
            completedGoalTitles: completedGoals,
            phase: workout.phase
        )
        activeWorkout = nil
        // Keep the workout cover PRESENTED — the summary sheet slides up over it
        // (presented from ActiveWorkoutView), so Home never flashes in the gap between
        // the cover dismissing and the sheet appearing. dismissSummary() closes the
        // cover once the ritual's Done.
        clearRest(didComplete: false)
        Haptics.success()
    }

    // MARK: Receipt inputs (qualification + goal completion)

    /// Live read for the session top bar's FINISH affordance: does the CURRENT active
    /// workout already clear the qualifying bar (min effective in-band sets + min
    /// duration, measured against now)? Same authoritative check the receipt runs, so
    /// the filled-green FINISH promise matches the scan the summary will actually report.
    public var activeWorkoutQualifies: Bool {
        guard let workout = activeWorkout else { return false }
        return workoutQualifies(workout)
    }

    /// Whether this workout clears the qualifying bar the scanner advertises
    /// (min effective sets in the rep band + min duration) — so a +0 receipt can
    /// say WHY instead of staying silent. Uses the same config thresholds as
    /// HowPowerWorksView; the engine's full anti-cheese rules stay authoritative
    /// for scoring, this is the receipt's plain-language check.
    private func workoutQualifies(_ workout: Workout) -> Bool {
        guard let config = progression.config else { return true }
        let activeSeconds = max(0, Int((workout.endedAt ?? .now)
            .timeIntervalSince(workout.startedAt)) - workout.pausedSeconds)
        let minutes = activeSeconds / 60
        guard minutes >= config.qualifyingWorkout.minDurationMinutes else { return false }
        let band = config.effectiveSet.minReps ... config.effectiveSet.maxReps
        let effectiveish = workout.orderedExercises
            .filter { $0.deletedAt == nil }
            .flatMap { $0.orderedSets }
            .filter { !$0.isWarmup && band.contains($0.reps) }
            .count
        return effectiveish >= config.qualifyingWorkout.minEffectiveSets
    }

    /// Active, uncompleted goals (the "before" set for completion detection).
    private func openGoals() -> [Goal] {
        let descriptor = FetchDescriptor<Goal>(
            predicate: #Predicate { $0.deletedAt == nil && $0.isActive && $0.completedAt == nil },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Evaluate the given open goals against the post-workout data; stamp any that
    /// are now complete (completedAt + sync discipline) and return their titles.
    private func stampCompletedGoals(among goals: [Goal]) -> [String] {
        guard !goals.isEmpty else { return [] }
        let setSamples = SampleExtractor.setSamples(context: context)
        let workoutSamples = SampleExtractor.workoutSamples(context: context)
        var titles: [String] = []
        for goal in goals {
            let sample = GoalSample(id: goal.id, kind: goal.kind, targetValue: goal.targetValue,
                                    exerciseID: goal.exerciseID, startDate: goal.startDate,
                                    endDate: goal.endDate, isActive: goal.isActive,
                                    completedAt: goal.completedAt, createdAt: goal.createdAt)
            let progress = GoalEvaluator.progress(goal: sample, setSamples: setSamples,
                                                  workoutSamples: workoutSamples,
                                                  calendar: canonicalProgressionCalendar,
                                                  asOf: .now)
            guard progress.isComplete else { continue }
            goal.completedAt = .now
            goal.isActive = false
            goal.updatedAt = .now
            goal.needsPush = true
            titles.append(goalTitle(goal))
        }
        if !titles.isEmpty { persist() }
        return titles
    }

    private func goalTitle(_ goal: Goal) -> String {
        switch goal.kind {
        case .frequency: "Workouts / week"
        case .prTarget: goal.exerciseNameSnapshot.map { "1RM · \($0)" } ?? "One-rep max"
        case .volumeTarget: "Volume target"
        }
    }

    public func cancelWorkout() {
        guard let workout = activeWorkout else { return }
        workout.deletedAt = .now
        touchAndSave(workout)
        activeWorkout = nil
        isPresentingWorkout = false
        clearRest(didComplete: false)
    }

    // MARK: Helpers

    /// Resolve the Exercise row behind a loose `exerciseID` reference (public so
    /// session views can surface Exercise-level fields like the machine setup).
    public func fetchExercise(id: UUID) -> Exercise? {
        var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    private func earnedBadgeKeys() -> Set<String> {
        let awards = (try? context.fetch(FetchDescriptor<BadgeAward>())) ?? []
        return Set(awards.filter { $0.deletedAt == nil }.map(\.badgeKey))
    }

    @discardableResult
    private func touchAndSave(_ workout: Workout) -> Bool {
        workout.updatedAt = .now
        workout.needsPush = true
        let saved = persist()
        if saved, workout.endedAt != nil {
            invalidateHistoryReferenceIndex()
        }
        return saved
    }

    /// Save, surfacing failures instead of swallowing them (the old `try? save()` let
    /// the rest timer start and the ceremony play while nothing persisted). Sets
    /// `saveFault` on failure; a good save clears it. The banner offers a retry.
    @discardableResult
    private func persist() -> Bool {
        do {
            try context.save()
            if saveFault { saveFault = false }
            return true
        } catch {
            #if DEBUG
            print("⚠️ SwiftData save failed:", error)
            #endif
            saveFault = true
            return false
        }
    }

    /// Retry the last failed save (from the write-fault banner).
    public func retrySave() { persist() }
}

// MARK: - Set readback payload

enum ReadbackBaselineReason: Equatable {
    case noReference
    /// Paired now vs unpaired in the reference session, or the inverse. The first
    /// session in a new context calibrates instead of reporting an artificial loss.
    case supersetContextChanged
}

/// A logged set's comparison against the reference set at the same slot.
///
/// Per-set SCORING is driven by `e1RMDeltaGrams` — the single combined number that
/// prices the weight↔reps trade (a rep is worth ~w/(30+r) on the bar). The raw
/// `weightDeltaGrams`/`repsDelta` are kept only as human-readable narration chips.
/// `nil` deltas with `isBaseline == true` mean there was no reference to compare.
struct SetReadback: Equatable {
    let weightDeltaGrams: Int?
    let repsDelta: Int?
    let isBaseline: Bool
    /// This set's estimated 1RM (rep-capped Epley) — the per-set "output" scalar.
    let e1RMGrams: Int
    /// The reference set's e1RM; nil when baseline.
    let referenceE1RMGrams: Int?
    /// e1RMGrams − referenceE1RMGrams; nil when baseline. The scoring signal.
    let e1RMDeltaGrams: Int?
    /// This set's e1RM strictly exceeds the best PRIOR e1RM for this exercise
    /// (finished, non-casual, non-warmup sets). Drives the crit / gold PR moment.
    let isPersonalBest: Bool
    let baselineReason: ReadbackBaselineReason?

    init(weightDeltaGrams: Int?, repsDelta: Int?, isBaseline: Bool,
         e1RMGrams: Int, referenceE1RMGrams: Int?, e1RMDeltaGrams: Int?,
         isPersonalBest: Bool, baselineReason: ReadbackBaselineReason? = nil) {
        self.weightDeltaGrams = weightDeltaGrams
        self.repsDelta = repsDelta
        self.isBaseline = isBaseline
        self.e1RMGrams = e1RMGrams
        self.referenceE1RMGrams = referenceE1RMGrams
        self.e1RMDeltaGrams = e1RMDeltaGrams
        self.isPersonalBest = isPersonalBest
        self.baselineReason = baselineReason
    }
}
