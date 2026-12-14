import Foundation

/// Which patron each badge belongs to — and therefore when each patron awakens.
///
/// Cast law: patrons are voices and witnesses, not parallel ladders. A patron
/// wakes the moment the user earns their FIRST badge in that patron's domain;
/// Vego, the starter patron, is always awake. Unlocks are derived from the set
/// of earned badge keys on every recompute — no new persisted model — which
/// makes them idempotent and fully retroactive for existing users.
public enum PatronUnlocks {

    /// The three visual rewards inside every patron/rarity band. Keeping this
    /// assignment beside the patron partition gives Forms, Scouters, realms, the
    /// trophy case, and the roadmap one canonical badge-to-reward answer.
    public enum RewardTrack: String, CaseIterable, Sendable {
        case form, scouter, realm
    }

    /// The canonical badge→patron partition, exhaustive over the live badge
    /// catalog. Every badge key appears in exactly one domain; this table is
    /// the single source of truth, and the tests hold it against the config so
    /// a badge rename breaks a test, not the feature. Keys retired from the live
    /// catalog move to `retiredDomains` — they are never simply deleted.
    static let domains: [CharacterKey: Set<String>] = [
        .vego:   ["new_ceiling", "clean_break", "ember_vigil",
                  "triple_threat", "forge_ladder", "limit_break",
                  "scanner_breaker", "rival_slayer", "power_to_weight",
                  "singularity_witness", "six_crowns", "ember_dynasty"],
        .barok:  ["heavy_day", "twice_struck", "standing_stone",
                  "peak_week", "new_seam", "bedrock",
                  "high_bench", "in_the_zone", "the_ascent",
                  "atlas_month", "keystone", "atlas_age"],
        .nyra:   ["ignition", "even_burn", "pilot_light",
                  "steady_flame", "clockwork", "long_vigil",
                  "chamber_resident", "undimmed", "unbroken_cadence",
                  "kept_year", "clockspire_engine", "unbroken_year"],
        .torren: ["goal_getter", "take_aim", "standing_orders",
                  "marksman", "bullseye", "under_the_call",
                  "spread_shot", "raised_bar", "serial_achiever",
                  "called_shot", "deadeye", "range_warden"],
        .luma:   ["surge_rider", "lossless", "duty_cycle",
                  "even_trace", "deload_discipline", "steady_state",
                  "verified_hypothesis", "controlled_descent", "recovery_protocol",
                  "rested_edge", "unified_theory", "perpetual_motion"],
        .gosi:   ["explorer", "full_circle", "well_tended",
                  "many_angles", "no_weak_link", "perfect_form",
                  "full_arsenal", "full_spectrum", "no_cold_corners",
                  "bottomless", "master_of_arms", "wellspring_eternal"],
        .zyn:    ["momentum", "quiet_answer", "live_current",
                  "bounce_back", "chain_reaction", "undercurrent",
                  "second_wind", "hidden_reserve", "unbowed",
                  "phoenix", "still_thunder", "greencrown"],
        .orin:   ["baseline", "first_bearing", "first_watch",
                  "trim_the_sails", "steady_hand", "set_the_course",
                  "cross_bearing", "true_north", "held_course",
                  "master_of_seasons", "polaris", "great_circle"],
    ]

    static let stagedDomains: [CharacterKey: Set<String>] = [:]

    /// Badge keys RETIRED from the live catalog, kept mapped to the patron they woke.
    ///
    /// Badges are permanent: an award already in a user's ledger must keep counting
    /// forever, even after its key leaves `progression_config.json`. Without this,
    /// shipping a catalog revision silently RE-LOCKS a patron the user already
    /// awakened — someone who woke Zyn with `midnight_oil` or `reforged` would watch
    /// him re-seal on update. This table is append-only: never delete a key from it.
    /// It is deliberately separate from `domains` so the exhaustive-partition tests
    /// keep asserting over the live catalog alone.
    static let retiredDomains: [CharacterKey: Set<String>] = [
        .vego:   ["walking_legend"],
        .barok:  ["twenty_ton_day", "hundred_grand", "million_pound_club", "ten_million"],
        .nyra:   ["chamber_regular"],
        .torren: ["by_the_book", "planners_pride"],
        .luma:   ["lab_partner", "well_rested"],
        .gosi:   ["dawn_patrol"],
        .zyn:    ["midnight_oil", "return_to_form", "reforged"],
    ]

