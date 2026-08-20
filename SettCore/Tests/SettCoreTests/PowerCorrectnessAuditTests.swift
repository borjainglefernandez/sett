import Foundation
import SwiftData
import Testing
@testable import SettCore

private func auditCalendar() -> Calendar {
    Calendar.settISO(timeZone: TimeZone(identifier: "Europe/Madrid")!)
}

private func auditDate(_ year: Int, _ month: Int, _ day: Int,
                       _ hour: Int = 12, _ minute: Int = 0) -> Date {
    auditCalendar().date(from: DateComponents(
        year: year, month: month, day: day, hour: hour, minute: minute))!
}

private func auditWorkout(_ id: UUID = UUID(), start: Date, minutes: Int = 60,
                          pausedSeconds: Int = 0) -> WorkoutSample {
    WorkoutSample(id: id, title: "Audit", startedAt: start,
                  endedAt: start.addingTimeInterval(Double(minutes * 60)),
                  pausedSeconds: pausedSeconds, bodyweightGrams: nil, routineID: nil)
}

private func auditSets(exerciseID: UUID, workout: WorkoutSample,
                       grams: Int = 100_000, reps: Int = 5, count: Int = 8) -> [SetSample] {
    (0..<count).map { index in
        SetSample(exerciseID: exerciseID, muscle: .chest,
                  weightGrams: grams, reps: reps, isWarmup: false,
                  completedAt: workout.startedAt.addingTimeInterval(Double(300 + index * 300)),
                  workoutID: workout.id)
    }
}

private func auditInput(workouts: [WorkoutSample], sets: [SetSample]) -> ProgressionInput {
    ProgressionInput(sets: sets, workouts: workouts, sleep: [], goals: [],
                     previousPeakPL: 0, firstWorkoutDate: workouts.map(\.startedAt).min())
}

@Suite("Power correctness audit — persistence safety")
struct PersistenceSafetyAuditTests {
    @Test("Failed-store quarantine moves SQLite, WAL and SHM without deleting bytes")
    func recoverableQuarantine() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        let store = root.appendingPathComponent("Sett.store")
        let payloads: [String: Data] = [
            "": Data("database".utf8),
            "-wal": Data("write-ahead-log".utf8),
            "-shm": Data("shared-memory".utf8),
        ]
        for (suffix, data) in payloads {
            try data.write(to: URL(fileURLWithPath: store.path + suffix))
        }

        let destination = try #require(try ModelContainer.quarantineStore(
            at: store, now: auditDate(2026, 7, 27, 12)))
        for (suffix, expected) in payloads {
            let source = URL(fileURLWithPath: store.path + suffix)
            #expect(!fm.fileExists(atPath: source.path))
            let recovered = destination.appendingPathComponent(source.lastPathComponent)
            #expect(try Data(contentsOf: recovered) == expected)
        }
    }

    @Test("Saiyan singleton selection is canonical and removes duplicate rows")
    @MainActor
    func singletonDedup() throws {
        let container = try ModelContainer.settTest()
        let context = container.mainContext
        let canonical = SaiyanState(now: auditDate(2026, 7, 1))
        canonical.allTimePeakPL = 1_000
        let duplicate = SaiyanState(now: auditDate(2026, 7, 2))
        duplicate.id = UUID()
        duplicate.powerLevel = 1_500
        duplicate.allTimePeakPL = 2_000
        context.insert(canonical)
        context.insert(duplicate)
        try context.save()

        let selected = context.saiyanState()
        try context.save()
        let rows = try context.fetch(FetchDescriptor<SaiyanState>())
        #expect(rows.count == 1)
        #expect(selected.id == SaiyanState.singletonID)
        #expect(selected.powerLevel == 1_500)
        #expect(selected.allTimePeakPL == 2_000)
    }

    @Test("Duplicate badge rows collapse to one live immutable award")
    @MainActor
    func badgeDedup() throws {
        let container = try ModelContainer.settTest()
        let context = container.mainContext
        let early = BadgeAward(badgeKey: "ignition", earnedAt: auditDate(2026, 6, 1))
        let late = BadgeAward(badgeKey: "ignition", earnedAt: auditDate(2026, 6, 2))
        context.insert(early)
        context.insert(late)
        try context.save()

        _ = try ProgressionReconciler.reconcile(
            context: context, config: ProgressionConfig.load())
        let rows = try context.fetch(FetchDescriptor<BadgeAward>())
            .filter { $0.badgeKey == "ignition" }
        let live = rows.filter { $0.deletedAt == nil }
        #expect(live.count == 1)
        #expect(live.first?.id == early.id)
        #expect(rows.filter { $0.deletedAt != nil }.count == 1)
    }
}

