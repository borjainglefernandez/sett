import Foundation
import SwiftData
import SwiftUI
import SettCore

/// Thin observable wrapper around the ProgressionEngine: recomputes the derived
/// snapshot (PL, XP, badges, tiers) from raw data and reconciles BadgeAward rows.
@MainActor
@Observable
public final class ProgressionStore {
    public private(set) var snapshot: ProgressionSnapshot?
    public private(set) var config: ProgressionConfig?
    /// The most recent refresh failure. A failed refresh never clears `snapshot`, so
    /// every surface can keep presenting the last coherent reading while a later
    /// invalidation retries the calculation.
    public private(set) var lastRecomputeErrorMessage: String?
    /// Advances once whenever a newly reconciled, internally coherent snapshot is
    /// published. Views can key small presentation caches to this scalar instead of
    /// comparing or re-extracting the complete history arrays.
    public private(set) var snapshotRevision: UInt64 = 0
    /// The resolved weekly commitment used by the snapshot/streak surfaces. It is
    /// captured with the same revision so Power does not maintain duplicate Goal and
    /// Routine queries merely to rediscover this value during rendering.
    public private(set) var plannedDaysPerWeek: Int = 3
    private let settings: UserSettingsStore?
    private var rivalState: RivalState?
    private var rivalContext: ModelContext?
    private var requestedRevision: UInt64 = 1
    private var completedRevision: UInt64 = 0
    private var pendingRecomputeTask: Task<Void, Never>?
    private var progressionCalendar: Calendar = .settISO()
    private static var canonicalTimeZone: TimeZone = .current
    private var cachedRivalPace = 0

    public var snapshotPowerLevel: Int { snapshot?.powerLevel ?? 0 }
    var unlockedRealmKeys: Set<String> { snapshot?.unlockedRealmKeys ?? RealmUnlocks.free }

    /// Take a single reading at workout start. An imported preset cannot
    /// equip a locked realm, and changing settings later cannot move a session.
    func sessionRealm(preferred: String?, fallback: String) -> String {
        if let preferred, unlockedRealmKeys.contains(preferred) { return preferred }
        return unlockedRealmKeys.contains(fallback) ? fallback : "nebula"
    }

    /// The power-level trajectory (one point per training day, oldest → now).
    /// Derived fresh every recompute — no persisted time series, so it stays a
    /// pure function of history and backfills retroactively.
    public var powerLevelHistory: [PLPoint] { snapshot?.powerLevelHistory ?? [] }

    /// What the CURRENT power level is made of: strength core, recent-work bonus,
    /// and consistency bonus. The three values add back to the live reading.
    public var powerLevelComposition: PLComposition? {
        guard let snapshot, snapshot.powerLevel > 0, let config else { return nil }
        return PowerLevelBreakdown.composition(
            strengthScore: snapshot.strengthScore,
            weeklyVolumeLb: snapshot.weeklyVolumeLb,
            consistencyMultiplier: snapshot.consistencyMultiplier,
            openingRamp: snapshot.openingRamp,
            config: config)
    }

    /// What MOVED the power level over the trailing `days` window — a signed split
    /// across strength / volume / consistency that sums exactly to the delta. The
    /// baseline is the last trajectory point at or before the window's start (else the
    /// earliest point we have); nil until two distinct-day points exist, or when the
    /// baseline is already the latest point (nothing to attribute).
    public func powerLevelAttribution(overDays days: Int) -> PLAttribution? {
        guard let config else { return nil }
        let history = powerLevelHistory
        guard history.count >= 2, let latest = history.last else { return nil }
        let cal = progressionCalendar
        let cutoff = cal.date(byAdding: .day, value: -days, to: cal.startOfDay(for: .now)) ?? .now
        let baseline = history.last { $0.date <= cutoff } ?? history[0]
        guard baseline.date != latest.date else { return nil }
        return PowerLevelBreakdown.attribution(from: baseline, to: latest, config: config)
    }

    /// ISO calendar (Monday weeks) so the weekly buckets match the streak engine.
    /// The PL change per ISO week over the trailing `weeks` — the week-by-week rhythm
    /// of the climb (rest weeks read as a flat 0). Derived from powerLevelHistory, so
    /// it stays retroactive and needs no stored series.
    public func powerLevelWeeklyChanges(weeks: Int = 12) -> [WeeklyPLChange] {
        PowerLevelBreakdown.weeklyChanges(history: powerLevelHistory,
                                          calendar: progressionCalendar, weeks: weeks)
    }

    public init(settings: UserSettingsStore? = nil) {
        self.settings = settings
        do {
            self.config = try ProgressionConfig.load()
        } catch {
            self.config = nil
            self.lastRecomputeErrorMessage = String(describing: error)
        }
    }

    /// Force a fresh reading now. Mutation paths that require the result in the same
    /// transaction (for example finishing a workout) use this API.
    public func recompute(context: ModelContext) {
        pendingRecomputeTask?.cancel()
        pendingRecomputeTask = nil
        requestedRevision &+= 1
        performRecompute(context: context, revision: requestedRevision)
    }

    /// Refresh only when no successful snapshot exists or a mutation invalidated it.
    /// Long-lived tabs use this on entry so selecting Power/Progress does not repeat
    /// the launch-time full-history reconciliation.
    public func recomputeIfNeeded(context: ModelContext) {
        guard snapshot == nil || completedRevision != requestedRevision else { return }
        pendingRecomputeTask?.cancel()
        pendingRecomputeTask = nil
        performRecompute(context: context, revision: requestedRevision)
    }

