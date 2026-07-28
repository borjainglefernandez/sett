import Foundation

/// Typed access to progression_config.json. All tuning constants live in the JSON so
/// client and server share one file; nothing here is hardcoded logic.
public struct ProgressionConfig {
    public let raw: [String: Any]

    // Typed sub-configs the engines use on hot paths.
    public struct EffectiveSet: Sendable {
        public let minReps: Int, maxReps: Int
        public let minFractionOfBestE1RM: Double
        public let maxSetsPerExercisePerWorkout: Int, maxSetsPerWorkout: Int
    }
    public struct QualifyingWorkout: Sendable {
        public let minEffectiveSets: Int, minDurationMinutes: Int
    }
    public struct E1RM: Sendable { public let repCap: Int, divisor: Int }
    public struct Rival: Sendable {
        public let weeklyGrowth: Int
        public let forms: Int
        public let surgeFactor: Double
        public let growthFloor: Int
        /// Fraction of the user's measured weekly pace Vexeth is allowed to match.
        public let paceFactor: Double
        /// Vexeth's opening base is seeded RELATIVE to the user, not from a constant:
        /// `max(minStartPL, startFactorOfOpeningPL × PL)` once the user has logged
        /// `seedAfterQualifyingDays` distinct qualifying days. A fixed 3,000 sat below
        /// almost every opening PL, so his whole three-form arc could be beaten inside
        /// the first week — a strong lifter's first upper day alone opened above it.
        public let startFactorOfOpeningPL: Double
        public let minStartPL: Int
        public let seedAfterQualifyingDays: Int
        /// A form must be worn for this long before it can surge or rebirth. Without a
        /// dwell floor the machine transitions the instant `userPL` passes him, and
        /// during the opening ramp that is every session.
        public let minDaysPerForm: Int
        public let minSessionsPerForm: Int
    }
    public struct PowerLevel: Sendable {
        public let strengthWindowDays: Int, volumeWindowDays: Int
        public let strengthWeight: Double, volumeWeight: Double
        public let consistencyPerWeek: Double
        public let consistencyMaxWeeks: Int, streakMinDaysPerWeek: Int
        /// Volume weight for sets logged in a rested-surge workout (first qualifying
        /// session after a full rest day) — the WoW-style rested bonus, made real.
        public let restedSurgeMultiplier: Double
        /// PL scales in linearly over the lifter's first N distinct qualifying days.
        /// Without it the full formula fires on session one, so day-one PL is really a
        /// readout of how many strength buckets that session happened to touch (a legs
        /// day opened ~1,750, an upper day ~3,600 — for the same person), and three of
        /// five named forms were consumed in the first four days. 0 disables the ramp.
        public let openingRampDays: Int
    }
    public struct BadgeDef: Sendable, Hashable {
        public let key: String
        public let name: String
        public let rarity: BadgeRarity
        public let character: CharacterKey
        public let params: [String: Int]
    }

    public let effectiveSet: EffectiveSet
    public let qualifyingWorkout: QualifyingWorkout
    public let e1rm: E1RM
    public let powerLevel: PowerLevel
    public let badges: [BadgeDef]
    public let rivalValues: Rival
    /// Raw compatibility view retained for app call sites while they migrate to the
    /// typed values above.
    public let rival: [String: Any]

    public static func load() throws -> ProgressionConfig {
        guard let url = Bundle.module.url(forResource: "progression_config", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let data = try Data(contentsOf: url)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CocoaError(.propertyListReadCorrupt)
        }
        return try ProgressionConfig(json: json)
    }