@Suite("Power correctness audit — time and ordering")
struct TimeAndOrderingAuditTests {
    @Test("Qualification requires 25 active minutes and 8 valid working sets")
    func activeDurationQualification() throws {
        let config = try ProgressionConfig.load()
        let exercise = UUID()
        let start = auditDate(2026, 7, 20, 18)
        let short = auditWorkout(start: start, minutes: 24)
        let underfilled = auditWorkout(start: start, minutes: 25)
        let exact = auditWorkout(start: start, minutes: 25)
        let paused = auditWorkout(start: start, minutes: 60, pausedSeconds: 36 * 60)
        let shortSnapshot = ProgressionEngine.compute(
            input: auditInput(workouts: [short], sets: auditSets(exerciseID: exercise, workout: short)),
            config: config, calendar: auditCalendar(), asOf: start.addingTimeInterval(4_000))
        let underfilledSnapshot = ProgressionEngine.compute(
            input: auditInput(workouts: [underfilled], sets: auditSets(exerciseID: exercise, workout: underfilled, count: 7)),
            config: config, calendar: auditCalendar(), asOf: start.addingTimeInterval(4_000))
        let exactSnapshot = ProgressionEngine.compute(
            input: auditInput(workouts: [exact], sets: auditSets(exerciseID: exercise, workout: exact)),
            config: config, calendar: auditCalendar(), asOf: start.addingTimeInterval(4_000))
        let pausedSnapshot = ProgressionEngine.compute(
            input: auditInput(workouts: [paused], sets: auditSets(exerciseID: exercise, workout: paused)),
            config: config, calendar: auditCalendar(), asOf: start.addingTimeInterval(4_000))
        #expect(shortSnapshot.powerLevel == 0)
        #expect(underfilledSnapshot.powerLevel == 0)
        #expect(exactSnapshot.powerLevel > 0)
        #expect(pausedSnapshot.powerLevel == 0)
    }

    @Test("Rested Surge disarms after the first qualifying session that day")
    func sameDaySurgeDisarms() {
        let calendar = auditCalendar()
        let monday = auditDate(2026, 7, 20)
        let wednesday = auditDate(2026, 7, 22, 9)
        #expect(ProgressionEngine.restedSurgeEligible(
            qualifyingDayStarts: [monday], at: wednesday, calendar: calendar))
        #expect(!ProgressionEngine.restedSurgeEligible(
            qualifyingDayStarts: [monday, wednesday],
            at: auditDate(2026, 7, 22, 18), calendar: calendar))
    }

    @Test("Sunday and Monday are different ISO goal weeks")
    func sundayMondayGoalBoundary() {
        let calendar = auditCalendar()
        let goal = GoalSample(id: UUID(), kind: .frequency, targetValue: 2,
                              exerciseID: nil, startDate: auditDate(2026, 7, 1),
                              endDate: nil, isActive: true, completedAt: nil,
                              createdAt: auditDate(2026, 7, 1))
        let sunday = auditWorkout(start: auditDate(2026, 7, 26, 18))
        let monday = auditWorkout(start: auditDate(2026, 7, 27, 8))
        let progress = GoalEvaluator.progress(
            goal: goal, setSamples: [], workoutSamples: [sunday, monday],
            calendar: calendar, asOf: auditDate(2026, 7, 27, 20))
        #expect(progress.currentValue == 1)
        #expect(!progress.isComplete)
    }

    @Test("Equal timestamps sort by durable UUID, independent of input order")
    func deterministicWorkoutTies() {
        let start = auditDate(2026, 7, 20)
        let low = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let high = UUID(uuidString: "FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF")!
        let a = auditWorkout(low, start: start)
        let b = auditWorkout(high, start: start)
        let sortedA = [b, a].sorted(by: SampleExtractor.workoutSampleComesBefore).map(\.id)
        let sortedB = [a, b].sorted(by: SampleExtractor.workoutSampleComesBefore).map(\.id)
        #expect(sortedA == [low, high])
        #expect(sortedA == sortedB)
    }
}