    /// Mark progression inputs dirty and coalesce same-run-loop mutation bursts into
    /// one reconciliation. The revision check prevents an older cancelled task from
    /// publishing after a newer invalidation.
    public func invalidate(context: ModelContext) {
        requestedRevision &+= 1
        let revision = requestedRevision
        pendingRecomputeTask?.cancel()
        pendingRecomputeTask = Task { @MainActor [weak self] in
            await Task.yield()
            guard let self, !Task.isCancelled,
                  revision == self.requestedRevision else { return }
            self.pendingRecomputeTask = nil
            self.performRecompute(context: context, revision: revision)
        }
    }

    private func performRecompute(context: ModelContext, revision: UInt64) {
        guard let config else { return }
        configureProgressionCalendar(context: context)
        prepareRivalState(context: context)
        let evaluatedForm = highestSeenRivalForm
        let evaluatedCycles = completedRivalCycles
        let planTarget = resolvedPlanTarget(context: context)
        do {
            // Publish only a complete reconciliation. In particular, never replace a
            // valid snapshot with nil because a transient fetch/save failed.
            snapshot = try reconcileSnapshot(context: context, config: config,
                                              highestSeenRivalForm: evaluatedForm,
                                              rivalCyclesCompleted: evaluatedCycles,
                                              plannedDaysPerWeek: planTarget)
            plannedDaysPerWeek = planTarget
            snapshotRevision &+= 1
            lastRecomputeErrorMessage = nil
        } catch {
            lastRecomputeErrorMessage = String(describing: error)
            return
        }
        advanceRival()
        recordHighestSeenRivalForm()
        // Rival transitions are born during this recompute. Reconcile once more only
        // when one moved so Rival Slayer / Singularity Witnessed join the same finish
        // ceremony instead of waiting for another workout or app launch.
        let liveCycles = completedRivalCycles
        if highestSeenRivalForm != evaluatedForm || liveCycles != evaluatedCycles {
            do {
                snapshot = try reconcileSnapshot(context: context, config: config,
                                                  highestSeenRivalForm: highestSeenRivalForm,
                                                  rivalCyclesCompleted: liveCycles,
                                                  plannedDaysPerWeek: planTarget)
            } catch {
                // The first pass is still coherent and remains visible. Leave this
                // revision unresolved so the next tab entry/invalidation retries.
                lastRecomputeErrorMessage = String(describing: error)
                return
            }
        }
        // Capture both closes after a possible surge/victory so the historical rival
        // line preserves what the user actually faced at this week's close.
        recordWeeklyPLSample()
        refreshUnlockedPatrons(context: context)
        seedPatronAcknowledgedIfNeeded()
        seedFormBaselineIfNeeded()
        do {
            try context.save()
            completedRevision = revision
        } catch {
            lastRecomputeErrorMessage = String(describing: error)
        }
    }

    private func reconcileSnapshot(context: ModelContext, config: ProgressionConfig,
                                   highestSeenRivalForm: Int,
                                   rivalCyclesCompleted: Int,
                                   plannedDaysPerWeek: Int) throws -> ProgressionSnapshot {
        try ProgressionReconciler.reconcile(
            context: context, config: config,
            highestSeenRivalForm: highestSeenRivalForm,
            rivalCyclesCompleted: rivalCyclesCompleted,
            trackedMuscleGroups: settings?.trackedMuscleGroups ?? Set(Muscle.volumeGroups),
            muscleUntrackedSince: settings?.muscleUntrackedSince ?? [:],
            declaredVacationWeekKeys: settings?.declaredVacationWeekKeys ?? [],
            declaredDeloadWeekKeys: settings?.declaredDeloadWeekKeys ?? [],
            plannedDaysPerWeek: plannedDaysPerWeek,
            defaultRealmKey: settings?.chamberBackground)
    }

    private func configureProgressionCalendar(context: ModelContext) {
        let state = context.saiyanState()
        let timeZone = state.progressionTimeZoneIdentifier
            .flatMap(TimeZone.init(identifier:)) ?? .current
        progressionCalendar = .settISO(timeZone: timeZone)
        Self.canonicalTimeZone = timeZone
    }

    /// The USER's transformation frame (cast collapse: per-character tiers are gone;
    /// the avatar wears the user's own form, a pure function of PL).
    public var userFormTier: TransformationTier {
        TransformationTier(rawValue: min(UserForm.form(forPL: snapshotPowerLevel).index, 4)) ?? .base
    }

    // MARK: - Rival state machine (the endless race)
    //
    // The engine hands us an absence-frozen, independent-growth
    // BASELINE (snapshot.rivalPL) and the qualifying day-starts; the STORE owns the
    // per-cycle form machine — a real three-climb race — persisted in SwiftData:
    //   • Each form has a base PL (formStartPL) and a growth clock (formStartDate). His
    //     effective PL creeps up daily, but only across weeks the user actually trained.
    //   • Out-climb the current form and Vexeth SURGES: his base leaps 12% clear of the
    //     user and the NEXT form is revealed (pendingRivalFormReveal). So Star -> Nova ->
    //     Singularity are three distinct fights — the Singularity can't be revealed and
    //     beaten in one tick.
    //   • Out-climb the surged Form 3 and the defeated state is frozen. Cycle 1
    //     rebirths only after Vego's complete Gold set; Form 1 can then be summoned at 1.25× the user.
    //   • Every form follows the same predetermined compound curve. A zero-session
    //     week never advances him, and his curve never reads or copies the user's pace.
    // The engine stays a pure function of history; all persisted state lives here.

