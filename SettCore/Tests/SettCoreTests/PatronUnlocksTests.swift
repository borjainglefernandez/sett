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
        "new_ceiling", "clean_break", "ember_vigil",
        "triple_threat", "forge_ladder", "limit_break",
        "scanner_breaker", "rival_slayer", "power_to_weight",
        "singularity_witness", "six_crowns", "ember_dynasty",
        // barok — productive capacity, balance and solid weeks
        "heavy_day", "twice_struck", "standing_stone",
        "peak_week", "new_seam", "bedrock",
        "high_bench", "in_the_zone", "the_ascent",
        "atlas_month", "keystone", "atlas_age",
        // nyra — presence, rhythm and long-window reliability
        "ignition", "even_burn", "pilot_light",
        "steady_flame", "clockwork", "long_vigil",
        "chamber_resident", "undimmed", "unbroken_cadence",
        "kept_year", "clockspire_engine", "unbroken_year",
        // torren — goals
        "goal_getter", "take_aim", "standing_orders",
        "marksman", "bullseye", "under_the_call",
        "spread_shot", "raised_bar", "serial_achiever",
        "called_shot", "deadeye", "range_warden",
        // luma — recovery
        "surge_rider", "lossless", "duty_cycle",
        "even_trace", "deload_discipline", "steady_state",
        "verified_hypothesis", "controlled_descent", "recovery_protocol",
        "rested_edge", "unified_theory", "perpetual_motion",
        // gosi — breadth
        "explorer", "full_circle", "well_tended",
        "many_angles", "no_weak_link", "perfect_form",
        "full_arsenal", "full_spectrum", "no_cold_corners",
        "bottomless", "master_of_arms", "wellspring_eternal",
        // zyn — forward sessions, weeks and current blocks
        "momentum", "quiet_answer", "live_current",
        "bounce_back", "chain_reaction", "undercurrent",
        "second_wind", "hidden_reserve", "unbowed",
        "phoenix", "still_thunder", "greencrown",
        // orin — course sessions, weeks and seasons
        "baseline", "first_bearing", "first_watch",
        "trim_the_sails", "steady_hand", "set_the_course",
        "cross_bearing", "true_north", "held_course",
        "master_of_seasons", "polaris", "great_circle",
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
            ("true_north", .orin),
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
        // Every patron now has at least one complete three-payout ladder live.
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
        #expect(config.badges.count == 96)
        #expect(Set(config.badges.map(\.key)) == Set(Self.canonicalKeys))
        #expect(Dictionary(grouping: config.badges, by: \.rarity).mapValues(\.count)
                == [.bronze: 24, .silver: 24, .gold: 24, .legendary: 24])
        let bronzeByPatron = Dictionary(grouping: config.badges.filter { $0.rarity == .bronze },
                                        by: \.character).mapValues(\.count)
        #expect(bronzeByPatron == [
            .vego: 3, .barok: 3, .nyra: 3, .torren: 3,
            .luma: 3, .gosi: 3, .zyn: 3, .orin: 3,
        ])
    }

    @Test("Every patron has one Form, Scouter, and realm badge in every band")
    func rewardGridIsComplete() throws {
        let config = try ProgressionConfig.load()
        let live = Set(config.badges.map(\.key))
        var seen: Set<String> = []
        for patron in CharacterKey.allCases {
            for rarity in BadgeRarity.allCases {
                for track in PatronUnlocks.RewardTrack.allCases {
                    let key = PatronUnlocks.badgeKey(for: patron, rarity: rarity, track: track)
                    #expect(key != nil, "missing \(patron) \(rarity) \(track) reward")
                    if let key {
                        #expect(live.contains(key))
                        #expect(PatronUnlocks.patron(forBadgeKey: key) == patron)
                        #expect(PatronUnlocks.rewardRarity(forBadgeKey: key) == rarity)
                        #expect(PatronUnlocks.rewardTrack(forBadgeKey: key) == track)
                        #expect(seen.insert(key).inserted, "reward badge \(key) appears twice")
                    }
                }
            }
        }
        #expect(seen.count == 96)
    }

    @Test("Scouter chassis and material advance only on Scouter badges")
    func scouterLadderUsesExactBadges() {
        #expect(PatronUnlocks.scouterCharacter(for: .torren, badgeKeys: [String]()) == .vego)
        #expect(PatronUnlocks.scouterRarity(for: .torren, badgeKeys: [String]()) == nil)
        #expect(PatronUnlocks.scouterCharacter(for: .torren, badgeKeys: ["take_aim"]) == .torren)
        #expect(PatronUnlocks.scouterRarity(for: .torren, badgeKeys: ["take_aim"]) == .bronze)
        #expect(PatronUnlocks.scouterRarity(for: .torren,
                                                    badgeKeys: ["take_aim", "bullseye",
                                                                "raised_bar", "deadeye"])
                == .legendary)
        #expect(PatronUnlocks.scouterRarity(for: .vego, badgeKeys: [String]()) == .bronze)
    }

    @Test("Nyra's form ladder ends at The Kept Year, not her realm badge")
    func nyraFormRungsFollowPresenceLane() {
        #expect(PatronUnlocks.formTier(for: .nyra, badgeKeys: ["steady_flame"])
                == .ascendant)
        #expect(PatronUnlocks.formTier(for: .nyra, badgeKeys: ["chamber_resident"])
                == .radiant)
        #expect(PatronUnlocks.formTier(for: .nyra, badgeKeys: ["kept_year"])
                == .zenith)
        #expect(PatronUnlocks.formTier(for: .nyra, badgeKeys: ["unbroken_year"])
                == .base)
    }

    @Test("Luma's form ladder follows the Rested Workout lane")
    func lumaFormRungsFollowRestedWorkoutLane() {
        #expect(PatronUnlocks.formTier(for: .luma, badgeKeys: ["even_trace"])
                == .ascendant)
        #expect(PatronUnlocks.formTier(for: .luma, badgeKeys: ["verified_hypothesis"])
                == .radiant)
        #expect(PatronUnlocks.formTier(for: .luma, badgeKeys: ["rested_edge"])
                == .zenith)
        #expect(PatronUnlocks.formTier(for: .luma, badgeKeys: ["unified_theory"])
                == .base)
    }

    @Test("Gosi's form ladder follows the Arsenal Mark lane")
    func gosiFormRungsFollowArsenalMarkLane() {
        #expect(PatronUnlocks.formTier(for: .gosi, badgeKeys: ["many_angles"])
                == .ascendant)
        #expect(PatronUnlocks.formTier(for: .gosi, badgeKeys: ["full_arsenal"])
                == .radiant)
        #expect(PatronUnlocks.formTier(for: .gosi, badgeKeys: ["bottomless"])
                == .zenith)
        #expect(PatronUnlocks.formTier(for: .gosi, badgeKeys: ["perfect_form"])
                == .base)
    }

    @Test("Zyn's form ladder follows the Forward Session lane")
    func zynFormRungsFollowForwardSessionLane() {
        #expect(PatronUnlocks.formTier(for: .zyn, badgeKeys: ["bounce_back"])
                == .ascendant)
        #expect(PatronUnlocks.formTier(for: .zyn, badgeKeys: ["second_wind"])
                == .radiant)
        #expect(PatronUnlocks.formTier(for: .zyn, badgeKeys: ["phoenix"])
                == .zenith)
        #expect(PatronUnlocks.formTier(for: .zyn, badgeKeys: ["unbowed"])
                == .base)
    }

    @Test("Orin's form ladder follows Passage departures")
    func orinFormRungsFollowPassageDepartures() {
        #expect(PatronUnlocks.patron(forBadgeKey: "baseline") == .orin)
        #expect(PatronUnlocks.unlockedPatrons(badgeKeys: ["baseline"]) == [.vego, .orin])
        #expect(PatronUnlocks.formTier(for: .orin, badgeKeys: ["trim_the_sails"])
                == .ascendant)
        #expect(PatronUnlocks.formTier(for: .orin, badgeKeys: ["cross_bearing"])
                == .radiant)
        #expect(PatronUnlocks.formTier(for: .orin, badgeKeys: ["master_of_seasons"])
                == .zenith)
        #expect(PatronUnlocks.formTier(for: .orin, badgeKeys: ["polaris"])
                == .base)
    }

    @Test("Locked-card copy exists for every patron")
    func requirementCopy() {
        for patron in CharacterKey.allCases {
            let copy = PatronUnlocks.requirement(for: patron)
            #expect(!copy.isEmpty)
            #expect(!copy.contains("!")) // story voice: no exclamation marks
        }
    }

    /// Badges are PERMANENT: an award already in a user's ledger keeps counting even
    /// after its key leaves the live config. Dropping a retired key from the lookup
    /// silently RE-LOCKS a patron the user already awakened, so the reverse index must
    /// stay a superset of every key ever shipped.
    @Test("Retired badge keys still wake their patron")
    func retiredKeysStillUnlock() {
        let retiredExpectations: [(key: String, patron: CharacterKey)] = [
            ("midnight_oil", .zyn),        // shipped in the v2 catalog, cut in v3
            ("reforged", .zyn),
            ("return_to_form", .zyn),
            ("dawn_patrol", .gosi),
            ("million_pound_club", .barok),
            ("twenty_ton_day", .barok),
            ("ten_million", .barok),
            ("hundred_grand", .barok),
            ("walking_legend", .vego),
            ("chamber_regular", .nyra),
            ("by_the_book", .torren),
            ("planners_pride", .torren),
            ("lab_partner", .luma),
            ("well_rested", .luma),
        ]
        for (key, patron) in retiredExpectations {
            #expect(PatronUnlocks.patron(forBadgeKey: key) == patron,
                    "retired badge \(key) must still map to \(patron)")
            #expect(PatronUnlocks.unlockedPatrons(badgeKeys: [key]) == [.vego, patron],
                    "a ledger holding only \(key) must keep \(patron) awake")
        }
    }

    /// A live badge with no patron line premieres silent in the workout summary.
    @Test("Every live badge has a patron voice line")
    func everyBadgeHasAPatronLine() throws {
        let config = try ProgressionConfig.load()
        for def in config.badges {
            let line = PatronLines.line(forBadgeKey: def.key)
            #expect(line?.isEmpty == false, "badge \(def.key) has no patron line")
        }
    }

    /// Retired keys keep their lines too — a historical medallion still speaks.
    @Test("Retired badges keep their patron lines")
    func retiredBadgesKeepLines() {
        for key in ["midnight_oil", "reforged", "dawn_patrol", "million_pound_club"] {
            #expect(PatronLines.line(forBadgeKey: key)?.isEmpty == false)
        }
    }
}
