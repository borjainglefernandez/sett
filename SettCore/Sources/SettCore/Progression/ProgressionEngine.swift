import Foundation

// MARK: - Public API types (CONTRACTS.md — Progression API)

/// One currently-earned badge, derived from raw data (idempotent).
public struct BadgeGrant: Sendable, Hashable {
    public let key: String
    public let earnedAt: Date
    public let valueSnapshot: Int
    public let workoutID: UUID?
    public let exerciseID: UUID?

    public init(key: String, earnedAt: Date, valueSnapshot: Int,
                workoutID: UUID? = nil, exerciseID: UUID? = nil) {
        self.key = key
        self.earnedAt = earnedAt
        self.valueSnapshot = valueSnapshot
        self.workoutID = workoutID
        self.exerciseID = exerciseID
    }
}

/// Cached progress toward one badge. The fraction is intentionally the only value
/// shown while sealed; `earnedLabel` is optional metadata for an already-earned
/// trophy (for example, "7 groups") and must never reveal locked criteria.
public struct BadgeProgress: Sendable, Hashable {
    public let fraction: Double
    public let earnedLabel: String?

    public init(fraction: Double, earnedLabel: String? = nil) {
        self.fraction = min(1, max(0, fraction))
        self.earnedLabel = earnedLabel
    }
}

/// One PR reading that survived the same provisional/confirmation pipeline used by
/// Power Level. `verifiedAt` can be later than the set itself when a suspicious jump
/// needed a distinct-day confirmation.
public struct VerifiedPREvidence: Sendable, Hashable {
    public let exerciseID: UUID
    public let workoutID: UUID
    public let completedAt: Date
    public let verifiedAt: Date
    public let e1RMGrams: Int

    public init(exerciseID: UUID, workoutID: UUID, completedAt: Date,
                verifiedAt: Date, e1RMGrams: Int) {
        self.exerciseID = exerciseID
        self.workoutID = workoutID
        self.completedAt = completedAt
        self.verifiedAt = verifiedAt
        self.e1RMGrams = e1RMGrams
    }
}

/// One point on the power-level trajectory: the PL as it stood at the end of a
/// training day (the last qualifying workout of that day), plus a final "now"
/// point. Derived from the same per-session evals that already drive the peak,
/// so the history is free and always consistent with the live number.
public struct PLPoint: Sendable, Hashable {
    public let date: Date
    public let pl: Int
    /// The three PL levers as they stood at this point — carried so a later
    /// consumer (the breakdown UI) can attribute a change between any two points
    /// without re-deriving from raw history. Rounded to match the live snapshot's
    /// `strengthScore` / `weeklyVolumeLb` (the numbers the user actually sees).
    public let strengthScore: Int
    public let weeklyVolumeLb: Int
    public let consistencyMultiplier: Double

    public init(date: Date, pl: Int, strengthScore: Int, weeklyVolumeLb: Int,
                consistencyMultiplier: Double) {
        self.date = date
        self.pl = pl
        self.strengthScore = strengthScore
        self.weeklyVolumeLb = weeklyVolumeLb
        self.consistencyMultiplier = consistencyMultiplier
    }
}

/// The full derived progression state at a moment in time.
public struct ProgressionSnapshot: Sendable {
    public let powerLevel: Int
    public let allTimePeakPL: Int          // max(previous peak, current)
    public let strengthScore: Int
    public let weeklyVolumeLb: Int
    public let consistencyMultiplier: Double
    /// 0…1 opening-calibration factor applied to `powerLevel` during the lifter's first
    /// qualifying days. Exposed so the PL breakdown scales its rows the same way and
    /// still reconstructs the number on screen. 1 once calibration completes.
    public let openingRamp: Double
    public let streakWeeks: Int
    public let badges: [BadgeGrant]        // ALL currently-earned badges (derived, idempotent)
    public let rivalPL: Int                // Vexeth's scripted PL as of now
    public let rivalForm: Int              // 1...3
    /// True when a qualifying workout started now would earn the rested bonus
    /// (see ProgressionEngine.isRested for the exact predicate). Defaulted so
    /// existing call sites keep compiling.
    public let restedBonusActive: Bool
    /// Prestige counts for the countable badges (audit: "endless" — re-earning
    /// stamps a xN pin instead of the badge going dead after one earn).
    /// Key -> how many times the threshold has been cleared (>=1 once earned).
    public let badgeCounts: [String: Int]
    /// The power-level trajectory, one point per training day, oldest first,
    /// ending at "now". Empty until the first qualifying workout. Defaulted so
    /// existing call sites (DEBUG mocks, tests) keep compiling.
    public let powerLevelHistory: [PLPoint]
    /// The distinct qualifying-day starts (startOfDay), oldest first. The app-side
    /// rival state machine reads these to count ACTIVE weeks (absence-frozen growth)
    /// and to pro-rate the current week — a computation that needs real training days,
    /// not the trailing "now" anchor that powerLevelHistory carries. Defaulted so
    /// existing call sites keep compiling.
    public let qualifyingDayStarts: [Date]
    /// Precomputed once alongside grants. Views read this cache instead of running
    /// badge evaluators across a 31-tile grid on every render.
    public let badgeProgress: [String: BadgeProgress]
    /// The immutable source snapshots used for this exact computation. Keeping them
    /// here lets downstream views derive radar/history summaries without re-fetching
    /// and rebuilding the entire SwiftData graph on the main actor.
    public let setSamples: [SetSample]
    public let workoutSamples: [WorkoutSample]
    /// Indexed like-for-like deltas for every non-casual workout, computed once.
    public let workoutNets: [UUID: NetSummary]

    public init(powerLevel: Int, allTimePeakPL: Int, strengthScore: Int, weeklyVolumeLb: Int,
                consistencyMultiplier: Double, openingRamp: Double = 1, streakWeeks: Int,
                badges: [BadgeGrant],
                rivalPL: Int, rivalForm: Int, restedBonusActive: Bool = false,
                badgeCounts: [String: Int] = [:],
                powerLevelHistory: [PLPoint] = [],
                qualifyingDayStarts: [Date] = [],
                badgeProgress: [String: BadgeProgress] = [:],
                setSamples: [SetSample] = [],
                workoutSamples: [WorkoutSample] = [],
                workoutNets: [UUID: NetSummary] = [:]) {
        self.powerLevel = powerLevel
        self.allTimePeakPL = allTimePeakPL
        self.strengthScore = strengthScore
        self.weeklyVolumeLb = weeklyVolumeLb
        self.consistencyMultiplier = consistencyMultiplier
        self.openingRamp = openingRamp
        self.streakWeeks = streakWeeks
        self.badges = badges
        self.rivalPL = rivalPL
        self.rivalForm = rivalForm
        self.restedBonusActive = restedBonusActive
        self.badgeCounts = badgeCounts
        self.powerLevelHistory = powerLevelHistory
        self.qualifyingDayStarts = qualifyingDayStarts
        self.badgeProgress = badgeProgress
        self.setSamples = setSamples
        self.workoutSamples = workoutSamples
        self.workoutNets = workoutNets
    }


    public func progress(for definition: ProgressionConfig.BadgeDef) -> BadgeProgress? {
        badgeProgress[definition.key]
    }
}

/// Value-type snapshot of the local store the engine computes from.
public struct ProgressionInput: Sendable {
    public let sets: [SetSample]
    public let workouts: [WorkoutSample]
    public let sleep: [SleepSample]
    public let goals: [GoalSample]
    public let previousPeakPL: Int
    public let firstWorkoutDate: Date?     // anchors Vexeth's pacing script
    /// The highest rival form the user has ever driven Vexeth into (1…3). Lives in
    /// the store's rival machine; passed in so the rival-facing badges can grant
    /// through the same config path as everything else. Defaults to 1 (Form 1 seen)
    /// for callers that don't track the rival (tests, demo seeding).
    public let highestSeenRivalForm: Int
    /// Completed rebirths (cycle 1 start = 0 completed). Kept separate from the
    /// current cycle number so Singularity Witnessed names the actual climax.
    public let rivalCyclesCompleted: Int
    /// Current user-owned volume groups plus removal timestamps used by coverage
    /// evaluators' four-week stability gate.
    public let trackedMuscleGroups: Set<Muscle>
    public let muscleUntrackedSince: [Muscle: Date]
    /// The current plan's weekly ask, resolved app-side from goal + schedule. The
    /// catalog intentionally evaluates historical weeks against the current plan.
    public let plannedDaysPerWeek: Int

    public init(sets: [SetSample], workouts: [WorkoutSample], sleep: [SleepSample],
                goals: [GoalSample], previousPeakPL: Int, firstWorkoutDate: Date?,
                highestSeenRivalForm: Int = 1, rivalCyclesCompleted: Int = 0,
                trackedMuscleGroups: Set<Muscle> = Set(Muscle.volumeGroups),
                muscleUntrackedSince: [Muscle: Date] = [:],
                plannedDaysPerWeek: Int = 3) {
        self.sets = sets
        self.workouts = workouts
        self.sleep = sleep
        self.goals = goals
        self.previousPeakPL = previousPeakPL
        self.firstWorkoutDate = firstWorkoutDate
        self.highestSeenRivalForm = highestSeenRivalForm
        self.rivalCyclesCompleted = max(0, rivalCyclesCompleted)
        self.trackedMuscleGroups = trackedMuscleGroups
        self.muscleUntrackedSince = muscleUntrackedSince
        self.plannedDaysPerWeek = max(1, min(7, plannedDaysPerWeek))
    }
}

// MARK: - ProgressionEngine

/// Pure + deterministic implementation of the full gamification design doc:
/// effective sets, qualifying workouts, PR verification (provisional/verified),
/// PL = round((strengthWeight*SS + volumeWeight*sqrt(WVL)) * CM), the XP economy
/// with anti-cheese rules, all 31 badges, tier gates (level + keystone), and
/// Vexeth's scripted pacing. Every tuning constant comes from ProgressionConfig.
public enum ProgressionEngine {

    /// The six STRENGTH BUCKETS that feed the Strength Score — one best e1RM per
    /// bucket. Five are single muscles; the sixth is the whole lower body (legacy
    /// `.legs` plus the split groups), so splitting legs into glutes / hamstrings /
    /// quadriceps / calves cannot move PL: identical sets score identically whether
    /// tagged `.legs` (pre-migration history) or a split group.
    static let strengthBuckets: [Set<Muscle>] = [
        [.chest], [.triceps], [.biceps], [.shoulders], [.back], Muscle.lowerBody,
    ]

    /// The bucket a muscle contributes to, nil for non-scoring groups
    /// (`.core`, `.other`) — shared by the Strength Score loop and the
    /// bucket-coverage badge so they can never disagree.
    static func strengthBucketIndex(for muscle: Muscle) -> Int? {
        strengthBuckets.firstIndex { $0.contains(muscle) }
    }

    public static func compute(input: ProgressionInput, config: ProgressionConfig,
                               calendar: Calendar, asOf: Date) -> ProgressionSnapshot {
        compute(input: input, config: config, calendar: calendar, asOf: asOf,
                analysis: analyze(input: input, config: config,
                                  calendar: calendar, asOf: asOf))
    }