    private enum RivalKeys {
        static let cycle = "sett.rival.cycle"
        static let currentForm = "sett.rival.currentForm"   // this cycle's form, 1...3
        static let formStartPL = "sett.rival.formStartPL"   // current form's base (surge base)
        static let formStartDate = "sett.rival.formStartDate" // current form's growth clock
        static let formReveal = "sett.rival.formReveal"     // 2/3 when a form just revealed
        static let announce = "sett.rival.announce"         // rebirth just fired
        static let highestSeenForm = "sett.rival.highestSeenForm"
        static let plHistory = "sett.plHistory"             // [isoWeekKey: PL], trailing 8
        // Legacy keys (pre form-machine) — read only to migrate an in-flight cycle.
        static let startPL = "sett.rival.startPL"
        static let weeklyGrowth = "sett.rival.weeklyGrowth"
        static let cycleStart = "sett.rival.cycleStart"

        static let migrated: [String] = [cycle, currentForm, formStartPL, formStartDate,
                                         formReveal, announce, highestSeenForm, plHistory,
                                         startPL, weeklyGrowth, cycleStart]
    }

    /// Resolve the same current weekly ask used by Home: frequency goal first;
    /// in weekday mode the union of scheduled days caps it; otherwise the default is 3.
    private func resolvedPlanTarget(context: ModelContext) -> Int {
        let goals = (try? context.fetch(FetchDescriptor<Goal>())) ?? []
        let goal = goals
            .filter { $0.deletedAt == nil && $0.isActive && $0.kind == .frequency }
            .sorted {
                if $0.createdAt != $1.createdAt { return $0.createdAt > $1.createdAt }
                return $0.id.uuidString < $1.id.uuidString
            }
            .first?.targetValue ?? 3
        guard settings?.scheduleMode == .weekday else { return max(1, min(7, goal)) }
        let routines = (try? context.fetch(FetchDescriptor<Routine>())) ?? []
        let mask = routines.filter { $0.deletedAt == nil && !$0.isArchived }
            .reduce(0) { $0 | $1.daysOfWeekMask }
        let scheduled = mask.nonzeroBitCount
        return max(1, min(7, scheduled > 0 ? min(goal, scheduled) : goal))
    }

    /// One-shot migration of every legacy rival/defaults field into the SwiftData
    /// singleton. Defaults are cleared only after the row saves successfully.
    private func prepareRivalState(context: ModelContext) {
        let state = context.rivalState()
        rivalState = state
        rivalContext = context
        guard !state.migratedLegacyDefaults else {
            refreshRivalPaceCache()
            return
        }

        let defaults = UserDefaults.standard
        let cycle = max(1, defaults.integer(forKey: RivalKeys.cycle))
        state.cycle = cycle
        state.currentForm = max(1, defaults.integer(forKey: RivalKeys.currentForm))
        state.highestSeenForm = max(1, defaults.integer(forKey: RivalKeys.highestSeenForm))
        state.pendingFormReveal = {
            let value = defaults.integer(forKey: RivalKeys.formReveal)
            return (value == 2 || value == 3) ? value : nil
        }()
        state.rebirthAnnounce = defaults.bool(forKey: RivalKeys.announce)

        if defaults.object(forKey: RivalKeys.formStartPL) != nil {
            state.formStartPL = defaults.integer(forKey: RivalKeys.formStartPL)
            state.formStartDate = defaults.object(forKey: RivalKeys.formStartDate) as? Date
        } else if cycle > 1, defaults.object(forKey: RivalKeys.startPL) != nil {
            state.formStartPL = defaults.integer(forKey: RivalKeys.startPL)
            state.formStartDate = defaults.object(forKey: RivalKeys.cycleStart) as? Date
            state.currentForm = 1
        }
        state.weeklyPLHistory = defaults.dictionary(forKey: RivalKeys.plHistory) as? [String: Int] ?? [:]
        state.migratedLegacyDefaults = true
        state.updatedAt = .now
        state.needsPush = true

        do {
            try context.save()
            for key in RivalKeys.migrated { defaults.removeObject(forKey: key) }
        } catch {
            state.migratedLegacyDefaults = false
        }
        refreshRivalPaceCache()
    }

    private func touchRivalState() {
        rivalState?.updatedAt = .now
        rivalState?.needsPush = true
        if let rivalContext { try? rivalContext.save() }
        bumpRivalStateVersion()
    }

    public var rivalCycle: Int { max(1, rivalState?.cycle ?? 1) }

    /// Completed final-form victories. A deferred victory already counts even while
    /// Vexeth remains visibly defeated and the next cycle has not spawned yet.
    private var completedRivalCycles: Int {
        max(0, rivalCycle - 1) + ((rivalState?.awaitingRebirth ?? false) ? 1 : 0)
    }

    public var rivalAwaitingRebirth: Bool {
        _ = rivalStateVersion
        return rivalState?.awaitingRebirth ?? false
    }

