import SwiftUI
import SwiftData
import SettCore
import UIKit

/// The Scan Ritual v3 (Flow 2). One screen, staged reveal:
/// 1. dark scan card — a horizontal cyan scanline sweeps; then `READING COMPLETE`
///    materializes, a 500 ms seeded digit-scramble prelude runs where the numeral
///    will land, and the SacredNumberView swaps in and odometer-rolls
///    powerLevelBefore → powerLevelAfter (hit-stop, ember burst). On completion:
///    scale punch + a 3-oscillation 2 pt horizontal shake + `Haptics.levelUp`;
/// 2. CEILING BREAK — only when the active character's tier rose (or a
///    ceiling-class badge landed): full-screen CrackOverlay reveals 0 → 1 over
///    0.8 s with `CEILING BROKEN` beneath the scan card;
/// 3. net progress vs previous same-exercise sessions;
/// 4. badges earned (gold medallions, only when non-empty) — plus the patron
///    awakening row when a first-domain badge just woke one;
/// 5. AI commentary + star rating + Done.
/// Tap anywhere skips straight to the final stage. Reduce Motion direct-sets the
/// final state: no scanline, no scramble, no roll, no cracks.
struct WorkoutSummaryView: View {
    let summary: WorkoutSummaryData

    @Environment(ProgressionStore.self) private var progression
    @Environment(WorkoutSessionStore.self) private var session
    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Stage: Int, Comparable {
        case scanning, power, ceiling, net, badges, commentary
        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// Badge keys that count as breaking a ceiling even without a tier change.
    private static let ceilingBadgeKeys: Set<String> = [
        "new_ceiling", "limit_break", "walking_legend", "scanner_breaker",
    ]

    @State private var stage: Stage = .scanning
    @State private var displayedPowerLevel = 0
    @State private var ratingHalfStars = 0
    /// Rendered dark-chamber share card (the social pillar's zero-backend v0).
    /// The 3× social card is intentionally lazy. Rendering it at summary launch used
    /// a large main-actor ImageRenderer allocation during the busiest ceremony frame.
    @State private var cachedShareImage: UIImage?
    @State private var isShowingShareSheet = false
    /// The Scouter Manual, reachable from the receipt so PL never reads as a black box.
    @State private var isShowingHowPowerWorks = false
    /// Post-session note staged/persisted from the wrap-up row.
    @State private var sessionNotes: String?
    @State private var isEditingSessionNotes = false
    /// The awakening row actually rendered this pass. Gates the acknowledge on
    /// dismiss: this view is also presented from DEBUG surfaces (Settings demo
    /// ceremonies, SETT_DEBUG_SURFACE), and a demo run must never consume a real
    /// pending awakening the user hasn't seen.
    @State private var showedAwakening = false

    // Scan Ritual v3 choreography.
    @State private var scrambling = false
    @State private var ceremonyPunch: CGFloat = 1
    @State private var shakeX: CGFloat = 0
    @State private var showCrack = false
    @State private var crackProgress: Double = 0
    @State private var crackOpacity: Double = 1
    // The RADIANT scanner-overload glitch (odometer crossing 9,000): a bone crack
    // that ticks across the scan glass — card-scoped and bone, NOT the gold ceiling
    // break — while the display chokes on the over-9,000 reading.
    @State private var showGlitchCrack = false
    @State private var glitchCrack: Double = 0
    // DIRECTIVE SEALED — resolved once from the workout's routine link (never a fetch
    // in `body`): true when this session ran a planned routine, so it fulfilled today's
    // training directive. A casual / off-record session never seals a directive.
    @State private var directiveSealed = false

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if stage >= .power {
                    SystemMessageView(title: "READING COMPLETE")
                        .transition(.opacity)
                }
                scanCard
                if stage >= .ceiling && ceilingBroken {
                    SystemMessageView(title: "CEILING BROKEN")
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                if stage >= .net {
                    if summary.isCasual {
                        SystemMessageView(title: "OFF THE RECORD",
                                          body: "This session won't count toward net progress. Everything else still counts.")
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    } else {
                        netCard
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
                // The scanner's word on the session, surfaced directly under NET PROGRESS
                // so the space below the reading carries the System Voice instead of dead
                // backdrop. Rides in with the net beat; skipped when there's nothing to say.
                if stage >= .net && !summary.commentary.isEmpty {
                    commentarySlab
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                if stage >= .badges && !summary.completedGoalTitles.isEmpty {
                    goalCompleteCard
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                if stage >= .badges && !summary.newBadgeKeys.isEmpty {
                    badgesCard
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                // A planned routine completed = today's directive fulfilled. Gold (a reward
                // beat), sits with the rest of the rewards; no crimson near it. Home owns
                // the Home-side seal — this is only the session's own acknowledgement.
                if stage >= .badges && directiveSealed {
                    directiveSealedLine
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                if stage >= .commentary {
                    wrapUp
                        .transition(.opacity)
                }
            }
            .padding(16)
        }
        .background(
            TimeChamberBackground(tier: summaryTier, assetName: bgAsset).ignoresSafeArea()
        )
        // A persistent, always-in-view exit. The summary scrolls long — reading,
        // rewards, rating, notes, share — with the Done button at the very end of that
        // scroll, so there was no dismiss on screen until you reached the bottom. This
        // capsule rides above the scroll and calls the SAME dismiss Done does; it
        // arrives once the ceremony settles (stage ≥ .commentary) so it never cuts the
        // reveal short. Additive — the Done button and its tap-skip arrangement are
        // untouched.
        .safeAreaInset(edge: .bottom) {
            if stage >= .commentary {
                returnToChamberBar
            }
        }
        .overlay {
            // The ceiling break: UI fractures over the whole screen, gold light
            // leaking through (bone cores over the gold ramp — "shattered by YOUR
            // power," never a Vexeth-red fissure). Non-interactive (CrackOverlay
            // ignores hits), so tap-to-skip keeps working underneath.
            if showCrack {
                CrackOverlay(progress: crackProgress, color: SettColor.saiyanGold)
                    .opacity(crackOpacity)
                    .ignoresSafeArea()
            }
        }
        .contentShape(Rectangle())
        // SIMULTANEOUS, not .onTapGesture: a plain tap gesture on the ScrollView
        // competed with the Done button (and rating stars / notes) and could swallow
        // their taps — the "Done doesn't work" bug. Simultaneous lets tap-to-skip and
        // the child controls both recognize; skipToEnd() is a no-op once at commentary.
        .simultaneousGesture(TapGesture().onEnded { skipToEnd() })
        // The ritual owns the screen from frame one: full-height sheet, no grabber,
        // chamber-dark background (configured here, inside the presented content —
        // these propagate up to the enclosing sheet in RootView).
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .presentationBackground(TimeChamber.void)
        .sheet(isPresented: $isShowingHowPowerWorks) {
            HowPowerWorksView()
        }
        .sheet(isPresented: $isEditingSessionNotes) {
            SetNoteSheet(initialText: sessionNotes ?? "",
                         title: "Session Notes",
                         placeholder: "great pump, rushed the last superset…") { note in
                sessionNotes = note
                if let workout = fetchWorkout() { session.setWorkoutNotes(note, for: workout) }
            }
        }
        .sheet(isPresented: $isShowingShareSheet) {
            if let cachedShareImage {
                ActivityShareSheet(items: [cachedShareImage])
                    .presentationDetents([.medium, .large])
            }
        }
        .task { await runStages() }
        // Only acknowledge what this ceremony actually delivered: if the row never
        // rendered (skipped badges stage, no pending awakening, DEBUG presentation),
        // the Power tab's banner keeps its right to announce it later.
        .onDisappear {
            if showedAwakening { services.progression.acknowledgePatronAwakening() }
        }
    }

    @MainActor private func sharePowerScan() {
        if cachedShareImage == nil {
            cachedShareImage = renderShareCard()
        }
        guard cachedShareImage != nil else { return }
        isShowingShareSheet = true
    }

    @MainActor private func renderShareCard() -> UIImage? {
        let card = SummaryShareCard(
            title: summary.title,
            powerLevel: summary.powerLevelAfter,
            netReps: summary.netReps,
            netVolumeGrams: summary.netVolumeGrams,
            netIsNew: summary.netIsNew,
            durationSeconds: summary.durationSeconds,
            unit: services.settings.unit,
            isCasual: summary.isCasual
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        return renderer.uiImage
    }

    // MARK: Staging

    private var powerDelta: Int { summary.powerLevelAfter - summary.powerLevelBefore }

    /// Tier of the active character rose, or a ceiling-class badge landed.
    private var ceilingBroken: Bool {
        summary.tierAfter > summary.tierBefore
            || summary.newBadgeKeys.contains(where: Self.ceilingBadgeKeys.contains)
    }

    /// The scouter aura the whole scan wears: red on a ceiling break, amber when
    /// power rose, green otherwise — matching the session's transformation ramp.
    private var summaryTier: AuraTier {
        if ceilingBroken { return .radiant }
        if powerDelta > 0 { return .ascended }
        return .base
    }

    /// The chrome the ceremony wears — the scan card rim, its scanline/scramble, and
    /// the ceiling-break cracks. A ceiling break is the user's OWN power cracking the
    /// ceiling, so at the top of the ramp the accent is bone-white heat (the scouter
    /// whiting out past red), NEVER the overload red: red rim + red cracks beside the
    /// gold numeral and the gold FORM ASCENDED line breach the colour law twice over
    /// (crimson is Vexeth-only, and never beside gold) at the user's proudest moment.
    /// Lower tiers keep the scouter ramp untouched (green holding / amber ascension).
    private var ceremonyAccent: Color {
        ceilingBroken ? SettColor.bone : summaryTier.color
    }

    /// The realm this workout ran in (routine's domain snapshot), else the app
    /// default — the summary rides the same backdrop as the session.
    private var bgAsset: String {
        ChamberBackground.resolve(
            summary.domainRaw ?? UserDefaults.standard.string(forKey: "sett.chamberBackground") ?? "nebula"
        ).assetName
    }

    private func runStages() async {
        displayedPowerLevel = summary.powerLevelBefore
        loadExistingRating()
        if reduceMotion {
            // Direct-set: final values, all cards, no choreography.
            displayedPowerLevel = summary.powerLevelAfter
            stage = .commentary
            return
        }
        try? await Task.sleep(for: .seconds(1.2))
        guard stage < .power else { return }
        withAnimation(.snappy) { stage = .power }

        // (c) 500 ms digit-scramble prelude where the numeral will land.
        scrambling = true
        try? await Task.sleep(for: .milliseconds(500))
        guard stage == .power else { return }
        scrambling = false

        // (b) the real SacredNumberView is now showing powerLevelBefore; after a
        // beat, flip the value and let its odometer (slot roll, hit-stop at every
        // crossed hundred, ember burst) do the count-up. When this ascension carries
        // the reading up across 9,000 into RADIANT, the scouter can't parse the
        // over-9,000 number — it stutters (the franchise joke) before it breaks through.
        try? await Task.sleep(for: .milliseconds(250))
        guard stage == .power else { return }
        if crossesRadiant {
            await runRadiantOverload()
        } else {
            displayedPowerLevel = summary.powerLevelAfter
            try? await Task.sleep(for: .seconds(1.1))
        }
        guard stage == .power else { return }

        // (d) completion ceremony. A GAIN earns the full transformation: level-up
        // haptic + scale punch + 3-oscillation 2 pt shake. A DROP is a down-week /
        // comeback reading, not a failure — no level-up haptic, no punch, no shake
        // (that would celebrate a loss, and it lands hardest on comeback sessions);
        // just a soft settle so the number still registers as landed.
        if powerDelta > 0 {
            Haptics.levelUp()
            ceremonyPunch = 1.06
            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { ceremonyPunch = 1 }
            for oscillation in 0 ..< 6 { // 6 half-cycles = 3 oscillations
                withAnimation(.linear(duration: 0.05)) {
                    shakeX = oscillation.isMultiple(of: 2) ? 2 : -2
                }
                try? await Task.sleep(for: .milliseconds(50))
            }
            withAnimation(.linear(duration: 0.05)) { shakeX = 0 }
            try? await Task.sleep(for: .milliseconds(350))
        } else if powerDelta < 0 {
            Haptics.light()
            try? await Task.sleep(for: .milliseconds(350))
        }
        guard stage < .ceiling else { return }

        // (e) CEILING BREAK — staged before net/badges/XP.
        if ceilingBroken {
            withAnimation(.snappy) { stage = .ceiling }
            showCrack = true
            crackProgress = 0
            // Timer-driven reveal (CrackOverlay's progress is not animatable):
            // 16 steps × 50 ms = 0.8 s; landing exactly on 1 fires its flash.
            let steps = 16
            for step in 1 ... steps {
                try? await Task.sleep(for: .milliseconds(50))
                guard showCrack else { break }
                crackProgress = Double(step) / Double(steps)
            }
            try? await Task.sleep(for: .milliseconds(600))
            withAnimation(.easeOut(duration: 0.4)) { crackOpacity = 0 }
            try? await Task.sleep(for: .milliseconds(400))
            showCrack = false
            crackOpacity = 1
        }

        guard stage < .net else { return }
        withAnimation(.snappy) { stage = .net }

        try? await Task.sleep(for: .seconds(0.7))
        guard stage < .badges else { return }
        withAnimation(.snappy) { stage = .badges }
        if !summary.newBadgeKeys.isEmpty { Haptics.prSignature() }

        try? await Task.sleep(for: .seconds(1.4))
        guard stage < .commentary else { return }
        withAnimation(.snappy) { stage = .commentary }
    }

    /// This ascension carries the odometer up across 9,000 into RADIANT — the
    /// "over 9000" reading the scouter chokes on. Gates the scanner-overload stutter.
    private var crossesRadiant: Bool {
        summary.powerLevelBefore < 9_000 && summary.powerLevelAfter >= 9_000
    }

    /// The over-9,000 stutter (Scanner-Breaker's franchise wink). The reading climbs
    /// to the brink, then the display overloads: the numeral scrambles again, a bone
    /// crack ticks across the scan glass with a rigid jolt, and only then does the
    /// number break through and land on the RADIANT value. This is the scanner's OWN
    /// glass failing on the reading — so the crack is bone and card-scoped, never the
    /// gold ceiling break (that lands later, separately). Only ever reached with Reduce
    /// Motion off (runStages direct-sets under RM, so the stutter is skipped entirely).
    private func runRadiantOverload() async {
        // Climb to the brink — the last clean reading before the overflow. If we're
        // already sitting in the 8,99x band, the display's already there; don't roll back.
        let brink = 8_990
        if summary.powerLevelBefore < brink {
            displayedPowerLevel = brink
            try? await Task.sleep(for: .seconds(0.9)) // odometer roll + its hit-stops
        }
        guard stage == .power else { return }

        // Overload: the reading can't resolve. Scramble reprise where the numeral sits,
        // a bone crack ramping to its flash across the scan glass, a rigid tick.
        Haptics.rigid()
        showGlitchCrack = true
        glitchCrack = 0
        scrambling = true
        let steps = 5
        for step in 1 ... steps {
            try? await Task.sleep(for: .milliseconds(45))
            guard stage == .power else { scrambling = false; showGlitchCrack = false; return }
            glitchCrack = Double(step) / Double(steps) // reaching 1 fires CrackOverlay's flash
        }
        try? await Task.sleep(for: .milliseconds(350)) // let the flash decay + a beat of held static
        guard stage == .power else { scrambling = false; showGlitchCrack = false; return }
        Haptics.rigid()
        scrambling = false
        showGlitchCrack = false

        // Break through — the reading resolves past 9,000; the odometer lands on RADIANT
        // and the gold FORM ASCENDED line on the receipt gets its payoff. The short beat
        // here lets SacredNumberView re-mount at the brink first, so the FINAL stretch
        // rolls (same reason the opening prelude sleeps before flipping the value).
        try? await Task.sleep(for: .milliseconds(200))
        guard stage == .power else { return }
        displayedPowerLevel = summary.powerLevelAfter
        try? await Task.sleep(for: .seconds(1.1))
    }

    private func skipToEnd() {
        guard stage < .commentary else { return }
        // Land everything: the running task's stage guards all fail after this.
        scrambling = false
        showCrack = false
        crackOpacity = 1
        showGlitchCrack = false
        glitchCrack = 0
        shakeX = 0
        ceremonyPunch = 1
        displayedPowerLevel = summary.powerLevelAfter
        if reduceMotion {
            stage = .commentary
        } else {
            withAnimation(.snappy) { stage = .commentary }
        }
    }

    // MARK: Stage 1 — scan card

    private var scanCard: some View {
        VStack(spacing: 12) {
            Text(summary.title)
                .font(.headline)
                .foregroundStyle(SettColor.bone)
            Text(durationText)
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(SettColor.ash)
            if stage >= .power {
                VStack(spacing: 8) {
                    // (i) → the Scouter Manual — HowPowerWorks, discoverable at the
                    // exact moment the number lands.
                    HStack(spacing: 5) {
                        Eyebrow("POWER LEVEL")
                        Button { isShowingHowPowerWorks = true } label: {
                            Image(systemName: "info.circle")
                                .font(.caption2)
                                .foregroundStyle(SettColor.ash)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("How Power Level works")
                    }
                    powerReadout
                    if powerDelta != 0 {
                        deltaChip
                    }
                    if powerDelta < 0 {
                        dropReframeLine
                    }
                    receiptRows
                }
            } else {
                Text("SCANNING…")
                    .font(.system(.footnote, design: .monospaced).weight(.bold))
                    .kerning(2)
                    .foregroundStyle(ceremonyAccent)
                    .frame(height: 100)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .hudCard(tint: ceremonyAccent, heavy: true, radius: 18, padding: nil)
        .overlay {
            // Clip only the scanline, so the numeral's ember halo can spill.
            if stage == .scanning && !reduceMotion {
                scanline
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
        .overlay {
            // The scanner glass fracturing on the over-9,000 reading — bone (the scouter
            // whiting out past red), clipped to the card so it stays a scan-glass crack,
            // not the screen-wide gold ceiling break. Brief; gone as the number lands.
            if showGlitchCrack {
                CrackOverlay(progress: glitchCrack, color: SettColor.bone)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .allowsHitTesting(false)
            }
        }
        .scaleEffect(ceremonyPunch)
        .offset(x: shakeX)
    }

    /// (b) + (c): during the 500 ms prelude a seeded digit-scramble runs where
    /// the numeral will land — cyan, because the reading is still ki, not yet
    /// the sacred number. Then the real SacredNumberView swaps in showing
    /// `powerLevelBefore`; `runStages` flips `displayedPowerLevel` a beat later
    /// and the view's own odometer physics carry the count-up.
    @ViewBuilder
    private var powerReadout: some View {
        if scrambling {
            HStack(spacing: 10) {
                SettSigil(size: 34, color: ceremonyAccent)
                ScrambleNumeral(
                    digitCount: String(max(summary.powerLevelAfter, 1)).count,
                    seed: UInt64(bitPattern: Int64(summary.powerLevelAfter))
                        &* 0x9E37_79B9_7F4A_7C15
                        &+ UInt64(bitPattern: Int64(summary.powerLevelBefore)),
                    color: ceremonyAccent
                )
            }
            .frame(height: 68)
        } else {
            SacredNumberView(value: displayedPowerLevel, size: .xl)
                .frame(height: 68)
        }
    }

    /// The receipt: WHERE the delta came from (all three levers) and where the
    /// climb goes next (the endless Forms ladder). PL stops being a black box.
    @ViewBuilder
    private var receiptRows: some View {
        let ssDelta = summary.strengthScoreAfter - summary.strengthScoreBefore
        let wvlDelta = summary.weeklyVolumeLbAfter - summary.weeklyVolumeLbBefore
        let streakMoved = summary.consistencyAfter != summary.consistencyBefore
        let minQualifyingSets = progression.config?.qualifyingWorkout.minEffectiveSets ?? 8
        let minQualifyingMinutes = progression.config?.qualifyingWorkout.minDurationMinutes ?? 25
        let form = UserForm.form(forPL: summary.powerLevelAfter)
        let formBefore = UserForm.form(forPL: summary.powerLevelBefore)
        VStack(spacing: 5) {
            if ssDelta != 0 || wvlDelta != 0 || streakMoved {
                ReceiptLeversRow(ssDelta: ssDelta, wvlDelta: wvlDelta,
                                 streakMoved: streakMoved,
                                 consistencyBefore: summary.consistencyBefore,
                                 consistencyAfter: summary.consistencyAfter)
            }
            if summary.surgeActive {
                // Gold-free by design: the surge is banked rest (action), not a reward.
                Text("REST BANKED — VOLUME ×1.25 THIS SCAN")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .kerning(1)
                    .foregroundStyle(SettColor.heroCyan)
            }
            if !summary.didQualify {
                // The POWER LEVEL header already carries the (i) → Scouter Manual; a
                // second info icon on this line just doubled it. Copy is self-explaining.
                Text("NOT A QUALIFYING SCAN — NEEDS \(minQualifyingSets)+ EFFECTIVE SETS · \(minQualifyingMinutes)+ MIN")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .kerning(1)
                    .foregroundStyle(SettColor.ash)
                    .multilineTextAlignment(.center)
            }
            if form.index > formBefore.index {
                FormAscendedLine(form: form)
            } else {
                Text("\(form.title) · \((form.nextPL - summary.powerLevelAfter).formatted()) PL TO NEXT FORM")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .kerning(1)
                    .foregroundStyle(SettColor.ash)
            }
        }
        .padding(.top, 2)
    }

    private var deltaChip: some View {
        // Gold is the reward hue — it celebrates a GAIN only. A drop (down-week /
        // comeback) is never gold-for-a-loss: it settles to ash, no reward tint.
        let tint = powerDelta > 0 ? SettColor.saiyanGold : SettColor.ash
        return Text("\(powerDelta > 0 ? "+" : "")\(powerDelta) ⚡")
            .font(.subheadline.weight(.bold))
            .monospacedDigit()
            .foregroundStyle(tint)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(tint.opacity(0.15), in: Capsule())
    }

    /// The reframe under a DROP: names what the session actually banked (the receipt
    /// levers that still moved up) against what the decay window took, so a negative
    /// reading reads as "absence met with patience," never failure. Only shown when
    /// `powerDelta < 0`; a gain keeps the clean gold chip with nothing to explain.
    private var dropReframeLine: some View {
        let ssDelta = summary.strengthScoreAfter - summary.strengthScoreBefore
        let wvlDelta = summary.weeklyVolumeLbAfter - summary.weeklyVolumeLbBefore
        let streakUp = summary.consistencyAfter > summary.consistencyBefore
        var banked: [String] = []
        if ssDelta > 0 { banked.append("+\(ssDelta.formatted()) strength") }
        if wvlDelta > 0 { banked.append("+\(wvlDelta.formatted()) volume") }
        if streakUp { banked.append("a longer streak") }
        let middle = banked.isEmpty ? "the work still counts"
                                    : "today banked \(banked.joined(separator: ", "))"
        return Text("The clock took \(abs(powerDelta)) — \(middle). Windows refill as you train.")
            .font(.footnote)
            .foregroundStyle(SettColor.ash)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The scouter scan: a horizontal band in the scan's aura hue sweeping down the
    /// dark card, driven by `phaseAnimator` while the scan stage is active.
    private var scanline: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(LinearGradient(colors: [.clear, ceremonyAccent.opacity(0.8), .clear],
                                     startPoint: .top, endPoint: .bottom))
                .frame(height: 28)
                .phaseAnimator([0.0, 1.0]) { view, phase in
                    view.offset(y: phase * (proxy.size.height + 28) - 28)
                } animation: { phase in
                    phase == 1.0 ? .linear(duration: 1.2) : .linear(duration: 0.01)
                }
        }
        .allowsHitTesting(false)
    }

    private var durationText: String {
        let minutes = max(1, summary.durationSeconds / 60)
        if minutes >= 60 { return "\(minutes / 60)h \(minutes % 60) min" }
        return "\(minutes) min"
    }

    // MARK: Stage 2 — net progress

    private var netCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Eyebrow("NET PROGRESS", tint: SettColor.bone)
            } icon: {
                Image(systemName: summary.netVolumeGrams >= 0 ? "arrow.up.right" : "arrow.down.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(SettColor.heroCyan)
            }
            if summary.netIsNew {
                Text("NEW TERRITORY")
                    .font(.headline)
                    .kerning(1.5)
                    .foregroundStyle(SettColor.heroCyan)
                Text("First time logging this work — baseline set.")
                    .font(.footnote)
                    .foregroundStyle(SettColor.ash)
            } else {
                let unit = services.settings.unit
                let netWeightTarget = Int((Double(summary.netVolumeGrams) / unit.gramsPerUnit).rounded())
                HStack(spacing: 24) {
                    netStat(value: netWeightTarget, caption: "net weight",
                            positive: summary.netVolumeGrams >= 0) {
                        "\($0 >= 0 ? "+" : "")\($0) \(unit.symbol)"
                    }
                    netStat(value: summary.netReps, caption: "net reps",
                            positive: summary.netReps >= 0) {
                        "\($0 >= 0 ? "+" : "")\($0)"
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
    }

    /// The net-progress numbers roll up from 0 when the net card reveals (stage ≥ .net
    /// mounts this, so CountUpNumber's own onAppear drives the tally; RM-safe inside).
    /// `format` keeps the sign + unit put while the digits roll.
    private func netStat(value target: Int, caption: String, positive: Bool,
                         format: @escaping (Int) -> String) -> some View {
        // A negative net while CUTTING is the expected trade, not an alarm — ash,
        // not red. Bulk/maintain keep the red so a real slide still reads as one.
        let negative = summary.phase == .cutting ? SettColor.ash : SettColor.negative
        return VStack(alignment: .leading, spacing: 2) {
            CountUpNumber(value: target, from: 0, font: PowerFont.m(),
                          color: positive ? SettColor.positive : negative,
                          format: format)
            Text(caption)
                .font(.footnote)
                .foregroundStyle(SettColor.ash)
        }
    }

    // MARK: Stage 3 — badges earned

    private var badgesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Eyebrow("BADGES EARNED", tint: SettColor.bone)
            } icon: {
                Image(systemName: "medal.fill")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(SettColor.saiyanGold)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(Array(summary.newBadgeKeys.enumerated()), id: \.element) { index, key in
                        BadgePremiereMedallion(key: key,
                                               name: badgeName(key),
                                               rarity: badgeRarity(key),
                                               patronLine: PatronLines.line(forBadgeKey: key),
                                               index: index)
                    }
                }
            }
            // Bursts spill past the ScrollView's bounds — don't clip the premiere.
            .scrollClipDisabled()
            if let patron = services.progression.pendingPatronAwakening {
                // The cast beat: a first badge in this patron's domain just landed,
                // so the patron steps out of the dark inside the same ceremony —
                // the Power tab's banner then has nothing left to announce.
                PatronAwakeningRow(patron: patron, index: summary.newBadgeKeys.count)
                    .onAppear { showedAwakening = true }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
    }

    private func badgeName(_ key: String) -> String {
        progression.config?.badge(key)?.name ?? key
    }

    private func badgeRarity(_ key: String) -> BadgeRarity {
        progression.config?.badge(key)?.rarity ?? .bronze
    }

    /// A goal crossed its finish line during this scan — a gold beat in the ceremony,
    /// revealed alongside the badges stage.
    private var goalCompleteCard: some View {
        SystemMessageView(title: "GOAL COMPLETE",
                          body: summary.completedGoalTitles.joined(separator: "\n"))
            .overlay { AuraBurstView(gold: true) }
    }


    // MARK: Rewards — directive seal

    /// This session ran a planned routine, so today's training directive is sealed — a
    /// small gold beat in the rewards cluster (gold = reward; no crimson sits near it).
    /// Home owns the persistent Home-side seal; this is the session's own acknowledgement.
    private var directiveSealedLine: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.seal.fill")
                .font(.caption)
                .foregroundStyle(SettColor.saiyanGold)
            Text("DIRECTIVE SEALED")
                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                .kerning(1.5)
                .foregroundStyle(SettColor.saiyanGold)
        }
        .frame(maxWidth: .infinity)
        .materialize()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Today's directive sealed")
    }

    // MARK: The System Voice slab — the scanner's read, surfaced under NET PROGRESS

    /// The scanner's word on the session, given the System Voice's weight: hudCard +
    /// the shared materialize entrance, the line in bone, its source in iron. Lives
    /// directly under NET PROGRESS (was a settCard buried at the very bottom of the
    /// scroll) so the reading and its commentary read as one beat and the space below
    /// isn't dead backdrop.
    private var commentarySlab: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label {
                Eyebrow("SCANNER REPORT", tint: SettColor.bone)
            } icon: {
                Image(systemName: "sparkles")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(SettColor.heroCyan)
            }
            Text(summary.commentary)
                .font(.body)
                .foregroundStyle(SettColor.bone)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(summary.commentarySource == .onDevice ? "Generated on device" : "sett scanner")
                .font(.footnote)
                .foregroundStyle(SettColor.iron)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hudCard(tint: SettColor.heroCyan)
        .materialize()
    }

    // MARK: Wrap-up + persistent exit

    /// The always-in-view exit pinned below the scroll. Cyan/bone — an exit is an
    /// action, never a gold reward — and calls the SAME `dismiss()` the Done button
    /// does, so both close the sheet identically. Additive: the Done button and its
    /// tap-to-skip arrangement are left exactly as they were.
    private var returnToChamberBar: some View {
        Button { dismiss() } label: {
            HStack(spacing: 8) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.footnote.weight(.bold))
                Text("RETURN TO CHAMBER")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .kerning(1.5)
            }
            .foregroundStyle(SettColor.bone)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(TimeChamber.void.opacity(0.9), in: Capsule())
            .overlay {
                Capsule().strokeBorder(SettColor.heroCyan.opacity(0.5), lineWidth: 1)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(PressableSlabStyle(haptic: .light))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .accessibilityLabel("Return to chamber")
    }

    private var wrapUp: some View {
        VStack(spacing: 16) {
            starRating
            sessionNotesRow
            if !summary.isCasual {
                Button(action: sharePowerScan) {
                    Label("Share Power Scan", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SettColor.heroCyan)
                }
                .buttonStyle(.plain)
            }
            // Dismiss THIS sheet only; the cover it rode up over closes in the sheet's
            // onDismiss (ActiveWorkoutView). Doing both at once — tearing down the cover
            // that hosts this sheet in the same transaction — left the tap dead.
            ChamberCTAButton("Done") { dismiss() }
        }
    }

    /// Optional post-session note, written before Done — the one moment "how did that
    /// feel" is still fresh. Persists straight onto the workout via the store.
    private var sessionNotesRow: some View {
        Button { isEditingSessionNotes = true } label: {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "text.alignleft")
                    .font(.footnote)
                    .foregroundStyle(SettColor.ash)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow("SESSION NOTES")
                    if let sessionNotes, !sessionNotes.isEmpty {
                        Text(sessionNotes)
                            .font(.subheadline)
                            .foregroundStyle(SettColor.bone)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                    } else {
                        Text("How did this session feel?")
                            .font(.subheadline)
                            .foregroundStyle(SettColor.ash)
                    }
                }
                Spacer(minLength: 4)
                // Was square.and.pencil — its glyph sits high in a tall box, which
                // pulled the whole row up and left a gap at the slab's bottom. The
                // chevron matches the app's other tappable rows and centers cleanly.
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(SettColor.iron)
                    .frame(width: 18)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .nestedSlab()
        .accessibilityLabel(sessionNotes?.isEmpty == false
                            ? "Session notes: \(sessionNotes!)" : "Add session notes")
    }

    // MARK: Star rating (0…10 half stars on 5 tappable stars)

    private var starRating: some View {
        VStack(spacing: 8) {
            Text("Rate this workout")
                .font(.subheadline)
                .foregroundStyle(SettColor.ash)
            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { star in
                    starButton(star)
                }
            }
            // One adjustable VoiceOver control (swipe up/down = ±½ star) instead of
            // five onTapGesture halves VoiceOver can't reach.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Workout rating")
            .accessibilityValue(ratingValueText)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: setRating(halfStars: min(10, ratingHalfStars + 1))
                case .decrement: setRating(halfStars: max(0, ratingHalfStars - 1))
                @unknown default: break
                }
            }
        }
    }

    private func starButton(_ star: Int) -> some View {
        // Cyan, not gold: rating is an input control (ki/action), not a reward.
        Image(systemName: starSymbol(star))
            .font(.title)
            .foregroundStyle(SettColor.heroCyan)
            .frame(width: 44, height: 44)
            .overlay {
                HStack(spacing: 0) {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { setRating(halfStars: star * 2 - 1) }
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { setRating(halfStars: star * 2) }
                }
            }
            .accessibilityHidden(true)   // the parent row is the adjustable a11y element
    }

    private var ratingValueText: String {
        ratingHalfStars == 0 ? "Not rated"
            : "\(String(format: "%.1f", Double(ratingHalfStars) / 2)) stars"
    }

    private func starSymbol(_ star: Int) -> String {
        if ratingHalfStars >= star * 2 {
            "star.fill"
        } else if ratingHalfStars == star * 2 - 1 {
            "star.leadinghalf.filled"
        } else {
            "star"
        }
    }

    private func setRating(halfStars: Int) {
        // Tapping the current value again clears the rating.
        ratingHalfStars = ratingHalfStars == halfStars ? 0 : halfStars
        Haptics.selection()
        persistRating()
    }

    private func loadExistingRating() {
        let workout = fetchWorkout()
        ratingHalfStars = workout?.ratingHalfStars ?? 0
        sessionNotes = workout?.notes
        // A session started from a routine carries its routineID — that's the planned
        // routine, so completing it fulfills today's training directive. Off-record
        // sessions never seal. Resolved here on the one fetch so `body` stays fetch-free.
        directiveSealed = !summary.isCasual && workout?.routineID != nil
    }

    private func persistRating() {
        guard let workout = fetchWorkout() else { return }
        workout.ratingHalfStars = ratingHalfStars == 0 ? nil : ratingHalfStars
        workout.updatedAt = .now
        workout.needsPush = true
        try? modelContext.save()
    }

    private func fetchWorkout() -> Workout? {
        let workoutID = summary.id
        var descriptor = FetchDescriptor<Workout>(predicate: #Predicate { $0.id == workoutID })
        descriptor.fetchLimit = 1
        return (try? modelContext.fetch(descriptor))?.first
    }
}

// MARK: - Badge premiere medallion (Stage 3)

/// One earned medallion, premiered: a spring scale-in (0.6 → 1) plus a one-shot
/// gold AuraBurstView, staggered ~150 ms per index so a multi-badge haul reads as
/// a volley, not a clump. When the owning patron has a premiere line, it sits beneath
/// the name in their voice — italic, bone/ash, never crimson — the cast beat on the
/// medallion itself. Reduce Motion: direct-set scale, no burst (AuraBurstView is
/// RM-clear anyway).
private struct BadgePremiereMedallion: View {
    let key: String
    let name: String
    let rarity: BadgeRarity
    var patronLine: String? = nil
    let index: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scale: CGFloat = 0.6
    @State private var showBurst = false

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().fill(SettColor.card)
                BadgeSigilView(key: key, size: 56)
                Circle().strokeBorder(rarity.badgeRingStyle, lineWidth: 2)
            }
            .frame(width: 64, height: 64)
            .scaleEffect(scale)
            .overlay {
                if showBurst {
                    AuraBurstView(gold: true)
                        .frame(width: 130, height: 130)
                }
            }
            Text(name)
                .font(.caption2)
                .foregroundStyle(SettColor.bone)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(width: 112, height: 28, alignment: .top)
            if let patronLine {
                // The owning patron's word over the fresh medallion — italic, ash, no
                // gold (the medal already carries the reward hue) and no crimson.
                Text(patronLine)
                    .font(.caption2.italic())
                    .foregroundStyle(SettColor.ash)
                    .multilineTextAlignment(.center)
                    .lineLimit(4)
                    .minimumScaleFactor(0.8)
                    .frame(width: 112, alignment: .top)
            }
        }
        .task {
            guard !reduceMotion else {
                scale = 1
                return
            }
            try? await Task.sleep(for: .milliseconds(150 * index))
            showBurst = true
            withAnimation(.spring(response: 0.4, dampingFraction: 0.55)) { scale = 1 }
        }
    }
}

// MARK: - Patron awakening row (Stage 3)

/// A patron's first-domain badge just landed, so they awaken here, inside the
/// ceremony — the volley's closing shot, on the medallions' stagger clock
/// (`index` = badge count puts the row 150 ms after the last medallion) and
/// their materialize grammar (spring scale-in, 0.6 → 1). Gold eyebrow: an
/// awakening is a reward moment, not an action. No AuraBurstView — the
/// medallions already carried the gold fireworks; the face IS the beat.
/// Reduce Motion: plain fade, no stagger, no spring.
private struct PatronAwakeningRow: View {
    let patron: CharacterKey
    let index: Int