@Suite("Power correctness audit — goals and evidence")
struct GoalEvidenceAuditTests {
    @Test("A provisional PR cannot complete a goal until confirmed on another day")
    func provisionalGoalEvidence() throws {
        let config = try ProgressionConfig.load()
        let calendar = auditCalendar()
        let exercise = UUID()
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []
        for day in 1...3 {
            let workout = auditWorkout(start: auditDate(2026, 7, day, 18))
            workouts.append(workout)
            samples += auditSets(exerciseID: exercise, workout: workout)
        }
        let jump = auditWorkout(start: auditDate(2026, 7, 4, 18))
        workouts.append(jump)
        samples += auditSets(exerciseID: exercise, workout: jump, grams: 140_000)
        let goal = GoalSample(id: UUID(), kind: .prTarget, targetValue: 150_000,
                              exerciseID: exercise, startDate: auditDate(2026, 7, 1),
                              endDate: auditDate(2026, 7, 31), isActive: true,
                              completedAt: nil, createdAt: auditDate(2026, 7, 1))

        let provisional = GoalEvaluator.progress(
            goal: goal, setSamples: samples, workoutSamples: workouts,
            calendar: calendar, asOf: auditDate(2026, 7, 4, 21), config: config)
        #expect(provisional.currentValue < goal.targetValue)
        #expect(!provisional.isComplete)

        let confirmation = auditWorkout(start: auditDate(2026, 7, 5, 18))
        workouts.append(confirmation)
        samples += auditSets(exerciseID: exercise, workout: confirmation, grams: 135_000)
        let verified = GoalEvaluator.progress(
            goal: goal, setSamples: samples, workoutSamples: workouts,
            calendar: calendar, asOf: auditDate(2026, 7, 5, 21), config: config)
        #expect(verified.currentValue == 163_333)
        #expect(verified.isComplete)
    }

    @Test("Reconciliation completes and deactivates goals and pins a progression zone")
    @MainActor
    func goalLifecycle() throws {
        let container = try ModelContainer.settTest()
        let context = container.mainContext
        let exercise = Exercise(name: "Audit Press", muscle: .chest, equipment: .barbell)
        context.insert(exercise)
        let now = Date.now
        let start = now.addingTimeInterval(-3_600)
        let workout = Workout(title: "Audit", startedAt: start)
        workout.endedAt = now.addingTimeInterval(-60)
        context.insert(workout)
        let movement = WorkoutExercise(orderIndex: 0, exercise: exercise)
        movement.workout = workout
        context.insert(movement)
        for index in 0..<3 {
            let set = SetEntry(orderIndex: index, weightGrams: 100_000,
                               entryUnit: .kg, reps: 5,
                               completedAt: start.addingTimeInterval(Double(300 + index * 300)))
            set.workoutExercise = movement
            context.insert(set)
        }
        let goal = Goal(kind: .volumeTarget, targetValue: 1_500_000,
                        exerciseID: exercise.id, startDate: now.addingTimeInterval(-7_200))
        context.insert(goal)
        try context.save()

        _ = try ProgressionReconciler.reconcile(
            context: context, config: ProgressionConfig.load())
        #expect(goal.completedAt != nil)
        #expect(!goal.isActive)
        #expect(context.saiyanState().progressionTimeZoneIdentifier != nil)
    }

    @Test("Goal extraction makes newest active selection deterministic")
    @MainActor
    func newestGoalFirst() throws {
        let container = try ModelContainer.settTest()
        let context = container.mainContext
        let older = Goal(kind: .frequency, targetValue: 2,
                         startDate: auditDate(2026, 7, 1), now: auditDate(2026, 7, 1))
        let newer = Goal(kind: .frequency, targetValue: 4,
                         startDate: auditDate(2026, 7, 2), now: auditDate(2026, 7, 2))
        context.insert(older)
        context.insert(newer)
        try context.save()
        let samples = SampleExtractor.goalSamples(context: context)
        #expect(samples.first?.id == newer.id)
    }
}