    /// Reverse index built once from the live partition PLUS the retired keys, so
    /// per-badge lookups stay O(1) on the recompute hot path. The live catalog wins
    /// on any key present in both (a badge that came back from retirement, or moved
    /// domains, is owned by its current assignment).
    private static let patronByBadgeKey: [String: CharacterKey] = {
        var map: [String: CharacterKey] = [:]
        for (patron, keys) in retiredDomains {
            for key in keys { map[key] = patron }
        }
        for (patron, keys) in stagedDomains {
            for key in keys { map[key] = patron }
        }
        for (patron, keys) in domains {
            for key in keys { map[key] = patron }
        }
        return map
    }()

    /// Exact 4x3 reward grid. The first badge in each rarity band pays the Form,
    /// the second pays the Scouter material, and the third advances the realm.
    /// Vego's bronze Form and iron Scouter are issued on day zero; their two bronze
    /// badges certify those slots instead of granting duplicate art.
    private static let rewardBadges: [CharacterKey: [BadgeRarity: [RewardTrack: String]]] = [
        .vego: [
            .bronze: [.form: "new_ceiling", .scouter: "clean_break", .realm: "ember_vigil"],
            .silver: [.form: "triple_threat", .scouter: "forge_ladder", .realm: "limit_break"],
            .gold: [.form: "scanner_breaker", .scouter: "rival_slayer", .realm: "power_to_weight"],
            .legendary: [.form: "singularity_witness", .scouter: "six_crowns", .realm: "ember_dynasty"],
        ],
        .barok: [
            .bronze: [.form: "heavy_day", .scouter: "twice_struck", .realm: "standing_stone"],
            .silver: [.form: "peak_week", .scouter: "new_seam", .realm: "bedrock"],
            .gold: [.form: "high_bench", .scouter: "in_the_zone", .realm: "the_ascent"],
            .legendary: [.form: "atlas_month", .scouter: "keystone", .realm: "atlas_age"],
        ],
        .nyra: [
            .bronze: [.form: "ignition", .scouter: "even_burn", .realm: "pilot_light"],
            .silver: [.form: "steady_flame", .scouter: "clockwork", .realm: "long_vigil"],
            .gold: [.form: "chamber_resident", .scouter: "undimmed", .realm: "unbroken_cadence"],
            .legendary: [.form: "kept_year", .scouter: "clockspire_engine", .realm: "unbroken_year"],
        ],
        .torren: [
            .bronze: [.form: "goal_getter", .scouter: "take_aim", .realm: "standing_orders"],
            .silver: [.form: "marksman", .scouter: "bullseye", .realm: "under_the_call"],
            .gold: [.form: "spread_shot", .scouter: "raised_bar", .realm: "serial_achiever"],
            .legendary: [.form: "called_shot", .scouter: "deadeye", .realm: "range_warden"],
        ],
        .luma: [
            .bronze: [.form: "surge_rider", .scouter: "lossless", .realm: "duty_cycle"],
            .silver: [.form: "even_trace", .scouter: "deload_discipline", .realm: "steady_state"],
            .gold: [.form: "verified_hypothesis", .scouter: "controlled_descent", .realm: "recovery_protocol"],
            .legendary: [.form: "rested_edge", .scouter: "unified_theory", .realm: "perpetual_motion"],
        ],
        .gosi: [
            .bronze: [.form: "explorer", .scouter: "full_circle", .realm: "well_tended"],
            .silver: [.form: "many_angles", .scouter: "no_weak_link", .realm: "perfect_form"],
            .gold: [.form: "full_arsenal", .scouter: "full_spectrum", .realm: "no_cold_corners"],
            .legendary: [.form: "bottomless", .scouter: "master_of_arms", .realm: "wellspring_eternal"],
        ],
        .zyn: [
            .bronze: [.form: "momentum", .scouter: "quiet_answer", .realm: "live_current"],
            .silver: [.form: "bounce_back", .scouter: "chain_reaction", .realm: "undercurrent"],
            .gold: [.form: "second_wind", .scouter: "hidden_reserve", .realm: "unbowed"],
            .legendary: [.form: "phoenix", .scouter: "still_thunder", .realm: "greencrown"],
        ],
        .orin: [
            .bronze: [.form: "baseline", .scouter: "first_bearing", .realm: "first_watch"],
            .silver: [.form: "trim_the_sails", .scouter: "steady_hand", .realm: "set_the_course"],
            .gold: [.form: "cross_bearing", .scouter: "true_north", .realm: "held_course"],
            .legendary: [.form: "master_of_seasons", .scouter: "polaris", .realm: "great_circle"],
        ],
    ]

