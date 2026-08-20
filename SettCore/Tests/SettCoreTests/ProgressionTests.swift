import Foundation
import SwiftData
import Testing
@testable import SettCore

// MARK: - Fixed clock & calendar (never Date.now for engine inputs)

/// Gregorian, Monday-first, ISO-style week rule, pinned to Madrid — the app's convention.
private func madridCalendar() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
    cal.firstWeekday = 2
    cal.minimumDaysInFirstWeek = 4
    return cal
}

private func date(_ year: Int, _ month: Int, _ day: Int,
                  _ hour: Int = 12, _ minute: Int = 0) -> Date {
    var c = DateComponents()
    c.year = year
    c.month = month
    c.day = day
    c.hour = hour
    c.minute = minute
    return madridCalendar().date(from: c)!
}

// MARK: - Sample builders

private let benchID = UUID()
private let rowID = UUID()

private func workout(_ id: UUID, start: Date, minutes: Int = 60,
                     title: String = "Workout", routineID: UUID? = nil) -> WorkoutSample {
    WorkoutSample(id: id, title: title, startedAt: start,
                  endedAt: start.addingTimeInterval(Double(minutes) * 60),
                  bodyweightGrams: nil, routineID: routineID)
}

/// `count` identical working sets starting 5 minutes into the workout, 5 minutes apart.
private func sets(_ exerciseID: UUID, muscle: Muscle, grams: Int, reps: Int,
                  count: Int, workout: WorkoutSample) -> [SetSample] {
    (0..<count).map { index in
        SetSample(exerciseID: exerciseID, muscle: muscle, weightGrams: grams, reps: reps,
                  isWarmup: false,
                  completedAt: workout.startedAt.addingTimeInterval(Double(300 + index * 300)),
                  workoutID: workout.id)
    }
}

private func input(workouts: [WorkoutSample], sets: [SetSample],
                   sleep: [SleepSample] = [], goals: [GoalSample] = [],
                   previousPeakPL: Int = 0) -> ProgressionInput {
    ProgressionInput(sets: sets, workouts: workouts, sleep: sleep, goals: goals,
                     previousPeakPL: previousPeakPL,
                     firstWorkoutDate: workouts.map(\.startedAt).min())
}

private func loadConfig() throws -> ProgressionConfig {
    try ProgressionConfig.load()
}

// MARK: - Design-doc week-1 worked example

@Suite("ProgressionEngine — Power Level")
struct PowerLevelTests {

    /// New user, week 1, 2 workouts (chest + back), under the 12-day calibration.
    /// Bench 187.5 lb × 6 (e1RM 225 lb) × 8 sets; row 214.29 lb × 5 (e1RM 250 lb) × 8 sets.
    /// Qualification sees all eight; PL scoring retains the six-set-per-exercise cap.
    @Test("Week-1 worked example follows the bounded three-part formula")
    func week1Example() throws {
        let config = try loadConfig()
        let cal = madridCalendar()

        let wA = workout(UUID(), start: date(2025, 6, 2, 18))   // Monday
        let wB = workout(UUID(), start: date(2025, 6, 4, 18))   // Wednesday
        let allSets = sets(benchID, muscle: .chest, grams: 85_049, reps: 6, count: 8, workout: wA)
            + sets(rowID, muscle: .back, grams: 97_198, reps: 5, count: 8, workout: wB)
        let asOf = date(2025, 6, 5, 20)                          // Thursday, same week

        let snapshot = ProgressionEngine.compute(input: input(workouts: [wA, wB], sets: allSets),
                                                 config: config, calendar: cal, asOf: asOf)

        // SS = 225 + 250 = 475 lb; six scored sets per lift produce WVL 3,295 lb;
        // in-progress week already has 2 qualifying days -> streak 1.
        // The scouter is still CALIBRATING: only 2 of the 12 opening qualifying days
        // are logged, so the ramp is 2/12 and PL reads a small fraction of its
        // settled value — by design, so week one is a climb rather than a jackpot.
        // The exact formula is shared with the engine: strength core plus bounded
        // recent-work and consistency bonuses, then the 2/12 opening ramp.
        let expectedFactor = ProgressionEngine.consistencyFactor(
            streakWeeks: 1, config: config.powerLevel)
        let expectedPL = Int((ProgressionEngine.rawPowerLevel(
            strengthScoreLb: 475, weeklyVolumeLb: 3_295,
            consistencyFactor: expectedFactor,
            config: config.powerLevel) * (2.0 / 12.0)).rounded())
        #expect(snapshot.powerLevel == expectedPL)
        #expect(snapshot.strengthScore == 475)
        #expect(snapshot.weeklyVolumeLb == 3295)
        #expect(snapshot.streakWeeks == 1)
        #expect(abs(snapshot.consistencyMultiplier - expectedFactor) < 1e-9)
        #expect(abs(snapshot.openingRamp - 2.0 / 12.0) < 1e-9)
        #expect(snapshot.allTimePeakPL == snapshot.powerLevel)

        // Nyra now waits for the completed Active Week, so an in-progress opening
        // week does not award Ignition prematurely.
        #expect(!snapshot.badges.contains { $0.key == "ignition" })
        #expect(!snapshot.badges.contains { $0.key == "new_ceiling" })

        // Both workouts clear the new 8-set qualification floor while PL scoring
        // remains capped at six sets per exercise.
        // Nyra: no badge XP until this first Active Week closes.
        // Barok tonnage drip uses the same capped productive work.

        // Vexeth shows the FLOOR pre-seed — his real opening base is scaled off the
        // user by the store once enough qualifying days exist to scale from.
        #expect(snapshot.rivalPL == 2500)
        #expect(snapshot.rivalForm == 1)
    }

    @Test("No qualifying workouts -> PL 0 and rival at startPL")
    func emptyInput() throws {
        let config = try loadConfig()
        let snapshot = ProgressionEngine.compute(
            input: input(workouts: [], sets: []),
            config: config, calendar: madridCalendar(), asOf: date(2025, 6, 5))
        #expect(snapshot.powerLevel == 0)
        #expect(snapshot.badges.isEmpty)
        #expect(snapshot.rivalPL == 2500)
        #expect(snapshot.rivalForm == 1)
        // No training days -> nothing to plot.
        #expect(snapshot.powerLevelHistory.isEmpty)
    }

