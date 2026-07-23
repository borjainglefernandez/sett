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
                                 highestSeenRivalForm: Int = 1) throws -> ProgressionSnapshot {
        let now = Date.now
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4

        let workouts = SampleExtractor.workoutSamples(context: context)
        let state = context.saiyanState()

        let input = ProgressionInput(
            sets: SampleExtractor.setSamples(context: context),
            workouts: workouts,
            sleep: SampleExtractor.sleepSamples(context: context),
            goals: SampleExtractor.goalSamples(context: context),
            previousPeakPL: state.allTimePeakPL,
            firstWorkoutDate: workouts.map(\.startedAt).min(),
            highestSeenRivalForm: highestSeenRivalForm
        )
        let snapshot = ProgressionEngine.compute(input: input, config: config,
                                                 calendar: calendar, asOf: now)

        try reconcileBadgeAwards(context: context, snapshot: snapshot, now: now)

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

    // MARK: - Badge ledger reconciliation

    private static func reconcileBadgeAwards(context: ModelContext,
                                             snapshot: ProgressionSnapshot, now: Date) throws {
        let awards = try context.fetch(FetchDescriptor<BadgeAward>())
        let live = awards.filter { $0.deletedAt == nil }
        var liveByKey: [String: BadgeAward] = [:]
        for award in live where liveByKey[award.badgeKey] == nil {
            liveByKey[award.badgeKey] = award
        }
        var grantsByKey: [String: BadgeGrant] = [:]
        for grant in snapshot.badges where grantsByKey[grant.key] == nil {
            grantsByKey[grant.key] = grant
        }
        // Any tombstoned row (from before badges became permanent, or arriving via
        // sync) is revived rather than duplicated when its badge is granted again.
        var tombstoneByKey: [String: BadgeAward] = [:]
        for award in awards where award.deletedAt != nil && tombstoneByKey[award.badgeKey] == nil {
            tombstoneByKey[award.badgeKey] = award
        }

        // Insert newly earned badges — reviving a tombstone when one exists.
        for grant in snapshot.badges where liveByKey[grant.key] == nil {
            if let revived = tombstoneByKey[grant.key] {
                revived.deletedAt = nil
                revived.earnedAt = grant.earnedAt
                revived.workoutID = grant.workoutID
                revived.exerciseID = grant.exerciseID
                revived.valueSnapshot = grant.valueSnapshot
                revived.updatedAt = now
                revived.needsPush = true
            } else {
                let award = BadgeAward(badgeKey: grant.key, earnedAt: grant.earnedAt,
                                       workoutID: grant.workoutID, exerciseID: grant.exerciseID,
                                       valueSnapshot: grant.valueSnapshot, now: now)
                context.insert(award)
            }
        }

        // Badges are PERMANENT: once earned they are never revoked, even if the
        // evidence is later edited or deleted. A badge whose grant disappears simply
        // keeps its last-known row (frozen below), rather than being soft-deleted.

        // Refresh drifted grant fields on rows whose badge is STILL granted (an edit
        // can move the earliest satisfying moment). A badge no longer granted is left
        // frozen at its earned values — permanence, not a revoke.
        for award in live {
            guard let grant = grantsByKey[award.badgeKey] else { continue }
            if award.earnedAt != grant.earnedAt
                || award.valueSnapshot != grant.valueSnapshot
                || award.workoutID != grant.workoutID
                || award.exerciseID != grant.exerciseID {
                award.earnedAt = grant.earnedAt
                award.valueSnapshot = grant.valueSnapshot
                award.workoutID = grant.workoutID
                award.exerciseID = grant.exerciseID
                award.updatedAt = now
                award.needsPush = true
            }
        }
    }
}