    public init(json: [String: Any]) throws {
        self.raw = json

        let es = json["effectiveSet"] as? [String: Any] ?? [:]
        self.effectiveSet = EffectiveSet(
            minReps: es["minReps"] as? Int ?? 1,
            maxReps: es["maxReps"] as? Int ?? 30,
            minFractionOfBestE1RM: es["minFractionOfBestE1RM"] as? Double ?? 0.4,
            maxSetsPerExercisePerWorkout: es["maxSetsPerExercisePerWorkout"] as? Int ?? 6,
            maxSetsPerWorkout: es["maxSetsPerWorkout"] as? Int ?? 30
        )
        let qw = json["qualifyingWorkout"] as? [String: Any] ?? [:]
        self.qualifyingWorkout = QualifyingWorkout(
            minEffectiveSets: qw["minEffectiveSets"] as? Int ?? 3,
            minDurationMinutes: qw["minDurationMinutes"] as? Int ?? 10
        )
        let e1 = json["e1rm"] as? [String: Any] ?? [:]
        self.e1rm = E1RM(repCap: max(0, e1["repCap"] as? Int ?? 12),
                         divisor: max(1, e1["divisor"] as? Int ?? 30))

        let pl = json["powerLevel"] as? [String: Any] ?? [:]
        self.powerLevel = PowerLevel(
            strengthWindowDays: pl["strengthWindowDays"] as? Int ?? 90,
            volumeWindowDays: pl["volumeWindowDays"] as? Int ?? 28,
            strengthWeight: pl["strengthWeight"] as? Double ?? 4.0,
            volumeWeight: pl["volumeWeight"] as? Double ?? 8.0,
            consistencyPerWeek: pl["consistencyPerWeek"] as? Double ?? 0.025,
            consistencyMaxWeeks: pl["consistencyMaxWeeks"] as? Int ?? 20,
            streakMinDaysPerWeek: pl["streakMinDaysPerWeek"] as? Int ?? 2,
            restedSurgeMultiplier: pl["restedSurgeMultiplier"] as? Double ?? 1.25,
            openingRampDays: max(0, pl["openingRampDays"] as? Int ?? 12)
        )

        var defs: [BadgeDef] = []
        if let badgeJSON = json["badges"] as? [String: [String: Any]] {
            for (key, body) in badgeJSON {
                let rarity = BadgeRarity(rawValue: body["rarity"] as? String ?? "bronze") ?? .bronze
                let character = CharacterKey(rawValue: body["character"] as? String ?? "vego") ?? .vego
                var params: [String: Int] = [:]
                for (k, v) in body {
                    if let i = v as? Int { params[k] = i }
                }
                defs.append(BadgeDef(key: key, name: body["name"] as? String ?? key,
                                     rarity: rarity, character: character, params: params))
            }
        }
        self.badges = defs.sorted { $0.key < $1.key }
        let rival = json["rival"] as? [String: Any] ?? [:]
        self.rival = rival
        self.rivalValues = Rival(
            weeklyGrowth: max(0, rival["weeklyGrowth"] as? Int ?? 350),
            forms: max(1, rival["forms"] as? Int ?? 3),
            surgeFactor: max(1, rival["surgeFactor"] as? Double ?? 1.12),
            growthFloor: max(0, rival["growthFloor"] as? Int ?? 50),
            paceFactor: min(0.99, max(0, rival["paceFactor"] as? Double ?? 0.9)),
            startFactorOfOpeningPL: max(1, rival["startFactorOfOpeningPL"] as? Double ?? 1.35),
            minStartPL: max(0, rival["minStartPL"] as? Int ?? 2_500),
            seedAfterQualifyingDays: max(1, rival["seedAfterQualifyingDays"] as? Int ?? 4),
            minDaysPerForm: max(0, rival["minDaysPerForm"] as? Int ?? 21),
            minSessionsPerForm: max(0, rival["minSessionsPerForm"] as? Int ?? 8)
        )
    }

    public func badge(_ key: String) -> BadgeDef? {
        badges.first { $0.key == key }
    }

}

// `raw`/`rival` hold [String: Any] parsed once at startup and never mutated;
// the type is safe to pass across actors in practice.
extension ProgressionConfig: @unchecked Sendable {}