    @Test("Disabled strength regions do not lower the normalized score")
    func disabledRegionsDoNotPenalizeStrength() throws {
        let config = try loadConfig()
        let cal = madridCalendar()
        let asOf = date(2025, 6, 2, 20)

        let fullWorkout = workout(UUID(), start: date(2025, 6, 2, 18))
        let sixMuscles: [Muscle] = [
            .chest, .triceps, .biceps, .shoulders, .back, .quadriceps,
        ]
        let fullSets = sixMuscles.flatMap { muscle in
            sets(UUID(), muscle: muscle, grams: 50_000, reps: 5,
                 count: 3, workout: fullWorkout)
        }
        let full = ProgressionEngine.compute(
            input: input(workouts: [fullWorkout], sets: fullSets),
            config: config, calendar: cal, asOf: asOf)

        let scopedWorkout = workout(UUID(), start: date(2025, 6, 2, 18))
        let scopedSets = [Muscle.chest, .back, .quadriceps].flatMap { muscle in
            sets(UUID(), muscle: muscle, grams: 50_000, reps: 5,
                 count: 3, workout: scopedWorkout)
        }
        // Six valid tracked groups, but only three distinct scoring regions: one
        // push, one pull, and the combined lower-body bucket. Core is score-neutral.
        let tracked: Set<Muscle> = [
            .chest, .back, .core, .quadriceps, .hamstrings, .glutes,
        ]
        let disabledAt = cal.date(byAdding: .day, value: -91, to: asOf)!
        let removalDates: [Muscle: Date] = [
            .triceps: disabledAt, .biceps: disabledAt,
            .shoulders: disabledAt, .calves: disabledAt,
        ]
        let scopedInput = ProgressionInput(
            sets: scopedSets, workouts: [scopedWorkout], sleep: [], goals: [],
            previousPeakPL: 0, firstWorkoutDate: scopedWorkout.startedAt,
            trackedMuscleGroups: tracked, muscleUntrackedSince: removalDates)
        let scoped = ProgressionEngine.compute(
            input: scopedInput, config: config, calendar: cal, asOf: asOf)

        // Both lifters average the same e1RM in every region they train. Scaling the
        // enabled-region average to six makes their Strength Scores like-for-like.
        #expect(scoped.strengthScore == full.strengthScore)
        #expect(scoped.strengthScore > 0)
    }

    @Test("Strength scope waits through the 90-day anti-toggle window")
    func strengthScopeAntiToggleGrace() throws {
        let config = try loadConfig()
        let cal = madridCalendar()
        let asOf = date(2025, 6, 2, 20)
        let w = workout(UUID(), start: date(2025, 6, 2, 18))
        let samples = [Muscle.chest, .back, .quadriceps].flatMap { muscle in
            sets(UUID(), muscle: muscle, grams: 50_000, reps: 5, count: 3, workout: w)
        }
        let tracked: Set<Muscle> = [
            .chest, .back, .core, .quadriceps, .hamstrings, .glutes,
        ]
        func scoped(disabledDaysAgo: Int) -> ProgressionInput {
            let removed = cal.date(byAdding: .day, value: -disabledDaysAgo, to: asOf)!
            return ProgressionInput(
                sets: samples, workouts: [w], sleep: [], goals: [],
                previousPeakPL: 0, firstWorkoutDate: w.startedAt,
                trackedMuscleGroups: tracked,
                muscleUntrackedSince: [
                    .triceps: removed, .biceps: removed,
                    .shoulders: removed, .calves: removed,
                ])
        }

        let recent = ProgressionEngine.compute(
            input: scoped(disabledDaysAgo: 30), config: config,
            calendar: cal, asOf: asOf)
        let stable = ProgressionEngine.compute(
            input: scoped(disabledDaysAgo: 91), config: config,
            calendar: cal, asOf: asOf)

        // A settings change cannot spike PL immediately; once stable, the three
        // disabled empty regions leave the denominator together.
        #expect(stable.strengthScore == recent.strengthScore * 2)
    }

    @Test("Consistency keeps moving beyond week 20 with diminishing returns")
    func consistencyHasNoCeiling() throws {
        let config = try loadConfig()
        let cal = madridCalendar()
        let history = progressiveHistory(weeks: 24)
        let asOf = history.0.last!.endedAt!.addingTimeInterval(600)
        let snapshot = ProgressionEngine.compute(
            input: input(workouts: history.0, sets: history.1),
            config: config, calendar: cal, asOf: asOf)

        #expect(snapshot.streakWeeks == 24)
        let week20 = ProgressionEngine.consistencyFactor(streakWeeks: 20,
                                                         config: config.powerLevel)
        let week24 = ProgressionEngine.consistencyFactor(streakWeeks: 24,
                                                         config: config.powerLevel)
        let week25 = ProgressionEngine.consistencyFactor(streakWeeks: 25,
                                                         config: config.powerLevel)
        #expect(abs(snapshot.consistencyMultiplier - week24) < 0.000_001)
        #expect(week24 > week20)
        #expect(week25 > week24)
        #expect(week25 < 1 + config.powerLevel.maxConsistencyBonus)
    }

    @Test("powerLevelHistory: one point per training day, date-ordered, ends at live PL")
    func powerLevelHistoryShape() throws {
        let config = try loadConfig()
        let cal = madridCalendar()

        // Three qualifying days, TWO of them on the same calendar day (Monday) —
        // the same-day pair must collapse to one point, not two.
        let wMonAM = workout(UUID(), start: date(2025, 6, 2, 9))
        let wMonPM = workout(UUID(), start: date(2025, 6, 2, 18))
        let wWed = workout(UUID(), start: date(2025, 6, 4, 18))
        let wMon2 = workout(UUID(), start: date(2025, 6, 9, 18))   // next Monday
        let allSets =
            sets(benchID, muscle: .chest, grams: 85_049, reps: 6, count: 8, workout: wMonAM)
            + sets(rowID, muscle: .back, grams: 97_198, reps: 5, count: 8, workout: wMonPM)
            + sets(benchID, muscle: .chest, grams: 90_000, reps: 6, count: 8, workout: wWed)
            + sets(rowID, muscle: .back, grams: 100_000, reps: 5, count: 8, workout: wMon2)
        let asOf = date(2025, 6, 11, 20)

        let snapshot = ProgressionEngine.compute(
            input: input(workouts: [wMonAM, wMonPM, wWed, wMon2], sets: allSets),
            config: config, calendar: cal, asOf: asOf)

        let history = snapshot.powerLevelHistory
        // 3 distinct training days (Mon 6/2, Wed 6/4, Mon 6/9) collapse to 3 points;
        // the trailing asOf (6/11, no session) is its own day -> at most one extra.
        let dayKeys = history.map { cal.dateKey(for: $0.date) }
        #expect(Set(dayKeys).count == dayKeys.count)           // no duplicate days
        #expect(history.count >= 3)                            // the three training days survive
        // Chronological, oldest first.
        #expect(history.map(\.date) == history.map(\.date).sorted())
        // The last point is the live PL, and the series never exceeds the peak.
        #expect(history.last?.pl == snapshot.powerLevel)
        #expect(history.map(\.pl).max()! <= snapshot.allTimePeakPL)
    }
}

// MARK: - Junk-volume defenses

@Suite("ProgressionEngine — junk defenses")
struct JunkDefenseTests {

