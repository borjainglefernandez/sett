import Foundation
import Testing
@testable import SettCore

@Suite("Patron progression through a training block")
struct PatronProgressionPlaythroughTests {
    @Test("A new lifter earns the first Form, Scouter and realm for all eight patrons")
    func firstRewardBand() throws {
        let config = try ProgressionConfig.load()
        let calendar = Calendar.settISO(timeZone: TimeZone(secondsFromGMT: 0)!)
        let monday = calendar.date(from: DateComponents(year: 2026, month: 1, day: 5, hour: 8))!
        func day(_ offset: Int) -> Date {
            calendar.date(byAdding: .day, value: offset, to: monday)!
        }

        let bench = UUID()
        let lifts = Muscle.volumeGroups.map { ($0, $0 == .chest ? bench : UUID()) }
        var workouts: [WorkoutSample] = []
        var sets: [SetSample] = []
        var goals: [GoalSample] = []
        var deloads: Set<String> = []

        func replay(at date: Date) -> ProgressionSnapshot {
            let input = ProgressionInput(
                sets: sets, workouts: workouts, sleep: [], goals: goals,
                previousPeakPL: 0, firstWorkoutDate: workouts.first?.startedAt,
                declaredDeloadWeekKeys: deloads)
            return ProgressionEngine.compute(input: input, config: config,
                                             calendar: calendar, asOf: date)
        }

        let start = replay(at: monday)
        #expect(start.badges.isEmpty)
        #expect(start.unlockedRealmKeys == RealmUnlocks.free)
        #expect(PatronUnlocks.unlockedPatrons(badgeKeys: start.badges.map(\.key)) == [.vego])
        #expect(Set(start.badgeProgress.keys) == Set(config.badges.map(\.key)))

        // Two full-body workouts per week. The fifth week is a planned week off.
        // The first three increases earn Ember Vigil. The bench clears an 82 kg
        // estimated one-rep max only after the deload, on the eleventh workout.
        let benchGrams = [60_000, 62_500, 65_000, 67_500, 0, 70_000, 72_500, 72_500, 72_500]
        let callID = UUID()
        let declared = day(13)
        func call(completedAt: Date?) -> GoalSample {
            GoalSample(id: callID, kind: .prTarget, targetValue: 82_000,
                       exerciseID: bench, startDate: declared, endDate: nil,
                       isActive: completedAt == nil, completedAt: completedAt,
                       createdAt: declared)
        }
        for (week, grams) in benchGrams.enumerated() {
            if week == 2 { goals = [call(completedAt: nil)] }
            if week == 4 {
                deloads.insert(calendar.isoWeekKey(for: day(week * 7)))
                continue
            }
            for offset in [0, 3] {
                let date = day(week * 7 + offset)
                let rested = ProgressionEngine.restedSurgeEligible(
                    qualifyingDayStarts: workouts.map { calendar.startOfDay(for: $0.startedAt) },
                    at: date, calendar: calendar)
                let workout = WorkoutSample(
                    id: UUID(), title: "Full body", startedAt: date,
                    endedAt: date.addingTimeInterval(3_600), bodyweightGrams: nil,
                    routineID: nil, isRestedSurge: rested)
                workouts.append(workout)
                for (index, lift) in lifts.enumerated() {
                    let (muscle, exerciseID) = lift
                    for set in 0..<2 {
                        let seconds = (index * 2 + set + 1) * 150
                        sets.append(SetSample(
                            exerciseID: exerciseID, muscle: muscle,
                            weightGrams: exerciseID == bench ? grams : 25_000,
                            reps: 5, isWarmup: false,
                            completedAt: date.addingTimeInterval(TimeInterval(seconds)),
                            workoutID: workout.id, isRestedSurge: rested))
                    }
                }
                if workouts.count == 9 {
                    #expect(!replay(at: workout.endedAt!).unlockedRealmKeys.contains("barrens"))
                }
                if workouts.count == 10 {
                    let before = replay(at: workout.endedAt!)
                    let keys = Set(before.badges.map(\.key))
                    #expect(before.unlockedRealmKeys.contains("barrens"))
                    #expect(keys.contains("take_aim"))
                    #expect(keys.isDisjoint(with: ["goal_getter", "marksman", "heavy_day"]))
                    #expect(before.badgeProgress["heavy_day"]?.fraction == 0.5)
                    #expect(PatronUnlocks.formTier(for: .torren, badgeKeys: keys) == .base)
                }
                if workouts.count == 11 { goals = [call(completedAt: workout.endedAt)] }
            }
        }

        let finish = replay(at: day(63))
        let earned = Set(finish.badges.map(\.key))
        #expect(finish.qualifyingDayStarts.count == 16)
        #expect(PatronUnlocks.unlockedPatrons(badgeKeys: earned) == Set(CharacterKey.allCases))
        for character in CharacterKey.allCases {
            for rarity in BadgeRarity.allCases {
                let realm = RealmUnlocks.domainKey(for: character, rarity: rarity)
                #expect(finish.unlockedRealmKeys.contains(realm) == (rarity == .bronze),
                        "Unexpected unlock state for \(realm)")
            }
            for track in PatronUnlocks.RewardTrack.allCases {
                let key = try #require(PatronUnlocks.badgeKey(
                    for: character, rarity: .bronze, track: track))
                #expect(earned.contains(key), "\(character) did not earn \(key)")
                #expect(finish.badgeProgress[key]?.fraction == 1, "Incomplete progress for \(key)")
            }
            #expect(PatronUnlocks.scouterCharacter(for: character, badgeKeys: earned) == character)
            #expect(PatronUnlocks.scouterRarity(for: character, badgeKeys: earned) == .bronze)
        }
        #expect(PatronUnlocks.formTier(for: .torren, badgeKeys: earned) == .ascendant)
        #expect(PatronUnlocks.formTier(for: .nyra, badgeKeys: earned) == .ascendant)
        for key in ["marksman", "heavy_day"] {
            #expect(finish.badges.first { $0.key == key }?.workoutID == workouts[10].id)
        }
    }

    @Test("A replaced PR call cannot earn Take Aim from a workout after it closed")
    func takeAimRespectsCallEnd() throws {
        let config = try ProgressionConfig.load()
        let calendar = Calendar.settISO(timeZone: TimeZone(secondsFromGMT: 0)!)
        let first = calendar.date(from: DateComponents(year: 2026, month: 1, day: 5, hour: 8))!
        func day(_ offset: Int) -> Date {
            calendar.date(byAdding: .day, value: offset, to: first)!
        }

        let bench = UUID()
        let row = UUID()
        let workouts = [0, 3, 7, 10, 14].map { offset in
            WorkoutSample(id: UUID(), title: "Upper", startedAt: day(offset),
                          endedAt: day(offset).addingTimeInterval(3_600),
                          bodyweightGrams: nil, routineID: nil)
        }
        let sets = workouts.flatMap { workout in
            (0..<8).map { index in
                SetSample(exerciseID: index < 4 ? bench : row, muscle: index < 4 ? .chest : .back,
                          weightGrams: 60_000, reps: 5, isWarmup: false,
                          completedAt: workout.startedAt.addingTimeInterval(TimeInterval(index * 240)),
                          workoutID: workout.id)
            }
        }
        // Three prior days, a call on day 8, then two chase days (10 and 14).
        // Compare the same history with the call closed before or after day 14.
        for close in [12, 15] {
            let goal = GoalSample(id: UUID(), kind: .prTarget, targetValue: 75_000,
                                  exerciseID: bench, startDate: day(8), endDate: day(close),
                                  isActive: false, completedAt: nil, createdAt: day(8))
            let snapshot = ProgressionEngine.compute(
                input: ProgressionInput(sets: sets, workouts: workouts, sleep: [], goals: [goal],
                                        previousPeakPL: 0, firstWorkoutDate: first),
                config: config, calendar: calendar, asOf: day(16))
            let keys = Set(snapshot.badges.map(\.key))
            #expect(keys.contains("take_aim") == (close == 15))
            #expect(snapshot.badgeProgress["take_aim"]?.fraction == (close == 15 ? 1.0 : 0.5))
            #expect(PatronUnlocks.scouterCharacter(for: .torren, badgeKeys: keys)
                    == (close == 15 ? .torren : .vego))
        }
    }
}
