import SwiftUI
import SwiftData
import SettCore

private struct HistoryWorkoutMetrics: Sendable {
    var volume = 0
    var sets = 0
    var reps = 0
    var topE1RM = 0
}

private struct HistoryAnalysis: Sendable {
    var metrics: [UUID: HistoryWorkoutMetrics] = [:]
    var prWorkoutIDs: Set<UUID> = []
    var netByWorkout: [UUID: NetSummary] = [:]
}

/// One chronological, indexed pass replaces one `workoutNet` full-history scan per
/// row. It also derives row metrics and PR markers from the same Sendable samples, so
/// All Scans publishes one analysis snapshot after the main actor extracts data once.
private func analyzeHistory(samples: [SetSample], eligibleWorkoutIDs: Set<UUID>) -> HistoryAnalysis {
    struct ExerciseTotals {
        var reps = 0
        var volume = 0
        var bestE1RM = 0
    }
    struct SessionTotals {
        var startedAt = Date.distantFuture
        var byExercise: [UUID: ExerciseTotals] = [:]
    }

    var result = HistoryAnalysis()
    var sessions: [UUID: SessionTotals] = [:]

    for sample in samples where !sample.isWarmup {
        var metrics = result.metrics[sample.workoutID] ?? HistoryWorkoutMetrics()
        let e1RM = ProgressEngine.e1RMGrams(weightGrams: sample.weightGrams,
                                            reps: sample.reps)
        metrics.volume += sample.weightGrams * sample.reps
        metrics.sets += 1
        metrics.reps += sample.reps
        metrics.topE1RM = max(metrics.topE1RM, e1RM)
        result.metrics[sample.workoutID] = metrics

        guard !sample.isCasual else { continue }
        var session = sessions[sample.workoutID] ?? SessionTotals()
        session.startedAt = min(session.startedAt, sample.completedAt)
        var exercise = session.byExercise[sample.exerciseID] ?? ExerciseTotals()
        exercise.reps += sample.reps
        exercise.volume += sample.weightGrams * sample.reps
        exercise.bestE1RM = max(exercise.bestE1RM, e1RM)
        session.byExercise[sample.exerciseID] = exercise
        sessions[sample.workoutID] = session
    }

    var priorByExercise: [UUID: ExerciseTotals] = [:]
    for workoutID in eligibleWorkoutIDs {
        result.netByWorkout[workoutID] = NetSummary(reps: 0, volumeGrams: 0,
                                                    isNew: false)
    }
    for (workoutID, session) in sessions.sorted(by: {
        if $0.value.startedAt != $1.value.startedAt {
            return $0.value.startedAt < $1.value.startedAt
        }
        return $0.key.uuidString < $1.key.uuidString
    }) {
        var netReps = 0
        var netVolume = 0
        var allNew = !session.byExercise.isEmpty
        for (exerciseID, current) in session.byExercise {
            netReps += current.reps
            netVolume += current.volume
            if let prior = priorByExercise[exerciseID] {
                allNew = false
                netReps -= prior.reps
                netVolume -= prior.volume
                if current.bestE1RM > prior.bestE1RM {
                    result.prWorkoutIDs.insert(workoutID)
                }
                priorByExercise[exerciseID] = ExerciseTotals(
                    reps: current.reps,
                    volume: current.volume,
                    bestE1RM: max(prior.bestE1RM, current.bestE1RM))
            } else {
                priorByExercise[exerciseID] = current
            }
        }
        result.netByWorkout[workoutID] = NetSummary(
            reps: netReps, volumeGrams: netVolume, isNew: allNew)
    }
    return result
}

/// "All Workouts" — the month-grouped history log (design-ux §2).
/// Rows: title, date, duration, half-star rating, net chip vs previous
/// same-exercise sessions, badge count. Sort by date/rating/duration; swipe to
/// soft-delete.
struct HistoryListView: View {
    @Environment(AppServices.self) private var services

