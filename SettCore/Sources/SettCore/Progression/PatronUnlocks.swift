import Foundation

/// Which patron each badge belongs to — and therefore when each patron awakens.
///
/// Cast law: patrons are voices and witnesses, not parallel ladders. A patron
/// wakes the moment the user earns their FIRST badge in that patron's domain;
/// Vego, the starter patron, is always awake. Unlocks are derived from the set
/// of earned badge keys on every recompute — no new persisted model — which
/// makes them idempotent and fully retroactive for existing users.
public enum PatronUnlocks {

    /// The canonical badge→patron partition, exhaustive over the live 77-badge
    /// catalog. Every badge key appears in exactly one domain; this table is
    /// the single source of truth, and the tests hold it against the config so
    /// a badge rename breaks a test, not the feature. Keys retired from the live
    /// catalog move to `retiredDomains` — they are never simply deleted.
    static let domains: [CharacterKey: Set<String>] = [
        .vego:   ["new_ceiling", "limit_break", "triple_threat", "scanner_breaker",
                  "power_to_weight",
                  "rival_slayer", "singularity_witness"],
        .barok:  ["heavy_day", "twice_struck", "standing_stone",
                  "peak_week", "new_seam", "bedrock",
                  "high_bench", "in_the_zone", "the_ascent",
                  "atlas_month", "keystone", "atlas_age"],
        .nyra:   ["ignition", "even_burn", "pilot_light",
                  "steady_flame", "clockwork", "long_vigil",
                  "chamber_resident", "undimmed", "unbroken_cadence",
                  "kept_year", "clockspire_engine", "unbroken_year"],
        .torren: ["goal_getter", "marksman", "bullseye", "serial_achiever", "called_shot",
                  "raised_bar", "range_warden"],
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
        .orin:   ["true_north", "held_course", "polaris"],
    ]

    static let stagedDomains: [CharacterKey: Set<String>] = [
        .orin: ["baseline", "first_bearing", "first_watch", "trim_the_sails",
                "steady_hand", "set_the_course", "cross_bearing",
                "master_of_seasons", "great_circle"],
    ]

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

    /// Patron form rungs are earned inside the patron's own domain. The user's
    /// power level still controls the shared frame material, but portrait art
    /// advances only when that patron's badge work has earned the rung.
    private static let formRungs: [CharacterKey: [[String]]] = [
        .vego:   [["limit_break", "triple_threat"],
                  ["scanner_breaker", "power_to_weight", "rival_slayer"],
                  ["singularity_witness"]],
        .barok:  [["peak_week"], ["high_bench"], ["atlas_month"]],
        .nyra:   [["steady_flame"], ["chamber_resident"], ["kept_year"]],
        .torren: [["marksman"], ["serial_achiever"], ["called_shot"]],
        .luma:   [["even_trace"], ["verified_hypothesis"], ["rested_edge"]],
        .gosi:   [["many_angles"], ["full_arsenal"], ["bottomless"]],
        .zyn:    [["bounce_back"], ["second_wind"], ["phoenix"]],
        .orin:   [["trim_the_sails", "steady_hand", "set_the_course"],
                  ["cross_bearing", "true_north", "held_course"],
                  ["master_of_seasons", "polaris", "great_circle"]],
    ]

    /// The patron whose domain contains `key`, or nil for unknown keys.
    /// Unknown keys are ignored rather than trapped — a config/app version skew
    /// must never take patron unlocks down with it.
    public static func patron(forBadgeKey key: String) -> CharacterKey? {
        patronByBadgeKey[key]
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

    /// Returns the highest portrait rung paid for by any earned badge in the
    /// patron's domain. A rung is intentionally OR-based: each listed badge is
    /// an equivalent proof of that transformation, while later rungs dominate.
    public static func formTier(for patron: CharacterKey,
                                badgeKeys: some Sequence<String>) -> TransformationTier {
        let earned = Set(badgeKeys)
        let rungs = formRungs[patron] ?? []
        var tier: TransformationTier = .base
        for (index, rung) in rungs.enumerated() where rung.contains(where: earned.contains) {
            tier = switch index {
            case 0: .ascendant
            case 1: .radiant
            default: .zenith
            }
        }
        return tier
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
        case .orin:   "Hold the course — your first phase-discipline badge wakes Orin."
        }
    }
}
