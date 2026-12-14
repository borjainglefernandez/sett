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
                          bodyweightGrams: Int? = nil,
                          title: String = "Badge test",
                          routineID: UUID? = nil,
                          isRestedSurge: Bool = false,
                          phase: TrainingPhase = .maintaining,
                          duration: TimeInterval = 3_600) -> WorkoutSample {
    WorkoutSample(id: id, title: title, startedAt: start,
                  endedAt: start.addingTimeInterval(duration),
                  bodyweightGrams: bodyweightGrams, routineID: routineID,
                  isRestedSurge: isRestedSurge,
                  phase: phase)
}

private func badgeSet(exerciseID: UUID = UUID(), muscle: Muscle,
                      secondary: Muscle? = nil, workout: WorkoutSample,
                      offset: TimeInterval = 600, weightGrams: Int = 100_000,
                      reps: Int = 5) -> SetSample {
    SetSample(exerciseID: exerciseID, muscle: muscle, secondaryMuscle: secondary,
              weightGrams: weightGrams, reps: reps, isWarmup: false,
              completedAt: workout.startedAt.addingTimeInterval(offset),
              workoutID: workout.id)
}

private func badgeWorkingSets(exerciseID: UUID, muscle: Muscle,
                              workout: WorkoutSample, weightGrams: Int,
                              reps: Int = 5, count: Int = 8,
                              startingOffset: Int = 600) -> [SetSample] {
    (0..<count).map { index in
        badgeSet(exerciseID: exerciseID, muscle: muscle, workout: workout,
                 offset: TimeInterval(startingOffset + index * 60),
                 weightGrams: weightGrams, reps: reps)
    }
}

private func badgeInput(workouts: [WorkoutSample], sets: [SetSample],
                        sleep: [SleepSample] = [],
                        goals: [GoalSample] = [],
                        rivalCycles: Int = 0,
                        tracked: Set<Muscle> = Set(Muscle.volumeGroups),
                        untrackedSince: [Muscle: Date] = [:],
                        activeRoutineIDs: Set<UUID> = [],
                        vacationWeeks: Set<String> = [],
                        deloadWeeks: Set<String> = [],
                        plannedDays: Int = 3) -> ProgressionInput {
    ProgressionInput(sets: sets, workouts: workouts, sleep: sleep, goals: goals,
                     previousPeakPL: 0, firstWorkoutDate: workouts.map(\.startedAt).min(),
                     highestSeenRivalForm: 1, rivalCyclesCompleted: rivalCycles,
                     trackedMuscleGroups: tracked,
                     muscleUntrackedSince: untrackedSince,
                     activeRoutineIDs: activeRoutineIDs,
                     declaredVacationWeekKeys: vacationWeeks,
                     declaredDeloadWeekKeys: deloadWeeks,
                     plannedDaysPerWeek: plannedDays)
}

private let sixTrackedGroups: Set<Muscle> = [
    .chest, .back, .shoulders, .biceps, .quadriceps, .core,
]

private let fourRemovedGroups: Set<Muscle> = [
    .triceps, .hamstrings, .glutes, .calves,
]

