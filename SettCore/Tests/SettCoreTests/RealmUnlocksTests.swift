import Foundation
import SwiftData
import Testing
@testable import SettCore

@Suite("Realm unlocks")
struct RealmUnlocksTests {
    private let calendar = Calendar.settISO(timeZone: TimeZone(identifier: "America/New_York")!)

    private func date(_ day: Int, hour: Int = 12) -> Date {
        // Monday, January 1, 2024. Crossing leap day exercises the day-365 rule.
        let start = calendar.date(from: DateComponents(year: 2024, month: 1, day: 1, hour: hour))!
        return calendar.date(byAdding: .day, value: day, to: start)!
    }

    private func workout(_ day: Int, hour: Int = 12) -> WorkoutSample {
        let start = date(day, hour: hour)
        return WorkoutSample(id: UUID(), title: "Lift", startedAt: start,
                             endedAt: start.addingTimeInterval(1_800),
                             bodyweightGrams: nil, routineID: nil)
    }

    private func snapshot(workouts: [WorkoutSample] = [], peak: Int = 0,
                          cycles: Int = 0, asOf: Date? = nil) throws -> ProgressionSnapshot {
        let input = ProgressionInput(
            sets: [], workouts: workouts, sleep: [], goals: [], previousPeakPL: peak,
            firstWorkoutDate: workouts.map(\.startedAt).min(), rivalCyclesCompleted: cycles,
            plannedDaysPerWeek: 3)
        return ProgressionEngine.compute(input: input, config: try ProgressionConfig.load(),
                                         calendar: calendar, asOf: asOf ?? date(35))
    }