    /// Internal bridge for persistence reconciliation, which needs verified PR
    /// evidence before finalizing goals but must not run the history analysis twice.
    static func compute(input: ProgressionInput, config: ProgressionConfig,
                        calendar: Calendar, asOf: Date,
                        analysis initialAnalysis: Analysis) -> ProgressionSnapshot {
        var analysis = initialAnalysis
        analysis.effectiveSets.sort {
            SampleExtractor.setSampleComesBefore($0.sample, $1.sample)
        }
        analysis.prEvents.sort {
            if $0.date != $1.date { return $0.date < $1.date }
            if $0.exerciseID != $1.exerciseID {
                return $0.exerciseID.uuidString < $1.exerciseID.uuidString
            }
            return $0.workoutID.uuidString < $1.workoutID.uuidString
        }

        let qualifying = analysis.sessions.filter(\.isFirstQualifyingOfDay)

        // Net-vs-previous per session (workout-level rollup), cached once.
        let workoutNets = ProgressEngine.workoutNets(samples: analysis.workingSets)
        let netPositive = workoutNets.mapValues { $0.volumeGrams > 0 }

        // PL at every recomputation point (after each qualifying workout + now) —
        // drives scanner_breaker's "at any recomputation" clause and the peak.
        var plEvals: [(date: Date, pl: Int)] = []
        // Full breakdowns run in lockstep with plEvals — same moments, richer payload.
        // Kept parallel (rather than folded into plEvals) so scanner_breaker and the
        // peak keep reading the lean (date, pl) tuples they already depend on.
        var plBreakdowns: [(date: Date, b: PLBreakdown)] = []
        let evaluationMoments = qualifying.map(\.endedAt) + [asOf]
        let evaluatedBreakdowns = buildPLBreakdowns(
            at: evaluationMoments, analysis: analysis, config: config, calendar: calendar)
        for (moment, breakdown) in zip(evaluationMoments, evaluatedBreakdowns) {
            plEvals.append((moment, breakdown.pl))
            plBreakdowns.append((moment, breakdown))
        }
        let current = evaluatedBreakdowns.last
            ?? PLBreakdown(pl: 0, ssLb: 0, wvlLb: 0, cm: 1, streak: 0, openingRamp: 1)

        // The displayable history: collapse the per-session evals to one point
        // per calendar day (the last breakdown reached that day), so multiple
        // sessions in a day read as one step, not a vertical smear. The trailing
        // asOf eval anchors "now" even on a rest day. Each point carries its three
        // levers (rounded like the live snapshot) so the breakdown UI can attribute
        // a change between any two days. Only meaningful once the user has qualified
        // at least once (qualifying non-empty).
        let powerLevelHistory: [PLPoint] = qualifying.isEmpty ? [] : {
            var lastByDay: [Int: (date: Date, b: PLBreakdown)] = [:]
            for eval in plBreakdowns {
                let key = calendar.dateKey(for: eval.date)
                if let existing = lastByDay[key], existing.date >= eval.date { continue }
                lastByDay[key] = eval
            }
            return lastByDay.values
                .sorted { $0.date < $1.date }
                .map { PLPoint(date: $0.date, pl: $0.b.pl,
                               strengthScore: Int($0.b.ssLb.rounded()),
                               weeklyVolumeLb: Int($0.b.wvlLb.rounded()),
                               consistencyMultiplier: $0.b.cm) }
        }()

        let evaluator = BadgeEvaluator(analysis: analysis, qualifying: qualifying,
                                       plEvals: plEvals, plBreakdowns: plBreakdowns,
                                       netPositive: netPositive,
                                       input: input, config: config,
                                       calendar: calendar, asOf: asOf)
        var badges: [BadgeGrant] = []
        var badgeProgress: [String: BadgeProgress] = [:]
        for def in config.badges {
            if let grant = evaluator.grant(for: def) { badges.append(grant) }
            if let progress = evaluator.progress(for: def) { badgeProgress[def.key] = progress }
        }
        badges.sort { ($0.earnedAt, $0.key) < ($1.earnedAt, $1.key) }

        let peak = max(input.previousPeakPL, plEvals.map { $0.pl }.max() ?? 0)

        // Prestige counts — how many times the countable badge thresholds have
        // been cleared (limit_break per 10 verified PRs, million_pound_club per
        // 1M lifetime lb, twenty_ton_day per qualifying 20k-lb day).
        var badgeCounts: [String: Int] = [:]
        badgeCounts["limit_break"] = analysis.prEvents.count / 10
        let lifetimeGrams = analysis.effectiveSets.reduce(into: 0) { total, record in
            guard let verifiedAt = record.verifiedAt, verifiedAt <= asOf else { return }
            total += record.sample.weightGrams * record.sample.reps
        }
        badgeCounts["million_pound_club"] = Int(Units.pounds(fromGrams: lifetimeGrams)) / 1_000_000
        badgeCounts["explorer"] = Set(analysis.effectiveSets.map(\.sample.exerciseID)).count / 20

        // Vexeth pacing script — pace-aware (winnable) and absence-frozen. The surge/
        // form state machine, the daily creep and the rebirth are app-side
        // (ProgressionStore), a pure function of THIS baseline plus persisted per-cycle
        // state. Here we produce the cycle-1 baseline the snapshot exposes
        // (rivalPL/rivalForm) and the day-starts the store needs for the active-week math.
        let rival = config.rivalValues
        // Cycle-1 BASELINE only. The store seeds the real opening base relative to the
        // user (`startFactorOfOpeningPL`) once there are enough qualifying days to scale
        // from; this floor is what the snapshot exposes until then.
        let startPL = rival.minStartPL
        let configGrowth = rival.weeklyGrowth
        let forms = rival.forms
        let growthFloor = rival.growthFloor
        let rivalDayStarts = distinctQualifyingDayStarts(qualifying: qualifying)
        let rivalPL: Int
        let rivalForm: Int
        if let first = input.firstWorkoutDate, first <= asOf {
            // Cap his growth near the user's OWN trailing pace so the race can never
            // diverge (points 2 + 3): a consistent trainer always closes eventually, an
            // absent one freezes him. A brand-new user (no trend yet) meets the script.
            let paceInfo = rivalTrailingWeeklyPace(history: powerLevelHistory,
                                                   calendar: calendar, asOf: asOf)
            let growth = rivalAdaptiveGrowth(configGrowth: configGrowth,
                                             trailingWeeklyPace: paceInfo.pace,
                                             floor: growthFloor, hasTrend: paceInfo.hasTrend,
                                             paceFactor: rival.paceFactor)
            let weeks = rivalEffectiveWeeks(qualifyingDayStarts: rivalDayStarts, clockStart: first,
                                            asOf: asOf, calendar: calendar,
                                            proRateCurrentWeek: false)
            rivalPL = rivalEffectivePL(base: startPL, weeklyGrowth: growth, weeks: weeks)
            // Baseline indicator only — the real three-climb form/surge machine and the
            // rebirth live app-side (ProgressionStore.effectiveRival), so nothing here
            // can reveal AND beat a form in one tick. 1 until the user out-climbs the
            // baseline, then 2; the store owns the true form.
            rivalForm = min(forms, current.pl > rivalPL ? 2 : 1)
        } else {
            rivalPL = startPL
            rivalForm = 1
        }

        // Would a qualifying workout started right now earn the rested bonus?
        // Same predicate as the XP economy, evaluated for the day containing asOf.
        let restedActive = restedSurgeEligible(
            qualifyingDayStarts: distinctQualifyingDayStarts(qualifying: qualifying),
            at: asOf, calendar: calendar)

        return ProgressionSnapshot(
            powerLevel: current.pl,
            allTimePeakPL: peak,
            strengthScore: Int(current.ssLb.rounded()),
            weeklyVolumeLb: Int(current.wvlLb.rounded()),
            consistencyMultiplier: current.cm,
            openingRamp: current.openingRamp,
            streakWeeks: current.streak,
            badges: badges,
            rivalPL: rivalPL,
            rivalForm: rivalForm,
            restedBonusActive: restedActive,
            badgeCounts: badgeCounts,
            powerLevelHistory: powerLevelHistory,
            qualifyingDayStarts: rivalDayStarts,
            badgeProgress: badgeProgress,
            setSamples: input.sets,
            workoutSamples: input.workouts,
            workoutNets: workoutNets
        )
    }

    // MARK: - Rested bonus

    /// RESTED BONUS predicate — exact rule. Let X be the most recent local
    /// calendar day strictly before day D that had at least one qualifying
    /// workout. Day D's workout XP earns the rested bonus iff:
    ///   (1) X exists and D − X ≥ 2 days — i.e. the day immediately preceding D
    ///       (D − 1) had ZERO qualifying workouts (a true rest day), AND
    ///   (2) X falls within the trailing 14 days before that rest day —
    ///       (D − 1) − X ≤ 14, equivalently D − X ≤ 15 — an intentional rest
    ///       inside an active training period. A comeback after a longer gap
    ///       (D − X ≥ 16) earns NO bonus.
    /// The multiplier applies to the workout-XP components (base + sets + net
    /// + PR) BEFORE same-day decay and the daily cap; the cap still caps the
    /// boosted result.
    static func isRested(dayStart: Date, previousQualifyingDayStart: Date?,
                         calendar: Calendar) -> Bool {
        guard let previous = previousQualifyingDayStart else { return false }
        let gap = daysBetween(previous, dayStart, calendar: calendar)
        return gap >= 2 && gap <= 15
    }

    /// Start-time Rested Surge authority. A day can bank the surge at most once: as
    /// soon as that local day already contains a qualifying session this returns false,
    /// even though the preceding day was still a rest day.
    public static func restedSurgeEligible(qualifyingDayStarts: [Date], at date: Date,
                                           calendar: Calendar) -> Bool {
        let dayStart = calendar.startOfDay(for: date)
        let normalized = Set(qualifyingDayStarts.map { calendar.startOfDay(for: $0) })
        guard !normalized.contains(dayStart) else { return false }
        let previous = normalized.filter { $0 < dayStart }.max()
        return isRested(dayStart: dayStart, previousQualifyingDayStart: previous,
                        calendar: calendar)
    }

    // MARK: - Chronological analysis (effective sets, qualifying sessions, PR pipeline)

    struct EffectiveSetRecord {
        let sample: SetSample
        let e1RMGrams: Int
        /// nil while the reading is provisional (unconfirmed jump); set to the
        /// confirmation moment when a later distinct-day session verifies it.
        var verifiedAt: Date?
    }

    struct Session {
        let workout: WorkoutSample
        let endedAt: Date
        let dayKey: Int
        let dayStart: Date
        /// Sets passing the per-set filters (rep bounds, e1RM floor, per-exercise
        /// and per-workout caps) regardless of the first-of-day rule.
        let candidateSetCount: Int
        /// Only the first qualifying workout of a local calendar day produces
        /// effective sets; later ones exist solely for the XP decay rule.
        let isFirstQualifyingOfDay: Bool
        /// Tonnage from every set that passed the per-session effective-set filters.
        /// Unlike effective tonnage, this remains populated for later same-day
        /// sessions so session-record badges still measure actual sessions.
        let candidateTonnageGrams: Int
        let effectiveTonnageGrams: Int
        let effectiveExerciseIDs: Set<UUID>
    }

    struct PREvent {
        let date: Date
        let exerciseID: UUID
        let muscle: Muscle
        let workoutID: UUID
        let e1RMGrams: Int
    }

    struct Analysis {
        var effectiveSets: [EffectiveSetRecord] = []
        var sessions: [Session] = []       // chronological, session-qualifying only
        var prEvents: [PREvent] = []
        var workingSets: [SetSample] = []  // all non-warmup sets up to asOf
    }

    private struct PRTracker {
        var verifiedBestGrams = 0          // 0 = no verified history yet
        var hasPending = false
        var pendingGrams = 0
        var pendingDayKey = 0
        var pendingIndices: [Int] = []
        var sessionDayCount = 0
        var lastDayKey = -1
    }

    static func analyze(input: ProgressionInput, config: ProgressionConfig,
                        calendar: Calendar, asOf: Date) -> Analysis {
        var analysis = Analysis()
        let working = input.sets
            .filter { !$0.isWarmup && $0.completedAt <= asOf }
            .sorted(by: SampleExtractor.setSampleComesBefore)
        analysis.workingSets = working
        let setsByWorkout = Dictionary(grouping: working, by: \.workoutID)
        let workouts = input.workouts
            .filter { $0.endedAt != nil && $0.startedAt <= asOf }
            .sorted(by: SampleExtractor.workoutSampleComesBefore)

        let es = config.effectiveSet
        let minDuration = Double(config.qualifyingWorkout.minDurationMinutes) * 60.0
        let pr = config.prVerificationValues
        var trackers: [UUID: PRTracker] = [:]
        var daysWithQualifying: Set<Int> = []

        for workout in workouts {
            guard let endedAt = workout.endedAt, endedAt <= asOf else { continue }
            let sets = setsByWorkout[workout.id] ?? []

            // Per-set filters: rep bounds, 40% floor vs best verified e1RM once
            // history exists, first N per exercise, first M per workout (completedAt order).
            var perExerciseCount: [UUID: Int] = [:]
            var totalCount = 0
            var candidates: [SetSample] = []
            for set in sets {
                guard set.reps >= es.minReps, set.reps <= es.maxReps else { continue }
                if let best = trackers[set.exerciseID]?.verifiedBestGrams, best > 0,
                   Double(set.weightGrams) < es.minFractionOfBestE1RM * Double(best) {
                    continue
                }
                let exerciseCount = perExerciseCount[set.exerciseID, default: 0]
                guard exerciseCount < es.maxSetsPerExercisePerWorkout,
                      totalCount < es.maxSetsPerWorkout else { continue }
                perExerciseCount[set.exerciseID] = exerciseCount + 1
                totalCount += 1
                candidates.append(set)
            }

            let activeDuration = max(0, endedAt.timeIntervalSince(workout.startedAt)
                                     - Double(workout.pausedSeconds))
            guard activeDuration >= minDuration,
                  candidates.count >= config.qualifyingWorkout.minEffectiveSets else { continue }

            let dayKey = calendar.dateKey(for: workout.startedAt)
            let isFirst = !daysWithQualifying.contains(dayKey)
            daysWithQualifying.insert(dayKey)

            let candidateTonnage = candidates.reduce(0) {
                $0 + $1.weightGrams * $1.reps
            }
            var tonnage = 0
            var exerciseIDs: Set<UUID> = []
            if isFirst {
                var order: [UUID] = []
                var groups: [UUID: [SetSample]] = [:]
                for set in candidates {
                    if groups[set.exerciseID] == nil { order.append(set.exerciseID) }
                    groups[set.exerciseID, default: []].append(set)
                    tonnage += set.weightGrams * set.reps
                    exerciseIDs.insert(set.exerciseID)
                }
                for exerciseID in order {
                    processExerciseDay(sets: groups[exerciseID] ?? [], exerciseID: exerciseID,
                                       dayKey: dayKey, workoutID: workout.id,
                                       tracker: &trackers[exerciseID, default: PRTracker()],
                                       into: &analysis, pr: pr, e1rm: config.e1rm)
                }
            }

            analysis.sessions.append(Session(
                workout: workout,
                endedAt: endedAt,
                dayKey: dayKey,
                dayStart: calendar.startOfDay(for: workout.startedAt),
                candidateSetCount: candidates.count,
                isFirstQualifyingOfDay: isFirst,
                candidateTonnageGrams: candidateTonnage,
                effectiveTonnageGrams: tonnage,
                effectiveExerciseIDs: exerciseIDs
            ))
        }
        return analysis
    }

