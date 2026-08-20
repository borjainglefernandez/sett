import Foundation
import SwiftData

// MARK: - Periods & buckets

public enum Period: String, CaseIterable, Sendable, Identifiable {
    case week, month, year
    public var id: String { rawValue }
}

/// A strict calendar bucket (ISO week / month / year) in the user's calendar.
public struct BucketKey: Hashable, Sendable, Comparable {
    public let period: Period
    /// week: yearForWeekOfYear*100+weekOfYear · month: year*100+month · year: year
    public let ordinal: Int

    public init(period: Period, ordinal: Int) {
        self.period = period
        self.ordinal = ordinal
    }

    public static func < (lhs: BucketKey, rhs: BucketKey) -> Bool { lhs.ordinal < rhs.ordinal }
}

// MARK: - Samples (Sendable value snapshots of the store; engines never touch @Model)

public struct SetSample: Sendable, Hashable {
    public let exerciseID: UUID
    public let muscle: Muscle
    /// Optional secondary muscle the movement also trains — earns FRACTIONAL weekly
    /// volume credit (see `WeeklyHardSets.secondaryCredit`). nil ⇒ isolation.
    public let secondaryMuscle: Muscle?
    public let weightGrams: Int
    public let reps: Int
    public let isWarmup: Bool
    public let completedAt: Date
    public let workoutID: UUID
    /// Set belongs to an "off the record" workout — excluded from net-progress only.
    public let isCasual: Bool
    /// Set belongs to a workout started with the rested surge armed (first qualifying
    /// session after a full rest day). The engine weights its volume by the config's
    /// surge multiplier while it sits in the volume window; display sums ignore it.
    public let isRestedSurge: Bool

    public init(exerciseID: UUID, muscle: Muscle, secondaryMuscle: Muscle? = nil,
                weightGrams: Int, reps: Int,
                isWarmup: Bool, completedAt: Date, workoutID: UUID, isCasual: Bool = false,
                isRestedSurge: Bool = false) {
        self.exerciseID = exerciseID
        self.muscle = muscle
        self.secondaryMuscle = secondaryMuscle
        self.weightGrams = weightGrams
        self.reps = reps
        self.isWarmup = isWarmup
        self.completedAt = completedAt
        self.workoutID = workoutID
        self.isCasual = isCasual
        self.isRestedSurge = isRestedSurge
    }
}

public struct WorkoutSample: Sendable, Hashable {
    public let id: UUID
    public let title: String
    public let startedAt: Date
    public let endedAt: Date?
    /// Time spent paused during the wall-clock session. Qualification uses active
    /// training time (`endedAt - startedAt - pausedSeconds`) so correcting a timer or
    /// taking a long pause cannot manufacture a qualifying workout.
    public let pausedSeconds: Int
    public let bodyweightGrams: Int?
    public let routineID: UUID?
    /// "Off the record" / casual workout — excluded from net-progress only.
    public let isCasual: Bool
    /// True when this session started after a full rest day and banked the rested
    /// surge. Kept on the workout sample as well as its sets so recovery badges can
    /// count sessions without re-inferring the flag from individual rows.
    public let isRestedSurge: Bool
    /// Training intent stamped when the workout starts. Keeping it on the immutable
    /// sample lets phase-discipline badges replay history without reading live settings.
    public let phase: TrainingPhase

    public init(id: UUID, title: String, startedAt: Date, endedAt: Date?,
                pausedSeconds: Int = 0, bodyweightGrams: Int?, routineID: UUID?, isCasual: Bool = false,
                isRestedSurge: Bool = false, phase: TrainingPhase = .maintaining) {
        self.id = id
        self.title = title
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.pausedSeconds = max(0, pausedSeconds)
        self.bodyweightGrams = bodyweightGrams
        self.routineID = routineID
        self.isCasual = isCasual
        self.isRestedSurge = isRestedSurge
        self.phase = phase
    }
}

public struct SleepSample: Sendable, Hashable {
    public let dateKey: Int
    public let sleepScore: Int?
    public let totalSleepSeconds: Int?

    public init(dateKey: Int, sleepScore: Int?, totalSleepSeconds: Int?) {
        self.dateKey = dateKey
        self.sleepScore = sleepScore
        self.totalSleepSeconds = totalSleepSeconds
    }
}