@Suite("Badge catalog v3 — coverage stability")
struct BadgeCoverageStabilityTests {
    @Test("Balanced Cycles use only enabled groups and bank one fixed 14-day period")
    func balancedCyclesUseEnabledGroups() throws {
        let firstMonday = badgeDate(2026, 7, 6, 12)
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        // Two logged weeks calibrate the counter. The first complete cycle then
        // runs from the Monday of week 3 through the end of week 4.
        for week in 0..<2 {
            let start = badgeCalendar().date(byAdding: .weekOfYear,
                                             value: week, to: firstMonday)!
            let workout = badgeWorkout(start: start)
            workouts.append(workout)
            samples += badgeWorkingSets(exerciseID: UUID(), muscle: .chest,
                                        workout: workout, weightGrams: 60_000)
        }
        for dayOffset in [14, 21] {
            let start = badgeCalendar().date(byAdding: .day,
                                             value: dayOffset, to: firstMonday)!
            let workout = badgeWorkout(start: start)
            workouts.append(workout)
            for (index, muscle) in sixTrackedGroups.sorted(by: {
                $0.rawValue < $1.rawValue
            }).enumerated() {
                samples += badgeWorkingSets(exerciseID: UUID(), muscle: muscle,
                                            workout: workout, weightGrams: 60_000,
                                            count: 2,
                                            startingOffset: 300 + index * 150)
            }
        }
        let asOf = badgeCalendar().date(byAdding: .day, value: 28,
                                        to: firstMonday)!.addingTimeInterval(60)
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples,
                              tracked: sixTrackedGroups),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(), asOf: asOf)

        #expect(snapshot.badges.contains { $0.key == "twice_struck" })
        #expect(snapshot.badgeProgress["twice_struck"]?.fraction == 1)
        #expect(abs((snapshot.badgeProgress["in_the_zone"]?.fraction ?? 0)
                    - (1.0 / 14.0)) < 0.000_001)
    }

    @Test("Arsenal Marks require repeated exercise days and ignore same-day extras")
    func arsenalMarksRequireDistinctDays() throws {
        let first = badgeWorkout(start: badgeDate(2026, 7, 6, 18))
        let second = badgeWorkout(start: badgeDate(2026, 7, 13, 18))
        let exercises = (0..<12).map { _ in UUID() }

        func samples(for workout: WorkoutSample) -> [SetSample] {
            exercises.enumerated().flatMap { exerciseIndex, exerciseID in
                (0..<2).map { setIndex in
                    badgeSet(exerciseID: exerciseID, muscle: .chest,
                             workout: workout,
                             offset: TimeInterval(300 + exerciseIndex * 120 + setIndex * 45))
                }
            }
        }

        let oneDay = ProgressionEngine.compute(
            input: badgeInput(workouts: [first], sets: samples(for: first)),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: first.endedAt!)
        #expect(!oneDay.badges.contains { $0.key == "explorer" })
        #expect(oneDay.badgeProgress["explorer"]?.fraction == 0)

        let repeated = ProgressionEngine.compute(
            input: badgeInput(workouts: [first, second],
                              sets: samples(for: first) + samples(for: second)),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: second.endedAt!)
        #expect(repeated.badges.first { $0.key == "explorer" }?.valueSnapshot == 12)
        #expect(repeated.badgeProgress["explorer"]?.earnedLabel == "12 arsenal marks")

        let sameDay = badgeWorkout(start: badgeDate(2026, 7, 6, 20))
        let duplicated = ProgressionEngine.compute(
            input: badgeInput(workouts: [first, sameDay],
                              sets: samples(for: first) + samples(for: sameDay)),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: sameDay.endedAt!)
        #expect(!duplicated.badges.contains { $0.key == "explorer" })
        #expect(duplicated.badgeProgress["explorer"]?.fraction == 0)
    }

    @Test("Complete Coverage Weeks accept compound secondary credit")
    func coverageWeeksAcceptSecondaryCredit() throws {
        let firstMonday = badgeDate(2026, 7, 6, 18)
        let tracked: Set<Muscle> = [.chest, .back]
        let removed = Set(Muscle.volumeGroups).subtracting(tracked)
        let removalDate = badgeCalendar().date(byAdding: .day, value: -35,
                                               to: firstMonday)!
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        for week in 0..<3 {
            for dayOffset in [0, 3] {
                let start = badgeCalendar().date(byAdding: .day,
                                                 value: week * 7 + dayOffset,
                                                 to: firstMonday)!
                let workout = badgeWorkout(start: start)
                workouts.append(workout)
                let firstExercise = UUID()
                let secondExercise = UUID()
                for index in 0..<4 {
                    samples.append(badgeSet(
                        exerciseID: firstExercise, muscle: .chest,
                        secondary: dayOffset == 0 ? .back : nil,
                        workout: workout, offset: TimeInterval(300 + index * 60)))
                    samples.append(badgeSet(
                        exerciseID: secondExercise, muscle: .chest,
                        workout: workout, offset: TimeInterval(600 + index * 60)))
                }
            }
        }
        let asOf = badgeCalendar().date(byAdding: .day, value: 21,
                                        to: firstMonday)!.addingTimeInterval(1)
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(
                workouts: workouts, sets: samples, tracked: tracked,
                untrackedSince: Dictionary(uniqueKeysWithValues:
                    removed.map { ($0, removalDate) })),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(), asOf: asOf)

        #expect(snapshot.badges.first { $0.key == "full_circle" }?.valueSnapshot == 3)
        #expect(snapshot.badgeProgress["full_circle"]?.earnedLabel == "3 coverage weeks")
    }

    @Test("A recent opt-out cannot immediately shrink Complete Coverage Weeks")
    func recentOptOutDoesNotGrant() throws {
        let firstMonday = badgeDate(2026, 7, 6, 18)
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []
        for week in 0..<3 {
            for dayOffset in [0, 3] {
                let start = badgeCalendar().date(byAdding: .day,
                                                 value: week * 7 + dayOffset,
                                                 to: firstMonday)!
                let workout = badgeWorkout(start: start)
                workouts.append(workout)
                samples += badgeWorkingSets(exerciseID: UUID(), muscle: .chest,
                                            workout: workout, weightGrams: 60_000,
                                            count: 4)
                samples += badgeWorkingSets(exerciseID: UUID(), muscle: .chest,
                                            workout: workout, weightGrams: 60_000,
                                            count: 4, startingOffset: 1_200)
            }
        }
        let asOf = badgeCalendar().date(byAdding: .day, value: 21,
                                        to: firstMonday)!.addingTimeInterval(1)
        let removalDate = badgeCalendar().date(byAdding: .day, value: -7, to: asOf)!
        let input = badgeInput(
            workouts: workouts, sets: samples, tracked: [.chest],
            untrackedSince: Dictionary(uniqueKeysWithValues:
                Set(Muscle.volumeGroups).subtracting([.chest]).map { ($0, removalDate) }))

        let snapshot = ProgressionEngine.compute(
            input: input, config: try ProgressionConfig.load(),
            calendar: badgeCalendar(), asOf: asOf)

        #expect(!snapshot.badges.contains { $0.key == "full_circle" })
        #expect(snapshot.badgeProgress["full_circle"]?.fraction == 0)
    }

    @Test("Coverage Blocks bank three of four weeks without demanding a streak")
    func coverageBlocksBankThreeOfFour() throws {
        let firstMonday = badgeDate(2026, 7, 6, 18)
        let tracked: Set<Muscle> = [.chest]
        let removed = Set(Muscle.volumeGroups).subtracting(tracked)
        let removalDate = badgeCalendar().date(byAdding: .day, value: -35,
                                               to: firstMonday)!
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []
        // Weeks 0, 1, and 3 pass; week 2 is deliberately empty.
        for week in [0, 1, 3] {
            for dayOffset in [0, 3] {
                let start = badgeCalendar().date(byAdding: .day,
                                                 value: week * 7 + dayOffset,
                                                 to: firstMonday)!
                let workout = badgeWorkout(start: start)
                workouts.append(workout)
                samples += badgeWorkingSets(exerciseID: UUID(), muscle: .chest,
                                            workout: workout, weightGrams: 60_000,
                                            count: 4)
                samples += badgeWorkingSets(exerciseID: UUID(), muscle: .chest,
                                            workout: workout, weightGrams: 60_000,
                                            count: 4, startingOffset: 1_200)
            }
        }
        let asOf = badgeCalendar().date(byAdding: .day, value: 28,
                                        to: firstMonday)!.addingTimeInterval(1)
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(
                workouts: workouts, sets: samples, tracked: tracked,
                untrackedSince: Dictionary(uniqueKeysWithValues:
                    removed.map { ($0, removalDate) })),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(), asOf: asOf)

        #expect(snapshot.badges.first { $0.key == "well_tended" }?.valueSnapshot == 1)
        #expect(snapshot.badgeProgress["well_tended"]?.earnedLabel == "1 coverage block")
    }

    @Test("Gosi counters stay responsive with a long incomplete history")
    func gosiCountersStayResponsive() throws {
        let workout = badgeWorkout(start: badgeDate(2026, 7, 24, 18))
        let exerciseID = UUID()
        let samples = (0..<5_000).map { index in
            badgeSet(exerciseID: exerciseID, muscle: .chest, workout: workout,
                     offset: 60 + TimeInterval(index) * 0.01)
        }
        let clock = ContinuousClock()
        let started = clock.now
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: [workout], sets: samples),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: workout.endedAt!)
        let elapsed = started.duration(to: clock.now)

        #expect(!snapshot.badges.contains { $0.key == "explorer" })
        #expect(elapsed < .seconds(5), "Gosi evaluation took \(elapsed)")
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
    @Test("Heavy Day freezes ten workouts and rewards higher same-exercise productivity")
    func heavyDayNeedsTenPriorSessionsNotTwelveWeeks() throws {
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

        let ordinaryDay = badgeCalendar().date(byAdding: .day, value: 10, to: first)!
        let ordinary = badgeWorkout(start: ordinaryDay)
        let record = badgeWorkout(start: badgeCalendar().date(
            byAdding: .day, value: 11, to: first)!)
        workouts += [ordinary, record]
        samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .back,
                                    workout: ordinary, weightGrams: 100_000)
        samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .back,
                                    workout: record, weightGrams: 110_000)

        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: record.endedAt!.addingTimeInterval(60))

        #expect(snapshot.badges.first { $0.key == "heavy_day" }?.workoutID == record.id)
        #expect(snapshot.badgeProgress["heavy_day"]?.fraction == 1)
    }

    @Test("Nyra presence badges count Active Weeks without consulting a workout plan")
    func nyraPresenceUsesTwoDistinctDays() throws {
        let exerciseID = UUID()
        let firstMonday = badgeDate(2026, 1, 5, 12)
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        // Twenty-five calendar weeks with one complete week off still contain the
        // 24 Active Weeks required by Chamber Resident. A deliberately impossible
        // seven-day "plan" proves the rule is inferred only from actual training.
        for week in 0..<25 where week != 10 {
            for dayOffset in [0, 3] {
                let start = badgeCalendar().date(byAdding: .day,
                                                 value: week * 7 + dayOffset,
                                                 to: firstMonday)!
                let workout = badgeWorkout(start: start)
                workouts.append(workout)
                samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .chest,
                                            workout: workout, weightGrams: 80_000)
            }
        }

        let asOf = badgeCalendar().date(byAdding: .weekOfYear, value: 25,
                                        to: firstMonday)!
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples, plannedDays: 7),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(), asOf: asOf)

        #expect(snapshot.badges.first { $0.key == "chamber_resident" }?.valueSnapshot == 24)
        #expect(snapshot.badgeProgress["chamber_resident"]?.fraction == 1)
        #expect(snapshot.badges.contains { $0.key == "ignition" })
        #expect(snapshot.badges.contains { $0.key == "steady_flame" })
    }

    @Test("Nyra Rhythm Blocks need three Active Weeks out of each fixed four")
    func nyraRhythmBlocksAreSimpleAndCumulative() throws {
        let calendar = badgeCalendar()
        let firstMonday = badgeDate(2026, 1, 5, 18)
        let exerciseID = UUID()
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        // One missed week in each fixed four-week block is allowed. Start times and
        // durations deliberately vary above the shared 25-minute qualification floor;
        // Nyra adds no separate clock-time regularity test.
        for week in 0..<12 where ![2, 6, 10].contains(week) {
            for day in [0, 3] {
                let start = calendar.date(byAdding: .day, value: week * 7 + day,
                                          to: firstMonday)!
                    .addingTimeInterval(TimeInterval((week % 4) * 2_700))
                let workout = badgeWorkout(start: start,
                                           duration: TimeInterval(1_800 + week * 90))
                workouts.append(workout)
                samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .chest,
                                            workout: workout, weightGrams: 80_000)
            }
        }
        let asOf = calendar.date(byAdding: .weekOfYear, value: 12,
                                 to: firstMonday)!
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples, plannedDays: 7),
            config: try ProgressionConfig.load(), calendar: calendar, asOf: asOf)

        #expect(snapshot.badges.first { $0.key == "clockwork" }?.valueSnapshot == 3)
        #expect(snapshot.badgeProgress["clockwork"]?.fraction == 1)
        #expect(snapshot.badges.contains { $0.key == "even_burn" })
    }

    @Test("Failed Rhythm Blocks never erase Nyra's previously banked blocks")
    func nyraRhythmMissesDoNotResetBankedProgress() throws {
        let calendar = badgeCalendar()
        let firstMonday = badgeDate(2026, 1, 5, 18)
        let exerciseID = UUID()
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        // Blocks 1-2 pass, block 3 fails with two empty weeks, and blocks 4-8 pass.
        // Undimmed therefore lands at the end of block 8 with seven banked blocks.
        for week in 0..<32 where ![8, 9].contains(week) {
            for day in [0, 3] {
                let start = calendar.date(byAdding: .day, value: week * 7 + day,
                                          to: firstMonday)!
                let workout = badgeWorkout(start: start)
                workouts.append(workout)
                samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .back,
                                            workout: workout, weightGrams: 100_000)
            }
        }

        let asOf = calendar.date(byAdding: .weekOfYear, value: 32,
                                 to: firstMonday)!
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples),
            config: try ProgressionConfig.load(), calendar: calendar, asOf: asOf)
        #expect(snapshot.badges.first { $0.key == "undimmed" }?.valueSnapshot == 7)
        #expect(snapshot.badgeProgress["undimmed"]?.fraction == 1)
    }

    @Test("Nyra reliability badges use one rolling Active-Week fraction")
    func nyraReliabilityWindowsAllowOrdinaryMisses() throws {
        let calendar = badgeCalendar()
        let firstMonday = badgeDate(2025, 1, 6, 18)
        let exerciseID = UUID()
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        // Exactly 72 Active Weeks in 84: one ordinary week off in every seven.
        // Extra sessions, declared plans, sleep, volume and workout time are absent
        // from the contract; only two real training days inside an Active Week count.
        for week in 0..<84 where week % 7 != 6 {
            for day in [0, 3] {
                let start = calendar.date(byAdding: .day, value: week * 7 + day,
                                          to: firstMonday)!
                let workout = badgeWorkout(start: start)
                workouts.append(workout)
                samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .shoulders,
                                            workout: workout, weightGrams: 50_000)
            }
        }

        let asOf = calendar.date(byAdding: .weekOfYear, value: 84,
                                 to: firstMonday)!
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples, plannedDays: 7),
            config: try ProgressionConfig.load(), calendar: calendar, asOf: asOf)

        for key in ["pilot_light", "long_vigil", "unbroken_cadence", "unbroken_year"] {
            #expect(snapshot.badges.contains { $0.key == key }, "missing \(key)")
            #expect(snapshot.badgeProgress[key]?.fraction == 1)
        }
        #expect(snapshot.badges.first { $0.key == "unbroken_year" }?.valueSnapshot == 72)
    }

    @Test("Bullseye requires a second mature call and rejects a six-percent overshoot")
    func bullseyePrecisionContract() throws {
        let calendar = badgeCalendar()
        let exerciseID = UUID()
        let firstDeclared = badgeDate(2026, 1, 1, 12)
        let secondDeclared = calendar.date(byAdding: .weekOfYear, value: 8,
                                           to: firstDeclared)!
        let landedAt = calendar.date(byAdding: .day, value: 14,
                                     to: secondDeclared)!
        let firstCall = GoalSample(
            id: UUID(), kind: .prTarget, targetValue: 110_000,
            exerciseID: exerciseID, startDate: firstDeclared, endDate: nil,
            isActive: false, completedAt: badgeDate(2026, 1, 20, 12),
            createdAt: firstDeclared)
        let secondCall = GoalSample(
            id: UUID(), kind: .prTarget, targetValue: 121_000,
            exerciseID: exerciseID, startDate: secondDeclared, endDate: nil,
            isActive: false, completedAt: landedAt, createdAt: secondDeclared)

        func history(finalWeight: Int) -> (workouts: [WorkoutSample], sets: [SetSample]) {
            let priorDates = [
                badgeDate(2026, 1, 5, 18), badgeDate(2026, 1, 12, 18),
                badgeDate(2026, 1, 19, 18), badgeDate(2026, 2, 2, 18),
            ]
            let chaseDates = [
                secondDeclared,
                calendar.date(byAdding: .day, value: 5, to: secondDeclared)!,
                calendar.date(byAdding: .day, value: 10, to: secondDeclared)!,
                landedAt,
            ]
            var workouts: [WorkoutSample] = []
            var samples: [SetSample] = []
            for date in priorDates {
                let workout = badgeWorkout(start: date)
                workouts.append(workout)
                samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .chest,
                                            workout: workout, weightGrams: 100_000)
            }
            for (index, date) in chaseDates.enumerated() {
                let workout = badgeWorkout(start: date)
                workouts.append(workout)
                samples += badgeWorkingSets(
                    exerciseID: exerciseID, muscle: .chest, workout: workout,
                    weightGrams: index == chaseDates.count - 1 ? finalWeight : 100_000)
            }
            return (workouts, samples)
        }

        let config = try ProgressionConfig.load()
        let precise = history(finalWeight: 104_000) // e1RM 121,333: +0.28% landing
        let landed = ProgressionEngine.compute(
            input: badgeInput(workouts: precise.workouts, sets: precise.sets,
                              goals: [firstCall, secondCall]),
            config: config, calendar: calendar,
            asOf: landedAt.addingTimeInterval(4_000))
        #expect(landed.badges.contains { $0.key == "bullseye" })

        let overshot = history(finalWeight: 110_000) // e1RM 128,333: +6.06%
        let missed = ProgressionEngine.compute(
            input: badgeInput(workouts: overshot.workouts, sets: overshot.sets,
                              goals: [firstCall, secondCall]),
            config: config, calendar: calendar,
            asOf: landedAt.addingTimeInterval(4_000))
        #expect(!missed.badges.contains { $0.key == "bullseye" })
        #expect((missed.badgeProgress["bullseye"]?.fraction ?? 1) < 1)
    }

    @Test("Forward Sessions are like-for-like, plan-free, and limited to one per day")
    func zynForwardSessionsResistFarming() throws {
        let calendar = badgeCalendar()
        let first = badgeDate(2026, 1, 5, 18)
        let exercises = [UUID(), UUID()]

        func history(dayOffsets: [Int], weights: [Int], setCounts: [Int]? = nil)
            -> (workouts: [WorkoutSample], sets: [SetSample]) {
            var workouts: [WorkoutSample] = []
            var samples: [SetSample] = []
            for (index, dayOffset) in dayOffsets.enumerated() {
                let start = calendar.date(byAdding: .day, value: dayOffset, to: first)!
                let workout = badgeWorkout(start: start)
                workouts.append(workout)
                for (exerciseIndex, exerciseID) in exercises.enumerated() {
                    samples += badgeWorkingSets(
                        exerciseID: exerciseID,
                        muscle: exerciseIndex == 0 ? .chest : .back,
                        workout: workout, weightGrams: weights[index],
                        count: setCounts?[index] ?? 4,
                        startingOffset: 300 + exerciseIndex * 600)
                }
            }
            return (workouts, samples)
        }

        // One reference day plus four honest forward days earns Momentum. No
        // routine or declared plan is needed.
        let honest = history(dayOffsets: [0, 1, 2, 3, 4],
                             weights: [100_000, 100_000, 101_000, 101_000, 102_000])
        let earned = ProgressionEngine.compute(
            input: badgeInput(workouts: honest.workouts, sets: honest.sets,
                              activeRoutineIDs: []),
            config: try ProgressionConfig.load(), calendar: calendar,
            asOf: honest.workouts.last!.endedAt!)
        #expect(earned.badges.first { $0.key == "momentum" }?.valueSnapshot == 4)
        #expect(earned.badgeProgress["momentum"]?.earnedLabel == "4 forward sessions")

        // A second workout on the same local day cannot create the fourth credit.
        let sameDay = history(dayOffsets: [0, 1, 2, 3, 3],
                              weights: [100_000, 100_000, 101_000, 101_000, 102_000])
        let notAccelerated = ProgressionEngine.compute(
            input: badgeInput(workouts: sameDay.workouts, sets: sameDay.sets),
            config: try ProgressionConfig.load(), calendar: calendar,
            asOf: sameDay.workouts.last!.endedAt!)
        #expect(!notAccelerated.badges.contains { $0.key == "momentum" })
        #expect(notAccelerated.badgeProgress["momentum"]?.fraction == 0.75)

        // More sets cannot hide a lower best set: the comparison is per exercise,
        // not total workout volume.
        let lower = history(dayOffsets: [0, 1], weights: [100_000, 90_000],
                            setCounts: [4, 6])
        let lowerResult = ProgressionEngine.compute(
            input: badgeInput(workouts: lower.workouts, sets: lower.sets),
            config: try ProgressionConfig.load(), calendar: calendar,
            asOf: lower.workouts.last!.endedAt!)
        #expect(lowerResult.badgeProgress["momentum"]?.fraction == 0)

        // A heavier replacement exercise is a new reference, not instant progress.
        var swappedWorkouts: [WorkoutSample] = []
        var swappedSets: [SetSample] = []
        for day in 0..<5 {
            let workout = badgeWorkout(
                start: calendar.date(byAdding: .day, value: day, to: first)!)
            swappedWorkouts.append(workout)
            for (index, exerciseID) in [UUID(), UUID()].enumerated() {
                swappedSets += badgeWorkingSets(
                    exerciseID: exerciseID,
                    muscle: index == 0 ? .chest : .back,
                    workout: workout, weightGrams: 200_000, count: 4,
                    startingOffset: 300 + index * 600)
            }
        }
        let swapped = ProgressionEngine.compute(
            input: badgeInput(workouts: swappedWorkouts, sets: swappedSets),
            config: try ProgressionConfig.load(), calendar: calendar,
            asOf: swappedWorkouts.last!.endedAt!)
        #expect(swapped.badgeProgress["momentum"]?.fraction == 0)

        // Overall workout movement is averaged across repeated exercises. One
        // improvement can balance two small regressions without requiring half
        // the exercise list to set or match a best.
        func mixedHistory(currentWeights: [Int])
            -> (workouts: [WorkoutSample], sets: [SetSample]) {
            let mixedExercises = [UUID(), UUID(), UUID()]
            var mixedWorkouts: [WorkoutSample] = []
            var mixedSets: [SetSample] = []
            for (day, weights) in [[100_000, 100_000, 100_000], currentWeights].enumerated() {
                let workout = badgeWorkout(
                    start: calendar.date(byAdding: .day, value: day, to: first)!)
                mixedWorkouts.append(workout)
                for (index, exerciseID) in mixedExercises.enumerated() {
                    mixedSets += badgeWorkingSets(
                        exerciseID: exerciseID,
                        muscle: index == 0 ? .chest : .back,
                        workout: workout, weightGrams: weights[index], count: 3,
                        startingOffset: 300 + index * 600)
                }
            }
            return (mixedWorkouts, mixedSets)
        }

        let balanced = mixedHistory(currentWeights: [105_000, 98_000, 98_000])
        let balancedResult = ProgressionEngine.compute(
            input: badgeInput(workouts: balanced.workouts, sets: balanced.sets),
            config: try ProgressionConfig.load(), calendar: calendar,
            asOf: balanced.workouts.last!.endedAt!)
        #expect(balancedResult.badgeProgress["momentum"]?.fraction == 0.25)

        // Each exercise contributes at most +/-5%, so one giant jump cannot carry
        // several regressions or reward a single cherry-picked movement.
        let outlier = mixedHistory(currentWeights: [150_000, 95_000, 95_000])
        let outlierResult = ProgressionEngine.compute(
            input: badgeInput(workouts: outlier.workouts, sets: outlier.sets),
            config: try ProgressionConfig.load(), calendar: calendar,
            asOf: outlier.workouts.last!.endedAt!)
        #expect(outlierResult.badgeProgress["momentum"]?.fraction == 0)
    }

    @Test("One Forward Session banks a week and blocks forgive one week in four")
    func zynWeeksAndBlocksUseOneSharedRule() throws {
        let calendar = badgeCalendar()
        let firstMonday = badgeDate(2026, 1, 5, 12)
        let exercises = [UUID(), UUID()]
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        // Week 0 establishes references. In weeks 1, 2 and 4, the first session
        // regresses and the second holds steady. Each week therefore has exactly
        // one Forward Session; week 3 is empty. This banks three Forward Weeks and
        // one forgiving 3-of-4 Current Block.
        for week in [0, 1, 2, 4] {
            let weight = 100_000 - max(0, week) * 10_000
            for day in [0, 3] {
                let start = calendar.date(byAdding: .day,
                                          value: week * 7 + day,
                                          to: firstMonday)!
                let workout = badgeWorkout(start: start)
                workouts.append(workout)
                for (exerciseIndex, exerciseID) in exercises.enumerated() {
                    samples += badgeWorkingSets(
                        exerciseID: exerciseID,
                        muscle: exerciseIndex == 0 ? .chest : .back,
                        workout: workout, weightGrams: weight, count: 4,
                        startingOffset: 300 + exerciseIndex * 600)
                }
            }
        }
        let asOf = calendar.date(byAdding: .weekOfYear, value: 5,
                                 to: firstMonday)!.addingTimeInterval(1)
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples, plannedDays: 7),
            config: try ProgressionConfig.load(), calendar: calendar, asOf: asOf)

        #expect(snapshot.badges.first { $0.key == "quiet_answer" }?.valueSnapshot == 3)
        #expect(snapshot.badges.first { $0.key == "live_current" }?.valueSnapshot == 1)
        #expect(snapshot.badgeProgress["quiet_answer"]?.earnedLabel == "3 forward weeks")
        #expect(snapshot.badgeProgress["live_current"]?.earnedLabel == "1 current block")
    }

    @Test("Luma recovery weeks ignore plans and sleep while banking one honest week")
    func lumaRecoveryWeeksArePlanAndSleepFree() throws {
        let calendar = badgeCalendar()
        let first = badgeDate(2026, 1, 5, 12)
        let exerciseID = UUID()
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        for week in 0..<30 {
            for (index, dayOffset) in [0, 2].enumerated() {
                let start = calendar.date(byAdding: .day,
                                          value: week * 7 + dayOffset,
                                          to: first)!
                let workout = badgeWorkout(start: start,
                                           isRestedSurge: index == 0)
                workouts.append(workout)
                samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .back,
                                            workout: workout, weightGrams: 80_000)
            }
        }
        let asOf = calendar.date(byAdding: .weekOfYear, value: 30, to: first)!
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples,
                              sleep: [], plannedDays: 7),
            config: try ProgressionConfig.load(), calendar: calendar, asOf: asOf)

        #expect(snapshot.badges.first { $0.key == "duty_cycle" }?.valueSnapshot == 7)
        #expect(snapshot.badges.first { $0.key == "steady_state" }?.valueSnapshot == 18)
        #expect(snapshot.badges.first { $0.key == "recovery_protocol" }?.valueSnapshot == 30)
        #expect(!snapshot.badges.contains { $0.key == "perpetual_motion" })
        #expect(snapshot.badgeProgress["perpetual_motion"]?.fraction == 0.375)
        #expect(snapshot.badges.contains { $0.key == "even_trace" })
        #expect(!snapshot.badges.contains { $0.key == "verified_hypothesis" })
    }

    @Test("Peak Week rewards established per-set progress and rejects heavier substitutions")
    func peakWeekUsesExerciseRelativeProductivity() throws {
        let established = [UUID(), UUID(), UUID()]
        let substitutes = [UUID(), UUID(), UUID()]
        let muscles: [Muscle] = [.chest, .back, .quadriceps]
        let first = badgeDate(2026, 1, 5, 12)
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        for week in 0..<6 {
            let start = badgeCalendar().date(byAdding: .weekOfYear,
                                             value: week, to: first)!
            let workout = badgeWorkout(start: start)
            workouts.append(workout)
            for index in established.indices {
                samples += badgeWorkingSets(
                    exerciseID: established[index], muscle: muscles[index],
                    workout: workout, weightGrams: 100_000, reps: 5,
                    startingOffset: 600 + index * 300)
            }
        }

        // A much heavier all-new roster produces huge raw tonnage but zero badge
        // inflation because none of these exercises exists in the frozen baseline.
        let swapStart = badgeCalendar().date(byAdding: .weekOfYear, value: 6, to: first)!
        let swap = badgeWorkout(start: swapStart)
        workouts.append(swap)
        for index in substitutes.indices {
            samples += badgeWorkingSets(
                exerciseID: substitutes[index], muscle: muscles[index],
                workout: swap, weightGrams: 250_000, reps: 5,
                startingOffset: 600 + index * 300)
        }
        let swapped = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: swap.endedAt!.addingTimeInterval(60))
        #expect(!swapped.badges.contains { $0.key == "peak_week" })

        // The next week uses the established roster and raises load by six percent
        // with exactly the same set count, clearing the five-percent bar honestly.
        let peakStart = badgeCalendar().date(byAdding: .weekOfYear, value: 7, to: first)!
        let peak = badgeWorkout(start: peakStart)
        workouts.append(peak)
        for index in established.indices {
            samples += badgeWorkingSets(
                exerciseID: established[index], muscle: muscles[index],
                workout: peak, weightGrams: 106_000, reps: 5,
                startingOffset: 600 + index * 300)
        }
        let improved = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: peak.endedAt!.addingTimeInterval(60))
        #expect(improved.badges.contains { $0.key == "peak_week" })
        #expect(improved.badgeProgress["peak_week"]?.fraction == 1)
    }

    @Test("New Seam banks eight Balanced Cycles without resetting after a miss")
    func newSeamUsesCumulativeBalancedCycles() throws {
        let first = badgeDate(2026, 1, 5, 12)
        let exercise = UUID()
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        // Two calibration weeks.
        for week in 0..<2 {
            let start = badgeCalendar().date(byAdding: .weekOfYear,
                                             value: week, to: first)!
            let workout = badgeWorkout(start: start)
            workouts.append(workout)
            samples += badgeWorkingSets(exerciseID: exercise, muscle: .chest,
                                        workout: workout, weightGrams: 100_000)
        }

        // Nine fixed cycles: cycle 2 misses its second day, while the other eight
        // pass. The miss remains visible but does not erase the earlier banks.
        for cycle in 0..<9 {
            for day in [0, 7] where !(cycle == 2 && day == 7) {
                let offset = 14 + cycle * 14 + day
                let start = badgeCalendar().date(byAdding: .day,
                                                 value: offset, to: first)!
                let workout = badgeWorkout(start: start)
                workouts.append(workout)
                samples += badgeWorkingSets(exerciseID: exercise, muscle: .chest,
                                            workout: workout, weightGrams: 100_000)
            }
        }
        let asOf = badgeCalendar().date(byAdding: .day, value: 14 + 9 * 14,
                                        to: first)!.addingTimeInterval(60)
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples, tracked: [.chest]),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(), asOf: asOf)
        #expect(snapshot.badges.contains { $0.key == "new_seam" })
        #expect(snapshot.badgeProgress["new_seam"]?.fraction == 1)
    }

    @Test("Luma cycles require a marked deload and accept training or a full week off")
    func lumaRecoveryCyclesUseDeclaredDeloadsAndAccumulate() throws {
        let exerciseID = UUID()
        let first = badgeDate(2026, 1, 5, 12)
        let calendar = badgeCalendar()

        func addWeek(_ week: Int, setCounts: [Int], to workouts: inout [WorkoutSample],
                     samples: inout [SetSample]) {
            for (index, count) in setCounts.enumerated() {
                let start = calendar.date(byAdding: .day,
                                          value: week * 7 + index * 2,
                                          to: first)!
                let workout = badgeWorkout(start: start,
                                           isRestedSurge: index == 0)
                workouts.append(workout)
                samples += badgeWorkingSets(exerciseID: exerciseID,
                                            muscle: .quadriceps,
                                            workout: workout,
                                            weightGrams: 100_000,
                                            count: count)
            }
        }

        // Four 16-set Recovery Weeks, one MARKED 8-set light week, then a 16-set
        // Recovery Week complete the first cycle. The return begins the next
        // four-week build, so three more normal weeks precede cycle two.
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []
        for week in 0..<4 { addWeek(week, setCounts: [8, 8], to: &workouts, samples: &samples) }
        addWeek(4, setCounts: [8], to: &workouts, samples: &samples)
        addWeek(5, setCounts: [8, 8], to: &workouts, samples: &samples)
        for week in 6..<9 { addWeek(week, setCounts: [8, 8], to: &workouts, samples: &samples) }
        addWeek(9, setCounts: [8], to: &workouts, samples: &samples)
        addWeek(10, setCounts: [8, 8], to: &workouts, samples: &samples)

        let asOf = calendar.date(byAdding: .weekOfYear, value: 11, to: first)!
        let declaredLightWeeks = Set([4, 9].map { week in
            calendar.isoWeekKey(for: calendar.date(byAdding: .weekOfYear,
                                                    value: week, to: first)!)
        })
        let unmarkedLightWeek = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples),
            config: try ProgressionConfig.load(), calendar: calendar,
            asOf: calendar.date(byAdding: .weekOfYear, value: 6, to: first)!)
        #expect(!unmarkedLightWeek.badges.contains { $0.key == "lossless" })

        let complete = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples,
                              deloadWeeks: declaredLightWeeks, plannedDays: 7),
            config: try ProgressionConfig.load(), calendar: calendar, asOf: asOf)
        #expect(complete.badges.contains { $0.key == "lossless" })
        #expect(complete.badges.contains { $0.key == "deload_discipline" })
        #expect(!complete.badges.contains { $0.key == "controlled_descent" })
        #expect((complete.badgeProgress["controlled_descent"]?.fraction ?? 0) > 0.5)
        #expect((complete.badgeProgress["controlled_descent"]?.fraction ?? 1) < 0.6)

        // A blank week without a declaration is merely absence and earns no cycle.
        var absentWorkouts: [WorkoutSample] = []
        var absentSamples: [SetSample] = []
        for week in 0..<4 {
            addWeek(week, setCounts: [8, 8], to: &absentWorkouts,
                    samples: &absentSamples)
        }
        addWeek(5, setCounts: [8, 8], to: &absentWorkouts, samples: &absentSamples)
        let absent = ProgressionEngine.compute(
            input: badgeInput(workouts: absentWorkouts, sets: absentSamples),
            config: try ProgressionConfig.load(), calendar: calendar,
            asOf: calendar.date(byAdding: .weekOfYear, value: 6, to: first)!)
        #expect(!absent.badges.contains { $0.key == "lossless" })

        // Mark that same blank calendar week as a deload and it becomes a valid
        // full-week-off descent; the 16-set Recovery Week then closes the cycle.
        let fullWeekOffKey = calendar.isoWeekKey(
            for: calendar.date(byAdding: .weekOfYear, value: 4, to: first)!)
        let declaredAbsence = ProgressionEngine.compute(
            input: badgeInput(workouts: absentWorkouts, sets: absentSamples,
                              deloadWeeks: [fullWeekOffKey]),
            config: try ProgressionConfig.load(), calendar: calendar,
            asOf: calendar.date(byAdding: .weekOfYear, value: 6, to: first)!)
        #expect(declaredAbsence.badges.contains { $0.key == "lossless" })
    }

    @Test("Atlas Month freezes at 48 weeks and never punishes extra candidate work")
    func atlasMonthHasNoUpperWorkCeiling() throws {
        let exerciseIDs = [UUID(), UUID(), UUID(), UUID()]
        let first = badgeDate(2026, 1, 5, 12)
        func history(overloadCandidate: Bool) -> (workouts: [WorkoutSample], sets: [SetSample]) {
            var workouts: [WorkoutSample] = []
            var sets: [SetSample] = []
            for week in 0..<52 {
                let start = badgeCalendar().date(byAdding: .weekOfYear,
                                                 value: week, to: first)!
                let workout = badgeWorkout(start: start)
                workouts.append(workout)
                for index in exerciseIDs.indices {
                    let candidate = week >= 48
                    sets += badgeWorkingSets(
                        exerciseID: exerciseIDs[index], muscle: .chest,
                        workout: workout, weightGrams: 100_000,
                        reps: candidate ? 6 : 5,
                        count: overloadCandidate && week == 48 ? 6 : 3,
                        startingOffset: 600 + index * 500)
                }
            }
            return (workouts, sets)
        }

        let overloaded = history(overloadCandidate: true)
        let overloadedSnapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: overloaded.workouts, sets: overloaded.sets),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: overloaded.workouts.last!.endedAt!.addingTimeInterval(60))
        #expect(overloadedSnapshot.badges.contains { $0.key == "atlas_month" })
        #expect(overloadedSnapshot.badgeProgress["atlas_month"]?.fraction == 1)

        let sustainable = history(overloadCandidate: false)
        let sustainableSnapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: sustainable.workouts, sets: sustainable.sets),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: sustainable.workouts.last!.endedAt!.addingTimeInterval(60))
        #expect(sustainableSnapshot.badges.contains { $0.key == "atlas_month" })
        #expect(sustainableSnapshot.badgeProgress["atlas_month"]?.fraction == 1)
    }

    @Test("Tip the Scales freezes an enabled-region baseline without bodyweight")
    func tipTheScalesNeedsImprovementAfterBaseline() throws {
        let history = eightWeekStrengthHistory(bodyweightGrams: nil)
        let asOf = history.workouts.last!.endedAt!.addingTimeInterval(60)
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: history.workouts, sets: history.sets),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(), asOf: asOf)

        #expect(snapshot.powerLevel > 6_000)
        #expect(!snapshot.badges.contains { $0.key == "power_to_weight" })
        #expect(snapshot.badgeProgress["power_to_weight"]?.fraction == 0.5)
    }

    @Test("Ten percent global Strength Score growth tips the scales")
    func globalStrengthImprovementQualifiesWithoutBodyweight() throws {
        var history = eightWeekStrengthHistory(bodyweightGrams: nil)
        let groups: [Muscle] = [.chest, .back, .shoulders, .biceps, .triceps, .quadriceps]
        let exercises = Dictionary(uniqueKeysWithValues: groups.map { muscle in
            (muscle, history.sets.first { $0.muscle == muscle }!.exerciseID)
        })
        let firstMonday = badgeDate(2026, 5, 25, 18)
        for dayOffset in [0, 3] {
            let start = badgeCalendar().date(byAdding: .day, value: 8 * 7 + dayOffset,
                                             to: firstMonday)!
            let workout = badgeWorkout(start: start, bodyweightGrams: nil)
            history.workouts.append(workout)
            for (groupIndex, muscle) in groups.enumerated() {
                for setIndex in 0..<3 {
                    history.sets.append(badgeSet(
                        exerciseID: exercises[muscle]!, muscle: muscle, workout: workout,
                        offset: TimeInterval(300 + groupIndex * 180 + setIndex * 45),
                        weightGrams: 154_000))
                }
            }
        }
        let asOf = history.workouts.last!.endedAt!.addingTimeInterval(60)
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: history.workouts, sets: history.sets),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(), asOf: asOf)

        #expect(snapshot.badges.first { $0.key == "power_to_weight" }?.valueSnapshot == 110)
        #expect(snapshot.badgeProgress["power_to_weight"]?.fraction == 1)
    }

    @Test("Rival Slayer marks the first defeat; Singularity requires two completed cycles")
    func singularityRequiresRebirth() throws {
        let history = eightWeekStrengthHistory(bodyweightGrams: 70_000)
        let asOf = history.workouts.last!.endedAt!.addingTimeInterval(60)
        let config = try ProgressionConfig.load()
        let before = ProgressionEngine.compute(
            input: badgeInput(workouts: history.workouts, sets: history.sets),
            config: config, calendar: badgeCalendar(), asOf: asOf)
        let firstDefeat = ProgressionEngine.compute(
            input: badgeInput(workouts: history.workouts, sets: history.sets,
                              rivalCycles: 1),
            config: config, calendar: badgeCalendar(), asOf: asOf)
        let secondDefeat = ProgressionEngine.compute(
            input: badgeInput(workouts: history.workouts, sets: history.sets,
                              rivalCycles: 2),
            config: config, calendar: badgeCalendar(), asOf: asOf)

        #expect(!before.badges.contains { $0.key == "rival_slayer" })
        #expect(!before.badges.contains { $0.key == "singularity_witness" })
        #expect(firstDefeat.badges.contains { $0.key == "rival_slayer" })
        #expect(!firstDefeat.badges.contains { $0.key == "singularity_witness" })
        #expect(secondDefeat.badges.contains { $0.key == "singularity_witness" })
    }

    @Test("Event-only feats omit cached progress and progress fractions clamp")
    func binaryProgressIsAbsent() throws {
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: [], sets: []),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: badgeDate(2026, 7, 24))

        #expect(snapshot.badgeProgress["perfect_form"]?.fraction == 0)
        #expect(snapshot.badgeProgress["heavy_day"]?.fraction == 0)
        #expect(snapshot.badgeProgress["chamber_resident"]?.fraction == 0)
        #expect(snapshot.badgeProgress["in_the_zone"]?.fraction == 0)
        #expect(BadgeProgress(fraction: -0.5).fraction == 0)
        #expect(BadgeProgress(fraction: 1.5).fraction == 1)
    }

    @Test("Approved contracts are live, progress-reporting, and out of Badge Lab")
    func approvedContractsAreLive() throws {
        let approved = Set([
            "new_ceiling", "clean_break", "ember_vigil",
            "triple_threat", "forge_ladder", "limit_break",
            "scanner_breaker", "rival_slayer", "power_to_weight",
            "singularity_witness", "six_crowns", "ember_dynasty",
            "goal_getter", "take_aim", "standing_orders",
            "marksman", "bullseye", "under_the_call",
            "spread_shot", "raised_bar", "serial_achiever",
            "called_shot", "deadeye", "range_warden",
            "raised_bar", "full_spectrum", "true_north", "unbowed", "held_course",
            "clockspire_engine", "polaris", "range_warden", "unified_theory",
            "master_of_arms",
            "heavy_day", "twice_struck", "standing_stone",
            "peak_week", "new_seam", "bedrock",
            "high_bench", "in_the_zone", "the_ascent",
            "atlas_month", "keystone", "atlas_age",
            "ignition", "even_burn", "pilot_light",
            "steady_flame", "clockwork", "long_vigil",
            "chamber_resident", "undimmed", "unbroken_cadence",
            "kept_year", "unbroken_year",
            "surge_rider", "lossless", "duty_cycle",
            "even_trace", "deload_discipline", "steady_state",
            "verified_hypothesis", "controlled_descent", "recovery_protocol",
            "rested_edge", "unified_theory", "perpetual_motion",
            "explorer", "full_circle", "well_tended",
            "many_angles", "no_weak_link", "perfect_form",
            "full_arsenal", "full_spectrum", "no_cold_corners",
            "bottomless", "master_of_arms", "wellspring_eternal",
            "momentum", "quiet_answer", "live_current",
            "bounce_back", "chain_reaction", "undercurrent",
            "second_wind", "hidden_reserve", "unbowed",
            "phoenix", "still_thunder", "greencrown",
            "baseline", "first_bearing", "first_watch",
            "trim_the_sails", "steady_hand", "set_the_course",
            "cross_bearing", "true_north", "held_course",
            "master_of_seasons", "polaris", "great_circle",
        ])
        let config = try ProgressionConfig.load()
        #expect(approved.isSubset(of: Set(config.badges.map(\.key))))
        #expect(approved.isDisjoint(with: Set(config.badgeAttention.map(\.key))))

        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: [], sets: []), config: config,
            calendar: badgeCalendar(), asOf: badgeDate(2026, 8, 1))
        for key in approved {
            #expect(snapshot.badgeProgress[key] != nil,
                    "approved contract \(key) must expose honest cached progress")
            #expect(!snapshot.badges.contains { $0.key == key },
                    "approved contract \(key) must not grant without evidence")
        }
    }

    @Test("All audited character contracts are live and Badge Lab is clear")
    func auditedCatalogIsFullyLive() throws {
        let config = try ProgressionConfig.load()
        let attention = Dictionary(uniqueKeysWithValues: config.badgeAttention.map { ($0.key, $0) })
        for key in ["heavy_day", "twice_struck", "standing_stone",
                    "peak_week", "new_seam", "bedrock",
                    "high_bench", "in_the_zone", "the_ascent",
                    "atlas_month", "keystone", "atlas_age"] {
            #expect(config.badges.contains { $0.key == key })
            #expect(attention[key] == nil)
        }
        for key in ["ignition", "even_burn", "pilot_light",
                    "steady_flame", "clockwork", "long_vigil",
                    "chamber_resident", "undimmed", "unbroken_cadence",
                    "kept_year", "clockspire_engine", "unbroken_year"] {
            #expect(config.badges.contains { $0.key == key })
            #expect(attention[key] == nil)
        }
        for key in ["surge_rider", "lossless", "duty_cycle",
                    "even_trace", "deload_discipline", "steady_state",
                    "verified_hypothesis", "controlled_descent", "recovery_protocol",
                    "rested_edge", "unified_theory", "perpetual_motion"] {
            #expect(config.badges.contains { $0.key == key })
            #expect(attention[key] == nil)
        }
        for key in ["explorer", "full_circle", "well_tended",
                    "many_angles", "no_weak_link", "perfect_form",
                    "full_arsenal", "full_spectrum", "no_cold_corners",
                    "bottomless", "master_of_arms", "wellspring_eternal"] {
            #expect(config.badges.contains { $0.key == key })
            #expect(attention[key] == nil)
        }
        for key in ["momentum", "quiet_answer", "live_current",
                    "bounce_back", "chain_reaction", "undercurrent",
                    "second_wind", "hidden_reserve", "unbowed",
                    "phoenix", "still_thunder", "greencrown"] {
            #expect(config.badges.contains { $0.key == key })
            #expect(attention[key] == nil)
        }
        for key in ["baseline", "first_bearing", "first_watch",
                    "trim_the_sails", "steady_hand", "set_the_course",
                    "cross_bearing", "true_north", "held_course",
                    "master_of_seasons", "polaris", "great_circle"] {
            #expect(config.badges.contains { $0.key == key })
            #expect(attention[key] == nil)
        }
        for key in ["new_ceiling", "clean_break", "ember_vigil",
                    "triple_threat", "forge_ladder", "limit_break",
                    "scanner_breaker", "rival_slayer", "power_to_weight",
                    "singularity_witness", "six_crowns", "ember_dynasty",
                    "goal_getter", "take_aim", "standing_orders",
                    "marksman", "bullseye", "under_the_call",
                    "spread_shot", "raised_bar", "serial_achiever",
                    "called_shot", "deadeye", "range_warden"] {
            #expect(config.badges.contains { $0.key == key })
            #expect(attention[key] == nil)
        }
        #expect(config.badges.count == 96)
        #expect(attention.isEmpty)
    }

    @Test("Raise the Bar freezes history and rewards eight delivered higher-volume weeks")
    func raiseTheBarUsesFrozenHistory() throws {
        let first = badgeDate(2025, 1, 6, 12)
        let exerciseID = UUID()
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []
        for week in 0..<16 {
            let date = badgeCalendar().date(byAdding: .weekOfYear, value: week, to: first)!
            let workout = badgeWorkout(start: date)
            workouts.append(workout)
            samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .chest,
                                        workout: workout, weightGrams: 100_000)
        }
        let declaration = badgeCalendar().date(byAdding: .weekOfYear, value: 16, to: first)!
        // Six sets per workout feed scored volume: 100 kg x 5 x 6 = 3.0m
        // gram-reps, so the declared target is the required +10%.
        let goal = GoalSample(id: UUID(), kind: .volumeTarget, targetValue: 3_300_000,
                              exerciseID: nil, startDate: declaration, endDate: nil,
                              isActive: true, completedAt: nil, createdAt: declaration)
        for week in 17..<25 {
            let date = badgeCalendar().date(byAdding: .weekOfYear, value: week, to: first)!
            let workout = badgeWorkout(start: date)
            workouts.append(workout)
            samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .chest,
                                        workout: workout, weightGrams: 110_000)
        }
        let asOf = badgeCalendar().date(byAdding: .weekOfYear, value: 25, to: first)!
        let removed = Set(Muscle.volumeGroups).subtracting([.chest])
        let removedAt = badgeCalendar().date(byAdding: .day, value: -35, to: first)!
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples, goals: [goal],
                              tracked: [.chest],
                              untrackedSince: Dictionary(uniqueKeysWithValues:
                                removed.map { ($0, removedAt) })),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(), asOf: asOf)
        #expect(snapshot.badges.contains { $0.key == "raised_bar" })
        #expect(snapshot.badgeProgress["raised_bar"]?.fraction == 1)
    }

    @Test("Orin freezes a departure after two qualifying days without a plan")
    func orinDepartureResistsSameDayFarming() throws {
        let first = badgeDate(2026, 1, 5, 12)
        let exerciseID = UUID()
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        // A same-day double remains one qualifying day and cannot freeze Baseline.
        for (day, hour) in [(0, 12), (0, 18)] {
            let startOfDay = badgeCalendar().date(byAdding: .day, value: day, to: first)!
            let date = badgeCalendar().date(bySettingHour: hour, minute: 0, second: 0,
                                            of: startOfDay)!
            let workout = badgeWorkout(start: date, phase: .maintaining)
            workouts.append(workout)
            samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .chest,
                                        workout: workout, weightGrams: 100_000)
        }
        let held = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples,
                              activeRoutineIDs: []),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: workouts.last!.endedAt!)
        #expect(!held.badges.contains { $0.key == "baseline" })
        #expect(held.badgeProgress["baseline"]?.fraction == 0.5)
        #expect(held.badgeProgress["baseline"]?.earnedLabel == "1 of 2 departure workouts")

        // A second training day freezes the global Strength Trend departure. No
        // routine, split, or declared workout plan exists.
        let secondDate = badgeCalendar().date(byAdding: .day, value: 2, to: first)!
        let second = badgeWorkout(start: secondDate, phase: .maintaining)
        workouts.append(second)
        samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .chest,
                                    workout: second, weightGrams: 100_000)
        let earned = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples,
                              activeRoutineIDs: []),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(),
            asOf: second.endedAt!)
        #expect(earned.badges.first { $0.key == "baseline" }?.valueSnapshot == 1)
        #expect(!earned.badges.contains { $0.key == "first_bearing" })
    }

    @Test("Eight Maintain Active Weeks complete the first Passage")
    func orinMaintainPassageUsesGlobalStrength() throws {
        let calendar = badgeCalendar()
        let firstMonday = badgeDate(2026, 1, 5, 12)
        let exerciseID = UUID()
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []

        for week in 0..<8 {
            for day in [0, 2] {
                let date = calendar.date(byAdding: .day,
                                         value: week * 7 + day,
                                         to: firstMonday)!
                let workout = badgeWorkout(start: date, phase: .maintaining)
                workouts.append(workout)
                samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .chest,
                                            workout: workout, weightGrams: 100_000)
            }
        }

        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples,
                              tracked: [.chest], activeRoutineIDs: []),
            config: try ProgressionConfig.load(), calendar: calendar,
            asOf: workouts.last!.endedAt!)
        #expect(snapshot.badges.contains { $0.key == "baseline" })
        #expect(snapshot.badges.first { $0.key == "first_bearing" }?.valueSnapshot == 4)
        #expect(snapshot.badges.first { $0.key == "first_watch" }?.valueSnapshot == 1)
        #expect(snapshot.badgeProgress["first_watch"]?.earnedLabel
                == "Maintaining Landfall · 100% strength")
        #expect(!snapshot.badges.contains { $0.key == "trim_the_sails" })
    }

    @Test("Changing phase recharts only the unfinished Passage")
    func orinPhaseChangeKeepsReachedStages() throws {
        let calendar = badgeCalendar()
        let firstMonday = badgeDate(2026, 1, 5, 12)
        let exerciseID = UUID()
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []
        for week in 0..<8 {
            let phase: TrainingPhase = week < 4 ? .maintaining : .cutting
            for day in [0, 2] {
                let date = calendar.date(byAdding: .day, value: week * 7 + day,
                                         to: firstMonday)!
                let workout = badgeWorkout(start: date, phase: phase)
                workouts.append(workout)
                samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .chest,
                                            workout: workout, weightGrams: 100_000)
            }
        }
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples, tracked: [.chest]),
            config: try ProgressionConfig.load(), calendar: calendar,
            asOf: workouts.last!.endedAt!)
        #expect(snapshot.badges.contains { $0.key == "first_bearing" })
        #expect(!snapshot.badges.contains { $0.key == "first_watch" })
        #expect(snapshot.badgeProgress["first_watch"]?.fraction == 0.5)
        #expect(snapshot.badgeProgress["first_watch"]?.earnedLabel == "4 of 8 Active Weeks")
    }

    @Test("A missed Bulk Landfall enters Headwinds and retries after two Active Weeks")
    func orinHeadwindsDoesNotReset() throws {
        let calendar = badgeCalendar()
        let firstMonday = badgeDate(2026, 1, 5, 12)
        let exerciseID = UUID()
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []
        for week in 0..<10 {
            for day in [0, 2] {
                let date = calendar.date(byAdding: .day, value: week * 7 + day,
                                         to: firstMonday)!
                let workout = badgeWorkout(start: date, phase: .bulking)
                workouts.append(workout)
                samples += badgeWorkingSets(
                    exerciseID: exerciseID, muscle: .chest, workout: workout,
                    weightGrams: week < 8 ? 100_000 : 102_000)
            }
        }

        let firstCheckDate = workouts[15].endedAt!
        let headwinds = ProgressionEngine.compute(
            input: badgeInput(
                workouts: Array(workouts.prefix(16)),
                sets: samples.filter { $0.completedAt <= firstCheckDate },
                tracked: [.chest]),
            config: try ProgressionConfig.load(), calendar: calendar, asOf: firstCheckDate)
        #expect(!headwinds.badges.contains { $0.key == "first_watch" })
        #expect(headwinds.badgeProgress["first_watch"]?.earnedLabel
                == "Headwinds · recheck in 2 Active Weeks")

        let recovered = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples, tracked: [.chest]),
            config: try ProgressionConfig.load(), calendar: calendar,
            asOf: workouts.last!.endedAt!)
        #expect(recovered.badges.contains { $0.key == "first_watch" })
        #expect(recovered.badgeProgress["first_watch"]?.earnedLabel
                == "Bulking Landfall · 102% strength")
    }

    @Test("Age of Atlas banks 80 nonconsecutive Solid Weeks")
    func ageOfAtlasUsesSolidWeeks() throws {
        let first = badgeDate(2024, 1, 1, 12)
        let exerciseID = UUID()
        var workouts: [WorkoutSample] = []
        var samples: [SetSample] = []
        // The first two active weeks establish Usual Week; the next 80 each
        // contain two qualifying workouts at the same ordinary set count.
        for week in 0..<82 {
            for day in [0, 3] {
                let date = badgeCalendar().date(byAdding: .day,
                                                value: week * 7 + day, to: first)!
                let workout = badgeWorkout(start: date)
                workouts.append(workout)
                samples += badgeWorkingSets(exerciseID: exerciseID, muscle: .chest,
                                            workout: workout, weightGrams: 100_000)
            }
        }
        let asOf = badgeCalendar().date(byAdding: .weekOfYear, value: 82, to: first)!
        let snapshot = ProgressionEngine.compute(
            input: badgeInput(workouts: workouts, sets: samples, tracked: [.chest]),
            config: try ProgressionConfig.load(), calendar: badgeCalendar(), asOf: asOf)
        #expect(snapshot.badges.contains { $0.key == "atlas_age" })
        #expect(snapshot.badgeProgress["atlas_age"]?.fraction == 1)
    }
}