    private static let rewardByBadgeKey: [String: (track: RewardTrack, rarity: BadgeRarity)] = {
        var result: [String: (RewardTrack, BadgeRarity)] = [:]
        for bands in rewardBadges.values {
            for (rarity, tracks) in bands {
                for (track, key) in tracks { result[key] = (track, rarity) }
            }
        }
        return result
    }()

    /// The patron whose domain contains `key`, or nil for unknown keys.
    /// Unknown keys are ignored rather than trapped — a config/app version skew
    /// must never take patron unlocks down with it.
    public static func patron(forBadgeKey key: String) -> CharacterKey? {
        patronByBadgeKey[key]
    }

    public static func rewardTrack(forBadgeKey key: String) -> RewardTrack? {
        rewardByBadgeKey[key]?.track
    }

    public static func rewardRarity(forBadgeKey key: String) -> BadgeRarity? {
        rewardByBadgeKey[key]?.rarity
    }

    public static func badgeKey(for patron: CharacterKey, rarity: BadgeRarity,
                                track: RewardTrack) -> String? {
        rewardBadges[patron]?[rarity]?[track]
    }

    public static func badgeKeys(for patron: CharacterKey, track: RewardTrack) -> [String] {
        BadgeRarity.allCases.compactMap { badgeKey(for: patron, rarity: $0, track: track) }
    }

    /// Every patron awake given the earned badge keys. Always includes .vego
    /// (the starter patron); unknown keys contribute nothing.
    public static func unlockedPatrons(badgeKeys: some Sequence<String>) -> Set<CharacterKey> {
        var unlocked: Set<CharacterKey> = [.vego]
        for key in badgeKeys {
            if let patron = patronByBadgeKey[key] {
                unlocked.insert(patron)
            }
        }
        return unlocked
    }

    /// Returns the highest portrait rung paid for by the exact Form badge in each
    /// band. Bronze is Form I/base, silver Form II, gold Form III, legendary Final.
    public static func formTier(for patron: CharacterKey,
                                badgeKeys: some Sequence<String>) -> TransformationTier {
        let earned = Set(badgeKeys)
        var tier: TransformationTier = .base
        if let key = badgeKey(for: patron, rarity: .silver, track: .form), earned.contains(key) {
            tier = .ascendant
        }
        if let key = badgeKey(for: patron, rarity: .gold, track: .form), earned.contains(key) {
            tier = .radiant
        }
        if let key = badgeKey(for: patron, rarity: .legendary, track: .form), earned.contains(key) {
            tier = .zenith
        }
        return tier
    }

    /// Highest material band earned for this patron's instrument. Vego's iron
    /// instrument is issued at install; every other patron reveals their unique
    /// chassis with their bronze Scouter badge.
    public static func scouterRarity(for patron: CharacterKey,
                                     badgeKeys: some Sequence<String>) -> BadgeRarity? {
        let earned = Set(badgeKeys)
        var rarity: BadgeRarity? = patron == .vego ? .bronze : nil
        for candidate in BadgeRarity.allCases {
            if let key = badgeKey(for: patron, rarity: candidate, track: .scouter),
               earned.contains(key) {
                rarity = candidate
            }
        }
        return rarity
    }

    /// Before a patron's own chassis is earned, their readings remain on Vego's
    /// issued instrument instead of leaking a locked Scouter silhouette.
    public static func scouterCharacter(for patron: CharacterKey,
                                        badgeKeys: some Sequence<String>) -> CharacterKey {
        scouterRarity(for: patron, badgeKeys: badgeKeys) == nil ? .vego : patron
    }

    /// One-line story-voice hint for a locked patron card. Vego is never shown
    /// locked, but returns sane copy anyway so callers need no special case.
    public static func requirement(for patron: CharacterKey) -> String {
        switch patron {
        case .vego:   "The Ember Prince walks with you from the first scan."
        case .gosi:   "Wander the arsenal — your first variety badge wakes the Bottomless."
        case .barok:  "Build productive capacity — your first Barok badge wakes the Mountain."
        case .nyra:   "Bank Active Weeks — your first consistency badge wakes Nyra."
        case .torren: "Set a goal and hit it — your first goal badge wakes Torren."
        case .luma:    "Let recovery power a lift — your first recovery badge wakes Luma."
        case .zyn:    "Come back stronger — your first comeback badge wakes Zyn."
        case .orin:   "Choose Bulk, Maintain, or Cut — your first Passage badge wakes Orin."
        }
    }
}