    /// High-rep work remains valid, but only the overflow fraction feeds PL volume.
    @Test("A 100-rep set adds tapered volume without inflating strength")
    func hundredRepSetUsesTaperedVolume() throws {
        let config = try loadConfig()
        let w = workout(UUID(), start: date(2025, 6, 2, 18))
        let baseSets = sets(benchID, muscle: .chest, grams: 100_000, reps: 5, count: 3, workout: w)
            + sets(rowID, muscle: .back, grams: 100_000, reps: 5, count: 5, workout: w)
        let baseline = ProgressionEngine.compute(input: input(workouts: [w], sets: baseSets),
                                                 config: config, calendar: madridCalendar(),
                                                 asOf: date(2025, 6, 2, 20))
        var highRepSets = baseSets
        highRepSets.append(SetSample(exerciseID: benchID, muscle: .chest, weightGrams: 20_000,
                                     reps: 100, isWarmup: false,
                                     completedAt: w.startedAt.addingTimeInterval(1800),
                                     workoutID: w.id))
        let highRep = ProgressionEngine.compute(input: input(workouts: [w], sets: highRepSets),
                                                config: config, calendar: madridCalendar(),
                                                asOf: date(2025, 6, 2, 20))
        #expect(ProgressionEngine.powerVolumeRepCredit(100, effectiveSet: config.effectiveSet) == 47.5)
        #expect(highRep.weeklyVolumeLb > baseline.weeklyVolumeLb)
        #expect(highRep.strengthScore == baseline.strengthScore)
    }

    @Test("The 7th set of an exercise in one workout is ignored")
    func seventhSetIgnored() throws {
        let config = try loadConfig()
        let w = workout(UUID(), start: date(2025, 6, 2, 18))
        let allSets = sets(benchID, muscle: .chest, grams: 100_000, reps: 5, count: 8, workout: w)
        let snapshot = ProgressionEngine.compute(input: input(workouts: [w], sets: allSets),
                                                 config: config, calendar: madridCalendar(),
                                                 asOf: date(2025, 6, 2, 20))
        // 6 counted sets: 3,000,000 g·reps = 6,613.9 lb -> WVL 1,653.
        #expect(snapshot.weeklyVolumeLb == 1653)
    }

    @Test("Second workout of the same day yields no effective volume")
    func secondSameDayWorkout() throws {
        let config = try loadConfig()
        let w1 = workout(UUID(), start: date(2025, 6, 2, 10))
        let w2 = workout(UUID(), start: date(2025, 6, 2, 18))
        let allSets = sets(benchID, muscle: .chest, grams: 100_000, reps: 5, count: 8, workout: w1)
            + sets(benchID, muscle: .chest, grams: 100_000, reps: 5, count: 8, workout: w2)
        let snapshot = ProgressionEngine.compute(input: input(workouts: [w1, w2], sets: allSets),
                                                 config: config, calendar: madridCalendar(),
                                                 asOf: date(2025, 6, 2, 20))
        // Volume counts only the first qualifying workout of the day.
        #expect(snapshot.weeklyVolumeLb == 1653)
        // One distinct qualifying day -> no streak yet.
        #expect(snapshot.streakWeeks == 0)
        // XP: w1 = 50 + 6 + 25 = 81; w2 nets zero vs w1 -> (50 + 6) × 0.25 = 14.
    }
}

// MARK: - PR verification pipeline

@Suite("ProgressionEngine — PR pipeline")
struct PRPipelineTests {

    /// A >15% jump is quarantined as provisional (no PR, excluded from SS) until a
    /// later distinct calendar day lands within 10% of it or higher.
    @Test("Provisional jump verifies on a later day")
    func provisionalThenVerified() throws {
        let config = try loadConfig()
        let cal = madridCalendar()

        var workouts: [WorkoutSample] = []
        var allSets: [SetSample] = []
        // 3 prior distinct-day sessions at 100 kg × 5 (e1RM 116,667 g).
        for day in 2...4 {
            let w = workout(UUID(), start: date(2025, 6, day, 18))
            workouts.append(w)
            allSets += sets(benchID, muscle: .chest, grams: 100_000, reps: 5, count: 8, workout: w)
        }
        // Day 4: 140 kg × 5 -> e1RM 163,333 g = +40% -> provisional.
        let jump = workout(UUID(), start: date(2025, 6, 5, 18))
        workouts.append(jump)
        allSets += sets(benchID, muscle: .chest, grams: 140_000, reps: 5, count: 8, workout: jump)

        let afterJump = ProgressionEngine.compute(
            input: input(workouts: workouts, sets: allSets),
            config: config, calendar: cal, asOf: date(2025, 6, 5, 20))
        // Not yet a PR, and SS still uses the old verified best (116,667 g = 257 lb).
        #expect(!afterJump.badges.contains { $0.key == "new_ceiling" })
        #expect(afterJump.strengthScore == 257)

        // Day 5: 135 kg × 5 -> e1RM 157,500 g, within 10% of 163,333 -> verified.
        let confirm = workout(UUID(), start: date(2025, 6, 6, 18))
        workouts.append(confirm)
        allSets += sets(benchID, muscle: .chest, grams: 135_000, reps: 5, count: 8, workout: confirm)

        let afterConfirm = ProgressionEngine.compute(
            input: input(workouts: workouts, sets: allSets),
            config: config, calendar: cal, asOf: date(2025, 6, 6, 20))
        let grant = afterConfirm.badges.first { $0.key == "new_ceiling" }
        #expect(grant != nil)
        #expect(grant?.exerciseID == benchID)
        #expect(grant?.valueSnapshot == 1)
        // Verified on the confirmation day, not the provisional day.
        if let earnedAt = grant?.earnedAt {
            #expect(cal.dateKey(for: earnedAt) == 20_250_606)
        }
        // SS now uses the verified 163,333 g = 360 lb.
        #expect(afterConfirm.strengthScore == 360)
    }

    @Test("A provisional mis-log doesn't inflate weekly volume (or PL) until verified")
    func misLogQuarantinedFromVolume() throws {
        let config = try loadConfig()
        let cal = madridCalendar()

        // Three distinct legit days of bench, 100 kg × 5 × 3.
        func legit() -> ([WorkoutSample], [SetSample]) {
            var w: [WorkoutSample] = []
            var s: [SetSample] = []
            for day in 2...4 {
                let wk = workout(UUID(), start: date(2025, 6, day, 18))
                w.append(wk)
                s += sets(benchID, muscle: .chest, grams: 100_000, reps: 5, count: 8, workout: wk)
            }
            return (w, s)
        }

        let (cw, cs) = legit()
        let control = ProgressionEngine.compute(
            input: input(workouts: cw, sets: cs),
            config: config, calendar: cal, asOf: date(2025, 6, 4, 20))

        // Same history plus a fat-fingered 500 kg × 5 on day 4 — a huge single-day
        // outlier that never gets confirmed, so it stays provisional (verifiedAt nil).
        var (mw, ms) = legit()
        let misDay = workout(UUID(), start: date(2025, 6, 4, 19))
        mw.append(misDay)
        ms += sets(benchID, muscle: .chest, grams: 500_000, reps: 5, count: 8, workout: misDay)
        let withMislog = ProgressionEngine.compute(
            input: input(workouts: mw, sets: ms),
            config: config, calendar: cal, asOf: date(2025, 6, 4, 20))

        // The provisional 500 kg set contributes NOTHING to weekly volume or PL — the
        // quarantine that already protects the Strength Score now protects volume too.
        #expect(withMislog.weeklyVolumeLb == control.weeklyVolumeLb)
        #expect(withMislog.powerLevel == control.powerLevel)
        #expect(!withMislog.badges.contains { $0.key == "new_ceiling" })
    }
}

