import Foundation

/// Which patron each badge belongs to — and therefore when each patron awakens.
///
/// Cast law: patrons are voices and witnesses, not parallel ladders. A patron
/// wakes the moment the user earns their FIRST badge in that patron's domain;
/// Vego, the starter patron, is always awake. Unlocks are derived from the set
/// of earned badge keys on every recompute — no new persisted model — which
/// makes them idempotent and fully retroactive for existing users.
public enum PatronUnlocks {

    /// The canonical badge→patron partition, exhaustive over the live 31-badge
    /// catalog. Every badge key appears in exactly one domain; this table is
    /// the single source of truth, and the tests hold it against the config so
    /// a badge rename breaks a test, not the feature. Keys retired from the live
    /// catalog move to `retiredDomains` — they are never simply deleted.
    static let domains: [CharacterKey: Set<String>] = [
        .vego:   ["new_ceiling", "limit_break", "triple_threat", "scanner_breaker",
                  "power_to_weight",
                  "rival_slayer", "singularity_witness"],
        .barok:  ["heavy_day", "peak_week", "in_the_zone", "atlas_month"],
        .nyra:   ["ignition", "steady_flame", "chamber_resident", "unbroken_year"],
        .torren: ["goal_getter", "marksman", "serial_achiever", "called_shot"],
        .luma:   ["surge_rider", "deload_discipline", "recovery_protocol", "rested_edge"],
        .gosi:   ["explorer", "perfect_form", "full_arsenal", "bottomless"],
        .zyn:    ["bounce_back", "momentum", "second_wind", "phoenix"],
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
        for (patron, keys) in domains {
            for key in keys { map[key] = patron }
        }
        return map
    }()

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

    /// One-line story-voice hint for a locked patron card. Vego is never shown
    /// locked, but returns sane copy anyway so callers need no special case.
    public static func requirement(for patron: CharacterKey) -> String {
        switch patron {
        case .vego:   "The Ember Prince walks with you from the first scan."
        case .gosi:   "Wander the arsenal — your first variety badge wakes the Bottomless."
        case .barok:  "Move real tonnage — your first tonnage badge wakes the Mountain."
        case .nyra:   "String the weeks together — your first streak badge wakes Nyra."
        case .torren: "Set a goal and hit it — your first goal badge wakes Torren."
        case .luma:    "Let recovery power a lift — your first recovery badge wakes Luma."
        case .zyn:    "Come back stronger — your first comeback badge wakes Zyn."
        }
    }
}
