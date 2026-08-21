import Foundation

/// Typed access to progression_config.json. All tuning constants live in the JSON so
/// client and server share one file; nothing here is hardcoded logic.
public struct ProgressionConfig {
    public let raw: [String: Any]

    // Typed sub-configs the engines use on hot paths.
    public struct EffectiveSet: Sendable {
        public let minReps: Int, maxReps: Int
        /// PL volume gives ordinary sets full credit through this many reps, then
        /// tapers the remaining accepted reps. This keeps high-rep/calisthenics sets
        /// valid without making a 100-rep set a linear Power-Level exploit.
        public let fullVolumeReps: Int
        public let overflowVolumeRepFactor: Double
        public let minFractionOfBestE1RM: Double
        public let maxSetsPerExercisePerWorkout: Int, maxSetsPerWorkout: Int
    }
    public struct QualifyingWorkout: Sendable {
        public let minEffectiveSets: Int, minDurationMinutes: Int
    }
    public struct E1RM: Sendable { public let repCap: Int, divisor: Int }
    public struct Rival: Sendable {
        /// Independent compound growth for each active training week. Vexeth never
        /// copies the user's recent PL pace; skipped weeks still freeze his clock.
        public let weeklyGrowthRate: Double
        public let forms: Int
        public let surgeFactor: Double
        /// Factor used when a completed cycle is allowed to rebirth.
        public let rebirthFactorOfCurrentPL: Double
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
        /// A removed strength region remains in the normalization denominator for
        /// this long. Matching the strength window prevents toggling a weak region
        /// off from producing an instant PL spike while its recent evidence expires.
        public let strengthDisableGraceDays: Int
        /// Strength is the core scale. Recent work and consistency add bounded
        /// fractions of this core instead of multiplying one another.
        public let strengthWeight: Double
        /// Weekly productive volume reaches full readiness at approximately this
        /// multiple of Strength Score. This keeps the lane relative to the lifter.
        public let volumeTargetPerStrength: Double
        /// Maximum fractions of the strength core added by recent work and
        /// consistency. Defaults 0.15 / 0.50 yield a mature 60.6 / 9.1 / 30.3 split.
        public let maxVolumeBonus: Double
        public let maxConsistencyBonus: Double
        /// Every streak week counts, but the remaining consistency allowance halves
        /// over this many qualifying weeks. There is no hard week cutoff.
        public let consistencyHalfLifeWeeks: Double
        public let streakMinDaysPerWeek: Int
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
    public struct OrinPassage: Sendable {
        /// Two qualifying workouts freeze a Passage departure. Formal routines are
        /// never required; every workout already carries the user's broad phase.
        public let baselineSessions: Int
        /// One Active Week can be banked per calendar week after this many distinct
        /// qualifying training days under the same phase.
        public let minActiveDays: Int
        public let bearingWeeks: Int
        public let landfallWeeks: Int
        /// A missed Landfall does not reset the Passage. Sett checks again after this
        /// many additional Active Weeks while the same phase is held.
        public let retryWeeks: Int
        public let trendWindowDays: Int
        public let minRepeatedExercises: Int
        public let bulkFloorPercent: Int
        public let maintainFloorPercent: Int
        public let cutFloorPercent: Int
    }
    public struct BadgeDef: Sendable, Hashable {
        public let key: String
        public let name: String
        public let rarity: BadgeRarity
        public let character: CharacterKey
        public let params: [String: Int]
    }
    public struct BadgeAttention: Sendable, Hashable, Identifiable {
        public let key: String
        public let name: String
        public let status: String
        public let eta: String
        public let problem: String
        public let proposedFix: String

        public var id: String { key }
    }

    public let effectiveSet: EffectiveSet
    public let qualifyingWorkout: QualifyingWorkout
    public let e1rm: E1RM
    public let powerLevel: PowerLevel
    public let orinPassage: OrinPassage
    public let badges: [BadgeDef]
    /// Staged catalog entries that remain intentionally non-earnable. The app
    /// surfaces these in Badge Lab with the blocker and proposed replacement rather
    /// than silently showing a trophy whose evaluator cannot honor its contract.
    public let badgeAttention: [BadgeAttention]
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
            maxReps: es["maxReps"] as? Int ?? 100,
            fullVolumeReps: max(1, es["fullVolumeReps"] as? Int ?? 30),
            overflowVolumeRepFactor: min(1, max(0,
                es["overflowVolumeRepFactor"] as? Double ?? 0.25)),
            minFractionOfBestE1RM: es["minFractionOfBestE1RM"] as? Double ?? 0.4,
            maxSetsPerExercisePerWorkout: es["maxSetsPerExercisePerWorkout"] as? Int ?? 6,
            maxSetsPerWorkout: es["maxSetsPerWorkout"] as? Int ?? 30
        )
        let qw = json["qualifyingWorkout"] as? [String: Any] ?? [:]
        self.qualifyingWorkout = QualifyingWorkout(
            minEffectiveSets: qw["minEffectiveSets"] as? Int ?? 8,
            minDurationMinutes: qw["minDurationMinutes"] as? Int ?? 25
        )
        let e1 = json["e1rm"] as? [String: Any] ?? [:]
        self.e1rm = E1RM(repCap: max(0, e1["repCap"] as? Int ?? 12),
                         divisor: max(1, e1["divisor"] as? Int ?? 30))

