import SwiftUI
import SwiftData
import Charts
import SettCore
import UIKit

/// Tab 4 — the character sheet (Flow 5, Dark Chamber v3):
/// (1) hero — the active character card (tier-material frame) with the Sacred
///     Number, its ember halo, and Forms-ladder progress on a Ki Gauge,
/// (2) character sheet — monospaced stat rows + a muscle-balance radar,
/// (3) Emperor Vexeth's rival card (the app's ONLY red surface),
/// (4) badge case preview, (5) character roster strip — awakened patrons are
///     selectable, sealed ones knock back with their awakening requirement,
///     and a gold "patron awakened" slab lands above the strip when a badge
///     wakes someone new.
struct PowerTabView: View {
    @Environment(ProgressionStore.self) private var progression
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.settTabIsActive) private var tabIsActive

    @Query private var saiyanStates: [SaiyanState]
    @Query private var badgeAwards: [BadgeAward]
    /// The section the sub-nav last jumped to — drives the selected chip fill. The
    /// content is one long scroll (all sections always visible), so this reflects the
    /// last tap, not a scroll position.
    @State private var activeSection: PowerSection = .form
    /// A chip tap sets this; the vertical ScrollView's ScrollViewReader watches it and
    /// scrolls (then clears it). Decoupling via state is what makes the jump reliable —
    /// wrapping the reader around the whole VStack bound the proxy to the horizontal
    /// sub-nav ScrollView instead of the content, so scrollTo silently no-op'd.
    @State private var scrollTarget: PowerSection?
    @State private var showingHowPowerWorks = false
    @State private var showingTrophyCase = false
    @State private var selectedReward: LockedBadgePeek?
    @State private var radarShares = [Double](repeating: 0, count: PowerTabView.radarMuscles.count)
    /// Non-nil after a roster swap — keys a one-shot cyan burst on the new avatar.
    @State private var rosterBurstID: UUID?
    /// The Sacred Number's displayed value: starts at lastViewedPowerLevel, then the
    /// on-appear roll flips it to the live PL. nil = show lastViewedPowerLevel.
    @State private var rolledPL: Int?
    /// The Ki gauge's animated fill: `gaugeStart` seeds it, `gaugeTarget` is what it
    /// fills to. `heroRoll` re-mounts the number + gauge so the odometer/fill replay
    /// on EVERY appearance with a delta (a plain @State can't re-trigger their internal
    /// roll after the first time; TabView also keeps this tab mounted).
    @State private var gaugeStart: Double = 0
    @State private var gaugeTarget: Double = 0
    @State private var heroRoll = 0
    @State private var heroRollTask: Task<Void, Never>?
    /// Requirement copy for the last sealed patron tapped — shown under the
    /// roster strip, self-clearing after ~4s. The clear task is cancelled and
    /// restarted on every knock so the copy never vanishes mid-read.
    @State private var lockedHint: String?
    @State private var lockedHintTask: Task<Void, Never>?
    @State private var isPowerVisible = false

    init() {
        _saiyanStates = Query(sort: [SortDescriptor(\SaiyanState.updatedAt, order: .reverse)])

        let badgeAwardFilter = #Predicate<BadgeAward> { $0.deletedAt == nil }
        _badgeAwards = Query(filter: badgeAwardFilter, sort: [SortDescriptor(\BadgeAward.earnedAt, order: .reverse)])

    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Sticky sub-nav: pinned OUTSIDE the ScrollView so it holds under the
                // nav bar while the sections scroll beneath it. Same chip grammar as
                // ProgressTabView.sectionChips (one pattern, two tabs).
                subNav
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 16) {
                            // At most ONE banner rides above the hero: the user's gold
                            // ascension leads (their reward beat), and only once it's
                            // acknowledged does Vexeth's crimson response surface — so a
                            // crimson banner is NEVER stacked beside the gold one (color law).
                            // Both flags are persistent, so deferring the reveal never drops it.
                            if let form = progression.pendingAscension {
                                LevelUpBanner(form: form) { withAnimation(.snappy) { progression.acknowledgeAscension() } }
                            } else if let revealForm = progression.pendingRivalFormReveal {
                                VexethRespondsBanner(form: revealForm) {
                                    withAnimation(.snappy) { progression.acknowledgeRivalFormReveal() }
                                }
                            }
                            hero
                                .id(PowerSection.form)
                            rewardProgressCard
                            characterSheetCard
                                .id(PowerSection.sheet)
                            badgeCasePreview
                                .id(PowerSection.badges)
                            // Sits directly above the roster (not pinned at the top like
                            // the ascension banner) — the beat points at the strip where
                            // the new card just unsealed.
                            if let awakened = progression.pendingPatronAwakening {
                                patronAwakeningSlab(awakened)
                            }
                            rosterCard
                                .id(PowerSection.lineup)
                            // The crimson rival closes the sheet — last, matching the
                            // FORM/SHEET/BADGES/LINEUP/RIVAL sub-nav order, and no gold
                            // surface sits beside this, the app's only crimson card.
                            RivalCard(rivalPL: rivalPL,
                                      rivalForm: rivalForm,
                                      userPL: progression.snapshotPowerLevel,
                                      pace: progression.trailingWeeklyPace,
                                      growth: progression.effectiveRivalGrowth,
                                      cycle: progression.rivalCycle,
                                      taunt: progression.rivalTaunt,
                                      raceLines: progression.rivalRaceLines(weeks: 10),
                                      revealPending: progression.pendingRivalFormReveal != nil,
                                      awaitingRebirth: progression.rivalAwaitingRebirth,
                                      rebirthReady: progression.rivalRebirthReady,
                                      rebirthAnnounce: progression.rivalRebirthAnnounce,
                                      onTriggerRebirth: { withAnimation(.snappy) { progression.triggerRivalRebirth() } },
                                      onAcknowledgeRebirth: { withAnimation(.snappy) { progression.acknowledgeRivalRebirth() } })
                                .id(PowerSection.rival)
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 24)
                    }
                    .onChange(of: scrollTarget) { _, target in
                        guard let target else { return }
                        withAnimation(.snappy) { proxy.scrollTo(target, anchor: .top) }
                        scrollTarget = nil
                    }
                }
            }
            .dungeonBackground()
            .navigationTitle("Power")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingHowPowerWorks = true
                    } label: {
                        Image(systemName: "info.circle")
                    }
                    .accessibilityLabel("How power works")
                }
            }
            .sheet(isPresented: $showingHowPowerWorks) {
                HowPowerWorksView()
            }
            .sheet(item: $selectedReward) { peek in
                LockedBadgeSheet(definition: peek.definition, progress: peek.progress)
            }
            .navigationDestination(isPresented: $showingTrophyCase) {
                BadgeCaseView()
            }
            .task(id: tabIsActive) {
                guard tabIsActive else { return }
                // SettApp computes at launch. Only a deep link that beats that task (or
                // a failed/invalidated revision) should pay for a history reconciliation.
                progression.recomputeIfNeeded(context: modelContext)
                recomputeRadar()
                #if DEBUG
                if let raw = ProcessInfo.processInfo.environment["SETT_DEBUG_POWERSECTION"],
                   let section = PowerSection(rawValue: raw) {
                    try? await Task.sleep(for: .milliseconds(700))
                    scrollTarget = section
                }
                #endif
            }
            // onAppear fires on EVERY tab selection (unlike .task, which runs once while
            // TabView keeps the tab mounted) — so the odometer + gauge replay each time
            // you open Power with an unviewed PL gain (and the debug "arm roll" works).
            .onAppear {
                isPowerVisible = tabIsActive
                if tabIsActive { animateHero() }
            }
            .onChange(of: tabIsActive) { _, active in
                isPowerVisible = active
                if active {
                    animateHero()
                } else {
                    heroRollTask?.cancel()
                    lockedHintTask?.cancel()
                }
            }
            .onChange(of: progression.snapshotRevision) { _, _ in
                guard tabIsActive else { return }
                recomputeRadar()
                if isPowerVisible, tabIsActive { animateHero() }
            }
            .onDisappear {
                isPowerVisible = false
                heroRollTask?.cancel()
                lockedHintTask?.cancel()
                lockedHint = nil   // off-screen: drop silently so a stale hint can't greet the return
            }
        }
    }

    // MARK: (1) Sticky sub-nav — jump to the section anchors

    /// The five destinations on this tab, in scroll order. Each has a matching
    /// `.id(PowerSection.x)` anchor on its section so a chip tap scroll-anchors to it.
    private enum PowerSection: String, CaseIterable, Hashable {
        case form, sheet, badges, lineup, rival

        /// Mono-uppercased chip label.
        var title: String {
            switch self {
            case .form:   return "Form"
            case .sheet:  return "Sheet"
            case .badges: return "Badges"
            case .lineup: return "Lineup"
            case .rival:  return "Rival"
            }
        }
    }

    /// The pinned chip row — reuses ProgressTabView.sectionChips wholesale (heroCyan
    /// fill + etch ink selected, card + ash unselected, Haptics.light, chipEdgeFade),
    /// but instead of switching the visible graph it scroll-anchors the long scroll to
    /// the tapped section. One pattern, two tabs.
    private var subNav: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(PowerSection.allCases, id: \.self) { section in
                    subNavChip(section)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8) // breathing room so the capsules aren't clipped
        }
        .chipEdgeFade()
    }

    private func subNavChip(_ section: PowerSection) -> some View {
        let isSelected = activeSection == section
        return Button {
            Haptics.light()
            activeSection = section
            scrollTarget = section   // the content ScrollViewReader watches this and jumps
        } label: {
            Text(section.title.uppercased())
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .kerning(1.5)
                .lineLimit(1)
                // etch is the app's ink-on-heroCyan (see ChamberSegments); ash otherwise.
                .foregroundStyle(isSelected ? SettColor.etch : SettColor.ash)
                .padding(.horizontal, 14)
                .frame(minHeight: 34)
                .background(Capsule().fill(isSelected ? SettColor.heroCyan : SettColor.card))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(section.title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    // MARK: Derived state

    private var activeCharacter: CharacterKey {
        let stored = (saiyanStates.first { $0.id == SaiyanState.singletonID }
                      ?? saiyanStates.first)?.characterKey ?? .vego
        // A fresh DB or a stale characterKeyRaw can point at a patron the badge
        // table hasn't awakened — fall back to the starter rather than crowning
        // (and highlighting) a sealed card.
        return progression.unlockedPatrons.contains(stored) ? stored : .vego
    }

    /// Cast collapse: the frame follows the USER's transformation form (pure
    /// function of PL) — characters are patrons, not parallel ladders.
    private var activeTier: TransformationTier {
        progression.userFormTier
    }

    private var activePatronTier: TransformationTier {
        progression.patronFormTier(for: activeCharacter)
    }

    /// The single-colour reading of Aura.forTier — the ki-gauge fill wants a Color,
    /// not a gradient. Cyan holds through ASCENDANT, the sacred gold arrives at RADIANT
    /// (where the PL itself turns gold), a scarce white-cyan caps Zenith. Mirrors the
    /// Aura.forTier ramp so the gauge, halo, and frame material read as one material.
    private var tierAccent: Color {
        switch activeTier {
        case .base, .kindled, .ascendant: SettColor.heroCyan
        case .radiant: SettColor.saiyanGold
        case .zenith: Color(dynamicLight: 0xB8FAFF, dark: 0xB8FAFF)   // the Aura.zenith white-cyan
        }
    }

    // MARK: Display streak (must match Home's number, not the snapshot's)

    /// Streaks use ISO weeks (Monday start), matching the engines and HomeTabView.
    private static let isoCalendar: Calendar = {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        return calendar
    }()

    /// The SAME shielded, target-aware streak Home shows — so the Character Sheet
    /// STREAK row never disagrees with the dashboard.
    private var displayStreakWeeks: Int {
        StreakEngine.streakState(
            workoutDates: progression.snapshot?.workoutSamples.map(\.startedAt) ?? [],
            weeklyTarget: progression.plannedDaysPerWeek,
            calendar: Self.isoCalendar,
            asOf: .now
        ).weeks
    }

    private var peakPL: Int {
        progression.snapshot?.allTimePeakPL ?? 0
    }

    /// Below peak, the caption frames the gap as ground to reclaim rather than a
    /// bare high-water mark — the one backward-looking number gets a forward hook.
    private var peakLine: String {
        let pl = progression.snapshotPowerLevel
        if pl < peakPL {
            return "PEAK \(peakPL.formatted()) · \((peakPL - pl).formatted()) TO RECLAIM"
        }
        return "PEAK \(peakPL.formatted())"
    }

    private var reclaimSpeech: String {
        let pl = progression.snapshotPowerLevel
        return pl < peakPL ? ", \((peakPL - pl).formatted()) to reclaim" : ""
    }

    private var rivalPL: Int {
        if progression.snapshot != nil { return progression.effectiveRival.pl }
        return progression.config?.rival["startPL"] as? Int ?? 0
    }

    private var rivalForm: Int {
        progression.snapshot != nil ? progression.effectiveRival.form : 1
    }

    private var earnedBadgeKeys: Set<String> {
        Set(catalogAwards.map(\.badgeKey))
    }

    /// Retired badge rows remain in the permanent ledger, but every current trophy
    /// surface is catalog-driven and must silently hide those orphaned keys.
    private var catalogAwards: [BadgeAward] {
        let keys = Set(progression.config?.badges.map(\.key) ?? [])
        var seen: Set<String> = []
        return badgeAwards.filter {
            keys.contains($0.badgeKey) && seen.insert($0.badgeKey).inserted
        }
    }

    private func badgeName(_ key: String) -> String {
        progression.config?.badge(key)?.name ?? key
    }

    /// Rarity first (legendary → bronze), then newest earned date. A stable key
    /// tiebreak keeps the clockwise orbit deterministic if imported awards share a date.
    private var heroHaloEntries: [HeroBadgeHalo.Entry] {
        catalogAwards.map { award in
            let rarity = progression.config?.badge(award.badgeKey)?.rarity ?? .bronze
            return HeroBadgeHalo.Entry(id: award.id, badgeKey: award.badgeKey,
                                       name: badgeName(award.badgeKey), rarity: rarity,
                                       earnedAt: award.earnedAt)
        }
        .sorted { lhs, rhs in
            let lhsRank = BadgeRarity.allCases.firstIndex(of: lhs.rarity) ?? 0
            let rhsRank = BadgeRarity.allCases.firstIndex(of: rhs.rarity) ?? 0
            if lhsRank != rhsRank { return lhsRank > rhsRank }
            if lhs.earnedAt != rhs.earnedAt { return lhs.earnedAt > rhs.earnedAt }
            return lhs.badgeKey < rhs.badgeKey
        }
    }

    // MARK: (1) Hero — the active character card

    private var hero: some View {
        VStack(spacing: 12) {
            ZStack {
                // Form-tinted identity chrome: the idle aura now rides Aura.forTier so an
                // ascending form visibly upgrades the halo material alongside the frame —
                // ki-cyan through ASCENDANT, gold-veined at RADIANT (the tier where the PL
                // itself turns gold), white-cyan at Zenith. Pure atmosphere.
                BreathingAura(gradient: Aura.forTier(activeTier))
                    .frame(width: 118, height: 118)
                    .opacity(0.55)   // the PL below is the lead; the aura is ambience
                CharacterAvatarView(character: activeCharacter,
                                    tier: activeTier,
                                    formTier: activePatronTier,
                                    size: 132)
                HeroBadgeHalo(entries: heroHaloEntries) {
                    Haptics.selection()
                    showingTrophyCase = true
                }
                .frame(width: 176, height: 176)
                if let rosterBurstID {
                    // Roster swap only — never fires on plain appearance (clear under RM).
                    AuraBurstView(gold: false)
                        .frame(width: 200, height: 200)
                        .id(rosterBurstID)
                }
            }
            .frame(height: 184)
            .id(activeCharacter)   // identity swap → cross-fade under activate()'s withAnimation
            .transition(.opacity)
            Text(activeCharacter.displayName)
                .font(.headline)
                .foregroundStyle(SettColor.bone)
                .contentTransition(.opacity)
            VStack(spacing: 6) {
                // The sacred eyebrow — same mono voice as Home's crest and the receipt.
                Eyebrow("POWER LEVEL")
                // Starts at last-viewed PL; animateHero() (on appear) flips rolledPL to
                // the live PL so the built-in odometer rolls. `.id(heroRoll)` re-mounts it
                // per roll so a repeat visit with a delta replays instead of sitting still.
                SacredNumberView(value: rolledPL ?? progression.lastViewedPowerLevel)
                    .id(heroRoll)
                if progression.snapshotPowerLevel == 0 {
                    Text("Everyone starts somewhere.")
                        .font(.footnote)
                        .foregroundStyle(SettColor.ash)
                } else {
                    Text(peakLine)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .kerning(1.5)
                        .foregroundStyle(SettColor.ash)
                }
                // The USER's form on the endless ladder — current title, then the named
                // destination (not a cryptic pip count): where the next rung is and what
                // it's called. The next form is the one whose floor is this form's nextPL.
                let form = UserForm.form(forPL: progression.snapshotPowerLevel)
                let nextForm = UserForm.form(forPL: form.nextPL)
                VStack(spacing: 3) {
                    HStack(spacing: 8) {
                        FormEmblemView(form: form, size: 30)
                        Text(form.title)
                            .font(.system(.subheadline, design: .monospaced).weight(.heavy).smallCaps())
                            .kerning(2)
                            .foregroundStyle(SettColor.heroCyan)
                    }
                    // e.g. "NEXT · RADIANT 9,000" — the destination in Eyebrow voice.
                    Eyebrow("NEXT · \(nextForm.title) \(nextForm.floorPL.formatted())")
                    // Ki Gauge, pure fill viz — form-tinted to match the frame (cyan → gold
                    // at RADIANT → white-cyan at Zenith), so ascending upgrades the gauge too.
                    // gaugeStart/gaugeTarget are driven by animateHero(); .id(heroRoll)
                    // re-mounts it so the fill replays alongside the number's odometer.
                    AnimatedKiGauge(target: gaugeTarget, from: gaugeStart, accent: tierAccent)
                        .frame(width: 180)
                        .id(heroRoll)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(SettColor.card))
        .frameMaterial(activeTier.frameMaterial)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("""
            \(activeCharacter.displayName), \(activeTier.displayName). \
            Power level \(progression.snapshotPowerLevel), peak \(peakPL)\(reclaimSpeech).
            """)
        .accessibilityAction(named: Text("Open Trophy Case")) {
            showingTrophyCase = true
        }
    }

    // MARK: Patron visual reward ladder

    private struct RewardLane: Identifiable {
        let track: PatronUnlocks.RewardTrack
        let definition: ProgressionConfig.BadgeDef?
        let progress: BadgeProgress
        let earned: Int
        let total: Int

        var id: PatronUnlocks.RewardTrack { track }
    }

    private var rewardLanes: [RewardLane] {
        guard let config = progression.config else { return [] }
        let character = activeCharacter
        let earned = earnedBadgeKeys
        return PatronUnlocks.RewardTrack.allCases.compactMap { track in
            let badges = PatronUnlocks.badgeKeys(for: character, track: track)
                .compactMap(config.badge)
            guard !badges.isEmpty else { return nil }
            let remaining = badges.filter { !earned.contains($0.key) }
            let next = remaining.first
            let progress = next.flatMap { progression.snapshot?.progress(for: $0) }
                ?? BadgeProgress(
                    fraction: next == nil ? 1 : 0,
                    earnedLabel: next == nil ? "All rewards claimed" : "No qualifying evidence yet")
            return RewardLane(track: track, definition: next, progress: progress,
                              earned: badges.count - remaining.count, total: badges.count)
        }
    }

    private var rewardProgressCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                CardTitle("Visual Reward Ladder")
                Spacer()
                Text(activeCharacter.rawValue.uppercased())
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .kerning(1)
                    .foregroundStyle(SettColor.heroCyan)
            }
            Text("Tap a badge to see how to earn its reward.")
                .font(.caption)
                .foregroundStyle(SettColor.ash)
            ForEach(Array(rewardLanes.enumerated()), id: \.element.id) { index, lane in
                if index > 0 { hairline }
                rewardLaneRow(lane)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
    }

    private func rewardLaneRow(_ lane: RewardLane) -> some View {
        Button {
            Haptics.light()
            if let definition = lane.definition {
                selectedReward = LockedBadgePeek(definition: definition, progress: lane.progress)
            } else {
                showingTrophyCase = true
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 11) {
                    PatronRewardPreview(
                        character: activeCharacter,
                        track: lane.track,
                        rarity: lane.definition?.rarity ?? .legendary,
                        completed: lane.definition == nil,
                        width: 78,
                        height: 56
                    )
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(lane.track.rawValue.uppercased())
                                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                                .kerning(1.1)
                                .foregroundStyle(SettColor.ash)
                            Text("\(lane.earned)/\(lane.total)")
                                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(SettColor.iron)
                        }
                        Text(lane.definition?.name ?? "Ladder Complete")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(SettColor.bone)
                        if let definition = lane.definition {
                            Text(rewardText(for: definition))
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(SettColor.heroCyan)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text("FINAL REWARD CLAIMED")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(SettColor.saiyanGold)
                        }
                    }
                    Spacer(minLength: 2)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(SettColor.iron)
                }
                if let definition = lane.definition {
                    Text(criteriaText(for: definition.key))
                        .font(.caption2)
                        .foregroundStyle(SettColor.ash)
                        .lineLimit(2)
                }
                BadgeProgressBar(progress: lane.progress, height: 7)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(lane.definition == nil ? "Opens the Trophy Case" : "Shows badge requirements and progress")
    }

    // MARK: (2) Character sheet — mono stat rows + muscle radar

    /// PR-milestone badge keys — the snapshot exposes no raw PR count, so this
    /// tracks the earned milestone ladder (0–3). `walking_legend` was pruned from the
    /// live 10-badge config (3/3 was unreachable); `scanner_breaker` — the 9,000-PL
    /// ceiling-break — is the reachable capstone rung.
    private static let prBadgeKeys: Set<String> = ["new_ceiling", "limit_break", "scanner_breaker"]

    private var prBadgeCount: Int {
        earnedBadgeKeys.intersection(Self.prBadgeKeys).count
    }

    private var characterSheetCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardTitle("Character Sheet")
            VStack(spacing: 10) {
                statRow("STRENGTH SCORE", (progression.snapshot?.strengthScore ?? 0).formatted())
                hairline
                statRow("WEEKLY VOLUME", "\((progression.snapshot?.weeklyVolumeLb ?? 0).formatted()) LB")
                hairline
                // The display streak — same StreakEngine.streakState number Home shows,
                // not the snapshot's 2-day consistency streak (they disagreed before).
                statRow("STREAK", "\(displayStreakWeeks) WK")
                hairline
                statRow("PR MILESTONES", "\(prBadgeCount)/3")
            }
            Eyebrow("MUSCLE BALANCE — 28 DAYS")
                .padding(.top, 4)
            MuscleRadarChart(labels: Self.radarLabels, shares: radarShares)
                .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
    }

    private func statRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(.footnote, design: .monospaced).weight(.semibold))
                .kerning(1.5)
                .foregroundStyle(SettColor.ash)
            Spacer()
            Text(value)
                .font(.system(.footnote, design: .monospaced).weight(.bold))
                .contentTransition(.numericText())
                .foregroundStyle(SettColor.bone)
        }
        .accessibilityElement(children: .combine)
    }

    private var hairline: some View {
        Rectangle()
            .fill(SettColor.iron.opacity(0.35))
            .frame(height: 0.5)
            .accessibilityHidden(true)
    }

    /// The six coarse axes, in fixed radar order (top, clockwise). The legs split
    /// stays FOLDED here — a 9-axis mini radar has no readable shape — with the
    /// lower axis aggregating all of `Muscle.lowerBody` under the LOWER label.
    /// `MuscleFold` (MuscleBalanceCard.swift) owns the fold so this radar and the
    /// Progress balance list can't disagree about what "LOWER" contains.
    private static let radarMuscles: [Muscle] = MuscleFold.radarAxes
    private static let radarLabels: [String] = radarMuscles.map(MuscleFold.label(for:))

    /// Working-set volume (weight × reps, warmups excluded) per coarse axis
    /// over the trailing 28 days, normalized so the biggest axis is 1.0 —
    /// the closest app-side stand-in for the engine's effective volume.
    private func recomputeRadar() {
        let cutoff = Calendar.current.date(byAdding: .day, value: -28, to: .now) ?? .now
        var totals: [Muscle: Double] = [:]
        for sample in progression.snapshot?.setSamples ?? []
        where !sample.isWarmup && sample.completedAt >= cutoff {
            totals[MuscleFold.axis(for: sample.muscle), default: 0]
                += Double(sample.weightGrams) * Double(sample.reps)
        }
        let volumes = Self.radarMuscles.map { totals[$0] ?? 0 }
        guard let peak = volumes.max(), peak > 0 else {
            radarShares = [Double](repeating: 0, count: Self.radarMuscles.count)
            return
        }
        radarShares = volumes.map { $0 / peak }
    }

    /// Roll the Sacred Number + fill the Ki gauge from the last-viewed PL up to the live
    /// PL whenever the tab appears and they differ (a real gain since last look, or the
    /// debug "arm roll"). Bumping `heroRoll` re-mounts both so their internal odometer/
    /// fill physics replay from the start value; `markPowerLevelViewed` then banks the
    /// live PL so it stays quiet until the next gain. Reduce Motion: the kit direct-sets.
    private func animateHero() {
        heroRollTask?.cancel()
        let current = progression.snapshotPowerLevel
        let lastViewed = progression.lastViewedPowerLevel
        let form = UserForm.form(forPL: current)
        let currentFraction = form.progress(current)
        // Crossed INTO this form ⇒ fill from empty, else from where they left off.
        let startFraction = lastViewed <= form.floorPL ? 0 : form.progress(lastViewed)

        guard lastViewed != current else {
            rolledPL = current
            gaugeStart = currentFraction
            gaugeTarget = currentFraction
            return
        }
        guard tabIsActive, !reduceMotion, scenePhase == .active,
              !ProcessInfo.processInfo.isLowPowerModeEnabled else {
            rolledPL = current
            gaugeStart = currentFraction
            gaugeTarget = currentFraction
            progression.markPowerLevelViewed()
            return
        }
        // Re-mount the number + gauge showing the START state, then flip to live so the
        // odometer rolls and the gauge fills up to it.
        rolledPL = lastViewed
        gaugeStart = startFraction
        gaugeTarget = startFraction
        heroRoll += 1
        heroRollTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            rolledPL = current
            gaugeTarget = currentFraction
            progression.markPowerLevelViewed()
        }
    }

    // MARK: (5) Badge case preview

    private var latestAwards: [BadgeAward] {
        Array(catalogAwards.prefix(4))
    }

    private struct ClosestBadge: Identifiable {
        let definition: ProgressionConfig.BadgeDef
        let progress: BadgeProgress
        var id: String { definition.key }
    }

    private var closestBadges: [ClosestBadge] {
        let earned = Set(badgeAwards.map(\.badgeKey))
        guard let config = progression.config, let snapshot = progression.snapshot else { return [] }
        return config.badges.compactMap { definition in
            guard !earned.contains(definition.key),
                  let progress = snapshot.progress(for: definition), progress.fraction > 0 else { return nil }
            return ClosestBadge(definition: definition, progress: progress)
        }
        .sorted {
            if $0.progress.fraction != $1.progress.fraction {
                return $0.progress.fraction > $1.progress.fraction
            }
            return $0.definition.key < $1.definition.key
        }
        .prefix(3).map { $0 }
    }

    private var badgeCasePreview: some View {
        NavigationLink {
            BadgeCaseView()
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Badge Case", systemImage: "medal.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(SettColor.bone)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(SettColor.iron)
                }
                if latestAwards.isEmpty {
                    Text("The case is empty — every badge inside is visible and waiting.")
                        .font(.subheadline)
                        .foregroundStyle(SettColor.ash)
                } else {
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(latestAwards) { award in
                            previewMedallion(award)
                        }
                    }
                }
                if !closestBadges.isEmpty {
                    Divider().overlay(SettColor.cardBorder)
                    Eyebrow("CLOSEST TO EARNING")
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(closestBadges) { closestMedallion($0) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .settCard()
        }
        .buttonStyle(.plain)
    }

    private func closestMedallion(_ badge: ClosestBadge) -> some View {
        previewTrophySlot(rarity: badge.definition.rarity,
                          label: badge.definition.name,
                          sealed: true) {
            ZStack {
                Circle().fill(SettColor.card)
                BadgeSigilView(key: badge.definition.key,
                               size: PowerBadgeSizing.previewSigil)
                    .colorMultiply(Color(white: 0.13))
                    .opacity(0.6)
                Circle()
                    .strokeBorder(badge.definition.rarity.badgeRingStyle, lineWidth: 1.5)
                    .opacity(0.35)
                Circle()
                    .trim(from: 0, to: badge.progress.fraction)
                    .stroke(SettColor.heroCyan,
                            style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "lock.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(SettColor.iron)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Locked \(badge.definition.name), \(badge.definition.rarity.rawValue), \(badge.progress.displayPercent) percent complete")
    }

    /// A premiere is still glowing the next day: an award earned within 48h wears the
    /// same slow gold breath the PR crown / badge-detail sheet use, so a fresh badge
    /// reads as new even after the earn moment's one-shot burst has spent itself.
    private func isFresh(_ award: BadgeAward) -> Bool {
        award.earnedAt > Date.now.addingTimeInterval(-48 * 3600)
    }

    /// Earned medallion slot: rank reads from the shared badge rarity ladder.
    private func previewMedallion(_ award: BadgeAward) -> some View {
        let rarity = progression.config?.badge(award.badgeKey)?.rarity ?? .bronze
        return previewTrophySlot(rarity: rarity,
                                 label: badgeName(award.badgeKey),
                                 sealed: false) {
            ZStack {
                if isFresh(award) {
                    // Gold breath = reward; the case's only animated slot, and only
                    // while the award is fresh (<48h), so idle badges stay still.
                    BreathingAura(gradient: Aura.gold)
                        .frame(width: 60, height: 60)
                }
                Circle()
                    .fill(SettColor.card)
                BadgeSigilView(key: award.badgeKey,
                               size: PowerBadgeSizing.previewSigil)
                Circle()
                    .strokeBorder(rarity.badgeRingStyle, lineWidth: 1.5)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(badgeName(award.badgeKey)) badge, earned")
    }

    /// One immutable footprint for every trophy shown on the Power overview.
    /// Earned and sealed states may change treatment, but never geometry.
    private func previewTrophySlot<Medallion: View>(
        rarity: BadgeRarity,
        label: String,
        sealed: Bool,
        @ViewBuilder medallion: () -> Medallion
    ) -> some View {
        VStack(spacing: 6) {
            medallion()
                .frame(width: PowerBadgeSizing.previewMedallion,
                       height: PowerBadgeSizing.previewMedallion)
            Text(label)
                .font(.system(size: sealed ? 8 : 9,
                              weight: sealed ? .medium : .semibold,
                              design: .monospaced))
                .italic(sealed)
                .foregroundStyle(sealed ? SettColor.iron : SettColor.bone)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.72)
                .frame(width: PowerBadgeSizing.previewLabelWidth,
                       height: PowerBadgeSizing.previewLabelHeight,
                       alignment: .top)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .frame(width: PowerBadgeSizing.previewCardWidth,
               height: PowerBadgeSizing.previewCardHeight,
               alignment: .top)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(SettColor.cardNested))
        .frameMaterial(rarity.badgeFrameMaterial)
    }

    // MARK: (6) Roster strip

    private var rosterCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardTitle("Roster")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(CharacterKey.allCases, id: \.self) { character in
                        rosterEntry(character)
                    }
                }
            }
            if let lockedHint {
                // The knock's answer — story copy in sentence case, never a modal.
                Text(lockedHint)
                    .font(.footnote)
                    .foregroundStyle(SettColor.ash)
                    .transition(.opacity)
            }
            NavigationLink {
                CharacterLineupView(unlockedPatrons: progression.unlockedPatrons,
                                    highestSeenRivalForm: progression.highestSeenRivalForm)
            } label: {
                HStack {
                    Text("VIEW FULL LINEUP")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .kerning(1.4)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(SettColor.heroCyan)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .nestedSlab(radius: 10)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
    }

    /// Patrons awaken through badges now: the whole cast stays visible so every
    /// seal reads as a target, but a sealed patron can't take the active slot —
    /// tapping one knocks (warning haptic) and surfaces the awakening requirement
    /// under the strip instead of swapping identity. Still voices, not ladders.
    private func rosterEntry(_ character: CharacterKey) -> some View {
        let isActive = character == activeCharacter
        let isLocked = !progression.unlockedPatrons.contains(character)
        return Button {
            if isLocked {
                showLockedHint(for: character)
            } else {
                activate(character)
            }
        } label: {
            VStack(spacing: 6) {
                CharacterAvatarView(character: character,
                                    tier: isActive ? activeTier : .base,
                                    formTier: progression.patronFormTier(for: character),
                                    locked: isLocked)
                Text(shortName(character))
                    .font(.caption2.weight(isActive ? .bold : .regular))
                    .foregroundStyle(isActive ? SettColor.heroCyan
                                     : isLocked ? SettColor.ash : SettColor.bone)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(rosterAccessibilityLabel(character, isActive: isActive, isLocked: isLocked))
    }

    /// The knock on a sealed card: warning haptic + the patron's requirement
    /// line under the strip. Re-tapping (same seal or another) cancels the
    /// pending clear and restarts the ~4s window; onDisappear cancels outright.
    private func showLockedHint(for character: CharacterKey) {
        lockedHintTask?.cancel()
        Haptics.warning()
        withAnimation(.snappy) { lockedHint = PatronUnlocks.requirement(for: character) }
        lockedHintTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { lockedHint = nil }
        }
    }

    private func shortName(_ character: CharacterKey) -> String {
        let name = character.displayName
        if let comma = name.firstIndex(of: ",") {
            return String(name[..<comma])
        }
        return name.split(separator: " ").first.map(String.init) ?? name
    }

    private func activate(_ character: CharacterKey) {
        guard character != activeCharacter else { return }
        let state = modelContext.saiyanState()
        withAnimation(.snappy) {
            state.characterKey = character
            state.transformationTier = progression.userFormTier
            state.updatedAt = .now
            state.needsPush = true
            try? modelContext.save()
        }
        let burstID = UUID()
        rosterBurstID = burstID
        Haptics.medium()
        // A spent AuraBurstView's TimelineView(.animation) keeps ticking invisibly —
        // clear the id once the 0.8s burst finishes so it unmounts (DirectivePanel.claim precedent).
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            guard rosterBurstID == burstID else { return }   // don't clobber a newer swap's burst
            rosterBurstID = nil
        }
    }

    private func rosterAccessibilityLabel(_ character: CharacterKey, isActive: Bool,
                                          isLocked: Bool) -> String {
        if isLocked { return "\(character.displayName), sealed. \(PatronUnlocks.requirement(for: character))" }
        if isActive { return "\(character.displayName), active" }
        return "\(character.displayName), tap to set active"
    }

    // MARK: Patron awakening slab

    /// The "patron awakened" beat — gold, because an awakening is a reward
    /// moment. Mirrors LevelUpBanner's grammar (hudCard + materialize entrance,
    /// tap anywhere to acknowledge) but lands above the roster instead of the
    /// hero: the slab points at the card that just unsealed. `.id(patron)`
    /// re-mounts it when a second awakening is queued behind the first, so each
    /// patron gets their own entrance. The ack persists store-side, so a
    /// dismissal survives relaunch.
    private func patronAwakeningSlab(_ patron: CharacterKey) -> some View {
        Button {
            Haptics.selection()
            withAnimation(.snappy) { progression.acknowledgePatronAwakening() }
        } label: {
            HStack(spacing: 12) {
                CharacterAvatarView(character: patron,
                                    tier: .base,
                                    formTier: progression.patronFormTier(for: patron),
                                    size: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Eyebrow("PATRON AWAKENED", tint: SettColor.saiyanGold)
                    Text(patron.displayName)
                        .font(.headline)
                        .foregroundStyle(SettColor.bone)
                    // The requirement line doubles as satisfied flavor — the
                    // deed it names is exactly what just woke them.
                    Text(PatronUnlocks.requirement(for: patron))
                        .font(.footnote)
                        .foregroundStyle(SettColor.ash)
                }
                Spacer(minLength: 8)
                Image(systemName: "xmark")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(SettColor.ash)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .hudCard(tint: SettColor.saiyanGold)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .materialize()
        .id(patron)
        .onAppear { Haptics.success() }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Patron awakened: \(patron.displayName). Tap to dismiss.")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Earned-badge halo (Power hero only)

/// Static orbit of earned sigils around the 132pt patron portrait. The first twelve
/// slots start at 12 o'clock and proceed clockwise; overflow reserves slot twelve.
private struct HeroBadgeHalo: View {
    struct Entry: Identifiable, Equatable {
        let id: UUID
        let badgeKey: String
        let name: String
        let rarity: BadgeRarity
        let earnedAt: Date
    }

    private enum Slot: Identifiable {
        case badge(Entry)
        case overflow(Int)

        var id: String {
            switch self {
            case .badge(let entry): "badge-\(entry.id.uuidString)"
            case .overflow: "overflow"
            }
        }
    }

    let entries: [Entry]
    let onOpenCase: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.settTabIsActive) private var tabIsActive
    @State private var revealed = false
    @State private var revealTask: Task<Void, Never>?

    private var slots: [Slot] {
        if entries.count <= 12 { return entries.map(Slot.badge) }
        return entries.prefix(11).map(Slot.badge) + [.overflow(entries.count - 11)]
    }

    private var slotIDs: [String] { slots.map(\.id) }

    var body: some View {
        GeometryReader { geo in
            let diameter = min(geo.size.width, geo.size.height)
            let radius = max(0, (diameter - 20) / 2)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            ZStack {
                ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                    let angle = Double(index) / Double(max(1, slots.count)) * 2 * Double.pi
                    Button(action: onOpenCase) {
                        medallion(for: slot)
                            // 20pt visual, with a more forgiving 32pt touch target.
                            .padding(6)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(accessibilityLabel(for: slot))
                    .position(x: center.x + CGFloat(sin(angle)) * radius,
                              y: center.y - CGFloat(cos(angle)) * radius)
                    .opacity(revealed ? 1 : 0)
                    .scaleEffect(revealed ? 1 : 0.62)
                    .animation(
                        reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.72)
                            .delay(Double(index) * 0.045),
                        value: revealed
                    )
                }
            }
        }
        .onAppear { reveal() }
        .onChange(of: slotIDs) { _, _ in reveal() }
        .onDisappear { revealTask?.cancel() }
    }

    @ViewBuilder
    private func medallion(for slot: Slot) -> some View {
        switch slot {
        case .badge(let entry):
            ZStack {
                Circle().fill(SettColor.cardNested)
                BadgeSigilView(key: entry.badgeKey,
                               size: PowerBadgeSizing.haloSigil)
                Circle().strokeBorder(entry.rarity.badgeRingStyle, lineWidth: 1)
            }
            .frame(width: PowerBadgeSizing.haloMedallion,
                   height: PowerBadgeSizing.haloMedallion)
        case .overflow(let count):
            ZStack {
                Circle().fill(SettColor.cardNested)
                Circle().strokeBorder(SettColor.iron, lineWidth: 1)
                Text("+\(count)")
                    .font(.system(size: 7, weight: .heavy, design: .monospaced))
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(SettColor.bone)
                    .padding(2)
            }
            .frame(width: PowerBadgeSizing.haloMedallion,
                   height: PowerBadgeSizing.haloMedallion)
        }
    }

    private func accessibilityLabel(for slot: Slot) -> String {
        switch slot {
        case .badge(let entry):
            "\(entry.name), \(entry.rarity.rawValue) badge. Open Trophy Case."
        case .overflow(let count):
            "\(count) more earned badges. Open Trophy Case."
        }
    }

    /// One finite entrance, never an orbit animation. Reduce Motion reveals the
    /// complete ring immediately with no scale or stagger.
    private func reveal() {
        revealTask?.cancel()
        guard !slots.isEmpty else {
            revealed = false
            return
        }
        guard tabIsActive, !reduceMotion, scenePhase == .active,
              !ProcessInfo.processInfo.isLowPowerModeEnabled else {
            revealed = true
            return
        }
        revealed = false
        revealTask = Task { @MainActor in
            // One observed write drives per-slot delayed animations. The previous
            // implementation wrote state once per badge and invalidated the complete
            // Power hierarchy up to twelve times in a tight entrance cluster.
            await Task.yield()
            guard !Task.isCancelled else { return }
            revealed = true
        }
    }
}

// MARK: - Haptics: the sealed-card knock

extension Haptics {
    /// Softer than error(): the tap was understood, the patron just isn't awake
    /// yet. Lives at its only call site for now — fold into SettTheme's Haptics
    /// vocabulary the moment a second surface needs to knock.
    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}

// MARK: - Muscle radar (Canvas — static, nothing animates, Reduce Motion safe)

/// Six-axis radar of 28-day volume share per primary muscle: two faint iron
/// hairline rings + spokes (the kit's quiet-structure voice), a ki-cyan polygon
/// (18% fill + a crisp outline + small cyan vertices), mono ash axis labels.
/// Entirely static.
private struct MuscleRadarChart: View {
    let labels: [String]
    let shares: [Double]

    var body: some View {
        Canvas { context, size in
            let count = labels.count
            guard count >= 3, shares.count == count else { return }
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 26
            guard radius > 0 else { return }

            func angle(_ axis: Int) -> Double {
                -Double.pi / 2 + Double(axis) / Double(count) * 2 * .pi
            }
            func point(axis: Int, fraction: Double) -> CGPoint {
                CGPoint(x: center.x + CGFloat(cos(angle(axis)) * fraction) * radius,
                        y: center.y + CGFloat(sin(angle(axis)) * fraction) * radius)
            }
            func ring(_ fraction: Double) -> Path {
                var path = Path()
                for axis in 0 ..< count {
                    let p = point(axis: axis, fraction: fraction)
                    if axis == 0 { path.move(to: p) } else { path.addLine(to: p) }
                }
                path.closeSubpath()
                return path
            }

            // Grid: two faint concentric rings + spokes, iron hairlines — the
            // kit's quiet structure, never competing with the data.
            for step in 1 ... 2 {
                context.stroke(ring(Double(step) / 2),
                               with: .color(SettColor.iron.opacity(0.25)),
                               lineWidth: 0.5)
            }
            var spokes = Path()
            for axis in 0 ..< count {
                spokes.move(to: center)
                spokes.addLine(to: point(axis: axis, fraction: 1))
            }
            context.stroke(spokes, with: .color(SettColor.iron.opacity(0.22)), lineWidth: 0.5)

            // The balance polygon — ki cyan, never gold: translucent fill, a
            // crisp outline, and one small cyan vertex per axis.
            if shares.contains(where: { $0 > 0 }) {
                var polygon = Path()
                var vertices: [CGPoint] = []
                for axis in 0 ..< count {
                    let p = point(axis: axis, fraction: min(max(shares[axis], 0), 1))
                    vertices.append(p)
                    if axis == 0 { polygon.move(to: p) } else { polygon.addLine(to: p) }
                }
                polygon.closeSubpath()
                context.fill(polygon, with: .color(SettColor.heroCyan.opacity(0.18)))
                context.stroke(polygon, with: .color(SettColor.heroCyan), lineWidth: 1.75)
                for p in vertices {
                    let dot = CGRect(x: p.x - 2.5, y: p.y - 2.5, width: 5, height: 5)
                    context.fill(Path(ellipseIn: dot), with: .color(SettColor.heroCyan))
                }
            }

            // Axis labels, pushed outward along each spoke.
            for axis in 0 ..< count {
                let a = angle(axis)
                let position = CGPoint(x: center.x + CGFloat(cos(a)) * (radius + 8),
                                       y: center.y + CGFloat(sin(a)) * (radius + 8))
                let anchor = UnitPoint(x: 0.5 - 0.5 * cos(a), y: 0.5 - 0.5 * sin(a))
                context.draw(
                    context.resolve(Text(labels[axis])
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(SettColor.ash)),
                    at: position, anchor: anchor
                )
            }
        }
        .frame(height: 220)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        guard shares.contains(where: { $0 > 0 }) else {
            return "Muscle balance, last 28 days: no working sets yet"
        }
        let parts = zip(labels, shares).map {
            "\($0.0.lowercased()) \(Int(($0.1 * 100).rounded())) percent"
        }
        return "Muscle balance, last 28 days: " + parts.joined(separator: ", ")
    }
}

// MARK: - Rival card (Vexeth)

/// EMPEROR VEXETH, the Crimson Star — the scripted rival pacing the user.
/// This card is the ONLY surface in the entire app that uses crimson.
private struct RivalCard: View {
    let rivalPL: Int
    let rivalForm: Int
    let userPL: Int
    let pace: Int
    let growth: Int
    var cycle: Int = 1
    /// The System Voice's line keyed to the current gap state (from the store) —
    /// replaces the old three hard-coded quotes.
    var taunt: String = ""
    /// Your PL and Vexeth's per trailing week — the card plots the GAP between
    /// them (rival minus you) as one trendline. Empty when < 2 weeks.
    var raceLines: [(weekStart: Date, you: Int, rival: Int)] = []
    /// True while a form reveal is unacknowledged — fires the one-shot portrait burn-in.
    var revealPending: Bool = false
    var awaitingRebirth: Bool = false
    var rebirthReady: Bool = false
    var rebirthAnnounce: Bool = false
    var onTriggerRebirth: () -> Void = {}
    var onAcknowledgeRebirth: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.settTabIsActive) private var tabIsActive

    /// The current form's epithet — Star / Nova / Singularity — so the subtitle and
    /// the "Form N of 3" pill never disagree (subtitle was previously hard-Star).
    private var formEpithet: String {
        switch rivalForm {
        case 2: return "the Crimson Nova"
        case 3: return "the Crimson Singularity"
        default: return "the Crimson Star"
        }
    }
    /// Drives the slow crimson menace pulse on the border (static under RM).
    @State private var menace = false
    /// One-shot crimson flash over the portrait when a form reveal lands: set hot,
    /// then animated to 0. 0 = spent (nothing drawn).
    @State private var burnIn: Double = 0
    /// Guards the burn-in to once per reveal. It is armed at actual scroll visibility,
    /// rather than relying on construction/onAppear timing, then rearmed when the
    /// reveal is acknowledged so the NEXT transformation burns in too.
    @State private var burnedInForReveal = false
    /// Drag-to-inspect: the week the user is scrubbing on the race chart (nil = idle).
    @State private var scrubbedWeek: Date?

    /// The forward hook: how far behind Vexeth stands and, if the user is
    /// out-pacing his growth, how many weeks until the catch — mirrors Home's
    /// Weekly Reading VEXETH row.
    private var gapLine: String {
        if awaitingRebirth {
            return rebirthReady ? "DEFEATED · REBIRTH READY" : "DEFEATED · VEGO GOLD GATE"
        }
        let gap = rivalPL - userPL
        if gap > 0 {
            let eta = pace > growth ? " · CATCH IN \(Int((Double(gap) / Double(pace - growth)).rounded(.up))) WK" : ""
            return "\(gap.formatted()) PL AHEAD\(eta)"
        }
        return "\(abs(gap).formatted()) PL BEHIND YOU"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if awaitingRebirth {
                Button(action: onTriggerRebirth) {
                    HStack(spacing: 8) {
                        Image(systemName: rebirthReady ? "arrow.triangle.2.circlepath" : "checkmark.seal.fill")
                        Text(rebirthReady
                             ? "VEGO GOLD COMPLETE · SUMMON NEXT CYCLE"
                             : "FORM III DEFEATED · COMPLETE VEGO GOLD TO TRIGGER REBIRTH")
                            .font(.system(size: 10, weight: .heavy, design: .monospaced))
                            .kerning(1)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(SettColor.villainCrimson)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(SettColor.villainCrimson.opacity(0.12),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!rebirthReady)
                .accessibilityLabel(rebirthReady
                    ? "Vego Gold complete. Summon Vexeth's next cycle."
                    : "Vexeth's final form is defeated. Complete all Vego Gold objectives to trigger his rebirth.")
            }
            if rebirthAnnounce {
                // The endless race: beating the final form doesn't end the story.
                Button(action: onAcknowledgeRebirth) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.caption.weight(.heavy))
                        Text("VEXETH REBORN — CYCLE \(cycle)")
                            .font(.system(size: 11, weight: .heavy, design: .monospaced))
                            .kerning(1.5)
                        Spacer()
                        Image(systemName: "xmark")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(SettColor.ash)
                    }
                    .foregroundStyle(SettColor.villainCrimson)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(SettColor.villainCrimson.opacity(0.12),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .materialize()
                .accessibilityLabel("Vexeth reborn, cycle \(cycle). Dismisses this banner.")
            }
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("EMPEROR VEXETH")
                        .font(.headline)
                        .kerning(1.2)
                        .foregroundStyle(SettColor.villainCrimson)
                    Text(cycle > 1 ? "\(formEpithet) · Cycle \(cycle)" : formEpithet)
                        .font(.footnote)
                        .foregroundStyle(SettColor.villainCrimson.opacity(0.8))
                }
                Spacer()
                Text("Form \(rivalForm) of 3")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(SettColor.villainCrimson)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(SettColor.villainCrimson.opacity(0.15), in: Capsule())
            }
            VexethPortraitView(form: rivalForm)
                .frame(maxWidth: .infinity)
                .frame(height: 190)
                .padding(.horizontal, 8)
                .background(SettColor.villainCrimson.opacity(0.055),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    // One-shot crimson burn-in when a reveal is pending: a hot wash that
                    // fades to nothing, so the transformation reads on the portrait itself.
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(SettColor.villainCrimson.opacity(burnIn))
                        .blendMode(.plusLighter)
                        .allowsHitTesting(false)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(SettColor.villainCrimson.opacity(0.24), lineWidth: 1)
                }
            PowerNumeral(rivalPL, size: .l, color: SettColor.villainCrimson)
            Text(gapLine)
                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(SettColor.villainCrimson)
            raceSparkline
            // The rival's line, keyed to the gap state by the store (closing / stalling /
            // just-passed / transformed / post-rebirth / trailing) — no longer three
            // hard-coded strings.
            Text(taunt)
                .font(.subheadline.italic())
                .foregroundStyle(SettColor.ash)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(SettColor.villainVoid, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            // Crimson-tinted iron hairline. The menace pulse is deliberately finite:
            // perpetual animations on a long-lived tab keep the render loop hot.
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(SettColor.villainCrimson.opacity(reduceMotion ? 0.4 : (menace ? 0.5 : 0.3)),
                              lineWidth: 1)
        }
        // Arm the portrait burn-in to the moment it scrolls into view (onAppear fires
        // off-screen here). Fires at most once per reveal.
        .onScrollVisibilityChange(threshold: 0.35) { visible in
            if visible, revealPending, !burnedInForReveal {
                burnedInForReveal = true
                fireBurnIn()
            }
        }
        .onAppear {
            guard tabIsActive, !reduceMotion, scenePhase == .active,
                  !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
            withAnimation(.easeInOut(duration: 1.8).repeatCount(2, autoreverses: true)) {
                menace = true
            }
        }
        .onChange(of: rebirthAnnounce) { _, announced in
            if announced { Haptics.rigid() }   // one hit as the rebirth banner lands
        }
        .onChange(of: revealPending) { _, pending in
            if !pending { burnedInForReveal = false }   // rearm for the next transformation
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Emperor Vexeth, \(formEpithet). Power level \(rivalPL), form \(rivalForm) of 3, \(gapLine).")
    }

    /// The last ≤8 weekly (you, rival) points the dual trendline plots.
    private var racePoints: [(weekStart: Date, you: Int, rival: Int)] {
        Array(raceLines.suffix(8))
    }

    /// TWO trajectories over the trailing weeks — YOUR power level (cyan) against
    /// VEXETH's (crimson, with a faint menace fill). Reading the two slopes tells the
    /// whole story at a glance: he IS climbing (his line rises on his scripted growth,
    /// or flat if he's stalled), you're closing when the lines converge, and the
    /// vertical gap at the right edge is exactly the "N PL AHEAD" line above. This
    /// replaces the old single abstract gap-line, which couldn't show either climb.
    /// Hidden until there are two weekly points — no empty frame.
    @ViewBuilder
    private var raceSparkline: some View {
        let rows = racePoints
        if rows.count >= 2 {
            let values = rows.flatMap { [$0.you, $0.rival] }
            let lo = values.min() ?? 0
            let hi = values.max() ?? 0
            let pad = max(1, Int((Double(hi - lo) * 0.15).rounded(.up)))
            // The row nearest the finger while scrubbing (nil when idle).
            let scrubbed = scrubbedWeek.flatMap { target in
                rows.min { abs($0.weekStart.timeIntervalSince(target)) < abs($1.weekStart.timeIntervalSince(target)) }
            }
            VStack(alignment: .leading, spacing: 6) {
                Chart {
                    // Vexeth's menace fill under his line — he has visual mass.
                    ForEach(rows, id: \.weekStart) { row in
                        AreaMark(x: .value("Week", row.weekStart),
                                 y: .value("PL", row.rival),
                                 series: .value("Who", "VEXETH"))
                            .foregroundStyle(LinearGradient(
                                colors: [SettColor.villainCrimson.opacity(0.22),
                                         SettColor.villainCrimson.opacity(0.02)],
                                startPoint: .top, endPoint: .bottom))
                            .interpolationMethod(.catmullRom)
                    }
                    ForEach(rows, id: \.weekStart) { row in
                        LineMark(x: .value("Week", row.weekStart),
                                 y: .value("PL", row.rival),
                                 series: .value("Who", "VEXETH"))
                            .foregroundStyle(SettColor.villainCrimson)
                            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                            .interpolationMethod(.catmullRom)
                    }
                    // Your line rides on top in ki-cyan — the hero trajectory.
                    ForEach(rows, id: \.weekStart) { row in
                        LineMark(x: .value("Week", row.weekStart),
                                 y: .value("PL", row.you),
                                 series: .value("Who", "YOU"))
                            .foregroundStyle(SettColor.heroCyan)
                            .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
                            .interpolationMethod(.catmullRom)
                    }
                    // Current standing — a dot on each line's latest week (hidden while
                    // scrubbing so the scrub markers own the read).
                    if let last = rows.last, scrubbed == nil {
                        PointMark(x: .value("Week", last.weekStart), y: .value("PL", last.rival))
                            .foregroundStyle(SettColor.villainCrimson)
                            .symbolSize(50)
                        PointMark(x: .value("Week", last.weekStart), y: .value("PL", last.you))
                            .foregroundStyle(SettColor.heroCyan)
                            .symbolSize(50)
                    }
                    // Drag-to-inspect: a rule + both dots at the scrubbed week, with a
                    // callout naming the two power levels and the gap that week.
                    if let scrubbed {
                        RuleMark(x: .value("Week", scrubbed.weekStart))
                            .foregroundStyle(SettColor.ash.opacity(0.45))
                            .lineStyle(StrokeStyle(lineWidth: 1))
                            .annotation(position: .top, spacing: 6,
                                        overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                raceCallout(scrubbed)
                            }
                        PointMark(x: .value("Week", scrubbed.weekStart), y: .value("PL", scrubbed.rival))
                            .foregroundStyle(SettColor.villainCrimson).symbolSize(60)
                        PointMark(x: .value("Week", scrubbed.weekStart), y: .value("PL", scrubbed.you))
                            .foregroundStyle(SettColor.heroCyan).symbolSize(60)
                    }
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .chartLegend(.hidden)
                .chartYScale(domain: (lo - pad) ... (hi + pad))
                .chartXSelection(value: $scrubbedWeek)
                .frame(height: 60)
                HStack(spacing: 14) {
                    raceKey(SettColor.heroCyan, "YOU")
                    raceKey(SettColor.villainCrimson, "VEXETH")
                    Spacer(minLength: 0)
                    Text("\(rows.count) WK")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .kerning(1)
                        .monospacedDigit()
                        .foregroundStyle(SettColor.iron)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(raceAccessibilityLabel)
        }
    }

    /// A tiny legend swatch — a coloured dot + a mono label.
    private func raceKey(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .kerning(1)
                .foregroundStyle(SettColor.ash)
        }
    }

    /// The scrub tooltip: the week, both power levels (each in its line's colour so
    /// identity is instant), and the gap that week.
    private func raceCallout(_ row: (weekStart: Date, you: Int, rival: Int)) -> some View {
        let gap = row.rival - row.you
        return VStack(alignment: .leading, spacing: 2) {
            Text(row.weekStart.formatted(.dateTime.month(.abbreviated).day()))
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .foregroundStyle(SettColor.ash)
            HStack(spacing: 8) {
                Text("YOU \(row.you.formatted())").foregroundStyle(SettColor.heroCyan)
                Text("VEX \(row.rival.formatted())").foregroundStyle(SettColor.villainCrimson)
            }
            .font(.system(size: 9, weight: .heavy, design: .monospaced))
            .monospacedDigit()
            Text(gap > 0 ? "\(gap.formatted()) behind" : "\(abs(gap).formatted()) ahead")
                .font(.system(size: 8, weight: .semibold, design: .monospaced))
                .foregroundStyle(SettColor.ash)
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(SettColor.villainVoid, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(SettColor.villainCrimson.opacity(0.3), lineWidth: 1))
        .fixedSize()
    }

    private var raceAccessibilityLabel: String {
        let rows = racePoints
        guard let first = rows.first, let last = rows.last else { return "" }
        let youTrend = last.you > first.you ? "climbing" : last.you < first.you ? "dipping" : "flat"
        let himTrend = last.rival > first.rival ? "climbing" : last.rival < first.rival ? "falling" : "flat"
        let gap = last.rival - last.you
        let standing = gap > 0 ? "\(gap) power level behind him" : "\(abs(gap)) ahead of him"
        return "Race over \(rows.count) weeks. Your power is \(youTrend); Vexeth's is \(himTrend). You are \(standing)."
    }

    private func fireBurnIn() {
        guard tabIsActive, !reduceMotion, scenePhase == .active,
              !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
        burnIn = 0.55
        withAnimation(.easeOut(duration: 0.9)) { burnIn = 0 }
    }
}

// MARK: - (2) Vexeth Responds banner — the crimson mirror of LevelUpBanner

/// "VEXETH RESPONDS — NOVA / — SINGULARITY": the rival's crimson answer to the user's
/// climb, pinned above the hero when a form reveal is unacknowledged. A structural
/// mirror of LevelUpBanner (glowing mark → eyebrow → big title, tap or × to ack,
/// materialize entrance) but crimson-only — never gold. Draws no burst, since
/// AuraBurstView only speaks gold/cyan; the portrait burn-in carries the flash instead.
/// Landing haptic is a single rigid hit (the villain's), not the level-up ramp.
private struct VexethRespondsBanner: View {
    /// 2 (Nova) or 3 (Singularity).
    let form: Int
    let onAcknowledge: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.settTabIsActive) private var tabIsActive

    private var formName: String { form >= 3 ? "SINGULARITY" : "NOVA" }

    var body: some View {
        Button(action: acknowledge) {
            HStack(spacing: 12) {
                // The sacred sigil in crimson — the rival's dark reflection of your power.
                SettSigil(size: 30, color: SettColor.villainCrimson)
                    .auraGlow(SettColor.villainCrimson, radius: 10)
                VStack(alignment: .leading, spacing: 3) {
                    Text("VEXETH RESPONDS")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .kerning(2)
                        .foregroundStyle(SettColor.villainCrimson.opacity(0.9))
                    Text("— \(formName)")
                        .font(.system(.title3, design: .rounded).weight(.heavy).smallCaps())
                        .kerning(1)
                        .foregroundStyle(SettColor.villainCrimson)
                        .shadow(color: SettColor.villainCrimson.opacity(0.5), radius: 6)
                }
                Spacer(minLength: 8)
                Image(systemName: "xmark")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(SettColor.ash)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .hudCard(tint: SettColor.villainCrimson)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .materialize()
        .onAppear {
            if tabIsActive, scenePhase == .active, !reduceMotion,
               !ProcessInfo.processInfo.isLowPowerModeEnabled {
                Haptics.rigid()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Vexeth responds, \(formName). Tap to dismiss.")
        .accessibilityAddTraits(.isButton)
    }

    private func acknowledge() {
        Haptics.selection()
        onAcknowledge()
    }
}