    /// The defeated state remains visible until the user summons the next cycle.
    /// Cycle 1 becomes ready only after all Vego Gold objectives, including Rival
    /// Slayer, are present in the reconciled ledger.
    public var rivalRebirthReady: Bool {
        _ = rivalStateVersion
        guard let snapshot, let config else { return false }
        let required = Set(config.badges
            .filter { $0.character == .vego && $0.rarity == .gold }
            .map(\.key))
        return ProgressionEngine.rivalRebirthIsEligible(
            awaiting: rivalState?.awaitingRebirth ?? false,
            requiredGoldKeys: required,
            earnedKeys: Set(snapshot.badges.map(\.key)))
    }

    public func triggerRivalRebirth() {
        completeDeferredRivalRebirthIfEligible()
    }

    /// True right after a rebirth until the UI acknowledges it.
    public var rivalRebirthAnnounce: Bool {
        rivalState?.rebirthAnnounce ?? false
    }

    public func acknowledgeRivalRebirth() {
        rivalState?.rebirthAnnounce = false
        touchRivalState()
    }

    /// Vexeth's live PL and current form — the app-side authority for every rival
    /// surface. His PL is his form's base plus growth accrued over ACTIVE weeks since the
    /// form began, pro-rated by day so he creeps a little each day (never on a week the
    /// user skipped). Before the machine is seeded (no training yet) it defers to the
    /// engine baseline. Side-effect free — the surge/rebirth transitions run in
    /// `advanceRival()` during recompute.
    public var effectiveRival: (pl: Int, form: Int) {
        _ = rivalStateVersion   // observation hook
        // Pre-seed, Vexeth shows the floor as flavour only — the real base is scaled off
        // the user once there is enough of a reading to scale from (see seedRivalStateIfNeeded).
        let startPL = config?.rivalValues.minStartPL ?? 2_500
        guard let snapshot else { return (startPL, 1) }
        guard let state = rivalState, state.formStartPL > 0 else {
            return (snapshot.rivalPL, snapshot.rivalForm)
        }
        if state.awaitingRebirth {
            return (state.formStartPL, max(1, state.currentForm))
        }
        guard
              let formStartDate = state.formStartDate else {
            return (snapshot.rivalPL, snapshot.rivalForm)
        }
        let weeks = ProgressionEngine.rivalEffectiveWeeks(
            qualifyingDayStarts: snapshot.qualifyingDayStarts,
            clockStart: formStartDate, asOf: .now,
            calendar: progressionCalendar, proRateCurrentWeek: true)
        let pl = ProgressionEngine.rivalEffectivePL(
            base: state.formStartPL,
            weeklyGrowthRate: config?.rivalValues.weeklyGrowthRate ?? 0.005,
            weeks: weeks)
        return (pl, max(1, state.currentForm))
    }

    /// Tracked so @Observable views refresh when the SwiftData rival row moves.
    private var rivalStateVersion = 0
    private func bumpRivalStateVersion() { rivalStateVersion += 1 }

    /// One PL sample per ISO week (overwritten within the week), trailing 8 kept —
    /// enough for the pace math without storing a real time series.
    private func recordWeeklyPLSample() {
        guard let snapshot, let state = rivalState else { return }
        let key = progressionCalendar.isoWeekKey(for: .now)
        var userHistory = state.weeklyPLHistory
        var rivalHistory = state.weeklyRivalPLHistory
        userHistory[key] = snapshot.powerLevel
        rivalHistory[key] = effectiveRival.pl
        if userHistory.count > 8 {
            let sorted = userHistory.keys.sorted()
            for key in sorted.prefix(userHistory.count - 8) { userHistory.removeValue(forKey: key) }
        }
        if rivalHistory.count > 8 {
            let sorted = rivalHistory.keys.sorted()
            for key in sorted.prefix(rivalHistory.count - 8) { rivalHistory.removeValue(forKey: key) }
        }
        state.weeklyPLHistory = userHistory
        state.weeklyRivalPLHistory = rivalHistory
        state.updatedAt = .now
        state.needsPush = true
        refreshRivalPaceCache()
    }

    /// Mean weekly ΔPL over the trailing samples (0 when flat or insufficient data).
    public var trailingWeeklyPace: Int {
        cachedRivalPace
    }

    private func refreshRivalPaceCache() {
        let reading = ProgressionEngine.rivalTrailingWeeklyPace(
            weeklyPLCloses: rivalState?.weeklyPLHistory ?? [:],
            calendar: progressionCalendar, asOf: .now, window: 5)
        cachedRivalPace = reading.pace
    }

    /// Seed the form-machine state the first time the user has trained. Legacy cycle
    /// migration has already run in `prepareRivalState`.
    private func seedRivalStateIfNeeded() {
        guard let state = rivalState, let snapshot,
              let first = snapshot.qualifyingDayStarts.first else { return }
        var changed = false
        if state.formStartPL <= 0 {
            // Scale Vexeth's opening base off the USER, and only once there are enough
            // qualifying days to scale from. A fixed 3,000 sat below almost every opening
            // PL — a strong lifter's first upper day alone cleared it — so his entire
            // three-form arc plus a rebirth could be beaten inside the first week, while
            // onboarding still had him saying "you? starting from zero".
            let rival = config?.rivalValues
            let needed = rival?.seedAfterQualifyingDays ?? 4
            guard snapshot.qualifyingDayStarts.count >= needed else { return }
            let factor = rival?.startFactorOfOpeningPL ?? 1.35
            let floor = rival?.minStartPL ?? 2_500
            // Seed off the SETTLED projection, not the still-ramping reading. At the seed
            // point the opening calibration is only part-way in, so using the raw PL would
            // under-seed him and hand the user a rival they pass simply by finishing the
            // ramp. Dividing the ramp back out makes the base independent of exactly when
            // in the calibration we happen to seed.
            let ramp = max(0.0001, min(1, snapshot.openingRamp))
            let settledPL = Double(snapshot.powerLevel) / ramp
            state.formStartPL = max(floor, Int((settledPL * factor).rounded()))
            state.currentForm = 1
            // The growth clock starts when he actually takes the field, not at the
            // user's first-ever session.
            state.formStartDate = .now
            changed = true
        }
        // Defensive recovery for partial legacy defaults: a base without its clock
        // must not leave the durable rival machine permanently unable to advance.
        if state.formStartDate == nil, !state.awaitingRebirth {
            state.formStartDate = first
            changed = true
        }
        if changed {
            state.updatedAt = .now
            state.needsPush = true
        }
    }