public struct GoalSample: Sendable, Hashable {
    public let id: UUID
    public let kind: GoalKind
    public let targetValue: Int
    public let exerciseID: UUID?
    public let startDate: Date
    public let endDate: Date?
    public let isActive: Bool
    public let completedAt: Date?
    public let createdAt: Date

    public init(id: UUID, kind: GoalKind, targetValue: Int, exerciseID: UUID?,
                startDate: Date, endDate: Date?, isActive: Bool, completedAt: Date?, createdAt: Date) {
        self.id = id
        self.kind = kind
        self.targetValue = targetValue
        self.exerciseID = exerciseID
        self.startDate = startDate
        self.endDate = endDate
        self.isActive = isActive
        self.completedAt = completedAt
        self.createdAt = createdAt
    }
}

// MARK: - Engine outputs

public struct NetSummary: Sendable, Hashable {
    public let reps: Int
    /// Volume load delta in gram·reps.
    public let volumeGrams: Int
    /// True when the previous bucket had no sets — UI shows "NEW", not "+everything".
    public let isNew: Bool

    public init(reps: Int, volumeGrams: Int, isNew: Bool) {
        self.reps = reps
        self.volumeGrams = volumeGrams
        self.isNew = isNew
    }
}

public struct GoalProgress: Sendable, Hashable {
    public let goalID: UUID
    /// 0.0…1.0 for ring display.
    public let fraction: Double
    public let currentValue: Int
    public let targetValue: Int
    public let isComplete: Bool

    public init(goalID: UUID, fraction: Double, currentValue: Int, targetValue: Int, isComplete: Bool) {
        self.goalID = goalID
        self.fraction = fraction
        self.currentValue = currentValue
        self.targetValue = targetValue
        self.isComplete = isComplete
    }
}

// MARK: - Sample extraction (main-actor bridge from SwiftData to Sendable inputs)

@MainActor
// MARK: - Effective load (bodyweight exercises add the lifter's bodyweight)

public enum LoadMath {
    /// Fallback bodyweight when a workout has no scale reading — a neutral adult mass
    /// (~176 lb) so a pull-up is never scored as 0 output.
    nonisolated public static let defaultBodyweightGrams = 80_000

    /// The effective load an exercise moved: bodyweight equipment adds the lifter's
    /// bodyweight to the added weight (so pull-ups/dips/weighted dips score real
    /// output); everything else is the added weight unchanged.
    nonisolated public static func effectiveWeightGrams(addedGrams: Int, equipment: Equipment,
                                                        bodyweightGrams: Int?) -> Int {
        guard equipment == .bodyweight else { return addedGrams }
        return addedGrams + (bodyweightGrams ?? defaultBodyweightGrams)
    }
}

public struct HistorySamples: Sendable, Hashable {
    public let sets: [SetSample]
    public let workouts: [WorkoutSample]

    public init(sets: [SetSample], workouts: [WorkoutSample]) {
        self.sets = sets
        self.workouts = workouts
    }
}

public enum SampleExtractor {
    /// Extract set and workout values while faulting the Workout relationship graph
    /// once. Reconciliation and dashboards should prefer this combined entry point.
    public static func historySamples(context: ModelContext) -> HistorySamples {
        let workouts = (try? context.fetch(FetchDescriptor<Workout>())) ?? []
        var setSamples: [SetSample] = []
        var workoutSamples: [WorkoutSample] = []
        for workout in workouts where workout.deletedAt == nil && workout.endedAt != nil {
            workoutSamples.append(WorkoutSample(
                id: workout.id, title: workout.title, startedAt: workout.startedAt,
                endedAt: workout.endedAt, pausedSeconds: workout.pausedSeconds,
                bodyweightGrams: workout.bodyweightGrams, routineID: workout.routineID,
                isCasual: workout.isCasual, isRestedSurge: workout.restedSurge,
                phase: workout.phase))
            for we in workout.exercises where we.deletedAt == nil {
                for set in we.sets where set.deletedAt == nil {
                    // Effective load: a bodyweight exercise adds the lifter's bodyweight,
                    // so pull-ups/dips score real output instead of 0.
                    let effective = LoadMath.effectiveWeightGrams(
                        addedGrams: set.weightGrams, equipment: we.equipment,
                        bodyweightGrams: workout.bodyweightGrams)
                    setSamples.append(SetSample(
                        exerciseID: we.exerciseID,
                        muscle: we.muscle,
                        secondaryMuscle: we.secondaryMuscle,
                        weightGrams: effective,
                        reps: set.reps,
                        isWarmup: set.isWarmup,
                        completedAt: set.completedAt,
                        workoutID: workout.id,
                        isCasual: workout.isCasual,
                        isRestedSurge: workout.restedSurge
                    ))
                }
            }
        }
        return HistorySamples(
            sets: setSamples.sorted(by: setSampleComesBefore),
            workouts: workoutSamples.sorted(by: workoutSampleComesBefore))
    }

