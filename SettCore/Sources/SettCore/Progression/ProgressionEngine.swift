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
    /// Selectable backgrounds. The reconciler also includes permanent badge
    /// awards that can no longer be reconstructed from the current history.
    public internal(set) var unlockedRealmKeys: Set<String>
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
                workoutNets: [UUID: NetSummary] = [:],
                realmMilestones: Set<String> = []) {
        self.powerLevel = powerLevel
        self.allTimePeakPL = allTimePeakPL
        self.strengthScore = strengthScore
        self.weeklyVolumeLb = weeklyVolumeLb
        self.consistencyMultiplier = consistencyMultiplier
        self.openingRamp = openingRamp
        self.streakWeeks = streakWeeks
        self.badges = badges
        self.unlockedRealmKeys = RealmUnlocks.free.union(realmMilestones)
            .union(RealmUnlocks.badgeRewards(for: badges.lazy.map(\.key)))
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
    /// Explicitly declared calendar exceptions. Vacation weeks pause applicable
    /// clocks; a deload key proves intent for that specific week, while the badge
    /// still verifies its workload shape and subsequent return.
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
        // been cleared. Gosi's former distinct-exercise repeat counter is retired:
        // his live ladder already turns repeated exercise work into Arsenal Marks,
        // and multiplying Explorer would make the same evidence pay twice.
        var badgeCounts: [String: Int] = [:]
        badgeCounts["limit_break"] = analysis.prEvents.count / 10
        let lifetimeGrams = analysis.effectiveSets.reduce(into: 0) { total, record in
            guard let verifiedAt = record.verifiedAt, verifiedAt <= asOf else { return }
            total += record.sample.weightGrams * record.sample.reps
        }
        badgeCounts["million_pound_club"] = Int(Units.pounds(fromGrams: lifetimeGrams)) / 1_000_000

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
            workoutNets: workoutNets,
            realmMilestones: RealmUnlocks.milestones(input: input, peakPL: peak,
                                                     calendar: calendar, asOf: asOf)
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
    let completedWorkouts: [WorkoutSample]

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
        self.completedWorkouts = input.workouts
            .filter { ($0.endedAt ?? .distantFuture) <= asOf }
            .sorted(by: SampleExtractor.workoutSampleComesBefore)
    }

    func grant(for def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        switch def.key {
        case "new_ceiling", "limit_break", "walking_legend":
            return prCountGrant(def)
        case "clean_break":
            return cleanBreakState(def).grant
        case "ember_vigil":
            return emberVigilState(def).grant
        case "triple_threat":
            return tripleThreat(def)
        case "forge_ladder":
            return forgeLadderState(def).grant
        case "scanner_breaker":
            return scannerBreaker(def)
        case "power_to_weight":
            return tipTheScalesState(def).grant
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
            return goalGetterState(def).grant
        case "take_aim":
            return takeAimState(def).grant
        case "standing_orders":
            return standingOrdersState(def).grant
        case "marksman":
            return marksmanState(def).grant
        case "bullseye":
            return bullseye(def)
        case "under_the_call":
            return underTheCallState(def).grant
        case "spread_shot":
            return spreadShotState(def).grant
        case "serial_achiever":
            return serialAchieverState(def).grant
        case "called_shot":
            return calledShotState(def).grant
        case "deadeye":
            return deadeyeState(def).grant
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
        case "surge_rider", "even_trace", "verified_hypothesis", "rested_edge":
            return lumaRestedWorkoutState(def).grant
        case "lossless", "deload_discipline", "controlled_descent", "unified_theory":
            return lumaRecoveryCycleState(def).grant
        case "duty_cycle", "steady_state", "recovery_protocol", "perpetual_motion":
            return lumaRecoveryWeekState(def).grant
        case "explorer", "many_angles", "full_arsenal", "bottomless":
            return gosiArsenalMarkState(def).grant
        case "full_circle", "no_weak_link", "full_spectrum", "master_of_arms":
            return gosiCoverageWeekState(def).grant
        case "well_tended", "perfect_form", "no_cold_corners", "wellspring_eternal":
            return gosiCoverageBlockState(def).grant
        case "momentum", "bounce_back", "second_wind", "phoenix":
            return zynForwardSessionState(def).grant
        case "quiet_answer", "chain_reaction", "hidden_reserve", "still_thunder":
            return zynForwardWeekState(def).grant
        case "live_current", "undercurrent", "unbowed", "greencrown":
            return zynCurrentBlockState(def).grant
        case "dawn_patrol":
            return nthQualifyingWorkout(def, threshold: def.params["threshold"] ?? 10) {
                calendar.component(.hour, from: $0.workout.startedAt) < (def.params["beforeHour"] ?? 7)
            }
        case "midnight_oil":
            return nthQualifyingWorkout(def, threshold: def.params["threshold"] ?? 10) {
                calendar.component(.hour, from: $0.workout.startedAt) >= (def.params["afterHour"] ?? 21)
            }
        case "raised_bar":
            return raisedBarState(def).grant
        case "baseline", "trim_the_sails", "cross_bearing", "master_of_seasons":
            return orinPassageState(def, stage: .departure).grant
        case "first_bearing", "steady_hand", "true_north", "polaris":
            return orinPassageState(def, stage: .bearing).grant
        case "first_watch", "set_the_course", "held_course", "great_circle":
            return orinPassageState(def, stage: .landfall).grant
        case "range_warden":
            return rangeWardenState(def).grant
        case "rival_slayer":
            return rivalSlayer(def)
        case "singularity_witness":
            return singularityWitness(def)
        case "six_crowns":
            return everyCrownState(def).grant
        case "ember_dynasty":
            return emberDynastyState(def).grant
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
            return BadgeProgress(fraction: min(1, Double(analysis.prEvents.count)),
                                 earnedLabel: "\(analysis.prEvents.count) of 1 verified PR")
        case "clean_break":
            let state = cleanBreakState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "ember_vigil":
            let state = emberVigilState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "limit_break":
            let target = def.params["threshold"] ?? 80
            let exercises = def.params["minExercises"] ?? 8
            let distinct = Set(analysis.prEvents.map(\.exerciseID)).count
            return BadgeProgress(
                fraction: min(Double(analysis.prEvents.count) / Double(target),
                              Double(distinct) / Double(exercises)),
                earnedLabel: "\(analysis.prEvents.count)/\(target) PRs · \(distinct)/\(exercises) lifts")
        case "triple_threat":
            let state = tripleThreatState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "forge_ladder":
            let state = forgeLadderState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "scanner_breaker":
            let threshold = def.params["threshold"] ?? 11_500
            let peak = plEvals.map(\.pl).max() ?? 0
            let power = Double(peak) / Double(threshold)
            let history = Double(loggedWeekCount(upTo: asOf)) / Double(def.params["historyWeeks"] ?? 8)
            return BadgeProgress(fraction: min(power, history),
                                 earnedLabel: "PL \(peak.formatted()) / \(threshold.formatted())")
        case "power_to_weight":
            return BadgeProgress(fraction: tipTheScalesState(def).progress)
        case "rival_slayer":
            let cycles = input.rivalCyclesCompleted
            if cycles >= (def.params["cycles"] ?? 1) { return BadgeProgress(fraction: 1) }
            // Before the first true final-form defeat, reveal depth is useful partial
            // progress: Form I = 0, Form II = 1/3, Form III = 2/3, defeat = 1.
            return BadgeProgress(fraction: Double(max(0, input.highestSeenRivalForm - 1)) / 3)
        case "singularity_witness":
            let target = Double(def.params["cycles"] ?? 2)
            return BadgeProgress(fraction: Double(input.rivalCyclesCompleted) / target)
        case "six_crowns":
            let state = everyCrownState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "ember_dynasty":
            let state = emberDynastyState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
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
            let state = goalGetterState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "take_aim":
            let state = takeAimState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "standing_orders":
            let state = standingOrdersState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "marksman":
            let state = marksmanState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "bullseye":
            return BadgeProgress(fraction: bullseyeState(def).progress)
        case "under_the_call":
            let state = underTheCallState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "spread_shot":
            let state = spreadShotState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "serial_achiever":
            let state = serialAchieverState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "called_shot":
            let state = calledShotState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "deadeye":
            let state = deadeyeState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "surge_rider", "even_trace", "verified_hypothesis", "rested_edge":
            let state = lumaRestedWorkoutState(def)
            return BadgeProgress(fraction: state.progress,
                                 earnedLabel: "\(lumaRestedWorkouts.count) rested workouts")
        case "lossless", "deload_discipline", "controlled_descent", "unified_theory":
            let state = lumaRecoveryCycleState(def)
            return BadgeProgress(fraction: state.progress,
                                 earnedLabel: "\(lumaRecoveryCycleEvidence(def).count) cycles")
        case "duty_cycle", "steady_state", "recovery_protocol", "perpetual_motion":
            let state = lumaRecoveryWeekState(def)
            return BadgeProgress(fraction: state.progress,
                                 earnedLabel: "\(lumaRecoveryWeeks.count) recovery weeks")
        case "explorer", "many_angles", "full_arsenal", "bottomless":
            let state = gosiArsenalMarkState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "full_circle", "no_weak_link", "full_spectrum", "master_of_arms":
            let state = gosiCoverageWeekState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "well_tended", "perfect_form", "no_cold_corners", "wellspring_eternal":
            let state = gosiCoverageBlockState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "momentum", "bounce_back", "second_wind", "phoenix":
            let state = zynForwardSessionState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "quiet_answer", "chain_reaction", "hidden_reserve", "still_thunder":
            let state = zynForwardWeekState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "live_current", "undercurrent", "unbowed", "greencrown":
            let state = zynCurrentBlockState(def)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "raised_bar":
            return BadgeProgress(fraction: raisedBarState(def).progress)
        case "baseline", "trim_the_sails", "cross_bearing", "master_of_seasons":
            let state = orinPassageState(def, stage: .departure)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "first_bearing", "steady_hand", "true_north", "polaris":
            let state = orinPassageState(def, stage: .bearing)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "first_watch", "set_the_course", "held_course", "great_circle":
            let state = orinPassageState(def, stage: .landfall)
            return BadgeProgress(fraction: state.progress, earnedLabel: state.label)
        case "range_warden":
            return BadgeProgress(fraction: rangeWardenState(def).progress)
        // Remaining event-only feats are intentionally binary.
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

    /// The frozen history behind one verified PR. Badge contracts use this instead
    /// of today's mutable best so an old-record age, prior-day count, or percentage
    /// margin can never move after the trophy is earned.
    private struct ImprovementEvidence {
        let event: ProgressionEngine.PREvent
        let priorBest: Int
        let priorDays: Int
        let priorRecordDate: Date?

        var gainFraction: Double {
            guard priorBest > 0 else { return 0 }
            return Double(event.e1RMGrams) / Double(priorBest) - 1
        }
    }

    private func improvementEvidence(for event: ProgressionEngine.PREvent)
        -> ImprovementEvidence {
        let eventDay = calendar.dateKey(for: event.date)
        let prior = analysis.effectiveSets.filter {
            guard $0.sample.exerciseID == event.exerciseID,
                  let verifiedAt = $0.verifiedAt else { return false }
            let activation = max($0.sample.completedAt, verifiedAt)
            return activation < event.date
                && calendar.dateKey(for: $0.sample.completedAt) != eventDay
        }
        let priorBest = prior.map(\.e1RMGrams).max() ?? 0
        let record = prior.filter { $0.e1RMGrams == priorBest }.max {
            max($0.sample.completedAt, $0.verifiedAt ?? .distantPast)
                < max($1.sample.completedAt, $1.verifiedAt ?? .distantPast)
        }
        return ImprovementEvidence(
            event: event,
            priorBest: priorBest,
            priorDays: Set(prior.map { calendar.dateKey(for: $0.sample.completedAt) }).count,
            priorRecordDate: record.map { max($0.sample.completedAt,
                                               $0.verifiedAt ?? $0.sample.completedAt) })
    }

    private var improvementEvidence: [ImprovementEvidence] {
        analysis.prEvents.map(improvementEvidence(for:))
    }

    private func maxPriorDaysForAnyExercise() -> Int {
        Dictionary(grouping: analysis.effectiveSets.filter { ($0.verifiedAt ?? .distantFuture) <= asOf },
                   by: { $0.sample.exerciseID })
            .values
            .map { Set($0.map { calendar.dateKey(for: $0.sample.completedAt) }).count }
            .max() ?? 0
    }

    private func prCountGrant(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let threshold = def.params["threshold"] ?? 1
        let minExercises = max(1, def.params["minExercises"] ?? 1)
        guard threshold >= 1 else { return nil }
        var count = 0
        var exercises: Set<UUID> = []
        for event in analysis.prEvents {
            count += 1
            exercises.insert(event.exerciseID)
            if count >= threshold, exercises.count >= minExercises {
                return BadgeGrant(key: def.key, earnedAt: event.date, valueSnapshot: count,
                                  workoutID: event.workoutID, exerciseID: event.exerciseID)
            }
        }
        return nil
    }

    private func tripleThreat(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        tripleThreatState(def).grant
    }

    private func tripleThreatState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let needed = def.params["threshold"] ?? 3
        let minAgeWeeks = max(0, def.params["minRecordAgeWeeks"] ?? 4)
        var bucketsPerWeek: [Int: Set<Int>] = [:]
        var best = 0
        for evidence in improvementEvidence {
            guard let priorDate = evidence.priorRecordDate,
                  ProgressionEngine.daysBetween(priorDate, evidence.event.date,
                                                calendar: calendar) >= minAgeWeeks * 7,
                  let bucket = ProgressionEngine.strengthBucketIndex(
                    for: evidence.event.muscle) else { continue }
            let ordinal = ProgressionEngine.weekOrdinal(evidence.event.date, calendar: calendar)
            bucketsPerWeek[ordinal, default: []].insert(bucket)
            let covered = bucketsPerWeek[ordinal, default: []].count
            best = max(best, covered)
            if covered >= needed {
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: evidence.event.date,
                                      valueSnapshot: covered,
                                      workoutID: evidence.event.workoutID,
                                      exerciseID: evidence.event.exerciseID),
                    progress: 1,
                    label: "\(covered) of \(needed) regions this week")
            }
        }
        return ContractState(grant: nil, progress: Double(best) / Double(max(1, needed)),
                             label: "\(best) of \(needed) regions this week")
    }

    private func cleanBreakState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let minDays = max(1, def.params["minPriorDays"] ?? 4)
        let margin = Double(max(1, def.params["marginPercent"] ?? 3)) / 100
        var best = 0.0
        var bestDays = min(minDays, maxPriorDaysForAnyExercise())
        for evidence in improvementEvidence {
            bestDays = max(bestDays, min(minDays, evidence.priorDays))
            let preparation = Double(min(minDays, evidence.priorDays)) / Double(minDays)
            let gain = min(1, evidence.gainFraction / margin)
            best = max(best, 0.5 * preparation + 0.5 * gain)
            if evidence.priorDays >= minDays, evidence.gainFraction >= margin {
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: evidence.event.date,
                                      valueSnapshot: Int((evidence.gainFraction * 100).rounded()),
                                      workoutID: evidence.event.workoutID,
                                      exerciseID: evidence.event.exerciseID),
                    progress: 1,
                    label: "3%+ PR after \(evidence.priorDays) prior days")
            }
        }
        best = max(best, 0.5 * Double(bestDays) / Double(minDays))
        return ContractState(grant: nil, progress: min(0.99, best),
                             label: "\(bestDays) of \(minDays) prior days · then +3%")
    }

    private func emberVigilState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let target = max(1, def.params["prWeeks"] ?? 3)
        let shields = max(0, def.params["untrainedWeekShields"] ?? 1)
        guard let first = analysis.prEvents.first?.date else {
            return ContractState(grant: nil, progress: 0,
                                 label: "0 of \(target) PR weeks")
        }
        var run = 0
        var usedShields = 0
        var best = 0
        for start in ProgressionEngine.weekStarts(from: first,
                                                   upToWeekContaining: asOf,
                                                   calendar: calendar,
                                                   includeFinal: true) {
            guard let end = calendar.date(byAdding: .weekOfYear, value: 1, to: start) else { continue }
            let events = analysis.prEvents.filter { $0.date >= start && $0.date < end }
            let trained = completedWorkouts.contains {
                $0.startedAt >= start && $0.startedAt < end
            }
            if let finalEvent = events.last {
                run += 1
                best = max(best, run)
                if run >= target {
                    return ContractState(
                        grant: BadgeGrant(key: def.key, earnedAt: finalEvent.date,
                                          valueSnapshot: run,
                                          workoutID: finalEvent.workoutID,
                                          exerciseID: finalEvent.exerciseID),
                        progress: 1,
                        label: "\(target) of \(target) PR weeks")
                }
            } else if !trained, run > 0, usedShields < shields {
                usedShields += 1
            } else {
                run = 0
                usedShields = 0
            }
        }
        return ContractState(grant: nil, progress: Double(best) / Double(target),
                             label: "\(best) of \(target) PR weeks")
    }

    private func forgeLadderState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let target = max(1, def.params["threshold"] ?? 6)
        let windowWeeks = max(1, def.params["windowWeeks"] ?? 20)
        var best = 0
        for events in Dictionary(grouping: analysis.prEvents, by: \.exerciseID).values {
            let sorted = events.sorted { $0.date < $1.date }
            var start = 0
            for end in sorted.indices {
                while start < end,
                      ProgressionEngine.daysBetween(sorted[start].date, sorted[end].date,
                                                    calendar: calendar) > windowWeeks * 7 {
                    start += 1
                }
                let count = end - start + 1
                best = max(best, count)
                if count >= target {
                    let event = sorted[end]
                    return ContractState(
                        grant: BadgeGrant(key: def.key, earnedAt: event.date,
                                          valueSnapshot: count,
                                          workoutID: event.workoutID,
                                          exerciseID: event.exerciseID),
                        progress: 1,
                        label: "\(target) of \(target) PR days on one lift")
                }
            }
        }
        return ContractState(grant: nil, progress: Double(best) / Double(target),
                             label: "\(best) of \(target) PR days on one lift")
    }

    private func everyCrownState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let windowWeeks = max(1, def.params["windowWeeks"] ?? 12)
        let minAgeWeeks = max(1, def.params["minRecordAgeWeeks"] ?? 12)
        let minPriorDays = max(1, def.params["minPriorDays"] ?? 12)
        let candidates = improvementEvidence.filter {
            guard $0.priorDays >= minPriorDays, let old = $0.priorRecordDate else { return false }
            return ProgressionEngine.daysBetween(old, $0.event.date, calendar: calendar)
                >= minAgeWeeks * 7
        }
        var bestCovered = 0
        var bestRequired = max(1, requiredStrengthBuckets(in: lifetimeInterval(endingAt: asOf)).count)
        for evidence in candidates {
            let start = calendar.date(byAdding: .weekOfYear, value: -windowWeeks,
                                      to: evidence.event.date) ?? evidence.event.date
            let interval = DateInterval(start: start,
                                        end: evidence.event.date.addingTimeInterval(0.001))
            let required = requiredStrengthBuckets(in: interval)
            guard !required.isEmpty else { continue }
            let covered = Set(candidates.lazy.filter {
                $0.event.date >= interval.start && $0.event.date < interval.end
            }.compactMap {
                ProgressionEngine.strengthBucketIndex(for: $0.event.muscle)
            })
            let count = covered.intersection(required).count
            if Double(count) / Double(required.count) > Double(bestCovered) / Double(bestRequired) {
                bestCovered = count
                bestRequired = required.count
            }
            if covered.isSuperset(of: required) {
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: evidence.event.date,
                                      valueSnapshot: count,
                                      workoutID: evidence.event.workoutID,
                                      exerciseID: evidence.event.exerciseID),
                    progress: 1,
                    label: "\(count) of \(required.count) enabled crowns")
            }
        }
        return ContractState(grant: nil,
                             progress: Double(bestCovered) / Double(max(1, bestRequired)),
                             label: "\(bestCovered) of \(bestRequired) enabled crowns")
    }

    private func emberDynastyState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let target = max(1, def.params["months"] ?? 12)
        let minPriorDays = max(1, def.params["minPriorDays"] ?? 4)
        var months: Set<Int> = []
        for evidence in improvementEvidence where evidence.priorDays >= minPriorDays {
            let parts = calendar.dateComponents([.year, .month], from: evidence.event.date)
            let key = (parts.year ?? 0) * 100 + (parts.month ?? 0)
            guard months.insert(key).inserted else { continue }
            if months.count >= target {
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: evidence.event.date,
                                      valueSnapshot: months.count,
                                      workoutID: evidence.event.workoutID,
                                      exerciseID: evidence.event.exerciseID),
                    progress: 1,
                    label: "\(target) of \(target) Crowned Months")
            }
        }
        return ContractState(grant: nil, progress: Double(months.count) / Double(target),
                             label: "\(months.count) of \(target) Crowned Months")
    }

    private func scannerBreaker(_ def: ProgressionConfig.BadgeDef) -> BadgeGrant? {
        let threshold = def.params["threshold"] ?? 11_500
        for eval in plEvals where eval.pl >= threshold && meetsHistoryGate(def, at: eval.date) {
            return BadgeGrant(key: def.key, earnedAt: eval.date, valueSnapshot: eval.pl,
                              workoutID: nil, exerciseID: nil)
        }
        return nil
    }

    /// Tip the Scales freezes one global Strength Score baseline after eight logged
    /// weeks and recent evidence in every CURRENTLY enabled strength region, then
    /// rewards a ten-percent rise. Bodyweight is deliberately irrelevant. The same
    /// six-region normalization as the live Strength Score keeps a one-region lifter
    /// comparable with a six-region lifter, while disabled regions never contribute
    /// a zero or block the baseline.
    private func tipTheScalesState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let historyWeeks = max(1, def.params["historyWeeks"] ?? 8)
        let coverageDays = max(1, def.params["baselineWindowDays"] ?? 28)
        let minRegionDays = max(1, def.params["minRegionDays"] ?? 2)
        let improvement = Double(max(1, def.params["improvementPercent"] ?? 10)) / 100
        let enabled = Set(input.trackedMuscleGroups.compactMap {
            ProgressionEngine.strengthBucketIndex(for: $0)
        })
        guard !enabled.isEmpty else { return ContractState(grant: nil, progress: 0) }

        func strengthScore(at date: Date) -> Double? {
            let start = calendar.date(
                byAdding: .day, value: -config.powerLevel.strengthWindowDays, to: date) ?? date
            var best = Array(repeating: 0, count: ProgressionEngine.strengthBuckets.count)
            for record in analysis.effectiveSets {
                guard record.sample.completedAt > start,
                      record.sample.completedAt <= date,
                      let verifiedAt = record.verifiedAt, verifiedAt <= date,
                      let bucket = ProgressionEngine.strengthBucketIndex(
                        for: record.sample.muscle),
                      enabled.contains(bucket) else { continue }
                best[bucket] = max(best[bucket], record.e1RMGrams)
            }
            guard enabled.allSatisfy({ best[$0] > 0 }) else { return nil }
            let observed = enabled.reduce(0.0) {
                $0 + Units.pounds(fromGrams: best[$1])
            }
            return observed * Double(ProgressionEngine.strengthBuckets.count)
                / Double(enabled.count)
        }

        func hasRecentCoverage(at date: Date) -> Bool {
            let start = calendar.date(byAdding: .day, value: -coverageDays, to: date) ?? date
            var daysByBucket: [Int: Set<Int>] = [:]
            for record in analysis.effectiveSets {
                guard record.sample.completedAt > start,
                      record.sample.completedAt <= date,
                      let verifiedAt = record.verifiedAt, verifiedAt <= date,
                      let bucket = ProgressionEngine.strengthBucketIndex(
                        for: record.sample.muscle),
                      enabled.contains(bucket) else { continue }
                daysByBucket[bucket, default: []].insert(
                    calendar.dateKey(for: record.sample.completedAt))
            }
            return enabled.allSatisfy {
                (daysByBucket[$0]?.count ?? 0) >= minRegionDays
            }
        }

        let gateProgress = min(1,
            Double(loggedWeekCount(upTo: asOf)) / Double(historyWeeks))
        guard let baselineEval = plBreakdowns.first(where: {
            meetsHistoryGate(def, at: $0.date) && hasRecentCoverage(at: $0.date)
        }), let baseline = strengthScore(at: baselineEval.date), baseline > 0 else {
            return ContractState(grant: nil, progress: 0.5 * gateProgress)
        }

        let target = baseline * (1 + improvement)
        var best = baseline
        for eval in plBreakdowns where eval.date > baselineEval.date {
            guard let current = strengthScore(at: eval.date) else { continue }
            best = max(best, current)
            if current + 0.000_001 >= target {
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: eval.date,
                                      valueSnapshot: Int((current / baseline * 100).rounded()),
                                      workoutID: nil, exerciseID: nil),
                    progress: 1)
            }
        }
        let gainProgress = max(0, min(1, (best / baseline - 1) / improvement))
        return ContractState(grant: nil, progress: min(0.99, 0.5 + 0.5 * gainProgress))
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
        let effectiveSetCount: Int
        /// Every completed workout, even one below the qualification floor. This
        /// distinguishes a true week off from a very short or under-filled session.
        let loggedWorkoutCount: Int
        let qualifyingDayCount: Int
        let restedWorkoutCount: Int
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
            let loggedWorkoutCount = completedWorkouts.count {
                ($0.endedAt ?? .distantFuture) <= date
                    && $0.startedAt >= interval.start
                    && $0.startedAt < interval.end
            }
            let last = sessions.max { $0.endedAt < $1.endedAt }
            return WeekVolume(interval: interval,
                              tonnage: Double(verifiedTonnageGrams(in: interval)),
                              effectiveSetCount: sessions.reduce(0) {
                                  $0 + $1.qualifyingSetCount
                              },
                              loggedWorkoutCount: loggedWorkoutCount,
                              qualifyingDayCount: Set(sessions.map(\.dayKey)).count,
                              restedWorkoutCount: sessions.count {
                                  $0.workout.isRestedSurge
                              },
                              lastDate: last?.endedAt ?? min(interval.end, date),
                              workoutID: last?.workout.id)
        }
    }

    private struct ContractState {
        let grant: BadgeGrant?
        let progress: Double
        let label: String?

        init(grant: BadgeGrant?, progress: Double, label: String? = nil) {
            self.grant = grant
            self.progress = progress
            self.label = label
        }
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

    // MARK: Orin — eight-week Passages with phase-specific Landfalls

    private enum OrinPassageStage {
        case departure, bearing, landfall
    }

    private struct OrinStrengthReference {
        let bucket: Int
        let score: Int
        let observedAt: Date
        let workoutID: UUID
    }

    private struct OrinActiveWeekEvidence {
        let ordinal: Int
        let finalSession: ProgressionEngine.Session
    }

    private struct OrinLandfallEvidence {
        let passage: Int
        let phase: TrainingPhase
        let week: OrinActiveWeekEvidence
        let strengthRatio: Double
    }

    private struct OrinPassageAttempt {
        let passage: Int
        let phase: TrainingPhase
        var seedSessions: [ProgressionEngine.Session]
        var departure: ProgressionEngine.Session?
        var references: [UUID: OrinStrengthReference]
        var daysByWeek: [Int: Set<Int>]
        var latestSessionByWeek: [Int: ProgressionEngine.Session]
        var activeWeeks: [OrinActiveWeekEvidence]
        var lastCheckedWeekCount: Int
        var isInHeadwinds: Bool
    }

    private struct OrinPassageLedger {
        let departures: [Int: ProgressionEngine.Session]
        let bearings: [Int: OrinActiveWeekEvidence]
        let landfalls: [Int: OrinLandfallEvidence]
        let completedPassages: Int
        let currentPassage: Int
        let currentPhase: TrainingPhase?
        let currentSeedSessions: Int
        let currentActiveWeeks: Int
        let currentLastCheck: Int
        let currentHeadwinds: Bool
    }

    /// The current enabled strength scope, collapsed to the same six equal regions
    /// used by Strength Score. Disabled regions are absent immediately and therefore
    /// cannot lower Orin's trend; exercises in newly enabled regions begin neutral.
    private var orinEnabledStrengthBuckets: Set<Int> {
        Set(input.trackedMuscleGroups.compactMap {
            ProgressionEngine.strengthBucketIndex(for: $0)
        })
    }

    /// Freeze the most recent verified, like-for-like performance for each exercise
    /// inside the configured lookback. New exercises after departure never enter the
    /// frozen roster, so changing machines or swapping a Smith squat for a barbell
    /// squat cannot manufacture global improvement.
    private func orinStrengthReferences(at date: Date) -> [UUID: OrinStrengthReference] {
        let windowStart = calendar.date(
            byAdding: .day, value: -config.orinPassage.trendWindowDays, to: date) ?? date
        let enabled = orinEnabledStrengthBuckets
        var references: [UUID: OrinStrengthReference] = [:]

        for record in analysis.effectiveSets {
            guard record.sample.completedAt >= windowStart,
                  record.sample.completedAt <= date,
                  let verifiedAt = record.verifiedAt, verifiedAt <= date,
                  let bucket = ProgressionEngine.strengthBucketIndex(
                    for: record.sample.muscle),
                  enabled.contains(bucket) else { continue }
            let exerciseID = record.sample.exerciseID
            if let existing = references[exerciseID],
               existing.workoutID == record.sample.workoutID {
                references[exerciseID] = OrinStrengthReference(
                    bucket: existing.bucket,
                    score: max(existing.score, record.e1RMGrams),
                    observedAt: max(existing.observedAt, record.sample.completedAt),
                    workoutID: existing.workoutID)
            } else if references[exerciseID] == nil
                        || record.sample.completedAt > references[exerciseID]!.observedAt {
                references[exerciseID] = OrinStrengthReference(
                    bucket: bucket, score: record.e1RMGrams,
                    observedAt: record.sample.completedAt,
                    workoutID: record.sample.workoutID)
            }
        }
        return references
    }

    /// Overall Strength Trend is an equal-weight average of enabled strength regions.
    /// Inside a region, each frozen exercise is compared only with its own latest
    /// verified performance. Unrepeated readings carry forward neutrally, new
    /// exercises are ignored, and disabled regions are excluded.
    private func orinStrengthTrend(
        references: [UUID: OrinStrengthReference],
        after departure: Date,
        through checkpoint: Date
    ) -> (ratio: Double, repeatedExercises: Int) {
        let enabled = orinEnabledStrengthBuckets
        guard !enabled.isEmpty else { return (0, 0) }
        let frozenIDs = Set(references.keys)
        var latest: [UUID: OrinStrengthReference] = [:]

        for record in analysis.effectiveSets {
            let exerciseID = record.sample.exerciseID
            guard frozenIDs.contains(exerciseID),
                  record.sample.completedAt > departure,
                  record.sample.completedAt <= checkpoint,
                  let verifiedAt = record.verifiedAt, verifiedAt <= checkpoint,
                  let reference = references[exerciseID] else { continue }
            if let existing = latest[exerciseID],
               existing.workoutID == record.sample.workoutID {
                latest[exerciseID] = OrinStrengthReference(
                    bucket: reference.bucket,
                    score: max(existing.score, record.e1RMGrams),
                    observedAt: max(existing.observedAt, record.sample.completedAt),
                    workoutID: existing.workoutID)
            } else if latest[exerciseID] == nil
                        || record.sample.completedAt > latest[exerciseID]!.observedAt {
                latest[exerciseID] = OrinStrengthReference(
                    bucket: reference.bucket, score: record.e1RMGrams,
                    observedAt: record.sample.completedAt,
                    workoutID: record.sample.workoutID)
            }
        }

        var regionRatios: [Double] = []
        for bucket in enabled.sorted() {
            let bucketReferences = references.filter { $0.value.bucket == bucket }
            guard !bucketReferences.isEmpty else {
                regionRatios.append(1)
                continue
            }
            let ratios = bucketReferences.compactMap { exerciseID, reference -> Double? in
                guard reference.score > 0 else { return nil }
                let current = latest[exerciseID]?.score ?? reference.score
                return Double(current) / Double(reference.score)
            }
            regionRatios.append(ratios.isEmpty
                ? 1 : ratios.reduce(0, +) / Double(ratios.count))
        }
        guard !regionRatios.isEmpty else { return (0, latest.count) }
        return (regionRatios.reduce(0, +) / Double(regionRatios.count), latest.count)
    }

    private func orinLandfallFloor(for phase: TrainingPhase) -> Double {
        let percent: Int
        switch phase {
        case .bulking: percent = config.orinPassage.bulkFloorPercent
        case .maintaining: percent = config.orinPassage.maintainFloorPercent
        case .cutting: percent = config.orinPassage.cutFloorPercent
        }
        return Double(percent) / 100
    }

    /// Replays immutable workout-phase stamps into sequential Passages. A phase
    /// change recharts only the unfinished Passage. Completed Passages and already
    /// reached departure/bearing badges remain banked. Active Weeks require two
    /// qualifying days and a calendar week can never credit twice, so doubles and
    /// extra sets cannot accelerate the ladder.
    private func orinPassageLedger() -> OrinPassageLedger {
        let rules = config.orinPassage
        var departures: [Int: ProgressionEngine.Session] = [:]
        var bearings: [Int: OrinActiveWeekEvidence] = [:]
        var landfalls: [Int: OrinLandfallEvidence] = [:]
        var completedPassages = 0
        var creditedWeekOrdinals: Set<Int> = []
        var attempt: OrinPassageAttempt?

        func newAttempt(_ session: ProgressionEngine.Session,
                        passage: Int) -> OrinPassageAttempt {
            OrinPassageAttempt(
                passage: passage, phase: session.workout.phase,
                seedSessions: [session], departure: nil, references: [:],
                daysByWeek: [:], latestSessionByWeek: [:], activeWeeks: [],
                lastCheckedWeekCount: 0, isInHeadwinds: false)
        }

        for session in qualifying where !session.workout.isCasual {
            if attempt == nil {
                attempt = newAttempt(session, passage: completedPassages + 1)
            } else if attempt!.phase != session.workout.phase {
                attempt = newAttempt(session, passage: completedPassages + 1)
            } else if attempt!.departure == nil {
                attempt!.seedSessions.append(session)
            }

            guard var current = attempt else { continue }
            if current.departure == nil,
               current.seedSessions.count >= rules.baselineSessions {
                current.departure = session
                current.references = orinStrengthReferences(at: session.endedAt)
                if departures[current.passage] == nil {
                    departures[current.passage] = session
                }
                // The two departure workouts can make the first Active Week when
                // they occurred on distinct days inside the same calendar week.
                for seed in current.seedSessions {
                    let ordinal = ProgressionEngine.weekOrdinal(
                        seed.workout.startedAt, calendar: calendar)
                    current.daysByWeek[ordinal, default: []].insert(seed.dayKey)
                    current.latestSessionByWeek[ordinal] = seed
                }
            } else if current.departure != nil {
                let ordinal = ProgressionEngine.weekOrdinal(
                    session.workout.startedAt, calendar: calendar)
                current.daysByWeek[ordinal, default: []].insert(session.dayKey)
                current.latestSessionByWeek[ordinal] = session
            }

            if current.departure != nil {
                let eligibleOrdinals = current.daysByWeek.keys.sorted().filter { ordinal in
                    !creditedWeekOrdinals.contains(ordinal)
                        && (current.daysByWeek[ordinal]?.count ?? 0) >= rules.minActiveDays
                }
                for ordinal in eligibleOrdinals {
                    guard let finalSession = current.latestSessionByWeek[ordinal] else { continue }
                    let week = OrinActiveWeekEvidence(ordinal: ordinal,
                                                     finalSession: finalSession)
                    current.activeWeeks.append(week)
                    creditedWeekOrdinals.insert(ordinal)

                    if current.activeWeeks.count >= rules.bearingWeeks,
                       bearings[current.passage] == nil {
                        bearings[current.passage] = current.activeWeeks[rules.bearingWeeks - 1]
                    }

                    let count = current.activeWeeks.count
                    let shouldCheck = count >= rules.landfallWeeks
                        && (count - rules.landfallWeeks).isMultiple(of: rules.retryWeeks)
                    if shouldCheck, let departure = current.departure {
                        current.lastCheckedWeekCount = count
                        let trend = orinStrengthTrend(
                            references: current.references,
                            after: departure.endedAt,
                            through: week.finalSession.endedAt)
                        let passes = trend.repeatedExercises >= rules.minRepeatedExercises
                            && trend.ratio + 0.000_000_1 >= orinLandfallFloor(for: current.phase)
                        if passes {
                            let evidence = OrinLandfallEvidence(
                                passage: current.passage, phase: current.phase,
                                week: week, strengthRatio: trend.ratio)
                            landfalls[current.passage] = evidence
                            completedPassages += 1
                            attempt = nil
                            break
                        }
                        current.isInHeadwinds = true
                    }
                }
            }

            if attempt != nil { attempt = current }
        }

        return OrinPassageLedger(
            departures: departures, bearings: bearings, landfalls: landfalls,
            completedPassages: completedPassages,
            currentPassage: completedPassages + 1,
            currentPhase: attempt?.phase,
            currentSeedSessions: attempt?.seedSessions.count ?? 0,
            currentActiveWeeks: attempt?.activeWeeks.count ?? 0,
            currentLastCheck: attempt?.lastCheckedWeekCount ?? 0,
            currentHeadwinds: attempt?.isInHeadwinds ?? false)
    }

    private func orinPassageState(_ def: ProgressionConfig.BadgeDef,
                                  stage: OrinPassageStage) -> ZynCounterState {
        let targetPassage = max(1, def.params["passage"] ?? 1)
        let rules = config.orinPassage
        let ledger = orinPassageLedger()

        switch stage {
        case .departure:
            if let session = ledger.departures[targetPassage] {
                return ZynCounterState(
                    grant: BadgeGrant(key: def.key, earnedAt: session.endedAt,
                                      valueSnapshot: targetPassage,
                                      workoutID: session.workout.id),
                    progress: 1,
                    label: "Passage \(targetPassage) departure set")
            }
        case .bearing:
            if let week = ledger.bearings[targetPassage] {
                return ZynCounterState(
                    grant: BadgeGrant(key: def.key,
                                      earnedAt: week.finalSession.endedAt,
                                      valueSnapshot: rules.bearingWeeks,
                                      workoutID: week.finalSession.workout.id),
                    progress: 1,
                    label: "Passage \(targetPassage) bearing reached")
            }
        case .landfall:
            if let landfall = ledger.landfalls[targetPassage] {
                let percent = Int((landfall.strengthRatio * 100).rounded())
                return ZynCounterState(
                    grant: BadgeGrant(key: def.key,
                                      earnedAt: landfall.week.finalSession.endedAt,
                                      valueSnapshot: landfall.passage,
                                      workoutID: landfall.week.finalSession.workout.id),
                    progress: 1,
                    label: "\(landfall.phase.title) Landfall · \(percent)% strength")
            }
        }

        if ledger.currentPassage < targetPassage {
            let priorNeeded = max(1, targetPassage - 1)
            return ZynCounterState(
                grant: nil,
                progress: min(0.99,
                    Double(ledger.completedPassages) / Double(priorNeeded)),
                label: "\(ledger.completedPassages) of \(targetPassage - 1) prior Passages")
        }

        if ledger.currentPassage == targetPassage {
            switch stage {
            case .departure:
                let count = min(rules.baselineSessions, ledger.currentSeedSessions)
                return ZynCounterState(
                    grant: nil,
                    progress: Double(count) / Double(rules.baselineSessions),
                    label: "\(count) of \(rules.baselineSessions) departure workouts")
            case .bearing:
                let count = min(rules.bearingWeeks, ledger.currentActiveWeeks)
                return ZynCounterState(
                    grant: nil,
                    progress: Double(count) / Double(rules.bearingWeeks),
                    label: "\(count) of \(rules.bearingWeeks) Active Weeks")
            case .landfall:
                if ledger.currentHeadwinds {
                    let next = max(rules.landfallWeeks,
                                   ledger.currentLastCheck + rules.retryWeeks)
                    let remaining = max(0, next - ledger.currentActiveWeeks)
                    return ZynCounterState(
                        grant: nil, progress: 0.99,
                        label: "Headwinds · recheck in \(remaining) Active Week\(remaining == 1 ? "" : "s")")
                }
                let count = min(rules.landfallWeeks, ledger.currentActiveWeeks)
                return ZynCounterState(
                    grant: nil,
                    progress: Double(count) / Double(rules.landfallWeeks),
                    label: "\(count) of \(rules.landfallWeeks) Active Weeks")
            }
        }

        // A later Passage can only exist after this stage was reached; this protects
        // the UI from a malformed historical import without inventing a new date.
        return ZynCounterState(grant: nil, progress: 0.99,
                               label: "Passage \(targetPassage) recorded")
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

    // MARK: Torren — immutable called-target receipts

    private struct CallReceipt {
        let goal: GoalSample
        let crossing: ProgressionEngine.EffectiveSetRecord
        let earnedAt: Date
        let bucket: Int
        let priorBest: Int
        let priorDays: Int
        let heldDays: Int
        let chaseDays: Int
        let nearMaxSessions: Int
        let landingFraction: Double
    }

    private struct CallReceiptState {
        let receipt: CallReceipt?
        let progress: Double
        let label: String
    }

    /// One frozen call receipt. `createdAt/startDate` is the declaration boundary;
    /// GoalEditor starts a new Goal when a PR call is changed, so all evidence before
    /// this point is immutable and every later set is unambiguously a chase attempt.
    private func callReceiptState(
        _ goal: GoalSample,
        marginPercent: Int,
        minPriorDays: Int,
        minOpenDays: Int,
        minChaseDays: Int,
        nearMaxSessions: Int = 0,
        nearMaxPercent: Int = 90,
        landingPercent: Int? = nil
    ) -> CallReceiptState {
        guard goal.kind == .prTarget, let exerciseID = goal.exerciseID,
              goal.targetValue > 0 else {
            return CallReceiptState(receipt: nil, progress: 0, label: "Set a PR target")
        }
        let declaration = max(goal.createdAt, goal.startDate)
        let prior = analysis.effectiveSets.filter {
            $0.sample.exerciseID == exerciseID
                && $0.sample.completedAt < declaration
                && ($0.verifiedAt ?? .distantFuture) <= declaration
        }
        let priorBest = prior.map(\.e1RMGrams).max() ?? 0
        let priorDays = Set(prior.map { calendar.dateKey(for: $0.sample.completedAt) }).count
        let bestRecord = prior.filter { $0.e1RMGrams == priorBest }.last ?? prior.last
        guard let muscle = bestRecord?.sample.muscle,
              let bucket = ProgressionEngine.strengthBucketIndex(for: muscle) else {
            let priorFraction = Double(priorDays) / Double(max(1, minPriorDays))
            return CallReceiptState(
                receipt: nil, progress: min(0.24, priorFraction * 0.24),
                label: "\(priorDays) of \(max(1, minPriorDays)) prior training days")
        }

        let margin = Double(max(0, marginPercent)) / 100
        let targetRatio = priorBest > 0
            ? Double(goal.targetValue) / (Double(priorBest) * (1 + margin)) : 0
        let scheduledClose = goal.endDate ?? asOf
        let completedClose = goal.completedAt ?? asOf
        let openClose = min(asOf, min(scheduledClose, completedClose))
        let searchClose = min(asOf, scheduledClose)
        let crossing = analysis.effectiveSets
            .filter {
                guard $0.sample.exerciseID == exerciseID,
                      $0.sample.completedAt >= declaration,
                      let verifiedAt = $0.verifiedAt else { return false }
                let activation = max($0.sample.completedAt, verifiedAt)
                return activation <= searchClose && $0.e1RMGrams >= goal.targetValue
            }
            .min {
                let lhs = max($0.sample.completedAt, $0.verifiedAt ?? .distantFuture)
                let rhs = max($1.sample.completedAt, $1.verifiedAt ?? .distantFuture)
                if lhs != rhs { return lhs < rhs }
                return $0.sample.workoutID.uuidString < $1.sample.workoutID.uuidString
            }
        let evidenceEnd = crossing.map {
            max($0.sample.completedAt, $0.verifiedAt ?? $0.sample.completedAt)
        } ?? openClose
        let heldDays = max(0, ProgressionEngine.daysBetween(declaration, evidenceEnd,
                                                             calendar: calendar))
        let chaseRecords = analysis.effectiveSets.filter {
            $0.sample.exerciseID == exerciseID
                && $0.sample.completedAt >= declaration
                && $0.sample.completedAt <= evidenceEnd
                && ($0.verifiedAt ?? .distantFuture) <= evidenceEnd
        }
        let chaseDays = Set(chaseRecords.map {
            calendar.dateKey(for: $0.sample.completedAt)
        }).count
        let nearFloor = Double(priorBest) * Double(max(0, nearMaxPercent)) / 100
        let nearSessions = Set(chaseRecords.lazy.filter {
            Double($0.e1RMGrams) >= nearFloor
        }.map { $0.sample.workoutID }).count
        let bestAfterCall = chaseRecords.map(\.e1RMGrams).max() ?? 0
        let crossingProgress = goal.targetValue > 0
            ? Double(bestAfterCall) / Double(goal.targetValue) : 0
        let landingLimit = landingPercent.map { 1 + Double(max(0, $0)) / 100 }
        let precisionProgress: Double = {
            guard let crossing, let landingLimit else { return crossing == nil ? 0 : 1 }
            let landing = Double(crossing.e1RMGrams) / Double(goal.targetValue)
            return min(1, landingLimit / max(landingLimit, landing))
        }()

        var components = [
            Double(priorDays) / Double(max(1, minPriorDays)),
            targetRatio,
            minOpenDays > 0 ? Double(heldDays) / Double(minOpenDays) : 1,
            minChaseDays > 0 ? Double(chaseDays) / Double(minChaseDays) : 1,
            min(1, crossingProgress),
        ]
        if nearMaxSessions > 0 {
            components.append(Double(nearSessions) / Double(nearMaxSessions))
        }
        if landingPercent != nil { components.append(precisionProgress) }
        let progress = min(1, components.min() ?? 0)
        let label = "\(chaseDays)/\(max(0, minChaseDays)) chase days · \(heldDays)/\(max(0, minOpenDays)) held"

        guard priorBest > 0,
              priorDays >= minPriorDays,
              Double(goal.targetValue) >= Double(priorBest) * (1 + margin),
              heldDays >= minOpenDays,
              chaseDays >= minChaseDays,
              nearSessions >= nearMaxSessions,
              let crossing else {
            return CallReceiptState(receipt: nil, progress: min(0.999, progress),
                                    label: label)
        }
        let landing = Double(crossing.e1RMGrams) / Double(goal.targetValue)
        if let landingLimit, landing > landingLimit {
            return CallReceiptState(receipt: nil, progress: min(0.999, progress),
                                    label: "Landed above the +\(landingPercent ?? 0)% window")
        }
        let earnedAt = max(crossing.sample.completedAt,
                           crossing.verifiedAt ?? crossing.sample.completedAt)
        return CallReceiptState(
            receipt: CallReceipt(goal: goal, crossing: crossing, earnedAt: earnedAt,
                                 bucket: bucket, priorBest: priorBest, priorDays: priorDays,
                                 heldDays: heldDays, chaseDays: chaseDays,
                                 nearMaxSessions: nearSessions, landingFraction: landing),
            progress: 1,
            label: "Call landed · \(chaseDays) chase days · \(heldDays) held")
    }

    private func callReceiptStates(for def: ProgressionConfig.BadgeDef,
                                   landingPercent: Int? = nil,
                                   nearMaxSessions: Int = 0) -> [CallReceiptState] {
        input.goals.filter { $0.kind == .prTarget && $0.exerciseID != nil }
            .sorted {
                if $0.createdAt != $1.createdAt { return $0.createdAt < $1.createdAt }
                return $0.id.uuidString < $1.id.uuidString
            }
            .map {
                callReceiptState(
                    $0,
                    marginPercent: def.params["marginPercent"] ?? 3,
                    minPriorDays: max(1, def.params["minPriorDays"] ?? 3),
                    minOpenDays: max(0, def.params["minOpenDays"] ?? 14),
                    minChaseDays: max(0, def.params["minChaseDays"] ?? 3),
                    nearMaxSessions: max(0, nearMaxSessions),
                    nearMaxPercent: def.params["nearMaxPercent"] ?? 90,
                    landingPercent: landingPercent)
            }
    }

    private func goalGetterState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let days = max(1, def.params["minOpenDays"] ?? 3)
        var best = 0.0
        var bestHeld = 0
        for goal in input.goals.sorted(by: { $0.createdAt < $1.createdAt }) {
            let end = min(asOf, goal.completedAt ?? asOf)
            let held = max(0, ProgressionEngine.daysBetween(goal.createdAt, end,
                                                             calendar: calendar))
            bestHeld = max(bestHeld, min(days, held))
            let holdProgress = min(1, Double(held) / Double(days))
            best = max(best, 0.5 * holdProgress + (goal.completedAt == nil ? 0 : 0.5))
            if held >= days, let completedAt = goal.completedAt, completedAt <= asOf {
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: completedAt,
                                      valueSnapshot: held, exerciseID: goal.exerciseID),
                    progress: 1,
                    label: "Goal held \(held) days and completed")
            }
        }
        return ContractState(grant: nil, progress: min(0.99, best),
                             label: "\(bestHeld) of \(days) days held · then complete")
    }

    private func takeAimState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let minPrior = max(1, def.params["minPriorDays"] ?? 3)
        let neededDays = max(1, def.params["minChaseDays"] ?? 2)
        let windowDays = max(1, def.params["windowDays"] ?? 14)
        let margin = Double(max(0, def.params["marginPercent"] ?? 3)) / 100
        var best = 0.0
        var bestLabel = "Call +3%, then train twice within 14 days"
        for goal in input.goals where goal.kind == .prTarget {
            guard let exerciseID = goal.exerciseID else { continue }
            let declaration = max(goal.createdAt, goal.startDate)
            let prior = analysis.effectiveSets.filter {
                $0.sample.exerciseID == exerciseID
                    && $0.sample.completedAt < declaration
                    && ($0.verifiedAt ?? .distantFuture) <= declaration
            }
            let priorBest = prior.map(\.e1RMGrams).max() ?? 0
            let priorDays = Set(prior.map { calendar.dateKey(for: $0.sample.completedAt) }).count
            let deadline = calendar.date(byAdding: .day, value: windowDays,
                                         to: declaration) ?? declaration
            // Editing a PR target ends the original call, even inside its 14-day window.
            let chaseEnd = min(asOf, deadline, goal.endDate ?? asOf)
            let chase = analysis.effectiveSets.filter {
                $0.sample.exerciseID == exerciseID
                    && $0.sample.completedAt >= declaration
                    && $0.sample.completedAt <= chaseEnd
                    && ($0.verifiedAt ?? .distantFuture) <= chaseEnd
            }
            let days = Dictionary(grouping: chase, by: {
                calendar.dateKey(for: $0.sample.completedAt)
            }).values.compactMap { records in records.min { $0.sample.completedAt < $1.sample.completedAt } }
                .sorted { $0.sample.completedAt < $1.sample.completedAt }
            let priorPart = Double(priorDays) / Double(minPrior)
            let marginPart = priorBest > 0
                ? Double(goal.targetValue) / (Double(priorBest) * (1 + margin)) : 0
            let chasePart = Double(days.count) / Double(neededDays)
            let progress = min(1, min(priorPart, min(marginPart, chasePart)))
            if progress > best {
                best = progress
                bestLabel = "\(days.count) of \(neededDays) chase days · \(priorDays)/\(minPrior) prior days"
            }
            if priorDays >= minPrior,
               Double(goal.targetValue) >= Double(priorBest) * (1 + margin),
               days.count >= neededDays {
                let evidence = days[neededDays - 1]
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: evidence.sample.completedAt,
                                      valueSnapshot: days.count,
                                      workoutID: evidence.sample.workoutID,
                                      exerciseID: exerciseID),
                    progress: 1,
                    label: "\(neededDays) of \(neededDays) chase days inside \(windowDays) days")
            }
        }
        return ContractState(grant: nil, progress: min(0.99, best), label: bestLabel)
    }

    private struct StandingWeekEvidence {
        let week: Int
        let earnedAt: Date
        let workoutID: UUID
        let exerciseID: UUID
    }

    private func standingOrdersState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let target = max(1, def.params["weeks"] ?? 2)
        let standingDays = max(1, def.params["minStandingDays"] ?? 4)
        var evidenceByWeek: [Int: StandingWeekEvidence] = [:]
        for goal in input.goals where goal.kind == .prTarget {
            guard let exerciseID = goal.exerciseID else { continue }
            let declaration = max(goal.createdAt, goal.startDate)
            let close = min(asOf, min(goal.completedAt ?? asOf, goal.endDate ?? asOf))
            guard close >= declaration else { continue }
            for weekStart in ProgressionEngine.weekStarts(
                from: declaration, upToWeekContaining: close,
                calendar: calendar, includeFinal: true) {
                guard let weekEnd = calendar.date(byAdding: .weekOfYear, value: 1,
                                                  to: weekStart) else { continue }
                let overlapStart = max(declaration, weekStart)
                let overlapEnd = min(close, weekEnd.addingTimeInterval(-0.001))
                guard overlapEnd >= overlapStart else { continue }
                let dayCount = ProgressionEngine.daysBetween(overlapStart, overlapEnd,
                                                              calendar: calendar) + 1
                guard dayCount >= standingDays else { continue }
                let trained = analysis.effectiveSets.filter {
                    $0.sample.exerciseID == exerciseID
                        && $0.sample.completedAt >= overlapStart
                        && $0.sample.completedAt <= overlapEnd
                }.min { $0.sample.completedAt < $1.sample.completedAt }
                guard let trained else { continue }
                let fourthDay = calendar.date(byAdding: .day, value: standingDays - 1,
                                              to: calendar.startOfDay(for: overlapStart))
                    ?? overlapStart
                let earnedAt = max(trained.sample.completedAt, fourthDay)
                guard earnedAt <= close else { continue }
                let ordinal = ProgressionEngine.weekOrdinal(weekStart, calendar: calendar)
                let item = StandingWeekEvidence(week: ordinal, earnedAt: earnedAt,
                                                workoutID: trained.sample.workoutID,
                                                exerciseID: exerciseID)
                if evidenceByWeek[ordinal].map({ $0.earnedAt > earnedAt }) ?? true {
                    evidenceByWeek[ordinal] = item
                }
            }
        }
        let banked = evidenceByWeek.values.sorted { $0.earnedAt < $1.earnedAt }
        if banked.count >= target {
            let item = banked[target - 1]
            return ContractState(
                grant: BadgeGrant(key: def.key, earnedAt: item.earnedAt,
                                  valueSnapshot: target, workoutID: item.workoutID,
                                  exerciseID: item.exerciseID),
                progress: 1,
                label: "\(target) of \(target) standing-call weeks")
        }
        return ContractState(grant: nil, progress: Double(banked.count) / Double(target),
                             label: "\(banked.count) of \(target) standing-call weeks")
    }

    private func marksmanState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let states = callReceiptStates(for: def)
        if let receipt = states.compactMap(\.receipt).min(by: { $0.earnedAt < $1.earnedAt }) {
            return ContractState(
                grant: BadgeGrant(key: def.key, earnedAt: receipt.earnedAt,
                                  valueSnapshot: Int((receipt.landingFraction * 100).rounded()),
                                  workoutID: receipt.crossing.sample.workoutID,
                                  exerciseID: receipt.goal.exerciseID),
                progress: 1,
                label: "Called shot landed")
        }
        let best = states.max { $0.progress < $1.progress }
        return ContractState(grant: nil, progress: best?.progress ?? 0,
                             label: best?.label ?? "Declare a +3% call")
    }

    private struct NearMaxDay {
        let dayKey: Int
        let date: Date
        let workoutID: UUID
        let exerciseID: UUID
    }

    private func underTheCallState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let target = max(1, def.params["nearMaxDays"] ?? 16)
        let windowWeeks = max(1, def.params["windowWeeks"] ?? 18)
        let nearFraction = Double(def.params["nearMaxPercent"] ?? 90) / 100
        var byDay: [Int: NearMaxDay] = [:]
        for goal in input.goals where goal.kind == .prTarget {
            guard let exerciseID = goal.exerciseID else { continue }
            let declaration = max(goal.createdAt, goal.startDate)
            let prior = analysis.effectiveSets.filter {
                $0.sample.exerciseID == exerciseID
                    && $0.sample.completedAt < declaration
                    && ($0.verifiedAt ?? .distantFuture) <= declaration
            }
            guard let priorBest = prior.map(\.e1RMGrams).max(), priorBest > 0 else { continue }
            let close = min(asOf, min(goal.completedAt ?? asOf, goal.endDate ?? asOf))
            for record in analysis.effectiveSets {
                guard record.sample.exerciseID == exerciseID,
                      record.sample.completedAt >= declaration,
                      record.sample.completedAt <= close,
                      let verified = record.verifiedAt, verified <= close,
                      Double(record.e1RMGrams) >= Double(priorBest) * nearFraction else { continue }
                let key = calendar.dateKey(for: record.sample.completedAt)
                let activation = max(record.sample.completedAt, verified)
                let item = NearMaxDay(dayKey: key, date: activation,
                                      workoutID: record.sample.workoutID,
                                      exerciseID: exerciseID)
                if byDay[key].map({ $0.date > activation }) ?? true { byDay[key] = item }
            }
        }
        let days = byDay.values.sorted { $0.date < $1.date }
        var start = 0
        var best = 0
        for end in days.indices {
            while start < end,
                  ProgressionEngine.daysBetween(days[start].date, days[end].date,
                                                calendar: calendar) > windowWeeks * 7 {
                start += 1
            }
            let count = end - start + 1
            best = max(best, count)
            if count >= target {
                let day = days[end]
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: day.date,
                                      valueSnapshot: count, workoutID: day.workoutID,
                                      exerciseID: day.exerciseID),
                    progress: 1,
                    label: "\(target) of \(target) near-max call days")
            }
        }
        return ContractState(grant: nil, progress: Double(best) / Double(target),
                             label: "\(best) of \(target) near-max call days")
    }

    private func enabledCallBucketTarget(_ configured: Int, at date: Date) -> Int {
        let start = calendar.date(byAdding: .day, value: -28, to: date) ?? date
        let required = requiredStrengthBuckets(in: DateInterval(
            start: start, end: date.addingTimeInterval(0.001)))
        return required.isEmpty ? 0 : min(max(1, configured), required.count)
    }

    private func spreadShotState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let receipts = callReceiptStates(for: def).compactMap(\.receipt)
            .sorted { $0.earnedAt < $1.earnedAt }
        let monthTarget = max(1, def.params["calendarMonths"] ?? 3)
        let configuredBuckets = max(1, def.params["buckets"] ?? 4)
        var months: Set<Int> = []
        var buckets: Set<Int> = []
        var best = 0.0
        var bestLabel = "0 regions · 0 months"
        for receipt in receipts {
            let parts = calendar.dateComponents([.year, .month], from: receipt.earnedAt)
            months.insert((parts.year ?? 0) * 100 + (parts.month ?? 0))
            buckets.insert(receipt.bucket)
            let bucketTarget = enabledCallBucketTarget(configuredBuckets, at: receipt.earnedAt)
            guard bucketTarget > 0 else { continue }
            let progress = min(Double(buckets.count) / Double(bucketTarget),
                               Double(months.count) / Double(monthTarget))
            if progress > best {
                best = progress
                bestLabel = "\(buckets.count)/\(bucketTarget) regions · \(months.count)/\(monthTarget) months"
            }
            if buckets.count >= bucketTarget, months.count >= monthTarget {
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: receipt.earnedAt,
                                      valueSnapshot: buckets.count,
                                      workoutID: receipt.crossing.sample.workoutID,
                                      exerciseID: receipt.goal.exerciseID),
                    progress: 1,
                    label: bestLabel)
            }
        }
        return ContractState(grant: nil, progress: min(0.99, best), label: bestLabel)
    }

    private func serialAchieverState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let target = max(1, def.params["threshold"] ?? 10)
        let exerciseTarget = max(1, def.params["exercises"] ?? 4)
        let receipts = callReceiptStates(for: def).compactMap(\.receipt)
            .sorted { $0.earnedAt < $1.earnedAt }
        var exercises: Set<UUID> = []
        for (index, receipt) in receipts.enumerated() {
            if let id = receipt.goal.exerciseID { exercises.insert(id) }
            let count = index + 1
            if count >= target, exercises.count >= exerciseTarget {
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: receipt.earnedAt,
                                      valueSnapshot: count,
                                      workoutID: receipt.crossing.sample.workoutID,
                                      exerciseID: receipt.goal.exerciseID),
                    progress: 1,
                    label: "\(count)/\(target) calls · \(exercises.count)/\(exerciseTarget) lifts")
            }
        }
        let progress = min(Double(receipts.count) / Double(target),
                           Double(exercises.count) / Double(exerciseTarget))
        return ContractState(grant: nil, progress: progress,
                             label: "\(receipts.count)/\(target) calls · \(exercises.count)/\(exerciseTarget) lifts")
    }

    private func calledShotState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let target = max(1, def.params["threshold"] ?? 6)
        let configuredBuckets = max(1, def.params["buckets"] ?? 5)
        let receipts = callReceiptStates(for: def).compactMap(\.receipt)
            .sorted { $0.earnedAt < $1.earnedAt }
        var buckets: Set<Int> = []
        var lastTarget = enabledCallBucketTarget(configuredBuckets, at: asOf)
        for (index, receipt) in receipts.enumerated() {
            buckets.insert(receipt.bucket)
            lastTarget = enabledCallBucketTarget(configuredBuckets, at: receipt.earnedAt)
            let count = index + 1
            if lastTarget > 0, count >= target, buckets.count >= lastTarget {
                return ContractState(
                    grant: BadgeGrant(key: def.key, earnedAt: receipt.earnedAt,
                                      valueSnapshot: count,
                                      workoutID: receipt.crossing.sample.workoutID,
                                      exerciseID: receipt.goal.exerciseID),
                    progress: 1,
                    label: "\(count)/\(target) calls · \(buckets.count)/\(lastTarget) regions")
            }
        }
        let bucketProgress = lastTarget > 0 ? Double(buckets.count) / Double(lastTarget) : 0
        return ContractState(
            grant: nil,
            progress: min(Double(receipts.count) / Double(target), bucketProgress),
            label: "\(receipts.count)/\(target) calls · \(buckets.count)/\(max(0, lastTarget)) regions")
    }

    private func deadeyeState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let nearTarget = max(1, def.params["nearMaxSessions"] ?? 8)
        let states = callReceiptStates(
            for: def,
            landingPercent: def.params["landingPercent"] ?? 3,
            nearMaxSessions: nearTarget)
        if let receipt = states.compactMap(\.receipt).min(by: { $0.earnedAt < $1.earnedAt }) {
            return ContractState(
                grant: BadgeGrant(key: def.key, earnedAt: receipt.earnedAt,
                                  valueSnapshot: receipt.nearMaxSessions,
                                  workoutID: receipt.crossing.sample.workoutID,
                                  exerciseID: receipt.goal.exerciseID),
                progress: 1,
                label: "Deadeye call landed within 3%")
        }
        let best = states.max { $0.progress < $1.progress }
        return ContractState(grant: nil, progress: best?.progress ?? 0,
                             label: best?.label ?? "Declare an 8% long-trained call")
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

    // MARK: Luma Q. — one recovery language, three visible counters

    /// A Rested Workout is already stamped by the shared Rested Surge authority. It
    /// is the first qualifying workout of local day D when the previous qualifying
    /// workout was 2...15 calendar days earlier. A one-day gap has no complete rest
    /// day; a gap of 16+ days is a comeback, not Rested Workout credit. Every credited
    /// event still clears the shared 25-minute / 8-effective-set workout floor.
    private var lumaRestedWorkouts: [ProgressionEngine.Session] {
        qualifying.filter(\.workout.isRestedSurge)
    }

    /// A Recovery Week needs two real training days and at least one Rested Workout.
    /// It deliberately ignores the workout plan, sleep logging, load, exercise names
    /// and total volume, so schedule/program edits cannot rewrite historical credit.
    private var lumaRecoveryWeeks: [WeekVolume] {
        completedWeekVolumes().filter {
            $0.qualifyingDayCount >= 2 && $0.restedWorkoutCount >= 1
        }
    }

    private func lumaRestedWorkoutState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let target = max(1, def.params["threshold"] ?? 5)
        let evidence = lumaRestedWorkouts
        guard evidence.count >= target else {
            return ContractState(grant: nil,
                                 progress: Double(evidence.count) / Double(target))
        }
        let session = evidence[target - 1]
        return ContractState(
            grant: BadgeGrant(key: def.key, earnedAt: session.endedAt,
                              valueSnapshot: target, workoutID: session.workout.id),
            progress: 1)
    }

    private func lumaRecoveryWeekState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let target = max(1, def.params["threshold"] ?? 7)
        let evidence = lumaRecoveryWeeks
        guard evidence.count >= target else {
            return ContractState(grant: nil,
                                 progress: Double(evidence.count) / Double(target))
        }
        let week = evidence[target - 1]
        return ContractState(
            grant: BadgeGrant(key: def.key, earnedAt: week.lastDate,
                              valueSnapshot: target, workoutID: week.workoutID),
            progress: 1)
    }

    private struct LumaRecoveryCycleLedger {
        let completions: [WeekVolume]
        /// Progress through the next cycle only: 0...0.75 while banking four
        /// Recovery Weeks, then 0.85 while the two-week return window is open.
        let nextCycleProgress: Double
    }

    /// One Recovery Cycle is intentionally set-count based rather than tonnage based.
    /// Getting stronger, switching equipment, or choosing heavier compounds cannot
    /// distort it. Four banked Recovery Weeks establish normal. The user must mark a
    /// later calendar week as a deload in Settings; that week qualifies when it is
    /// completely off or contains no more than 60% of the four-week median effective
    /// sets. A Recovery Week at 80%+ within the next two calendar weeks completes the
    /// cycle. The optional cadence is only a reminder and never rewrites past evidence.
    /// Completed cycles never reset, and a failed attempt erases no earlier cycle.
    private func lumaRecoveryCycleLedger(_ def: ProgressionConfig.BadgeDef)
        -> LumaRecoveryCycleLedger {
        let buildNeeded = max(1, def.params["buildRecoveryWeeks"] ?? 4)
        let deloadCeiling = Double(def.params["deloadCeilingPercent"] ?? 60) / 100
        let returnFloor = Double(def.params["returnFloorPercent"] ?? 80) / 100
        let returnWindow = max(1, def.params["returnWindowWeeks"] ?? 2)
        let weeks = completedWeekVolumes()

        var buildSetCounts: [Double] = []
        var candidate: (baseline: Double, deadlineIndex: Int)?
        var completions: [WeekVolume] = []

        for (index, week) in weeks.enumerated() {
            let isRecovery = week.qualifyingDayCount >= 2 && week.restedWorkoutCount >= 1

            if let open = candidate {
                if index <= open.deadlineIndex, isRecovery,
                   Double(week.effectiveSetCount) >= open.baseline * returnFloor {
                    completions.append(week)
                    candidate = nil
                    // The successful return is honest normal work, so it becomes
                    // the first of the four build weeks for the next cycle.
                    buildSetCounts = [Double(week.effectiveSetCount)]
                    continue
                }
                if index <= open.deadlineIndex {
                    continue
                }
                candidate = nil
            }

            let isDeclaredDeload = input.declaredDeloadWeekKeys.contains(
                calendar.isoWeekKey(for: week.interval.start))
            if buildSetCounts.count >= buildNeeded, isDeclaredDeload {
                let baseline = median(Array(buildSetCounts.suffix(buildNeeded)))
                let sets = Double(week.effectiveSetCount)
                let isFullWeekOff = week.loggedWorkoutCount == 0
                let isReducedTrainingWeek = week.loggedWorkoutCount > 0
                    && baseline > 0
                    && sets <= baseline * deloadCeiling
                if isFullWeekOff || isReducedTrainingWeek {
                    candidate = (baseline, index + returnWindow)
                    continue
                }
            }

            if isRecovery {
                buildSetCounts.append(Double(week.effectiveSetCount))
            }
        }

        let stage: Double
        if candidate != nil {
            stage = 0.85
        } else {
            stage = 0.75 * min(1, Double(buildSetCounts.count) / Double(buildNeeded))
        }
        return LumaRecoveryCycleLedger(completions: completions,
                                       nextCycleProgress: stage)
    }

    private func lumaRecoveryCycleEvidence(_ def: ProgressionConfig.BadgeDef)
        -> [WeekVolume] {
        lumaRecoveryCycleLedger(def).completions
    }

    private func lumaRecoveryCycleState(_ def: ProgressionConfig.BadgeDef) -> ContractState {
        let target = max(1, def.params["threshold"] ?? 1)
        let ledger = lumaRecoveryCycleLedger(def)
        guard ledger.completions.count >= target else {
            let progress = (Double(ledger.completions.count) + ledger.nextCycleProgress)
                / Double(target)
            return ContractState(grant: nil, progress: progress)
        }
        let week = ledger.completions[target - 1]
        return ContractState(
            grant: BadgeGrant(key: def.key, earnedAt: week.lastDate,
                              valueSnapshot: target, workoutID: week.workoutID),
            progress: 1)
    }

    // MARK: Gosi — one breadth language, three visible counters

    private struct GosiCounterState {
        let grant: BadgeGrant?
        let progress: Double
        let label: String
    }

    private struct GosiArsenalMark {
        let date: Date
        let workoutID: UUID
        let exerciseID: UUID
    }

    /// One Arsenal Mark is one PAIR of distinct local days on which the same
    /// exercise received at least two effective working sets. A one-off movement
    /// earns nothing, duplicate sessions on one day cannot accelerate the counter,
    /// and every additional honest pair still counts—there is no monthly cap.
    private func gosiArsenalMarks(_ def: ProgressionConfig.BadgeDef) -> [GosiArsenalMark] {
        let setsPerDay = max(1, def.params["setsPerExerciseDay"] ?? 2)
        let daysPerMark = max(1, def.params["daysPerMark"] ?? 2)
        let qualifyingWorkoutIDs = Set(qualifying.map(\.workout.id))
        var setsByExerciseAndDay: [UUID: [Int: Int]] = [:]
        var qualifyingDaysByExercise: [UUID: Int] = [:]
        var marks: [GosiArsenalMark] = []

        for record in analysis.effectiveSets
        where qualifyingWorkoutIDs.contains(record.sample.workoutID)
            && record.sample.completedAt <= asOf {
            let exerciseID = record.sample.exerciseID
            let day = calendar.dateKey(for: record.sample.completedAt)
            let count = (setsByExerciseAndDay[exerciseID]?[day] ?? 0) + 1
            setsByExerciseAndDay[exerciseID, default: [:]][day] = count
            guard count == setsPerDay else { continue }
            let dayCount = (qualifyingDaysByExercise[exerciseID] ?? 0) + 1
            qualifyingDaysByExercise[exerciseID] = dayCount
            if dayCount.isMultiple(of: daysPerMark) {
                marks.append(GosiArsenalMark(date: record.sample.completedAt,
                                             workoutID: record.sample.workoutID,
                                             exerciseID: exerciseID))
            }
        }
        return marks
    }

    private func gosiArsenalMarkState(_ def: ProgressionConfig.BadgeDef) -> GosiCounterState {
        let target = max(1, def.params["threshold"] ?? 12)
        let marks = gosiArsenalMarks(def)
        guard marks.count >= target else {
            return GosiCounterState(grant: nil,
                                    progress: Double(marks.count) / Double(target),
                                    label: "\(marks.count) arsenal marks")
        }
        let mark = marks[target - 1]
        return GosiCounterState(
            grant: BadgeGrant(key: def.key, earnedAt: mark.date,
                              valueSnapshot: target, workoutID: mark.workoutID,
                              exerciseID: mark.exerciseID),
            progress: 1,
            label: "\(target) arsenal marks")
    }

    private struct GosiCoverageWeekEvidence {
        let week: WeekVolume
        let requiredGroups: Int
        let coveredGroups: Int
        let passes: Bool
    }

    /// A Complete Coverage Week asks only for the user's enabled scope: two
    /// qualifying training days and at least two effective set-credits in every
    /// enabled group. Primary work earns one credit; the app-wide compound rule gives
    /// a secondary muscle half credit. This lets compounds cover real work without
    /// forcing isolation exercises, while the 28-day opt-out grace prevents toggling
    /// groups merely to close a week.
    private func gosiCoverageWeekEvidence(_ def: ProgressionConfig.BadgeDef)
        -> [GosiCoverageWeekEvidence] {
        let setsPerGroup = Double(max(1, def.params["setsPerGroup"] ?? 2))
        let trainingDays = max(1, def.params["trainingDays"] ?? 2)
        let qualifyingWorkoutIDs = Set(qualifying.map(\.workout.id))
        return completedWeekVolumes().map { week in
            let required = requiredGroups(in: week.interval)
            var credits: [Muscle: Double] = [:]
            for record in analysis.effectiveSets
            where record.sample.completedAt >= week.interval.start
                && record.sample.completedAt < week.interval.end
                && qualifyingWorkoutIDs.contains(record.sample.workoutID) {
                let primary = record.sample.muscle
                if Muscle.volumeGroups.contains(primary) {
                    credits[primary, default: 0] += 1
                }
                if let secondary = record.sample.secondaryMuscle,
                   secondary != primary, Muscle.volumeGroups.contains(secondary) {
                    credits[secondary, default: 0] += WeeklyHardSets.secondaryCredit
                }
            }
            let covered = required.count { (credits[$0] ?? 0) >= setsPerGroup }
            return GosiCoverageWeekEvidence(
                week: week,
                requiredGroups: required.count,
                coveredGroups: covered,
                passes: !required.isEmpty
                    && week.qualifyingDayCount >= trainingDays
                    && covered == required.count)
        }
    }

    private func gosiCoverageWeekState(_ def: ProgressionConfig.BadgeDef)
        -> GosiCounterState {
        let target = max(1, def.params["threshold"] ?? 3)
        let passes = gosiCoverageWeekEvidence(def).filter(\.passes)
        guard passes.count >= target else {
            return GosiCounterState(grant: nil,
                                    progress: Double(passes.count) / Double(target),
                                    label: "\(passes.count) coverage weeks")
        }
        let evidence = passes[target - 1]
        return GosiCounterState(
            grant: BadgeGrant(key: def.key, earnedAt: evidence.week.lastDate,
                              valueSnapshot: target, workoutID: evidence.week.workoutID),
            progress: 1,
            label: "\(target) coverage weeks")
    }

    private struct GosiCoverageBlockLedger {
        let completions: [WeekVolume]
        let partialProgress: Double
        let partialWeeks: Int
        let partialHits: Int
    }

    /// Coverage Blocks are fixed, non-overlapping four-week blocks anchored to the
    /// first completed training week. Three Complete Coverage Weeks make a pass.
    /// A failed block adds nothing and erases nothing, so the realm lane rewards a
    /// durable habit without demanding a brittle uninterrupted streak.
    private func gosiCoverageBlockLedger(_ def: ProgressionConfig.BadgeDef)
        -> GosiCoverageBlockLedger {
        let blockWeeks = max(1, def.params["blockWeeks"] ?? 4)
        let required = min(blockWeeks,
                           max(1, def.params["coverageWeeksRequired"] ?? 3))
        let rows = gosiCoverageWeekEvidence(def)
        var completions: [WeekVolume] = []
        let completeBlockCount = rows.count / blockWeeks
        for block in 0..<completeBlockCount {
            let start = block * blockWeeks
            let slice = rows[start..<(start + blockWeeks)]
            if slice.count(where: { $0.passes }) >= required, let last = slice.last {
                completions.append(last.week)
            }
        }

        let partial = Array(rows.suffix(rows.count % blockWeeks))
        let partialHits = partial.count(where: { $0.passes })
        let partialProgress = partial.isEmpty ? 0 : min(
            Double(partial.count) / Double(blockWeeks),
            Double(partialHits) / Double(required))
        return GosiCoverageBlockLedger(completions: completions,
                                       partialProgress: partialProgress,
                                       partialWeeks: partial.count,
                                       partialHits: partialHits)
    }

    private func gosiCoverageBlockState(_ def: ProgressionConfig.BadgeDef)
        -> GosiCounterState {
        let target = max(1, def.params["threshold"] ?? 1)
        let required = max(1, def.params["coverageWeeksRequired"] ?? 3)
        let ledger = gosiCoverageBlockLedger(def)
        guard ledger.completions.count >= target else {
            let noun = ledger.completions.count == 1 ? "block" : "blocks"
            let label = ledger.partialWeeks == 0
                ? "\(ledger.completions.count) coverage \(noun)"
                : "\(ledger.completions.count) blocks · \(ledger.partialHits)/\(required) this block"
            return GosiCounterState(
                grant: nil,
                progress: (Double(ledger.completions.count) + ledger.partialProgress)
                    / Double(target),
                label: label)
        }
        let week = ledger.completions[target - 1]
        return GosiCounterState(
            grant: BadgeGrant(key: def.key, earnedAt: week.lastDate,
                              valueSnapshot: target, workoutID: week.workoutID),
            progress: 1,
            label: "\(target) coverage \(target == 1 ? "block" : "blocks")")
    }

    /// Quarry in Balance — a single ISO week where the requested number of USER-ENABLED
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

    // MARK: Zyn — one momentum language, three visible counters

    private struct ZynCounterState {
        let grant: BadgeGrant?
        let progress: Double
        let label: String
    }

    private struct ZynForwardSessionEvidence {
        let session: ProgressionEngine.Session
        let judgedExercises: Int
        let averageChangePercent: Double
        let passes: Bool
    }

    /// A Forward Session is the first qualifying workout of a local day and must
    /// contain at least two exercises with prior history. For each repeated exercise,
    /// Sett compares the best productive working set with that exercise's own most
    /// recent qualifying session, caps that exercise's change at +/-5%, and averages
    /// the like-for-like percentages with equal weight. A non-negative average passes.
    /// New exercises are neutral, total set count cannot inflate the score, a second
    /// same-day workout cannot count, and program changes establish new references.
    private func zynForwardSessionEvidence(_ def: ProgressionConfig.BadgeDef)
        -> [ZynForwardSessionEvidence] {
        let minimumEstablished = max(1, def.params["minEstablishedExercises"] ?? 2)
        let changeCap = Double(max(1, def.params["exerciseChangeCapPercent"] ?? 5))
        let minimumAverage = Double(def.params["minimumAverageChangeBasisPoints"] ?? 0)
            / 100
        let recordsByWorkout = Dictionary(grouping: analysis.effectiveSets) {
            $0.sample.workoutID
        }
        var previousScores: [UUID: Double] = [:]
        var evidence: [ZynForwardSessionEvidence] = []

        for session in qualifying where !session.workout.isCasual {
            var scores: [UUID: Double] = [:]
            for record in recordsByWorkout[session.workout.id] ?? [] {
                let repCredit = ProgressionEngine.powerVolumeRepCredit(
                    record.sample.reps, effectiveSet: config.effectiveSet)
                // Extracted bodyweight movements already carry effective load. The
                // one-gram fallback lets a zero-load repetition exercise compare reps
                // with itself without ever making it comparable to another exercise.
                let score = Double(max(1, record.sample.weightGrams)) * repCredit
                scores[record.sample.exerciseID] = max(
                    scores[record.sample.exerciseID] ?? 0, score)
            }

            let changes = scores.keys.compactMap { exerciseID -> Double? in
                guard let current = scores[exerciseID],
                      let previous = previousScores[exerciseID], previous > 0 else { return nil }
                let percent = (current / previous - 1) * 100
                return min(changeCap, max(-changeCap, percent))
            }
            let average = changes.isEmpty
                ? 0 : changes.reduce(0, +) / Double(changes.count)
            let passes = changes.count >= minimumEstablished && average >= minimumAverage
            evidence.append(ZynForwardSessionEvidence(
                session: session,
                judgedExercises: changes.count,
                averageChangePercent: average,
                passes: passes))

            // The comparison is always like-for-like against the most recent day,
            // so a program edit never inflates or destroys another exercise's history.
            for (exerciseID, score) in scores { previousScores[exerciseID] = score }
        }
        return evidence
    }

    private func zynForwardSessionState(_ def: ProgressionConfig.BadgeDef)
        -> ZynCounterState {
        let target = max(1, def.params["threshold"] ?? 4)
        let passes = zynForwardSessionEvidence(def).filter(\.passes)
        guard passes.count >= target else {
            return ZynCounterState(
                grant: nil,
                progress: Double(passes.count) / Double(target),
                label: "\(passes.count) forward sessions")
        }
        let evidence = passes[target - 1]
        return ZynCounterState(
            grant: BadgeGrant(key: def.key, earnedAt: evidence.session.endedAt,
                              valueSnapshot: target,
                              workoutID: evidence.session.workout.id),
            progress: 1,
            label: "\(target) forward sessions")
    }

    private struct ZynForwardWeekEvidence {
        let week: WeekVolume
        let judgedSessions: Int
        let forwardSessions: Int
        let passes: Bool
    }

    /// A Forward Week is a completed calendar week with at least two judgeable
    /// sessions and at least one Forward Session. Additional workouts can help but
    /// can never turn a passing week into a failure. It reads no workout plan, split,
    /// weekly volume, PR target, or enabled-muscle roster. A missed or changing week
    /// adds no credit and never erases a previously banked week.
    private func zynForwardWeekEvidence(_ def: ProgressionConfig.BadgeDef)
        -> [ZynForwardWeekEvidence] {
        let minimumJudged = max(1, def.params["minJudgedSessions"] ?? 2)
        let minimumForward = max(1, def.params["minForwardSessions"] ?? 1)
        let minimumEstablished = max(1, def.params["minEstablishedExercises"] ?? 2)
        let sessionsByWeek = Dictionary(grouping: zynForwardSessionEvidence(def)) {
            ProgressionEngine.weekOrdinal($0.session.workout.startedAt,
                                           calendar: calendar)
        }
        return completedWeekVolumes().map { week in
            let ordinal = ProgressionEngine.weekOrdinal(week.interval.start,
                                                         calendar: calendar)
            let judged = (sessionsByWeek[ordinal] ?? []).filter {
                $0.judgedExercises >= minimumEstablished
            }
            let forward = judged.count(where: \.passes)
            return ZynForwardWeekEvidence(
                week: week,
                judgedSessions: judged.count,
                forwardSessions: forward,
                passes: judged.count >= minimumJudged
                    && forward >= minimumForward)
        }
    }

    private func zynForwardWeekState(_ def: ProgressionConfig.BadgeDef)
        -> ZynCounterState {
        let target = max(1, def.params["threshold"] ?? 3)
        let passes = zynForwardWeekEvidence(def).filter(\.passes)
        guard passes.count >= target else {
            return ZynCounterState(
                grant: nil,
                progress: Double(passes.count) / Double(target),
                label: "\(passes.count) forward weeks")
        }
        let evidence = passes[target - 1]
        return ZynCounterState(
            grant: BadgeGrant(key: def.key, earnedAt: evidence.week.lastDate,
                              valueSnapshot: target, workoutID: evidence.week.workoutID),
            progress: 1,
            label: "\(target) forward weeks")
    }

    private struct ZynCurrentBlockLedger {
        let completions: [WeekVolume]
        let partialProgress: Double
        let partialWeeks: Int
        let partialHits: Int
    }

    /// Current Blocks are fixed, non-overlapping four-week blocks anchored to the
    /// first completed week with two judgeable sessions. Three Forward Weeks make a
    /// pass. A failed block adds nothing and erases nothing; there is no streak and
    /// no way to accelerate the clock with additional same-day work.
    private func zynCurrentBlockLedger(_ def: ProgressionConfig.BadgeDef)
        -> ZynCurrentBlockLedger {
        let blockWeeks = max(1, def.params["blockWeeks"] ?? 4)
        let required = min(blockWeeks,
                           max(1, def.params["forwardWeeksRequired"] ?? 3))
        let minimumJudged = max(1, def.params["minJudgedSessions"] ?? 2)
        let allRows = zynForwardWeekEvidence(def)
        let rows: [ZynForwardWeekEvidence]
        if let anchor = allRows.firstIndex(where: {
            $0.judgedSessions >= minimumJudged
        }) {
            rows = Array(allRows[anchor...])
        } else {
            rows = []
        }

        var completions: [WeekVolume] = []
        let completeBlockCount = rows.count / blockWeeks
        for block in 0..<completeBlockCount {
            let start = block * blockWeeks
            let slice = rows[start..<(start + blockWeeks)]
            if slice.count(where: { $0.passes }) >= required, let last = slice.last {
                completions.append(last.week)
            }
        }

        let partial = Array(rows.suffix(rows.count % blockWeeks))
        let partialHits = partial.count(where: \.passes)
        let partialProgress = partial.isEmpty ? 0 : min(
            Double(partial.count) / Double(blockWeeks),
            Double(partialHits) / Double(required))
        return ZynCurrentBlockLedger(
            completions: completions,
            partialProgress: partialProgress,
            partialWeeks: partial.count,
            partialHits: partialHits)
    }

    private func zynCurrentBlockState(_ def: ProgressionConfig.BadgeDef)
        -> ZynCounterState {
        let target = max(1, def.params["threshold"] ?? 1)
        let required = max(1, def.params["forwardWeeksRequired"] ?? 3)
        let ledger = zynCurrentBlockLedger(def)
        guard ledger.completions.count >= target else {
            let noun = ledger.completions.count == 1 ? "block" : "blocks"
            let label = ledger.partialWeeks == 0
                ? "\(ledger.completions.count) current \(noun)"
                : "\(ledger.completions.count) blocks · \(ledger.partialHits)/\(required) this block"
            return ZynCounterState(
                grant: nil,
                progress: (Double(ledger.completions.count) + ledger.partialProgress)
                    / Double(target),
                label: label)
        }
        let week = ledger.completions[target - 1]
        return ZynCounterState(
            grant: BadgeGrant(key: def.key, earnedAt: week.lastDate,
                              valueSnapshot: target, workoutID: week.workoutID),
            progress: 1,
            label: "\(target) current \(target == 1 ? "block" : "blocks")")
    }

    // Retired comeback evaluators below remain available to historical ledger keys;
    // no live Zyn badge dispatches through them.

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