    /// PR pipeline for one exercise on one calendar day (day granularity matches
    /// the design's "a later workout on a different calendar day" verification rule).
    private static func processExerciseDay(sets: [SetSample], exerciseID: UUID, dayKey: Int,
                                           workoutID: UUID, tracker: inout PRTracker,
                                           into analysis: inout Analysis,
                                           pr: (provisionalAboveFraction: Double,
                                                verifyWithinFraction: Double,
                                                minPriorSessions: Int),
                                           e1rm: ProgressionConfig.E1RM) {
        guard !sets.isEmpty else { return }
        let records = sets.map {
            ($0, ProgressEngine.e1RMGrams(weightGrams: $0.weightGrams, reps: $0.reps,
                                          repCap: e1rm.repCap, divisor: e1rm.divisor))
        }
        var bestIndex = 0
        for (index, record) in records.enumerated() where record.1 > records[bestIndex].1 {
            bestIndex = index
        }
        let dayBest = records[bestIndex].1
        let bestSample = records[bestIndex].0
        let priorDays = tracker.sessionDayCount
        let baseIndex = analysis.effectiveSets.count

        let confirmsPending = tracker.hasPending
            && tracker.pendingDayKey != dayKey
            && Double(dayBest) >= Double(tracker.pendingGrams) * (1.0 - pr.verifyWithinFraction)

        if confirmsPending {
            for record in records {
                analysis.effectiveSets.append(EffectiveSetRecord(
                    sample: record.0, e1RMGrams: record.1, verifiedAt: record.0.completedAt))
            }
            let confirmDate = bestSample.completedAt
            for index in tracker.pendingIndices {
                analysis.effectiveSets[index].verifiedAt = confirmDate
            }
            let newBest = max(tracker.pendingGrams, dayBest)
            if newBest > tracker.verifiedBestGrams {
                if priorDays >= pr.minPriorSessions {
                    analysis.prEvents.append(PREvent(date: confirmDate, exerciseID: exerciseID,
                                                     muscle: bestSample.muscle,
                                                     workoutID: workoutID, e1RMGrams: newBest))
                }
                tracker.verifiedBestGrams = newBest
            }
            tracker.hasPending = false
            tracker.pendingIndices = []
        } else if tracker.verifiedBestGrams > 0,
                  Double(dayBest) > Double(tracker.verifiedBestGrams) * (1.0 + pr.provisionalAboveFraction) {
            // Unconfirmed jump: quarantine the readings above the verified best.
            // The most recent provisional candidate replaces any stale pending
            // claim, so a typo'd entry can never block future verification.
            var indices: [Int] = []
            for (offset, record) in records.enumerated() {
                let verified = record.1 <= tracker.verifiedBestGrams
                analysis.effectiveSets.append(EffectiveSetRecord(
                    sample: record.0, e1RMGrams: record.1,
                    verifiedAt: verified ? record.0.completedAt : nil))
                if !verified { indices.append(baseIndex + offset) }
            }
            tracker.hasPending = true
            tracker.pendingGrams = dayBest
            tracker.pendingDayKey = dayKey
            tracker.pendingIndices = indices
        } else {
            for record in records {
                analysis.effectiveSets.append(EffectiveSetRecord(
                    sample: record.0, e1RMGrams: record.1, verifiedAt: record.0.completedAt))
            }
            if tracker.verifiedBestGrams == 0 {
                tracker.verifiedBestGrams = dayBest  // bootstrap: first exposure sets the baseline
            } else if dayBest > tracker.verifiedBestGrams {
                tracker.verifiedBestGrams = dayBest
                if priorDays >= pr.minPriorSessions {
                    analysis.prEvents.append(PREvent(date: bestSample.completedAt,
                                                     exerciseID: exerciseID,
                                                     muscle: bestSample.muscle,
                                                     workoutID: workoutID, e1RMGrams: dayBest))
                }
            }
        }
        if tracker.lastDayKey != dayKey {
            tracker.sessionDayCount += 1
            tracker.lastDayKey = dayKey
        }
    }

    /// Reusable verified PR evidence for goals and other consumers. This deliberately
    /// routes through `analyze` so qualification, same-day caps, configurable e1RM,
    /// and provisional confirmation can never drift from Power Level.
    public static func verifiedPREvidence(setSamples: [SetSample],
                                          workoutSamples: [WorkoutSample],
                                          config: ProgressionConfig,
                                          calendar: Calendar,
                                          asOf: Date) -> [VerifiedPREvidence] {
        let input = ProgressionInput(
            sets: setSamples, workouts: workoutSamples, sleep: [], goals: [],
            previousPeakPL: 0, firstWorkoutDate: workoutSamples.map(\.startedAt).min())
        return verifiedPREvidence(
            analysis: analyze(input: input, config: config, calendar: calendar, asOf: asOf),
            asOf: asOf)
    }

    static func verifiedPREvidence(analysis: Analysis, asOf: Date) -> [VerifiedPREvidence] {
        let records = analysis.effectiveSets
            .compactMap { record -> VerifiedPREvidence? in
                guard let verifiedAt = record.verifiedAt, verifiedAt <= asOf else { return nil }
                return VerifiedPREvidence(
                    exerciseID: record.sample.exerciseID,
                    workoutID: record.sample.workoutID,
                    completedAt: record.sample.completedAt,
                    verifiedAt: verifiedAt,
                    e1RMGrams: record.e1RMGrams)
            }
        return records.sorted {
            if $0.completedAt != $1.completedAt { return $0.completedAt < $1.completedAt }
            if $0.workoutID != $1.workoutID {
                return $0.workoutID.uuidString < $1.workoutID.uuidString
            }
            return $0.exerciseID.uuidString < $1.exerciseID.uuidString
        }
    }

    // MARK: - Power Level

    struct PLBreakdown {
        let pl: Int
        let ssLb: Double
        let wvlLb: Double
        let cm: Double
        let streak: Int
        /// 0…1 opening-calibration factor already applied to `pl`. Surfaced so the
        /// PL breakdown can scale its rows identically and still sum to `pl`.
        var openingRamp: Double = 1
    }

    static func plBreakdown(at moment: Date, analysis: Analysis,
                            config: ProgressionConfig, calendar: Calendar) -> PLBreakdown {
        buildPLBreakdowns(at: [moment], analysis: analysis,
                          config: config, calendar: calendar).first
            ?? PLBreakdown(pl: 0, ssLb: 0, wvlLb: 0, cm: 1, streak: 0, openingRamp: 1)
    }

    /// Evaluate the complete trajectory in one sweep. Verified-set activation and
    /// rolling-window expiry are indexed once, replacing a full scan of every set and
    /// session for every historical PL point.
    static func buildPLBreakdowns(at moments: [Date], analysis: Analysis,
                                  config: ProgressionConfig,
                                  calendar: Calendar) -> [PLBreakdown] {
        guard !moments.isEmpty else { return [] }
        let plc = config.powerLevel

        struct TimelineRecord {
            let id: Int
            let completedAt: Date
            let activation: Date
            let strengthBucket: Int?
            let e1RMGrams: Int
            let volumeGrams: Double
        }
        let records: [TimelineRecord] = analysis.effectiveSets.enumerated().compactMap { index, record in
            guard let verifiedAt = record.verifiedAt else { return nil }
            let surge = record.sample.isRestedSurge ? plc.restedSurgeMultiplier : 1
            return TimelineRecord(
                id: index,
                completedAt: record.sample.completedAt,
                activation: max(record.sample.completedAt, verifiedAt),
                strengthBucket: strengthBucketIndex(for: record.sample.muscle),
                e1RMGrams: record.e1RMGrams,
                volumeGrams: Double(record.sample.weightGrams * record.sample.reps) * surge)
        }
        let byActivation = records.sorted {
            if $0.activation != $1.activation { return $0.activation < $1.activation }
            return $0.id < $1.id
        }
        let byCompletion = records.sorted {
            if $0.completedAt != $1.completedAt { return $0.completedAt < $1.completedAt }
            return $0.id < $1.id
        }
        let orderedMoments = moments.enumerated().sorted {
            if $0.element != $1.element { return $0.element < $1.element }
            return $0.offset < $1.offset
        }

        var strengthCounts = Array(repeating: [Int: Int](), count: strengthBuckets.count)
        var strengthMaximums = Array(repeating: 0, count: strengthBuckets.count)
        var strengthActive: Set<Int> = []
        var volumeActive: Set<Int> = []
        var runningVolume = 0.0
        var activationIndex = 0
        var strengthCompletionIndex = 0
        var volumeCompletionIndex = 0

        let qualifyingSessions = analysis.sessions.filter(\.isFirstQualifyingOfDay).sorted {
            SampleExtractor.workoutSampleComesBefore($0.workout, $1.workout)
        }
        var sessionIndex = 0
        var daysPerWeek: [Int: Set<Int>] = [:]
        /// Distinct qualifying DAYS seen so far — drives the opening ramp. Accumulated
        /// alongside `daysPerWeek` (moments are processed in order and `sessionIndex`
        /// only advances), so it costs nothing extra per moment.
        var qualifyingDayKeys: Set<Int> = []

        func streak(at moment: Date) -> Int {
            let threshold = max(1, plc.streakMinDaysPerWeek)
            func qualifies(_ ordinal: Int) -> Bool {
                (daysPerWeek[ordinal]?.count ?? 0) >= threshold
            }
            func previousWeekDate(_ date: Date) -> Date {
                let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date
                return start.addingTimeInterval(-1)
            }
            var value = 0
            var cursor = previousWeekDate(moment)
            while qualifies(weekOrdinal(cursor, calendar: calendar)) {
                value += 1
                cursor = previousWeekDate(cursor)
            }
            if qualifies(weekOrdinal(moment, calendar: calendar)) { value += 1 }
            return value
        }

        var output = Array<PLBreakdown?>(repeating: nil, count: moments.count)
        for indexedMoment in orderedMoments {
            let moment = indexedMoment.element
            let ssStart = calendar.date(byAdding: .day, value: -plc.strengthWindowDays,
                                        to: moment) ?? moment
            let volumeStart = calendar.date(byAdding: .day, value: -plc.volumeWindowDays,
                                            to: moment) ?? moment

            while activationIndex < byActivation.count,
                  byActivation[activationIndex].activation <= moment {
                let record = byActivation[activationIndex]
                if record.completedAt > ssStart, let bucket = record.strengthBucket {
                    strengthActive.insert(record.id)
                    strengthCounts[bucket][record.e1RMGrams, default: 0] += 1
                    strengthMaximums[bucket] = max(strengthMaximums[bucket], record.e1RMGrams)
                }
                if record.completedAt > volumeStart {
                    volumeActive.insert(record.id)
                    runningVolume += record.volumeGrams
                }
                activationIndex += 1
            }

            while strengthCompletionIndex < byCompletion.count,
                  byCompletion[strengthCompletionIndex].completedAt <= ssStart {
                let record = byCompletion[strengthCompletionIndex]
                if strengthActive.remove(record.id) != nil,
                   let bucket = record.strengthBucket,
                   let count = strengthCounts[bucket][record.e1RMGrams] {
                    if count <= 1 { strengthCounts[bucket].removeValue(forKey: record.e1RMGrams) }
                    else { strengthCounts[bucket][record.e1RMGrams] = count - 1 }
                    if strengthMaximums[bucket] == record.e1RMGrams,
                       strengthCounts[bucket][record.e1RMGrams] == nil {
                        strengthMaximums[bucket] = strengthCounts[bucket].keys.max() ?? 0
                    }
                }
                strengthCompletionIndex += 1
            }
            while volumeCompletionIndex < byCompletion.count,
                  byCompletion[volumeCompletionIndex].completedAt <= volumeStart {
                let record = byCompletion[volumeCompletionIndex]
                if volumeActive.remove(record.id) != nil { runningVolume -= record.volumeGrams }
                volumeCompletionIndex += 1
            }

            while sessionIndex < qualifyingSessions.count,
                  qualifyingSessions[sessionIndex].workout.startedAt <= moment {
                let session = qualifyingSessions[sessionIndex]
                let ordinal = weekOrdinal(session.workout.startedAt, calendar: calendar)
                let dayKey = calendar.dateKey(for: session.workout.startedAt)
                daysPerWeek[ordinal, default: []].insert(dayKey)
                qualifyingDayKeys.insert(dayKey)
                sessionIndex += 1
            }

            let ssLb = strengthMaximums.reduce(0.0) {
                $0 + Units.pounds(fromGrams: $1)
            }
            let windowWeeks = Double(plc.volumeWindowDays) / 7
            let wvlLb = windowWeeks > 0
                ? Units.pounds(fromGrams: Int(max(0, runningVolume).rounded())) / windowWeeks
                : 0
            let streakValue = streak(at: moment)
            let cm = 1 + plc.consistencyPerWeek
                * Double(min(streakValue, plc.consistencyMaxWeeks))
            // Opening ramp: the scouter "calibrates" over the lifter's first N qualifying
            // days instead of firing the full formula on session one. Without it, day-one
            // PL is really a readout of how many strength buckets that ONE session touched
            // — the same lifter opened ~1,750 after a legs day and ~3,600 after an upper
            // day, and three of five named forms were consumed in the first four days.
            let ramp = plc.openingRampDays > 0
                ? min(1.0, Double(qualifyingDayKeys.count) / Double(plc.openingRampDays))
                : 1.0
            let raw = (plc.strengthWeight * ssLb
                       + plc.volumeWeight * wvlLb.squareRoot()) * cm * ramp
            let pl = sessionIndex == 0 ? 0 : Int(raw.rounded())
            output[indexedMoment.offset] = PLBreakdown(
                pl: pl, ssLb: ssLb, wvlLb: wvlLb, cm: cm, streak: streakValue,
                openingRamp: ramp)
        }

        return output.map { $0 ?? PLBreakdown(pl: 0, ssLb: 0, wvlLb: 0, cm: 1, streak: 0, openingRamp: 1) }
    }

