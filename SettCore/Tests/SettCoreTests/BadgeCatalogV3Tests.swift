import Foundation
import Testing
@testable import SettCore

private func badgeCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Madrid")!
    calendar.firstWeekday = 2
    calendar.minimumDaysInFirstWeek = 4
    return calendar
}

private func badgeDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
    badgeCalendar().date(from: DateComponents(year: year, month: month, day: day,
                                               hour: hour))!
}

private func badgeWorkout(id: UUID = UUID(), start: Date,
                          bodyweightGrams: Int? = nil) -> WorkoutSample {
    WorkoutSample(id: id, title: "Badge test", startedAt: start,
                  endedAt: start.addingTimeInterval(3_600),
                  bodyweightGrams: bodyweightGrams, routineID: nil)
}

private func badgeSet(exerciseID: UUID = UUID(), muscle: Muscle,
                      secondary: Muscle? = nil, workout: WorkoutSample,
                      offset: TimeInterval = 600, weightGrams: Int = 100_000) -> SetSample {
    SetSample(exerciseID: exerciseID, muscle: muscle, secondaryMuscle: secondary,
              weightGrams: weightGrams, reps: 5, isWarmup: false,
              completedAt: workout.startedAt.addingTimeInterval(offset),
              workoutID: workout.id)
}

private func badgeWorkingSets(exerciseID: UUID, muscle: Muscle,
                              workout: WorkoutSample, weightGrams: Int,
                              count: Int = 3, startingOffset: Int = 600) -> [SetSample] {
    (0..<count).map { index in
        badgeSet(exerciseID: exerciseID, muscle: muscle, workout: workout,
                 offset: TimeInterval(startingOffset + index * 60), weightGrams: weightGrams)
    }
}

private func badgeInput(workouts: [WorkoutSample], sets: [SetSample],
                        rivalCycles: Int = 0,
                        tracked: Set<Muscle> = Set(Muscle.volumeGroups),
                        untrackedSince: [Muscle: Date] = [:]) -> ProgressionInput {
    ProgressionInput(sets: sets, workouts: workouts, sleep: [], goals: [],
                     previousPeakPL: 0, firstWorkoutDate: workouts.map(\.startedAt).min(),
                     highestSeenRivalForm: 1, rivalCyclesCompleted: rivalCycles,
                     trackedMuscleGroups: tracked,
                     muscleUntrackedSince: untrackedSince)
}

private let sixTrackedGroups: Set<Muscle> = [
    .chest, .back, .shoulders, .biceps, .quadriceps, .core,
]

private let fourRemovedGroups: Set<Muscle> = [
    .triceps, .hamstrings, .glutes, .calves,
]

@Suite("Badge catalog v3 — coverage stability")
struct BadgeCoverageStabilityTests {
    @Test("A recent opt-out cannot immediately shrink Full Arsenal")
    func recentOptOutDoesNotGrant() throws {
        let asOf = badgeDate(2026, 7, 24, 20)
        let workout = badgeWorkout(start: badgeDate(2026, 7, 24, 18))
        let samples = sixTrackedGroups.enumerated().map { index, muscle in
            badgeSet(muscle: muscle, workout: workout,
                     offset: TimeInterval(300 + index * 60))
        }
        let removalDate = badgeCalendar().date(byAdding: .day, value: -7, to: asOf)!
        let input = badgeInput(workouts: [workout], sets: samples,
                               tracked: sixTrackedGroups,
                               untrackedSince: Dictionary(uniqueKeysWithValues:
                                    fourRemovedGroups.map { ($0, removalDate) }))

        let snapshot = ProgressionEngine.compute(input: input,
                                                 config: try ProgressionConfig.load(),
                                                 calendar: badgeCalendar(), asOf: asOf)

        #expect(!snapshot.badges.contains { $0.key == "full_arsenal" })
        #expect(snapshot.badgeProgress["full_arsenal"]?.fraction == 0.6)
        #expect(snapshot.badgeProgress["full_arsenal"]?.earnedLabel == "10 groups")
    }