    /// All non-deleted sets from finished, non-deleted workouts.
    public static func setSamples(context: ModelContext) -> [SetSample] {
        historySamples(context: context).sets
    }

    public static func workoutSamples(context: ModelContext) -> [WorkoutSample] {
        historySamples(context: context).workouts
    }

    public static func sleepSamples(context: ModelContext) -> [SleepSample] {
        let days = (try? context.fetch(FetchDescriptor<SleepDay>())) ?? []
        return days.map { SleepSample(dateKey: $0.dateKey, sleepScore: $0.sleepScore,
                                      totalSleepSeconds: $0.totalSleepSeconds) }
            .sorted { $0.dateKey < $1.dateKey }
    }

    public static func goalSamples(context: ModelContext) -> [GoalSample] {
        let goals = (try? context.fetch(FetchDescriptor<Goal>())) ?? []
        return goals.filter { $0.deletedAt == nil }.map {
            GoalSample(id: $0.id, kind: $0.kind, targetValue: $0.targetValue,
                       exerciseID: $0.exerciseID, startDate: $0.startDate, endDate: $0.endDate,
                       isActive: $0.isActive, completedAt: $0.completedAt, createdAt: $0.createdAt)
        }.sorted {
            if $0.createdAt != $1.createdAt { return $0.createdAt > $1.createdAt }
            return $0.id.uuidString < $1.id.uuidString
        }
    }

    /// Total ordering used anywhere raw set samples enter a deterministic engine pass.
    public nonisolated static func setSampleComesBefore(_ lhs: SetSample,
                                                        _ rhs: SetSample) -> Bool {
        if lhs.completedAt != rhs.completedAt { return lhs.completedAt < rhs.completedAt }
        if lhs.workoutID != rhs.workoutID { return lhs.workoutID.uuidString < rhs.workoutID.uuidString }
        if lhs.exerciseID != rhs.exerciseID { return lhs.exerciseID.uuidString < rhs.exerciseID.uuidString }
        if lhs.weightGrams != rhs.weightGrams { return lhs.weightGrams < rhs.weightGrams }
        return lhs.reps < rhs.reps
    }

    /// Date ties are common after imports; UUID is the durable final tie-breaker.
    public nonisolated static func workoutSampleComesBefore(_ lhs: WorkoutSample,
                                                            _ rhs: WorkoutSample) -> Bool {
        if lhs.startedAt != rhs.startedAt { return lhs.startedAt < rhs.startedAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}

// MARK: - Date helpers shared by engines

public extension Calendar {
    /// The single week/day calendar used by progression, goals and streaks. Its time
    /// zone is explicit so a persisted home zone can keep historical buckets stable
    /// while the device travels.
    static func settISO(timeZone: TimeZone = .current) -> Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = timeZone
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    /// dateKey (yyyyMMdd) for sleep pairing, in this calendar's time zone.
    func dateKey(for date: Date) -> Int {
        let c = dateComponents([.year, .month, .day], from: date)
        return (c.year ?? 0) * 10000 + (c.month ?? 0) * 100 + (c.day ?? 0)
    }

    /// Stable persisted key for a local ISO week.
    func isoWeekKey(for date: Date) -> String {
        let c = dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return String(format: "%04d-%02d", c.yearForWeekOfYear ?? 0, c.weekOfYear ?? 0)
    }

    /// Rebuild the start of a persisted `yyyy-WW` ISO-week key.
    func dateFromISOWeekKey(_ key: String) -> Date? {
        let pieces = key.split(separator: "-", omittingEmptySubsequences: false)
        guard pieces.count == 2, let year = Int(pieces[0]), let week = Int(pieces[1]),
              (1...53).contains(week) else { return nil }
        var components = DateComponents()
        components.calendar = self
        components.timeZone = timeZone
        components.yearForWeekOfYear = year
        components.weekOfYear = week
        components.weekday = firstWeekday
        guard let date = date(from: components) else { return nil }
        return dateInterval(of: .weekOfYear, for: date)?.start
    }
}
