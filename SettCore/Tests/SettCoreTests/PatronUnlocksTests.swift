import Foundation
import Testing
@testable import SettCore

@Suite("PatronUnlocks")
struct PatronUnlocksTests {

    /// The full canonical badge catalog, spelled out independently of the
    /// partition table so a rename on either side fails loudly here instead of
    /// silently locking a patron forever.
    private static let canonicalKeys: [String] = [
        // vego — PRs, relative strength and rival milestones
        "new_ceiling", "limit_break", "triple_threat", "scanner_breaker", "power_to_weight",
        "rival_slayer", "singularity_witness",
        // barok — personal tonnage records
        "heavy_day", "peak_week", "in_the_zone", "atlas_month",
        // nyra — streaks
        "ignition", "steady_flame", "chamber_resident", "unbroken_year",
        // torren — goals
        "goal_getter", "marksman", "serial_achiever", "called_shot",
        // luma — recovery
        "surge_rider", "deload_discipline", "recovery_protocol", "rested_edge",
        // gosi — breadth
        "explorer", "perfect_form", "full_arsenal", "bottomless",
        // zyn — rebounds
        "bounce_back", "momentum", "second_wind", "phoenix",
    ]

    @Test("Vego is awake with no badges at all")
    func vegoAlwaysUnlocked() {
        #expect(PatronUnlocks.unlockedPatrons(badgeKeys: [String]()) == [.vego])
    }

    @Test("One badge per domain wakes exactly that patron (plus Vego)")
    func oneKeyPerDomain() {
        let representatives: [(key: String, patron: CharacterKey)] = [
            ("new_ceiling", .vego),
            ("heavy_day", .barok),
            ("ignition", .nyra),
            ("goal_getter", .torren),
            ("surge_rider", .luma),
            ("explorer", .gosi),
            ("momentum", .zyn),
        ]
        for (key, patron) in representatives {
            #expect(PatronUnlocks.patron(forBadgeKey: key) == patron)
            #expect(PatronUnlocks.unlockedPatrons(badgeKeys: [key]) == [.vego, patron])
        }
    }

    @Test("Unknown badge keys are ignored, never trapped")
    func unknownKeysIgnored() {
        #expect(PatronUnlocks.patron(forBadgeKey: "not_a_badge") == nil)
        #expect(PatronUnlocks.unlockedPatrons(badgeKeys: ["not_a_badge", ""]) == [.vego])
        // Unknown keys alongside real ones change nothing.
        #expect(PatronUnlocks.unlockedPatrons(badgeKeys: ["ignition", "mystery_badge"])
                == [.vego, .nyra])
    }

    @Test("Every canonical badge key maps to a patron (exhaustive partition)")
    func exhaustivePartition() {
        for key in Self.canonicalKeys {
            #expect(PatronUnlocks.patron(forBadgeKey: key) != nil,
                    "badge key \(key) fell out of the partition")
        }
        // The full catalog together wakes the entire cast.
        #expect(PatronUnlocks.unlockedPatrons(badgeKeys: Self.canonicalKeys)
                == Set(CharacterKey.allCases))
    }

    @Test("Live config badge catalog stays inside the partition")
    func configKeysCovered() throws {
        // A badge renamed in progression_config.json without a matching partition
        // update must break here, not silently strand a patron behind a dead key.
        let config = try ProgressionConfig.load()
        for def in config.badges {
            #expect(PatronUnlocks.patron(forBadgeKey: def.key) != nil,
                    "config badge \(def.key) has no patron domain")
        }
        #expect(config.badges.count == 31)
        #expect(Set(config.badges.map(\.key)) == Set(Self.canonicalKeys))
        #expect(Dictionary(grouping: config.badges, by: \.rarity).mapValues(\.count)
                == [.bronze: 7, .silver: 8, .gold: 9, .legendary: 7])
        let bronzeByPatron = Dictionary(grouping: config.badges.filter { $0.rarity == .bronze },
                                        by: \.character).mapValues(\.count)
        #expect(bronzeByPatron == Dictionary(uniqueKeysWithValues:
                    CharacterKey.allCases.map { ($0, 1) }))
    }

    @Test("Locked-card copy exists for every patron")
    func requirementCopy() {
        for patron in CharacterKey.allCases {
            let copy = PatronUnlocks.requirement(for: patron)
            #expect(!copy.isEmpty)
            #expect(!copy.contains("!")) // story voice: no exclamation marks
        }
    }
}
