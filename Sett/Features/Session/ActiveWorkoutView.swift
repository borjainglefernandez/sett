import SwiftUI
import SettCore

/// The Set Player shell (v3.1 — replaces the scrolling card list). A workout is a
/// queue of sets, so the session screen is a player, not a document: one set fills
/// the screen (`SetPlayerView`), rest owns the whole display (`RestOverlayView`),
/// and the old card list survives as the overview pane (`SessionOverviewPane`) — a
/// SIBLING screen under the shared top bar, not a sheet. Sheet presentation left a
/// blank first frame for list-default users and slide animations on every toggle;
/// the panes now switch in place with a crossfade.
///
/// Incognito rules: pure `Color.black` ground (never dungeonBackground in session —
/// no vignette, no grime, no embers), bone/ash/iron text only, hairline dividers
/// instead of etched cards. The only cyan is the LOG slab's hairline flash; the only
/// gold is crit combat text and the beat-reference numeral flash.
///
/// Queue model — view-layer, fully derived, nothing stored: an item is
/// (workoutExercise, set slot). Per exercise, slots = max(planned sets from the
/// source routine, logged sets + 1); the cursor is an (exerciseIndex, slotIndex)
/// pair clamped on every read, so mutations from the overview sheet can never
/// strand it. Swiping past the final set shows the END pane.
struct ActiveWorkoutView: View {
    /// True when the user's default workout view is the list: the overview pane IS
    /// the first frame's content (state-initialized) — no scanner flash, no blank.
    var startsInOverview: Bool = false