    // MARK: - Shared date helpers

    static func daysBetween(_ from: Date, _ to: Date, calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: from),
                                to: calendar.startOfDay(for: to)).day ?? 0
    }

    static func weekOrdinal(_ date: Date, calendar: Calendar) -> Int {
        ProgressEngine.bucketKey(for: date, period: .week, calendar: calendar).ordinal
    }

    static func dateFromKey(_ dateKey: Int, calendar: Calendar) -> Date? {
        var components = DateComponents()
        components.year = dateKey / 10_000
        components.month = (dateKey / 100) % 100
        components.day = dateKey % 100
        components.hour = 12
        return calendar.date(from: components)
    }

    /// Week-start dates from the week containing `from` up to the week containing
    /// `boundary` — exclusive of that final week unless `includeFinal`.
    static func weekStarts(from: Date, upToWeekContaining boundary: Date,
                           calendar: Calendar, includeFinal: Bool) -> [Date] {
        guard let firstStart = calendar.dateInterval(of: .weekOfYear, for: from)?.start,
              let boundaryStart = calendar.dateInterval(of: .weekOfYear, for: boundary)?.start,
              firstStart <= boundaryStart else { return [] }
        var starts: [Date] = []
        var cursor = firstStart
        while cursor < boundaryStart {
            starts.append(cursor)
            guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: cursor) else { break }
            cursor = next
        }
        if includeFinal { starts.append(boundaryStart) }
        return starts
    }

    static func qualifyingDaysPerWeek(qualifying: [Session], calendar: Calendar) -> [Int: Set<Int>] {
        var perWeek: [Int: Set<Int>] = [:]
        for session in qualifying {
            perWeek[weekOrdinal(session.workout.startedAt, calendar: calendar), default: []]
                .insert(session.dayKey)
        }
        return perWeek
    }

    static func distinctQualifyingDayStarts(qualifying: [Session]) -> [Date] {
        var seen: Set<Int> = []
        var days: [Date] = []
        for session in qualifying where !seen.contains(session.dayKey) {
            seen.insert(session.dayKey)
            days.append(session.dayStart)
        }
        return days
    }

    // MARK: - Rival (Vexeth) — pace-aware, absence-frozen, surge state machine
    //
    // The engine owns the PURE math; the STORE owns the persisted per-cycle state
    // (form, formStartPL, formStartDate) in UserDefaults and drives these helpers, so
    // the engine stays a pure function of history. "He never trains, he responds":
    //   • his growth is capped near the user's OWN pace, so the gap can never diverge
    //     (winnable) and an absence — a zero-session week — freezes him entirely;
    //   • each form is a real climb: out-climbing one makes him SURGE ahead (base jumps
    //     to ~1.06× the user) and reveal the next, so the Singularity is revealed AND
    //     beaten as three separate fights, never in a single tick.

    /// Vexeth's effective PL: his form's base plus growth accrued over `weeks` of
    /// active training (see `rivalEffectiveWeeks`). Floored so his number only creeps up.
    public static func rivalEffectivePL(base: Int, weeklyGrowth: Int, weeks: Double) -> Int {
        base + Int((Double(weeklyGrowth) * max(0, weeks)).rounded(.down))
    }

    /// Active training weeks between `clockStart` and `asOf`, ABSENCE-FROZEN: only ISO
    /// weeks containing >= 1 qualifying session accrue growth, so a shield week or an
    /// illness (zero sessions) never advances Vexeth — "absence met with patience". With
    /// `proRateCurrentWeek` the in-progress week pro-rates by elapsed days (daily creep),
    /// but only once that week itself has a session (an absent current week stays frozen).
    public static func rivalEffectiveWeeks(qualifyingDayStarts dayStarts: [Date],
                                           clockStart: Date, asOf: Date,
                                           calendar: Calendar,
                                           proRateCurrentWeek: Bool) -> Double {
        guard asOf >= clockStart,
              let currentWeekStart = calendar.dateInterval(of: .weekOfYear, for: asOf)?.start
        else { return 0 }
        let clockDayStart = calendar.startOfDay(for: clockStart)
        let relevant = dayStarts.filter { $0 >= clockDayStart && $0 <= asOf }
        var weeks = 0.0
        // Whole weeks strictly before the current week; a week with no session is skipped.
        for weekStart in weekStarts(from: clockStart, upToWeekContaining: asOf,
                                    calendar: calendar, includeFinal: false) {
            guard let weekEnd = calendar.date(byAdding: .weekOfYear, value: 1, to: weekStart)
            else { continue }
            if relevant.contains(where: { $0 >= weekStart && $0 < weekEnd }) { weeks += 1 }
        }
        if proRateCurrentWeek, relevant.contains(where: { $0 >= currentWeekStart }) {
            let elapsed = daysBetween(currentWeekStart, asOf, calendar: calendar)
            weeks += Double(min(max(elapsed, 0), 7)) / 7.0
        }
        return weeks
    }

    /// The user's trailing mean weekly ΔPL from the trajectory — the pace Vexeth's growth
    /// is measured against. Skips the opening week (which measures up from 0) and the
    /// in-progress week (still partial). `hasTrend` stays false until a completed,
    /// non-opening week exists; before that Vexeth runs his scripted opening menace.
    public static func rivalTrailingWeeklyPace(history: [PLPoint], calendar: Calendar,
                                               asOf: Date,
                                               window: Int = 5) -> (pace: Int, hasTrend: Bool) {
        let changes = PowerLevelBreakdown.weeklyChanges(history: history, calendar: calendar,
                                                        weeks: Int.max)
        guard changes.count >= 2 else { return (0, false) }
        var completed = changes
        if let currentWeekStart = calendar.dateInterval(of: .weekOfYear, for: asOf)?.start,
           completed.last?.weekStart == currentWeekStart {
            completed.removeLast()
        }
        completed = Array(completed.dropFirst())   // drop the opening (from-zero) week
        guard !completed.isEmpty else { return (0, false) }
        let recent = completed.suffix(max(1, window))
        let mean = recent.map(\.deltaPL).reduce(0, +) / recent.count
        return (max(0, mean), true)
    }

    /// Gap-aware pace from the compact persisted weekly-close dictionary. Missing
    /// keys are real flat weeks, not adjacent samples; converting through
    /// `weeklyChanges` carries the prior close across them before deltas are averaged.
    public static func rivalTrailingWeeklyPace(weeklyPLCloses: [String: Int],
                                               calendar: Calendar, asOf: Date,
                                               window: Int = 5) -> (pace: Int, hasTrend: Bool) {
        let points = weeklyPLCloses.compactMap { key, value -> PLPoint? in
            guard let weekStart = calendar.dateFromISOWeekKey(key) else { return nil }
            return PLPoint(date: weekStart, pl: value, strengthScore: 0,
                           weeklyVolumeLb: 0, consistencyMultiplier: 1)
        }.sorted {
            if $0.date != $1.date { return $0.date < $1.date }
            return $0.pl < $1.pl
        }
        return rivalTrailingWeeklyPace(history: points, calendar: calendar,
                                       asOf: asOf, window: window)
    }

    /// Winnable-by-construction weekly growth. Capped strictly below the user's own
    /// trailing pace (so a consistently-improving trainer always closes the gap — it can
    /// never diverge), never above the configured script, and floored so Vexeth still
    /// creeps while the user climbs. A flat user (pace 0, but with a trend) freezes him —
    /// nothing to respond to. With no trend yet (brand-new user) he opens at the script.
    public static func rivalAdaptiveGrowth(configGrowth: Int, trailingWeeklyPace pace: Int,
                                           floor: Int, hasTrend: Bool,
                                           paceFactor: Double = 0.9) -> Int {
        guard hasTrend else { return configGrowth }
        // Aim below the user's pace by the configured factor, but never above the script.
        let factor = min(0.99, max(0, paceFactor))
        let target = min(configGrowth, Int((Double(pace) * factor).rounded()))
        let floored = max(floor, target)
        // Hard ceiling at pace − 1 guarantees the gap shrinks for any moving user.
        return max(0, min(floored, pace - 1))
    }

    /// The result of one tick of the form state machine (`rivalFormStep`).
    public struct RivalFormStep: Sendable, Equatable {
        /// The form after this tick (1...maxForms).
        public let form: Int
        /// Vexeth's base PL after this tick — a fresh surge base when he advanced,
        /// otherwise the base he came in with.
        public let formBasePL: Int
        /// 2 or 3 when a NEW form was revealed this tick (drives the reveal banner);
        /// nil otherwise. The store mirrors this into `pendingRivalFormReveal`.
        public let revealed: Int?
        /// True when the user out-climbed the FINAL (already-surged) form — a rebirth is
        /// due. The store resets the cycle; nothing here ever reveals a 4th form.
        public let rebirth: Bool

        public init(form: Int, formBasePL: Int, revealed: Int?, rebirth: Bool) {
            self.form = form
            self.formBasePL = formBasePL
            self.revealed = revealed
            self.rebirth = rebirth
        }
    }

    /// One tick of Vexeth's form state machine. If the user has NOT out-climbed his
    /// current effective PL, nothing changes. If they have and a form remains, he SURGES:
    /// his base jumps to `surgeFactor`× the user's PL — retaking the lead, so the newly
    /// revealed form is a real climb and can never be beaten the instant it appears — and
    /// the next form is revealed. Out-climbing the final form returns `rebirth`. Pure: the
    /// store persists `form`/`formBasePL`; tests drive it directly.
    public static func rivalFormStep(currentForm: Int, currentBasePL: Int,
                                     effectivePL: Int, userPL: Int,
                                     surgeFactor: Double, maxForms: Int = 3) -> RivalFormStep {
        guard userPL > effectivePL else {
            return RivalFormStep(form: currentForm, formBasePL: currentBasePL,
                                 revealed: nil, rebirth: false)
        }
        if currentForm < maxForms {
            let next = currentForm + 1
            let surgeBase = Int((Double(userPL) * surgeFactor).rounded(.up))
            return RivalFormStep(form: next, formBasePL: surgeBase, revealed: next, rebirth: false)
        }
        return RivalFormStep(form: currentForm, formBasePL: currentBasePL,
                             revealed: nil, rebirth: true)
    }
}

// MARK: - Badge evaluation (all 31, keyed exactly as progression_config.json)

private struct BadgeEvaluator {
    let analysis: ProgressionEngine.Analysis
    let qualifying: [ProgressionEngine.Session]
    let plEvals: [(date: Date, pl: Int)]
    let plBreakdowns: [(date: Date, b: ProgressionEngine.PLBreakdown)]
    let netPositive: [UUID: Bool]
    let input: ProgressionInput
    let config: ProgressionConfig
    let calendar: Calendar
    let asOf: Date

    // Precomputed context.
    let completedGoals: [GoalSample]
    let sleepByDateKey: [Int: SleepSample]
    let qualDaysPerWeek: [Int: Set<Int>]
    let qualPerWeek: [Int: [ProgressionEngine.Session]]
    let trainedDayStarts: [Date]
    let hardSets: [SetSample]

    init(analysis: ProgressionEngine.Analysis, qualifying: [ProgressionEngine.Session],
         plEvals: [(date: Date, pl: Int)],
         plBreakdowns: [(date: Date, b: ProgressionEngine.PLBreakdown)],
         netPositive: [UUID: Bool],
         input: ProgressionInput, config: ProgressionConfig, calendar: Calendar, asOf: Date) {
        self.analysis = analysis
        self.qualifying = qualifying
        self.plEvals = plEvals
        self.plBreakdowns = plBreakdowns
        self.netPositive = netPositive
        self.input = input
        self.config = config
        self.calendar = calendar
        self.asOf = asOf
        self.completedGoals = input.goals
            .filter { $0.completedAt != nil && ($0.completedAt ?? asOf) <= asOf }
            .sorted {
                let lhs = $0.completedAt ?? asOf
                let rhs = $1.completedAt ?? asOf
                if lhs != rhs { return lhs < rhs }
                return $0.id.uuidString < $1.id.uuidString
            }
        var sleepMap: [Int: SleepSample] = [:]
        let asOfKey = calendar.dateKey(for: asOf)
        for night in input.sleep where night.dateKey <= asOfKey {
            sleepMap[night.dateKey] = night
        }
        self.sleepByDateKey = sleepMap
        self.qualDaysPerWeek = ProgressionEngine.qualifyingDaysPerWeek(qualifying: qualifying,
                                                                       calendar: calendar)
        var perWeek: [Int: [ProgressionEngine.Session]] = [:]
        for session in analysis.sessions {
            perWeek[ProgressionEngine.weekOrdinal(session.workout.startedAt, calendar: calendar),
                    default: []].append(session)
        }
        self.qualPerWeek = perWeek
        self.trainedDayStarts = ProgressionEngine.distinctQualifyingDayStarts(qualifying: qualifying)
        self.hardSets = input.sets
            .filter { !$0.isWarmup && $0.completedAt <= asOf }
            .sorted(by: SampleExtractor.setSampleComesBefore)
    }