    @Query private var workouts: [Workout]
    @Query private var badgeAwards: [BadgeAward]

    init() {
        let workoutFilter = #Predicate<Workout> { $0.endedAt != nil && $0.deletedAt == nil }
        _workouts = Query(filter: workoutFilter, sort: [SortDescriptor(\Workout.startedAt, order: .reverse)])

        let badgeAwardFilter = #Predicate<BadgeAward> { $0.deletedAt == nil }
        _badgeAwards = Query(filter: badgeAwardFilter)
    }

    private enum HistorySort: String, CaseIterable, Identifiable {
        case date = "Date"
        case volume = "Volume"
        case power = "Power"
        case sets = "Sets"
        case reps = "Reps"
        case duration = "Duration"
        case rating = "Rating"
        var id: String { rawValue }
    }

    /// Quick filters that don't need a value; gyms are added dynamically.
    private enum QuickFilter: Hashable {
        case all, rated, prs, casual
        case gym(String)
    }

    @State private var sort: HistorySort = .date
    @State private var ascending = false
    @State private var filter: QuickFilter = .all
    @State private var searchText = ""

    /// Immutable scalar values for List rendering. Rendering directly from 79+
    /// observed SwiftData models made SwiftUI repeatedly tear down and rebuild every
    /// row's observation graph during a navigation push. The query remains the source
    /// of truth, but the visible list reads this one-shot value snapshot.
    private struct HistoryRow: Identifiable, Sendable {
        let id: UUID
        let title: String
        let startedAt: Date
        let durationSeconds: Int
        let ratingHalfStars: Int?
        let isCasual: Bool
        let phase: TrainingPhase
        let gymName: String?
    }

    /// Scalar-only task identities. A count-based identity misses edits that keep the
    /// number of rows unchanged (rating/title/date changes and award reassignment),
    /// while hashing relationships here would put SwiftData faults back on the render
    /// path. These stamps contain only stored scalar fields relevant to this screen.
    private struct WorkoutRefreshStamp: Hashable {
        let id: UUID
        let title: String
        let startedAt: Date
        let endedAt: Date?
        let pausedSeconds: Int
        let ratingHalfStars: Int?
        let isCasual: Bool
        let phaseRaw: String?
        let gymName: String?
        let bodyweightGrams: Int?
        let updatedAt: Date
    }

    private struct BadgeRefreshStamp: Hashable {
        let id: UUID
        let workoutID: UUID?
        let updatedAt: Date
    }

    @State private var rowSnapshots: [HistoryRow] = []
    /// Extracted once per appearance/delete; workoutNet is pure over these.
    /// Per-workout volume/sets/reps/top-e1RM, traversed ONCE (refreshMetrics) rather than
    /// re-summed over every workout's orderedExercises → orderedSets on each render — that
    /// per-frame relationship walk (via the tonnage total + metric sorts) pinned a CPU core
    /// when a navigation push kept this list re-rendering. Finished workouts are immutable.
    @State private var analysis = HistoryAnalysis()