// MARK: - Idempotency

@Suite("ProgressionEngine — determinism")
struct DeterminismTests {

    @Test("Recomputing the same input twice yields identical snapshots")
    func idempotentRecompute() throws {
        let config = try loadConfig()
        let cal = madridCalendar()
        let wA = workout(UUID(), start: date(2025, 6, 2, 18))
        let wB = workout(UUID(), start: date(2025, 6, 4, 18))
        let allSets = sets(benchID, muscle: .chest, grams: 85_049, reps: 6, count: 8, workout: wA)
            + sets(rowID, muscle: .back, grams: 97_198, reps: 5, count: 8, workout: wB)
        let asOf = date(2025, 6, 5, 20)
        let payload = input(workouts: [wA, wB], sets: allSets)

        let first = ProgressionEngine.compute(input: payload, config: config, calendar: cal, asOf: asOf)
        let second = ProgressionEngine.compute(input: payload, config: config, calendar: cal, asOf: asOf)

        #expect(first.powerLevel == second.powerLevel)
        #expect(first.allTimePeakPL == second.allTimePeakPL)
        #expect(first.strengthScore == second.strengthScore)
        #expect(first.weeklyVolumeLb == second.weeklyVolumeLb)
        #expect(first.streakWeeks == second.streakWeeks)
        #expect(first.badges == second.badges)
        #expect(first.badgeCounts == second.badgeCounts)
        #expect(first.rivalPL == second.rivalPL)
        #expect(first.rivalForm == second.rivalForm)
    }
}

// MARK: - Levels & tier gates

@Suite("ProgressionReconciler")
struct ReconcilerTests {

    @Test("Awards are inserted once and stay PERMANENT even when evidence is removed")
    @MainActor
    func insertThenPermanent() throws {
        let container = try ModelContainer.settTest()
        let context = container.mainContext
        let config = try loadConfig()

        let exercise = Exercise(name: "Bench Press", muscle: .chest, equipment: .barbell)
        context.insert(exercise)
        let start = date(2025, 6, 2, 18)
        let workout = Workout(title: "Push", startedAt: start)
        workout.endedAt = start.addingTimeInterval(3600)
        context.insert(workout)
        let workoutExercise = WorkoutExercise(orderIndex: 0, exercise: exercise)
        workoutExercise.workout = workout
        context.insert(workoutExercise)
        for index in 0..<8 {
            let set = SetEntry(orderIndex: index, weightGrams: 100_000, entryUnit: .kg,
                               reps: 5, completedAt: start.addingTimeInterval(Double(300 + index * 300)))
            set.workoutExercise = workoutExercise
            context.insert(set)
        }
        let secondStart = date(2025, 6, 4, 18)
        let secondWorkout = Workout(title: "Second Push", startedAt: secondStart)
        secondWorkout.endedAt = secondStart.addingTimeInterval(3600)
        context.insert(secondWorkout)
        let secondExercise = WorkoutExercise(orderIndex: 0, exercise: exercise)
        secondExercise.workout = secondWorkout
        context.insert(secondExercise)
        for index in 0..<8 {
            let set = SetEntry(orderIndex: index, weightGrams: 100_000, entryUnit: .kg,
                               reps: 5,
                               completedAt: secondStart.addingTimeInterval(Double(300 + index * 300)))
            set.workoutExercise = secondExercise
            context.insert(set)
        }
        try context.save()

        let snapshot = try ProgressionReconciler.reconcile(context: context, config: config)
        #expect(snapshot.badges.contains { $0.key == "ignition" })
        let awards = try context.fetch(FetchDescriptor<BadgeAward>())
        #expect(awards.contains { $0.badgeKey == "ignition" && $0.deletedAt == nil })

        // Idempotent: a second pass never duplicates rows.
        _ = try ProgressionReconciler.reconcile(context: context, config: config)
        let liveIgnitions = try context.fetch(FetchDescriptor<BadgeAward>())
            .filter { $0.badgeKey == "ignition" && $0.deletedAt == nil }
        #expect(liveIgnitions.count == 1)
        let originalAward = try #require(liveIgnitions.first)
        let originalEarnedAt = originalAward.earnedAt
        let originalWorkoutID = originalAward.workoutID
        let originalValue = originalAward.valueSnapshot
        #expect(originalAward.catalogVersion == 3)

        // Backfilled history can move the engine's earliest qualifying grant, but the
        // trophy ledger must retain the evidence recorded when it was first earned.
        let earlierStart = date(2025, 5, 26, 18)
        let earlierWorkout = Workout(title: "Earlier Push", startedAt: earlierStart)
        earlierWorkout.endedAt = earlierStart.addingTimeInterval(3600)
        context.insert(earlierWorkout)
        let earlierExercise = WorkoutExercise(orderIndex: 0, exercise: exercise)
        earlierExercise.workout = earlierWorkout
        context.insert(earlierExercise)
        for index in 0..<8 {
            let set = SetEntry(orderIndex: index, weightGrams: 90_000, entryUnit: .kg,
                               reps: 5,
                               completedAt: earlierStart.addingTimeInterval(Double(300 + index * 300)))
            set.workoutExercise = earlierExercise
            context.insert(set)
        }
        let earlierSecondStart = date(2025, 5, 28, 18)
        let earlierSecondWorkout = Workout(title: "Earlier Second Push",
                                           startedAt: earlierSecondStart)
        earlierSecondWorkout.endedAt = earlierSecondStart.addingTimeInterval(3600)
        context.insert(earlierSecondWorkout)
        let earlierSecondExercise = WorkoutExercise(orderIndex: 0, exercise: exercise)
        earlierSecondExercise.workout = earlierSecondWorkout
        context.insert(earlierSecondExercise)
        for index in 0..<8 {
            let set = SetEntry(orderIndex: index, weightGrams: 90_000, entryUnit: .kg,
                               reps: 5,
                               completedAt: earlierSecondStart.addingTimeInterval(Double(300 + index * 300)))
            set.workoutExercise = earlierSecondExercise
            context.insert(set)
        }
        try context.save()
        _ = try ProgressionReconciler.reconcile(context: context, config: config)
        let frozenAward = try #require(try context.fetch(FetchDescriptor<BadgeAward>())
            .first { $0.badgeKey == "ignition" && $0.deletedAt == nil })
        #expect(frozenAward.earnedAt == originalEarnedAt)
        #expect(frozenAward.workoutID == originalWorkoutID)
        #expect(frozenAward.valueSnapshot == originalValue)