    func grant(for def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        switch def.key {
        case "new_ceiling", "limit_break", "walking_legend":
            return prCountGrant(def)
        case "triple_threat":
            return tripleThreat(def)
        case "perfect_form":
            return perfectForm(def)
        case "scanner_breaker":
            return scannerBreaker(def)
        case "power_to_weight":
            return powerToWeight(def)
        case "heavy_day":
            return heavyDay(def)
        case "peak_week":
            return peakWeek(def)
        case "atlas_month":
            return atlasMonth(def)
        case "ignition":
            return nthQualifyingWorkout(def, threshold: def.params["threshold"] ?? 1) { _ in true }
        case "steady_flame":
            return onPlanRun(def)
        case "chamber_resident":
            return chamberResident(def)
        case "unbroken_year":
            return eternalFlame(def)
        case "goal_getter":
            return nthCompletedGoal(def, threshold: def.params["threshold"] ?? 1) { _ in true }
        case "marksman":
            return nthCompletedGoal(def, threshold: def.params["threshold"] ?? 1) { $0.kind == .prTarget }
        case "serial_achiever":
            return nthCompletedGoal(def, threshold: def.params["threshold"] ?? 10) { _ in true }
        case "called_shot":
            return calledShot(def)
        case "by_the_book":
            return nthQualifyingWorkout(def, threshold: def.params["threshold"] ?? 12) {
                $0.workout.routineID != nil
            }
        case "planners_pride":
            return plannersPride(def)
        case "lab_partner":
            return labPartner(def)
        case "well_rested":
            return wellRested(def)
        case "recovery_protocol":
            return recoveryProtocol(def)
        case "surge_rider":
            return surgeRider(def)
        case "deload_discipline":
            return deloadDiscipline(def)
        case "rested_edge":
            return restedEdge(def)
        case "explorer":
            return explorer(def)
        case "full_arsenal":
            return fullArsenal(def)
        case "bottomless":
            return bottomless(def)
        case "momentum":
            return momentum(def)
        case "dawn_patrol":
            return nthQualifyingWorkout(def, threshold: def.params["threshold"] ?? 10) {
                calendar.component(.hour, from: $0.workout.startedAt) < (def.params["beforeHour"] ?? 7)
            }
        case "midnight_oil":
            return nthQualifyingWorkout(def, threshold: def.params["threshold"] ?? 10) {
                calendar.component(.hour, from: $0.workout.startedAt) >= (def.params["afterHour"] ?? 21)
            }
        case "bounce_back":
            return bounceBack(def)
        case "second_wind":
            return rebound(def, dropPercent: def.params["dropPercent"] ?? 5)
        case "phoenix":
            return rebound(def, dropPercent: def.params["dropPercent"] ?? 10)
        case "in_the_zone":
            return inTheZone(def)
        case "rival_slayer":
            return rivalSlayer(def)
        case "singularity_witness":
            return singularityWitness(def)
        default:
            return nil
        }
    }

    /// Honest, cheap progress only. Binary feats deliberately return nil rather
    /// than inventing a percentage. Every value is cached onto the snapshot by the
    /// engine, so the trophy grid never scans history while rendering.
    func progress(for def: ProgressionConfig.BadgeDef) -> BadgeProgress? {
        func ratio(_ value: Double, _ target: Double) -> BadgeProgress {
            BadgeProgress(fraction: target > 0 ? value / target : 0)
        }
        switch def.key {
        case "new_ceiling":
            return ratio(Double(analysis.prEvents.count), 1)
        case "limit_break":
            return ratio(Double(analysis.prEvents.count), Double(def.params["threshold"] ?? 10))
        case "triple_threat":
            let best = Dictionary(grouping: analysis.prEvents) {
                ProgressionEngine.weekOrdinal($0.date, calendar: calendar)
            }.values.map { Set($0.map(\.muscle)).count }.max() ?? 0
            return ratio(Double(best), Double(def.params["threshold"] ?? 3))
        case "scanner_breaker":
            // The grant is strictly greater than 9,000; keep the sealed ring shy of
            // complete at exactly 9,000 rather than visually claiming it is earned.
            let threshold = def.params["threshold"] ?? 9_000
            let power = Double(plEvals.map(\.pl).max() ?? 0) / Double(threshold + 1)
            let history = Double(loggedWeekCount(upTo: asOf)) / Double(def.params["historyWeeks"] ?? 8)
            return BadgeProgress(fraction: min(power, history))
        case "power_to_weight":
            let gate = Double(loggedWeekCount(upTo: asOf)) / Double(def.params["historyWeeks"] ?? 8)
            return BadgeProgress(fraction: min(bestPowerToWeightRatio() / targetPowerToWeight(def), gate))
        case "rival_slayer":
            let form = Double(input.highestSeenRivalForm) / Double(def.params["form"] ?? 3)
            let power = Double(plEvals.map(\.pl).max() ?? 0) / Double(def.params["plFloor"] ?? 6_000)
            let history = Double(loggedWeekCount(upTo: asOf)) / Double(def.params["historyWeeks"] ?? 8)
            return BadgeProgress(fraction: min(form, power, history))
        case "singularity_witness":
            let cycles = Double(input.rivalCyclesCompleted) / Double(def.params["cycles"] ?? 1)
            let power = Double(plEvals.map(\.pl).max() ?? 0) / Double(def.params["plFloor"] ?? 9_000)
            let history = Double(loggedWeekCount(upTo: asOf)) / Double(def.params["historyWeeks"] ?? 8)
            return BadgeProgress(fraction: min(cycles, power, history))
        case "peak_week":
            return BadgeProgress(fraction: peakWeekProgress(def))
        case "atlas_month":
            return BadgeProgress(fraction: atlasMonthProgress(def))
        case "ignition":
            return ratio(Double(qualifying.count), 1)
        case "steady_flame":
            return ratio(Double(currentOnPlanRun()), Double(def.params["weeks"] ?? 4))
        case "unbroken_year":
            return ratio(Double(shieldedStreak(asOf: asOf).weeks), Double(def.params["weeks"] ?? 26))
        case "goal_getter":
            return ratio(Double(completedGoals.count), 1)
        case "marksman":
            return ratio(Double(completedGoals.filter { $0.kind == .prTarget }.count), 1)
        case "serial_achiever":
            return ratio(Double(completedGoals.count), Double(def.params["threshold"] ?? 10))
        case "called_shot":
            let state = calledShotState(upTo: asOf)
            let count = Double(state.goals) / Double(def.params["threshold"] ?? 5)
            let buckets = Double(state.buckets) / Double(def.params["buckets"] ?? 3)
            return BadgeProgress(fraction: min(count, buckets))
        case "surge_rider":
            let count = qualifying.filter(\.workout.isRestedSurge).count
            return ratio(Double(count), Double(def.params["threshold"] ?? 5))
        case "rested_edge":
            // Mirrors the grant: full coverage AND `restedGroups` of them rested.
            let interval = lifetimeInterval(endingAt: asOf)
            let required = requiredGroups(in: interval)
            guard !required.isEmpty else { return BadgeProgress(fraction: 0) }
            let allCovered = Set(analysis.prEvents.lazy.filter { $0.date <= asOf }.map(\.muscle))
                .intersection(required)
            let restedCovered = restedPRMuscles(upTo: asOf).intersection(required)
            let restedNeeded = min(def.params["restedGroups"] ?? 6, required.count)
            let coverage = Double(allCovered.count) / Double(required.count)
            let rested = restedNeeded == 0 ? 1
                : Double(min(restedCovered.count, restedNeeded)) / Double(restedNeeded)
            return BadgeProgress(fraction: min(coverage, rested),
                                 earnedLabel: "\(required.count) groups")
        case "explorer":
            let count = Set(analysis.effectiveSets.map(\.sample.exerciseID)).count
            return ratio(Double(count), Double(def.params["threshold"] ?? 20))
        case "full_arsenal":
            let state = currentCoverage(windowDays: def.params["windowDays"] ?? 7)
            return BadgeProgress(fraction: state.required.isEmpty ? 0
                                 : Double(state.covered.count) / Double(state.required.count),
                                 earnedLabel: "\(state.required.count) groups")
        case "bottomless":
            // Mirrors the grant: N exercises with PRs, spread over `groups` of them.
            let state = bottomlessState(upTo: asOf)
            let exercises = Double(state.exercises) / Double(def.params["threshold"] ?? 20)
            let needed = min(def.params["groups"] ?? 6, state.required.count)
            let hit = state.covered.intersection(state.required).count
            let coverage = needed == 0 ? 1 : Double(min(hit, needed)) / Double(needed)
            return BadgeProgress(fraction: min(exercises, coverage),
                                 earnedLabel: "\(state.exercises) lifts")
        case "momentum":
            return ratio(Double(bestMomentumRun()), Double(def.params["threshold"] ?? 5))
        case "second_wind", "phoenix":
            let rebound = reboundProgress(dropPercent: def.params["dropPercent"]
                                          ?? (def.key == "phoenix" ? 10 : 5))
            let history = Double(loggedWeekCount(upTo: asOf))
                / Double(def.params["historyWeeks"] ?? (def.key == "phoenix" ? 12 : 8))
            return BadgeProgress(fraction: min(rebound, history))
        // Perfect Form, Heavy Day, In the Zone, Chamber Resident, Recovery
        // Protocol, Deload Discipline and Bounce Back are binary feats.
        default:
            return nil
        }
    }

    // MARK: Shared badge-history helpers

    private func loggedWeekCount(upTo date: Date) -> Int {
        Set(qualifying.lazy.filter { $0.endedAt <= date }.map {
            ProgressionEngine.weekOrdinal($0.workout.startedAt, calendar: calendar)
        }).count
    }

    private func meetsHistoryGate(_ def: ProgressionConfig.BadgeDef, at date: Date) -> Bool {
        loggedWeekCount(upTo: date) >= (def.params["historyWeeks"] ?? 0)
    }

    private func lifetimeInterval(endingAt end: Date) -> DateInterval {
        let start = hardSets.first?.completedAt ?? end
        return DateInterval(start: min(start, end), end: end.addingTimeInterval(0.001))
    }

    /// A removed group still counts until it has stayed removed for four weeks, and
    /// always counts when primary work for it exists inside the candidate window.
    private func requiredGroups(in interval: DateInterval,
                                coveredPrimaryMuscles: Set<Muscle>? = nil) -> Set<Muscle> {
        var required = input.trackedMuscleGroups.intersection(Muscle.volumeGroups)
        for muscle in Muscle.volumeGroups where !required.contains(muscle) {
            let primaryWorkExists = coveredPrimaryMuscles?.contains(muscle) ?? hardSets.contains {
                $0.muscle == muscle && $0.completedAt >= interval.start && $0.completedAt < interval.end
            }
            let stable = input.muscleUntrackedSince[muscle].map {
                ProgressionEngine.daysBetween($0, interval.end, calendar: calendar) >= 28
            } ?? false
            if !stable || primaryWorkExists { required.insert(muscle) }
        }
        return required
    }

    private func primaryMuscles(in interval: DateInterval) -> Set<Muscle> {
        Set(hardSets.lazy.filter {
            $0.completedAt >= interval.start && $0.completedAt < interval.end
        }.map(\.muscle)).intersection(Muscle.volumeGroups)
    }