    @Environment(ProgressionStore.self) private var progression
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scale: CGFloat = 0.6
    @State private var opacity: Double = 0

    var body: some View {
        HStack(spacing: 12) {
            CharacterAvatarView(character: patron,
                                tier: .base,
                                formTier: progression.patronFormTier(for: patron),
                                size: 56,
                                locked: false)
            VStack(alignment: .leading, spacing: 2) {
                Eyebrow("PATRON AWAKENED", tint: SettColor.saiyanGold)
                Text(patron.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(SettColor.bone)
            }
            Spacer(minLength: 0)
        }
        .scaleEffect(scale)
        .opacity(opacity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Patron awakened: \(patron.displayName)")
        .task {
            guard !reduceMotion else {
                scale = 1
                withAnimation(.easeOut(duration: 0.3)) { opacity = 1 }
                return
            }
            try? await Task.sleep(for: .milliseconds(150 * index))
            withAnimation(.spring(response: 0.4, dampingFraction: 0.55)) {
                scale = 1
                opacity = 1
            }
        }
    }
}

// MARK: - Receipt levers row (Stage 1, staggered)

/// The three receipt levers (STRENGTH / VOLUME / STREAK) ticked in one at a time
/// (~100 ms apart) so the delta's sources read as a sequence, not a block — the same
/// stagger grammar as BadgePremiereMedallion. Reduce Motion: all levers revealed at
/// once. Which levers show and their values are unchanged; only the reveal is new.
private struct ReceiptLeversRow: View {
    let ssDelta: Int
    let wvlDelta: Int
    let streakMoved: Bool
    let consistencyBefore: Double
    let consistencyAfter: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How many levers have ticked in so far; walks 0 → 3 to drive the stagger.
    @State private var revealed = 0

    var body: some View {
        HStack(spacing: 14) {
            lever("STRENGTH", delta: ssDelta, index: 0)
            lever("VOLUME", delta: wvlDelta, index: 1)
            if streakMoved { streakLever(index: 2) }
        }
        .task {
            guard !reduceMotion else { revealed = 3; return }
            for step in 1 ... 3 {
                try? await Task.sleep(for: .milliseconds(100))
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { revealed = step }
            }
        }
    }

    private func shown(_ index: Int) -> Bool { index < revealed }

    private func lever(_ label: String, delta: Int, index: Int) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .kerning(1)
                .foregroundStyle(SettColor.ash)
            Text(delta == 0 ? "—" : "\(delta > 0 ? "+" : "")\(delta.formatted())")
                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(delta > 0 ? SettColor.positive
                                 : delta < 0 ? SettColor.ash : SettColor.iron)
        }
        .staggerReveal(shown(index))
    }