    @Test("Day zero includes only the five launch backgrounds")
    func dayZero() throws {
        let fresh = try snapshot()
        #expect(fresh.unlockedRealmKeys == ["nebula", "white", "volcanic", "storm", "aurora"])
        #expect(RealmUnlocks.journey == ["verdant", "frostforge", "barrens", "abyss",
                                         "sanctuary", "obsidian"])
    }

    @Test("All four shared form rewards use peak PL and unlock exactly at their thresholds")
    func peakPower() throws {
        var expected = RealmUnlocks.free
        for (floor, key) in [(2_000, "frostforge"), (5_000, "abyss"),
                             (9_000, "sanctuary"), (15_000, "high_orbit")] {
            let below = try snapshot(peak: floor - 1)
            #expect(below.unlockedRealmKeys == expected)
            expected.insert(key)
            let at = try snapshot(peak: floor)
            #expect(at.powerLevel == 0)
            #expect(at.unlockedRealmKeys == expected)
        }
    }

    @Test("Verdant Ruin remembers the best Home streak week, counting distinct days")
    func bestWeek() throws {
        let short = [workout(0), workout(0, hour: 17), workout(2)]
        let missed = try snapshot(workouts: short + [workout(7)])
        #expect(!missed.unlockedRealmKeys.contains("verdant"))
        let met = try snapshot(workouts: short + [workout(4)])
        #expect(met.unlockedRealmKeys == RealmUnlocks.free.union(["verdant"]))
    }

    @Test("Dust Barrens counts ten distinct, finished workouts as of the reading")
    func finishedWorkouts() throws {
        let firstNine = (0..<9).map { workout($0) }
        let open = WorkoutSample(id: UUID(), title: "Active", startedAt: date(9),
                                 endedAt: nil, bodyweightGrams: nil, routineID: nil)
        let history = firstNine + [firstNine[0], open, workout(10)]
        let before = try snapshot(workouts: history, asOf: date(10))
        #expect(!before.unlockedRealmKeys.contains("barrens"))
        let after = try snapshot(workouts: history, asOf: date(10, hour: 13))
        #expect(after.unlockedRealmKeys.contains("barrens"))
    }

    @Test("Year One starts on the 365th local day after the first scan, even across a leap day")
    func anniversary() throws {
        let overnight = WorkoutSample(id: UUID(), title: "Night", startedAt: date(0, hour: 23),
                                      endedAt: date(1, hour: 1),
                                      bodyweightGrams: nil, routineID: nil)
        let history = [workout(5), overnight]
        let boundary = date(366, hour: 0)
        let before = try snapshot(workouts: history, asOf: boundary.addingTimeInterval(-1))
        #expect(!before.unlockedRealmKeys.contains("year_one"))
        let after = try snapshot(workouts: history, asOf: boundary)
        #expect(after.unlockedRealmKeys.contains("year_one"))
    }

    @Test("Rival rewards require final-form victories, not entering a cycle")
    func rivalVictories() throws {
        let first = try snapshot(cycles: 1)
        #expect(first.unlockedRealmKeys == RealmUnlocks.free.union(["obsidian"]))
        let second = try snapshot(cycles: 2)
        #expect(second.unlockedRealmKeys == first.unlockedRealmKeys.union(["crimson_court"]))
    }

    @Test("All 32 domain artworks have independent badges, including out-of-order grants")
    func allDomainStates() throws {
        let config = try ProgressionConfig.load()
        let states: [BadgeRarity: String] = [
            .bronze: "threshold", .silver: "stirred", .gold: "sovereign", .legendary: "ascended"
        ]
        var expected: Set<String> = []
        for badge in config.badges {
            let rewards = RealmUnlocks.badgeRewards(for: [badge.key])
            if PatronUnlocks.rewardTrack(forBadgeKey: badge.key) == .realm {
                let key = "\(badge.character.rawValue)_\(try #require(states[badge.rarity]))"
                #expect(rewards == [key])
                expected.insert(key)
            } else if badge.key == "phoenix" {
                #expect(rewards == ["shattered_chamber"])
            } else {
                #expect(rewards.isEmpty)
            }
        }
        #expect(expected.count == 32)
        let all = RealmUnlocks.badgeRewards(for: config.badges.map(\.key))
        #expect(all == expected.union(["shattered_chamber"]))
    }

    @Test("Live permanent awards survive history edits without leaking to a different store")
    @MainActor
    func permanentAwards() throws {
        let config = try ProgressionConfig.load()
        let store = try ModelContainer.settTest()
        let context = store.mainContext
        context.insert(BadgeAward(badgeKey: "pilot_light", earnedAt: date(1)))
        context.insert(BadgeAward(badgeKey: "phoenix", earnedAt: date(2)))
        let removed = BadgeAward(badgeKey: "bedrock", earnedAt: date(3))
        removed.deletedAt = date(4)
        context.insert(removed)
        try context.save()
        let retained = try ProgressionReconciler.reconcile(context: context, config: config)
        #expect(retained.unlockedRealmKeys == RealmUnlocks.free.union(["nyra_threshold", "shattered_chamber"]))
        let other = try ModelContainer.settTest()
        let fresh = try ProgressionReconciler.reconcile(context: other.mainContext, config: config)
        #expect(fresh.unlockedRealmKeys == RealmUnlocks.free)
    }

    @Test("Earlier settings and live or archived routines keep their original journey realms once")
    @MainActor
    func grandfathering() throws {
        let config = try ProgressionConfig.load()
        let container = try ModelContainer.settTest()
        let context = container.mainContext
        let live = Routine(name: "Push")
        live.domainRaw = "barrens"
        let archived = Routine(name: "Pull")
        archived.domainRaw = "abyss"
        archived.isArchived = true
        let deleted = Routine(name: "Removed")
        deleted.domainRaw = "obsidian"
        deleted.deletedAt = .now
        let unknown = Routine(name: "Imported")
        unknown.domainRaw = "nyra_ascended"
        for routine in [live, archived, deleted, unknown] { context.insert(routine) }
        let first = try ProgressionReconciler.reconcile(context: context, config: config,
                                                         defaultRealmKey: "sanctuary")
        let expected = RealmUnlocks.free.union(["barrens", "abyss", "sanctuary"])
        #expect(first.unlockedRealmKeys == expected)
        live.domainRaw = "frostforge"
        archived.domainRaw = nil
        try context.save()
        let next = try ProgressionReconciler.reconcile(context: ModelContext(container), config: config,
                                                        defaultRealmKey: "obsidian")
        #expect(next.unlockedRealmKeys == expected)
    }

    @Test("Raising the weekly target cannot revoke Verdant Ruin")
    @MainActor
    func permanentMilestone() throws {
        let config = try ProgressionConfig.load()
        let container = try ModelContainer.settTest()
        let context = container.mainContext
        let session = Workout(title: "Starter", startedAt: date(0))
        session.endedAt = date(0, hour: 13)
        context.insert(session)
        let met = try ProgressionReconciler.reconcile(context: context, config: config, plannedDaysPerWeek: 1)
        #expect(met.unlockedRealmKeys.contains("verdant"))
        let changed = try ProgressionReconciler.reconcile(context: context, config: config, plannedDaysPerWeek: 4)
        #expect(changed.unlockedRealmKeys.contains("verdant"))
    }
}