    @Test("A stable opt-out shrinks coverage and snapshots the earned group count")
    func stableOptOutGrantsWithSnapshot() throws {
        let asOf = badgeDate(2026, 7, 24, 20)
        let workout = badgeWorkout(start: badgeDate(2026, 7, 24, 18))
        let samples = sixTrackedGroups.enumerated().map { index, muscle in
            badgeSet(muscle: muscle, workout: workout,
                     offset: TimeInterval(300 + index * 60))
        }
        let removalDate = badgeCalendar().date(byAdding: .day, value: -35, to: asOf)!
        let input = badgeInput(workouts: [workout], sets: samples,
                               tracked: sixTrackedGroups,
                               untrackedSince: Dictionary(uniqueKeysWithValues:
                                    fourRemovedGroups.map { ($0, removalDate) }))

        let snapshot = ProgressionEngine.compute(input: input,
                                                 config: try ProgressionConfig.load(),
                                                 calendar: badgeCalendar(), asOf: asOf)
        let grant = snapshot.badges.first { $0.key == "full_arsenal" }

        #expect(grant?.valueSnapshot == 6)
        #expect(snapshot.badgeProgress["full_arsenal"]?.fraction == 1)
        #expect(snapshot.badgeProgress["full_arsenal"]?.earnedLabel == "6 groups")
    }

    @Test("Secondary credit contributes volume but never satisfies primary coverage")
    func secondaryDoesNotCoverAGroup() throws {
        let asOf = badgeDate(2026, 7, 24, 20)
        let workout = badgeWorkout(start: badgeDate(2026, 7, 24, 18))
        let primaries = sixTrackedGroups.subtracting([.back])
        var samples = primaries.enumerated().map { index, muscle in
            badgeSet(muscle: muscle, workout: workout,
                     offset: TimeInterval(300 + index * 60))
        }
        samples.append(badgeSet(muscle: .chest, secondary: .back, workout: workout,
                                offset: 900))
        let removalDate = badgeCalendar().date(byAdding: .day, value: -35, to: asOf)!
        let input = badgeInput(workouts: [workout], sets: samples,
                               tracked: sixTrackedGroups,
                               untrackedSince: Dictionary(uniqueKeysWithValues:
                                    fourRemovedGroups.map { ($0, removalDate) }))

        let snapshot = ProgressionEngine.compute(input: input,
                                                 config: try ProgressionConfig.load(),
                                                 calendar: badgeCalendar(), asOf: asOf)

        #expect(!snapshot.badges.contains { $0.key == "full_arsenal" })
        #expect(snapshot.badgeProgress["full_arsenal"]?.fraction == 5.0 / 6.0)
    }

    @Test("Full Arsenal includes the exact seven-day boundary, but nothing older")
    func fullArsenalWindowBoundary() throws {
        let candidateDate = badgeDate(2026, 7, 24, 18)
        let exactStart = badgeCalendar().date(byAdding: .day, value: -7,
                                              to: candidateDate)!
        let asOf = candidateDate.addingTimeInterval(3_600)
        let tracked: Set<Muscle> = [.chest, .back]
        let removed = Set(Muscle.volumeGroups).subtracting(tracked)
        let removalDate = badgeCalendar().date(byAdding: .day, value: -35,
                                               to: candidateDate)!
        let untrackedSince = Dictionary(uniqueKeysWithValues:
            removed.map { ($0, removalDate) })

        func snapshot(firstSampleAt firstDate: Date) throws -> ProgressionSnapshot {
            let first = badgeWorkout(start: firstDate)
            let candidate = badgeWorkout(start: candidateDate)
            let samples = [
                badgeSet(muscle: .chest, workout: first, offset: 0),
                badgeSet(muscle: .back, workout: candidate, offset: 0),
            ]
            return ProgressionEngine.compute(
                input: badgeInput(workouts: [first, candidate], sets: samples,
                                  tracked: tracked, untrackedSince: untrackedSince),
                config: try ProgressionConfig.load(),
                calendar: badgeCalendar(), asOf: asOf)
        }

        let exact = try snapshot(firstSampleAt: exactStart)
        let outside = try snapshot(firstSampleAt: exactStart.addingTimeInterval(-0.001))

        #expect(exact.badges.first { $0.key == "full_arsenal" }?.earnedAt == candidateDate)
        #expect(!outside.badges.contains { $0.key == "full_arsenal" })
    }