    /// The third lever: consistency's additive share of the strength core.
    private func streakLever(index: Int) -> some View {
        HStack(spacing: 4) {
            Text("STREAK")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .kerning(1)
                .foregroundStyle(SettColor.ash)
            Text("\(bonusText(consistencyBefore)) → \(bonusText(consistencyAfter))")
                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(consistencyAfter > consistencyBefore
                                 ? SettColor.positive : SettColor.ash)
        }
        .staggerReveal(shown(index))
    }

    private func bonusText(_ value: Double) -> String {
        "+" + ((value - 1) * 100).formatted(.number.precision(.fractionLength(0))) + "%"
    }
}

private extension View {
    /// A lever's staggered entrance: fade + a small rise/scale, gated by `shown`.
    func staggerReveal(_ shown: Bool) -> some View {
        opacity(shown ? 1 : 0)
            .scaleEffect(shown ? 1 : 0.9)
            .offset(y: shown ? 0 : 4)
    }
}

// MARK: - Form-ascended line (Stage 1)

/// The gold FORM ASCENDED beat, given weight: a spring scale-in (0.8 → 1) plus a
/// gentle auraGlow pulse so the level-up registers on the receipt. No haptic here —
/// the odometer ceremony already fires Haptics.levelUp; a second would double it.
/// Reduce Motion: static final state (full scale, steady glow), no pulse.
private struct FormAscendedLine: View {
    let form: UserForm

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scale: CGFloat = 0.8

