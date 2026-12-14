import SwiftUI
import SwiftData
import UIKit
import SettCore

private struct SettTabIsActiveKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// `TabView` keeps inactive tabs mounted. Long-lived visual effects use this
    /// signal to stop their clocks when their tab is not actually visible.
    var settTabIsActive: Bool {
        get { self[SettTabIsActiveKey.self] }
        set { self[SettTabIsActiveKey.self] = newValue }
    }
}

struct RootView: View {
    @Environment(WorkoutSessionStore.self) private var session
    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query private var characterStates: [SaiyanState]
    @State private var selectedTab: Tab = .home

    enum Tab: Hashable {
        case home, train, progress, power
    }

    var body: some View {
        @Bindable var session = session
        TabView(selection: $selectedTab) {
            HomeTabView()
                .environment(\.settTabIsActive, selectedTab == .home)
                .tabItem { tabLabel("Home", tab: .home, asset: "Tab_home", systemFallback: "house.fill") }
                .tag(Tab.home)
            TrainTabView()
                .environment(\.settTabIsActive, selectedTab == .train)
                .tabItem { tabLabel("Train", tab: .train, asset: "Tab_train", systemFallback: "dumbbell.fill") }
                .tag(Tab.train)
            ProgressTabView()
                .environment(\.settTabIsActive, selectedTab == .progress)
                .tabItem { tabLabel("Progress", tab: .progress, asset: "Tab_progress", systemFallback: "chart.line.uptrend.xyaxis") }
                .tag(Tab.progress)
            PowerTabView()
                .environment(\.settTabIsActive, selectedTab == .power)
                .tabItem { tabLabel("Power", tab: .power, asset: "Tab_power", systemFallback: "bolt.fill") }
                .tag(Tab.power)
        }
        .fullScreenCover(isPresented: $session.isPresentingWorkout) {
            // The post-workout summary is presented from INSIDE the cover (not here), so
            // finishing slides the ritual up over the session instead of dismissing to
            // Home first and flashing it behind the sheet.
            ActiveWorkoutView(startsInOverview: services.settings.startsInList)
        }
        // A "workout in progress" bar floats above the tab bar whenever the session is
        // minimized — a live rest/elapsed readout, tap to reopen. The session + rest
        // timer keep running underneath; the rest notification still fires if the app
        // is backgrounded, so nothing is lost by stepping away.
        .overlay(alignment: .bottom) {
            if session.activeWorkout != nil && !session.isPresentingWorkout {
                ResumeWorkoutBar { session.isPresentingWorkout = true }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 54)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: session.isPresentingWorkout)
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, services.healthSleep.isConnected else { return }
            Task { @MainActor in
                await services.healthSleep.syncIfConnected()
                services.progression.recompute(context: modelContext)
            }
        }
        .onAppear {
            #if DEBUG
            switch ProcessInfo.processInfo.environment["SETT_DEBUG_TAB"] {
            case "train": selectedTab = .train
            case "progress": selectedTab = .progress
            case "power": selectedTab = .power
            default: break
            }
            // "1" → demo workout + overview sheet; "player" → demo workout, scouter only;
            // "finish" → start the demo, finish it (real summary over the cover), then
            // auto-dismiss the summary — verifies the whole end-of-workout → Home cycle.
            if let flag = ProcessInfo.processInfo.environment["SETT_DEBUG_OVERVIEW"], !flag.isEmpty {
                session.debugStartOverviewDemo()
                if flag == "finish" {
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(800))
                        session.finishWorkout()   // summary presents and STAYS (tap Done to dismiss)
                    }
                } else if flag == "minimize" {
                    // Start the demo, then minimize → the resume bar shows over the tabs.
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(600))
                        session.minimizeWorkout()
                    }
                }
            }
            // Force the routine scheduling mode for screenshots (weekday shows day chips).
            if let s = ProcessInfo.processInfo.environment["SETT_DEBUG_SCHEDULE"] {
                services.settings.scheduleMode = (s == "rotation") ? .rotation : .weekday
            }
            // Preview the animation surfaces that need engine state: the persistent
            // level-up banner (anim #2) and the Power-tab odometer roll (anim #1).
            // Recompute first (SettApp's launch recompute is async and may not have
            // landed yet), then rock the acknowledged baselines back so the current
            // state reads as freshly crossed / freshly gained.
            let env = ProcessInfo.processInfo.environment
            if env["SETT_DEBUG_ASCEND"] == "1" || env["SETT_DEBUG_ROLL"] == "1" {
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    services.progression.recompute(context: modelContext)
                    if env["SETT_DEBUG_ROLL"] == "1" { services.progression.debugRewindLastViewedPowerLevel() }
                    if env["SETT_DEBUG_ASCEND"] == "1" { services.progression.debugForcePendingAscension() }
                }
            }
            #endif
        }
        #if DEBUG
        .overlay { debugOverlays }
        #endif
        // Keep the patron identity outside every presentation modifier so exercise
        // and muscle art stays in sync in tabs, sheets, the active workout, and QA
        // surfaces—not just the immediate TabView descendants.
        .environment(\.activeSettCharacter, activeIconCharacter)
    }

    private func tabLabel(_ title: LocalizedStringKey, tab: Tab,
                          asset: String, systemFallback: String) -> some View {
        // Keep an SF-symbol fallback so a malformed or missing catalog entry can
        // never leave a blank tab-bar slot.
        let variant = "\(asset)_\(selectedTab == tab ? "fill" : "outline")"
        return Label {
            Text(title)
        } icon: {
            if let icon = Self.tabIcon(variant) {
                icon
            } else {
                Image(systemName: systemFallback)
            }
        }
    }

    /// UITabBar sizes a custom icon by the image's OWN point size (pixels ÷ scale), and a
    /// SwiftUI `.frame` on a `.tabItem` icon is ignored — so the commissioned Tab_* PNGs
    /// (120px, scale-agnostic → 120pt) render enormous. Downsample the UIImage to a
    /// tab-bar point size at the native screen scale, kept as a template so the bar tints
    /// it (cyan selected / gray otherwise). Missing asset → nil, caller uses the SF glyph.
    private static func tabIcon(_ name: String) -> Image? {
        tabIconCache[name]
    }

    /// Build each commissioned tab glyph once. `tabLabel` participates in every
    /// `TabView` body update, so rasterizing here on every update caused avoidable
    /// main-thread work while timers and workout state were changing.
    @MainActor private static let tabIconCache: [String: Image] = {
        let names = ["Tab_home", "Tab_train", "Tab_progress", "Tab_power"]
            .flatMap { ["\($0)_fill", "\($0)_outline"] }
        let side: CGFloat = 26
        return Dictionary(uniqueKeysWithValues: names.compactMap { name in
            guard let source = UIImage(named: name) else { return nil }
            let scaled = UIGraphicsImageRenderer(size: CGSize(width: side, height: side),
                                                 format: .preferred())
                .image { _ in source.draw(in: CGRect(x: 0, y: 0, width: side, height: side)) }
                .withRenderingMode(.alwaysTemplate)
            return (name, Image(uiImage: scaled))
        })
    }()

    private var activeIconCharacter: CharacterKey {
        // Mirror PowerTabView.activeCharacter's unlock guard: if the persisted
        // selection is a patron who has RE-LOCKED (their earning badge was revoked
        // when its evidence was edited/deleted), fall back to Vego. Without this, the
        // app-wide art identity (which feeds every exercise/muscle icon) could strand
        // a sealed patron, disagreeing with the Power hero which already guards.
        let state = characterStates.first { $0.id == SaiyanState.singletonID }
            ?? characterStates.sorted {
                if $0.updatedAt != $1.updatedAt { return $0.updatedAt > $1.updatedAt }
                return $0.id.uuidString < $1.id.uuidString
            }.first
        let stored = state?.characterKey ?? .vego
        return services.progression.unlockedPatrons.contains(stored) ? stored : .vego
    }

    #if DEBUG
    private static let debugGlyphs = ProcessInfo.processInfo.environment["SETT_DEBUG_GLYPHS"] ?? ""
    private static let debugIconLab = ProcessInfo.processInfo.environment["SETT_DEBUG_ICONLAB"] ?? ""
    private static let debugScannerSkin = ProcessInfo.processInfo.environment["SETT_DEBUG_SCANNERSKIN"] ?? ""
    private static let debugSurface = ProcessInfo.processInfo.environment["SETT_DEBUG_SURFACE"] ?? ""

    @ViewBuilder
    private var debugOverlays: some View {
        if !Self.debugGlyphs.isEmpty { ExerciseGlyphContactSheet() }
        if !Self.debugIconLab.isEmpty { IconLabSheet() }
        if !Self.debugScannerSkin.isEmpty { ScannerSkinLab() }
        if !Self.debugSurface.isEmpty { DebugSurfaceHost(surface: Self.debugSurface) }
    }
    #endif
}