@Suite("Power correctness audit — config and rival history")
struct ConfigAndRivalAuditTests {
    @Test("Configured e1RM cap/divisor and independent rival rate affect engine math")
    func configIsLive() throws {
        let baseline = try ProgressionConfig.load()
        var json = baseline.raw
        var e1rm = json["e1rm"] as! [String: Any]
        e1rm["repCap"] = 1
        e1rm["divisor"] = 10
        json["e1rm"] = e1rm
        var rival = json["rival"] as! [String: Any]
        rival["weeklyGrowthRate"] = 0.01
        json["rival"] = rival
        let custom = try ProgressionConfig(json: json)

        let workout = auditWorkout(start: auditDate(2026, 7, 20, 18))
        let samples = auditSets(exerciseID: UUID(), workout: workout, reps: 10)
        let standard = ProgressionEngine.compute(
            input: auditInput(workouts: [workout], sets: samples), config: baseline,
            calendar: auditCalendar(), asOf: auditDate(2026, 7, 20, 20))
        let configured = ProgressionEngine.compute(
            input: auditInput(workouts: [workout], sets: samples), config: custom,
            calendar: auditCalendar(), asOf: auditDate(2026, 7, 20, 20))
        #expect(configured.strengthScore < standard.strengthScore)
        let rivalAtTen = ProgressionEngine.rivalEffectivePL(
            base: 3_000, weeklyGrowthRate: custom.rivalValues.weeklyGrowthRate, weeks: 10)
        #expect(rivalAtTen == Int((Double(3_000) * pow(1.01, 10)).rounded(.down)))
    }

    @Test("Provisional tonnage never enters the career prestige counter")
    func verifiedCareerTonnageOnly() throws {
        let config = try ProgressionConfig.load()
        let exercise = UUID()
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []
        for day in 1...3 {
            let workout = auditWorkout(start: auditDate(2026, 7, day, 18))
            workouts.append(workout)
            samples += auditSets(exerciseID: exercise, workout: workout)
        }
        let typo = auditWorkout(start: auditDate(2026, 7, 4, 18))
        workouts.append(typo)
        samples += auditSets(exerciseID: exercise, workout: typo,
                             grams: 100_000_000, reps: 30, count: 6)
        let snapshot = ProgressionEngine.compute(
            input: auditInput(workouts: workouts, sets: samples), config: config,
            calendar: auditCalendar(), asOf: auditDate(2026, 7, 4, 21))
        #expect(snapshot.badgeCounts["million_pound_club"] == 0)
    }

    @Test("Persisted weekly pace counts skipped weeks as flat, not adjacent")
    func gapAwarePace() {
        let closes = ["2026-27": 1_000, "2026-29": 1_300, "2026-30": 1_400]
        let result = ProgressionEngine.rivalTrailingWeeklyPace(
            weeklyPLCloses: closes, calendar: auditCalendar(),
            asOf: auditDate(2026, 7, 27), window: 5)
        #expect(result.hasTrend)
        #expect(result.pace == 133) // flat missing week +300 +100, averaged over 3
    }

    @Test("User and rival weekly closes persist independently")
    func rivalCloseRoundTrip() {
        let state = RivalState()
        state.weeklyPLHistory = ["2026-30": 4_000]
        state.weeklyRivalPLHistory = ["2026-30": 4_500]
        #expect(state.weeklyPLHistory["2026-30"] == 4_000)
        #expect(state.weeklyRivalPLHistory["2026-30"] == 4_500)
    }

    @Test("Snapshot carries the exact extracted samples for downstream reuse")
    func snapshotSourceReuse() throws {
        let workout = auditWorkout(start: auditDate(2026, 7, 20, 18))
        let samples = auditSets(exerciseID: UUID(), workout: workout)
        let snapshot = ProgressionEngine.compute(
            input: auditInput(workouts: [workout], sets: samples),
            config: try ProgressionConfig.load(), calendar: auditCalendar(),
            asOf: auditDate(2026, 7, 20, 20))
        #expect(snapshot.setSamples == samples)
        #expect(snapshot.workoutSamples == [workout])
    }
}