        // Remove all workouts -> the engine no longer GRANTS ignition (grants are
        // derived from live data), but the earned badge is PERMANENT: its row stays live.
        workout.deletedAt = date(2025, 6, 7)
        workout.updatedAt = date(2025, 6, 7)
        secondWorkout.deletedAt = date(2025, 6, 7)
        secondWorkout.updatedAt = date(2025, 6, 7)
        earlierWorkout.deletedAt = date(2025, 6, 7)
        earlierWorkout.updatedAt = date(2025, 6, 7)
        earlierSecondWorkout.deletedAt = date(2025, 6, 7)
        earlierSecondWorkout.updatedAt = date(2025, 6, 7)
        try context.save()
        let afterSnapshot = try ProgressionReconciler.reconcile(context: context, config: config)
        #expect(!afterSnapshot.badges.contains { $0.key == "ignition" })   // no live grant
        let stillThere = try context.fetch(FetchDescriptor<BadgeAward>())
            .filter { $0.badgeKey == "ignition" }
        #expect(stillThere.count == 1)                                     // never duplicated
        #expect(stillThere.allSatisfy { $0.deletedAt == nil })            // never revoked

        // SaiyanState cache was refreshed.
        let state = context.saiyanState()
        #expect(state.powerLevel == afterSnapshot.powerLevel)
        #expect(state.characterXPJSON == "{}")
    }
}

// MARK: - Rested bonus

@Suite("ProgressionEngine — rested bonus")
struct RestedBonusTests {

    /// Two identical eight-set workouts; the qualification floor is independent of
    /// the six-set-per-exercise scoring cap.
    /// restedBonusActive evaluated on the given day, with one prior workout on Jun 2 —
    /// the XP economy is gone, but the REST-GAP RULES still gate the surge state.
    private func restedActive(onDay day: Int) throws -> Bool {
        let config = try loadConfig()
        let w1 = workout(UUID(), start: date(2025, 6, 2, 18))          // Monday
        let allSets = sets(benchID, muscle: .chest, grams: 100_000, reps: 5, count: 8, workout: w1)
        let snapshot = ProgressionEngine.compute(
            input: input(workouts: [w1], sets: allSets),
            config: config, calendar: madridCalendar(), asOf: date(2025, 6, day, 10))
        return snapshot.restedBonusActive
    }

    @Test("Rest-gap rules: 2–15 day gaps arm the surge; longer or same-day do not")
    func restGapRules() throws {
        #expect(try restedActive(onDay: 3) == false)    // consecutive day — no rest yet
        #expect(try restedActive(onDay: 4) == true)     // one full rest day
        #expect(try restedActive(onDay: 17) == true)    // 15-day gap — still active period
        #expect(try restedActive(onDay: 18) == false)   // 16-day gap — a comeback, not a surge
        #expect(try restedActive(onDay: 23) == false)   // 21-day gap
    }

    @Test("restedBonusActive mirrors the predicate for the day containing asOf")
    func restedBonusActiveFlag() throws {
        let config = try loadConfig()
        let cal = madridCalendar()
        let w1 = workout(UUID(), start: date(2025, 6, 2, 18))
        let allSets = sets(benchID, muscle: .chest, grams: 100_000, reps: 5, count: 8, workout: w1)
        let payload = input(workouts: [w1], sets: allSets)

        // Next day: no rest day in between -> inactive.
        let dayAfter = ProgressionEngine.compute(input: payload, config: config,
                                                 calendar: cal, asOf: date(2025, 6, 3, 10))
        #expect(!dayAfter.restedBonusActive)
        // Two days later: Jun 3 was a true rest day inside an active period -> active.
        let afterRest = ProgressionEngine.compute(input: payload, config: config,
                                                  calendar: cal, asOf: date(2025, 6, 4, 10))
        #expect(afterRest.restedBonusActive)
        // 21 days later: comeback, not rested.
        let afterGap = ProgressionEngine.compute(input: payload, config: config,
                                                 calendar: cal, asOf: date(2025, 6, 23, 10))
        #expect(!afterGap.restedBonusActive)
    }
}


// MARK: - UserForm ladder (endless)

@Suite("UserForm — the endless transformation ladder")
struct UserFormTests {
    @Test("Named rungs resolve at their floors")
    func namedRungs() {
        #expect(UserForm.form(forPL: 0).title == "BASE")
        #expect(UserForm.form(forPL: 1_999).title == "BASE")
        #expect(UserForm.form(forPL: 2_000).title == "KINDLED")
        #expect(UserForm.form(forPL: 5_000).title == "ASCENDANT")
        #expect(UserForm.form(forPL: 8_999).title == "ASCENDANT")
        #expect(UserForm.form(forPL: 9_000).title == "RADIANT")
        #expect(UserForm.form(forPL: 15_000).title == "ZENITH")
    }

    @Test("The ladder never ends — Zenith rolls into II, III, …")
    func endlessZenith() {
        #expect(UserForm.form(forPL: 22_499).title == "ZENITH")
        #expect(UserForm.form(forPL: 22_500).title == "ZENITH II")
        #expect(UserForm.form(forPL: 30_000).title == "ZENITH III")
        #expect(UserForm.form(forPL: 97_500).title == "ZENITH XII")
        #expect(UserForm.form(forPL: 97_500).nextPL == 105_000)
    }

    @Test("nextPL is always ahead and progress is 0…1")
    func nextAlwaysAhead() {
        for pl in [0, 1_500, 4_999, 9_000, 14_999, 15_000, 50_000, 250_000] {
            let form = UserForm.form(forPL: pl)
            #expect(form.nextPL > pl)
            let p = form.progress(pl)
            #expect(p >= 0 && p <= 1)
        }
    }

    @Test("Negative PL clamps to Base")
    func negativeClamps() {
        #expect(UserForm.form(forPL: -50).title == "BASE")
    }
}

// MARK: - Rested surge (volume weighted while in the window)

@Suite("ProgressionEngine — Rested surge")
struct RestedSurgeTests {