    /// Workouts that set an all-time e1RM record on at least one exercise — the gold
    /// crown signal. Same effective-load e1RM the engine/exercise-detail crown uses,
    /// derived from `samples` (see refreshPRWorkouts). Precomputed ONCE per refresh —
    /// never re-walked in `body` — so a record can lead the net chips without a
    /// per-render scan pinning the CPU (the metrics-cache tenet above).
    /// Per-workout net-vs-previous, precomputed ONCE per refresh. Computing
    /// `ProgressEngine.workoutNet` inline in `row(_:)` walked the ENTIRE sample
    /// history per row per render — during a detail push SwiftUI re-evaluates the
    /// list repeatedly, and ~90 rows × thousands of samples × repeated passes
    /// pinned the main thread at 100% (the "All Workouts freezes" bug, round two —
    /// same trap e3103ea's metrics cache closed for volume/sets/reps).
    /// The tapped row — drives the item-based push (see row(_:) for why).
    @State private var selectedWorkout: Workout?
    /// Per-workout badge tally, precomputed ONCE per refresh. `badgeCounts` used to be
    /// a computed property that rebuilt the WHOLE dictionary from `badgeAwards` on
    /// every access — and `row(_:)` reads it per row, so scrolling (which re-realizes
    /// rows) re-walked every badge award per row: the same per-render O(history) trap
    /// the metrics/net caches above close. Now the row does a plain dictionary lookup.
    @State private var badgeCountByWorkout: [UUID: Int] = [:]
    /// Each workout's first-exercise icon inputs, snapshotted ONCE per refresh so a row
    /// never faults + filters + sorts `orderedExercises` on every scroll pass just to
    /// read `.first` (finished workouts are immutable, so one snapshot holds).
    private struct RowIcon { var name: String; var equipment: Equipment; var muscle: Muscle }
    @State private var rowIcons: [UUID: RowIcon] = [:]

    var body: some View {
        let displayed = displayedWorkouts
        return List {
            if sort == .date {
                ForEach(monthGroups(for: displayed), id: \.key) { group in
                    Section {
                        ForEach(group.workouts) { workout in
                            row(workout)
                        }
                    } header: {
                        HStack {
                            Eyebrow(monthTitle(group.key).uppercased())
                            Spacer()
                            Text("\(group.workouts.count) WORKOUT\(group.workouts.count == 1 ? "" : "S")")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .kerning(1)
                                .monospacedDigit()
                                .foregroundStyle(SettColor.ash)
                        }
                    }
                }
            } else {
                Section {
                    ForEach(displayed) { workout in
                        row(workout)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        // The Menu's Picker/Toggle mutate the bindings directly — animate the
        // resulting reshuffle at the List, matching the chips' withAnimation.
        .animation(.snappy, value: sort)
        .animation(.snappy, value: ascending)
        .dungeonBackground()
        .safeAreaInset(edge: .top, spacing: 0) { filterBar(displayed) }
        .overlay {
            if workouts.isEmpty {
                EmptyChamber(title: "No workouts yet",
                             message: "Your history writes itself.")
            } else if rowSnapshots.isEmpty {
                ProgressView("Loading scans…")
                    .tint(SettColor.heroCyan)
                    .foregroundStyle(SettColor.ash)
            } else if displayed.isEmpty && !searchText.isEmpty {
                EmptyChamber(title: "No match",
                             message: "No workout named \u{201C}\(searchText)\u{201D}.")
            } else if displayed.isEmpty {
                EmptyChamber(title: "No workouts match",
                             message: "No sessions fit this filter.",
                             actionLabel: "Show all") { select(.all) }
            }
        }
        .searchable(text: $searchText, prompt: "Search workouts")
        // Item-based push — created lazily on tap, exactly once (see row(_:)).
        .navigationDestination(item: $selectedWorkout) { workout in
            WorkoutDetailView(workout: workout)
        }
        .navigationTitle("All Workouts")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { sortMenu }
        .task(id: workoutRefreshStamps) {
            // Publish lightweight rows first. The full comparison pass is deliberately
            // delayed until after the push animation.
            await Task.yield()
            guard !Task.isCancelled else { return }
            refreshRowSnapshots()
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            await refreshSamples()
        }
        .task(id: badgeRefreshStamps) {
            // Badge changes do not need to restart the history-wide net calculation.
            // Rebuild their scalar tally independently and publish it once.
            await Task.yield()
            guard !Task.isCancelled else { return }
            refreshBadgeCounts()
        }
    }

    // MARK: Sorting & grouping

    private var displayedWorkouts: [HistoryRow] {
        var result = rowSnapshots
        if !searchText.isEmpty {
            result = result.filter { $0.title.localizedStandardContains(searchText) }
        }
        switch filter {
        case .all: break
        case .rated: result = result.filter { ($0.ratingHalfStars ?? 0) > 0 }
        case .prs: result = result.filter { analysis.prWorkoutIDs.contains($0.id) }
        case .casual: result = result.filter(\.isCasual)
        case .gym(let name): result = result.filter { $0.gymName == name }
        }
        // A metric to rank by; date uses startedAt directly.
        let ranked: [HistoryRow]
        switch sort {
        case .date:     ranked = result.sorted { $0.startedAt > $1.startedAt }
        case .rating:   ranked = result.sorted { ($0.ratingHalfStars ?? -1) > ($1.ratingHalfStars ?? -1) }
        case .duration: ranked = result.sorted { $0.durationSeconds > $1.durationSeconds }
        case .volume:   ranked = result.sorted { workoutVolumeGrams($0) > workoutVolumeGrams($1) }
        case .power:    ranked = result.sorted { workoutTopE1RM($0) > workoutTopE1RM($1) }
        case .sets:     ranked = result.sorted { workoutSetCount($0) > workoutSetCount($1) }
        case .reps:     ranked = result.sorted { workoutRepCount($0) > workoutRepCount($1) }
        }
        return ascending ? ranked.reversed() : ranked
    }

    /// Distinct gyms present in history — one filter chip each.
    private var presentGyms: [String] {
        Array(Set(rowSnapshots.compactMap(\.gymName))).sorted()
    }

    // MARK: Per-workout metrics — read from the `metrics` cache (never the DB, per render)

    private func workoutVolumeGrams(_ w: HistoryRow) -> Int { analysis.metrics[w.id]?.volume ?? 0 }
    private func workoutSetCount(_ w: HistoryRow) -> Int { analysis.metrics[w.id]?.sets ?? 0 }
    private func workoutRepCount(_ w: HistoryRow) -> Int { analysis.metrics[w.id]?.reps ?? 0 }
    private func workoutTopE1RM(_ w: HistoryRow) -> Int { analysis.metrics[w.id]?.topE1RM ?? 0 }

    private func monthGroups(for displayed: [HistoryRow]) -> [(key: Date, workouts: [HistoryRow])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: displayed) { workout in
            calendar.dateInterval(of: .month, for: workout.startedAt)?.start ?? workout.startedAt
        }
        let orderedKeys = grouped.keys.sorted { lhs, rhs in
            ascending ? lhs < rhs : lhs > rhs
        }
        return orderedKeys.map { (key: $0, workouts: grouped[$0] ?? []) }
    }

    private func monthTitle(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide).year())
    }

    private var sortMenu: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Picker("Sort by", selection: $sort) {
                    ForEach(HistorySort.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                Divider()
                Toggle("Ascending", isOn: $ascending)
            } label: {
                Image(systemName: "arrow.up.arrow.down")
            }
            .accessibilityLabel("Sort")
        }
    }