    @Environment(WorkoutSessionStore.self) private var session
    @Environment(AppServices.self) private var services
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.activeSettCharacter) private var globalCharacter
    @Environment(\.scenePhase) private var scenePhase

    init(startsInOverview: Bool = false) {
        self.startsInOverview = startsInOverview
        var initial = startsInOverview
        #if DEBUG
        // Screenshot harness: pick the pane BEFORE the first frame. Flipping it in
        // onAppear read as a real bug (list flashed, then scanner crossfaded in).
        if let f = ProcessInfo.processInfo.environment["SETT_DEBUG_OVERVIEW"], !f.isEmpty {
            initial = f != "player"
        }
        #endif
        _isShowingOverview = State(initialValue: initial)
    }

    @State private var cursor = QueuePosition(exerciseIndex: 0, slotIndex: 0)
    @State private var hasInitializedCursor = false
    /// Direction of the last queue move — drives the push transition's edge.
    @State private var movesForward = true
    /// Holds the REST overlay ~0.45 s after a beat-reference log so the gold
    /// numeral flash reads before the countdown takes the screen.
    @State private var isHoldingRestOverlay = false
    /// Zero-rest logs have no REST overlay to carry the readback, so it shows as a
    /// 1.2 s in-place overlay on the SET state before the cursor advances (item 4).
    @State private var isShowingInPlaceReadback = false
    /// Set when finishing an exercise: shows the recap + motivation transition
    /// INSTEAD of a rest countdown (no rest between different exercises).
    @State private var exerciseSummary: ExerciseSummaryData?
    /// The no-rest A→B beat. It replaces the scanner for one second, names the next
    /// movement, then advances without ever arming the round rest timer.
    @State private var supersetHandoff: SupersetHandoffData?
    @State private var supersetHandoffTask: Task<Void, Never>?
    @State private var inPlaceReadbackTask: Task<Void, Never>?
    @State private var restOverlayHoldTask: Task<Void, Never>?
    /// A round-major queue would otherwise revisit an explicitly skipped movement on
    /// the next round. This caps its target at the work already logged for this view.
    @State private var skippedExerciseIDs: Set<UUID> = []

    /// Ambient aura tier for the shared cosmic backdrop — normally `.base`, jumps
    /// to the last log's outcome tier so the whole chamber glows with the reading,
    /// then eases back. Bumped `transformationToken` fires the full-screen burst.
    @State private var ambientTier: AuraTier = .base
    @State private var transformationToken = 0
    /// Bumped ONLY on a personal best — re-triggers the PR-exclusive gold shockwave
    /// so a PR reads bigger than the transformation burst a normal win gets.
    @State private var prShockToken = 0
    @State private var ambientDecayTask: Task<Void, Never>?
    @State private var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

    @State private var isShowingOverview = false
    @State private var isConfirmingFinish = false
    @State private var isConfirmingCancel = false
    @State private var isConfirmingCasual = false

    /// Floating combat text feed, attached once at the player root; the emitter
    /// travels DOWN via `.environment` so `SetPlayerView` can emit on every commit.
    @State private var combatText = CombatTextEmitter()

    @ScaledMetric(relativeTo: .largeTitle) private var endNumeralSize: CGFloat = 56

    var body: some View {
        @Bindable var session = session
        return Group {
            if let workout = session.activeWorkout {
                player(workout)
            } else {
                // Finished: activeWorkout is nil but the cover stays up (cosmic ground)
                // behind the summary sheet, so Home never flashes through.
                Color.clear
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // The saved workout patron, not the mutable Power-tab selection, owns every
        // descendant scanner/list glyph and voice for the lifetime of this session.
        .environment(\.activeSettCharacter, activeWorkoutPatron)
        .background(TimeChamberBackground(
            tier: ambientTier,
            assetName: sessionDomainAsset,
            motionEnabled: backgroundMotionEnabled)
            .animation(.easeInOut(duration: 0.6), value: ambientTier)
            .allowsHitTesting(false))
        .overlay(TransformationBurst(tier: ambientTier, token: transformationToken).allowsHitTesting(false))
        // PR-exclusive: each new token re-triggers the one-shot expanding gold ring
        // (defaults to saiyanGold, RM-safe). The shell holds REST ~650 ms on gold logs,
        // which covers the 0.6 s shockwave, so no extra timing is needed.
        .overlay {
            if prShockToken > 0 {
                PRShockwaveView()
                    .id(prShockToken)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .combatTextEmitter(combatText)
        .environment(combatText)
        // The post-workout ritual rides UP over the still-present cover. onDismiss
        // covers the swipe case; Done routes through session.dismissSummary() to drop
        // sheet + cover together (no cosmic flash on the way to Home).
        .sheet(item: $session.completedSummary,
               onDismiss: { session.isPresentingWorkout = false }) { summary in
            WorkoutSummaryView(summary: summary)
        }
        // (The list-first default and the SETT_DEBUG_OVERVIEW override are both
        // honored via init state — nothing may flip the pane after the first frame.)
        .confirmationDialog("Finish workout?",
                            isPresented: $isConfirmingFinish,
                            titleVisibility: .visible) {
            Button("Finish anyway") { session.finishWorkout() }
            Button("Keep training", role: .cancel) {}
        } message: {
            Text("Some exercises have no sets logged yet.")
        }
        .confirmationDialog("Discard this workout?",
                            isPresented: $isConfirmingCancel,
                            titleVisibility: .visible) {
            Button("Discard workout", role: .destructive) { session.cancelWorkout() }
            Button("Keep training", role: .cancel) {}
        } message: {
            Text("All sets logged in this session will be deleted.")
        }
        .confirmationDialog("Go off the record?",
                            isPresented: $isConfirmingCasual,
                            titleVisibility: .visible) {
            Button("Go off the record") { session.setCasual(true) }
            Button("Keep recording", role: .cancel) {}
        } message: {
            Text("This session won't count toward net progress. Everything else still counts.")
        }
        // Pane switches must not cancel the one-second A→B handoff. Tear it down
        // only when the active-workout shell itself actually leaves the hierarchy.
        .onChange(of: session.restCompletionSequence) { _, _ in
            guard session.activeWorkout != nil else { return }
            Haptics.success()
            advanceCursor()
        }
        .onReceive(NotificationCenter.default.publisher(
            for: Notification.Name.NSProcessInfoPowerStateDidChange)) { _ in
                lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
        .onDisappear {
            supersetHandoffTask?.cancel()
            inPlaceReadbackTask?.cancel()
            restOverlayHoldTask?.cancel()
            ambientDecayTask?.cancel()
        }
    }

    // MARK: Shell

    private var isRestOverlayVisible: Bool {
        session.restEndsAt != nil && !isHoldingRestOverlay
    }

    /// Full-screen motes are useful only while the scanner itself is visible. The
    /// list is opaque, the summary covers the session, and background/Low Power Mode
    /// should never keep a 20 FPS canvas alive.
    private var backgroundMotionEnabled: Bool {
        scenePhase == .active && !reduceMotion && !lowPowerMode
            && !isShowingOverview && session.completedSummary == nil
    }

    /// The realm this session runs in: the workout's snapshotted domain, else the
    /// app's default realm from Settings.
    private var sessionDomainAsset: String {
        ChamberBackground.resolve(
            session.activeWorkout?.domainRaw ?? services.settings.chamberBackground
        ).assetName
    }

    /// New workouts always carry an explicit value. The global fallback only covers the
    /// transient frame after a workout is cleared for the summary sheet; legacy ongoing
    /// rows deliberately resolve through Workout.patron's migration-safe Vego default.
    private var activeWorkoutPatron: CharacterKey {
        session.activeWorkout?.patron ?? globalCharacter
    }

    private func player(_ workout: Workout) -> some View {
        VStack(spacing: 0) {
            topBar(workout)
                .opacity(isRestOverlayVisible && !isShowingOverview ? 0.55 : 1)
            Rectangle()
                .fill(SettColor.cardBorder)
                .frame(height: 0.5)
            // In-flow (below the top bar) so it never covers the ✕ / timer / ✓ controls.
            if session.saveFault { writeFaultBanner }
            if workout.isCasual {
                offTheRecordPill
                    .opacity(isRestOverlayVisible && !isShowingOverview ? 0.55 : 1)
            }
            patronBar(workout)
                .opacity(isRestOverlayVisible && !isShowingOverview ? 0.55 : 1)
            // Scanner and list are SIBLING panes that swap in place — never a sheet,
            // so switching is a crossfade with no blank frame and no slide-up.
            ZStack {
                if isShowingOverview {
                    SessionOverviewPane()
                        .transition(.opacity)
                } else {
                    scannerContent(workout)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.22), value: isShowingOverview)
        }
        .animation(.snappy, value: session.saveFault)
    }

    private func scannerContent(_ workout: Workout) -> some View {
        let exercises = workout.orderedExercises
        let position = clamped(cursor, in: exercises)
        return ZStack {
            pane(workout, exercises: exercises, position: position)
                .transition(paneTransition)
                // Hide the SET pane while resting or between exercises so the
                // overlay's translucent scrim reveals only the cosmic backdrop.
                .opacity(isRestOverlayVisible || exerciseSummary != nil || supersetHandoff != nil ? 0 : 1)
            if isShowingInPlaceReadback, let readback = session.lastReadback {
                ReadbackBlock(payload: readback, unit: services.settings.unit)
                    .padding(.horizontal, 24)
                    .transition(.opacity)
            }
            if isRestOverlayVisible {
                RestOverlayView(nextLabel: nextPreviewLabel(exercises, from: position),
                                onAdvance: { advanceCursor() })
                    .transition(.opacity)
            }
            if let summary = exerciseSummary {
                // Use the snapshotted win tier (not the live ambientTier, which decays
                // to .base after 8 s) so the recap holds its hue while the user lingers.
                ExerciseTransitionView(data: summary, unit: services.settings.unit,
                                       tier: summary.tier) {
                    exerciseSummary = nil
                    advanceCursor()
                }
                .transition(.opacity)
            }
            if let handoff = supersetHandoff {
                SupersetHandoffView(data: handoff, unit: services.settings.unit)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: isRestOverlayVisible)
        .animation(.easeInOut(duration: 0.2), value: isShowingInPlaceReadback)
        .animation(.easeInOut(duration: 0.3), value: exerciseSummary?.id)
        .animation(.easeInOut(duration: 0.2), value: supersetHandoff?.id)
        // `.gesture` (not `.simultaneousGesture`): descendant button taps take
        // priority, so LOG SET / numerals / chips receive taps; only a clearly
        // horizontal drag (gated in swipeGesture) falls through to page the queue.
        // simultaneousGesture here let the DragGesture swallow every tap.
        .gesture(swipeGesture(exercises))
        .onAppear { initializeCursorIfNeeded(exercises) }
    }

    /// Surfaced instead of silently losing data when a session write fails — the old
    /// `try? save()` let the ceremony play over an unsaved set.
    private var writeFaultBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(TimeChamber.scouterRed)
            Text("SCANNER WRITE FAULT — last change may not be saved")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(SettColor.bone)
                .lineLimit(2)
            Spacer(minLength: 8)
            Button("RETRY") { session.retrySave() }
                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                .foregroundStyle(TimeChamber.scouterRed)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background {
            Capsule().fill(TimeChamber.void.opacity(0.92))
            Capsule().strokeBorder(TimeChamber.scouterRed.opacity(0.6), lineWidth: 1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .transition(.move(edge: .top).combined(with: .opacity))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Write fault. Your last change may not be saved. Double-tap retry to save again.")
    }

    private var paneTransition: AnyTransition {
        if reduceMotion { return .opacity }
        return movesForward ? .push(from: .trailing) : .push(from: .leading)
    }

    @ViewBuilder
    private func pane(_ workout: Workout, exercises: [WorkoutExercise],
                      position: QueuePosition) -> some View {
        if exercises.isEmpty {
            emptyPane
        } else if position.exerciseIndex >= exercises.count {
            endPane(workout)
        } else {
            let exercise = exercises[position.exerciseIndex]
            let displayedWorkingOrdinal = SupersetTraversal.workingOrdinal(
                forRawSlot: position.slotIndex, in: exercise)
            let round = displayedWorkingOrdinal.flatMap {
                SupersetTraversal.roundInfo(
                    exerciseIndex: position.exerciseIndex,
                    exercises: exercises,
                    workingOrdinal: $0,
                    targetCount: targetWorkingCount)
            }
            SetPlayerView(workoutExercise: exercise,
                          slotIndex: position.slotIndex,
                          slotCount: slotCount(for: exercise),
                          supersetRound: round?.round,
                          supersetRoundCount: round?.count,
                          isSupersetSecond: round?.isFatiguedSecond == true,
                          onLogged: { outcome in handleLogged(on: exercise, outcome: outcome) },
                          onSkip: { skipCurrentExercise() })
                .id("\(exercise.id)-\(position.slotIndex)")
        }
    }

    // MARK: Top bar (discard · elapsed mono iron · sets · FINISH — labeled, not mystery-meat)

    /// A single, high-contrast identity rail shared by scanner and overview. Keeping it
    /// in the shell guarantees both modes expose the same saved patron without forcing
    /// either dense child layout to sacrifice numeral or set-row readability.
    private func patronBar(_ workout: Workout) -> some View {
        Menu {
            ForEach(CharacterKey.allCases, id: \.self) { patron in
                let unlocked = services.progression.unlockedPatrons.contains(patron)
                Button {
                    session.setPatron(patron)
                } label: {
                    Label(patron.displayName,
                          systemImage: patron == workout.patron
                              ? "checkmark.circle.fill"
                              : (unlocked ? "circle" : "lock.fill"))
                }
                .disabled(!unlocked)
            }
        } label: {
            HStack(spacing: 10) {
                CharacterAvatarView(character: workout.patron,
                                    tier: services.progression.userFormTier,
                                    formTier: services.progression.patronFormTier(for: workout.patron),
                                    size: 34)
                Text(workout.patron.displayName)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(SettColor.bone)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                Spacer(minLength: 6)
                Text("SWITCH")
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .kerning(1)
                    .foregroundStyle(SettColor.heroCyan)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(SettColor.iron)
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(TimeChamber.void.opacity(0.7))
            .overlay(alignment: .top) {
                Rectangle().fill(SettColor.cardBorder.opacity(0.65)).frame(height: 0.5)
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(SettColor.cardBorder.opacity(0.65)).frame(height: 0.5)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Workout patron: \(workout.patron.displayName)")
        .accessibilityHint("Switches this workout's scanner and voice")
    }

    private func topBar(_ workout: Workout) -> some View {
        // Timer in a top-aligned overlay pinned to the 44pt glyph band so it stays at
        // TRUE screen center and aligned with the glyphs even though each control now
        // hangs a tiny mono identity label below it. The left has one control
        // (discard); the right has three (record · sets · FINISH).
        HStack(alignment: .top, spacing: 0) {
            // Leave the workout running and go back to the app — the timer keeps going
            // and a resume bar on the tabs (and the rest notification) bring you back.
            barControl("chevron.down", micro: "MINIMIZE", label: "Minimize — keep the workout running") {
                session.minimizeWorkout()
            }
            barControl("xmark", micro: "DISCARD", label: "Discard workout") {
                isConfirmingCancel = true
            }
            Spacer()
            recordControl(workout)
            barControl(isShowingOverview ? "dot.viewfinder" : "list.bullet",
                       micro: isShowingOverview ? "SCAN" : "SETS",
                       label: isShowingOverview ? "Show scanner" : "Show set list") {
                toggleOverview()
            }
            finishControl(workout)
        }
        .overlay(alignment: .top) {
            elapsedTimer(workout)
                .frame(height: 44)   // sit in the glyph band, not centered over the labels
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
        // Dark halo so the bar (elapsed time + controls) reads over bright realms.
        .shadow(color: .black.opacity(0.8), radius: 2)
        .shadow(color: .black.opacity(0.45), radius: 8)
    }

    /// The FINISH control — the checkmark that ends the session and fires the whole
    /// reading ceremony, one thumb-width from the ✕. Never again a bare glyph: the
    /// checkmark rides in a scouter-green disc — FILLED (etch check) once the session
    /// QUALIFIES as a scan, a ghost green ring until then — under a mono FINISH label
    /// (green, the one emphasized label in the bar). So it names itself AND doubles as a
    /// live "will this scan count?" readout. Kept to the 44pt glyph footprint so the
    /// centered elapsed timer keeps its clearance. `finishTapped` still confirms when an
    /// exercise has no sets.
    private func finishControl(_ workout: Workout) -> some View {
        let qualifies = session.activeWorkoutQualifies
        return VStack(spacing: 1) {
            Button {
                finishTapped()
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(qualifies ? SettColor.etch : TimeChamber.scouterGreen)
                    .frame(width: 30, height: 30)
                    .background {
                        Circle().fill(qualifies ? TimeChamber.scouterGreen : Color.clear)
                        Circle().strokeBorder(TimeChamber.scouterGreen.opacity(qualifies ? 0 : 0.75),
                                              lineWidth: 1.5)
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Finish workout")
            .accessibilityValue(qualifies ? "This session qualifies as a scan"
                                           : "Not enough sets to qualify as a scan yet")
            Text("FINISH")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .kerning(1)
                .foregroundStyle(qualifies ? TimeChamber.scouterGreen
                                           : TimeChamber.scouterGreen.opacity(0.7))
                .lineLimit(1)
                .accessibilityHidden(true)
        }
    }

    /// Off-the-record toggle (item 6a): turning ON confirms; OFF is silent. Labeled
    /// REC / OFF beneath the record dot so its meaning survives a one-hour session.
    private func recordControl(_ workout: Workout) -> some View {
        VStack(spacing: 1) {
            Button {
                if workout.isCasual {
                    session.setCasual(false)
                } else {
                    isConfirmingCasual = true
                }
            } label: {
                Image(systemName: workout.isCasual ? "record.circle.fill" : "record.circle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(workout.isCasual ? SettColor.bone : SettColor.ash)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(workout.isCasual ? "Off the record, on" : "Go off the record")
            barMicroLabel(workout.isCasual ? "OFF" : "REC")
        }
    }

    /// Persistent tiny pill under the top bar while the session is off the record.
    private var offTheRecordPill: some View {
        Text("OFF THE RECORD")
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .kerning(2)
            .foregroundStyle(SettColor.ash)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background {
                Capsule().strokeBorder(SettColor.cardBorder, lineWidth: 1)
            }
            .padding(.top, 8)
            .accessibilityLabel("This session is off the record")
    }

    /// A top-bar glyph control with a tiny mono identity label beneath it, so none of
    /// the session's highest-stakes controls stays unlabeled mystery-meat. The button
    /// keeps its own 44pt tap target and accessibility label; the micro-label is decorative.
    private func barControl(_ symbol: String, micro: String, label: String,
                            action: @escaping () -> Void) -> some View {
        VStack(spacing: 1) {
            Button(action: action) {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(SettColor.ash)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            barMicroLabel(micro)
        }
    }

    private func barMicroLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 8, weight: .bold, design: .monospaced))
            .kerning(1)
            .foregroundStyle(SettColor.iron)
            .lineLimit(1)
            .accessibilityHidden(true)
    }

    // MARK: Elapsed timer (wall-clock derived — survives backgrounding)

    private func elapsedTimer(_ workout: Workout) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(elapsedText(from: workout.startedAt, at: context.date))
                .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(SettColor.ash)
        }
        .accessibilityLabel("Elapsed time")
    }

    private func elapsedText(from start: Date, at date: Date) -> String {
        let total = max(0, Int(date.timeIntervalSince(start)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
            : String(format: "%d:%02d", minutes, seconds)
    }

    // MARK: END pane (past the final set — elapsed, sets logged, END READING)

    private func endPane(_ workout: Workout) -> some View {
        let setsLogged = workout.orderedExercises.reduce(0) { $0 + $1.orderedSets.count }
        return VStack(spacing: 0) {
            Spacer()
            VStack(spacing: 16) {
                Text("READING SEALED")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .kerning(3)
                    .foregroundStyle(SettColor.iron)
                    .accessibilityHidden(true)
                Text("READY")
                    .font(.system(size: endNumeralSize, weight: .heavy, design: .monospaced))
                    .foregroundStyle(SettColor.bone)
                Text(setsLogged == 1 ? "1 SET LOGGED" : "\(setsLogged) SETS LOGGED")
                    .font(.system(.caption, design: .monospaced))
                    .kerning(2)
                    .foregroundStyle(SettColor.ash)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            PlayerSlab(title: "END READING", flashesCyan: false) {
                finishTapped()
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
    }

    // MARK: Empty pane (quick start with no exercises yet)

    private var emptyPane: some View {
        VStack(spacing: 0) {
            Spacer()
            VStack(spacing: 8) {
                SettSigil(size: 28, color: SettColor.ash)
                Text("The Scanner is waiting.")
                    .font(.footnote.monospaced())
                    .foregroundStyle(SettColor.ash)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            PlayerSlab(title: "ADD EXERCISE", flashesCyan: false) {
                toggleOverview()
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
    }

    // MARK: Queue model (derived — slots recompute from the models on every read)

    private func slotCount(for exercise: WorkoutExercise) -> Int {
        max(session.plannedSetCount(for: exercise), exercise.orderedSets.count + 1)
    }

    /// Working sets logged (warm-ups excluded). `plannedSetCount` is working-only, so
    /// plan-completion must compare against THIS, not the raw count — otherwise a warm-up
    /// "fills" a planned slot and the queue skips a real working set.
    private func workingLogged(_ exercise: WorkoutExercise) -> Int {
        exercise.orderedSets.filter { !$0.isWarmup }.count
    }

    private func nextOpenSlot(of exercise: WorkoutExercise) -> Int {
        min(exercise.orderedSets.count, slotCount(for: exercise) - 1)
    }

    private func targetWorkingCount(for exercise: WorkoutExercise) -> Int {
        if skippedExerciseIDs.contains(exercise.id) { return workingLogged(exercise) }
        let planned = session.plannedSetCount(for: exercise)
        return planned > 0 ? max(planned, workingLogged(exercise))
                           : max(1, workingLogged(exercise) + 1)
    }

    /// Scanner ⇄ list. Leaving the list reconciles the cursor FIRST, so the scanner's
    /// first revealed frame already points at the next open slot.
    private func toggleOverview() {
        if isShowingOverview { reconcileCursor() }
        Haptics.selection()
        withAnimation(.easeInOut(duration: 0.22)) { isShowingOverview.toggle() }
    }

    /// After logging/editing in the overview pane, the shell cursor can point at a slot
    /// that is now filled — advance it to the current exercise's next open slot so the
    /// scouter doesn't reopen a committed set. (The overview logs via the store directly,
    /// so it can't advance the cursor the way SetPlayerView's onLogged does.)
    private func reconcileCursor() {
        guard let workout = session.activeWorkout else { return }
        let exercises = workout.orderedExercises
        cursor = firstPendingPosition(in: exercises) ?? endPosition(exercises)
    }

    private func endPosition(_ exercises: [WorkoutExercise]) -> QueuePosition {
        QueuePosition(exerciseIndex: exercises.count, slotIndex: 0)
    }

    private func clamped(_ position: QueuePosition,
                         in exercises: [WorkoutExercise]) -> QueuePosition {
        guard position.exerciseIndex >= 0 else {
            return QueuePosition(exerciseIndex: 0, slotIndex: 0)
        }
        guard position.exerciseIndex < exercises.count else {
            return endPosition(exercises)
        }
        let exercise = exercises[position.exerciseIndex]
        let slot = min(max(position.slotIndex, 0), slotCount(for: exercise) - 1)
        return QueuePosition(exerciseIndex: position.exerciseIndex, slotIndex: slot)
    }

    private func queueLength(_ exercises: [WorkoutExercise]) -> Int {
        queuePositions(exercises).count
    }

    private func flatIndex(of position: QueuePosition,
                           in exercises: [WorkoutExercise]) -> Int {
        guard position.exerciseIndex < exercises.count else { return queueLength(exercises) }
        return queuePositions(exercises).firstIndex(of: position) ?? queueLength(exercises)
    }

    private func position(atFlatIndex index: Int,
                          in exercises: [WorkoutExercise]) -> QueuePosition {
        let positions = queuePositions(exercises)
        return positions.indices.contains(index) ? positions[index] : endPosition(exercises)
    }

    private func queuePositions(_ exercises: [WorkoutExercise]) -> [QueuePosition] {
        SupersetTraversal.positions(exercises: exercises, slotCount: slotCount)
    }

    private func plannedSteps(_ exercises: [WorkoutExercise]) -> [SupersetTraversal.Step] {
        SupersetTraversal.steps(exercises: exercises, targetCount: targetWorkingCount)
    }

    private func firstPendingPosition(in exercises: [WorkoutExercise]) -> QueuePosition? {
        for step in plannedSteps(exercises) {
            let exercise = exercises[step.exerciseIndex]
            if workingLogged(exercise) <= step.workingOrdinal {
                return QueuePosition(exerciseIndex: step.exerciseIndex,
                                     slotIndex: nextOpenSlot(of: exercise))
            }
        }
        return nil
    }

    /// Start on the first exercise with fewer logged sets than planned (resumed
    /// mid-routine), else the first exercise's next open slot.
    private func initializeCursorIfNeeded(_ exercises: [WorkoutExercise]) {
        guard !hasInitializedCursor else { return }
        hasInitializedCursor = true
        if let pending = firstPendingPosition(in: exercises) {
            cursor = pending
        } else if let first = exercises.first {
            cursor = QueuePosition(exerciseIndex: 0, slotIndex: nextOpenSlot(of: first))
        }
    }

    /// Advance through the derived WORKING-set queue. A paired block's steps are
    /// A1/B1, A2/B2…; unequal tails naturally continue as ordinary single steps.
    private func advanceTarget(from position: QueuePosition,
                               in exercises: [WorkoutExercise],
                               outcome: LogOutcome? = nil) -> QueuePosition {
        guard position.exerciseIndex < exercises.count else { return position }
        let exercise = exercises[position.exerciseIndex]
        // Warm-ups do not consume a round; stay on this movement's next raw slot.
        if outcome == .warmup {
            return QueuePosition(exerciseIndex: position.exerciseIndex,
                                 slotIndex: nextOpenSlot(of: exercise))
        }
        let completedOrdinal = max(0, workingLogged(exercise) - 1)
        if let step = SupersetTraversal.nextPendingStep(
            afterExerciseIndex: position.exerciseIndex,
            completedOrdinal: completedOrdinal,
            exercises: exercises,
            targetCount: targetWorkingCount,
            workingLogged: workingLogged) {
            return QueuePosition(exerciseIndex: step.exerciseIndex,
                                 slotIndex: nextOpenSlot(of: exercises[step.exerciseIndex]))
        }
        return endPosition(exercises)
    }

    private func advanceCursor() {
        guard let workout = session.activeWorkout else { return }
        let exercises = workout.orderedExercises
        move(to: advanceTarget(from: clamped(cursor, in: exercises), in: exercises,
                               outcome: session.lastReadback?.outcome),
             forward: true)
    }

    /// Skip the rest of this exercise's planned slots (machine taken, out of gas):
    /// jump straight to the NEXT exercise's first open slot, or END READING when
    /// this was the last. Nothing is logged or removed — the plan just yields.
    private func skipCurrentExercise() {
        guard let workout = session.activeWorkout else { return }
        let exercises = workout.orderedExercises
        let pos = clamped(cursor, in: exercises)
        guard pos.exerciseIndex < exercises.count else { return }
        skippedExerciseIDs.insert(exercises[pos.exerciseIndex].id)
        let target = firstPendingPosition(in: exercises) ?? endPosition(exercises)
        Haptics.selection()
        move(to: target, forward: true)
    }

    private func move(to target: QueuePosition, forward: Bool) {
        movesForward = forward
        withAnimation(.easeInOut(duration: 0.28)) {
            cursor = target
        }
    }

    // MARK: Log → REST / advance

    /// The LOG slab committed a set. `logSet` already auto-started the rest timer.
    /// If this exercise rests, the REST overlay takes the screen and carries the
    /// readback at its top (held ~0.45 s after a beat/crit log so the gold numeral
    /// flash reads). When rest is zero, the readback shows as a 1.2 s in-place
    /// overlay on the SET state before the cursor advances (item 4).
    private func handleLogged(on exercise: WorkoutExercise, outcome: LogOutcome) {
        // Light the chamber with this reading's aura; fire the full-screen
        // transformation on a win. The tier eases back to base after a beat.
        let tier = outcome.auraTier
        ambientTier = tier
        if tier.isTransformation { transformationToken += 1 }
        // A personal best fires its own gold shockwave ON TOP of the normal burst.
        if outcome.isCrit { prShockToken += 1 }
        ambientDecayTask?.cancel()
        ambientDecayTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 1.2)) { ambientTier = .base }
        }

        // Superset A→B: cancel the store's eager rest and run the one-second handoff.
        // Every other set in the linked block keeps the pair rest, including unequal
        // tails and the final round before the next exercise.
        if let workout = session.activeWorkout {
            let exercises = workout.orderedExercises
            let pos = clamped(cursor, in: exercises)
            let target = advanceTarget(from: pos, in: exercises, outcome: outcome)
            let completedOrdinal = max(0, workingLogged(exercise) - 1)
            if outcome != .warmup,
               SupersetTraversal.isDirectHandoff(from: pos.exerciseIndex,
                                                  to: target.exerciseIndex,
                                                  completedOrdinal: completedOrdinal,
                                                  exercises: exercises,
                                                  targetWorkingLogged: workingLogged) {
                session.skipRest()
                showSupersetHandoff(to: target, exercises: exercises)
                return
            }
            let isSupersetMember = SupersetTraversal.groupIndices(
                containing: pos.exerciseIndex, exercises: exercises).count > 1
            if !isSupersetMember && target.exerciseIndex != pos.exerciseIndex {
                session.skipRest()   // cancel the auto-started rest
                exerciseSummary = buildExerciseSummary(finished: exercise, target: target,
                                                       exercises: exercises, tier: tier)
                return
            }
            // `logSet` arms rest before the queue target is known. Retarget the
            // pending notification + Live Activity to the actual next movement.
            let nextUp = exercises.indices.contains(target.exerciseIndex)
                ? exercises[target.exerciseIndex].exerciseNameSnapshot
                : nil
            session.retargetRest(nextUp: nextUp)
        }

        let restSeconds = exercise.restSeconds ?? services.settings.defaultRestSeconds
        if restSeconds <= 0 {
            // No REST overlay: clear the zero-length timer logSet started, then run
            // the in-place readback before advancing.
            session.skipRest()
            isShowingInPlaceReadback = true
            inPlaceReadbackTask?.cancel()
            inPlaceReadbackTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1200))
                guard !Task.isCancelled else { return }
                isShowingInPlaceReadback = false
                advanceCursor()
            }
        } else if outcome.isGold {
            // Beat/crit: hold the REST overlay so the SET-state gather→release burst
            // + overload flash complete on the scouter before REST takes over.
            isHoldingRestOverlay = true
            restOverlayHoldTask?.cancel()
            restOverlayHoldTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(650))
                guard !Task.isCancelled else { return }
                isHoldingRestOverlay = false
            }
        }
    }

    private func showSupersetHandoff(to target: QueuePosition,
                                     exercises: [WorkoutExercise]) {
        guard exercises.indices.contains(target.exerciseIndex) else {
            move(to: target, forward: true)
            return
        }
        let next = exercises[target.exerciseIndex]
        let workingSlot = workingLogged(next)
        let ghost = session.ghostValues(for: next, slot: workingSlot)
        let round = SupersetTraversal.roundInfo(exerciseIndex: target.exerciseIndex,
                                                exercises: exercises,
                                                workingOrdinal: workingSlot,
                                                targetCount: targetWorkingCount)
        let data = SupersetHandoffData(
            exerciseName: next.exerciseNameSnapshot,
            weightGrams: ghost.weightGrams,
            reps: ghost.reps,
            round: round?.round ?? workingSlot + 1,
            roundCount: round?.count ?? targetWorkingCount(for: next))
        supersetHandoffTask?.cancel()
        supersetHandoff = data
        supersetHandoffTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, supersetHandoff?.id == data.id else { return }
            supersetHandoff = nil
            // Overview stays usable during the handoff. It may log/delete/reorder the
            // captured target, so resolve the next pending step from live models at
            // fire time instead of restoring a stale exercise index/slot.
            guard let workout = session.activeWorkout else { return }
            let liveExercises = workout.orderedExercises
            let liveTarget = firstPendingPosition(in: liveExercises)
                ?? endPosition(liveExercises)
            move(to: liveTarget, forward: true)
        }
    }

    /// Per-set recap of the exercise just finished — power reading + last-week
    /// comparison per set — with a context-tuned motivational line.
    private func buildExerciseSummary(finished: WorkoutExercise, target: QueuePosition,
                                      exercises: [WorkoutExercise], tier: AuraTier) -> ExerciseSummaryData {
        let phase = session.activeWorkout?.phase ?? .maintaining
        let ordered = finished.orderedSets
        let working = ordered.filter { !$0.isWarmup }
        let refs = session.comparisonSets(for: finished)
        // Effective load per set (bodyweight adds the lifter's bodyweight) — each set
        // uses its OWN workout's equipment + bodyweight.
        let curBW = session.activeWorkout?.bodyweightGrams
        func eff(_ s: SetEntry) -> Int {
            LoadMath.effectiveWeightGrams(addedGrams: s.weightGrams,
                equipment: s.workoutExercise?.equipment ?? finished.equipment,
                bodyweightGrams: s.workoutExercise?.workout?.bodyweightGrams ?? curBW)
        }
        let refTopE1RM = refs.map { ProgressEngine.e1RMGrams(weightGrams: eff($0), reps: $0.reps) }.max() ?? 0
        var rows: [ExerciseSummaryData.SetRow] = []
        var topPower = 0
        var bestDelta: Int?
        var bestDeltaInBand = false   // in-band status of the best-delta set (headline)
        var hasReference = false
        for (index, set) in working.enumerated() {
            let e1RM = ProgressEngine.e1RMGrams(weightGrams: eff(set), reps: set.reps)
            let power = Int(Units.pounds(fromGrams: e1RM).rounded())
            topPower = max(topPower, power)
            var delta: Int?
            var inBand = true
            if index < refs.count {
                hasReference = true
                let refE1RM = ProgressEngine.e1RMGrams(weightGrams: eff(refs[index]), reps: refs[index].reps)
                delta = Int(Units.pounds(fromGrams: e1RM - refE1RM).rounded())
                // In-band = not a genuine drop for this phase (so a cut dip isn't red).
                let preview = SetReadback(weightDeltaGrams: nil, repsDelta: nil, isBaseline: false,
                                          e1RMGrams: e1RM, referenceE1RMGrams: refE1RM,
                                          e1RMDeltaGrams: e1RM - refE1RM, isPersonalBest: false)
                inBand = LogOutcome.classify(readback: preview, phase: phase,
                                             isWarmup: false, isCasual: false) != .dropped
                // Record the winning set's in-band status alongside bestDelta so the
                // headline speaks "held" vs "loss" in agreement with the per-set rows.
                if bestDelta == nil || delta! > bestDelta! {
                    bestDelta = delta
                    bestDeltaInBand = inBand
                }
            }
            rows.append(.init(number: index + 1, weightGrams: set.weightGrams,
                              reps: set.reps, power: power, delta: delta, inBand: inBand))
        }
        let retentionPct: Int? = {
            guard phase == .cutting, refTopE1RM > 0 else { return nil }
            let refTopLb = max(1, Int(Units.pounds(fromGrams: refTopE1RM).rounded()))
            return Int((Double(topPower) / Double(refTopLb) * 100).rounded())
        }()
        // Fold the session's own id into the seed so the same exercise doesn't resolve
        // to the identical line every session — deterministic within a session (no
        // .random, recompute-safe) but walks the pool session to session.
        let quote = MotivationQuotes.line(for: session.motivationContext(),
                                          patron: activeWorkoutPatron,
                                          seed: finished.orderIndex &+ finished.exerciseID.stableSeed
                                              &+ (session.activeWorkout?.id.stableSeed ?? 0))
        let isFinal = target.exerciseIndex >= exercises.count
        let nextLabel = isFinal ? "" : exercises[target.exerciseIndex].exerciseNameSnapshot
        return ExerciseSummaryData(
            exerciseName: finished.exerciseNameSnapshot,
            equipment: finished.equipment,
            muscle: finished.muscle,
            rows: rows,
            warmupCount: ordered.count - working.count,
            topPower: topPower,
            bestDelta: bestDelta,
            bestDeltaInBand: bestDeltaInBand,
            hasReference: hasReference,
            phase: phase,
            retentionPct: retentionPct,
            quote: quote,
            nextLabel: nextLabel,
            isFinal: isFinal,
            tier: tier
        )
    }

    // MARK: NEXT preview (REST overlay caption)

    private func nextPreviewLabel(_ exercises: [WorkoutExercise],
                                  from position: QueuePosition) -> String {
        let target = advanceTarget(from: position, in: exercises,
                                   outcome: session.lastReadback?.outcome)
        guard target.exerciseIndex < exercises.count else { return "NEXT · END READING" }
        let exercise = exercises[target.exerciseIndex]
        let setLabel = "SET \(target.slotIndex + 1)/\(slotCount(for: exercise))"
        if target.exerciseIndex == position.exerciseIndex {
            let ghost = session.ghostValues(for: exercise, slot: target.slotIndex)
            let weight = WeightFormat.compactWithUnit(grams: ghost.weightGrams,
                                                      unit: services.settings.unit)
            return "NEXT · \(weight) × \(ghost.reps) · \(setLabel)"
        }
        return "NEXT · \(exercise.exerciseNameSnapshot.uppercased()) · \(setLabel)"
    }

    // MARK: Swipe (horizontal moves between sets/exercises; SET state doesn't scroll)

    private func swipeGesture(_ exercises: [WorkoutExercise]) -> some Gesture {
        DragGesture(minimumDistance: 25)
            .onEnded { value in
                // Also block paging while the zero-rest in-place readback is on screen,
                // so a swipe->move() can't race the pending 1.2 s auto-advance Task and
                // jump the cursor twice.
                guard session.restEndsAt == nil, exerciseSummary == nil, supersetHandoff == nil,
                      !isShowingInPlaceReadback else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > 60, abs(dx) > abs(dy) * 1.4 else { return }
                swipe(dx < 0 ? 1 : -1, in: exercises)
            }
    }

    private func swipe(_ delta: Int, in exercises: [WorkoutExercise]) {
        guard !exercises.isEmpty else { return }
        let length = queueLength(exercises) // END pane sits at index == length
        let current = flatIndex(of: clamped(cursor, in: exercises), in: exercises)
        let target = min(max(current + delta, 0), length)
        guard target != current else { return }
        Haptics.selection()
        move(to: position(atFlatIndex: target, in: exercises), forward: delta > 0)
    }

    // MARK: Finish (✓ works from anywhere; confirms when an exercise has no sets)

    private func finishTapped() {
        guard let workout = session.activeWorkout else { return }
        let hasEmptyExercise = workout.orderedExercises.contains { $0.orderedSets.isEmpty }
        if hasEmptyExercise {
            Haptics.error()
            isConfirmingFinish = true
        } else {
            session.finishWorkout()
        }
    }
}

// MARK: - Queue cursor

/// A position in the derived session queue: (exercise index, set slot index).
/// `exerciseIndex == orderedExercises.count` is the END pane.
struct QueuePosition: Equatable, Hashable {
    var exerciseIndex: Int
    var slotIndex: Int
}

/// Pure derivation of the player order. Keeping this independent from view state makes
/// equal/unequal rounds and deletion fallback directly testable.
enum SupersetTraversal {
    struct Step: Equatable {
        let exerciseIndex: Int
        let workingOrdinal: Int
    }

    struct RoundInfo: Equatable {
        let round: Int
        let count: Int
        let memberIndex: Int
        /// True only when movement B follows movement A in THIS round. A longer B
        /// tail is ordinary work, not pre-fatigued superset work.
        let isFatiguedSecond: Bool
    }

    static func positions(exercises: [WorkoutExercise],
                          slotCount: (WorkoutExercise) -> Int) -> [QueuePosition] {
        var result: [QueuePosition] = []
        var start = 0
        while start < exercises.count {
            let block = groupIndices(startingAt: start, exercises: exercises)
            if block.count > 1 {
                let counts = block.map { max(0, slotCount(exercises[$0])) }
                for round in 0..<(counts.max() ?? 0) {
                    for (offset, exerciseIndex) in block.enumerated() where round < counts[offset] {
                        result.append(QueuePosition(exerciseIndex: exerciseIndex, slotIndex: round))
                    }
                }
            } else {
                let count = max(0, slotCount(exercises[start]))
                result.append(contentsOf: (0..<count).map {
                    QueuePosition(exerciseIndex: start, slotIndex: $0)
                })
            }
            start = (block.last ?? start) + 1
        }
        return result
    }

    static func steps(exercises: [WorkoutExercise],
                      targetCount: (WorkoutExercise) -> Int) -> [Step] {
        var result: [Step] = []
        var start = 0
        while start < exercises.count {
            let block = groupIndices(startingAt: start, exercises: exercises)
            if block.count > 1 {
                let counts = block.map { max(0, targetCount(exercises[$0])) }
                for round in 0..<(counts.max() ?? 0) {
                    for (offset, exerciseIndex) in block.enumerated() where round < counts[offset] {
                        result.append(Step(exerciseIndex: exerciseIndex, workingOrdinal: round))
                    }
                }
            } else {
                let count = max(0, targetCount(exercises[start]))
                result.append(contentsOf: (0..<count).map {
                    Step(exerciseIndex: start, workingOrdinal: $0)
                })
            }
            start = (block.last ?? start) + 1
        }
        return result
    }

    static func groupIndices(containing index: Int,
                             exercises: [WorkoutExercise]) -> [Int] {
        guard exercises.indices.contains(index),
              let group = exercises[index].supersetGroupRaw, !group.isEmpty else { return [index] }
        var lower = index
        var upper = index
        while lower > 0 && exercises[lower - 1].supersetGroupRaw == group { lower -= 1 }
        while upper + 1 < exercises.count && exercises[upper + 1].supersetGroupRaw == group { upper += 1 }
        let indices = Array(lower...upper)
        return indices.count > 1 ? indices : [index]
    }

    static func roundInfo(exerciseIndex: Int, exercises: [WorkoutExercise],
                          workingOrdinal: Int,
                          targetCount: ((WorkoutExercise) -> Int)? = nil) -> RoundInfo? {
        let block = groupIndices(containing: exerciseIndex, exercises: exercises)
        guard block.count > 1,
              let member = block.firstIndex(of: exerciseIndex) else { return nil }
        let counts = block.map { index in
            let exercise = exercises[index]
            let logged = exercise.orderedSets.filter { !$0.isWarmup }.count
            return max(targetCount?(exercise) ?? exercise.targetSets, logged, 1)
        }
        let count = counts.max() ?? 1
        return RoundInfo(round: min(max(workingOrdinal + 1, 1), count),
                         count: count,
                         memberIndex: member,
                         isFatiguedSecond: member == 1 && workingOrdinal < counts[0])
    }

    /// Maps the Set Player's RAW slot cursor onto a working-set ordinal. A committed
    /// slot counts only preceding working sets; an open slot counts all working sets.
    /// Warm-up slots have no superset round header.
    static func workingOrdinal(forRawSlot rawSlot: Int,
                               in exercise: WorkoutExercise) -> Int? {
        guard rawSlot >= 0 else { return nil }
        let sets = exercise.orderedSets
        if sets.indices.contains(rawSlot), sets[rawSlot].isWarmup { return nil }
        return sets.prefix(min(rawSlot, sets.count)).filter { !$0.isWarmup }.count
    }

    /// First still-open planned step after a completed working set. This is shared by
    /// scanner advancement and overview logging so system rest UI names the same next
    /// movement even when a pair is completed out of order.
    static func nextPendingStep(
        afterExerciseIndex exerciseIndex: Int,
        completedOrdinal: Int,
        exercises: [WorkoutExercise],
        targetCount: (WorkoutExercise) -> Int,
        workingLogged: (WorkoutExercise) -> Int
    ) -> Step? {
        let planned = steps(exercises: exercises, targetCount: targetCount)
        guard let completedIndex = planned.firstIndex(where: {
            $0.exerciseIndex == exerciseIndex && $0.workingOrdinal == completedOrdinal
        }) else {
            return planned.first { step in
                workingLogged(exercises[step.exerciseIndex]) <= step.workingOrdinal
            }
        }
        return planned.suffix(from: completedIndex + 1).first { step in
            workingLogged(exercises[step.exerciseIndex]) <= step.workingOrdinal
        }
    }

    static func isDirectHandoff(from source: Int, to target: Int,
                                completedOrdinal: Int,
                                exercises: [WorkoutExercise],
                                targetWorkingLogged: (WorkoutExercise) -> Int) -> Bool {
        let block = groupIndices(containing: source, exercises: exercises)
        guard block.count > 1,
              let sourceMember = block.firstIndex(of: source),
              sourceMember + 1 < block.count,
              block[sourceMember + 1] == target else { return false }
        return targetWorkingLogged(exercises[target]) == completedOrdinal
    }

    private static func groupIndices(startingAt start: Int,
                                     exercises: [WorkoutExercise]) -> [Int] {
        guard exercises.indices.contains(start),
              let group = exercises[start].supersetGroupRaw, !group.isEmpty else { return [start] }
        var end = start
        while end + 1 < exercises.count && exercises[end + 1].supersetGroupRaw == group { end += 1 }
        return end > start ? Array(start...end) : [start]
    }
}

private struct SupersetHandoffData: Identifiable, Equatable {
    let id = UUID()
    let exerciseName: String
    let weightGrams: Int
    let reps: Int
    let round: Int
    let roundCount: Int
}

private struct SupersetHandoffView: View {
    let data: SupersetHandoffData
    let unit: WeightUnit

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "link")
                Text("SUPERSET  ▸")
            }
            .font(.system(size: 12, weight: .heavy, design: .monospaced))
            .kerning(2)
            .foregroundStyle(SettColor.heroCyan)
            Text(data.exerciseName.uppercased())
                .font(.system(.title2, design: .monospaced).weight(.heavy))
                .kerning(1.5)
                .foregroundStyle(SettColor.bone)
                .multilineTextAlignment(.center)
            Text("\(WeightFormat.compactWithUnit(grams: data.weightGrams, unit: unit)) × \(data.reps)")
                .font(.system(.title3, design: .monospaced).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(SettColor.ash)
            Text("ROUND \(data.round) / \(data.roundCount)")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .kerning(2)
                .foregroundStyle(SettColor.iron)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.36))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Superset, next \(data.exerciseName), round \(data.round) of \(data.roundCount), \(WeightFormat.compactWithUnit(grams: data.weightGrams, unit: unit)) by \(data.reps)")
    }
}
