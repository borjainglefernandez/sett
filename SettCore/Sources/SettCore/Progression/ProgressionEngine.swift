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
    /// Factor-shaped compatibility value: 1 + the additive consistency fraction
    /// applied to the strength core (never to the recent-work bonus).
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
    /// Factor-shaped compatibility value for the additive consistency-core bonus.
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
    /// badge evaluators across the live trophy grid on every render.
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
    /// The routine templates that currently make up the user's enabled split.
    /// History cannot distinguish an intentionally retired slot from one that has
    /// merely gone quiet, so breadth badges receive the live roster explicitly.
    public let activeRoutineIDs: Set<UUID>
    /// Explicitly declared calendar exceptions. Vacation weeks pause rhythm clocks;
    /// deload weeks are neutral only when a badge also verifies the rebound.
    public let declaredVacationWeekKeys: Set<String>
    public let declaredDeloadWeekKeys: Set<String>
    /// The current plan's weekly ask, resolved app-side from goal + schedule. The
    /// catalog intentionally evaluates historical weeks against the current plan.
    public let plannedDaysPerWeek: Int

    public init(sets: [SetSample], workouts: [WorkoutSample], sleep: [SleepSample],
                goals: [GoalSample], previousPeakPL: Int, firstWorkoutDate: Date?,
                highestSeenRivalForm: Int = 1, rivalCyclesCompleted: Int = 0,
                trackedMuscleGroups: Set<Muscle> = Set(Muscle.volumeGroups),
                muscleUntrackedSince: [Muscle: Date] = [:],
                activeRoutineIDs: Set<UUID> = [],
                declaredVacationWeekKeys: Set<String> = [],
                declaredDeloadWeekKeys: Set<String> = [],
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
        self.activeRoutineIDs = activeRoutineIDs
        self.declaredVacationWeekKeys = declaredVacationWeekKeys
        self.declaredDeloadWeekKeys = declaredDeloadWeekKeys
        self.plannedDaysPerWeek = max(1, min(7, plannedDaysPerWeek))
    }
}

// MARK: - ProgressionEngine