    @Test("Full Arsenal stays responsive with a long incomplete history")
    func fullArsenalLongIncompleteHistory() throws {
        let workout = badgeWorkout(start: badgeDate(2026, 7, 24, 18))
        let exerciseID = UUID()
        let samples = (0..<5_000).map { index in
            badgeSet(exerciseID: exerciseID, muscle: .chest, workout: workout,
                     offset: 60 + TimeInterval(index) * 0.01)
        }
        let input = badgeInput(workouts: [workout], sets: samples)

        let clock = ContinuousClock()
        let started = clock.now
        let snapshot = ProgressionEngine.compute(input: input,
                                                 config: try ProgressionConfig.load(),
                                                 calendar: badgeCalendar(),
                                                 asOf: workout.endedAt!)
        let elapsed = started.duration(to: clock.now)

        #expect(!snapshot.badges.contains { $0.key == "full_arsenal" })
        #expect(elapsed < .seconds(5), "Full Arsenal evaluation took \(elapsed)")
    }
}

private func eightWeekStrengthHistory(bodyweightGrams: Int?)
    -> (workouts: [WorkoutSample], sets: [SetSample]) {
    let firstMonday = badgeDate(2026, 5, 25, 18)
    let groups: [Muscle] = [.chest, .back, .shoulders, .biceps, .triceps, .quadriceps]
    let exercises = Dictionary(uniqueKeysWithValues: groups.map { ($0, UUID()) })
    var workouts: [WorkoutSample] = []
    var samples: [SetSample] = []
    // TWO sessions a week across the eight weeks: still 8 LOGGED WEEKS for the history
    // gates, but 16 distinct qualifying days so the opening PL ramp (12 days) is fully
    // calibrated — otherwise these fixtures measure the ramp instead of the badge.
    for week in 0..<8 {
        for dayOffset in [0, 3] {
            let start = badgeCalendar().date(byAdding: .day, value: week * 7 + dayOffset,
                                             to: firstMonday)!
            let workout = badgeWorkout(start: start, bodyweightGrams: bodyweightGrams)
            workouts.append(workout)
            for (groupIndex, muscle) in groups.enumerated() {
                for setIndex in 0..<3 {
                    samples.append(badgeSet(exerciseID: exercises[muscle]!, muscle: muscle,
                                            workout: workout,
                                            offset: TimeInterval(300 + groupIndex * 180 + setIndex * 45),
                                            weightGrams: 140_000))
                }
            }
        }
    }
    return (workouts, samples)
}

@Suite("Badge catalog v3 — gates and progress")
struct BadgeGateAndProgressTests {
    @Test("Heavy Day counts every qualifying session, including a second same-day record")
    func heavyDayCountsSessionsNotDays() throws {
        let exerciseID = UUID()
        let first = badgeDate(2026, 7, 1, 8)
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        for day in 0..<10 {
            let start = badgeCalendar().date(byAdding: .day, value: day, to: first)!
            let workout = badgeWorkout(start: start)
            workouts.append(workout)
            samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .back,
                                        workout: workout, weightGrams: 100_000)
        }

