import SwiftUI
import SwiftData
import Charts
import SettCore

/// Tab 3 — all numbers. The W/M/Y period control is the single source of truth;
/// every card animates data changes with `.snappy`. Set samples are extracted
/// once by the progression reconciliation and reused across tabs/period switches.
struct ProgressTabView: View {
    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext
    @Environment(\.settTabIsActive) private var tabIsActive

    @Query private var goals: [Goal]
    @Query private var insights: [AIInsight]
    @Query private var sleepDays: [SleepDay]
    @Query private var exercises: [Exercise]
    @Query private var bodyweightEntries: [BodyweightEntry]
    /// Active routines back the week-view volume projection (planned sets still to
    /// come); `Scheduling.plannedRemainingSetsByMuscle` filters archived rows.
    @Query private var routines: [Routine]

    init() {
        let goalFilter = #Predicate<Goal> { $0.deletedAt == nil && $0.isActive }
        _goals = Query(filter: goalFilter, sort: [SortDescriptor(\Goal.createdAt, order: .reverse)])

        let routineFilter = #Predicate<Routine> { $0.deletedAt == nil }
        _routines = Query(filter: routineFilter, sort: [SortDescriptor(\Routine.orderIndex)])

        let insightFilter = #Predicate<AIInsight> { $0.deletedAt == nil }
        _insights = Query(filter: insightFilter, sort: [SortDescriptor(\AIInsight.createdAt, order: .reverse)])

        let exerciseFilter = #Predicate<Exercise> { $0.deletedAt == nil }
        _exercises = Query(filter: exerciseFilter)

        let bodyweightFilter = #Predicate<BodyweightEntry> { $0.deletedAt == nil }
        _bodyweightEntries = Query(filter: bodyweightFilter,
                                   sort: [SortDescriptor(\BodyweightEntry.loggedAt)])
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var period: Period = .week
    /// Which graph the switcher is showing. `.power` leads (the headline number);
    /// reload() drops it to the first backed section when the ledger is too thin.
    @State private var section: ProgressSection = .power
    @State private var setSamples: [SetSample] = []
    @State private var workoutSamples: [WorkoutSample] = []
    @State private var exerciseNames: [UUID: String] = [:]
    /// Cold load stays instant; only re-appearances animate the refreshed numbers in.
    @State private var hasLoadedOnce = false
    @State private var isVisible = false
    @State private var loadedSnapshotRevision: UInt64 = 0

    /// Buckets and streaks use ISO weeks (Monday start), matching the engines.
    private static let isoCalendar: Calendar = {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        return calendar
    }()

    private var unit: WeightUnit { services.settings.unit }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    sectionChips
                    // The W/M/Y control belongs only to the bucketed cards — showing it
                    // above Power/PRs/Weight/Goals/Insights would just be a dead knob.
                    if showsPeriodPicker {
                        periodPicker
                    }
                    // One graph at a time; swapping sections crossfades on `.snappy`.
                    sectionContent
                        .id(section)
                        .transition(.opacity)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .animation(.snappy, value: period)
            }
            .dungeonBackground()
            .navigationTitle("Progress")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                isVisible = tabIsActive
                if tabIsActive { reload() }
            }
            .onDisappear { isVisible = false }
            .onChange(of: tabIsActive) { _, active in
                isVisible = active
                if active { reload() }
            }
            .onChange(of: services.progression.snapshotRevision) { _, revision in
                guard isVisible, tabIsActive,
                      revision != loadedSnapshotRevision else { return }
                reload()
            }
            #if DEBUG
            // QA: jump straight to a section / period (e.g. the volume card at month).
            .onAppear {
                let env = ProcessInfo.processInfo.environment
                switch env["SETT_DEBUG_PROGRESS"] {
                case "volume": section = .volume
                case "frequency": section = .frequency
                case "power": section = .power
                case "strength": section = .strength
                case "body": section = .body
                case "goals": section = .goals
                default: break
                }
                switch env["SETT_DEBUG_PERIOD"] {
                case "month": period = .month
                case "year": period = .year
                case "week": period = .week
                default: break
                }
            }
            #endif
        }
    }

    // MARK: Section switcher (chip bar + the one visible graph)
    //
    // Availability rule (the cleaner of the two the brief offered): the seven
    // workout-derived chips are hidden wholesale until the old 2-workout gate clears,
    // and `section` snaps to the first backed graph in reload(). weight/goals/insights
    // ride their own data, so a chip is always present — the locked panel only surfaces
    // in the (unreachable-in-practice) case where nothing at all is backed.

    /// Graphs the ledger can currently back, in declaration = left-to-right order.
    private var availableSections: [ProgressSection] {
        ProgressSection.allCases.filter(isAvailable)
    }

    private func isAvailable(_ section: ProgressSection) -> Bool {
        switch section {
        // Body rides its own tracks — a month of weigh-ins with no workouts still counts.
        case .body:  return !bodyweightEntries.isEmpty || workoutSamples.count >= 2
        case .goals: return true
        // power/strength/volume all read finished workouts.
        default:     return workoutSamples.count >= 2
        }
    }

    /// The Volume group (net + volume + muscle split) and the Sessions chart both
    /// bucket by `period`, so the W/M/Y control is their per-week-vs-per-month toggle.
    private var showsPeriodPicker: Bool { section == .volume || section == .frequency }

    /// Planned hard sets still coming this ISO week, per muscle — the week-view
    /// projection ghost on the volume-landmarks card. Empty on month/year (those
    /// lenses show period totals against scaled bands, where a this-week plan
    /// projection has no meaning) and in rotation mode (no fixed weekday map yet).
    private var projectedRemaining: [Muscle: Int] {
        guard period == .week else { return [:] }
        return Scheduling.plannedRemainingSetsByMuscle(
            routines, settings: services.settings, asOf: .now, calendar: Self.isoCalendar)
    }

    /// Horizontal because there are ~10 sections — the `ChamberSegments` capsule
    /// grammar, made scrollable, with the active chip pulling itself into view.
    private var sectionChips: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(availableSections, id: \.self) { item in
                        sectionChip(item).id(item)
                    }
                }
                .padding(.vertical, 2) // breathing room so the capsules aren't clipped
            }
            // Trailing fade so the last chip dissolves at the edge instead of a hard
            // mid-word cut — the app-wide signal (SettTheme) that more chips scroll past.
            .chipEdgeFade()
            .onChange(of: section) { _, selected in
                withAnimation(.snappy) { proxy.scrollTo(selected, anchor: .center) }
            }
        }
    }

    private func sectionChip(_ item: ProgressSection) -> some View {
        let isSelected = section == item
        return Button {
            Haptics.light()
            withAnimation(.snappy) { section = item }
        } label: {
            Text(item.title.uppercased())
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
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    /// The single visible graph. If the stored pick isn't backed yet (the default
    /// `.power` on a fresh ledger, before reload() snaps it), fall to the first
    /// available so the card never contradicts the chips; nil = locked panel.
    @ViewBuilder
    private var sectionContent: some View {
        if let shown = isAvailable(section) ? section : availableSections.first {
            graph(for: shown)
        } else {
            chartsLockedCard
        }
    }

    /// Each grouped section stacks the cards it gathered, with the exact arguments
    /// the old flat list fed them. The `.id`/`.transition` on sectionContent collapses
    /// a section into one child, so every multi-card group needs its own VStack.
    @ViewBuilder
    private func graph(for kind: ProgressSection) -> some View {
        switch kind {
        case .power:
            VStack(alignment: .leading, spacing: 16) {
                PowerHistoryCard(history: services.progression.powerLevelHistory,
                                 peakPL: services.progression.snapshot?.allTimePeakPL ?? 0)
                WeeklyPowerCard(weeks: services.progression.powerLevelWeeklyChanges())
                PLBreakdownView()
            }
        case .strength:
            VStack(alignment: .leading, spacing: 16) {
                E1RMTrendsCard(samples: setSamples, exerciseNames: exerciseNames, unit: unit)
                PRFeedCard(samples: setSamples, exerciseNames: exerciseNames, unit: unit)
            }
        case .volume:
            VStack(alignment: .leading, spacing: 16) {
                NetSummaryCard(samples: setSamples, period: period,
                               unit: unit, calendar: Self.isoCalendar,
                               phase: services.settings.phase)
                // The prescriptive lens leads the descriptive ones: "is this
                // enough?" before "how much was it?". Period-aware — week shows raw
                // weekly counts, month/year the per-active-week average against the
                // weekly bands — and on the week view it ghosts the plan's remaining
                // sets past each logged bar.
                VolumeLandmarksCard(samples: setSamples, period: period,
                                    calendar: Self.isoCalendar,
                                    projectedRemaining: projectedRemaining)
                VolumeChartCard(samples: setSamples, period: period,
                                unit: unit, calendar: Self.isoCalendar)
                MuscleBalanceCard(samples: setSamples, period: period,
                                  calendar: Self.isoCalendar)
            }
        case .frequency:
            // Off-week/-month spotter: raw session count per bucket. The W/M/Y control
            // switches per-week vs per-month framing (showsPeriodPicker below).
            WorkoutFrequencyCard(workouts: workoutSamples, period: period,
                                 calendar: Self.isoCalendar)
        case .body:
            VStack(alignment: .leading, spacing: 16) {
                if !bodyweightEntries.isEmpty {
                    BodyweightCard(entries: bodyweightEntries, unit: unit)
                }
                if workoutSamples.count >= 2 {
                    SleepImpactCard(setSamples: setSamples, workoutSamples: workoutSamples,
                                    sleepDays: sleepDays, unit: unit, calendar: Self.isoCalendar)
                }
            }
        case .goals:
            VStack(alignment: .leading, spacing: 16) {
                GoalsSection(goals: goals, setSamples: setSamples,
                             workoutSamples: workoutSamples,
                             unit: unit, calendar: Self.isoCalendar)
                InsightsCard(insights: insights)
            }
        }
    }

    // MARK: Period control (single source of truth for every period-driven card)

    /// The shared themed segments (this picker was the donor for `ChamberSegments`).
    private var periodPicker: some View {
        ChamberSegments(selection: $period,
                        options: Period.allCases.map { ($0, $0.rawValue) })
    }

    // MARK: Empty state — "Charts unlock after 2 workouts"

    private static let placeholderBars: [Double] = [3, 5, 4, 7, 6, 9, 8, 10]

    private var chartsLockedCard: some View {
        ZStack {
            // Faint ghost bars sit behind the empty state so the locked card still reads
            // as a chart-to-be rather than a dead panel.
            Chart {
                ForEach(Array(Self.placeholderBars.enumerated()), id: \.offset) { item in
                    BarMark(x: .value("Period", item.offset),
                            y: .value("Volume", item.element))
                        .foregroundStyle(SettColor.iron.opacity(0.6))
                        .cornerRadius(3)
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .opacity(0.4)
            .frame(height: 120)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            EmptyChamber(title: "Scouters offline",
                         message: "Log two sessions and the charts come online.",
                         compact: true) {
                ChamberCTAButton("Start a workout") { services.session.quickStart() }
            }
        }
        .frame(maxWidth: .infinity)
        .settCard()
    }

    // MARK: Data (one reconciled snapshot, reused across period switches)

    private func reload() {
        if hasLoadedOnce && !reduceMotion {
            withAnimation(.snappy) { applySamples() }
        } else {
            applySamples()
        }
        hasLoadedOnce = true
    }

    private func applySamples() {
        // Progress can be the first tab shown (deep link / debug), but the normal
        // launch path already reconciled. Reuse that exact input snapshot instead of
        // making three more complete passes through Workout relationships.
        services.progression.recomputeIfNeeded(context: modelContext)
        let resolvedSets: [SetSample]
        let resolvedWorkouts: [WorkoutSample]
        if let snapshot = services.progression.snapshot {
            resolvedSets = snapshot.setSamples
            resolvedWorkouts = snapshot.workoutSamples
        } else {
            // A malformed/missing progression config must not take ordinary workout
            // charts down with it. This is an error-path fallback, not the hot path.
            let history = SampleExtractor.historySamples(context: modelContext)
            resolvedSets = history.sets
            resolvedWorkouts = history.workouts
        }
        setSamples = resolvedSets
        workoutSamples = resolvedWorkouts
        loadedSnapshotRevision = services.progression.snapshotRevision

        // The live catalog covers the common case. Only histories containing an
        // exercise no longer in that catalog pay for the denormalized-history fetch.
        var names = Dictionary(exercises.map { ($0.id, $0.name) },
                               uniquingKeysWith: { _, newest in newest })
        let missingIDs = Set(resolvedSets.map(\.exerciseID)).subtracting(names.keys)
        if !missingIDs.isEmpty {
            let workoutExercises = (try? modelContext.fetch(
                FetchDescriptor<WorkoutExercise>()
            )) ?? []
            for workoutExercise in workoutExercises
            where workoutExercise.deletedAt == nil
                && missingIDs.contains(workoutExercise.exerciseID) {
                names[workoutExercise.exerciseID] = workoutExercise.exerciseNameSnapshot
            }
        }
        exerciseNames = names

        // Keep the switcher on a graph the data can back: a fresh user defaults to
        // .power, but with <2 workouts the workout-derived chips are hidden, so drop
        // to the first section that actually has data (weight/goals).
        if !isAvailable(section) {
            section = availableSections.first ?? .goals
        }
    }
}

/// The switchable sections on the Progress tab. Grouped so no screen is a lone
/// thin card: Strength gathers e1RM + PRs, Volume gathers net + volume + muscle
/// split, Body gathers weight + sleep, Goals gathers goals + insights. Power is
/// the flagship (trajectory + weekly change + contributors). Sessions is the
/// per-week/-month workout-count bar chart (off-week/-month spotter). Declaration
/// order = chip order; `title` is the short chip label (mono-uppercased in the chip).
private enum ProgressSection: CaseIterable, Hashable {
    case power, strength, volume, frequency, body, goals

    var title: String {
        switch self {
        // "Curve" not "Power": the tab bar already owns a Power tab, and a second
        // "Power" one tap away read as a dupe. This chip is the PL trajectory/curve.
        case .power:     return "Curve"
        case .strength:  return "Strength"
        case .volume:    return "Volume"
        case .frequency: return "Sessions"
        case .body:      return "Body"
        case .goals:     return "Goals"
        }
    }
}