        let pl = json["powerLevel"] as? [String: Any] ?? [:]
        self.powerLevel = PowerLevel(
            strengthWindowDays: pl["strengthWindowDays"] as? Int ?? 90,
            volumeWindowDays: pl["volumeWindowDays"] as? Int ?? 28,
            strengthDisableGraceDays: max(0, pl["strengthDisableGraceDays"] as? Int ?? 90),
            strengthWeight: pl["strengthWeight"] as? Double ?? 4.0,
            volumeTargetPerStrength: max(0.000_001,
                pl["volumeTargetPerStrength"] as? Double ?? 6.0),
            maxVolumeBonus: max(0, pl["maxVolumeBonus"] as? Double ?? 0.15),
            maxConsistencyBonus: max(0,
                pl["maxConsistencyBonus"] as? Double ?? 0.50),
            consistencyHalfLifeWeeks: max(0.000_001,
                pl["consistencyHalfLifeWeeks"] as? Double ?? 12.0),
            streakMinDaysPerWeek: pl["streakMinDaysPerWeek"] as? Int ?? 2,
            restedSurgeMultiplier: pl["restedSurgeMultiplier"] as? Double ?? 1.25,
            openingRampDays: max(0, pl["openingRampDays"] as? Int ?? 12)
        )

        let passage = json["orinPassage"] as? [String: Any] ?? [:]
        self.orinPassage = OrinPassage(
            baselineSessions: max(1, passage["baselineSessions"] as? Int ?? 2),
            minActiveDays: max(1, passage["minActiveDays"] as? Int ?? 2),
            bearingWeeks: max(1, passage["bearingWeeks"] as? Int ?? 4),
            landfallWeeks: max(1, passage["landfallWeeks"] as? Int ?? 8),
            retryWeeks: max(1, passage["retryWeeks"] as? Int ?? 2),
            trendWindowDays: max(1, passage["trendWindowDays"] as? Int ?? 90),
            minRepeatedExercises: max(1,
                passage["minRepeatedExercises"] as? Int ?? 1),
            bulkFloorPercent: max(1, passage["bulkFloorPercent"] as? Int ?? 101),
            maintainFloorPercent: max(1,
                passage["maintainFloorPercent"] as? Int ?? 99),
            cutFloorPercent: max(1, passage["cutFloorPercent"] as? Int ?? 95)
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

        var attention: [BadgeAttention] = []
        if let attentionJSON = json["badgeAttention"] as? [String: [String: Any]] {
            for (key, body) in attentionJSON {
                attention.append(BadgeAttention(
                    key: key,
                    name: body["name"] as? String ?? key,
                    status: body["status"] as? String ?? "NEEDS ATTENTION",
                    eta: body["eta"] as? String ?? "conditional",
                    problem: body["problem"] as? String ?? "Contract requires review.",
                    proposedFix: body["proposedFix"] as? String ?? "Audit and retune before promotion."
                ))
            }
        }
        self.badgeAttention = attention.sorted { lhs, rhs in
            if lhs.eta != rhs.eta { return lhs.eta.localizedStandardCompare(rhs.eta) == .orderedAscending }
            return lhs.name < rhs.name
        }
        let rival = json["rival"] as? [String: Any] ?? [:]
        self.rival = rival
        self.rivalValues = Rival(
            weeklyGrowthRate: max(0,
                rival["weeklyGrowthRate"] as? Double ?? 0.005),
            forms: max(1, rival["forms"] as? Int ?? 3),
            surgeFactor: max(1, rival["surgeFactor"] as? Double ?? 1.12),
            rebirthFactorOfCurrentPL: max(1,
                rival["rebirthFactorOfCurrentPL"] as? Double ?? 1.25),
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