    /// One tick of the form machine: seed if needed, then let the engine's pure step
    /// decide. Out-climbing a form makes Vexeth SURGE (base leaps clear of the user,
    /// next form revealed); out-climbing the final form freezes a victory state. At most one
    /// transition per recompute — the surge immediately re-takes the lead.
    private func advanceRival() {
        guard let snapshot else { return }
        seedRivalStateIfNeeded()
        guard let state = rivalState, state.formStartPL > 0 else { return }
        guard !state.awaitingRebirth else { return }
        // A form has to be WORN for a while before it can break. Without a dwell floor
        // the machine transitions the instant the user passes him — and during the
        // opening ramp that is every session, which collapsed the whole three-form arc
        // into ~8 days (4 for a beginner, whose first-ever workout triggered a surge).
        guard rivalFormDwellSatisfied(state: state) else { return }
        let eff = effectiveRival
        let surgeFactor = config?.rivalValues.surgeFactor ?? 1.12
        let step = ProgressionEngine.rivalFormStep(
            currentForm: eff.form,
            currentBasePL: state.formStartPL,
            effectivePL: eff.pl, userPL: snapshot.powerLevel, surgeFactor: surgeFactor)
        if step.rebirth {
            markRivalFinalVictory()
        } else if let revealed = step.revealed {
            state.currentForm = step.form
            state.formStartPL = step.formBasePL
            state.formStartDate = .now
            state.pendingFormReveal = revealed
            state.highestSeenForm = max(state.highestSeenForm, step.form)
            touchRivalState()
        }
    }

    /// Has the current form been worn long enough to be allowed to break? Both a
    /// calendar floor and a session floor must clear, so neither a long lay-off nor a
    /// burst of sessions alone can rush the arc.
    private func rivalFormDwellSatisfied(state: RivalState) -> Bool {
        guard let snapshot, let formStart = state.formStartDate else { return true }
        let rival = config?.rivalValues
        let minDays = rival?.minDaysPerForm ?? 21
        let minSessions = rival?.minSessionsPerForm ?? 8
        let days = progressionCalendar.dateComponents([.day], from: formStart, to: .now).day ?? 0
        let sessions = snapshot.qualifyingDayStarts.filter { $0 >= formStart }.count
        return days >= minDays && sessions >= minSessions
    }

    /// Freeze the defeated final form. The victory counts immediately for badge
    /// evaluation, but cycle 1 does not spawn again until Vego Gold is complete.
    private func markRivalFinalVictory() {
        guard let snapshot else { return }
        let rival = effectiveRival
        // Victory fires only when the FINAL (surged) form has been out-climbed.
        guard rival.form >= 3, snapshot.powerLevel > rival.pl else { return }
        guard let state = rivalState else { return }
        state.highestSeenForm = max(3, state.highestSeenForm)
        state.awaitingRebirth = true
        // Hold the number actually defeated. Clearing the clock freezes this victory
        // state even if the user keeps training before the Gold gate opens.
        state.formStartPL = rival.pl
        state.formStartDate = nil
        state.pendingFormReveal = nil
        touchRivalState()
    }

    /// Spawn the next cycle only after the complete Vego Gold set exists in the same
    /// reconciled snapshot. Rival Slayer itself is one of those objectives, so the
    /// final-form win can never skip straight through this gate.
    private func completeDeferredRivalRebirthIfEligible() {
        guard let snapshot, let config, let state = rivalState,
              state.awaitingRebirth else { return }
        let goldKeys = Set(config.badges
            .filter { $0.character == .vego && $0.rarity == .gold }
            .map(\.key))
        let earned = Set(snapshot.badges.map(\.key))
        guard ProgressionEngine.rivalRebirthIsEligible(
            awaiting: state.awaitingRebirth,
            requiredGoldKeys: goldKeys,
            earnedKeys: earned) else { return }

        let factor = config.rivalValues.rebirthFactorOfCurrentPL
        let newStart = ProgressionEngine.rivalRebirthStartPL(
            userPL: snapshot.powerLevel, factor: factor)
        state.cycle = rivalCycle + 1
        state.currentForm = 1
        state.formStartPL = newStart
        state.formStartDate = .now
        state.awaitingRebirth = false
        state.pendingFormReveal = nil
        state.rebirthAnnounce = true
        touchRivalState()
    }

    // MARK: - Rival form reveal (S2 plays the transform, then acks)

    /// 2 or 3 when Vexeth has just transformed and the UI hasn't acknowledged the reveal
    /// yet; nil otherwise. Mirrors the engine step's `revealed`. (Mirrors the
    /// rivalRebirthAnnounce template.)
    public var pendingRivalFormReveal: Int? {
        _ = rivalStateVersion   // observation hook
        guard let value = rivalState?.pendingFormReveal else { return nil }
        return (value == 2 || value == 3) ? value : nil
    }