    var body: some View {
        HStack(spacing: 8) {
            // The crossed-INTO form's gold emblem, given the FORM ASCENDED climax its
            // due prominence (FormEmblemView maps index 0…4 → Form_base/kindled/ascendant/
            // radiant/zenith, then adds one crown prong per endless Zenith rank). Gold
            // reward art beside the gold line — no crimson. Static image, so it's
            // Reduce-Motion clear; the line's own spring scale-in still owns the entrance.
            FormEmblemView(form: form, size: 44)
            Text("FORM ASCENDED — \(form.title)")
                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                .kerning(1.5)
                .foregroundStyle(SettColor.saiyanGold)
                .shadow(color: SettColor.saiyanGold.opacity(0.5), radius: 5)
        }
            // Steady glow, not a repeatForever shadow-radius pulse — animating a shadow
            // radius on a loop re-rasterizes every frame (costly, and it runs away if the
            // view is ever off-screen). The spring scale-in is what makes the beat land.
            .auraGlow(SettColor.saiyanGold, radius: 9)
            .scaleEffect(scale)
            .task {
                guard !reduceMotion else { scale = 1; return }
                withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) { scale = 1 }
            }
    }
}

/// UIKit's share controller can be presented after the user asks to share, unlike a
/// ShareLink whose item must already exist while SwiftUI builds the summary. This is
/// what lets the expensive 3× card render stay fully deferred and cached.
private struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController,
                                context: Context) {}
}

