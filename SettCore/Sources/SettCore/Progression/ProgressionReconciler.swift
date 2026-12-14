import Foundation
import SwiftData

/// SwiftData bridge for the pure ProgressionEngine: extracts value samples,
/// computes the derived snapshot, reconciles `BadgeAward` rows (insert newly
/// earned — badges are PERMANENT, never revoked once earned), refreshes the
/// `SaiyanState` display cache, and saves. Everything else is derived and never
/// source of truth — every call recomputes it from raw data, so it's idempotent.
@MainActor
public enum ProgressionReconciler {

    @discardableResult
    public static func reconcile(context: ModelContext, config: ProgressionConfig,
                                 highestSeenRivalForm: Int = 1,
                                 rivalCyclesCompleted: Int = 0,
                                 trackedMuscleGroups: Set<Muscle> = Set(Muscle.volumeGroups),
                                 muscleUntrackedSince: [Muscle: Date] = [:],
                                 declaredVacationWeekKeys: Set<String> = [],
                                 declaredDeloadWeekKeys: Set<String> = [],
                                 plannedDaysPerWeek: Int = 3,
                                 defaultRealmKey: String? = nil) throws -> ProgressionSnapshot {
        let now = Date.now
        let state = context.saiyanState()
        if state.progressionTimeZoneIdentifier == nil {
            state.progressionTimeZoneIdentifier = TimeZone.current.identifier
            state.updatedAt = now
            state.needsPush = true
        }
        let timeZone = state.progressionTimeZoneIdentifier.flatMap(TimeZone.init(identifier:))
            ?? .current
        let calendar = Calendar.settISO(timeZone: timeZone)

        // Extract each history graph once. Goal reconciliation and the progression
        // engine share these immutable snapshots instead of independently re-fetching.
        let history = SampleExtractor.historySamples(context: context)
        let sets = history.sets
        let workouts = history.workouts
        let sleep = SampleExtractor.sleepSamples(context: context)
        let routines = try context.fetch(FetchDescriptor<Routine>()).filter { $0.deletedAt == nil }
        let activeRoutineIDs = Set(routines.filter { !$0.isArchived }.map(\.id))
        let initialInput = ProgressionInput(
            sets: sets, workouts: workouts, sleep: sleep,
            goals: SampleExtractor.goalSamples(context: context),
            previousPeakPL: state.allTimePeakPL,
            firstWorkoutDate: workouts.map(\.startedAt).min(),
            highestSeenRivalForm: highestSeenRivalForm,
            rivalCyclesCompleted: rivalCyclesCompleted,
            trackedMuscleGroups: trackedMuscleGroups,
            muscleUntrackedSince: muscleUntrackedSince,
            activeRoutineIDs: activeRoutineIDs,
            declaredVacationWeekKeys: declaredVacationWeekKeys,
            declaredDeloadWeekKeys: declaredDeloadWeekKeys,
            plannedDaysPerWeek: plannedDaysPerWeek)
        let analysis = ProgressionEngine.analyze(
            input: initialInput, config: config, calendar: calendar, asOf: now)
        let verifiedPRs = ProgressionEngine.verifiedPREvidence(analysis: analysis, asOf: now)
        try reconcileGoals(context: context, sets: sets, workouts: workouts,
                           verifiedPRs: verifiedPRs, config: config,
                           calendar: calendar, now: now)

        let input = ProgressionInput(
            sets: sets,
            workouts: workouts,
            sleep: sleep,
            goals: SampleExtractor.goalSamples(context: context),
            previousPeakPL: state.allTimePeakPL,
            firstWorkoutDate: workouts.map(\.startedAt).min(),
            highestSeenRivalForm: highestSeenRivalForm,
            rivalCyclesCompleted: rivalCyclesCompleted,
            trackedMuscleGroups: trackedMuscleGroups,
            muscleUntrackedSince: muscleUntrackedSince,
            activeRoutineIDs: activeRoutineIDs,
            declaredVacationWeekKeys: declaredVacationWeekKeys,
            declaredDeloadWeekKeys: declaredDeloadWeekKeys,
            plannedDaysPerWeek: plannedDaysPerWeek
        )
        var snapshot = ProgressionEngine.compute(input: input, config: config,
                                                 calendar: calendar, asOf: now,
                                                 analysis: analysis)

        let liveKeys = try reconcileBadgeAwards(context: context, snapshot: snapshot, now: now)
        snapshot.unlockedRealmKeys.formUnion(RealmUnlocks.badgeRewards(for: liveKeys))

        // Only the six formerly free journey realms can be grandfathered.
        // Include archived routines, but never let a subsequent edit or a
        // stale synced selection grant a locked background.
        if let stored = state.milestoneRealmKeysRaw {
            snapshot.unlockedRealmKeys.formUnion(stored.split(separator: ",").map(String.init))
        } else {
            var equipped = Set(routines.compactMap(\.domainRaw))
            if let defaultRealmKey { equipped.insert(defaultRealmKey) }
            snapshot.unlockedRealmKeys.formUnion(equipped.intersection(RealmUnlocks.journey))
        }
        // Later plan changes must not revoke a milestone. Patron rewards and
        // Storm Unbound are already permanent in the badge ledger.
        let milestones = RealmUnlocks.journey.union(["high_orbit", "year_one", "crimson_court"])
        state.milestoneRealmKeysRaw = snapshot.unlockedRealmKeys.intersection(milestones)
            .sorted().joined(separator: ",")

        // SaiyanState display cache.
        state.powerLevel = snapshot.powerLevel
        state.allTimePeakPL = snapshot.allTimePeakPL
        // Cast collapse: per-character tiers/XP are gone — the avatar's frame now
        // follows the USER's transformation form (a pure function of PL). The
        // legacy XP JSON cache is cleared but the column stays for sync stability.
        let formIndex = UserForm.form(forPL: snapshot.powerLevel).index
        state.transformationTier = TransformationTier(rawValue: min(formIndex, 4)) ?? .base
        state.characterXPJSON = "{}"
        state.updatedAt = now
        state.needsPush = true

        try context.save()
        return snapshot
    }