    /// The UI has played the reveal — clear it so it won't fire again until the next form.
    public func acknowledgeRivalFormReveal() {
        rivalState?.pendingFormReveal = nil
        touchRivalState()
    }

    /// A single crimson-voiced line keyed to the current gap state — deterministic
    /// (week-stable, never random flicker), terse, and NEVER guilt: an absent user is
    /// met with patience. Data-driven, picked from a per-state bank.
    public var rivalTaunt: String {
        _ = rivalStateVersion   // observation hook
        let eff = effectiveRival
        let userPL = snapshotPowerLevel
        let pace = trailingWeeklyPace
        let growth = effectiveRivalGrowth
        // Stable within a week, varied across weeks/forms/cycles — no per-render flicker.
        let weekOrdinal = progressionCalendar.component(.weekOfYear, from: .now)
        let seed = abs(rivalCycle &* 31 &+ eff.form &+ weekOrdinal)

        let bank: [String]
        if rivalRebirthAnnounce {
            bank = ["Again. Higher.",
                    "You thought that was my ceiling? Cute.",
                    "The climb resets. I do not."]
        } else if rivalAwaitingRebirth {
            bank = ["The final restraint is broken. Finish your Gold ascent.",
                    "Victory stands. Your Gold path decides what returns."]
        } else if pendingRivalFormReveal != nil {
            bank = ["This is not my final form.",
                    "You've forced my hand.",
                    "Deeper, then. Follow if you can."]
        } else if userPL > eff.pl {
            bank = ["You've forced my hand.",
                    "A lead. Enjoy it while it lasts."]
        } else if pace > growth {
            bank = ["Your pace climbs. I feel it.",
                    "You gain. I notice.",
                    "Closer. I do not slow for it."]
        } else {
            bank = ["The gap holds. For now.",
                    "Still the climb. Take your time.",
                    "I am here when you are ready."]
        }
        return bank[seed % bank.count]
    }

    /// The weekly race: your PL (from the trajectory) against Vexeth's scripted PL at each
    /// ISO week over the trailing `weeks`. bone = you, crimson = Vexeth. Empty if there
    /// are fewer than two weeks to plot.
    public func rivalRaceLines(weeks: Int) -> [(weekStart: Date, you: Int, rival: Int)] {
        let you = powerLevelWeeklyChanges(weeks: weeks)
        guard you.count >= 2 else { return [] }
        let closes = (rivalState?.weeklyRivalPLHistory ?? [:]).compactMap {
            key, value -> (date: Date, pl: Int)? in
            guard let date = progressionCalendar.dateFromISOWeekKey(key) else { return nil }
            return (date, value)
        }.sorted { $0.date < $1.date }
        guard !closes.isEmpty else { return [] }

        var closeIndex = 0
        var lastRivalClose: Int?
        return you.compactMap { week in
            while closeIndex < closes.count, closes[closeIndex].date <= week.weekStart {
                lastRivalClose = closes[closeIndex].pl
                closeIndex += 1
            }
            guard let rival = lastRivalClose else { return nil }
            return (weekStart: week.weekStart, you: week.endPL, rival: rival)
        }
    }

    /// The deepest Vexeth form the user has ever witnessed (1…3) — a high-water
    /// mark, so a rebirth resetting him to form 1 never re-hides a form that has
    /// already been revealed. Bumps happen only in the recompute/rebirth paths;
    /// this getter is side-effect free.
    public var highestSeenRivalForm: Int {
        _ = rivalStateVersion   // observation hook
        return max(1, rivalState?.highestSeenForm ?? 1)
    }

    /// Raise the high-water mark to the rival's current form (never regresses).
    private func recordHighestSeenRivalForm() {
        guard let state = rivalState else { return }
        let form = effectiveRival.form
        if form > state.highestSeenForm {
            state.highestSeenForm = form
            touchRivalState()
        }
    }

    static func isoWeekKey(_ date: Date) -> String {
        Calendar.settISO(timeZone: canonicalTimeZone).isoWeekKey(for: date)
    }

    /// The rival's next full active-week increase at his current base. This is purely
    /// descriptive UI data; the configured percentage never reads the user's pace.
    public var effectiveRivalGrowth: Int {
        let base = max(0, rivalState?.formStartPL ?? config?.rivalValues.minStartPL ?? 2_500)
        let rate = config?.rivalValues.weeklyGrowthRate ?? 0.005
        return ProgressionEngine.rivalEffectivePL(base: base,
                                                  weeklyGrowthRate: rate,
                                                  weeks: 1) - base
    }

    /// Last completed week's ΔPL (last week's sample minus the week before's) —
    /// the Weekly Power Reading's headline. nil until two weekly samples exist.
    public var weeklyReadingDelta: Int? {
        let history = rivalState?.weeklyPLHistory ?? [:]
        let cal = progressionCalendar
        let lastWeek = cal.isoWeekKey(for: cal.date(byAdding: .day, value: -7, to: .now) ?? .now)
        let weekBefore = cal.isoWeekKey(for: cal.date(byAdding: .day, value: -14, to: .now) ?? .now)
        guard let a = history[lastWeek], let b = history[weekBefore] else { return nil }
        return a - b
    }