@Suite("Power performance audit — indexed equivalence")
struct IndexedEngineEquivalenceTests {
    private func legacyWorkoutNet(samples: [SetSample], workoutID: UUID) -> NetSummary {
        let working = samples.filter { !$0.isWarmup && !$0.isCasual }
        let current = working.filter { $0.workoutID == workoutID }
        guard let start = current.map(\.completedAt).min() else {
            return NetSummary(reps: 0, volumeGrams: 0, isNew: false)
        }
        var reps = 0, volume = 0
        var allNew = true
        for (exerciseID, sets) in Dictionary(grouping: current, by: \.exerciseID) {
            reps += sets.reduce(0) { $0 + $1.reps }
            volume += sets.reduce(0) { $0 + $1.weightGrams * $1.reps }
            let prior = working.filter {
                $0.exerciseID == exerciseID && $0.workoutID != workoutID
                    && $0.completedAt < start
            }
            guard let referenceID = prior.max(by: {
                if $0.completedAt != $1.completedAt { return $0.completedAt < $1.completedAt }
                return $0.workoutID.uuidString < $1.workoutID.uuidString
            })?.workoutID else { continue }
            allNew = false
            let reference = prior.filter { $0.workoutID == referenceID }
            reps -= reference.reduce(0) { $0 + $1.reps }
            volume -= reference.reduce(0) { $0 + $1.weightGrams * $1.reps }
        }
        return NetSummary(reps: reps, volumeGrams: volume, isNew: allNew)
    }