    /// A surge-armed workout's sets count extra toward WVL (config multiplier),
    /// while the strength score — an e1RM ceiling, not a volume — is untouched.
    @Test("Surged sets multiply weekly volume, not strength")
    func surgedVolume() throws {
        let config = try loadConfigForSurge()
        let cal = surgeCalendar()

        func run(surged: Bool) -> ProgressionSnapshot {
            let w = WorkoutSample(id: UUID(), title: "Workout",
                                  startedAt: surgeDate(2025, 6, 2, 18),
                                  endedAt: surgeDate(2025, 6, 2, 19),
                                  bodyweightGrams: nil, routineID: nil)
            let exercise = UUID()
            let sets = (0..<8).map { index in
                SetSample(exerciseID: exercise, muscle: .chest, weightGrams: 85_049, reps: 6,
                          isWarmup: false,
                          completedAt: w.startedAt.addingTimeInterval(Double(300 + index * 300)),
                          workoutID: w.id, isRestedSurge: surged)
            }
            let input = ProgressionInput(sets: sets, workouts: [w], sleep: [], goals: [],
                                         previousPeakPL: 0, firstWorkoutDate: w.startedAt)
            return ProgressionEngine.compute(input: input, config: config, calendar: cal,
                                             asOf: surgeDate(2025, 6, 3, 20))
        }

        let plain = run(surged: false)
        let surged = run(surged: true)
        // WVL scales by the multiplier (1.25 by default config).
        let expected = Int((Double(plain.weeklyVolumeLb) * config.powerLevel.restedSurgeMultiplier).rounded())
        #expect(abs(surged.weeklyVolumeLb - expected) <= 1)
        // Strength (best verified e1RM) is volume-independent.
        #expect(surged.strengthScore == plain.strengthScore)
        // The opening calibration can round both one-session PL readings to the
        // same integer, but the underlying work lane must never move backward.
        #expect(surged.powerLevel >= plain.powerLevel)
    }
}

private func surgeCalendar() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
    cal.firstWeekday = 2
    cal.minimumDaysInFirstWeek = 4
    return cal
}

private func surgeDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
    var c = DateComponents()
    c.year = year; c.month = month; c.day = day; c.hour = hour
    return surgeCalendar().date(from: c)!
}

private func loadConfigForSurge() throws -> ProgressionConfig {
    try ProgressionConfig.load()
}

// MARK: - Power Level breakdown (composition + Shapley attribution)

@Suite("PowerLevelBreakdown — decomposition")
struct PowerLevelBreakdownTests {

    @Test("Mature Power Level stays strength-led with consistency near one-third")
    func matureSharesStayInBounds() throws {
        let config = try loadConfig()
        let plc = config.powerLevel
        let ss = 500
        let fullVolume = Int(Double(ss) * plc.volumeTargetPerStrength)
        let matureFactor = 1 + plc.maxConsistencyBonus
        let comp = PowerLevelBreakdown.composition(
            strengthScore: ss, weeklyVolumeLb: fullVolume,
            consistencyMultiplier: matureFactor, config: config)

        #expect(comp.strengthShare > comp.consistencyShare)
        #expect(comp.consistencyShare >= 0.30 && comp.consistencyShare <= 0.35)
        #expect(comp.strengthShare > 0.60)
        #expect(comp.volumeShare < 0.10)
        #expect(abs(comp.strengthShare + comp.volumeShare + comp.consistencyShare - 1) < 1e-9)
    }

    /// The three true addends reconstruct PL exactly; with no streak the consistency
    /// row vanishes.
    @Test("Composition: strength + work + consistency reconstruct PL")
    func compositionReconstructs() throws {
        let config = try loadConfig()
        let plc = config.powerLevel
        let ss = 475, vol = 2732
        let cm = 1.05

        func raw(_ ss: Int, _ vol: Int, _ cm: Double) -> Double {
            ProgressionEngine.rawPowerLevel(strengthScoreLb: Double(ss),
                                            weeklyVolumeLb: Double(vol),
                                            consistencyFactor: cm,
                                            config: plc)
        }

        let comp = PowerLevelBreakdown.composition(strengthScore: ss, weeklyVolumeLb: vol,
                                                   consistencyMultiplier: cm, config: config)
        let pl = Int(raw(ss, vol, cm).rounded())
        #expect(comp.strengthPL + comp.volumePL + comp.streakBonusPL == pl)
        #expect(comp.streakBonusPL > 0)
        #expect(abs(comp.strengthShare + comp.volumeShare + comp.consistencyShare - 1) < 1e-9)

        // No streak (cm = 1): the bonus vanishes.
        let flat = PowerLevelBreakdown.composition(strengthScore: ss, weeklyVolumeLb: vol,
                                                   consistencyMultiplier: 1.0, config: config)
        #expect(flat.streakBonusPL == 0)
    }

    /// Built from a real computed snapshot's rounded levers, the two halves land within
    /// a couple of PL of the live number — the receipt the user sees still balances.
    @Test("Composition rebuilds a computed snapshot's live PL")
    func compositionFromSnapshot() throws {
        let config = try loadConfig()
        let cal = madridCalendar()
        let wA = workout(UUID(), start: date(2025, 6, 2, 18))
        let wB = workout(UUID(), start: date(2025, 6, 4, 18))
        let allSets = sets(benchID, muscle: .chest, grams: 85_049, reps: 6, count: 8, workout: wA)
            + sets(rowID, muscle: .back, grams: 97_198, reps: 5, count: 8, workout: wB)
        let snapshot = ProgressionEngine.compute(
            input: input(workouts: [wA, wB], sets: allSets),
            config: config, calendar: cal, asOf: date(2025, 6, 5, 20))

        // The breakdown must reconstruct the number ON SCREEN, so it takes the same
        // opening-calibration factor the live PL was scaled by.
        let comp = PowerLevelBreakdown.composition(
            strengthScore: snapshot.strengthScore, weeklyVolumeLb: snapshot.weeklyVolumeLb,
            consistencyMultiplier: snapshot.consistencyMultiplier,
            openingRamp: snapshot.openingRamp, config: config)
        #expect(comp.strengthPL + comp.volumePL + comp.streakBonusPL == snapshot.powerLevel)
        #expect(comp.strengthPL > 0 && comp.volumePL > 0)
    }

    /// Shapley shares round (largest-remainder) to ints that sum EXACTLY to deltaPL,
    /// and deltaPL is measured on the rounded raw endpoints.
    @Test("Attribution: the three levers sum exactly to deltaPL")
    func attributionSumsExactly() throws {
        let config = try loadConfig()
        let plc = config.powerLevel
        let from = PLPoint(date: date(2025, 6, 2), pl: 2000, strengthScore: 400,
                           weeklyVolumeLb: 2000, consistencyMultiplier: 1.0)
        let to = PLPoint(date: date(2025, 6, 30), pl: 2600, strengthScore: 520,
                         weeklyVolumeLb: 2600, consistencyMultiplier: 1.10)

        let attr = PowerLevelBreakdown.attribution(from: from, to: to, config: config)
        #expect(attr.strength + attr.volume + attr.consistency == attr.deltaPL)
        #expect(attr.fromDate == from.date && attr.toDate == to.date)

        func raw(_ ss: Int, _ vol: Int, _ cm: Double) -> Double {
            ProgressionEngine.rawPowerLevel(strengthScoreLb: Double(ss),
                                            weeklyVolumeLb: Double(vol),
                                            consistencyFactor: cm,
                                            config: plc)
        }
        let expected = Int(raw(520, 2600, 1.10).rounded()) - Int(raw(400, 2000, 1.0).rounded())
        #expect(attr.deltaPL == expected)
    }