        let recordDay = badgeCalendar().date(byAdding: .day, value: 10, to: first)!
        let ordinary = badgeWorkout(start: recordDay)
        let record = badgeWorkout(start: recordDay.addingTimeInterval(6 * 3_600))
        workouts += [ordinary, record]
        samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .back,
                                    workout: ordinary, weightGrams: 100_000)
        samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .back,
                                    workout: record, weightGrams: 200_000)

        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: record.endedAt!.addingTimeInterval(60))

        #expect(snapshot.badges.first { $0.key == "heavy_day" }?.workoutID == record.id)
    }

    @Test("Chamber Resident checks every qualifying session on an on-plan week")
    func chamberResidentIncludesSecondSameDaySession() throws {
        let exerciseID = UUID()
        let baseline = badgeWorkout(start: badgeDate(2026, 7, 3, 12))
        let monday = badgeWorkout(start: badgeDate(2026, 7, 6, 12))
        let wednesday = badgeWorkout(start: badgeDate(2026, 7, 8, 12))
        let friday = badgeWorkout(start: badgeDate(2026, 7, 10, 12))
        let fridayRegression = badgeWorkout(start: badgeDate(2026, 7, 10, 18))
        let cleanWorkouts = [baseline, monday, wednesday, friday]
        var cleanSets: [SetSample] = []
        for (workout, weight) in zip(cleanWorkouts, [80_000, 90_000, 100_000, 110_000]) {
            cleanSets += badgeWorkingSets(exerciseID: exerciseID, muscle: .chest,
                                          workout: workout, weightGrams: weight)
        }
        let asOf = badgeDate(2026, 7, 13, 12)
        let config = try ProgressionConfig.load()

        let clean = ProgressionEngine.compute(
            input: badgeInput(workouts: cleanWorkouts, sets: cleanSets),
            config: config, calendar: badgeCalendar(), asOf: asOf)
        #expect(clean.badges.contains { $0.key == "chamber_resident" })

        let regressionSets = badgeWorkingSets(exerciseID: exerciseID, muscle: .chest,
                                              workout: fridayRegression,
                                              weightGrams: 70_000)
        let withRegression = ProgressionEngine.compute(
            input: badgeInput(workouts: cleanWorkouts + [fridayRegression],
                              sets: cleanSets + regressionSets),
            config: config, calendar: badgeCalendar(), asOf: asOf)

        #expect(!withRegression.badges.contains { $0.key == "chamber_resident" })
    }

    @Test("Peak Week median includes empty calendar weeks without weakening its logged-week gate")
    func peakWeekUsesTrailingCalendarWeeks() throws {
        let exerciseID = UUID()
        let first = badgeDate(2026, 1, 5, 12)
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        // Eight logged weeks spread across fifteen calendar weeks. At the eighth
        // logged week, the prior 12-week median contains six real weeks and six
        // zeroes; treating those zeroes as missing would incorrectly keep the
        // baseline at a full training week's tonnage.
        for calendarWeek in stride(from: 0, through: 14, by: 2) {
            let start = badgeCalendar().date(byAdding: .weekOfYear,
                                             value: calendarWeek, to: first)!
            let workout = badgeWorkout(start: start)
            workouts.append(workout)
            samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .back,
                                        workout: workout, weightGrams: 100_000)
        }
        let asOf = workouts.last!.endedAt!.addingTimeInterval(60)
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(), asOf: asOf)

        #expect(snapshot.badges.contains { $0.key == "peak_week" })
    }

    @Test("Deload Discipline recognizes a zero-workout ISO week between build and return")
    func deloadRecognizesEmptyWeek() throws {
        let exerciseID = UUID()
        let first = badgeDate(2026, 1, 5, 12)
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        for week in 0..<8 {
            let start = badgeCalendar().date(byAdding: .weekOfYear, value: week, to: first)!
            let workout = badgeWorkout(start: start)
            workouts.append(workout)
            samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .quadriceps,
                                        workout: workout, weightGrams: 100_000)
        }
        // Week 8 is the deliberate zero-volume deload; week 9 returns to baseline.
        let comebackStart = badgeCalendar().date(byAdding: .weekOfYear, value: 9, to: first)!
        let comeback = badgeWorkout(start: comebackStart)
        workouts.append(comeback)
        samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .quadriceps,
                                    workout: comeback, weightGrams: 100_000)

        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: comeback.endedAt!.addingTimeInterval(60))

        #expect(snapshot.badges.contains { $0.key == "deload_discipline" })
    }

    @Test("Atlas Month cannot hide an over-ceiling ISO week across window slices")
    func atlasUsesISOWeekCeilings() throws {
        let primaryExercise = UUID()
        let secondaryExercise = UUID()
        let first = badgeDate(2026, 1, 5, 12)
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        // Establish sixteen logged weeks and a 32-set best 28-day window, while
        // every individual ISO week remains safely below chest's 20-set ceiling.
        for week in 0..<16 {
            let start = badgeCalendar().date(byAdding: .weekOfYear, value: week, to: first)!
            let workout = badgeWorkout(start: start)
            workouts.append(workout)
            samples += badgeWorkingSets(exerciseID: primaryExercise, muscle: .chest,
                                        workout: workout, weightGrams: 100_000,
                                        count: 4)
            samples += badgeWorkingSets(exerciseID: secondaryExercise, muscle: .chest,
                                        workout: workout, weightGrams: 100_000,
                                        count: 4, startingOffset: 1_200)
        }

        // In week 20, 24 chest sets cross the ISO ceiling. The Mon–Wed 18 and Thu 6
        // would sit in separate arbitrary Wednesday-anchored seven-day slices.
        for day in 0..<4 {
            let week20 = badgeCalendar().date(byAdding: .weekOfYear, value: 20, to: first)!
            let start = badgeCalendar().date(byAdding: .day, value: day, to: week20)!
            let workout = badgeWorkout(start: start)
            workouts.append(workout)
            samples += badgeWorkingSets(exerciseID: primaryExercise, muscle: .chest,
                                        workout: workout, weightGrams: 100_000,
                                        count: 6)
        }

        // Nine more sets on Wednesday of week 22 make the active 28-day window a
        // 33-set personal record. Atlas must still reject it because ISO week 20
        // held 24 sets, even though no old arbitrary slice held more than 18.
        let candidateStart = badgeCalendar().date(byAdding: .weekOfYear,
                                                  value: 22, to: first)!
        let candidate = badgeWorkout(start: badgeCalendar().date(
            byAdding: .day, value: 2, to: candidateStart)!)
        workouts.append(candidate)
        samples += badgeWorkingSets(exerciseID: primaryExercise, muscle: .chest,
                                    workout: candidate, weightGrams: 100_000,
                                    count: 6)
        samples += badgeWorkingSets(exerciseID: secondaryExercise, muscle: .chest,
                                    workout: candidate, weightGrams: 100_000,
                                    count: 3, startingOffset: 1_200)

        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: candidate.endedAt!.addingTimeInterval(60))

        #expect(!snapshot.badges.contains { $0.key == "atlas_month" })
    }

    @Test("Power-to-Weight never substitutes a default for missing bodyweight")
    func nilBodyweightCannotQualify() throws {
        let history = eightWeekStrengthHistory(bodyweightGrams: nil)
        let asOf = history.workouts.last!.endedAt!.addingTimeInterval(60)
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: history.workouts, sets: history.sets),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(), asOf: asOf)

        #expect(snapshot.powerLevel > 6_000)
        #expect(!snapshot.badges.contains { $0.key == "power_to_weight" })
        #expect(snapshot.badgeProgress["power_to_weight"]?.fraction == 0)
    }

    @Test("Logged bodyweight and eight logged weeks unlock honest relative strength")
    func bodyweightAndHistoryQualify() throws {
        let history = eightWeekStrengthHistory(bodyweightGrams: 70_000)
        let asOf = history.workouts.last!.endedAt!.addingTimeInterval(60)
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: history.workouts, sets: history.sets),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(), asOf: asOf)

        #expect(snapshot.badges.contains { $0.key == "power_to_weight" })
        #expect(snapshot.badgeProgress["power_to_weight"]?.fraction == 1)
    }

    @Test("Singularity Witnessed requires a completed rebirth cycle")
    func singularityRequiresRebirth() throws {
        let history = eightWeekStrengthHistory(bodyweightGrams: 70_000)
        let asOf = history.workouts.last!.endedAt!.addingTimeInterval(60)
        let config = try ProgressionConfig.load()
        let before = ProgressionEngine.compute(
            input: badgeInput(workouts: history.workouts, sets: history.sets),
            config: config, calendar: badgeCalendar(), asOf: asOf)
        let after = ProgressionEngine.compute(
            input: badgeInput(workouts: history.workouts, sets: history.sets,
                              rivalCycles: 1),
            config: config, calendar: badgeCalendar(), asOf: asOf)

        #expect(before.powerLevel >= 9_000)
        #expect(!before.badges.contains { $0.key == "singularity_witness" })
        #expect(after.badges.contains { $0.key == "singularity_witness" })
    }

    @Test("Binary feats omit cached progress and progress fractions clamp")
    func binaryProgressIsAbsent() throws {
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: [], sets: []),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: badgeDate(2026, 7, 24))

        for key in ["heavy_day", "perfect_form", "in_the_zone", "chamber_resident"] {
            #expect(snapshot.badgeProgress[key] == nil)
        }
        #expect(BadgeProgress(fraction: -0.5).fraction == 0)
        #expect(BadgeProgress(fraction: 1.5).fraction == 1)
    }
}