    // MARK: - Goal completion reconciliation

    private static func reconcileGoals(context: ModelContext, sets: [SetSample],
                                       workouts: [WorkoutSample],
                                       verifiedPRs: [VerifiedPREvidence],
                                       config: ProgressionConfig, calendar: Calendar,
                                       now: Date) throws {
        let goals = try context.fetch(FetchDescriptor<Goal>())
            .filter { $0.deletedAt == nil }
            .sorted {
                if $0.createdAt != $1.createdAt { return $0.createdAt > $1.createdAt }
                return $0.id.uuidString < $1.id.uuidString
            }
        for goal in goals {
            // Normalize rows written by older builds that stamped completion but left
            // them eligible to win an arbitrary `.first` active-goal lookup forever.
            if goal.completedAt != nil {
                if goal.isActive {
                    goal.isActive = false
                    goal.updatedAt = now
                    goal.needsPush = true
                }
                continue
            }
            guard goal.isActive else { continue }
            let sample = GoalSample(
                id: goal.id, kind: goal.kind, targetValue: goal.targetValue,
                exerciseID: goal.exerciseID, startDate: goal.startDate,
                endDate: goal.endDate, isActive: goal.isActive,
                completedAt: goal.completedAt, createdAt: goal.createdAt)
            let progress = GoalEvaluator.progress(
                goal: sample, setSamples: sets, workoutSamples: workouts,
                calendar: calendar, asOf: now, config: config,
                verifiedPREvidence: verifiedPRs)
            if progress.isComplete {
                goal.completedAt = now
                goal.isActive = false
                goal.updatedAt = now
                goal.needsPush = true
            }
        }
    }

    // MARK: - Badge ledger reconciliation

    private static func reconcileBadgeAwards(context: ModelContext,
                                             snapshot: ProgressionSnapshot, now: Date) throws -> Set<String> {
        let awards = try context.fetch(FetchDescriptor<BadgeAward>())
        // Semantic uniqueness is badge-key based. Old sync races could create two
        // UUID-distinct rows for one trophy; keep the earliest immutable evidence and
        // soft-delete the rest so the dedup itself syncs safely.
        let grouped = Dictionary(grouping: awards, by: \.badgeKey)
        var liveByKey: [String: BadgeAward] = [:]
        for (key, rows) in grouped {
            let live = rows.filter { $0.deletedAt == nil }.sorted {
                if $0.earnedAt != $1.earnedAt { return $0.earnedAt < $1.earnedAt }
                return $0.id.uuidString < $1.id.uuidString
            }
            guard let canonical = live.first else { continue }
            liveByKey[key] = canonical
            for duplicate in live.dropFirst() {
                duplicate.deletedAt = now
                duplicate.updatedAt = now
                duplicate.needsPush = true
            }
        }
        // Any tombstoned row (from before badges became permanent, or arriving via
        // sync) is revived rather than duplicated when its badge is granted again.
        var tombstoneByKey: [String: BadgeAward] = [:]
        for (key, rows) in grouped where liveByKey[key] == nil {
            tombstoneByKey[key] = rows.filter { $0.deletedAt != nil }.sorted {
                if $0.earnedAt != $1.earnedAt { return $0.earnedAt < $1.earnedAt }
                return $0.id.uuidString < $1.id.uuidString
            }.first
        }

        // Insert newly earned badges — reviving a tombstone when one exists.
        for grant in snapshot.badges where liveByKey[grant.key] == nil {
            if let revived = tombstoneByKey[grant.key] {
                revived.deletedAt = nil
                revived.updatedAt = now
                revived.needsPush = true
                liveByKey[grant.key] = revived
            } else {
                let award = BadgeAward(badgeKey: grant.key, earnedAt: grant.earnedAt,
                                       workoutID: grant.workoutID, exerciseID: grant.exerciseID,
                                       valueSnapshot: grant.valueSnapshot,
                                       catalogVersion: 3, now: now)
                context.insert(award)
                liveByKey[grant.key] = award
            }
        }

        // Badges are PERMANENT: once earned, the original date and evidence snapshot
        // are immutable even if later history/settings would derive a different first
        // satisfying moment. A disappeared grant likewise leaves its row untouched.
        return Set(liveByKey.keys)
    }
}