    @Test("One-pass workout net index matches the legacy result across long history")
    func workoutNetBatchEquivalence() {
        let exercises = [UUID(), UUID(), UUID()]
        var samples: [SetSample] = []
        var workoutIDs: [UUID] = []
        let origin = auditDate(2025, 1, 1, 8)
        for index in 0..<120 {
            let id = UUID()
            workoutIDs.append(id)
            let start = origin.addingTimeInterval(Double(index * 86_400))
            for (exerciseOffset, exercise) in exercises.enumerated()
            where (index + exerciseOffset) % 3 != 0 {
                for setIndex in 0..<4 {
                    samples.append(SetSample(
                        exerciseID: exercise, muscle: .chest,
                        weightGrams: 60_000 + index * 100 + exerciseOffset * 1_000,
                        reps: 5 + setIndex, isWarmup: false,
                        completedAt: start.addingTimeInterval(Double(300 + exerciseOffset * 600 + setIndex * 60)),
                        workoutID: id, isCasual: index % 17 == 0))
                }
            }
        }
        let indexed = ProgressEngine.workoutNets(samples: samples)
        for id in workoutIDs {
            #expect((indexed[id] ?? NetSummary(reps: 0, volumeGrams: 0, isNew: false))
                    == legacyWorkoutNet(samples: samples, workoutID: id))
        }
    }

    private func slowBreakdown(at moment: Date, analysis: ProgressionEngine.Analysis,
                               config: ProgressionConfig,
                               calendar: Calendar) -> ProgressionEngine.PLBreakdown {
        let values = config.powerLevel
        let strengthStart = calendar.date(byAdding: .day, value: -values.strengthWindowDays,
                                          to: moment) ?? moment
        var maximums = Array(repeating: 0, count: ProgressionEngine.strengthBuckets.count)
        for (index, bucket) in ProgressionEngine.strengthBuckets.enumerated() {
            let best = analysis.effectiveSets.reduce(into: 0) { value, record in
                guard bucket.contains(record.sample.muscle),
                      record.sample.completedAt > strengthStart,
                      record.sample.completedAt <= moment,
                      let verifiedAt = record.verifiedAt, verifiedAt <= moment else { return }
                value = max(value, record.e1RMGrams)
            }
            maximums[index] = best
        }
        let strength = ProgressionEngine.normalizedStrengthScoreLb(
            maximumsGrams: maximums,
            trackedMuscleGroups: analysis.trackedMuscleGroups,
            muscleUntrackedSince: analysis.muscleUntrackedSince,
            at: moment,
            graceDays: values.strengthDisableGraceDays,
            calendar: calendar)
        let volumeStart = calendar.date(byAdding: .day, value: -values.volumeWindowDays,
                                        to: moment) ?? moment
        let tonnage = analysis.effectiveSets.reduce(into: 0.0) { value, record in
            guard record.sample.completedAt > volumeStart,
                  record.sample.completedAt <= moment,
                  let verifiedAt = record.verifiedAt, verifiedAt <= moment else { return }
            let surge = record.sample.isRestedSurge ? values.restedSurgeMultiplier : 1
            let creditedReps = ProgressionEngine.powerVolumeRepCredit(
                record.sample.reps, effectiveSet: config.effectiveSet)
            value += Double(record.sample.weightGrams) * creditedReps * surge
        }
        let weeks = Double(values.volumeWindowDays) / 7
        let weeklyVolume = weeks > 0
            ? Units.pounds(fromGrams: Int(tonnage.rounded())) / weeks : 0
        let dates = analysis.sessions.filter {
            $0.isFirstQualifyingOfDay && $0.workout.startedAt <= moment
        }.map(\.workout.startedAt)
        let streak = StreakEngine.streakState(
            workoutDates: dates, weeklyTarget: values.streakMinDaysPerWeek,
            calendar: calendar, asOf: moment).weeks
        let multiplier = ProgressionEngine.consistencyFactor(streakWeeks: streak,
                                                             config: values)
        // The indexed path scales PL in over the first N qualifying DAYS; this
        // independent reference has to model the same ramp or the two diverge.
        let distinctDays = Set(dates.map { calendar.dateKey(for: $0) }).count
        let ramp = values.openingRampDays > 0
            ? min(1.0, Double(distinctDays) / Double(values.openingRampDays))
            : 1.0
        let raw = ProgressionEngine.rawPowerLevel(
            strengthScoreLb: strength, weeklyVolumeLb: weeklyVolume,
            consistencyFactor: multiplier, config: values) * ramp
        return ProgressionEngine.PLBreakdown(
            pl: dates.isEmpty ? 0 : Int(raw.rounded()), ssLb: strength,
            wvlLb: weeklyVolume, cm: multiplier, streak: streak, openingRamp: ramp)
    }

    @Test("Indexed trajectory matches full-scan reference across 80 weeks")
    func trajectoryEquivalence() throws {
        let calendar = auditCalendar()
        let config = try ProgressionConfig.load()
        let exercises = [(UUID(), Muscle.chest), (UUID(), Muscle.back)]
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []
        let origin = auditDate(2024, 1, 1, 18)
        for week in 0..<80 {
            for dayOffset in [0, 3] {
                let start = calendar.date(byAdding: .day, value: week * 7 + dayOffset,
                                          to: origin)!
                let workout = auditWorkout(start: start)
                workouts.append(workout)
                let exercise = exercises[dayOffset == 0 ? 0 : 1]
                samples += auditSets(exerciseID: exercise.0, workout: workout,
                                     grams: 70_000 + week * 250,
                                     reps: 5, count: 4).map {
                    SetSample(exerciseID: $0.exerciseID, muscle: exercise.1,
                              weightGrams: $0.weightGrams, reps: $0.reps,
                              isWarmup: false, completedAt: $0.completedAt,
                              workoutID: $0.workoutID,
                              isRestedSurge: week.isMultiple(of: 5))
                }
            }
        }
        let asOf = workouts.last!.endedAt!.addingTimeInterval(600)
        let payload = auditInput(workouts: workouts, sets: samples)
        let analysis = ProgressionEngine.analyze(
            input: payload, config: config, calendar: calendar, asOf: asOf)
        let moments = analysis.sessions.filter(\.isFirstQualifyingOfDay).map(\.endedAt) + [asOf]
        let indexed = ProgressionEngine.buildPLBreakdowns(
            at: moments, analysis: analysis, config: config, calendar: calendar)
        #expect(indexed.count == moments.count)
        for (moment, value) in zip(moments, indexed) {
            let reference = slowBreakdown(at: moment, analysis: analysis,
                                          config: config, calendar: calendar)
            #expect(value.pl == reference.pl)
            #expect(abs(value.ssLb - reference.ssLb) < 0.000_001)
            #expect(abs(value.wvlLb - reference.wvlLb) < 0.000_001)
            #expect(value.streak == reference.streak)
        }
    }
}