/// Pure + deterministic implementation of the full gamification design doc:
/// effective sets, qualifying workouts, PR verification (provisional/verified),
/// PL = round(strengthCore × (1 + recentWorkBonus + consistencyBonus)), the XP economy
/// with anti-cheese rules, the live badge catalog, tier gates (level + keystone), and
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

        // Vexeth's independent script — fixed-rate and absence-frozen. The surge/
        // form state machine, the daily creep and the rebirth are app-side
        // (ProgressionStore), a pure function of THIS baseline plus persisted per-cycle
        // state. Here we produce the cycle-1 baseline the snapshot exposes
        // (rivalPL/rivalForm) and the day-starts the store needs for the active-week math.
        let rival = config.rivalValues
        // Cycle-1 BASELINE only. The store seeds the real opening base relative to the
        // user (`startFactorOfOpeningPL`) once there are enough qualifying days to scale
        // from; this floor is what the snapshot exposes until then.
        let startPL = rival.minStartPL
        let forms = rival.forms
        let rivalDayStarts = distinctQualifyingDayStarts(qualifying: qualifying)
        let rivalPL: Int
        let rivalForm: Int
        if let first = input.firstWorkoutDate, first <= asOf {
            let weeks = rivalEffectiveWeeks(qualifyingDayStarts: rivalDayStarts, clockStart: first,
                                            asOf: asOf, calendar: calendar,
                                            proRateCurrentWeek: false)
            rivalPL = rivalEffectivePL(base: startPL,
                                       weeklyGrowthRate: rival.weeklyGrowthRate,
                                       weeks: weeks)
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
        let qualifyingSetCount: Int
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
        /// Current user-owned training scope. Kept with the immutable analysis so
        /// every historical PL point uses the same anti-toggle normalization rules.
        var trackedMuscleGroups: Set<Muscle> = Set(Muscle.volumeGroups)
        var muscleUntrackedSince: [Muscle: Date] = [:]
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
        analysis.trackedMuscleGroups = input.trackedMuscleGroups
        analysis.muscleUntrackedSince = input.muscleUntrackedSince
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

            // Qualification and PL scoring share rep/load validity, but scoring caps
            // must not make an otherwise legitimate eight-set workout impossible.
            // All valid working sets feed the qualification count; only the first N
            // per exercise and first M per workout feed power, volume, and PR scoring.
            var perExerciseCount: [UUID: Int] = [:]
            var totalCount = 0
            var qualifyingSetCount = 0
            var candidates: [SetSample] = []
            for set in sets {
                guard set.reps >= es.minReps, set.reps <= es.maxReps else { continue }
                if let best = trackers[set.exerciseID]?.verifiedBestGrams, best > 0,
                   Double(set.weightGrams) < es.minFractionOfBestE1RM * Double(best) {
                    continue
                }
                qualifyingSetCount += 1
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
                  qualifyingSetCount >= config.qualifyingWorkout.minEffectiveSets else { continue }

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
                qualifyingSetCount: qualifyingSetCount,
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

    /// How much of the recent-work allowance is active, 0...1. The target scales
    /// with the user's Strength Score, so the lane measures current participation
    /// rather than rewarding an absolute-tonnage arms race.
    public static func powerVolumeReadiness(strengthScoreLb: Double,
                                            weeklyVolumeLb: Double,
                                            config: ProgressionConfig.PowerLevel) -> Double {
        guard strengthScoreLb > 0, weeklyVolumeLb > 0 else { return 0 }
        let target = strengthScoreLb * config.volumeTargetPerStrength
        return min(1, max(0, weeklyVolumeLb / target))
    }

    /// Diminishing-return streak progress. There is no terminal week: every extra
    /// qualifying week closes half of the remaining allowance over each half-life.
    public static func consistencyReadiness(streakWeeks: Int,
                                            halfLifeWeeks: Double) -> Double {
        guard streakWeeks > 0 else { return 0 }
        return 1 - pow(0.5, Double(streakWeeks) / max(0.000_001, halfLifeWeeks))
    }

    /// Kept as a factor for snapshot/API compatibility. It represents the additive
    /// fraction of the strength core supplied by consistency; it no longer multiplies
    /// the recent-work lane.
    public static func consistencyFactor(streakWeeks: Int,
                                         config: ProgressionConfig.PowerLevel) -> Double {
        1 + config.maxConsistencyBonus
            * consistencyReadiness(streakWeeks: streakWeeks,
                                   halfLifeWeeks: config.consistencyHalfLifeWeeks)
    }

    /// Exact un-ramped Power-Level formula shared by the engine, decomposition UI,
    /// audit reference implementation, and core-power rebound badges.
    public static func rawPowerLevel(strengthScoreLb: Double,
                                     weeklyVolumeLb: Double,
                                     consistencyFactor: Double,
                                     config: ProgressionConfig.PowerLevel) -> Double {
        guard strengthScoreLb > 0 else { return 0 }
        let core = config.strengthWeight * strengthScoreLb
        let volume = config.maxVolumeBonus
            * powerVolumeReadiness(strengthScoreLb: strengthScoreLb,
                                   weeklyVolumeLb: weeklyVolumeLb,
                                   config: config)
        let consistency = min(config.maxConsistencyBonus,
                              max(0, consistencyFactor - 1))
        return core * (1 + volume + consistency)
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
                volumeGrams: Double(record.sample.weightGrams)
                    * powerVolumeRepCredit(record.sample.reps, effectiveSet: config.effectiveSet)
                    * surge)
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
        var qualifyingDates: [Date] = []
        /// Distinct qualifying DAYS seen so far — drives the opening ramp. Accumulated
        /// alongside `qualifyingDates` (moments are processed in order and `sessionIndex`
        /// only advances), so it costs nothing extra per moment.
        var qualifyingDayKeys: Set<Int> = []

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
                let dayKey = calendar.dateKey(for: session.workout.startedAt)
                qualifyingDates.append(session.workout.startedAt)
                qualifyingDayKeys.insert(dayKey)
                sessionIndex += 1
            }

            let ssLb = normalizedStrengthScoreLb(
                maximumsGrams: strengthMaximums,
                trackedMuscleGroups: analysis.trackedMuscleGroups,
                muscleUntrackedSince: analysis.muscleUntrackedSince,
                at: moment,
                graceDays: plc.strengthDisableGraceDays,
                calendar: calendar)
            let windowWeeks = Double(plc.volumeWindowDays) / 7
            let wvlLb = windowWeeks > 0
                ? Units.pounds(fromGrams: Int(max(0, runningVolume).rounded())) / windowWeeks
                : 0
            // The Power-Level streak uses the same forgiving shield walk as the
            // visible streak system. Its PL allowance has diminishing returns but no
            // hard week cutoff, so a later week always adds something.
            let streakValue = StreakEngine.streakState(
                workoutDates: qualifyingDates,
                weeklyTarget: plc.streakMinDaysPerWeek,
                calendar: calendar,
                asOf: moment).weeks
            let cm = consistencyFactor(streakWeeks: streakValue, config: plc)
            // Opening ramp: the scouter "calibrates" over the lifter's first N qualifying
            // days instead of firing the full formula on session one. Without it, day-one
            // PL is really a readout of how many strength buckets that ONE session touched
            // — the same lifter opened ~1,750 after a legs day and ~3,600 after an upper
            // day, and three of five named forms were consumed in the first four days.
            let ramp = plc.openingRampDays > 0
                ? min(1.0, Double(qualifyingDayKeys.count) / Double(plc.openingRampDays))
                : 1.0
            let raw = rawPowerLevel(strengthScoreLb: ssLb,
                                    weeklyVolumeLb: wvlLb,
                                    consistencyFactor: cm,
                                    config: plc) * ramp
            let pl = sessionIndex == 0 ? 0 : Int(raw.rounded())
            output[indexedMoment.offset] = PLBreakdown(
                pl: pl, ssLb: ssLb, wvlLb: wvlLb, cm: cm, streak: streakValue,
                openingRamp: ramp)
        }

        return output.map { $0 ?? PLBreakdown(pl: 0, ssLb: 0, wvlLb: 0, cm: 1, streak: 0, openingRamp: 1) }
    }

    /// Convert the best readings in the fixed six-bucket strength partition into a
    /// six-region-equivalent score across the user's stable enabled scope.
    ///
    /// Example: three enabled scoring regions averaging 100 lb read as 600 SS, the
    /// same as six enabled regions averaging 100 lb. A disabled region remains in the
    /// denominator during the grace period — and whenever it still has evidence in
    /// the 90-day window — so settings cannot be toggled to manufacture Power Level.
    static func normalizedStrengthScoreLb(
        maximumsGrams: [Int],
        trackedMuscleGroups: Set<Muscle>,
        muscleUntrackedSince: [Muscle: Date],
        at moment: Date,
        graceDays: Int,
        calendar: Calendar
    ) -> Double {
        let scorableTrackingGroups = Set(Muscle.volumeGroups)
        var activeBucketIndices: [Int] = []

        for (index, bucket) in strengthBuckets.enumerated() {
            let members = bucket.intersection(scorableTrackingGroups)
            let isEnabled = !members.isDisjoint(with: trackedMuscleGroups)
            let hasRecentEvidence = index < maximumsGrams.count && maximumsGrams[index] > 0
            let isInsideDisableGrace = members.contains { muscle in
                guard !trackedMuscleGroups.contains(muscle) else { return false }
                // Missing timestamps are legacy/unknown state. Keeping the bucket is
                // the conservative choice: it cannot create a settings-driven spike.
                guard let disabledAt = muscleUntrackedSince[muscle] else { return true }
                if disabledAt > moment { return true }
                return daysBetween(disabledAt, moment, calendar: calendar) < max(0, graceDays)
            }
            if isEnabled || hasRecentEvidence || isInsideDisableGrace {
                activeBucketIndices.append(index)
            }
        }

        guard !activeBucketIndices.isEmpty else { return 0 }
        let observedTotal = activeBucketIndices.reduce(0.0) { total, index in
            let grams = index < maximumsGrams.count ? maximumsGrams[index] : 0
            return total + Units.pounds(fromGrams: grams)
        }
        return observedTotal * Double(strengthBuckets.count)
            / Double(activeBucketIndices.count)
    }

    /// Rep credit for the Power-Level volume lever. Reps through the ordinary training
    /// range count one-for-one; accepted high reps continue to count at a reduced rate.
    /// The strength/e1RM lane remains independently capped at 12 reps.
    public static func powerVolumeRepCredit(_ reps: Int,
                                            effectiveSet: ProgressionConfig.EffectiveSet) -> Double {
        let accepted = min(max(0, reps), max(0, effectiveSet.maxReps))
        let full = min(accepted, effectiveSet.fullVolumeReps)
        let overflow = max(0, accepted - effectiveSet.fullVolumeReps)
        return Double(full) + Double(overflow) * effectiveSet.overflowVolumeRepFactor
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

    // MARK: - Rival (Vexeth) — independent, absence-frozen, surge state machine
    //
    // The engine owns the PURE math; the STORE owns the persisted per-cycle state
    // (form, formStartPL, formStartDate) in SwiftData and drives these helpers, so
    // the engine stays a pure function of history:
    //   • each form follows one predetermined compound curve, never the user's pace;
    //   • an absence — a zero-session week — freezes him entirely;
    //   • each form is a real climb: out-climbing one makes him SURGE ahead (base jumps
    //     to ~1.06× the user) and reveal the next, so the Singularity is revealed AND
    //     beaten as three separate fights, never in a single tick.

    /// Vexeth's effective PL after a predetermined compound rate has accrued over
    /// `weeks` of active training (see `rivalEffectiveWeeks`).
    public static func rivalEffectivePL(base: Int, weeklyGrowthRate: Double,
                                        weeks: Double) -> Int {
        guard base > 0 else { return 0 }
        let factor = pow(1 + max(0, weeklyGrowthRate), max(0, weeks))
        return Int((Double(base) * factor).rounded(.down))
    }

    /// Pure gate shared by the app-side state machine and tests. An empty required
    /// set is never treated as complete, protecting a malformed catalog from an
    /// immediate rebirth.
    public static func rivalRebirthIsEligible(awaiting: Bool,
                                              requiredGoldKeys: Set<String>,
                                              earnedKeys: Set<String>) -> Bool {
        awaiting && !requiredGoldKeys.isEmpty && requiredGoldKeys.isSubset(of: earnedKeys)
    }

    /// The next cycle opens meaningfully above the user's current reading and rounds
    /// up to the same clean hundred used by the rival card.
    public static func rivalRebirthStartPL(userPL: Int, factor: Double) -> Int {
        Int((Double(max(0, userPL)) * max(1, factor) / 100).rounded(.up)) * 100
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

    /// The user's trailing mean weekly ΔPL from the trajectory, used only for race copy
    /// and trend UI. It never changes Vexeth's growth. Skips the opening week and the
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

// MARK: - Badge evaluation (keyed exactly as progression_config.json)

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
            return heavyDayState(def).grant
        case "twice_struck", "new_seam", "in_the_zone", "keystone":
            return balancedCycleState(def).grant
        case "standing_stone", "bedrock", "the_ascent", "atlas_age":
            return solidWeekState(def).grant
        case "peak_week":
            return peakWeek(def)
        case "high_bench":
            return highBenchState(def).grant
        case "atlas_month":
            return atlasMonth(def)
        case "ignition", "steady_flame", "chamber_resident", "kept_year":
            return nyraPresenceState(def).grant
        case "even_burn", "clockwork", "undimmed", "clockspire_engine":
            return nyraRhythmState(def).grant
        case "pilot_light", "long_vigil", "unbroken_cadence", "unbroken_year":
            return nyraReliabilityState(def).grant
        case "goal_getter":
            return nthCompletedGoal(def, threshold: def.params["threshold"] ?? 1) { _ in true }
        case "marksman":
            return nthCompletedGoal(def, threshold: def.params["threshold"] ?? 1) { $0.kind == .prTarget }
        case "bullseye":
            return bullseye(def)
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
        case "chain_reaction":
            return chainReaction(def)
        case "second_wind":
            return rebound(def, dropPercent: def.params["dropPercent"] ?? 5,
                           usesCorePower: false)
        case "phoenix":
            return rebound(def, dropPercent: def.params["dropPercent"] ?? 7,
                           usesCorePower: true)
        case "raised_bar":
            return raisedBarState(def).grant
        case "full_spectrum":
            return fullSpectrumState(def).grant
        case "true_north":
            return trueNorthState(def).grant
        case "unbowed":
            return unbowedState(def).grant
        case "held_course":
            return heldCourseState(def).grant
        case "polaris":
            return polarisState(def).grant
        case "range_warden":
            return rangeWardenState(def).grant
        case "unified_theory":
            return unifiedTheoryState(def).grant
        case "master_of_arms":
            return masterOfArmsState(def).grant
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
            let cycles = input.rivalCyclesCompleted
            if cycles >= (def.params["cycles"] ?? 1) { return BadgeProgress(fraction: 1) }
            // Before the first true final-form defeat, reveal depth is useful partial
            // progress: Form I = 0, Form II = 1/3, Form III = 2/3, defeat = 1.
            return BadgeProgress(fraction: Double(max(0, input.highestSeenRivalForm - 1)) / 3)
        case "singularity_witness":
            let target = Double(def.params["cycles"] ?? 2)
            return BadgeProgress(fraction: Double(input.rivalCyclesCompleted) / target)
        case "heavy_day":
            return BadgeProgress(fraction: heavyDayState(def).progress)
        case "twice_struck", "new_seam", "in_the_zone", "keystone":
            let state = balancedCycleState(def)
            return BadgeProgress(fraction: state.progress)
        case "standing_stone", "bedrock", "the_ascent", "atlas_age":
            let state = solidWeekState(def)
            return BadgeProgress(fraction: state.progress)
        case "peak_week":
            return BadgeProgress(fraction: peakWeekProgress(def))
        case "high_bench":
            return BadgeProgress(fraction: highBenchState(def).progress)
        case "atlas_month":
            return BadgeProgress(fraction: atlasMonthProgress(def))
        case "ignition", "steady_flame", "chamber_resident", "kept_year":
            let state = nyraPresenceState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "even_burn", "clockwork", "undimmed", "clockspire_engine":
            let state = nyraRhythmState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "pilot_light", "long_vigil", "unbroken_cadence", "unbroken_year":
            let state = nyraReliabilityState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "goal_getter":
            return ratio(Double(completedGoals.count), 1)
        case "marksman":
            return ratio(Double(completedGoals.filter { $0.kind == .prTarget }.count), 1)
        case "bullseye":
            return BadgeProgress(fraction: bullseyeState(def).progress)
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
        case "recovery_protocol":
            return BadgeProgress(fraction: recoveryProtocolState(def).progress)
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
        case "bounce_back":
            return BadgeProgress(fraction: bounceBackState(def).progress)
        case "chain_reaction":
            return BadgeProgress(fraction: chainReactionState(def).progress)
        case "raised_bar":
            return BadgeProgress(fraction: raisedBarState(def).progress)
        case "full_spectrum":
            return BadgeProgress(fraction: fullSpectrumState(def).progress)
        case "true_north":
            return BadgeProgress(fraction: trueNorthState(def).progress)
        case "unbowed":
            return BadgeProgress(fraction: unbowedState(def).progress)
        case "held_course":
            return BadgeProgress(fraction: heldCourseState(def).progress)
        case "polaris":
            return BadgeProgress(fraction: polarisState(def).progress)
        case "range_warden":
            return BadgeProgress(fraction: rangeWardenState(def).progress)
        case "unified_theory":
            return BadgeProgress(fraction: unifiedTheoryState(def).progress)
        case "master_of_arms":
            return BadgeProgress(fraction: masterOfArmsState(def).progress)
        case "second_wind":
            let rebound = reboundProgress(dropPercent: def.params["dropPercent"] ?? 5,
                                          usesCorePower: false)
            let history = Double(loggedWeekCount(upTo: asOf))
                / Double(def.params["historyWeeks"] ?? 8)
            return BadgeProgress(fraction: min(rebound, history))
        case "phoenix":
            let rebound = reboundProgress(dropPercent: def.params["dropPercent"] ?? 7,
                                          usesCorePower: true)
            let history = Double(loggedWeekCount(upTo: asOf))
                / Double(def.params["historyWeeks"] ?? 12)
            return BadgeProgress(fraction: min(rebound, history))
        // Perfect Form and Deload Discipline are binary feats.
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

    /// Heavy Day is a record for productive work per set, not a tonnage contest.
    /// The first ten qualifying workouts freeze exercise-by-exercise references.
    /// Later workouts are compared only with those same exercises; a newly added
    /// heavy compound is ignored, and adding more sets cannot raise an exercise's
    /// per-set score. This keeps the bronze win simple without making junk volume
    /// or a routine rename the optimal strategy.
    private func heavyDayState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let priorNeeded = max(1, def.params["priorSessions"] ?? 10)
        let sessions = qualifying
        let historyProgress = min(1, Double(sessions.count) / Double(priorNeeded))
        guard sessions.count > priorNeeded else {
            return ContractState(grant: nil, progress: 0.5 * historyProgress)
        }

        let byWorkout = Dictionary(grouping: analysis.effectiveSets, by: { $0.sample.workoutID })
        let baselineIDs = Set(sessions.prefix(priorNeeded).map { $0.workout.id })
        var baseline: [ExerciseWorkKey: ExerciseWork] = [:]
        for record in analysis.effectiveSets where baselineIDs.contains(record.sample.workoutID) {
            let key = ExerciseWorkKey(exerciseID: record.sample.exerciseID,
                                      muscle: record.sample.muscle)
            var value = baseline[key] ?? ExerciseWork()
            value.totalWork += productiveWork(record)
            value.setCount += 1
            value.dayKeys.insert(calendar.dateKey(for: record.sample.completedAt))
            baseline[key] = value
        }
        let references = baseline.filter {
            $0.value.dayKeys.count >= 2 && $0.value.workPerSet > 0
        }.mapValues(\.workPerSet)
        guard !references.isEmpty else {
            return ContractState(grant: nil, progress: 0.5 * historyProgress)
        }

        func score(for session: ProgressionEngine.Session) -> Double? {
            var work: [ExerciseWorkKey: ExerciseWork] = [:]
            for record in byWorkout[session.workout.id] ?? [] {
                let key = ExerciseWorkKey(exerciseID: record.sample.exerciseID,
                                          muscle: record.sample.muscle)
                guard references[key] != nil else { continue }
                var value = work[key] ?? ExerciseWork()
                value.totalWork += productiveWork(record)
                value.setCount += 1
                value.dayKeys.insert(session.dayKey)
                work[key] = value
            }
            let ratios = work.compactMap { key, value -> Double? in
                guard let reference = references[key], reference > 0 else { return nil }
                return value.workPerSet / reference
            }
            guard !ratios.isEmpty else { return nil }
            return ratios.reduce(0, +) / Double(ratios.count)
        }

        let openingScores = sessions.prefix(priorNeeded).compactMap(score)
        guard var record = openingScores.max(), record > 0 else {
            return ContractState(grant: nil, progress: 0.5 * historyProgress)
        }
        var bestReadiness = 0.0
        for session in sessions.dropFirst(priorNeeded) {
            guard let candidate = score(for: session) else { continue }
            bestReadiness = max(bestReadiness, candidate / record)
            if candidate > record {
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: session.endedAt,
                                      valueSnapshot: Int((candidate * 100).rounded()),
                                      workoutID: session.workout.id),
                    progress: 1)
            }
            record = max(record, candidate)
        }
        return ContractState(grant: nil,
                             progress: min(0.99, 0.5 + 0.5 * min(1, bestReadiness)))
    }

    private struct WeekVolume {
        let interval: DateInterval
        let tonnage: Double
        let lastDate: Date
        let workoutID: UUID?
    }

    /// Barok compares an exercise only with itself. A Smith squat becoming a
    /// barbell squat, or a lateral raise becoming a heavy press, therefore cannot
    /// create capacity out of a name/roster change. Rep credit matches the bounded
    /// Power-Level volume lane so high-rep work counts without scaling forever.
    private struct ExerciseWorkKey: Hashable {
        let exerciseID: UUID
        let muscle: Muscle
    }

    private struct ExerciseWork {
        var totalWork = 0.0
        var setCount = 0
        var dayKeys: Set<Int> = []

        var workPerSet: Double {
            setCount > 0 ? totalWork / Double(setCount) : 0
        }
    }

    private struct ExercisePair: Hashable {
        let first: UUID
        let second: UUID
        let muscle: Muscle

        init(_ lhs: ExerciseWorkKey, _ rhs: ExerciseWorkKey) {
            if lhs.exerciseID.uuidString < rhs.exerciseID.uuidString {
                first = lhs.exerciseID
                second = rhs.exerciseID
            } else {
                first = rhs.exerciseID
                second = lhs.exerciseID
            }
            muscle = lhs.muscle
        }
    }

    private func productiveWork(_ record: ProgressionEngine.EffectiveSetRecord) -> Double {
        let reps = ProgressionEngine.powerVolumeRepCredit(
            record.sample.reps, effectiveSet: config.effectiveSet)
        return Double(record.sample.weightGrams) * reps
    }

    private func exerciseWork(in interval: DateInterval) -> [ExerciseWorkKey: ExerciseWork] {
        var result: [ExerciseWorkKey: ExerciseWork] = [:]
        for record in verifiedRecords(in: interval) {
            let key = ExerciseWorkKey(exerciseID: record.sample.exerciseID,
                                      muscle: record.sample.muscle)
            var value = result[key] ?? ExerciseWork()
            value.totalWork += productiveWork(record)
            value.setCount += 1
            value.dayKeys.insert(calendar.dateKey(for: record.sample.completedAt))
            result[key] = value
        }
        return result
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

    private struct ContractState {
        let grant: BadgeGrant?
        let progress: Double
    }

    private func completedWeekVolumes() -> [WeekVolume] {
        weekVolumes(upTo: asOf).filter { $0.interval.end <= asOf.addingTimeInterval(0.001) }
    }

    /// Barok's balance and tenure lanes always use the user's CURRENT enabled
    /// scope. Disabled body parts pause their own requirement immediately and can
    /// never lower a counter that has already been banked.
    private var enabledBarokGroups: Set<Muscle> {
        input.trackedMuscleGroups.intersection(Muscle.volumeGroups)
    }

    private func barokRecords(in interval: DateInterval)
        -> [ProgressionEngine.EffectiveSetRecord] {
        let enabled = enabledBarokGroups
        return analysis.effectiveSets.filter {
            enabled.contains($0.sample.muscle)
                && $0.sample.completedAt >= interval.start
                && $0.sample.completedAt < interval.end
        }
    }

    /// Shared by every Barok scouter badge. After the two-week calibration gate,
    /// time is partitioned into non-overlapping 14-day cycles. A cycle is banked
    /// when every enabled group receives the requested number of working sets on
    /// two distinct days. Passing cycles accumulate forever; a missed cycle adds
    /// nothing but erases nothing.
    private func balancedCycleState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let target = max(1, def.params["cycles"] ?? 1)
        let historyWeeks = max(1, def.params["historyWeeks"] ?? 2)
        let cycleDays = max(1, def.params["cycleDays"] ?? 14)
        let minSetsPerDay = max(1, def.params["minSetsPerDay"] ?? 2)
        let minDays = max(1, def.params["minDays"] ?? 2)
        let enabled = enabledBarokGroups
        guard !enabled.isEmpty,
              let gate = sessionReachingLoggedWeeks(historyWeeks),
              let firstCycleStart = weekInterval(containing: gate.endedAt)?.end else {
            return ContractState(grant: nil, progress: 0)
        }

        func cycleReadiness(_ interval: DateInterval) -> (passes: Bool, fraction: Double,
                                                           workoutID: UUID?) {
            let records = barokRecords(in: interval)
            var setsByGroupAndDay: [Muscle: [Int: Int]] = [:]
            for record in records {
                let day = calendar.dateKey(for: record.sample.completedAt)
                setsByGroupAndDay[record.sample.muscle, default: [:]][day, default: 0] += 1
            }
            var readiness = 1.0
            for muscle in enabled {
                let qualifyingDays = setsByGroupAndDay[muscle, default: [:]].values
                    .count(where: { $0 >= minSetsPerDay })
                readiness = min(readiness,
                                Double(min(qualifyingDays, minDays)) / Double(minDays))
            }
            let lastWorkoutID = records.max {
                $0.sample.completedAt < $1.sample.completedAt
            }?.sample.workoutID
            return (readiness >= 1, min(1, readiness), lastWorkoutID)
        }

        var start = firstCycleStart
        var banked = 0
        while let end = calendar.date(byAdding: .day, value: cycleDays, to: start),
              end <= asOf.addingTimeInterval(0.001) {
            let interval = DateInterval(start: start, end: end)
            let state = cycleReadiness(interval)
            if state.passes {
                banked += 1
                if banked >= target {
                    return ContractState(
                        grant: BadgeGrant(key: def.key,
                                          earnedAt: end.addingTimeInterval(-0.001),
                                          valueSnapshot: banked,
                                          workoutID: state.workoutID),
                        progress: 1)
                }
            }
            start = end
        }

        var partial = 0.0
        if start <= asOf,
           let fullEnd = calendar.date(byAdding: .day, value: cycleDays, to: start) {
            let visibleEnd = min(fullEnd, asOf.addingTimeInterval(0.001))
            if visibleEnd > start {
                partial = min(0.99, cycleReadiness(
                    DateInterval(start: start, end: visibleEnd)).fraction)
            }
        }
        return ContractState(grant: nil,
                             progress: min(0.99, (Double(banked) + partial) / Double(target)))
    }

    /// Shared by every Barok realm badge. A Solid Week means two distinct training
    /// days and at least 80% of the median working-set count from the previous four
    /// active weeks. Weeks are cumulative rather than consecutive: rest, travel, or
    /// a missed week simply earns no credit. Extra work never earns extra weeks and
    /// there is no upper ceiling.
    private func solidWeekState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let target = max(1, def.params["weeks"] ?? 2)
        let baselineWeeks = max(1, def.params["baselineWeeks"] ?? 4)
        let minBaselineWeeks = max(1, def.params["minBaselineWeeks"] ?? 2)
        let minSessions = max(1, def.params["minSessions"] ?? 2)
        let floor = Double(def.params["setFloorPercent"] ?? 80) / 100
        guard !enabledBarokGroups.isEmpty else {
            return ContractState(grant: nil, progress: 0)
        }

        var activeSetCounts: [Double] = []
        var banked = 0
        for week in completedWeekVolumes() {
            let records = barokRecords(in: week.interval)
            let setCount = records.count
            let sessionCount = Set(records.map(\.sample.workoutID)).count
            if activeSetCounts.count >= minBaselineWeeks {
                let usual = median(Array(activeSetCounts.suffix(baselineWeeks)))
                let requiredSets = max(1, Int((usual * floor).rounded(.up)))
                if sessionCount >= minSessions, setCount >= requiredSets {
                    banked += 1
                    if banked >= target {
                        return ContractState(
                            grant: BadgeGrant(key: def.key, earnedAt: week.lastDate,
                                              valueSnapshot: banked,
                                              workoutID: week.workoutID),
                            progress: 1)
                    }
                }
            }
            if setCount > 0 { activeSetCounts.append(Double(setCount)) }
        }
        return ContractState(grant: nil,
                             progress: min(0.99, Double(banked) / Double(target)))
    }

    private func verifiedRecords(in interval: DateInterval)
        -> [ProgressionEngine.EffectiveSetRecord] {
        analysis.effectiveSets.filter {
            $0.sample.completedAt >= interval.start
                && $0.sample.completedAt < interval.end
                && ($0.verifiedAt ?? .distantFuture) < interval.end
        }
    }

    private func requiredStrengthBuckets(in interval: DateInterval) -> Set<Int> {
        Set(requiredGroups(in: interval).compactMap {
            ProgressionEngine.strengthBucketIndex(for: $0)
        })
    }

    private func bucketSetCounts(in interval: DateInterval) -> [Int: Int] {
        var counts: [Int: Int] = [:]
        for record in verifiedRecords(in: interval) {
            guard let bucket = ProgressionEngine.strengthBucketIndex(
                for: record.sample.muscle) else { continue }
            counts[bucket, default: 0] += 1
        }
        return counts
    }

    private func bucketBestE1RM(in interval: DateInterval) -> [Int: Int] {
        var best: [Int: Int] = [:]
        for record in verifiedRecords(in: interval) {
            guard let bucket = ProgressionEngine.strengthBucketIndex(
                for: record.sample.muscle) else { continue }
            best[bucket] = max(best[bucket] ?? 0, record.e1RMGrams)
        }
        return best
    }

    private func weekIsVacation(_ week: WeekVolume) -> Bool {
        input.declaredVacationWeekKeys.contains(calendar.isoWeekKey(for: week.interval.start))
    }

    // MARK: Approved catalog contracts — Gold

    /// Raise the Bar — the user explicitly names a weekly volume target at least ten
    /// percent above a frozen eight-week norm, after sixteen logged history weeks,
    /// then lives at that standard in eight of the next ten completed weeks.
    private func raisedBarState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let historyNeeded = max(1, def.params["historyWeeks"] ?? 16)
        let baselineWeeks = max(1, def.params["baselineWeeks"] ?? 8)
        let raiseFraction = 1 + Double(def.params["raisePercent"] ?? 10) / 100
        let hitWeeks = max(1, def.params["hitWeeks"] ?? 8)
        let windowWeeks = max(hitWeeks, def.params["windowWeeks"] ?? 10)
        let weeks = completedWeekVolumes()
        var bestProgress = min(1, Double(loggedWeekCount(upTo: asOf)) / Double(historyNeeded))

        let goals = input.goals.filter { $0.kind == .volumeTarget && $0.createdAt <= asOf }
            .sorted {
                if $0.createdAt != $1.createdAt { return $0.createdAt < $1.createdAt }
                return $0.id.uuidString < $1.id.uuidString
            }
        for goal in goals {
            let prior = weeks.filter { $0.interval.end <= goal.createdAt && $0.tonnage > 0 }
            guard prior.count >= historyNeeded else { continue }
            let baselineRows = Array(prior.suffix(baselineWeeks))
            guard baselineRows.count == baselineWeeks else { continue }
            let baseline = median(baselineRows.map(\.tonnage))
            guard baseline > 0 else { continue }
            // Goal values are integer gram-reps; round the percentage threshold back
            // to that same unit so floating-point dust cannot turn exact +10% into a miss.
            let requiredTarget = max(1, Int((baseline * raiseFraction).rounded()))
            let targetProgress = Double(goal.targetValue) / Double(requiredTarget)
            guard targetProgress >= 1 else {
                bestProgress = max(bestProgress, min(0.99, targetProgress))
                continue
            }
            guard let declarationWeek = weekInterval(containing: goal.createdAt) else { continue }
            let delivery = Array(weeks.filter { $0.interval.start >= declarationWeek.end }
                .prefix(windowWeeks))
            var hits = 0
            for week in delivery {
                if week.tonnage >= Double(goal.targetValue) { hits += 1 }
                bestProgress = max(bestProgress,
                    min(targetProgress, Double(hits) / Double(hitWeeks)))
                if hits >= hitWeeks {
                    return ContractState(
                        grant: BadgeGrant(key: def.key, earnedAt: week.lastDate,
                                          valueSnapshot: hits, workoutID: week.workoutID),
                        progress: 1)
                }
            }
        }
        return ContractState(grant: nil, progress: min(1, bestProgress))
    }

    private struct SpectrumBaseline {
        let medianReps: Double
        let bestE1RM: Int
    }

    private func spectrumScore(start: Date, end: Date,
                               def: ProgressionConfig.BadgeDef) -> Double {
        let interval = DateInterval(start: start, end: end)
        let required = requiredGroups(in: interval)
        guard !required.isEmpty else { return 0 }
        let baselineDays = max(1, def.params["baselineDays"] ?? 2)
        let prior = analysis.effectiveSets.filter {
            $0.sample.completedAt < start && ($0.verifiedAt ?? .distantFuture) <= start
        }
        var baselines: [UUID: SpectrumBaseline] = [:]
        for (exerciseID, records) in Dictionary(grouping: prior, by: { $0.sample.exerciseID }) {
            let days = Set(records.map { calendar.dateKey(for: $0.sample.completedAt) })
            guard days.count >= baselineDays else { continue }
            baselines[exerciseID] = SpectrumBaseline(
                medianReps: median(records.map { Double($0.sample.reps) }),
                bestE1RM: records.map(\.e1RMGrams).max() ?? 0)
        }

        let heavyRepFraction = Double(def.params["heavyRepPercent"] ?? 80) / 100
        let heavyLoadFraction = Double(def.params["heavyIntensityPercent"] ?? 80) / 100
        let volumeRepFraction = Double(def.params["volumeRepPercent"] ?? 120) / 100
        let volumeLoadFraction = Double(def.params["volumeIntensityPercent"] ?? 40) / 100
        let daysPerZone = max(1, def.params["daysPerZone"] ?? 2)
        var heavyDays: [Muscle: Set<Int>] = [:]
        var volumeDays: [Muscle: Set<Int>] = [:]
        for record in verifiedRecords(in: interval) {
            guard required.contains(record.sample.muscle),
                  let baseline = baselines[record.sample.exerciseID],
                  baseline.bestE1RM > 0 else { continue }
            let day = calendar.dateKey(for: record.sample.completedAt)
            if Double(record.sample.reps) <= baseline.medianReps * heavyRepFraction,
               Double(record.e1RMGrams) >= Double(baseline.bestE1RM) * heavyLoadFraction {
                heavyDays[record.sample.muscle, default: []].insert(day)
            }
            if Double(record.sample.reps) >= baseline.medianReps * volumeRepFraction,
               Double(record.e1RMGrams) >= Double(baseline.bestE1RM) * volumeLoadFraction {
                volumeDays[record.sample.muscle, default: []].insert(day)
            }
        }
        let filled = required.reduce(0.0) { total, muscle in
            total
                + min(1, Double(heavyDays[muscle]?.count ?? 0) / Double(daysPerZone))
                + min(1, Double(volumeDays[muscle]?.count ?? 0) / Double(daysPerZone))
        }
        return filled / Double(required.count * 2)
    }

    /// Full Spectrum — movement-relative loading bands avoid punishing high-rep
    /// accessories or calisthenics and scope the matrix to the groups the user keeps.
    private func fullSpectrumState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let windowWeeks = max(1, def.params["windowWeeks"] ?? 16)
        let weeks = completedWeekVolumes()
        guard !weeks.isEmpty else { return ContractState(grant: nil, progress: 0) }
        var best = 0.0
        if weeks.count >= windowWeeks {
            for endIndex in (windowWeeks - 1)..<weeks.count {
                let startIndex = endIndex - windowWeeks + 1
                let score = spectrumScore(start: weeks[startIndex].interval.start,
                                          end: weeks[endIndex].interval.end, def: def)
                best = max(best, score)
                if score >= 1 {
                    return ContractState(
                        grant: BadgeGrant(key: def.key, earnedAt: weeks[endIndex].lastDate,
                                          valueSnapshot: requiredGroups(in: DateInterval(
                                            start: weeks[startIndex].interval.start,
                                            end: weeks[endIndex].interval.end)).count,
                                          workoutID: weeks[endIndex].workoutID),
                        progress: 1)
                }
            }
        }
        let latestStart = weeks[max(0, weeks.count - windowWeeks)].interval.start
        let liveScore = spectrumScore(start: latestStart, end: weeks.last!.interval.end, def: def)
        let maturity = min(1, Double(weeks.count) / Double(windowWeeks))
        return ContractState(grant: nil, progress: max(best, min(liveScore, maturity)))
    }

    /// True North — enabled strength regions are measured against references frozen
    /// before each 24-week voyage. Two declared vacation weeks can shield misses.
    private func trueNorthState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let windowWeeks = max(1, def.params["windowWeeks"] ?? 24)
        let weeksRequired = max(1, def.params["weeksRequired"] ?? 20)
        let shields = max(0, def.params["shieldWeeks"] ?? 2)
        let referenceDays = max(1, def.params["referenceDays"] ?? 90)
        let holdFraction = Double(def.params["holdPercent"] ?? 90) / 100
        let weeks = completedWeekVolumes()
        guard !weeks.isEmpty else { return ContractState(grant: nil, progress: 0) }
        var best = min(1, Double(weeks.count) / Double(windowWeeks)) * 0.25
        guard weeks.count >= windowWeeks else {
            return ContractState(grant: nil, progress: best)
        }
        for endIndex in (windowWeeks - 1)..<weeks.count {
            let startIndex = endIndex - windowWeeks + 1
            let start = weeks[startIndex].interval.start
            let end = weeks[endIndex].interval.end
            let required = requiredStrengthBuckets(in: DateInterval(start: start, end: end))
            guard !required.isEmpty,
                  let referenceStart = calendar.date(byAdding: .day, value: -referenceDays,
                                                     to: start) else { continue }
            let reference = bucketBestE1RM(in: DateInterval(start: referenceStart, end: start))
            let covered = required.filter { (reference[$0] ?? 0) > 0 }
            let referenceProgress = Double(covered.count) / Double(required.count)
            guard covered.count == required.count else {
                best = max(best, referenceProgress * 0.5)
                continue
            }
            var passes = 0
            var shielded = 0
            for week in weeks[startIndex...endIndex] {
                let weekly = bucketBestE1RM(in: week.interval)
                let holds = required.allSatisfy {
                    Double(weekly[$0] ?? 0) >= Double(reference[$0] ?? 0) * holdFraction
                }
                if holds {
                    passes += 1
                } else if weekIsVacation(week), shielded < shields {
                    shielded += 1
                }
            }
            let credited = passes + shielded
            best = max(best, min(referenceProgress,
                                 Double(credited) / Double(weeksRequired)))
            if credited >= weeksRequired {
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: weeks[endIndex].lastDate,
                                      valueSnapshot: passes,
                                      workoutID: weeks[endIndex].workoutID),
                    progress: 1)
            }
        }
        return ContractState(grant: nil, progress: min(1, best))
    }

    /// Unbowed — no adversity is required. If a low week occurs naturally, it must be
    /// answered within two weeks; the completed span must also finish above its start.
    private func unbowedState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let spanWeeks = max(1, def.params["spanWeeks"] ?? 32)
        let medianWeeks = max(1, def.params["medianWeeks"] ?? 8)
        let dipFraction = Double(def.params["dipPercent"] ?? 80) / 100
        let answerWeeks = max(1, def.params["answerWeeks"] ?? 2)
        let finishBlock = max(1, def.params["finishBlockWeeks"] ?? 4)
        let finishFraction = Double(def.params["finishPercent"] ?? 101) / 100
        let weeks = completedWeekVolumes()
        guard !weeks.isEmpty else { return ContractState(grant: nil, progress: 0) }
        var best = min(1, Double(weeks.count) / Double(spanWeeks)) * 0.25
        guard weeks.count >= spanWeeks + medianWeeks else {
            return ContractState(grant: nil, progress: best)
        }
        for endIndex in (spanWeeks + medianWeeks - 1)..<weeks.count {
            let startIndex = endIndex - spanWeeks + 1
            var dips = 0
            var answered = 0
            var valid = true
            for index in startIndex...endIndex {
                let priorActive = weeks[..<index].filter { $0.tonnage > 0 }.suffix(medianWeeks)
                guard priorActive.count == medianWeeks else { valid = false; break }
                let baseline = median(priorActive.map(\.tonnage))
                guard baseline > 0 else { valid = false; break }
                if weeks[index].tonnage <= baseline * dipFraction {
                    dips += 1
                    let responseEnd = min(endIndex, index + answerWeeks)
                    guard index < responseEnd else { valid = false; break }
                    let didAnswer = weeks[(index + 1)...responseEnd]
                        .contains { $0.tonnage >= baseline }
                    if didAnswer { answered += 1 } else { valid = false; break }
                }
            }
            let opening = weeks[startIndex..<min(endIndex + 1, startIndex + finishBlock)]
                .map(\.tonnage)
            let closingStart = max(startIndex, endIndex - finishBlock + 1)
            let closing = weeks[closingStart...endIndex].map(\.tonnage)
            let openingMean = opening.reduce(0, +) / Double(max(1, opening.count))
            let closingMean = closing.reduce(0, +) / Double(max(1, closing.count))
            let finishProgress = openingMean > 0
                ? closingMean / (openingMean * finishFraction) : 0
            let answerProgress = dips == 0 ? 1 : Double(answered) / Double(dips)
            best = max(best, min(answerProgress, finishProgress))
            if valid, finishProgress >= 1 {
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: weeks[endIndex].lastDate,
                                      valueSnapshot: answered,
                                      workoutID: weeks[endIndex].workoutID),
                    progress: 1)
            }
        }
        return ContractState(grant: nil, progress: min(1, best))
    }

    private struct PhaseChapter {
        let phase: TrainingPhase
        let weeks: [WeekVolume]
    }

    /// Active weeks stay in one chapter until a workout is stamped with a different
    /// phase. Empty and declared-vacation weeks pause the active-week count; they do
    /// not manufacture tenure and they do not rewrite the phase of surrounding work.
    private func phaseChapters() -> [PhaseChapter] {
        let weeks = completedWeekVolumes()
        var chapters: [PhaseChapter] = []
        var currentPhase: TrainingPhase?
        var currentWeeks: [WeekVolume] = []
        func flush() {
            if let phase = currentPhase, !currentWeeks.isEmpty {
                chapters.append(PhaseChapter(phase: phase, weeks: currentWeeks))
            }
            currentPhase = nil
            currentWeeks = []
        }
        for week in weeks {
            let ordinal = ProgressionEngine.weekOrdinal(week.interval.start, calendar: calendar)
            let phases = Set((qualPerWeek[ordinal] ?? []).map { $0.workout.phase })
            guard phases.count == 1, let phase = phases.first else {
                if phases.count > 1 { flush() }
                continue
            }
            if currentPhase != nil, currentPhase != phase { flush() }
            currentPhase = phase
            currentWeeks.append(week)
        }
        flush()
        return chapters
    }

    private func medianBucketDose(over weeks: [WeekVolume],
                                  required: Set<Int>) -> [Int: Double] {
        var result: [Int: Double] = [:]
        for bucket in required {
            result[bucket] = median(weeks.map { Double(bucketSetCounts(in: $0.interval)[bucket] ?? 0) })
        }
        return result
    }

    private func doseHolds(phase: TrainingPhase, current: [Int: Int],
                           baseline: [Int: Double], required: Set<Int>,
                           def: ProgressionConfig.BadgeDef) -> Bool {
        required.allSatisfy { bucket in
            guard let reference = baseline[bucket], reference > 0 else { return false }
            let ratio = Double(current[bucket] ?? 0) / reference * 100
            switch phase {
            case .cutting:
                return ratio >= Double(def.params["cutFloorPercent"] ?? 80)
            case .maintaining:
                return ratio >= Double(def.params["maintainFloorPercent"] ?? 80)
                    && ratio <= Double(def.params["maintainCeilingPercent"] ?? 120)
            case .bulking:
                return ratio >= Double(def.params["bulkFloorPercent"] ?? 100)
            }
        }
    }

    /// Held Course — after every enabled strength region has an eight-active-week
    /// baseline, hold one phase for 24 active weeks and keep at least 16 on dose.
    private func heldCourseState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let baselineWeeks = max(1, def.params["baselineActiveWeeks"] ?? 8)
        let chapterWeeks = max(1, def.params["chapterWeeks"] ?? 24)
        let keelWeeks = max(1, def.params["keelWeeks"] ?? 16)
        let maxConsecutive = max(0, def.params["maxConsecutiveMisses"] ?? 1)
        var best = 0.0
        for chapter in phaseChapters() {
            guard chapter.weeks.count > baselineWeeks else {
                best = max(best, Double(chapter.weeks.count)
                    / Double(baselineWeeks + chapterWeeks) * 0.25)
                continue
            }
            let baselineRows = Array(chapter.weeks.prefix(baselineWeeks))
            let chapterInterval = DateInterval(start: baselineRows.first!.interval.start,
                                               end: chapter.weeks.last!.interval.end)
            let required = requiredStrengthBuckets(in: chapterInterval)
            guard !required.isEmpty else { continue }
            let baseline = medianBucketDose(over: baselineRows, required: required)
            let referenceCoverage = Double(required.filter { (baseline[$0] ?? 0) > 0 }.count)
                / Double(required.count)
            guard referenceCoverage >= 1 else {
                best = max(best, referenceCoverage * 0.25)
                continue
            }
            let trial = Array(chapter.weeks.dropFirst(baselineWeeks))
            let latest = Array(trial.suffix(min(chapterWeeks, trial.count)))
            var latestPasses = 0
            var latestConsecutive = 0
            var latestValid = true
            for week in latest {
                let pass = doseHolds(phase: chapter.phase,
                                     current: bucketSetCounts(in: week.interval),
                                     baseline: baseline, required: required, def: def)
                if pass {
                    latestPasses += 1
                    latestConsecutive = 0
                } else {
                    latestConsecutive += 1
                    if latestConsecutive > maxConsecutive { latestValid = false }
                }
            }
            let liveProgress = min(Double(latest.count) / Double(chapterWeeks),
                                   Double(latestPasses) / Double(keelWeeks))
            best = max(best, latestValid ? liveProgress : liveProgress * 0.75)

            guard trial.count >= chapterWeeks else { continue }
            for endIndex in (chapterWeeks - 1)..<trial.count {
                let startIndex = endIndex - chapterWeeks + 1
                var passes = 0
                var misses = 0
                var valid = true
                for week in trial[startIndex...endIndex] {
                    if doseHolds(phase: chapter.phase,
                                 current: bucketSetCounts(in: week.interval),
                                 baseline: baseline, required: required, def: def) {
                        passes += 1
                        misses = 0
                    } else {
                        misses += 1
                        if misses > maxConsecutive { valid = false; break }
                    }
                }
                if valid, passes >= keelWeeks {
                    let week = trial[endIndex]
                    return ContractState(
                        grant: BadgeGrant(key: def.key, earnedAt: week.lastDate,
                                          valueSnapshot: passes, workoutID: week.workoutID),
                        progress: 1)
                }
            }
        }
        return ContractState(grant: nil, progress: min(1, best))
    }

    private func bucketMedianE1RM(in interval: DateInterval) -> [Int: Double] {
        let grouped = Dictionary(grouping: verifiedRecords(in: interval)) { record in
            ProgressionEngine.strengthBucketIndex(for: record.sample.muscle)
        }
        var result: [Int: Double] = [:]
        for (bucket, records) in grouped {
            guard let bucket else { continue }
            result[bucket] = median(records.map { Double($0.e1RMGrams) })
        }
        return result
    }

    private func frozenQuarterDose(reference: DateInterval,
                                   required: Set<Int>) -> [Int: Double] {
        let starts = ProgressionEngine.weekStarts(
            from: reference.start, upToWeekContaining: reference.end,
            calendar: calendar, includeFinal: false)
        let rows = starts.compactMap { start -> WeekVolume? in
            guard let interval = weekInterval(containing: start) else { return nil }
            return WeekVolume(interval: interval,
                              tonnage: Double(verifiedTonnageGrams(in: interval)),
                              lastDate: interval.end, workoutID: nil)
        }
        return medianBucketDose(over: rows, required: required)
    }

    /// Polaris — a 44-active-week phase window, with the dose, working-weight, and
    /// regional-strength references frozen every 13 active weeks. Forty must pass,
    /// at most four may miss, and misses cannot be consecutive.
    private func polarisState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let baselineWeeks = max(1, def.params["baselineActiveWeeks"] ?? 12)
        let windowWeeks = max(1, def.params["windowWeeks"] ?? 44)
        let weeksRequired = max(1, def.params["weeksRequired"] ?? 40)
        let shieldWeeks = max(0, def.params["shieldWeeks"] ?? 4)
        let referenceDays = max(1, def.params["referenceDays"] ?? 90)
        let quarterWeeks = max(1, def.params["quarterWeeks"] ?? 13)
        let strengthFloor = Double(def.params["strengthHoldPercent"] ?? 90) / 100
        let workingFloor = Double(def.params["workingHoldPercent"] ?? 90) / 100
        let doseFloor = Double(def.params["doseFloorPercent"] ?? 80) / 100
        let doseCeiling = Double(def.params["doseCeilingPercent"] ?? 120) / 100
        var best = 0.0

        for chapter in phaseChapters() {
            guard chapter.weeks.count > baselineWeeks else { continue }
            let trial = Array(chapter.weeks.dropFirst(baselineWeeks))
            let liveCount = min(windowWeeks, trial.count)
            best = max(best, Double(liveCount) / Double(windowWeeks) * 0.25)
            guard trial.count >= windowWeeks else { continue }

            for endIndex in (windowWeeks - 1)..<trial.count {
                let startIndex = endIndex - windowWeeks + 1
                let candidate = Array(trial[startIndex...endIndex])
                let candidateInterval = DateInterval(start: candidate.first!.interval.start,
                                                     end: candidate.last!.interval.end)
                let required = requiredStrengthBuckets(in: candidateInterval)
                guard !required.isEmpty else { continue }
                var passes = 0
                var failures = 0
                var consecutiveFailures = 0
                var valid = true

                for localIndex in candidate.indices {
                    let quarterIndex = localIndex / quarterWeeks
                    let quarterStartIndex = quarterIndex * quarterWeeks
                    let quarterStart = candidate[quarterStartIndex].interval.start
                    guard let referenceStart = calendar.date(byAdding: .day,
                        value: -referenceDays, to: quarterStart) else { valid = false; break }
                    let referenceInterval = DateInterval(start: referenceStart, end: quarterStart)
                    let referenceBest = bucketBestE1RM(in: referenceInterval)
                    let referenceWorking = bucketMedianE1RM(in: referenceInterval)
                    let referenceDose = frozenQuarterDose(reference: referenceInterval,
                                                          required: required)
                    let week = candidate[localIndex]
                    let weeklyBest = bucketBestE1RM(in: week.interval)
                    let weeklyWorking = bucketMedianE1RM(in: week.interval)
                    let weeklyDose = bucketSetCounts(in: week.interval)
                    let holds = required.allSatisfy { bucket in
                        guard let bestReference = referenceBest[bucket], bestReference > 0,
                              let workingReference = referenceWorking[bucket], workingReference > 0,
                              let doseReference = referenceDose[bucket], doseReference > 0 else {
                            return false
                        }
                        let doseRatio = Double(weeklyDose[bucket] ?? 0) / doseReference
                        return Double(weeklyBest[bucket] ?? 0) >= Double(bestReference) * strengthFloor
                            && (weeklyWorking[bucket] ?? 0) >= workingReference * workingFloor
                            && doseRatio >= doseFloor && doseRatio <= doseCeiling
                    }
                    if holds {
                        passes += 1
                        consecutiveFailures = 0
                    } else {
                        failures += 1
                        consecutiveFailures += 1
                        if failures > shieldWeeks || consecutiveFailures > 1 {
                            valid = false
                            break
                        }
                    }
                }
                best = max(best, Double(passes) / Double(weeksRequired))
                if valid, passes >= weeksRequired {
                    let week = candidate.last!
                    return ContractState(
                        grant: BadgeGrant(key: def.key, earnedAt: week.lastDate,
                                          valueSnapshot: passes, workoutID: week.workoutID),
                        progress: 1)
                }
            }
        }
        return ContractState(grant: nil, progress: min(1, best))
    }

    private struct MonthSlice {
        let interval: DateInterval
    }

    private func completedMonths(from firstDate: Date) -> [MonthSlice] {
        guard var interval = calendar.dateInterval(of: .month, for: firstDate) else { return [] }
        var months: [MonthSlice] = []
        while interval.end <= asOf.addingTimeInterval(0.001) {
            months.append(MonthSlice(interval: interval))
            guard let next = calendar.date(byAdding: .month, value: 1, to: interval.start),
                  let nextInterval = calendar.dateInterval(of: .month, for: next) else { break }
            interval = nextInterval
        }
        return months
    }

    private func goalBucket(_ goal: GoalSample) -> Int? {
        guard let exerciseID = goal.exerciseID else { return nil }
        let prior = analysis.effectiveSets.filter {
            $0.sample.exerciseID == exerciseID
                && $0.sample.completedAt < goal.createdAt
                && ($0.verifiedAt ?? .distantFuture) <= goal.createdAt
        }
        let muscle = prior.last?.sample.muscle
            ?? hardSets.last(where: {
                $0.exerciseID == exerciseID && $0.completedAt <= (goal.completedAt ?? asOf)
            })?.muscle
        return muscle.flatMap(ProgressionEngine.strengthBucketIndex)
    }

    private func precisionLanding(_ goal: GoalSample, landingPercent: Int) -> Bool {
        guard let exerciseID = goal.exerciseID, let completedAt = goal.completedAt,
              completedAt <= asOf else { return false }
        let crossing = analysis.effectiveSets.filter {
            guard $0.sample.exerciseID == exerciseID,
                  $0.sample.completedAt >= goal.createdAt,
                  let verifiedAt = $0.verifiedAt else { return false }
            let activation = max($0.sample.completedAt, verifiedAt)
            return activation <= completedAt && $0.e1RMGrams >= goal.targetValue
        }.min {
            let lhs = max($0.sample.completedAt, $0.verifiedAt ?? .distantFuture)
            let rhs = max($1.sample.completedAt, $1.verifiedAt ?? .distantFuture)
            return lhs < rhs
        }
        guard let crossing else { return false }
        let ceiling = Double(goal.targetValue) * (1 + Double(landingPercent) / 100)
        return Double(crossing.e1RMGrams) <= ceiling
    }

    private func monthActiveUnderCall(_ month: MonthSlice, goals: [GoalSample],
                                      trainingDays: Int) -> Bool {
        let days = Set(qualifying.compactMap { session -> Int? in
            let date = session.workout.startedAt
            guard date >= month.interval.start, date < month.interval.end else { return nil }
            let hasOpenCall = goals.contains { goal in
                let close = goal.completedAt ?? goal.endDate ?? asOf.addingTimeInterval(0.001)
                return goal.createdAt <= date && date <= close
            }
            return hasOpenCall ? session.dayKey : nil
        })
        return days.count >= trainingDays
    }

    /// Range Warden — a full 24-month window with 18 active months under a called
    /// target, complete enabled-region coverage, and three first crossings within 5%.
    private func rangeWardenState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let goals = input.goals.filter {
            $0.kind == .prTarget && $0.exerciseID != nil && $0.createdAt <= asOf
        }.sorted { $0.createdAt < $1.createdAt }
        guard let first = goals.first else { return ContractState(grant: nil, progress: 0) }
        let windowMonths = max(1, def.params["windowMonths"] ?? 24)
        let activeNeeded = max(1, def.params["activeMonthsRequired"] ?? 18)
        let trainingDays = max(1, def.params["trainingDaysPerMonth"] ?? 2)
        let precisionNeeded = max(1, def.params["precisionCalls"] ?? 3)
        let landingPercent = max(0, def.params["landingPercent"] ?? 5)
        let months = completedMonths(from: first.createdAt)
        guard !months.isEmpty else { return ContractState(grant: nil, progress: 0) }
        var best = min(1, Double(months.count) / Double(windowMonths)) * 0.25

        let windowStarts: [Int] = months.count >= windowMonths
            ? Array(0...(months.count - windowMonths)) : [0]
        for startIndex in windowStarts {
            let endIndex = min(months.count - 1, startIndex + windowMonths - 1)
            let slice = Array(months[startIndex...endIndex])
            let interval = DateInterval(start: slice.first!.interval.start,
                                        end: slice.last!.interval.end)
            let active = slice.count {
                monthActiveUnderCall($0, goals: goals, trainingDays: trainingDays)
            }
            let delivered = goals.filter {
                guard let date = $0.completedAt else { return false }
                return date >= interval.start && date < interval.end
            }
            let covered = Set(delivered.compactMap(goalBucket))
            let required = requiredStrengthBuckets(in: interval)
            let coverage = required.isEmpty ? 0
                : Double(covered.intersection(required).count) / Double(required.count)
            let precise = delivered.count {
                precisionLanding($0, landingPercent: landingPercent)
            }
            let maturity = Double(slice.count) / Double(windowMonths)
            let score = min(maturity,
                            Double(active) / Double(activeNeeded),
                            coverage,
                            Double(precise) / Double(precisionNeeded))
            best = max(best, score)
            if slice.count == windowMonths, active >= activeNeeded,
               !required.isEmpty, covered.isSuperset(of: required), precise >= precisionNeeded {
                let earnedAt = slice.last!.interval.end.addingTimeInterval(-0.001)
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: earnedAt,
                                      valueSnapshot: active), progress: 1)
            }
        }
        return ContractState(grant: nil, progress: min(1, best))
    }

    private func trailingActiveMedian(before index: Int, weeks: [WeekVolume],
                                      count: Int) -> Double {
        guard index > 0 else { return 0 }
        return median(weeks[..<index].filter { $0.tonnage > 0 }.suffix(count).map(\.tonnage))
    }

    /// Unified Theory uses independent, visible quotas. One noisy week can cost one
    /// quota unit, but it cannot erase the other evidence already banked in the block.
    private func unifiedTheoryState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let windowWeeks = max(1, def.params["windowWeeks"] ?? 32)
        let planRestNeeded = max(1, def.params["planRestWeeks"] ?? 26)
        let stableNeeded = max(1, def.params["stableVolumeWeeks"] ?? 24)
        let returnNeeded = max(1, def.params["strongReturnWeeks"] ?? 10)
        let backoffNeeded = max(1, def.params["backoffCycles"] ?? 1)
        let stableFloor = Double(def.params["stableFloorPercent"] ?? 75) / 100
        let stableCeiling = Double(def.params["stableCeilingPercent"] ?? 125) / 100
        let backoffFloor = Double(def.params["backoffFloorPercent"] ?? 40) / 100
        let backoffCeiling = Double(def.params["backoffCeilingPercent"] ?? 60) / 100
        let backoffSessions = max(1, def.params["backoffSessions"] ?? 2)
        let weeks = completedWeekVolumes()
        guard !weeks.isEmpty else { return ContractState(grant: nil, progress: 0) }
        var best = min(1, Double(weeks.count) / Double(windowWeeks)) * 0.2
        guard weeks.count >= windowWeeks else { return ContractState(grant: nil, progress: best) }

        for endIndex in (windowWeeks - 1)..<weeks.count {
            let startIndex = endIndex - windowWeeks + 1
            var planRest = 0
            var stable = 0
            var strongReturns = 0
            var backoffs = 0
            for index in startIndex...endIndex {
                let week = weeks[index]
                let ordinal = ProgressionEngine.weekOrdinal(week.interval.start, calendar: calendar)
                let trainingDayCount = qualDaysPerWeek[ordinal]?.count ?? 0
                if onPlan(week.interval.start), trainingDayCount <= 6 { planRest += 1 }

                let baseline = trailingActiveMedian(before: index, weeks: weeks, count: 4)
                if baseline > 0, week.tonnage >= baseline * stableFloor,
                   week.tonnage <= baseline * stableCeiling { stable += 1 }

                if (qualPerWeek[ordinal] ?? []).contains(where: {
                    $0.workout.isRestedSurge && netPositive[$0.workout.id] == true
                }) { strongReturns += 1 }

                let key = calendar.isoWeekKey(for: week.interval.start)
                if input.declaredDeloadWeekKeys.contains(key), baseline > 0,
                   trainingDayCount >= backoffSessions,
                   week.tonnage >= baseline * backoffFloor,
                   week.tonnage <= baseline * backoffCeiling { backoffs += 1 }
            }
            let score = min(Double(planRest) / Double(planRestNeeded),
                            Double(stable) / Double(stableNeeded),
                            Double(strongReturns) / Double(returnNeeded),
                            Double(backoffs) / Double(backoffNeeded))
            best = max(best, score)
            if planRest >= planRestNeeded, stable >= stableNeeded,
               strongReturns >= returnNeeded, backoffs >= backoffNeeded {
                let week = weeks[endIndex]
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: week.lastDate,
                                      valueSnapshot: planRest, workoutID: week.workoutID),
                    progress: 1)
            }
        }
        return ContractState(grant: nil, progress: min(1, best))
    }

    private func masterOfArmsPass(at close: Date,
                                  def: ProgressionConfig.BadgeDef) -> Bool {
        let lookbackDays = max(1, def.params["lookbackDays"] ?? 84)
        let freshnessDays = max(1, def.params["freshnessDays"] ?? 21)
        let balanceDays = max(1, def.params["balanceDays"] ?? 28)
        let balanceFraction = Double(def.params["balancePercent"] ?? 40) / 100
        let exercisesPerGroup = max(1, def.params["exercisesPerGroup"] ?? 2)
        let minimumBreadth = max(1, def.params["minimumBreadth"] ?? 12)
        let breadthPerGroup = max(1, def.params["breadthPerGroup"] ?? 2)
        let exerciseDays = max(1, def.params["exerciseDays"] ?? 2)
        guard let start = calendar.date(byAdding: .day, value: -lookbackDays, to: close),
              let freshStart = calendar.date(byAdding: .day, value: -freshnessDays, to: close),
              let balanceStart = calendar.date(byAdding: .day, value: -balanceDays, to: close)
        else { return false }
        let interval = DateInterval(start: start, end: close)
        let required = requiredGroups(in: interval)
        guard !required.isEmpty else { return false }
        let records = verifiedRecords(in: interval).filter { required.contains($0.sample.muscle) }

        let fresh = Set(records.lazy.filter { $0.sample.completedAt >= freshStart }
            .map { $0.sample.muscle })
        guard fresh.isSuperset(of: required) else { return false }

        var balanceCounts: [Muscle: Int] = [:]
        for record in records where record.sample.completedAt >= balanceStart {
            balanceCounts[record.sample.muscle, default: 0] += 1
        }
        let strongest = required.map { balanceCounts[$0] ?? 0 }.max() ?? 0
        guard strongest > 0, required.allSatisfy({
            Double(balanceCounts[$0] ?? 0) >= Double(strongest) * balanceFraction
        }) else { return false }

        let exerciseDayMap = Dictionary(grouping: records, by: { $0.sample.exerciseID })
            .mapValues { Set($0.map { calendar.dateKey(for: $0.sample.completedAt) }) }
        let matureExercises = Set(exerciseDayMap.filter { $0.value.count >= exerciseDays }.keys)
        let breadthTarget = max(minimumBreadth, breadthPerGroup * required.count)
        guard matureExercises.count >= breadthTarget else { return false }

        for muscle in required {
            let movements = Set(records.lazy.filter {
                $0.sample.muscle == muscle && matureExercises.contains($0.sample.exerciseID)
            }.map { $0.sample.exerciseID })
            if movements.count < exercisesPerGroup { return false }
        }
        return true
    }

    /// Master of Arms — balance, multiple angles, 21-day freshness, and plan-sized
    /// breadth must coexist in ten of twelve weekly closes.
    private func masterOfArmsState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let windowWeeks = max(1, def.params["windowWeeks"] ?? 12)
        let weeksRequired = max(1, def.params["weeksRequired"] ?? 10)
        let weeks = completedWeekVolumes()
        guard !weeks.isEmpty else { return ContractState(grant: nil, progress: 0) }
        let passes = weeks.map { masterOfArmsPass(at: $0.interval.end, def: def) }
        var best = 0.0
        for endIndex in passes.indices {
            let startIndex = max(0, endIndex - windowWeeks + 1)
            let count = passes[startIndex...endIndex].count(where: { $0 })
            let maturity = Double(endIndex - startIndex + 1) / Double(windowWeeks)
            best = max(best, min(maturity, Double(count) / Double(weeksRequired)))
            if endIndex - startIndex + 1 == windowWeeks, count >= weeksRequired {
                let week = weeks[endIndex]
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: week.lastDate,
                                      valueSnapshot: count, workoutID: week.workoutID),
                    progress: 1)
            }
        }
        return ContractState(grant: nil, progress: min(1, best))
    }

    private func groupSetCounts(in interval: DateInterval) -> [Muscle: Int] {
        var counts: [Muscle: Int] = [:]
        for record in verifiedRecords(in: interval) {
            counts[record.sample.muscle, default: 0] += 1
        }
        return counts
    }

    /// Age of Atlas compares adjacent, non-overlapping 26-week blocks. Declared off
    /// weeks are removed from both rates (up to four per block), and every enabled
    /// group's share must remain at least half of its prior share.
    private func atlasAgeState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let historyWeeks = max(1, def.params["historyWeeks"] ?? 52)
        let blockWeeks = max(1, def.params["blockWeeks"] ?? 26)
        let margin = 1 + Double(def.params["marginPercent"] ?? 5) / 100
        let shields = max(0, def.params["shieldWeeks"] ?? 4)
        let shareFloor = Double(def.params["groupShareFloorPercent"] ?? 50) / 100
        let weeks = completedWeekVolumes()
        let pairWeeks = blockWeeks * 2
        guard !weeks.isEmpty else { return ContractState(grant: nil, progress: 0) }
        var best = min(1, Double(loggedWeekCount(upTo: asOf)) / Double(historyWeeks)) * 0.25
        guard weeks.count >= pairWeeks else { return ContractState(grant: nil, progress: best) }

        for endIndex in (pairWeeks - 1)..<weeks.count {
            let pairStart = endIndex - pairWeeks + 1
            let prior = Array(weeks[pairStart..<(pairStart + blockWeeks)])
            let current = Array(weeks[(pairStart + blockWeeks)...endIndex])
            let priorOff = prior.filter(weekIsVacation).count
            let currentOff = current.filter(weekIsVacation).count
            guard priorOff <= shields, currentOff <= shields,
                  loggedWeekCount(upTo: current.last!.interval.end) >= historyWeeks else { continue }
            let priorActive = prior.filter { !weekIsVacation($0) }
            let currentActive = current.filter { !weekIsVacation($0) }
            guard !priorActive.isEmpty, !currentActive.isEmpty else { continue }
            let priorRate = priorActive.map(\.tonnage).reduce(0, +) / Double(priorActive.count)
            let currentRate = currentActive.map(\.tonnage).reduce(0, +) / Double(currentActive.count)
            guard priorRate > 0 else { continue }
            let pairInterval = DateInterval(start: prior.first!.interval.start,
                                            end: current.last!.interval.end)
            let required = requiredGroups(in: pairInterval)
            guard !required.isEmpty else { continue }
            let priorInterval = DateInterval(start: prior.first!.interval.start,
                                             end: prior.last!.interval.end)
            let currentInterval = DateInterval(start: current.first!.interval.start,
                                               end: current.last!.interval.end)
            let priorCounts = groupSetCounts(in: priorInterval)
            let currentCounts = groupSetCounts(in: currentInterval)
            let priorTotal = required.reduce(0) { $0 + (priorCounts[$1] ?? 0) }
            let currentTotal = required.reduce(0) { $0 + (currentCounts[$1] ?? 0) }
            guard priorTotal > 0, currentTotal > 0 else { continue }
            var shareProgress = 1.0
            var sharesHold = true
            for muscle in required {
                let priorShare = Double(priorCounts[muscle] ?? 0) / Double(priorTotal)
                let currentShare = Double(currentCounts[muscle] ?? 0) / Double(currentTotal)
                guard priorShare > 0 else { sharesHold = false; shareProgress = 0; break }
                let ratio = currentShare / (priorShare * shareFloor)
                shareProgress = min(shareProgress, ratio)
                if ratio < 1 { sharesHold = false }
            }
            let growthProgress = currentRate / (priorRate * margin)
            best = max(best, min(growthProgress, shareProgress))
            if growthProgress >= 1, sharesHold {
                let week = current.last!
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: week.lastDate,
                                      valueSnapshot: Int((currentRate / priorRate * 100).rounded()),
                                      workoutID: week.workoutID),
                    progress: 1)
            }
        }
        return ContractState(grant: nil, progress: min(1, best))
    }

    private func peakWeek(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        peakWeekState(def).grant
    }

    /// Peak Week is a productivity peak, not a volume dare. The candidate week
    /// must carry roughly the normal set budget across established exercises, then
    /// beat each exercise against its own work-per-set baseline. New exercises are
    /// ignored, so substituting a naturally heavier compound never raises the score.
    private func peakWeekState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let weeks = weekVolumes(upTo: asOf)
        let baselineWeeks = max(1, def.params["baselineWeeks"] ?? 4)
        let factor = Double(def.params["multiplePercent"] ?? 105) / 100
        let setFloor = Double(def.params["setFloorPercent"] ?? 80) / 100
        let minExercises = max(1, def.params["minExercises"] ?? 3)
        let minBaselineDays = max(1, def.params["minBaselineDays"] ?? 3)
        let historyTarget = max(1, def.params["historyWeeks"] ?? baselineWeeks)
        let historyProgress = min(1, Double(loggedWeekCount(upTo: asOf))
                                  / Double(historyTarget))
        var bestProgress = 0.4 * historyProgress

        for index in weeks.indices {
            guard meetsHistoryGate(def, at: weeks[index].lastDate) else { continue }
            let prior = Array(weeks[..<index].filter { $0.tonnage > 0 }.suffix(baselineWeeks))
            guard prior.count == baselineWeeks, let first = prior.first,
                  let last = prior.last else { continue }
            let baseline = exerciseWork(in: DateInterval(start: first.interval.start,
                                                         end: last.interval.end))
            let established = baseline.filter { $0.value.dayKeys.count >= minBaselineDays }
            guard established.count >= minExercises else { continue }

            let candidate = exerciseWork(in: weeks[index].interval)
            let baselineSets = established.values.reduce(0) { $0 + $1.setCount }
            guard baselineSets > 0 else { continue }
            let weeklySetBaseline = Double(baselineSets) / Double(baselineWeeks)
            let candidateSets = established.keys.reduce(0) {
                $0 + (candidate[$1]?.setCount ?? 0)
            }
            let setReadiness = Double(candidateSets) / max(1, weeklySetBaseline * setFloor)

            let weightedRatio = established.reduce(0.0) { result, item in
                let baselineValue = item.value
                guard baselineValue.workPerSet > 0,
                      let candidateValue = candidate[item.key] else { return result }
                return result + Double(baselineValue.setCount)
                    * candidateValue.workPerSet / baselineValue.workPerSet
            } / Double(baselineSets)
            let performance = weightedRatio / factor
            bestProgress = max(bestProgress,
                               0.4 * historyProgress
                                   + 0.6 * min(1, min(setReadiness, performance)))

            if weightedRatio >= factor, setReadiness >= 1 {
                return ContractState(
                    grant: BadgeGrant(
                        key: def.key, earnedAt: weeks[index].lastDate,
                        valueSnapshot: Int((weightedRatio * 100).rounded()),
                        workoutID: weeks[index].workoutID, exerciseID: nil),
                    progress: 1)
            }
        }
        return ContractState(grant: nil, progress: min(1, bestProgress))
    }

    private func peakWeekProgress(_ def: ProgressionConfig.BadgeDef) -> Double {
        peakWeekState(def).progress
    }

    /// The High Bench stretches Peak Week's same exercise-relative idea over a
    /// complete 28-day span. Its reference is the four active weeks immediately
    /// before the candidate window. Exercise swaps are ignored, set count must stay
    /// near normal, and more sets cannot improve the work-per-set comparison.
    private func highBenchState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let historyTarget = max(1, def.params["historyWeeks"] ?? 16)
        let days = max(1, def.params["windowDays"] ?? 28)
        let baselineWeeks = max(1, def.params["baselineWeeks"] ?? 4)
        let factor = 1 + Double(def.params["marginPercent"] ?? 5) / 100
        let setFloor = Double(def.params["setFloorPercent"] ?? 80) / 100
        let minExercises = max(1, def.params["minExercises"] ?? 3)
        let minBaselineDays = max(1, def.params["minBaselineDays"] ?? 3)
        let historyProgress = min(1, Double(loggedWeekCount(upTo: asOf))
                                  / Double(historyTarget))
        guard let gate = sessionReachingLoggedWeeks(historyTarget) else {
            return ContractState(grant: nil, progress: 0.4 * historyProgress)
        }

        let weeks = completedWeekVolumes()
        var best = 0.4 * historyProgress
        for session in qualifying where session.endedAt > gate.endedAt {
            let candidateInterval = atlasWindow(endingAt: session.endedAt, days: days)
            guard candidateInterval.start >= gate.endedAt else { continue }
            let prior = Array(weeks.filter {
                $0.interval.end <= candidateInterval.start && $0.tonnage > 0
            }.suffix(baselineWeeks))
            guard prior.count == baselineWeeks, let first = prior.first,
                  let last = prior.last else { continue }

            let baseline = exerciseWork(in: DateInterval(start: first.interval.start,
                                                         end: last.interval.end))
            let established = baseline.filter {
                $0.value.dayKeys.count >= minBaselineDays && $0.value.workPerSet > 0
            }
            guard established.count >= minExercises else { continue }
            let candidate = exerciseWork(in: candidateInterval)
            let baselineSets = established.values.reduce(0) { $0 + $1.setCount }
            guard baselineSets > 0 else { continue }
            let candidateSets = established.keys.reduce(0) {
                $0 + (candidate[$1]?.setCount ?? 0)
            }
            let setReadiness = Double(candidateSets)
                / max(1, Double(baselineSets) * setFloor)
            let weightedRatio = established.reduce(0.0) { result, item in
                guard let current = candidate[item.key] else { return result }
                return result + Double(item.value.setCount)
                    * current.workPerSet / item.value.workPerSet
            } / Double(baselineSets)
            let performance = weightedRatio / factor
            best = max(best, 0.4 * historyProgress
                       + 0.6 * min(1, min(setReadiness, performance)))
            if setReadiness >= 1, weightedRatio >= factor {
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: session.endedAt,
                                      valueSnapshot: Int((weightedRatio * 100).rounded()),
                                      workoutID: session.workout.id),
                    progress: 1)
            }
        }
        return ContractState(grant: nil, progress: min(0.99, best))
    }

    /// New Seam freezes a real eight-week baseline, then looks for five weeks in
    /// which the same two established exercises improve together. The group's set
    /// budget must stay near baseline, so neither adding sets nor changing exercises
    /// is a shortcut. Empty weeks simply fail one slot in the rolling eight-week trial.
    private func newSeamState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let weeks = completedWeekVolumes()
        let baselineWeeks = max(1, def.params["baselineWeeks"] ?? 8)
        let trialWeeks = max(1, def.params["trialWeeks"] ?? 8)
        let weeksNeeded = max(1, def.params["weeksNeeded"] ?? 5)
        let factor = Double(def.params["improvementPercent"] ?? 5) / 100 + 1
        let setFloor = Double(def.params["setFloorPercent"] ?? 80) / 100
        let setCeiling = Double(def.params["setCeilingPercent"] ?? 110) / 100
        let minExercises = max(2, def.params["minExercises"] ?? 2)
        let minBaselineDays = max(1, def.params["minBaselineDays"] ?? 3)
        let historyTarget = max(1, def.params["historyWeeks"] ?? 12)
        let historyProgress = min(1, Double(loggedWeekCount(upTo: asOf))
                                  / Double(historyTarget))
        var bestPassingWeeks = 0
        var earliestGrant: BadgeGrant?

        guard !weeks.isEmpty else {
            return ContractState(grant: nil, progress: 0.4 * historyProgress)
        }

        for startIndex in weeks.indices {
            let beforeTrial = weeks[startIndex].interval.start.addingTimeInterval(-0.001)
            guard loggedWeekCount(upTo: beforeTrial) >= historyTarget else { continue }
            let prior = Array(weeks[..<startIndex].filter { $0.tonnage > 0 }
                .suffix(baselineWeeks))
            guard prior.count == baselineWeeks, let first = prior.first,
                  let last = prior.last else { continue }
            let trialEnd = min(weeks.count, startIndex + trialWeeks)
            guard trialEnd > startIndex else { continue }
            let trial = Array(weeks[startIndex..<trialEnd])
            let baselineInterval = DateInterval(start: first.interval.start,
                                                end: last.interval.end)
            let wholeInterval = DateInterval(start: baselineInterval.start,
                                             end: trial.last!.interval.end)
            let baseline = exerciseWork(in: baselineInterval)
            let required = requiredGroups(in: wholeInterval)

            for muscle in required {
                let groupBaseline = baseline.filter { $0.key.muscle == muscle }
                let established = groupBaseline.filter {
                    $0.value.dayKeys.count >= minBaselineDays && $0.value.workPerSet > 0
                }
                guard established.count >= minExercises else { continue }
                let baselineGroupSets = groupBaseline.values.reduce(0) { $0 + $1.setCount }
                guard baselineGroupSets > 0 else { continue }
                let weeklySetBaseline = Double(baselineGroupSets) / Double(baselineWeeks)
                var pairCounts: [ExercisePair: Int] = [:]

                for week in trial {
                    let current = exerciseWork(in: week.interval)
                    let groupSets = current.reduce(0) {
                        $0 + ($1.key.muscle == muscle ? $1.value.setCount : 0)
                    }
                    guard Double(groupSets) >= weeklySetBaseline * setFloor,
                          Double(groupSets) <= weeklySetBaseline * setCeiling else { continue }
                    let passing = established.compactMap { item -> ExerciseWorkKey? in
                        guard let value = current[item.key],
                              value.workPerSet >= item.value.workPerSet * factor else { return nil }
                        return item.key
                    }
                    guard passing.count >= minExercises else { continue }
                    for lhs in passing.indices {
                        for rhs in passing.indices where rhs > lhs {
                            let pair = ExercisePair(passing[lhs], passing[rhs])
                            let count = pairCounts[pair, default: 0] + 1
                            pairCounts[pair] = count
                            bestPassingWeeks = max(bestPassingWeeks, count)
                            if count >= weeksNeeded {
                                let grant = BadgeGrant(
                                    key: def.key, earnedAt: week.lastDate,
                                    valueSnapshot: weeksNeeded,
                                    workoutID: week.workoutID, exerciseID: pair.first)
                                if earliestGrant == nil
                                    || grant.earnedAt < earliestGrant!.earnedAt {
                                    earliestGrant = grant
                                }
                            }
                        }
                    }
                }
            }
        }

        if let earliestGrant { return ContractState(grant: earliestGrant, progress: 1) }
        let trialProgress = min(1, Double(bestPassingWeeks) / Double(weeksNeeded))
        return ContractState(grant: nil,
                             progress: min(1, 0.4 * historyProgress + 0.6 * trialProgress))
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

    private struct RelativeWorkWindow {
        let interval: DateInterval
        let average: Double
        let setCount: Int
        let total: Double
        let lastDate: Date
        let workoutID: UUID?
    }

    private func relativeWorkWindow(endingAt end: Date, days: Int,
                                    references: [ExerciseWorkKey: Double],
                                    workoutID: UUID?) -> RelativeWorkWindow? {
        let interval = atlasWindow(endingAt: end, days: days)
        let work = exerciseWork(in: interval)
        var total = 0.0
        var count = 0
        for (key, value) in work {
            guard let reference = references[key], reference > 0 else { continue }
            total += value.totalWork / reference
            count += value.setCount
        }
        guard count > 0 else { return nil }
        return RelativeWorkWindow(interval: interval, average: total / Double(count),
                                  setCount: count, total: total, lastDate: end,
                                  workoutID: workoutID)
    }

    private func sessionReachingLoggedWeeks(_ target: Int) -> ProgressionEngine.Session? {
        var seen: Set<Int> = []
        for session in qualifying {
            seen.insert(ProgressionEngine.weekOrdinal(session.workout.startedAt,
                                                       calendar: calendar))
            if seen.count >= target { return session }
        }
        return nil
    }

    private func atlasMonth(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        atlasMonthState(def).grant
    }

    /// Atlas Month freezes its benchmark when the 48th logged week closes. Every
    /// exercise is normalized to its own pre-gate work per set, and only exercises
    /// established on several days before the freeze are eligible. This makes the
    /// comparison stable across machines and prevents a heavier compound swap from
    /// masquerading as growth.
    private func atlasMonthState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let days = def.params["windowDays"] ?? 28
        let historyTarget = max(1, def.params["historyWeeks"] ?? 48)
        let margin = 1 + Double(def.params["marginPercent"] ?? 5) / 100
        let minBaselineDays = max(1, def.params["minBaselineDays"] ?? 4)
        let minExercises = max(1, def.params["minExercises"] ?? 3)
        let benchmarkSetFloor = Double(def.params["benchmarkSetFloorPercent"] ?? 80) / 100
        let candidateSetFloor = Double(def.params["candidateSetFloorPercent"] ?? 80) / 100
        let historyProgress = min(1, Double(loggedWeekCount(upTo: asOf))
                                  / Double(historyTarget))
        guard let gate = sessionReachingLoggedWeeks(historyTarget) else {
            return ContractState(grant: nil, progress: 0.5 * historyProgress)
        }

        let referenceInterval = lifetimeInterval(endingAt: gate.endedAt)
        let preGate = exerciseWork(in: referenceInterval)
        let references = preGate.reduce(into: [ExerciseWorkKey: Double]()) { result, item in
            if item.value.dayKeys.count >= minBaselineDays, item.value.workPerSet > 0 {
                result[item.key] = item.value.workPerSet
            }
        }
        guard references.count >= minExercises else {
            return ContractState(grant: nil, progress: 0.5 * historyProgress)
        }

        let benchmarkWindows = qualifying
            .filter { $0.endedAt <= gate.endedAt }
            .compactMap {
                relativeWorkWindow(endingAt: $0.endedAt, days: days,
                                   references: references, workoutID: $0.workout.id)
            }
        guard !benchmarkWindows.isEmpty else {
            return ContractState(grant: nil, progress: 0.5 * historyProgress)
        }
        let typicalSets = median(benchmarkWindows.map { Double($0.setCount) })
        let eligibleBenchmarks = benchmarkWindows.filter {
            Double($0.setCount) >= typicalSets * benchmarkSetFloor
        }
        guard let benchmark = eligibleBenchmarks.max(by: {
            $0.average == $1.average ? $0.total < $1.total : $0.average < $1.average
        }) else {
            return ContractState(grant: nil, progress: 0.5 * historyProgress)
        }

        var bestClimb = 0.0
        for session in qualifying where session.endedAt > gate.endedAt {
            guard let candidate = relativeWorkWindow(
                endingAt: session.endedAt, days: days,
                references: references, workoutID: session.workout.id),
                  candidate.interval.start >= gate.endedAt else { continue }
            let setReadiness = Double(candidate.setCount)
                / max(1, Double(benchmark.setCount) * candidateSetFloor)
            let climb = candidate.average / max(0.000_001, benchmark.average * margin)
            bestClimb = max(bestClimb, min(setReadiness, climb))
            if setReadiness >= 1, climb >= 1 {
                return ContractState(
                    grant: BadgeGrant(
                        key: def.key, earnedAt: candidate.lastDate,
                        valueSnapshot: Int((candidate.average / benchmark.average * 100).rounded()),
                        workoutID: candidate.workoutID, exerciseID: nil),
                    progress: 1)
            }
        }

        return ContractState(grant: nil,
                             progress: min(1, 0.5 * historyProgress + 0.5 * bestClimb))
    }

    private func atlasMonthProgress(_ def: ProgressionConfig.BadgeDef) -> Double {
        atlasMonthState(def).progress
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

    private struct BullseyeDelivery {
        let goal: GoalSample
        let crossing: ProgressionEngine.EffectiveSetRecord
        let earnedAt: Date
        let landingFraction: Double
    }

    private struct BullseyeState {
        let grant: BadgeGrant?
        let progress: Double
    }

    /// Bullseye is intentionally a SECOND-call precision badge. The first completed
    /// call teaches the loop; eight weeks after that first declaration, a new call must
    /// carry the full Marksman receipts and land no more than 5% above the named number.
    /// Deriving the first crossing from verified set evidence avoids trusting a goal's
    /// reconciliation timestamp, which can be later than the set that actually landed.
    private func bullseyeState(_ def: ProgressionConfig.BadgeDef) -> BullseyeState {
        let calls = input.goals.filter { $0.kind == .prTarget && $0.exerciseID != nil }
            .sorted {
                if $0.createdAt != $1.createdAt { return $0.createdAt < $1.createdAt }
                return $0.id.uuidString < $1.id.uuidString
            }
        guard let firstCompleted = calls.first(where: {
            guard let completedAt = $0.completedAt else { return false }
            return completedAt <= asOf
        }) else {
            return BullseyeState(grant: nil, progress: 0)
        }

        let waitWeeks = max(0, def.params["firstCallWaitWeeks"] ?? 8)
        let eligibleDeclaration = calendar.date(
            byAdding: .weekOfYear, value: waitWeeks, to: firstCompleted.createdAt)
            ?? firstCompleted.createdAt
        let timeProgress: Double
        if waitWeeks == 0 {
            timeProgress = 1
        } else {
            let elapsed = max(0, asOf.timeIntervalSince(firstCompleted.createdAt))
            let target = max(1, eligibleDeclaration.timeIntervalSince(firstCompleted.createdAt))
            timeProgress = min(1, elapsed / target)
        }

        let laterCalls = calls.filter {
            $0.id != firstCompleted.id && $0.createdAt >= eligibleDeclaration
        }
        var bestDeliveryProgress = 0.0
        var deliveries: [BullseyeDelivery] = []
        for goal in laterCalls {
            let state = bullseyeDeliveryState(goal, def: def)
            bestDeliveryProgress = max(bestDeliveryProgress, state.progress)
            if let delivery = state.delivery { deliveries.append(delivery) }
        }

        if let delivery = deliveries.min(by: {
            if $0.earnedAt != $1.earnedAt { return $0.earnedAt < $1.earnedAt }
            return $0.goal.id.uuidString < $1.goal.id.uuidString
        }) {
            return BullseyeState(
                grant: BadgeGrant(
                    key: def.key,
                    earnedAt: delivery.earnedAt,
                    valueSnapshot: Int((delivery.landingFraction * 100).rounded()),
                    workoutID: delivery.crossing.sample.workoutID,
                    exerciseID: delivery.crossing.sample.exerciseID),
                progress: 1)
        }

        // First delivery is one quarter of the journey, the cooling-off clock is
        // another quarter, and the second call's live receipts make up the other half.
        return BullseyeState(
            grant: nil,
            progress: min(0.999, 0.25 + 0.25 * timeProgress + 0.5 * bestDeliveryProgress))
    }

    private func bullseyeDeliveryState(_ goal: GoalSample,
                                       def: ProgressionConfig.BadgeDef)
        -> (delivery: BullseyeDelivery?, progress: Double) {
        guard let exerciseID = goal.exerciseID, goal.targetValue > 0 else {
            return (nil, 0)
        }
        let declaration = max(goal.createdAt, goal.startDate)
        let prior = analysis.effectiveSets.filter {
            $0.sample.exerciseID == exerciseID
                && $0.sample.completedAt < declaration
                && ($0.verifiedAt ?? .distantFuture) <= declaration
        }
        let priorBest = prior.map(\.e1RMGrams).max() ?? 0
        let priorDays = Set(prior.map { calendar.dateKey(for: $0.sample.completedAt) }).count
        let margin = Double(def.params["marginPercent"] ?? 3) / 100
        let minPriorDays = max(1, def.params["minPriorDays"] ?? 3)
        let targetMargin = priorBest > 0
            ? Double(goal.targetValue) / (Double(priorBest) * (1 + margin))
            : 0
        let priorProgress = min(
            priorBest > 0 ? min(1, targetMargin) : 0,
            Double(priorDays) / Double(minPriorDays))

        let windowEnd = min(asOf, goal.endDate ?? asOf)
        let crossing = analysis.effectiveSets
            .filter {
                $0.sample.exerciseID == exerciseID
                    && $0.sample.completedAt >= goal.startDate
                    && $0.sample.completedAt <= windowEnd
                    && ($0.verifiedAt ?? .distantFuture) <= windowEnd
                    && $0.e1RMGrams >= goal.targetValue
            }
            .min {
                let lhs = max($0.sample.completedAt, $0.verifiedAt ?? .distantFuture)
                let rhs = max($1.sample.completedAt, $1.verifiedAt ?? .distantFuture)
                if lhs != rhs { return lhs < rhs }
                return $0.sample.workoutID.uuidString < $1.sample.workoutID.uuidString
            }
        let evidenceEnd = crossing.map { max($0.sample.completedAt, $0.verifiedAt ?? $0.sample.completedAt) }
            ?? windowEnd
        let minOpenDays = max(1, def.params["minOpenDays"] ?? 14)
        let heldDays = max(0, ProgressionEngine.daysBetween(declaration, evidenceEnd,
                                                             calendar: calendar))
        let minChaseDays = max(1, def.params["minChaseDays"] ?? 4)
        let chaseDays = Set(analysis.effectiveSets.lazy.filter {
            $0.sample.exerciseID == exerciseID
                && $0.sample.completedAt >= declaration
                && $0.sample.completedAt <= evidenceEnd
        }.map { calendar.dateKey(for: $0.sample.completedAt) }).count
        let holdProgress = Double(heldDays) / Double(minOpenDays)
        let chaseProgress = Double(chaseDays) / Double(minChaseDays)
        let crossingProgress: Double = {
            guard let best = analysis.effectiveSets.lazy.filter({
                $0.sample.exerciseID == exerciseID
                    && $0.sample.completedAt >= goal.startDate
                    && $0.sample.completedAt <= windowEnd
                    && ($0.verifiedAt ?? .distantFuture) <= windowEnd
            }).map(\.e1RMGrams).max() else { return 0 }
            return Double(best) / Double(goal.targetValue)
        }()
        let landingLimit = 1 + Double(def.params["landingPercent"] ?? 5) / 100
        let precisionProgress: Double = crossing.map {
            let landing = Double($0.e1RMGrams) / Double(goal.targetValue)
            return min(1, landingLimit / max(landingLimit, landing))
        } ?? crossingProgress
        let progress = min(1, min(priorProgress,
                                  min(holdProgress,
                                      min(chaseProgress,
                                          min(crossingProgress, precisionProgress)))))

        guard priorBest > 0,
              Double(goal.targetValue) >= Double(priorBest) * (1 + margin),
              priorDays >= minPriorDays,
              heldDays >= minOpenDays,
              chaseDays >= minChaseDays,
              let crossing else { return (nil, progress) }
        let landingFraction = Double(crossing.e1RMGrams) / Double(goal.targetValue)
        guard landingFraction <= landingLimit else { return (nil, progress) }
        let earnedAt = max(crossing.sample.completedAt,
                           crossing.verifiedAt ?? crossing.sample.completedAt)
        return (BullseyeDelivery(goal: goal, crossing: crossing, earnedAt: earnedAt,
                                 landingFraction: landingFraction), 1)
    }

    private func bullseye(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        bullseyeState(def).grant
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

    private struct NyraCounterState {
        let grant: BadgeGrant?
        let progress: Double
        let label: String
    }

    /// Nyra uses one deliberately small definition everywhere: an Active Week is a
    /// completed calendar week with qualifying workouts on two distinct days. The
    /// qualifying-workout filter already rejects token check-ins, and a third or
    /// fourth session cannot create extra week credit.
    private func nyraWeekIsActive(_ weekStart: Date, minimumDays: Int) -> Bool {
        let ordinal = ProgressionEngine.weekOrdinal(weekStart, calendar: calendar)
        return (qualDaysPerWeek[ordinal]?.count ?? 0) >= minimumDays
    }

    private func nyraWeekEnd(_ weekStart: Date) -> Date {
        min(asOf, calendar.date(byAdding: .weekOfYear, value: 1,
                                to: weekStart) ?? weekStart)
    }

    /// Presence lane (forms): bank Active Weeks in any order. Missed weeks add no
    /// credit and erase nothing, so progress is a single monotonic counter.
    private func nyraPresenceState(_ def: ProgressionConfig.BadgeDef) -> NyraCounterState {
        let minimumDays = max(1, def.params["activeDaysPerWeek"] ?? 2)
        let target = max(1, def.params["activeWeeks"] ?? 1)
        var count = 0

        for week in completedWeekStarts(upTo: asOf)
            where nyraWeekIsActive(week, minimumDays: minimumDays) {
            count += 1
            if count >= target {
                return NyraCounterState(
                    grant: BadgeGrant(key: def.key, earnedAt: nyraWeekEnd(week),
                                      valueSnapshot: count),
                    progress: 1,
                    label: "\(count) active weeks")
            }
        }

        return NyraCounterState(
            grant: nil,
            progress: Double(count) / Double(target),
            label: "\(count)/\(target) active weeks")
    }

    /// Rhythm lane (scouters): at least three Active Weeks inside a fixed four-week
    /// block bank one Rhythm Block. Failed blocks add nothing and erase nothing.
    /// Blocks never overlap, so extra sessions cannot accelerate the counter.
    private func nyraRhythmState(_ def: ProgressionConfig.BadgeDef) -> NyraCounterState {
        let minimumDays = max(1, def.params["activeDaysPerWeek"] ?? 2)
        let weeksPerBlock = max(1, def.params["weeksPerBlock"] ?? 4)
        let activeWeeksRequired = min(weeksPerBlock,
            max(1, def.params["activeWeeksPerBlock"] ?? 3))
        let target = max(1, def.params["rhythmBlocks"] ?? 1)
        let weeks = completedWeekStarts(upTo: asOf)
        var blocks = 0

        for blockStart in stride(from: 0,
                                 to: weeks.count - (weeks.count % weeksPerBlock),
                                 by: weeksPerBlock) {
            let block = weeks[blockStart..<(blockStart + weeksPerBlock)]
            let activeWeeks = block.count {
                nyraWeekIsActive($0, minimumDays: minimumDays)
            }
            if activeWeeks >= activeWeeksRequired {
                blocks += 1
                if blocks >= target, let finalWeek = block.last {
                    return NyraCounterState(
                        grant: BadgeGrant(key: def.key, earnedAt: nyraWeekEnd(finalWeek),
                                          valueSnapshot: blocks),
                        progress: 1,
                        label: "\(blocks) rhythm blocks")
                }
            }
        }

        let remainder = weeks.count % weeksPerBlock
        let partialWeeks = weeks.suffix(remainder)
        let partialActive = partialWeeks.count {
            nyraWeekIsActive($0, minimumDays: minimumDays)
        }
        let partialBlock = min(Double(remainder) / Double(weeksPerBlock),
                               Double(partialActive) / Double(activeWeeksRequired))
        return NyraCounterState(
            grant: nil,
            progress: (Double(blocks) + partialBlock) / Double(target),
            label: "\(blocks)/\(target) rhythm blocks")
    }

    /// Reliability lane (realms): satisfy a plain Active-Weeks-within-calendar-
    /// weeks window. The window rolls, so a miss spends built-in slack instead of a
    /// shield, and an imperfect stretch can recover without deleting past trophies.
    private func nyraReliabilityState(_ def: ProgressionConfig.BadgeDef) -> NyraCounterState {
        let minimumDays = max(1, def.params["activeDaysPerWeek"] ?? 2)
        let window = max(1, def.params["windowWeeks"] ?? 5)
        let required = min(window, max(1, def.params["activeWeeksRequired"] ?? 4))
        let weeks = completedWeekStarts(upTo: asOf)
        let active = weeks.map { nyraWeekIsActive($0, minimumDays: minimumDays) }

        if active.count >= window {
            for end in (window - 1)..<active.count {
                let start = end - window + 1
                let activeWeeks = active[start...end].count(where: { $0 })
                if activeWeeks >= required {
                    return NyraCounterState(
                        grant: BadgeGrant(key: def.key, earnedAt: nyraWeekEnd(weeks[end]),
                                          valueSnapshot: activeWeeks),
                        progress: 1,
                        label: "\(activeWeeks)/\(window) active weeks")
                }
            }
        }

        let current = active.suffix(window)
        let activeWeeks = current.count(where: { $0 })
        let historyProgress = Double(current.count) / Double(window)
        let attendanceProgress = Double(activeWeeks) / Double(required)
        return NyraCounterState(
            grant: nil,
            progress: min(historyProgress, attendanceProgress),
            label: "\(activeWeeks)/\(required) active weeks")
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

    private struct RecoveryProtocolState {
        let grant: BadgeGrant?
        let progress: Double
    }

    /// Recovery Protocol — establish an honest personal sleep baseline, then prove
    /// that recovery and the training plan can coexist over a forgiving trial.
    ///
    /// The first N valid sleep nights freeze the baseline. They never overlap the
    /// trial. After that, 8 of 10 EVALUABLE weeks must hit the plan and bank four
    /// nights at 90% of the frozen median. A plan miss is a failed week even if sleep
    /// is absent; an on-plan week with too little sleep data pauses, so imperfect
    /// logging does not silently fail the trial or reward skipping the gym.
    private func recoveryProtocolState(_ def: ProgressionConfig.BadgeDef)
        -> RecoveryProtocolState {
        let gateNights = max(1, def.params["minNightsLogged"] ?? 90)
        let windowWeeks = max(1, def.params["windowWeeks"] ?? 10)
        let weeksRequired = min(windowWeeks, max(1, def.params["weeksRequired"] ?? 8))
        let nightsNeeded = min(7, max(1, def.params["nightsPerWeek"] ?? 4))
        let minimumLogged = min(7, max(nightsNeeded,
            def.params["minLoggedNightsPerWeek"] ?? nightsNeeded))
        let minimumNightSeconds = max(0, def.params["minNightMinutes"] ?? 180) * 60
        let sleepFraction = Double(def.params["sleepBarPercent"] ?? 90) / 100
        let nights = sleepByDateKey.values
            .filter { ($0.totalSleepSeconds ?? 0) >= minimumNightSeconds }
            .sorted { $0.dateKey < $1.dateKey }

        guard nights.count >= gateNights else {
            return RecoveryProtocolState(
                grant: nil,
                progress: 0.5 * Double(nights.count) / Double(gateNights))
        }

        let baselineNights = Array(nights.prefix(gateNights))
        let baseline = median(baselineNights.compactMap {
            $0.totalSleepSeconds.map(Double.init)
        })
        guard baseline > 0,
              let gateDate = ProgressionEngine.dateFromKey(
                baselineNights[gateNights - 1].dateKey, calendar: calendar),
              let gateWeek = calendar.dateInterval(of: .weekOfYear, for: gateDate) else {
            return RecoveryProtocolState(grant: nil, progress: 0.5)
        }

        let trialStart = gateWeek.end
        let bar = baseline * sleepFraction
        var evaluated: [(week: Date, passed: Bool)] = []
        var latestSuccesses = 0

        for week in completedWeekStarts(upTo: asOf) where week >= trialStart {
            if !onPlan(week) {
                evaluated.append((week, false))
            } else {
                let weekNights = (0..<7).compactMap { offset -> SleepSample? in
                    guard let day = calendar.date(byAdding: .day, value: offset, to: week)
                    else { return nil }
                    return sleepByDateKey[calendar.dateKey(for: day)]
                }.filter { ($0.totalSleepSeconds ?? 0) >= minimumNightSeconds }
                guard weekNights.count >= minimumLogged else { continue }
                let rested = weekNights.count { Double($0.totalSleepSeconds ?? 0) >= bar }
                evaluated.append((week, rested >= nightsNeeded))
            }

            let current = Array(evaluated.suffix(windowWeeks))
            latestSuccesses = current.filter(\.passed).count
            if current.count == windowWeeks, latestSuccesses >= weeksRequired {
                let earnedAt = calendar.date(byAdding: .weekOfYear, value: 1,
                                             to: week) ?? week
                return RecoveryProtocolState(
                    grant: BadgeGrant(key: def.key, earnedAt: earnedAt,
                                      valueSnapshot: latestSuccesses),
                    progress: 1)
            }
        }

        let trialProgress = min(Double(latestSuccesses) / Double(weeksRequired),
                                Double(min(evaluated.count, windowWeeks))
                                    / Double(windowWeeks))
        return RecoveryProtocolState(grant: nil, progress: 0.5 + 0.5 * trialProgress)
    }

    private func recoveryProtocol(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        recoveryProtocolState(def).grant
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

    /// In the Zone — a single ISO week where the requested number of USER-ENABLED
    /// groups land inside their productive bands. A six-group setup is judged on six;
    /// a ten-group setup must land eight. Recently disabled groups remain in scope for
    /// 28 days through `requiredGroups`, preventing configure-collect-revert farming.
    private func inTheZone(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let minGroups = def.params["minGroups"] ?? 8
        let weekStarts = Set(hardSets.compactMap {
            weekInterval(containing: $0.completedAt)?.start
        }).sorted()
        for start in weekStarts {
            guard let interval = weekInterval(containing: start) else { continue }
            let counts = WeeklyHardSets.byMuscleTotal(samples: hardSets, interval: interval,
                                                      calendar: calendar)
            let required = requiredGroups(in: interval)
            let target = min(minGroups, required.count)
            guard target > 0 else { continue }
            let inZone = required.filter { muscle in
                guard let marks = VolumeLandmarks.landmarks(for: muscle) else { return true }
                let sets = counts[muscle] ?? 0
                return sets >= marks.floor && sets <= marks.ceiling
            }
            if inZone.count >= target, let last = hardSets.last(where: {
                $0.completedAt >= interval.start && $0.completedAt < interval.end
            }), meetsHistoryGate(def, at: last.completedAt) {
                return BadgeGrant(key: def.key, earnedAt: last.completedAt,
                                  valueSnapshot: target,
                                  workoutID: last.workoutID, exerciseID: nil)
            }
        }
        return nil
    }

    private func bestInTheZoneState(upTo date: Date, minGroups: Int)
        -> (inZone: Int, target: Int) {
        var best = (inZone: 0, target: 0)
        let starts = Set(hardSets.lazy.filter { $0.completedAt <= date }.compactMap {
            weekInterval(containing: $0.completedAt)?.start
        }).sorted()
        for start in starts {
            guard let raw = weekInterval(containing: start) else { continue }
            let interval = DateInterval(start: raw.start, end: min(raw.end, date.addingTimeInterval(0.001)))
            let required = requiredGroups(in: interval)
            let target = min(minGroups, required.count)
            guard target > 0 else { continue }
            let counts = WeeklyHardSets.byMuscleTotal(samples: hardSets, interval: interval,
                                                      calendar: calendar)
            let hit = required.filter { muscle in
                guard let marks = VolumeLandmarks.landmarks(for: muscle) else { return true }
                let sets = counts[muscle] ?? 0
                return sets >= marks.floor && sets <= marks.ceiling
            }.count
            if Double(hit) / Double(target) > Double(best.inZone) / Double(max(1, best.target)) {
                best = (min(hit, target), target)
            }
        }
        return best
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
        let cycles = def.params["cycles"] ?? 1
        guard input.rivalCyclesCompleted >= cycles else { return nil }
        return BadgeGrant(key: def.key, earnedAt: qualifying.last?.endedAt ?? asOf,
                          valueSnapshot: input.rivalCyclesCompleted,
                          workoutID: qualifying.last?.workout.id)
    }

    private func singularityWitness(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let cycles = def.params["cycles"] ?? 2
        guard input.rivalCyclesCompleted >= cycles else { return nil }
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

    private struct ChainReactionState {
        let grant: BadgeGrant?
        let progress: Double
    }

    /// Chain Reaction — every CURRENTLY ENABLED routine slot must have a mature,
    /// net-positive session inside the same trailing window. New slots block until
    /// they have real history; archived slots leave the roster app-side and stop
    /// counting. Candidate moments are replayed so an achievement remains derivable
    /// even after its fourteen-day window has moved on.
    private func chainReactionState(_ def: ProgressionConfig.BadgeDef) -> ChainReactionState {
        let slots = input.activeRoutineIDs
        guard !slots.isEmpty else { return ChainReactionState(grant: nil, progress: 0) }
        let minimumPrior = max(1, def.params["minPriorSamples"] ?? 8)
        let recentDays = max(1, def.params["recentDays"] ?? 14)
        let sessionsBySlot = Dictionary(grouping: analysis.sessions.filter {
            guard let routineID = $0.workout.routineID else { return false }
            return slots.contains(routineID)
        }) { $0.workout.routineID! }

        func qualifyingGreen(for slot: UUID, at moment: Date)
            -> ProgressionEngine.Session? {
            let start = calendar.date(byAdding: .day, value: -recentDays,
                                      to: moment) ?? moment
            let sessions = sessionsBySlot[slot] ?? []
            return sessions.enumerated().compactMap { index, session in
                guard session.endedAt >= start,
                      session.endedAt <= moment,
                      index >= minimumPrior,
                      netPositive[session.workout.id] == true else { return nil }
                return session
            }.max { $0.endedAt < $1.endedAt }
        }

        let moments = Set(sessionsBySlot.values.flatMap { $0.map(\.endedAt) }).sorted()
        for moment in moments {
            var receipts: [ProgressionEngine.Session] = []
            for slot in slots {
                guard let green = qualifyingGreen(for: slot, at: moment) else {
                    receipts.removeAll(keepingCapacity: true)
                    break
                }
                receipts.append(green)
            }
            if receipts.count == slots.count,
               let last = receipts.max(by: { $0.endedAt < $1.endedAt }) {
                return ChainReactionState(
                    grant: BadgeGrant(key: def.key, earnedAt: moment,
                                      valueSnapshot: slots.count,
                                      workoutID: last.workout.id),
                    progress: 1)
            }
        }

        let slotProgress = slots.map { slot -> Double in
            if qualifyingGreen(for: slot, at: asOf) != nil { return 1 }
            let count = sessionsBySlot[slot]?.count ?? 0
            // Keep an immature slot visibly short of green even when it has exactly
            // the eight prior samples; the ninth session still has to beat its reference.
            return min(0.9, Double(count) / Double(minimumPrior + 1))
        }
        return ChainReactionState(
            grant: nil,
            progress: slotProgress.reduce(0, +) / Double(slots.count))
    }

    private func chainReaction(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        chainReactionState(def).grant
    }

    private struct BounceBackState {
        let grant: BadgeGrant?
        let progress: Double
    }

    /// Bounce Back — an event badge, not a reward for missing the plan.
    ///
    /// Eight ACTIVE baseline weeks establish normal volume. A genuinely light but
    /// still-trained week arms the event; either of the next two ACTIVE weeks can
    /// answer it by meeting the plan and reaching 105% of the frozen baseline. Empty
    /// weeks neither arm nor consume the response window.
    private func bounceBackState(_ def: ProgressionConfig.BadgeDef) -> BounceBackState {
        let baselineWeeks = max(1, def.params["baselineWeeks"] ?? 8)
        let dipFraction = Double(def.params["dipPercent"] ?? 75) / 100
        let answerFraction = Double(def.params["answerPercent"] ?? 105) / 100
        let answerActiveWeeks = max(1, def.params["recoveryActiveWeeks"] ?? 2)
        let weeks = weekVolumes(upTo: asOf).filter { $0.interval.end <= asOf }
        guard weeks.count > baselineWeeks else {
            return BounceBackState(grant: nil, progress: 0)
        }

        var bestProgress = 0.0
        for dipIndex in weeks.indices where dipIndex >= baselineWeeks {
            let priorActive = weeks[..<dipIndex].filter { $0.tonnage > 0 }.suffix(baselineWeeks)
            guard priorActive.count == baselineWeeks else { continue }
            let baseline = median(priorActive.map(\.tonnage))
            guard baseline > 0,
                  weeks[dipIndex].tonnage > 0,
                  weeks[dipIndex].tonnage <= baseline * dipFraction else { continue }

            var activeAnswers = 0
            for candidate in weeks.dropFirst(dipIndex + 1) {
                let ordinal = ProgressionEngine.weekOrdinal(candidate.interval.start,
                                                             calendar: calendar)
                let trainedDays = qualDaysPerWeek[ordinal]?.count ?? 0
                guard trainedDays > 0 else { continue }
                activeAnswers += 1
                guard activeAnswers <= answerActiveWeeks else { break }

                let attendance = Double(trainedDays)
                    / Double(planTarget(at: candidate.interval.start))
                let volume = candidate.tonnage / (baseline * answerFraction)
                bestProgress = max(bestProgress, min(attendance, volume))
                if attendance >= 1, volume >= 1 {
                    return BounceBackState(
                        grant: BadgeGrant(
                            key: def.key, earnedAt: candidate.lastDate,
                            valueSnapshot: Int((candidate.tonnage / baseline * 100).rounded()),
                            workoutID: candidate.workoutID),
                        progress: 1)
                }
            }
        }
        return BounceBackState(grant: nil, progress: min(1, bestProgress))
    }

    private func bounceBack(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        bounceBackState(def).grant
    }

    private func reboundPower(_ eval: (date: Date, b: ProgressionEngine.PLBreakdown),
                              usesCorePower: Bool) -> Int {
        guard usesCorePower else { return eval.b.pl }
        let plc = config.powerLevel
        let raw = ProgressionEngine.rawPowerLevel(
            strengthScoreLb: eval.b.ssLb,
            weeklyVolumeLb: eval.b.wvlLb,
            consistencyFactor: 1,
            config: plc) * eval.b.openingRamp
        return Int(raw.rounded())
    }

    private func rebound(_ def: ProgressionConfig.BadgeDef, dropPercent: Int,
                         usesCorePower: Bool) -> BadgeGrant? {
        guard let first = plBreakdowns.first else { return nil }
        var peak = reboundPower(first, usesCorePower: usesCorePower)
        var armedPeak: Int?
        for eval in plBreakdowns.dropFirst() {
            let power = reboundPower(eval, usesCorePower: usesCorePower)
            if let target = armedPeak, power > target, meetsHistoryGate(def, at: eval.date) {
                return BadgeGrant(key: def.key, earnedAt: eval.date,
                                  valueSnapshot: power)
            }
            if power > peak {
                peak = power
            } else if peak > 0,
                      Double(power) <= Double(peak) * (1 - Double(dropPercent) / 100) {
                armedPeak = max(armedPeak ?? 0, peak)
            }
        }
        return nil
    }

    private func reboundProgress(dropPercent: Int, usesCorePower: Bool) -> Double {
        guard let first = plBreakdowns.first else { return 0 }
        let firstPower = reboundPower(first, usesCorePower: usesCorePower)
        var peak = firstPower
        var armedPeak: Int?
        var low = firstPower
        var recovered = false
        for eval in plBreakdowns.dropFirst() {
            let power = reboundPower(eval, usesCorePower: usesCorePower)
            if let target = armedPeak {
                low = min(low, power)
                if power > target { recovered = true }
            }
            if power > peak {
                peak = power
            } else if peak > 0,
                      Double(power) <= Double(peak) * (1 - Double(dropPercent) / 100) {
                armedPeak = peak
                low = power
                recovered = false
            }
        }
        if recovered { return 1 }
        guard let target = armedPeak, let latest = plBreakdowns.last,
              target > low else { return 0 }
        let current = reboundPower(latest, usesCorePower: usesCorePower)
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