    /// Weekly buckets: one entry per ISO week between the first and last training
    /// week, empty weeks carried flat (delta 0), the first week measured from 0.
    @Test("weeklyChanges: per-week deltas, gaps flat, trailing window")
    func weeklyChangesBucketing() throws {
        let cal = madridCalendar()
        func pt(_ d: Date, _ pl: Int) -> PLPoint {
            PLPoint(date: d, pl: pl, strengthScore: 0, weeklyVolumeLb: 0, consistencyMultiplier: 1)
        }
        // Weeks of Jun 2, Jun 9, (gap Jun 16), Jun 23 — 2025.
        let history = [pt(date(2025, 6, 4), 2000), pt(date(2025, 6, 11), 2300),
                       pt(date(2025, 6, 25), 2500)]

        let all = PowerLevelBreakdown.weeklyChanges(history: history, calendar: cal, weeks: 12)
        #expect(all.count == 4)                                  // the gap week is filled
        #expect(all.map(\.deltaPL) == [2000, 300, 0, 200])       // first from 0; gap flat
        #expect(all.map(\.endPL) == [2000, 2300, 2300, 2500])    // gap carries the prior close
        // ISO weeks are exactly 7 days apart, ascending.
        let starts = all.map(\.weekStart)
        for (a, b) in zip(starts, starts.dropFirst()) {
            #expect(cal.dateComponents([.day], from: a, to: b).day == 7)
        }
        // Trailing window keeps only the last N.
        let last2 = PowerLevelBreakdown.weeklyChanges(history: history, calendar: cal, weeks: 2)
        #expect(last2.map(\.deltaPL) == [0, 200])
        #expect(PowerLevelBreakdown.weeklyChanges(history: [], calendar: cal, weeks: 12).isEmpty)
    }

    /// Only volume grows: strength and consistency have exactly-zero marginals in every
    /// coalition, so volume carries the whole (positive) delta.
    @Test("Attribution: volume dominates when only volume grew")
    func volumeDominant() throws {
        let config = try loadConfig()
        let from = PLPoint(date: date(2025, 6, 1), pl: 0, strengthScore: 500,
                           weeklyVolumeLb: 1000, consistencyMultiplier: 1.05)
        let to = PLPoint(date: date(2025, 6, 28), pl: 0, strengthScore: 500,
                         weeklyVolumeLb: 3000, consistencyMultiplier: 1.05)

        let attr = PowerLevelBreakdown.attribution(from: from, to: to, config: config)
        #expect(attr.strength == 0)            // ss unchanged -> zero marginal
        #expect(attr.consistency == 0)         // cm unchanged -> zero marginal
        #expect(attr.volume == attr.deltaPL)   // volume carries the whole delta
        #expect(attr.volume > 0)
        #expect(attr.strength + attr.volume + attr.consistency == attr.deltaPL)
    }
}

// MARK: - Rival (Emperor Vexeth) — surge state machine, independent curve, absence freeze

/// A consistently-improving trainer: two qualifying days a week (Mon bench, Thu row),
/// weights creeping up ~2 kg/week. Used to prove Vexeth's result depends only on his
/// configured curve and active-week clock, not on that changing user trajectory.
private func progressiveHistory(weeks: Int) -> ([WorkoutSample], [SetSample]) {
    let benchEx = UUID(), rowEx = UUID()
    var workouts: [WorkoutSample] = []
    var allSets: [SetSample] = []
    let base = date(2025, 6, 2, 18)             // Monday
    for w in 0..<weeks {
        let monday = base.addingTimeInterval(Double(w) * 7 * 86_400)
        let thursday = monday.addingTimeInterval(3 * 86_400)
        let wMon = workout(UUID(), start: monday)
        let wThu = workout(UUID(), start: thursday)
        workouts += [wMon, wThu]
        allSets += sets(benchEx, muscle: .chest, grams: 80_000 + w * 2_000, reps: 5, count: 8, workout: wMon)
        allSets += sets(rowEx, muscle: .back, grams: 90_000 + w * 2_000, reps: 5, count: 8, workout: wThu)
    }
    return (workouts, allSets)
}

@Suite("ProgressionEngine — Rival (Vexeth)")
struct RivalTests {

    // (1) FORM 3 STANDS — a surge holds the field; the Singularity is not beaten the tick
    // it reveals. Three distinct climbs, then rebirth.
    @Test("Form 3 is not instantly beaten the tick it reveals — the surge holds")
    func formThreeStandsAfterSurge() {
        let surge = 1.06
        // User out-climbs Form 2 (base 5,000, no growth yet -> effective 5,000).
        let userPL = 10_000
        let toForm3 = ProgressionEngine.rivalFormStep(
            currentForm: 2, currentBasePL: 5_000, effectivePL: 5_000,
            userPL: userPL, surgeFactor: surge)
        #expect(toForm3.form == 3)
        #expect(toForm3.revealed == 3)              // Singularity revealed
        #expect(toForm3.rebirth == false)
        #expect(toForm3.formBasePL > userPL)        // he surged AHEAD of the user

        // Immediately after the reveal his effective PL is the surge base (0 active
        // weeks). Stepping again on the SAME user PL must NOT beat him.
        let justAfter = ProgressionEngine.rivalEffectivePL(
            base: toForm3.formBasePL, weeklyGrowthRate: 0.005, weeks: 0)
        let held = ProgressionEngine.rivalFormStep(
            currentForm: 3, currentBasePL: toForm3.formBasePL, effectivePL: justAfter,
            userPL: userPL, surgeFactor: surge)
        #expect(held.rebirth == false)              // Form 3 stands
        #expect(held.form == 3)
        #expect(held.revealed == nil)

        // Only after OUT-climbing the surged Form 3 does the rebirth fire.
        let beaten = ProgressionEngine.rivalFormStep(
            currentForm: 3, currentBasePL: toForm3.formBasePL, effectivePL: justAfter,
            userPL: justAfter + 1, surgeFactor: surge)
        #expect(beaten.rebirth == true)
        #expect(beaten.revealed == nil)             // no 4th form — a cycle resets instead
    }