    private func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return 0 }
        let mid = sorted.count / 2
        return sorted.count.isMultiple(of: 2)
            ? (sorted[mid - 1] + sorted[mid]) / 2
            : sorted[mid]
    }

    private func verifiedTonnageGrams(in interval: DateInterval) -> Int {
        analysis.effectiveSets.reduce(into: 0) { total, record in
            guard record.sample.completedAt >= interval.start,
                  record.sample.completedAt < interval.end,
                  let verifiedAt = record.verifiedAt, verifiedAt < interval.end else { return }
            total += record.sample.weightGrams * record.sample.reps
        }
    }

    private func weekInterval(containing date: Date) -> DateInterval? {
        calendar.dateInterval(of: .weekOfYear, for: date)
    }

    // MARK: Kael/Vego — PRs & power

    private func prCountGrant(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let threshold = def.params["threshold"] ?? 1
        guard threshold >= 1, analysis.prEvents.count >= threshold else { return nil }
        let event = analysis.prEvents[threshold - 1]
        return BadgeGrant(key: def.key, earnedAt: event.date, valueSnapshot: threshold,
                          workoutID: event.workoutID, exerciseID: event.exerciseID)
    }

    private func tripleThreat(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let needed = def.params["threshold"] ?? 3
        var musclesPerWeek: [Int: Set<Muscle>] = [:]
        for event in analysis.prEvents {
            let ordinal = ProgressionEngine.weekOrdinal(event.date, calendar: calendar)
            musclesPerWeek[ordinal, default: []].insert(event.muscle)
            if musclesPerWeek[ordinal, default: []].count >= needed {
                return BadgeGrant(key: def.key, earnedAt: event.date, valueSnapshot: needed,
                                  workoutID: event.workoutID, exerciseID: event.exerciseID)
            }
        }
        return nil
    }

    private func perfectForm(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let minExercises = def.params["threshold"] ?? 4
        for session in qualifying where session.effectiveExerciseIDs.count >= minExercises {
            let allPositive = session.effectiveExerciseIDs.allSatisfy { exerciseID in
                let exerciseSets = analysis.workingSets.filter { $0.exerciseID == exerciseID }
                return ProgressEngine.workoutNet(samples: exerciseSets,
                                                 workoutID: session.workout.id).volumeGrams > 0
            }
            if allPositive {
                return BadgeGrant(key: def.key, earnedAt: session.endedAt,
                                  valueSnapshot: session.effectiveExerciseIDs.count,
                                  workoutID: session.workout.id, exerciseID: nil)
            }
        }
        return nil
    }

    private func scannerBreaker(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let threshold = def.params["threshold"] ?? 9000
        for eval in plEvals where eval.pl > threshold && meetsHistoryGate(def, at: eval.date) {
            return BadgeGrant(key: def.key, earnedAt: eval.date, valueSnapshot: eval.pl,
                              workoutID: nil, exerciseID: nil)
        }
        return nil
    }

    private func targetPowerToWeight(_ def: ProgressionConfig.BadgeDef) -> Double {
        Double(def.params["ratioTenths"] ?? 70) / 10
    }

    private func bodyweight(at date: Date) -> Int? {
        input.workouts
            .filter { $0.startedAt <= date && $0.bodyweightGrams != nil }
            .max { $0.startedAt < $1.startedAt }?.bodyweightGrams
    }

    private func bestPowerToWeightRatio() -> Double {
        plBreakdowns.reduce(into: 0.0) { best, eval in
            guard let grams = bodyweight(at: eval.date), grams > 0 else { return }
            let bodyweightLb = Units.pounds(fromGrams: grams)
            guard bodyweightLb > 0 else { return }
            best = max(best, eval.b.ssLb / bodyweightLb)
        }
    }

    private func powerToWeight(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let target = targetPowerToWeight(def)
        for eval in plBreakdowns {
            guard meetsHistoryGate(def, at: eval.date),
                  let grams = bodyweight(at: eval.date), grams > 0 else { continue }
            let ratio = eval.b.ssLb / Units.pounds(fromGrams: grams)
            if ratio >= target {
                return BadgeGrant(key: def.key, earnedAt: eval.date,
                                  valueSnapshot: Int((ratio * 10).rounded()),
                                  workoutID: nil, exerciseID: nil)
            }
        }
        return nil
    }

    // MARK: Barok — volume

    /// A true session record after ten earlier qualifying sessions. Candidate
    /// tonnage preserves the normal rep/load/set caps while allowing every real
    /// session to compete, including a second workout on the same calendar day.
    private func heavyDay(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let priorNeeded = def.params["priorSessions"] ?? 10
        var priorBest = 0
        for (index, session) in analysis.sessions.enumerated() {
            let tonnage = session.candidateTonnageGrams
            if index >= priorNeeded, tonnage > priorBest {
                return BadgeGrant(key: def.key, earnedAt: session.endedAt,
                                  valueSnapshot: Int(Units.pounds(fromGrams: tonnage).rounded()),
                                  workoutID: session.workout.id, exerciseID: nil)
            }
            priorBest = max(priorBest, tonnage)
        }
        return nil
    }

    private struct WeekVolume {
        let interval: DateInterval
        let tonnage: Double
        let lastDate: Date
        let workoutID: UUID?
    }

    private func weekVolumes(upTo date: Date) -> [WeekVolume] {
        guard let first = qualifying.first(where: { $0.endedAt <= date }) else { return [] }
        // Relative weekly badges use actual trailing CALENDAR weeks. Empty weeks are
        // zeroes, not missing rows: this keeps "three straight weeks" consecutive and
        // makes a full no-training deload visible. Logged-week history gates remain a
        // separate count via `loggedWeekCount`.
        let starts = ProgressionEngine.weekStarts(
            from: first.workout.startedAt, upToWeekContaining: date,
            calendar: calendar, includeFinal: true)
        return starts.compactMap { start -> WeekVolume? in
            guard let end = calendar.date(byAdding: .weekOfYear, value: 1, to: start) else {
                return nil
            }
            let interval = DateInterval(start: start, end: end)
            let sessions = qualifying.filter {
                $0.endedAt <= date
                    && $0.workout.startedAt >= interval.start
                    && $0.workout.startedAt < interval.end
            }
            let last = sessions.max { $0.endedAt < $1.endedAt }
            return WeekVolume(interval: interval,
                              tonnage: Double(verifiedTonnageGrams(in: interval)),
                              lastDate: last?.endedAt ?? min(interval.end, date),
                              workoutID: last?.workout.id)
        }
    }

    private func peakWeek(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let weeks = weekVolumes(upTo: asOf)
        let factor = Double(def.params["multiplePercent"] ?? 125) / 100
        let medianWeeks = def.params["medianWeeks"] ?? 12
        for index in weeks.indices {
            guard meetsHistoryGate(def, at: weeks[index].lastDate) else { continue }
            let prior = weeks[max(0, index - medianWeeks)..<index].map(\.tonnage)
            let baseline = median(prior)
            guard baseline > 0, weeks[index].tonnage >= factor * baseline else { continue }
            return BadgeGrant(key: def.key, earnedAt: weeks[index].lastDate,
                              valueSnapshot: Int((weeks[index].tonnage / baseline * 100).rounded()),
                              workoutID: weeks[index].workoutID, exerciseID: nil)
        }
        return nil
    }

    private func peakWeekProgress(_ def: ProgressionConfig.BadgeDef) -> Double {
        let weeks = weekVolumes(upTo: asOf)
        guard let current = weeks.last else { return 0 }
        let medianWeeks = def.params["medianWeeks"] ?? 12
        let prior = weeks.dropLast().suffix(medianWeeks).map(\.tonnage)
        let baseline = median(prior)
        guard baseline > 0 else { return 0 }
        let performance = current.tonnage / (baseline * Double(def.params["multiplePercent"] ?? 125) / 100)
        let history = Double(loggedWeekCount(upTo: current.lastDate))
            / Double(def.params["historyWeeks"] ?? 8)
        return min(performance, history)
    }

    private func atlasWindow(endingAt end: Date, days: Int) -> DateInterval {
        let start = calendar.date(byAdding: .day, value: -days, to: end) ?? end
        return DateInterval(start: start, end: end.addingTimeInterval(0.001))
    }

    private func atlasCeilingsHold(in interval: DateInterval) -> Bool {
        guard var week = weekInterval(containing: interval.start) else { return false }
        while week.start < interval.end {
            // Boundary weeks count only the work inside the candidate 28-day window,
            // but every slice is aligned to the same Monday-first ISO week used by
            // the volume card. A complete ISO week can therefore never be split.
            let slice = DateInterval(start: max(interval.start, week.start),
                                     end: min(interval.end, week.end))
            let required = requiredGroups(in: slice)
            let counts = WeeklyHardSets.byMuscleTotal(samples: hardSets, interval: slice,
                                                      calendar: calendar)
            if required.contains(where: { muscle in
                guard let marks = VolumeLandmarks.landmarks(for: muscle) else { return false }
                return (counts[muscle] ?? 0) > marks.ceiling
            }) { return false }
            guard let nextStart = calendar.date(byAdding: .weekOfYear, value: 1,
                                                to: week.start),
                  let next = weekInterval(containing: nextStart) else { return false }
            week = next
        }
        return true
    }

    private func atlasMonth(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let days = def.params["windowDays"] ?? 28
        var priorBest = 0
        for session in qualifying {
            let interval = atlasWindow(endingAt: session.endedAt, days: days)
            let tonnage = verifiedTonnageGrams(in: interval)
            if meetsHistoryGate(def, at: session.endedAt), tonnage > priorBest,
               atlasCeilingsHold(in: interval) {
                return BadgeGrant(key: def.key, earnedAt: session.endedAt,
                                  valueSnapshot: requiredGroups(in: interval).count,
                                  workoutID: session.workout.id, exerciseID: nil)
            }
            priorBest = max(priorBest, tonnage)
        }
        return nil
    }

    private func atlasMonthProgress(_ def: ProgressionConfig.BadgeDef) -> Double {
        guard let last = qualifying.last else { return 0 }
        let days = def.params["windowDays"] ?? 28
        let current = verifiedTonnageGrams(in: atlasWindow(endingAt: asOf, days: days))
        let prior = qualifying.dropLast().map {
            verifiedTonnageGrams(in: atlasWindow(endingAt: $0.endedAt, days: days))
        }.max() ?? 0
        let record = prior > 0 ? Double(current) / Double(prior) : 0
        let history = Double(loggedWeekCount(upTo: last.endedAt))
            / Double(def.params["historyWeeks"] ?? 16)
        return atlasCeilingsHold(in: atlasWindow(endingAt: asOf, days: days))
            ? min(record, history) : 0
    }

    private func twentyTonDay(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let thresholdLb = def.params["thresholdLb"] ?? 20_000
        for session in qualifying {
            let tonnageLb = Units.pounds(fromGrams: session.effectiveTonnageGrams)
            if tonnageLb >= Double(thresholdLb) {
                return BadgeGrant(key: def.key, earnedAt: session.endedAt,
                                  valueSnapshot: Int(tonnageLb.rounded()),
                                  workoutID: session.workout.id, exerciseID: nil)
            }
        }
        return nil
    }

    private func lifetimeTonnage(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let thresholdLb = Double(def.params["thresholdLb"] ?? 100_000)
        var cumulativeGrams = 0
        for record in analysis.effectiveSets {
            cumulativeGrams += record.sample.weightGrams * record.sample.reps
            let cumulativeLb = Units.pounds(fromGrams: cumulativeGrams)
            if cumulativeLb >= thresholdLb {
                return BadgeGrant(key: def.key, earnedAt: record.sample.completedAt,
                                  valueSnapshot: Int(cumulativeLb.rounded()),
                                  workoutID: record.sample.workoutID, exerciseID: nil)
            }
        }
        return nil
    }

    // MARK: Shared count-based helpers

    private func nthQualifyingWorkout(_ def: ProgressionConfig.BadgeDef, threshold: Int,
                                      where predicate: (ProgressionEngine.Session) -> Bool) -> BadgeGrant? {
        guard threshold >= 1 else { return nil }
        var count = 0
        for session in qualifying where predicate(session) {
            count += 1
            if count == threshold {
                return BadgeGrant(key: def.key, earnedAt: session.endedAt, valueSnapshot: threshold,
                                  workoutID: session.workout.id, exerciseID: nil)
            }
        }
        return nil
    }

    private func nthCompletedGoal(_ def: ProgressionConfig.BadgeDef, threshold: Int,
                                  where predicate: (GoalSample) -> Bool) -> BadgeGrant? {
        guard threshold >= 1 else { return nil }
        var count = 0
        for goal in completedGoals where predicate(goal) {
            count += 1
            if count == threshold, let completedAt = goal.completedAt {
                return BadgeGrant(key: def.key, earnedAt: completedAt, valueSnapshot: threshold,
                                  workoutID: nil, exerciseID: goal.exerciseID)
            }
        }
        return nil
    }

    private func qualifyingCalledShot(_ goal: GoalSample) -> (bucket: Int, completedAt: Date)? {
        guard goal.kind == .prTarget, let exerciseID = goal.exerciseID,
              let completedAt = goal.completedAt, completedAt <= asOf else { return nil }
        let prior = analysis.effectiveSets.filter {
            $0.sample.exerciseID == exerciseID && $0.sample.completedAt < goal.createdAt
                && ($0.verifiedAt ?? .distantFuture) <= goal.createdAt
        }
        guard let best = prior.map(\.e1RMGrams).max(), best > 0,
              goal.targetValue > best,
              let muscle = prior.last?.sample.muscle,
              let bucket = ProgressionEngine.strengthBucketIndex(for: muscle) else { return nil }
        return (bucket, completedAt)
    }

    private func calledShotState(upTo date: Date) -> (goals: Int, buckets: Int) {
        let qualifyingGoals = completedGoals.compactMap(qualifyingCalledShot)
            .filter { $0.completedAt <= date }
        return (qualifyingGoals.count, Set(qualifyingGoals.map(\.bucket)).count)
    }

    private func calledShot(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let needed = def.params["threshold"] ?? 5
        let bucketCount = def.params["buckets"] ?? 3
        var goals = 0
        var buckets: Set<Int> = []
        for goal in completedGoals {
            guard let shot = qualifyingCalledShot(goal) else { continue }
            goals += 1
            buckets.insert(shot.bucket)
            if goals >= needed, buckets.count >= bucketCount {
                return BadgeGrant(key: def.key, earnedAt: shot.completedAt,
                                  valueSnapshot: goals, exerciseID: goal.exerciseID)
            }
        }
        return nil
    }

    // MARK: Nyra — streak weeks

    private func consecutiveWeeks(_ def: ProgressionConfig.BadgeDef,
                                  weeks: Int, daysPerWeek: Int) -> BadgeGrant? {
        guard weeks >= 1, let firstDate = qualifying.first?.workout.startedAt else { return nil }
        var run = 0
        for weekStart in ProgressionEngine.weekStarts(from: firstDate, upToWeekContaining: asOf,
                                                      calendar: calendar, includeFinal: false) {
            let ordinal = ProgressionEngine.weekOrdinal(weekStart, calendar: calendar)
            if (qualDaysPerWeek[ordinal]?.count ?? 0) >= daysPerWeek {
                run += 1
                if run >= weeks {
                    let weekEnd = calendar.date(byAdding: .weekOfYear, value: 1, to: weekStart) ?? weekStart
                    return BadgeGrant(key: def.key, earnedAt: weekEnd, valueSnapshot: weeks,
                                      workoutID: nil, exerciseID: nil)
                }
            } else {
                run = 0
            }
        }
        return nil
    }

    private func planTarget(at date: Date) -> Int {
        // Current-plan semantics are deliberate (see the catalog caveat). The app
        // resolves schedule caps into this field before entering the pure engine.
        max(1, min(7, input.plannedDaysPerWeek))
    }

    private func completedWeekStarts(upTo date: Date) -> [Date] {
        guard let first = qualifying.first?.workout.startedAt else { return [] }
        return ProgressionEngine.weekStarts(from: first, upToWeekContaining: date,
                                            calendar: calendar, includeFinal: false)
    }

    private func onPlan(_ weekStart: Date, requireAllNetPositive: Bool = false) -> Bool {
        let ordinal = ProgressionEngine.weekOrdinal(weekStart, calendar: calendar)
        let sessions = qualPerWeek[ordinal] ?? []
        guard (qualDaysPerWeek[ordinal]?.count ?? 0) >= planTarget(at: weekStart) else { return false }
        return !requireAllNetPositive || sessions.allSatisfy { netPositive[$0.workout.id] == true }
    }

    private func currentOnPlanRun() -> Int {
        guard let first = qualifying.first?.workout.startedAt else { return 0 }
        let starts = ProgressionEngine.weekStarts(from: first, upToWeekContaining: asOf,
                                                  calendar: calendar, includeFinal: true)
        var run = 0
        for week in starts { run = onPlan(week) ? run + 1 : 0 }
        return run
    }

    private func onPlanRun(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let needed = def.params["weeks"] ?? 4
        var run = 0
        for week in completedWeekStarts(upTo: asOf) {
            run = onPlan(week) ? run + 1 : 0
            if run >= needed {
                let end = calendar.date(byAdding: .weekOfYear, value: 1, to: week) ?? week
                return BadgeGrant(key: def.key, earnedAt: end, valueSnapshot: needed)
            }
        }
        return nil
    }

    private func chamberResident(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        for week in completedWeekStarts(upTo: asOf) where onPlan(week, requireAllNetPositive: true) {
            let end = calendar.date(byAdding: .weekOfYear, value: 1, to: week) ?? week
            return BadgeGrant(key: def.key, earnedAt: end,
                              valueSnapshot: planTarget(at: week))
        }
        return nil
    }

    private func shieldedStreak(asOf date: Date) -> StreakEngine.StreakState {
        StreakEngine.streakState(workoutDates: qualifying.map(\.workout.startedAt),
                                 weeklyTarget: planTarget(at: date), calendar: calendar, asOf: date)
    }

    private func eternalFlame(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let needed = def.params["weeks"] ?? 26
        for session in qualifying {
            let state = shieldedStreak(asOf: session.endedAt)
            if state.weeks >= needed {
                return BadgeGrant(key: def.key, earnedAt: session.endedAt,
                                  valueSnapshot: state.weeks,
                                  workoutID: session.workout.id)
            }
        }
        return nil
    }

    // MARK: Torren — adherence

    /// SIMPLIFIED on-plan semantics (routine weekday masks are not part of
    /// ProgressionInput): a week is "on plan" when it has at least one qualifying
    /// workout and every qualifying workout that week was started from a routine.
    private func plannersPride(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let weeks = def.params["weeks"] ?? 4
        guard weeks >= 1, let firstDate = qualifying.first?.workout.startedAt else { return nil }
        var run = 0
        for weekStart in ProgressionEngine.weekStarts(from: firstDate, upToWeekContaining: asOf,
                                                      calendar: calendar, includeFinal: false) {
            let ordinal = ProgressionEngine.weekOrdinal(weekStart, calendar: calendar)
            let sessions = qualPerWeek[ordinal] ?? []
            if !sessions.isEmpty, sessions.allSatisfy({ $0.workout.routineID != nil }) {
                run += 1
                if run >= weeks {
                    let weekEnd = calendar.date(byAdding: .weekOfYear, value: 1, to: weekStart) ?? weekStart
                    return BadgeGrant(key: def.key, earnedAt: weekEnd, valueSnapshot: weeks,
                                      workoutID: nil, exerciseID: nil)
                }
            } else {
                run = 0
            }
        }
        return nil
    }

    // MARK: Luma — sleep

    private func labPartner(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let threshold = def.params["threshold"] ?? 7
        let nights = sleepByDateKey.keys.sorted()
        guard threshold >= 1, nights.count >= threshold else { return nil }
        guard let earnedAt = ProgressionEngine.dateFromKey(nights[threshold - 1],
                                                           calendar: calendar) else { return nil }
        return BadgeGrant(key: def.key, earnedAt: earnedAt, valueSnapshot: threshold,
                          workoutID: nil, exerciseID: nil)
    }

    private func wellRested(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let needed = def.params["threshold"] ?? 5
        let minScore = def.params["sleepScore"] ?? 80
        let windowDays = def.params["windowDays"] ?? 30
        var restedDates: [Date] = []
        for session in qualifying {
            let score = sleepByDateKey[session.dayKey]?.sleepScore ?? 0
            guard score >= minScore else { continue }
            restedDates.append(session.dayStart)
            let inWindow = restedDates.count {
                ProgressionEngine.daysBetween($0, session.dayStart, calendar: calendar) <= windowDays
            }
            if inWindow >= needed {
                return BadgeGrant(key: def.key, earnedAt: session.endedAt, valueSnapshot: needed,
                                  workoutID: session.workout.id, exerciseID: nil)
            }
        }
        return nil
    }

    /// Recovery Protocol — a training week backed by real sleep.
    ///
    /// `nightsPerWeek` of the seven must clear the hour bar, not all seven. Perfection
    /// was a coin-flip stack rather than an effort curve: adult sleep runs ~7 h with
    /// about an hour of night-to-night spread, so demanding 7-of-7 above 7 h asks for an
    /// outcome the lifter cannot train for — one late night voided the week no matter
    /// how well they'd slept. Counting nights rewards the habit and survives real life.
    private func recoveryProtocol(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let minSleepSeconds = (def.params["sleepHours"] ?? 7) * 3600
        let minDays = def.params["daysPerWeek"] ?? 3
        let nightsNeeded = min(def.params["nightsPerWeek"] ?? 5, 7)
        guard let firstDate = qualifying.first?.workout.startedAt else { return nil }
        for weekStart in ProgressionEngine.weekStarts(from: firstDate, upToWeekContaining: asOf,
                                                      calendar: calendar, includeFinal: false) {
            let ordinal = ProgressionEngine.weekOrdinal(weekStart, calendar: calendar)
            let trainedDays = qualDaysPerWeek[ordinal]?.count ?? 0
            guard trainedDays >= minDays else { continue }
            var restedNights = 0
            for dayOffset in 0..<7 {
                guard let day = calendar.date(byAdding: .day, value: dayOffset, to: weekStart),
                      let night = sleepByDateKey[calendar.dateKey(for: day)],
                      (night.totalSleepSeconds ?? 0) >= minSleepSeconds else { continue }
                restedNights += 1
            }
            if restedNights >= nightsNeeded {
                let weekEnd = calendar.date(byAdding: .weekOfYear, value: 1, to: weekStart) ?? weekStart
                return BadgeGrant(key: def.key, earnedAt: weekEnd, valueSnapshot: restedNights,
                                  workoutID: nil, exerciseID: nil)
            }
        }
        return nil
    }

    private func surgeRider(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        nthQualifyingWorkout(def, threshold: def.params["threshold"] ?? 5) {
            $0.workout.isRestedSurge
        }
    }

    private func deloadDiscipline(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let weeks = weekVolumes(upTo: asOf)
        let historyNeeded = def.params["historyWeeks"] ?? 8
        let buildWeeks = def.params["buildWeeks"] ?? 3
        let lowFraction = Double(def.params["lowPercent"] ?? 60) / 100
        let returnWindow = def.params["returnWindowWeeks"] ?? 2
        guard weeks.count > buildWeeks else { return nil }

        for lowIndex in weeks.indices where lowIndex >= buildWeeks {
            let history = weeks[max(0, lowIndex - 12)..<lowIndex].map(\.tonnage)
            let baseline = median(history)
            guard baseline > 0,
                  weeks[(lowIndex - buildWeeks)..<lowIndex].allSatisfy({ $0.tonnage >= baseline }),
                  weeks[lowIndex].tonnage <= baseline * lowFraction else { continue }
            let deadline = calendar.date(byAdding: .weekOfYear, value: returnWindow,
                                         to: weeks[lowIndex].interval.end) ?? weeks[lowIndex].interval.end
            for comeback in weeks.dropFirst(lowIndex + 1)
            where comeback.interval.start < deadline && comeback.tonnage >= baseline
                && loggedWeekCount(upTo: comeback.lastDate) >= historyNeeded {
                return BadgeGrant(key: def.key, earnedAt: comeback.lastDate,
                                  valueSnapshot: Int((comeback.tonnage / baseline * 100).rounded()),
                                  workoutID: comeback.workoutID)
            }
        }
        return nil
    }

    private func restedPRMuscles(upTo date: Date) -> Set<Muscle> {
        let surgedWorkoutIDs = Set(input.workouts.lazy.filter(\.isRestedSurge).map(\.id))
        return Set(analysis.prEvents.lazy.filter {
            $0.date <= date && surgedWorkoutIDs.contains($0.workoutID)
        }.map(\.muscle)).intersection(Muscle.volumeGroups)
    }

    /// The Rested Edge — records across the body, MOST of them earned off a rest day.
    ///
    /// Previously every required group's PR had to come from a rested (surge) workout,
    /// which silently made the badge a function of your SPLIT SHAPE rather than your
    /// training. On Mon/Wed/Fri every session is a surge and the clause costs nothing;
    /// on a four-day upper/lower run as Mon/Tue/Thu/Fri the lower-body days NEVER follow
    /// a rest day, so quad/ham/glute/calf PRs could never be credited and the ring froze
    /// — permanently, with no feedback. Now full coverage is required as before, but only
    /// `restedGroups` of them must be rested, so the "trained fresh" idea survives while
    /// the geometric wall does not.
    private func restedEdge(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let interval = lifetimeInterval(endingAt: asOf)
        let required = requiredGroups(in: interval)
        guard !required.isEmpty else { return nil }
        let restedNeeded = min(def.params["restedGroups"] ?? 6, required.count)
        let surgedWorkoutIDs = Set(input.workouts.lazy.filter(\.isRestedSurge).map(\.id))
        var covered: Set<Muscle> = []
        var restedCovered: Set<Muscle> = []
        var completionDate: Date?
        for event in analysis.prEvents where required.contains(event.muscle) {
            covered.insert(event.muscle)
            if surgedWorkoutIDs.contains(event.workoutID) { restedCovered.insert(event.muscle) }
            if required.isSubset(of: covered), restedCovered.count >= restedNeeded {
                completionDate = event.date
                break
            }
        }
        guard let completionDate else { return nil }
        let stabilityDates = Muscle.volumeGroups.filter { !required.contains($0) }
            .compactMap { input.muscleUntrackedSince[$0] }
            .compactMap { calendar.date(byAdding: .day, value: 28, to: $0) }
        let earnedAt = max(completionDate, stabilityDates.max() ?? completionDate)
        return BadgeGrant(key: def.key, earnedAt: min(earnedAt, asOf),
                          valueSnapshot: required.count)
    }

    // MARK: Gosi — breadth & dawn

    private func explorer(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let threshold = def.params["threshold"] ?? 20
        var seen: Set<UUID> = []
        for record in analysis.effectiveSets where !seen.contains(record.sample.exerciseID) {
            seen.insert(record.sample.exerciseID)
            if seen.count == threshold {
                return BadgeGrant(key: def.key, earnedAt: record.sample.completedAt,
                                  valueSnapshot: threshold,
                                  workoutID: record.sample.workoutID,
                                  exerciseID: record.sample.exerciseID)
            }
        }
        return nil
    }

    private func fullArsenal(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let windowDays = def.params["windowDays"] ?? 7
        let volumeGroups = Set(Muscle.volumeGroups)
        var counts: [Muscle: Int] = [:]
        var addedThrough = 0
        var removedThrough = 0

        // The set samples are sorted once in init. Maintain a rolling seven-day
        // multiset instead of rescanning and resorting the entire history for every
        // candidate endpoint (the old path was superlinear enough to freeze Power).
        for sample in hardSets {
            let start = calendar.date(byAdding: .day, value: -windowDays,
                                      to: sample.completedAt) ?? sample.completedAt
            let end = sample.completedAt.addingTimeInterval(0.001)

            while addedThrough < hardSets.count,
                  hardSets[addedThrough].completedAt < end {
                let muscle = hardSets[addedThrough].muscle
                if volumeGroups.contains(muscle) { counts[muscle, default: 0] += 1 }
                addedThrough += 1
            }
            while removedThrough < addedThrough,
                  hardSets[removedThrough].completedAt < start {
                let muscle = hardSets[removedThrough].muscle
                if let count = counts[muscle] {
                    if count == 1 { counts.removeValue(forKey: muscle) }
                    else { counts[muscle] = count - 1 }
                }
                removedThrough += 1
            }

            let interval = DateInterval(start: start, end: end)
            let covered = Set(counts.keys)
            let required = requiredGroups(in: interval, coveredPrimaryMuscles: covered)
            if !required.isEmpty, required.isSubset(of: covered) {
                return BadgeGrant(key: def.key, earnedAt: sample.completedAt,
                                  valueSnapshot: required.count,
                                  workoutID: sample.workoutID, exerciseID: nil)
            }
        }
        return nil
    }

    private func currentCoverage(windowDays: Int) -> (required: Set<Muscle>, covered: Set<Muscle>) {
        let start = calendar.date(byAdding: .day, value: -windowDays, to: asOf) ?? asOf
        let interval = DateInterval(start: start, end: asOf.addingTimeInterval(0.001))
        return (requiredGroups(in: interval), primaryMuscles(in: interval))
    }

    private func bottomlessState(upTo date: Date)
        -> (exercises: Int, required: Set<Muscle>, covered: Set<Muscle>, lastDate: Date?) {
        let events = analysis.prEvents.filter { $0.date <= date }
        let required = requiredGroups(in: lifetimeInterval(endingAt: date))
        return (Set(events.map(\.exerciseID)).count,
                required,
                Set(events.map(\.muscle)).intersection(Muscle.volumeGroups),
                events.map(\.date).max())
    }

    /// Bottomless — breadth proven by RECORDS, not by browsing: N distinct exercises
    /// that have each produced a verified PR, spread across `groups` of the lifter's
    /// tracked groups.
    ///
    /// Coverage is a COUNT, not "every required group". Requiring all of them made this
    /// unearnable twice over: (1) a normal rotation is ~20 lifts, so a 25 threshold
    /// capped progress below 1.0 forever, and (2) every seeded core exercise is
    /// bodyweight, and a bodyweight lift's e1RM is frozen (effective load is constant
    /// and `e1rm.repCap` caps the rep term), so core could never produce a PR at all —
    /// an unsatisfiable gate no threshold tuning could reach.
    private func bottomless(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let threshold = def.params["threshold"] ?? 20
        let groupsNeeded = def.params["groups"] ?? 6
        var exercises: Set<UUID> = []
        var covered: Set<Muscle> = []
        for event in analysis.prEvents where event.date <= asOf {
            exercises.insert(event.exerciseID)
            if Muscle.volumeGroups.contains(event.muscle) { covered.insert(event.muscle) }
            let required = requiredGroups(in: lifetimeInterval(endingAt: event.date))
            guard !required.isEmpty else { continue }
            // Cover `groupsNeeded` of the tracked groups — never more than exist.
            let needed = min(groupsNeeded, required.count)
            if exercises.count >= threshold,
               covered.intersection(required).count >= needed {
                return BadgeGrant(key: def.key, earnedAt: event.date,
                                  valueSnapshot: exercises.count,
                                  workoutID: event.workoutID,
                                  exerciseID: event.exerciseID)
            }
        }
        return nil
    }

    /// In the Zone — a single ISO week where every group the lifter ACTUALLY TRAINS
    /// lands inside its productive band. Counts route through WeeklyHardSets so the
    /// badge and the volume card share primary 1.0 + secondary 0.5 semantics.
    ///
    /// The judged set is `tracked ∩ trained-this-week`, not all ten volume groups.
    /// Demanding every group made this unearnable in practice: nine of ten would sit
    /// in band while CALVES failed forever — its floor is 6 sets and NO seeded exercise
    /// carries calves as a secondary muscle, so no compound can help a lifter who
    /// doesn't train them directly. A lifter who never trains calves is simply not
    /// asked about calves; one who does still has to keep them in band. `minGroups`
    /// keeps it an honest breadth trophy (a chest-only week can't win), and the history
    /// gate keeps a gold badge out of month one.
    private func inTheZone(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let minGroups = def.params["minGroups"] ?? 8
        let weekStarts = Set(hardSets.compactMap {
            weekInterval(containing: $0.completedAt)?.start
        }).sorted()
        for start in weekStarts {
            guard let interval = weekInterval(containing: start) else { continue }
            let counts = WeeklyHardSets.byMuscleTotal(samples: hardSets, interval: interval,
                                                      calendar: calendar)
            // Only groups with real primary work this week are judged — and only if
            // they're still tracked (requiredGroups honours the settings toggle plus
            // its four-week grace on a freshly untracked group).
            let trained = primaryMuscles(in: interval)
            let required = requiredGroups(in: interval, coveredPrimaryMuscles: trained)
                .intersection(trained)
            guard required.count >= minGroups else { continue }
            let allInZone = required.allSatisfy { muscle in
                guard let marks = VolumeLandmarks.landmarks(for: muscle) else { return true }
                let sets = counts[muscle] ?? 0
                return sets >= marks.floor && sets <= marks.ceiling
            }
            if allInZone, let last = hardSets.last(where: {
                $0.completedAt >= interval.start && $0.completedAt < interval.end
            }), meetsHistoryGate(def, at: last.completedAt) {
                return BadgeGrant(key: def.key, earnedAt: last.completedAt,
                                  valueSnapshot: required.count,
                                  workoutID: last.workoutID, exerciseID: nil)
            }
        }
        return nil
    }

    /// Rival Slayer / Singularity Witnessed — milestone badges keyed to how far the
    /// user has driven Vexeth: form ≥ 2 means a form was beaten, form ≥ 3 means the
    /// final form was faced. `highestSeenRivalForm` is threaded in from the store's
    /// rival machine (the pure engine holds no rival state). Dated to the most recent
    /// qualifying session, since the exact reveal instant isn't persisted.
    private func rivalFormReached(_ def: ProgressionConfig.BadgeDef, form: Int) -> BadgeGrant? {
        guard input.highestSeenRivalForm >= form else { return nil }
        let anchor = qualifying.last
        return BadgeGrant(key: def.key,
                          earnedAt: anchor?.endedAt ?? asOf,
                          valueSnapshot: form,
                          workoutID: anchor?.workout.id, exerciseID: nil)
    }

    private func rivalSlayer(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let form = def.params["form"] ?? 3
        let floor = def.params["plFloor"] ?? 6_000
        guard input.highestSeenRivalForm >= form,
              (plEvals.map(\.pl).max() ?? 0) >= floor,
              meetsHistoryGate(def, at: asOf) else { return nil }
        return BadgeGrant(key: def.key, earnedAt: qualifying.last?.endedAt ?? asOf,
                          valueSnapshot: form, workoutID: qualifying.last?.workout.id)
    }

    private func singularityWitness(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let cycles = def.params["cycles"] ?? 1
        let floor = def.params["plFloor"] ?? 9_000
        guard input.rivalCyclesCompleted >= cycles,
              (plEvals.map(\.pl).max() ?? 0) >= floor,
              meetsHistoryGate(def, at: asOf) else { return nil }
        return BadgeGrant(key: def.key, earnedAt: qualifying.last?.endedAt ?? asOf,
                          valueSnapshot: input.rivalCyclesCompleted,
                          workoutID: qualifying.last?.workout.id)
    }

    // MARK: Zyn — momentum & comebacks

    private func momentum(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let needed = def.params["threshold"] ?? 5
        guard needed >= 1 else { return nil }
        var runs: [String: Int] = [:]
        for session in qualifying {
            // A generic quick-start title is not a routine identity and must not
            // manufacture a "same routine" streak.
            guard let routineID = session.workout.routineID else { continue }
            let slot = routineID.uuidString
            if netPositive[session.workout.id] == true {
                let run = (runs[slot] ?? 0) + 1
                runs[slot] = run
                if run >= needed {
                    return BadgeGrant(key: def.key, earnedAt: session.endedAt, valueSnapshot: needed,
                                      workoutID: session.workout.id, exerciseID: nil)
                }
            } else {
                runs[slot] = 0
            }
        }
        return nil
    }

    private func bestMomentumRun() -> Int {
        var runs: [String: Int] = [:]
        var best = 0
        for session in qualifying {
            guard let routineID = session.workout.routineID else { continue }
            let slot = routineID.uuidString
            runs[slot] = netPositive[session.workout.id] == true ? (runs[slot] ?? 0) + 1 : 0
            best = max(best, runs[slot] ?? 0)
        }
        return best
    }

    private func bounceBack(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let weeks = completedWeekStarts(upTo: asOf)
        guard weeks.count >= 2 else { return nil }
        for index in 1..<weeks.count {
            let priorOrdinal = ProgressionEngine.weekOrdinal(weeks[index - 1], calendar: calendar)
            let priorDays = qualDaysPerWeek[priorOrdinal]?.count ?? 0
            if priorDays < planTarget(at: weeks[index - 1]),
               onPlan(weeks[index], requireAllNetPositive: true) {
                let end = calendar.date(byAdding: .weekOfYear, value: 1,
                                        to: weeks[index]) ?? weeks[index]
                return BadgeGrant(key: def.key, earnedAt: end,
                                  valueSnapshot: planTarget(at: weeks[index]))
            }
        }
        return nil
    }

    private func rebound(_ def: ProgressionConfig.BadgeDef, dropPercent: Int) -> BadgeGrant? {
        guard let first = plBreakdowns.first else { return nil }
        var peak = first.b.pl
        var armedPeak: Int?
        for eval in plBreakdowns.dropFirst() {
            if let target = armedPeak, eval.b.pl > target, meetsHistoryGate(def, at: eval.date) {
                return BadgeGrant(key: def.key, earnedAt: eval.date,
                                  valueSnapshot: eval.b.pl)
            }
            if eval.b.pl > peak {
                peak = eval.b.pl
            } else if peak > 0,
                      Double(eval.b.pl) <= Double(peak) * (1 - Double(dropPercent) / 100) {
                armedPeak = max(armedPeak ?? 0, peak)
            }
        }
        return nil
    }

    private func reboundProgress(dropPercent: Int) -> Double {
        guard let first = plBreakdowns.first else { return 0 }
        var peak = first.b.pl
        var armedPeak: Int?
        var low = first.b.pl
        var recovered = false
        for eval in plBreakdowns.dropFirst() {
            if let target = armedPeak {
                low = min(low, eval.b.pl)
                if eval.b.pl > target { recovered = true }
            }
            if eval.b.pl > peak {
                peak = eval.b.pl
            } else if peak > 0,
                      Double(eval.b.pl) <= Double(peak) * (1 - Double(dropPercent) / 100) {
                armedPeak = peak
                low = eval.b.pl
                recovered = false
            }
        }
        if recovered { return 1 }
        guard let target = armedPeak, let current = plBreakdowns.last?.b.pl,
              target > low else { return 0 }
        return Double(current - low) / Double(target - low)
    }

    private func returnToForm(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let gapDays = def.params["gapDays"] ?? 21
        let workoutsNeeded = def.params["workouts"] ?? 3
        let windowDays = def.params["windowDays"] ?? 14
        guard trainedDayStarts.count >= 2 else { return nil }
        for index in 0..<(trainedDayStarts.count - 1) {
            let gap = ProgressionEngine.daysBetween(trainedDayStarts[index],
                                                    trainedDayStarts[index + 1], calendar: calendar)
            guard gap >= gapDays else { continue }
            let comeback = trainedDayStarts[index + 1]
            let windowEnd = calendar.date(byAdding: .day, value: windowDays, to: comeback) ?? comeback
            let wins = qualifying.filter {
                $0.workout.startedAt >= comeback && $0.workout.startedAt < windowEnd
            }
            if wins.count >= workoutsNeeded {
                return BadgeGrant(key: def.key, earnedAt: wins[workoutsNeeded - 1].endedAt,
                                  valueSnapshot: workoutsNeeded,
                                  workoutID: wins[workoutsNeeded - 1].workout.id, exerciseID: nil)
            }
        }
        return nil
    }

    private func reforged(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let gapDays = def.params["gapDays"] ?? 21
        let windowDays = def.params["windowDays"] ?? 60
        guard trainedDayStarts.count >= 2 else { return nil }
        for index in 0..<(trainedDayStarts.count - 1) {
            let gap = ProgressionEngine.daysBetween(trainedDayStarts[index],
                                                    trainedDayStarts[index + 1], calendar: calendar)
            guard gap >= gapDays else { continue }
            let comeback = trainedDayStarts[index + 1]
            var preGapBest: [UUID: Int] = [:]
            for record in analysis.effectiveSets {
                guard record.sample.completedAt < comeback,
                      let verifiedAt = record.verifiedAt, verifiedAt < comeback else { continue }
                preGapBest[record.sample.exerciseID] = max(preGapBest[record.sample.exerciseID] ?? 0,
                                                           record.e1RMGrams)
            }
            let windowEnd = calendar.date(byAdding: .day, value: windowDays, to: comeback) ?? comeback
            var earliest: BadgeGrant?
            for record in analysis.effectiveSets {
                guard record.sample.completedAt >= comeback,
                      record.sample.completedAt < windowEnd,
                      let verifiedAt = record.verifiedAt,
                      let target = preGapBest[record.sample.exerciseID], target > 0,
                      record.e1RMGrams >= target else { continue }
                let moment = max(record.sample.completedAt, verifiedAt)
                if earliest == nil || moment < earliest!.earnedAt {
                    earliest = BadgeGrant(key: def.key, earnedAt: moment,
                                          valueSnapshot: record.e1RMGrams,
                                          workoutID: record.sample.workoutID,
                                          exerciseID: record.sample.exerciseID)
                }
            }
            if let earliest { return earliest }
        }
        return nil
    }
}

// MARK: - Config raw-JSON accessors

extension ProgressionConfig {
    var prVerificationValues: (provisionalAboveFraction: Double,
                               verifyWithinFraction: Double,
                               minPriorSessions: Int) {
        let dict = raw["prVerification"] as? [String: Any] ?? [:]
        return (dict["provisionalAboveFraction"] as? Double ?? 0.15,
                dict["verifyWithinFraction"] as? Double ?? 0.10,
                dict["minPriorDistinctDaySessions"] as? Int ?? 3)
    }




}