    /// This week's ΔPL so far (nil until last week has a sample) — the Weekly
    /// Power Reading's headline.
    public var plDeltaThisWeek: Int? {
        let history = rivalState?.weeklyPLHistory ?? [:]
        guard let snapshot else { return nil }
        let cal = progressionCalendar
        let lastWeekKey = cal.isoWeekKey(for: cal.date(byAdding: .day, value: -7, to: .now) ?? .now)
        guard let lastWeekPL = history[lastWeekKey] else { return nil }
        return snapshot.powerLevel - lastWeekPL
    }

    #if DEBUG
    public func debugSeedWeeklyPLHistory(_ values: [String: Int]) {
        guard let state = rivalState else { return }
        var history = state.weeklyPLHistory
        for (key, value) in values where history[key] == nil { history[key] = value }
        state.weeklyPLHistory = history
        touchRivalState()
    }
    #endif

    // MARK: - Form ascension surfacing (level-up banner + Power-tab odometer)
    //
    // The USER's form is a pure function of PL (UserForm — the endless Forms ladder).
    // Two app-side flags let the UI CELEBRATE a crossing OUTSIDE the finish screen —
    // the level-up should always get its beat, whether it happened on a triggering set,
    // via a recompute, or just by re-opening the app:
    //   • lastSeenFormIndex — the highest form rung the user has acknowledged; a higher
    //     current index means an unacknowledged ascension → the persistent banner shows.
    //   • lastViewedPL — the PL the Power tab last rolled its odometer to; the roll's
    //     START value on the next appearance, so re-opening after a gain animates from
    //     where you left off instead of snapping.
    // Both live in UserDefaults (mirroring the Rival-announce template) so the engine
    // stays a pure function of history. Reads are made @Observable-safe via a version bump.

    private enum FormKeys {
        static let lastSeenFormIndex = "sett.form.lastSeenIndex"
        static let lastViewedPL = "sett.power.lastViewedPL"
    }

    /// The user's current form on the endless ladder (pure function of PL). Unlike
    /// `userFormTier`, this is NOT clamped to 0…4 — it reads Zenith II, III, … so a
    /// crossing past Zenith is still detected.
    public var userForm: UserForm { UserForm.form(forPL: snapshotPowerLevel) }

    /// Progress through the current form, 0…1 — the Ki gauge's fill fraction.
    public var formProgress: Double { userForm.progress(snapshotPowerLevel) }

    /// Bumped when the ascension baseline is acknowledged, so @Observable views
    /// re-read the UserDefaults-backed pending state.
    private var formStateVersion = 0
    private func bumpFormStateVersion() { formStateVersion += 1 }