    // (5) FORM-REVEAL FLAG — the store's pendingRivalFormReveal mirrors `revealed`.
    @Test("A form advance reveals the next form (drives pendingRivalFormReveal)")
    func formRevealFiresOnAdvance() {
        // Form 1 base 3,000; the user passes it -> Nova (form 2) revealed.
        let step = ProgressionEngine.rivalFormStep(
            currentForm: 1, currentBasePL: 3_000, effectivePL: 3_000,
            userPL: 3_200, surgeFactor: 1.06)
        #expect(step.revealed == 2)
        #expect(step.form == 2)
        // Still behind -> no advance, no reveal.
        let quiet = ProgressionEngine.rivalFormStep(
            currentForm: 1, currentBasePL: 3_000, effectivePL: 3_000,
            userPL: 2_900, surgeFactor: 1.06)
        #expect(quiet.revealed == nil)
        #expect(quiet.form == 1)
    }

    // (3) ABSENCE FREEZE — a zero-session week never advances Vexeth.
    @Test("A zero-session week does not advance the rival")
    func zeroSessionWeekFreezesGrowth() {
        let cal = madridCalendar()
        let clock = date(2025, 6, 2)                 // Mon, week A
        let asOf = date(2025, 6, 30, 20)             // Mon, week E (the in-progress week)
        // Trained weeks A (Jun 2), C (Jun 16), D (Jun 23). Week B (Jun 9) is a shield
        // week — zero sessions.
        let trained = [date(2025, 6, 2), date(2025, 6, 16), date(2025, 6, 23)]
        let active = ProgressionEngine.rivalEffectiveWeeks(
            qualifyingDayStarts: trained, clockStart: clock, asOf: asOf,
            calendar: cal, proRateCurrentWeek: false)
        #expect(active == 3)                         // A, C, D — NOT the empty week B

        // Had week B also been trained he'd have advanced one more week — proof the
        // empty week, and only it, was frozen.
        let trainedAll = trained + [date(2025, 6, 9)]
        let activeAll = ProgressionEngine.rivalEffectiveWeeks(
            qualifyingDayStarts: trainedAll, clockStart: clock, asOf: asOf,
            calendar: cal, proRateCurrentWeek: false)
        #expect(activeAll == 4)
        #expect(activeAll > active)

        // The frozen week costs the user nothing in Vexeth PL.
        let plFrozen = ProgressionEngine.rivalEffectivePL(
            base: 3_000, weeklyGrowthRate: 0.005, weeks: active)
        let plAll = ProgressionEngine.rivalEffectivePL(
            base: 3_000, weeklyGrowthRate: 0.005, weeks: activeAll)
        #expect(plFrozen < plAll)
    }

    // (4) DAILY PRO-RATE — he creeps within an active week, but a sessionless current
    // week stays frozen.
    @Test("Daily pro-rate creeps within an active week, frozen when the week is empty")
    func dailyProRateCreepsWithinActiveWeek() {
        let cal = madridCalendar()
        let clock = date(2025, 6, 2)                 // Mon
        // Current week (Jun 2) has a Monday session; measure Thursday.
        let thu = date(2025, 6, 5, 20)
        let creeping = ProgressionEngine.rivalEffectiveWeeks(
            qualifyingDayStarts: [date(2025, 6, 2)], clockStart: clock, asOf: thu,
            calendar: cal, proRateCurrentWeek: true)
        #expect(creeping > 0 && creeping < 1)        // partway through the first week

        // Same instant, but the user has NOT trained this week -> frozen at 0.
        let frozen = ProgressionEngine.rivalEffectiveWeeks(
            qualifyingDayStarts: [], clockStart: clock, asOf: thu,
            calendar: cal, proRateCurrentWeek: true)
        #expect(frozen == 0)

        // The whole-week (snapshot) view never pro-rates the current week.
        let wholeWeek = ProgressionEngine.rivalEffectiveWeeks(
            qualifyingDayStarts: [date(2025, 6, 2)], clockStart: clock, asOf: thu,
            calendar: cal, proRateCurrentWeek: false)
        #expect(wholeWeek == 0)
    }

    @Test("Independent growth follows one predetermined compound curve")
    func independentGrowthIsPredetermined() {
        let base = 3_000
        let rate = 0.005
        let week10 = ProgressionEngine.rivalEffectivePL(
            base: base, weeklyGrowthRate: rate, weeks: 10)
        let week20 = ProgressionEngine.rivalEffectivePL(
            base: base, weeklyGrowthRate: rate, weeks: 20)
        #expect(week10 == Int((Double(base) * pow(1.005, 10)).rounded(.down)))
        #expect(week20 == Int((Double(base) * pow(1.005, 20)).rounded(.down)))
        #expect(week20 > week10)
    }

    @Test("First rebirth waits for the complete Gold set and returns 25 percent higher")
    func rebirthGoldGate() {
        let required: Set<String> = ["scanner_breaker", "power_to_weight", "rival_slayer"]
        #expect(!ProgressionEngine.rivalRebirthIsEligible(
            awaiting: false, requiredGoldKeys: required, earnedKeys: required))
        #expect(!ProgressionEngine.rivalRebirthIsEligible(
            awaiting: true, requiredGoldKeys: required,
            earnedKeys: ["scanner_breaker", "rival_slayer"]))
        #expect(ProgressionEngine.rivalRebirthIsEligible(
            awaiting: true, requiredGoldKeys: required, earnedKeys: required))
        #expect(ProgressionEngine.rivalRebirthStartPL(userPL: 11_500, factor: 1.25)
                == 14_400)
    }

    @Test("Snapshot rival uses the fixed curve regardless of user PL movement")
    func snapshotRivalUsesFixedCurve() throws {
        let config = try loadConfig()
        let cal = madridCalendar()
        let (workouts, allSets) = progressiveHistory(weeks: 30)
        let payload = input(workouts: workouts, sets: allSets)

        func sample(atWeek w: Int) -> (rivalPL: Int, userPL: Int, activeWeeks: Double) {
            let asOf = date(2025, 6, 2, 20).addingTimeInterval(Double(w) * 7 * 86_400)
            let snap = ProgressionEngine.compute(input: payload, config: config, calendar: cal, asOf: asOf)
            let active = ProgressionEngine.rivalEffectiveWeeks(
                qualifyingDayStarts: snap.qualifyingDayStarts, clockStart: date(2025, 6, 2),
                asOf: asOf, calendar: cal, proRateCurrentWeek: false)
            return (snap.rivalPL, snap.powerLevel, active)
        }

        let early = sample(atWeek: 10)
        let late = sample(atWeek: 28)
        #expect(late.userPL > early.userPL)
        #expect(early.rivalPL == ProgressionEngine.rivalEffectivePL(
            base: config.rivalValues.minStartPL,
            weeklyGrowthRate: config.rivalValues.weeklyGrowthRate,
            weeks: early.activeWeeks))
        #expect(late.rivalPL == ProgressionEngine.rivalEffectivePL(
            base: config.rivalValues.minStartPL,
            weeklyGrowthRate: config.rivalValues.weeklyGrowthRate,
            weeks: late.activeWeeks))
    }
}