// MARK: - Share card (the social pillar's zero-backend v0)

/// A self-contained dark-chamber card rendered by `ImageRenderer` for ShareLink —
/// the group iMessage thread becomes the interim leaderboard for ~zero cost. The
/// POWER LEVEL stays gold (the sacred number); no @Environment so it renders clean.
struct SummaryShareCard: View {
    let title: String
    let powerLevel: Int
    let netReps: Int
    let netVolumeGrams: Int
    let netIsNew: Bool
    let durationSeconds: Int
    let unit: WeightUnit
    let isCasual: Bool

    private var netVolume: Int { Int((Double(netVolumeGrams) / unit.gramsPerUnit).rounded()) }
    private var userForm: UserForm { UserForm.form(forPL: powerLevel) }
    private func signed(_ v: Int) -> String { v > 0 ? "+\(v)" : "\(v)" }
    private var durationText: String {
        let m = max(1, durationSeconds / 60)   // floor at 1m, matching the summary card
        return m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m)m"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                SettSigil(size: 20, color: SettColor.saiyanGold)
                Text("SETT")
                    .font(.system(size: 20, weight: .heavy, design: .monospaced))
                    .kerning(6)
                    .foregroundStyle(SettColor.bone)
            }
            .padding(.top, 40)

            Spacer()

            Text(title.uppercased())
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .kerning(2)
                .foregroundStyle(SettColor.ash)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 24)

            Text("POWER LEVEL")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .kerning(3)
                .foregroundStyle(SettColor.ash)
                .padding(.top, 26)

            Text("\(powerLevel)")
                .font(.system(size: 92, weight: .heavy, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(SettColor.saiyanGold)
                .shadow(color: SettColor.saiyanGold.opacity(0.5), radius: 22)

            HStack(spacing: 10) {
                FormEmblemView(form: userForm, size: 42)
                Text(userForm.title)
                    .font(.system(size: 14, weight: .heavy, design: .monospaced))
                    .kerning(2)
                    .foregroundStyle(SettColor.heroCyan)
            }

            Spacer()

            VStack(spacing: 14) {
                if netIsNew {
                    Text("NEW TERRITORY")
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .kerning(2)
                        .foregroundStyle(SettColor.heroCyan)
                } else {
                    HStack(spacing: 30) {
                        stat(signed(netReps), "NET REPS")
                        stat(signed(netVolume), "NET \(unit.symbol.uppercased())")
                    }
                }
                stat(durationText, "TIME")
            }
            .padding(.bottom, 40)
        }
        .frame(width: 440, height: 560)
        .background(SettColor.screen)
        .overlay {
            Rectangle().strokeBorder(SettColor.saiyanGold.opacity(0.18), lineWidth: 1)
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 22, weight: .heavy, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(SettColor.bone)
            Text(label)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .kerning(1)
                .foregroundStyle(SettColor.ash)
        }
    }
}