    /// Seed the ascension/odometer baselines to the CURRENT state the first time we
    /// ever compute — so an existing install (already at, say, RADIANT) doesn't fire a
    /// false "ascended" banner on first launch after this feature ships. Real crossings
    /// after the baseline is set still fire.
    private func seedFormBaselineIfNeeded() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: FormKeys.lastSeenFormIndex) == nil {
            defaults.set(userForm.index, forKey: FormKeys.lastSeenFormIndex)
        }
        if defaults.object(forKey: FormKeys.lastViewedPL) == nil {
            defaults.set(snapshotPowerLevel, forKey: FormKeys.lastViewedPL)
        }
    }

    /// The form to celebrate if the user has crossed a threshold since last
    /// acknowledged — nil once acknowledged (or before the baseline is seeded).
    public var pendingAscension: UserForm? {
        _ = formStateVersion   // observation hook
        guard let lastSeen = UserDefaults.standard.object(forKey: FormKeys.lastSeenFormIndex) as? Int
        else { return nil }
        return userForm.index > lastSeen ? userForm : nil
    }

    /// The user has seen the ascension banner — bank the current form so it won't
    /// show again until the next crossing.
    public func acknowledgeAscension() {
        UserDefaults.standard.set(userForm.index, forKey: FormKeys.lastSeenFormIndex)
        bumpFormStateVersion()
    }

    /// The PL last acknowledged by either Home's scanner or the Power odometer — the
    /// next readout's START value. Defaults to the current PL so a first-ever view
    /// never rolls from a stale/zero value.
    public var lastViewedPowerLevel: Int {
        UserDefaults.standard.object(forKey: FormKeys.lastViewedPL) as? Int ?? snapshotPowerLevel
    }

    /// Bank the current PL as seen by either readout.
    public func markPowerLevelViewed() {
        UserDefaults.standard.set(snapshotPowerLevel, forKey: FormKeys.lastViewedPL)
    }

    // MARK: - Patron awakenings (the cast assembles)
    //
    // Patrons are voices, not parallel ladders: each awakens when the user earns
    // their FIRST badge in that patron's domain (Vego, the starter, was always
    // here). Unlocks are DERIVED from the live BadgeAward ledger on every
    // recompute — no new SwiftData model, fully retroactive. Since badges are now
    // PERMANENT (never revoked), a patron never re-locks once awakened. Acks are
    // app-side (UserDefaults), mirroring the Rival-announce template, and the ack
    // set is never pruned so a ceremony can't replay.

    private enum PatronKeys {
        static let acknowledged = "sett.patrons.acknowledged"   // [CharacterKey rawValue]
        static let seeded = "sett.patrons.acknowledgedSeeded"   // one-shot baseline flag
    }

    /// The awakening analog of `seedFormBaselineIfNeeded`: on the FIRST run of the
    /// awakening system, pre-acknowledge every ALREADY-unlocked patron so an existing
    /// user (or a demo seed / backfill) isn't marched through a wall of retroactive
    /// "PATRON AWAKENED" ceremonies for patrons they woke long ago. A brand-new user
    /// has only Vego unlocked here, so nothing is banked and their first real unlock
    /// still announces. Runs after `refreshUnlockedPatrons`, guarded to once ever.
    private func seedPatronAcknowledgedIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: PatronKeys.seeded) else { return }
        var acknowledged = Set(UserDefaults.standard.stringArray(forKey: PatronKeys.acknowledged) ?? [])
        for patron in unlockedPatrons where patron != .vego {
            acknowledged.insert(patron.rawValue)
        }
        UserDefaults.standard.set(Array(acknowledged), forKey: PatronKeys.acknowledged)
        UserDefaults.standard.set(true, forKey: PatronKeys.seeded)
        bumpPatronStateVersion()
    }

    /// Patrons whose voices have awakened — refreshed from the badge ledger
    /// inside recompute(). Always contains Vego.
    public private(set) var unlockedPatrons: Set<CharacterKey> = [.vego]
    /// The live earned badge keys used to pay patron-specific portrait rungs.
    /// Kept beside the unlock set so every surface reads one reconciled ledger.
    public private(set) var earnedBadgeKeys: Set<String> = []

    /// Bumped when an awakening is acknowledged so @Observable views re-read the
    /// UserDefaults-backed pending state.
    private var patronStateVersion = 0
    private func bumpPatronStateVersion() { patronStateVersion += 1 }

    #if DEBUG
    /// Settings → DEBUG: force a specific patron's awakening ceremony on next
    /// appearance without earning the badge. Cleared by acknowledging it.
    public var debugForcedAwakening: CharacterKey?
    #endif

    /// Re-derive the unlocked set from the freshly reconciled badge ledger —
    /// same fetch-then-filter shape ProgressionReconciler uses for the same rows.
    private func refreshUnlockedPatrons(context: ModelContext) {
        let awards = (try? context.fetch(FetchDescriptor<BadgeAward>())) ?? []
        let liveKeys = Set(awards.lazy.filter { $0.deletedAt == nil }.map(\.badgeKey))
        earnedBadgeKeys = liveKeys
        unlockedPatrons = PatronUnlocks.unlockedPatrons(badgeKeys: liveKeys)
    }

    /// The portrait ladder for one patron, paid by badges in that patron's domain.
    public func patronFormTier(for patron: CharacterKey) -> TransformationTier {
        PatronUnlocks.formTier(for: patron, badgeKeys: earnedBadgeKeys)
    }

    /// The patron chassis currently available to the scanner. Vego's issued frame
    /// is the safe fallback until another patron's bronze Scouter badge is earned.
    public func patronScouterCharacter(for patron: CharacterKey) -> CharacterKey {
        PatronUnlocks.scouterCharacter(for: patron, badgeKeys: earnedBadgeKeys)
    }

    public func patronScouterRarity(for patron: CharacterKey) -> BadgeRarity? {
        PatronUnlocks.scouterRarity(for: patron, badgeKeys: earnedBadgeKeys)
    }

    public func patronScouterMaterial(for patron: CharacterKey) -> FrameMaterial {
        switch patronScouterRarity(for: patron) ?? .bronze {
        case .bronze: .iron
        case .silver: .steel
        case .gold: .gold
        case .legendary: .prismatic
        }
    }

    /// The awakening to celebrate, if any: the first patron in cast order that is
    /// unlocked but not yet acknowledged. Vego never announces — he starts unlocked.
    public var pendingPatronAwakening: CharacterKey? {
        _ = patronStateVersion   // observation hook
        #if DEBUG
        if let forced = debugForcedAwakening { return forced }
        #endif
        let acknowledged = Set(UserDefaults.standard.stringArray(forKey: PatronKeys.acknowledged) ?? [])
        return CharacterKey.allCases.first {
            $0 != .vego && unlockedPatrons.contains($0) && !acknowledged.contains($0.rawValue)
        }
    }

    /// The user has seen the awakening — bank it so it never announces again.
    public func acknowledgePatronAwakening() {
        #if DEBUG
        if debugForcedAwakening != nil {
            debugForcedAwakening = nil
            return
        }
        #endif
        guard let pending = pendingPatronAwakening else { return }
        var acknowledged = UserDefaults.standard.stringArray(forKey: PatronKeys.acknowledged) ?? []
        if !acknowledged.contains(pending.rawValue) { acknowledged.append(pending.rawValue) }
        UserDefaults.standard.set(acknowledged, forKey: PatronKeys.acknowledged)
        bumpPatronStateVersion()
    }

    #if DEBUG
    /// Force the next Home/Power appearance to show the ascension banner (Settings →
    /// DEBUG): roll the acknowledged index back one rung so the current form reads as a
    /// fresh crossing. No-op at BASE (nothing below to cross from).
    public func debugForcePendingAscension() {
        UserDefaults.standard.set(max(0, userForm.index - 1), forKey: FormKeys.lastSeenFormIndex)
        bumpFormStateVersion()
    }

    /// Force the Power tab's odometer to roll on next appearance by pretending the last
    /// viewed PL was 200 below the current one.
    public func debugRewindLastViewedPowerLevel() {
        UserDefaults.standard.set(max(0, snapshotPowerLevel - 200), forKey: FormKeys.lastViewedPL)
    }
    #endif
}