// MARK: - Resume-workout bar (the "mini player" over the tabs)

/// The floating bar shown above the tab bar while a workout is minimized. Reads the
/// live session so its readout ticks even though the full-screen cover is gone: a
/// rest countdown when resting (a brief "REST UP" when it lands), otherwise the
/// elapsed clock. Tapping reopens the workout.
private struct ResumeWorkoutBar: View {
    @Environment(WorkoutSessionStore.self) private var session
    let onResume: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            onResume()
        } label: {
            HStack(spacing: 11) {
                PulseDot()
                VStack(alignment: .leading, spacing: 1) {
                    Text("WORKOUT IN PROGRESS")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .kerning(1.2)
                        .foregroundStyle(SettColor.heroCyan)
                    Text(session.activeWorkout?.title ?? "Session")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(SettColor.bone)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                timeReadout
                Image(systemName: "chevron.up")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(SettColor.ash)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(SettColor.card, in: Capsule())
            .overlay(Capsule().strokeBorder(SettColor.heroCyan.opacity(0.45), lineWidth: 1))
            .shadow(color: .black.opacity(0.55), radius: 12, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Workout in progress: \(session.activeWorkout?.title ?? "session"). Tap to return.")
    }

    @ViewBuilder private var timeReadout: some View {
        if let ends = session.restEndsAt {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let remaining = ends.timeIntervalSince(context.date)
                if remaining > 0 {
                    Text("REST \(Int(remaining.rounded()))s")
                        .font(.system(size: 13, weight: .heavy, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(SettColor.heroCyan)
                } else if remaining > -90 {
                    // A ~90s "rest's up — come back" window, then quietly revert to the clock.
                    Text("REST UP")
                        .font(.system(size: 12, weight: .heavy, design: .monospaced))
                        .kerning(0.5)
                        .foregroundStyle(SettColor.positive)
                } else {
                    elapsedText(context.date)
                }
            }
        } else if session.activeWorkout != nil {
            TimelineView(.periodic(from: .now, by: 1)) { context in elapsedText(context.date) }
        }
    }

    @ViewBuilder private func elapsedText(_ now: Date) -> some View {
        if let start = session.activeWorkout?.startedAt {
            Text(Self.elapsed(from: start, to: now))
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(SettColor.ash)
        }
    }

    private static func elapsed(from start: Date, to now: Date) -> String {
        let s = max(0, Int(now.timeIntervalSince(start)))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }
}

/// A slow-breathing cyan dot — the "live" tell on the resume bar.
private struct PulseDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var on = false
    var body: some View {
        Circle()
            .fill(SettColor.heroCyan)
            .frame(width: 8, height: 8)
            .shadow(color: SettColor.heroCyan, radius: on ? 5 : 2)
            .opacity(on ? 1 : 0.5)
            .onAppear {
                guard !reduceMotion else { on = true; return }
                withAnimation(.easeOut(duration: 0.55)) { on = true }
            }
    }
}

#if DEBUG
/// Screenshot harness for sheet/push surfaces the simulator can't be clicked into
/// (SETT_DEBUG_SURFACE=forge|history|detail). Renders the surface full-screen over
/// the tabs — same env-hook pattern as the glyph sheets.
struct DebugSurfaceHost: View {
    let surface: String

    @Environment(AppServices.self) private var services
    @Query private var finished: [Workout]
    @Query private var allExercises: [Exercise]
    @Query private var allInsights: [AIInsight]
    @Query private var allRoutines: [Routine]

    @State private var debugSummaryUp = true

    init(surface: String) {
        self.surface = surface
        let finishedFilter = #Predicate<Workout> { $0.endedAt != nil && $0.deletedAt == nil }
        _finished = Query(filter: finishedFilter,
                          sort: [SortDescriptor(\Workout.startedAt, order: .reverse)])
    }

    private var debugSummaryData: WorkoutSummaryData {
        switch surface {
        case "summaryascension": .debugMockAscension
        case "summaryrewards": .debugMockRewards
        default: .debugMock
        }
    }

    var body: some View {
        switch surface {
        case "forge":
            CreateExerciseSheet(initialName: "")
        case "history":
            NavigationStack { HistoryListView() }
        case "detail":
            if let workout = finished.first {
                NavigationStack { WorkoutDetailView(workout: workout) }
            }
        case "settings":
            SettingsView()
        case "howpower":
            HowPowerWorksView()
        case "characters", "lineup":
            NavigationStack { CharacterLineupView() }
        case "badgecase", "trophycase":
            NavigationStack { BadgeCaseView() }
        case "progressbars":
            BadgeProgressBarsLab()
        case "summary", "summaryascension", "summaryrewards":
            // Present via a cover (not raw) so the summary's Done → dismiss() actually
            // dismisses it here too, and tapping Done is testable off a real workout.
            Color.clear.fullScreenCover(isPresented: $debugSummaryUp) {
                WorkoutSummaryView(summary: debugSummaryData)
            }
        case "onboarding":
            // The harness renders this as a raw overlay (no presentation), so
            // dismiss() is a no-op there — honor "Begin training" by dropping the
            // overlay once the flow marks itself complete.
            if !services.settings.hasOnboarded {
                OnboardingView()
            }
        case "bodyweight":
            Color.clear.sheet(isPresented: .constant(true)) {
                BodyweightLogSheet(latest: nil)
            }
        case "picker":
            RoutineExercisePickerSheet { _ in }
        case "routinepicker":
            RoutineExercisePickerSheet { _ in }
        case "exercisedetail":
            if let ex = mostLoggedExercise() {
                NavigationStack { ExerciseDetailView(exercise: ex) }
            }
        case "insightdetail":
            if let digest = allInsights.first(where: { $0.kind == .weeklyDigest }) ?? allInsights.first {
                NavigationStack { InsightDetailView(insight: digest) }
            }
        case "goalprtarget":
            GoalEditorSheet(initialKind: .prTarget)
        case "goalvolume":
            GoalEditorSheet(initialKind: .volumeTarget)
        case "goalfrequency":
            GoalEditorSheet(initialKind: .frequency)
        case "gympicker":
            GymPickerSheet(currentID: nil) { _ in }
        case "routineeditor":
            if let routine = allRoutines.first(where: { $0.deletedAt == nil }) {
                NavigationStack { RoutineEditorView(routine: routine) }
            }
        case "streak":
            StreakSheet(
                state: StreakEngine.streakState(
                    workoutDates: finished.map(\.startedAt),
                    weeklyTarget: 3,
                    calendar: SevenSlotBurstRow.isoCalendar,
                    asOf: .now),
                mode: .rotation,
                scheduledDays: [])
        default:
            EmptyView()
        }
    }

    /// The exercise with the most logged sets across finished workouts — the one whose
    /// detail charts have the richest history to eyeball.
    private func mostLoggedExercise() -> Exercise? {
        var counts: [UUID: Int] = [:]
        for workout in finished {
            for we in workout.orderedExercises { counts[we.exerciseID, default: 0] += we.orderedSets.count }
        }
        guard let topID = counts.max(by: { $0.value < $1.value })?.key else { return allExercises.first }
        return allExercises.first { $0.id == topID }
    }
}

extension WorkoutSummaryData {
    /// A qualifying scan with a real PL climb — drives the SETT_DEBUG_SURFACE=summary
    /// harness so the power-level roll + receipt can be screenshotted/recorded.
    static var debugMock: WorkoutSummaryData {
        WorkoutSummaryData(
            id: UUID(), title: "Push Day", durationSeconds: 3_180,
            powerLevelBefore: 7_000, powerLevelAfter: 7_049,
            tierBefore: 6, tierAfter: 6,
            netReps: 12, netVolumeGrams: 555_600, netIsNew: false,
            newBadgeKeys: [], xpEarned: [:],
            commentary: "Solid push. Flat bench held its ceiling; incline crept up two.",
            commentarySource: .onDevice,
            strengthScoreBefore: 980, strengthScoreAfter: 999,
            weeklyVolumeLbBefore: 30_000, weeklyVolumeLbAfter: 31_725,
            consistencyBefore: 1.25, consistencyAfter: 1.30,
            didQualify: true, surgeActive: true, phase: .bulking)
    }

    /// Crosses a Form threshold (ASCENDANT → RADIANT) with a tier bump, so the summary
    /// runs the full CEILING BROKEN ceremony: screen-wide crack + FORM ASCENDED.
    static var debugMockAscension: WorkoutSummaryData {
        WorkoutSummaryData(
            id: UUID(), title: "Leg Day", durationSeconds: 4_020,
            powerLevelBefore: 8_930, powerLevelAfter: 9_090,
            tierBefore: 2, tierAfter: 3,
            netReps: 24, netVolumeGrams: 1_200_000, netIsNew: false,
            newBadgeKeys: [], xpEarned: [:],
            commentary: "The ceiling gave. New form.",
            commentarySource: .onDevice,
            strengthScoreBefore: 940, strengthScoreAfter: 999,
            weeklyVolumeLbBefore: 28_000, weeklyVolumeLbAfter: 31_000,
            consistencyBefore: 1.30, consistencyAfter: 1.30,
            didQualify: true, surgeActive: false, phase: .bulking)
    }

    /// A big-reward scan: a ceiling-class badge (crack), a goal crossing the line
    /// (GOAL COMPLETE + gold burst), and premiere medallions.
    static var debugMockRewards: WorkoutSummaryData {
        WorkoutSummaryData(
            id: UUID(), title: "Pull Day", durationSeconds: 3_600,
            powerLevelBefore: 9_100, powerLevelAfter: 9_260,
            tierBefore: 3, tierAfter: 3,
            netReps: 18, netVolumeGrams: 800_000, netIsNew: false,
            // Both keys must exist in the live 10-badge config or the medallion
            // label falls back to the raw key (walking_legend was pruned).
            newBadgeKeys: ["new_ceiling", "limit_break"], xpEarned: [:],
            commentary: "Records fell. Vexeth felt that one.",
            commentarySource: .onDevice,
            strengthScoreBefore: 970, strengthScoreAfter: 999,
            weeklyVolumeLbBefore: 29_000, weeklyVolumeLbAfter: 31_400,
            consistencyBefore: 1.25, consistencyAfter: 1.30,
            didQualify: true, surgeActive: true,
            completedGoalTitles: ["Deadlift — 405 lb 1RM"], phase: .bulking)
    }
}
#endif