// MARK: - Digit-scramble prelude (Scan Ritual v3, step c)

/// Mono digits cycling seeded pseudo-random values, one per numeral position:
/// ~9 frames over ~500 ms (55 ms cadence), each frame a PURE function of
/// (seed, frame, position) through an LCG — deterministic chrome, never
/// SystemRandom, never Date. The parent swaps this out for the real
/// SacredNumberView when the prelude ends; this view never appears under
/// Reduce Motion (the ritual direct-sets instead).
private struct ScrambleNumeral: View {
    let digitCount: Int
    let seed: UInt64
    var color: Color = SettColor.heroCyan

    @State private var frame = 0

    var body: some View {
        Text(scrambledText)
            .font(.system(size: 56, weight: .heavy, design: .monospaced).italic())
            .foregroundStyle(color.opacity(0.85))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .accessibilityHidden(true)
            .task {
                for step in 1 ..< 9 {
                    try? await Task.sleep(for: .milliseconds(55))
                    frame = step
                }
            }
    }

    private var scrambledText: String {
        // Knuth MMIX LCG, re-seeded per frame so every position cycles.
        var state = seed &+ UInt64(frame + 1) &* 0x9E37_79B9_7F4A_7C15
        var digits = ""
        for _ in 0 ..< max(digitCount, 1) {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            digits += String((state >> 33) % 10)
        }
        return digits
    }
}