    // MARK: Filter bar (quick chips + a live count/tonnage readout)

    private func filterBar(_ displayed: [HistoryRow]) -> some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip("ALL", active: filter == .all) { select(.all) }
                    FilterChip("RATED", active: filter == .rated) { select(.rated) }
                    FilterChip("PRS", active: filter == .prs) { select(.prs) }
                    FilterChip("CASUAL", active: filter == .casual) { select(.casual) }
                    ForEach(presentGyms, id: \.self) { gym in
                        FilterChip(gym, active: filter == .gym(gym)) { select(.gym(gym)) }
                    }
                }
                .padding(.horizontal, 16)
            }
            HStack(spacing: 6) {
                Text("\(displayed.count) SHOWN")
                    .contentTransition(.numericText())
                Text("·").foregroundStyle(SettColor.iron)
                Text("\(tonnageText(for: displayed)) \(services.settings.unit.symbol.uppercased()) TOTAL")
                    .contentTransition(.numericText())
            }
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .kerning(1)
            .foregroundStyle(SettColor.ash)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 8)
        .background {
            Rectangle().fill(TimeChamber.void.opacity(0.6)).ignoresSafeArea(edges: .top)
            Rectangle().fill(SettColor.cardBorder.opacity(0.5)).frame(height: 1)
                .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }

    /// One path for every chip tap: animate the reshuffle, then click.
    private func select(_ newFilter: QuickFilter) {
        withAnimation(.snappy) { filter = newFilter }
        Haptics.selection()
    }

    private func tonnageText(for displayed: [HistoryRow]) -> String {
        let grams = displayed.reduce(0) { $0 + workoutVolumeGrams($1) }
        return WeightFormat.compactTonnage(grams: grams, unit: services.settings.unit)
    }

    // MARK: Rows

    /// Each workout is its own HUD slab on the clear chamber (RoutineListView's
    /// hosting pattern) instead of a stock grouped-list cell.
    private func row(_ workout: HistoryRow) -> some View {
        // A Button + item-based navigationDestination, NOT an eager NavigationLink
        // destination closure: `NavigationLink { WorkoutDetailView(...) }` rebuilt
        // the destination (fresh @Query and all) on every List invalidation — and
        // during the push transition the rebuild restarted the push, which
        // invalidated the List again: an infinite update loop that froze All
        // Workouts at 100% CPU whenever it was itself pushed from a Home stack.
        // (A value-based link was tried first, but a type destination declared on
        // an already-pushed view fails to register silently.) The item binding
        // creates the detail exactly once, when the row is actually tapped.
        Button {
            selectedWorkout = workouts.first { $0.id == workout.id }
        } label: {
            HStack(spacing: 12) {
                if let icon = rowIcons[workout.id] {
                    // Cache hit — no `orderedExercises` fault/filter/sort on scroll.
                    ExerciseIcon(name: icon.name,
                                 equipment: icon.equipment,
                                 muscle: icon.muscle,
                                 size: 40, color: SettColor.heroCyan)
                } else {
                    // Never fault a SwiftData relationship while List is evaluating its
                    // ForEach. Doing that here invalidates the observed row while it is
                    // still being built, causing an endless render loop on long histories.
                    // The deferred cache pass replaces this neutral slot after first paint.
                    SettSigil(size: 22, color: SettColor.iron.opacity(0.6))
                        .frame(width: 40, height: 40)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(workout.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SettColor.bone)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(workout.startedAt.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(SettColor.ash)
                    if let rating = workout.ratingHalfStars, rating > 0 {
                        // Gold audit: a rating is effort, not power/reward — ki cyan.
                        StarRatingRow(halfStars: rating)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(WorkoutFormat.duration(workout.durationSeconds))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(SettColor.ash)
                    if workout.isCasual {
                        // Casual sessions are off the record — the engine returns (0,0)
                        // for them, so "+0 lb" would be a lie. Say what it is instead.
                        StatusChip("CASUAL")
                    } else if let net = analysis.netByWorkout[workout.id] {
                        // Cache lookup ONLY — recomputing workoutNet here re-walked the
                        // full sample history per row per render and froze the screen.
                        netChips(net, phase: workout.phase,
                                 isPR: analysis.prWorkoutIDs.contains(workout.id))
                    }
                    if let count = badgeCountByWorkout[workout.id], count > 0 {
                        Label("\(count)", systemImage: "medal.fill")
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(SettColor.saiyanGold)
                            .accessibilityLabel("\(count) badge\(count == 1 ? "" : "s") earned")
                    }
                }
            }
            .hudCard()
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                delete(workout)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    /// Net vs previous same-exercise sessions — BOTH deltas (reps + weight), matching
    /// the home strip's pair. A verified all-time PR leads with a gold crown so a
    /// record can never read as a down day. Gains stay green; a dip is quiet iron with
    /// a thin ▼ (never red — red is Vexeth/effort-ramp only); NEW is cyan.
    @ViewBuilder
    private func netChips(_ net: NetSummary, phase: TrainingPhase, isPR: Bool) -> some View {
        HStack(spacing: 4) {
            // Precedence: the reward voice (gold) reads first, before the deltas.
            if isPR { prCrownChip }
            if net.isNew {
                Text("NEW")
                    .foregroundStyle(SettColor.heroCyan)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(SettColor.heroCyan.opacity(0.15), in: Capsule())
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
            } else {
                netChip(value: net.reps, suffix: "reps", phase: phase, softened: isPR)
                netChip(value: netDisplayValue(net.volumeGrams), suffix: services.settings.unit.symbol,
                        phase: phase, softened: isPR)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    /// A verified all-time e1RM record on at least one exercise this session. Gold is
    /// the reward voice (color law); no crimson ever sits beside it here since dips
    /// are iron/ash, not red.
    private var prCrownChip: some View {
        Image(systemName: "crown.fill")
            .font(.caption2.weight(.bold))
            .foregroundStyle(SettColor.saiyanGold)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(SettColor.saiyanGold.opacity(0.15), in: Capsule())
            .accessibilityLabel("Personal record")
    }

    private func netChip(value: Int, suffix: String, phase: TrainingPhase, softened: Bool) -> some View {
        // Shared non-toxic grammar: up is green, zero is ash, a dip is quiet iron
        // (deltaInk) — never red. A dip softens further to ash when a PR crown carries
        // the session, or on a cut where a lighter day is the expected toll, not failure.
        let color: Color = (value < 0 && (softened || phase == .cutting))
            ? SettColor.ash
            : SettColor.deltaInk(value)
        return netChipLabel(value: value, suffix: suffix)
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(0.12), in: Capsule())
            .font(.caption2.weight(.bold))
            .monospacedDigit()
    }

    /// "+N" for a gain, a thin ▼ before the magnitude for a dip (direction without a
    /// minus sign's alarm), plain "0" at parity. The marker rides a smaller, lighter
    /// run than the digits so it reads as a hairline cue, not a warning.
    private func netChipLabel(value: Int, suffix: String) -> Text {
        if value > 0 {
            return Text("+\(value) \(suffix)")
        } else if value < 0 {
            return Text("▼").font(.system(size: 8, weight: .regular))
                + Text(" \(abs(value)) \(suffix)")
        } else {
            return Text("0 \(suffix)")
        }
    }

    private func netDisplayValue(_ grams: Int) -> Int {
        Int((Double(grams) / services.settings.unit.gramsPerUnit).rounded())
    }

    /// Tally badge awards per workout ONCE per refresh (was a computed property the row
    /// rebuilt on every `badgeCounts[…]` access — i.e. per row per scroll pass). Off the
    /// render path, like the metrics/net/PR caches.
    private func refreshBadgeCounts() {
        var counts: [UUID: Int] = [:]
        for award in badgeAwards {
            guard let workoutID = award.workoutID else { continue }
            counts[workoutID, default: 0] += 1
        }
        badgeCountByWorkout = counts
    }

    /// Traverse the queried workouts' relationships once on the model context, yielding
    /// both the Sendable engine samples and first-exercise icon cache. The previous path
    /// called SampleExtractor (which fetched/faulted all workouts), then immediately
    /// walked the same relationships again for icons and metrics.
    private func historySampleSnapshot() -> (samples: [SetSample], icons: [UUID: RowIcon]) {
        var samples: [SetSample] = []
        var icons: [UUID: RowIcon] = [:]
        for workout in workouts {
            let exercises = workout.orderedExercises
            if let first = exercises.first {
                icons[workout.id] = RowIcon(name: first.exerciseNameSnapshot,
                                            equipment: first.equipment,
                                            muscle: first.muscle)
            }
            for exercise in exercises {
                for set in exercise.orderedSets {
                    samples.append(SetSample(
                        exerciseID: exercise.exerciseID,
                        muscle: exercise.muscle,
                        secondaryMuscle: exercise.secondaryMuscle,
                        weightGrams: LoadMath.effectiveWeightGrams(
                            addedGrams: set.weightGrams,
                            equipment: exercise.equipment,
                            bodyweightGrams: workout.bodyweightGrams),
                        reps: set.reps,
                        isWarmup: set.isWarmup,
                        completedAt: set.completedAt,
                        workoutID: workout.id,
                        isCasual: workout.isCasual,
                        isRestedSurge: workout.restedSurge))
                }
            }
        }
        return (samples, icons)
    }

    // MARK: Data

    /// Stable, scalar-only revision values for `.task(id:)`. Sorting by UUID keeps
    /// an equivalent query result from spuriously cancelling/restarting the task if
    /// SwiftData returns equal rows in a different incidental order.
    private var workoutRefreshStamps: [WorkoutRefreshStamp] {
        workouts.map { workout in
            WorkoutRefreshStamp(id: workout.id,
                                title: workout.title,
                                startedAt: workout.startedAt,
                                endedAt: workout.endedAt,
                                pausedSeconds: workout.pausedSeconds,
                                ratingHalfStars: workout.ratingHalfStars,
                                isCasual: workout.isCasual,
                                phaseRaw: workout.phaseRaw,
                                gymName: workout.gymNameSnapshot,
                                bodyweightGrams: workout.bodyweightGrams,
                                updatedAt: workout.updatedAt)
        }
        .sorted { $0.id.uuidString < $1.id.uuidString }
    }

    private var badgeRefreshStamps: [BadgeRefreshStamp] {
        badgeAwards.map { award in
            BadgeRefreshStamp(id: award.id,
                              workoutID: award.workoutID,
                              updatedAt: award.updatedAt)
        }
        .sorted { $0.id.uuidString < $1.id.uuidString }
    }

    private func refreshRowSnapshots() {
        rowSnapshots = workouts.map { workout in
            HistoryRow(id: workout.id,
                       title: workout.title,
                       startedAt: workout.startedAt,
                       durationSeconds: workout.durationSeconds,
                       ratingHalfStars: workout.ratingHalfStars,
                       isCasual: workout.isCasual,
                       phase: workout.phase,
                       gymName: workout.gymNameSnapshot)
        }
    }

    private func refreshSamples() async {
        let snapshot = historySampleSnapshot()
        let sampleSnapshot = snapshot.samples
        rowIcons = snapshot.icons
        let eligibleIDs = Set(workouts.lazy.filter { !$0.isCasual }.map(\.id))
        // Everything after SwiftData extraction is pure Sendable value work. One
        // indexed pass computes metrics, PRs, and every workout net in O(samples),
        // then publishes a single state value rather than rebuilding the List for
        // three independent cache writes.
        let worker = Task.detached(priority: .utility) {
            analyzeHistory(samples: sampleSnapshot,
                           eligibleWorkoutIDs: eligibleIDs)
        }
        let next = await withTaskCancellationHandler(operation: {
            await worker.value
        }, onCancel: {
            // Detached work does not inherit cancellation from this view task.
            // Explicitly stop it when the task is replaced or the view disappears.
            worker.cancel()
        })
        guard !Task.isCancelled else { return }
        analysis = next
    }

    private func delete(_ row: HistoryRow) {
        guard let workout = workouts.first(where: { $0.id == row.id }) else { return }
        // Destroying a session is the weightiest row action here, yet it was the one
        // commit in the app with no tactile confirmation. Match the gym-delete's weight.
        Haptics.medium()
        // Route through the store so the workout's child exercises + sets are tombstoned
        // too (not left live under a deleted parent).
        services.session.deleteWorkout(workout)
        rowSnapshots.removeAll { $0.id == row.id }
        Task { await refreshSamples() }
    }
}
