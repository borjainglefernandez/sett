import SwiftUI
import SettCore
import UniformTypeIdentifiers

private struct WorkoutExerciseBlock: Identifiable {
    let members: [WorkoutExercise]
    var id: UUID { members[0].id }
    var isSuperset: Bool { members.count > 1 }
}

/// Overview pane: the old exercise-card list as a full SIBLING of the scanner under
/// `ActiveWorkoutView`'s shared top bar (✕ · timer · toggle · ✓) — not a sheet, so
/// switching views never slides or blanks. Add exercises, review every logged set,
/// edit notes and machine setups. Keeps the normal Dark Chamber styling; incognito
/// rules apply to the scanner, not here.
struct SessionOverviewPane: View {
    @Environment(WorkoutSessionStore.self) private var session
    @Environment(AppServices.self) private var services

    @State private var isShowingExercisePicker = false
    @State private var isPickingGym = false
    /// Reorder mode (Mode B): swaps the card ScrollView for a native reorderable List
    /// with a scope toggle — the one place `List`/`.onMove` shines (dedicated, un-nested).
    @State private var isReordering = false
    @State private var reorderScope: ReorderScope = .exercises
    /// The exercise card currently lifted for a long-press drag reorder.
    @State private var draggingExercise: WorkoutExerciseBlock?
    /// The pane gets its own emitter so combat text from SetEntryRow commits rises
    /// over the list, not under it on the player root.
    @State private var combatText = CombatTextEmitter()
    /// List-first logging gets the same Scanner readback as the Set Player. The
    /// sequence (not payload equality) replays even for identical repeat sets.
    @State private var presentedReadback: LoggedReadback?
    @State private var readbackTask: Task<Void, Never>?

    private enum ReorderScope: Hashable { case exercises, sets }
    private var unit: WeightUnit { services.settings.unit }

    var body: some View {
        Group {
            if let workout = session.activeWorkout {
                if isReordering { reorderList(workout) } else { list(workout) }
            } else {
                Color.clear
            }
        }
        .dungeonBackground()
        // The rest clock lives full-screen in RestOverlayView on the SCANNER pane, so
        // it vanishes exactly when you open the list — usually DURING rest. Pin a
        // slim rest strip up top so the one time-critical number is always here too.
        // While reordering, that slot holds the scope toggle instead.
        .safeAreaInset(edge: .top, spacing: 0) {
            if isReordering {
                scopePicker
            } else if session.isResting {
                restStrip
            }
        }
        .sheet(isPresented: $isShowingExercisePicker) {
            // The shared multi-add picker (one sheet, N exercises) — the session's
            // single-tap picker retired with it.
            RoutineExercisePickerSheet(allowsMultiple: true) { exercise in
                session.addExercise(exercise)
            }
        }
        .sheet(isPresented: $isPickingGym) {
            if let workout = session.activeWorkout {
                GymPickerSheet(currentID: workout.gymID) { gym in
                    session.setGym(gym, for: workout)
                }
            }
        }
        .onAppear {
            #if DEBUG
            if let scope = ProcessInfo.processInfo.environment["SETT_DEBUG_REORDER"] {
                reorderScope = scope == "sets" ? .sets : .exercises
                isReordering = true
            }
            #endif
        }
        .overlay(alignment: .top) {
            if let readback = presentedReadback {
                ReadbackBlock(payload: readback, unit: unit)
                    .padding(14)
                    .background {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(TimeChamber.void.opacity(0.96))
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(readback.outcome.auraTier.color.opacity(0.45),
                                          lineWidth: 1)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, session.isResting ? 72 : 10)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .onChange(of: session.readbackSequence) { _, _ in
            presentLatestReadback()
        }
        .onDisappear { readbackTask?.cancel() }
    }

    private func presentLatestReadback() {
        guard let payload = session.lastReadback else { return }
        readbackTask?.cancel()
        withAnimation(.easeInOut(duration: 0.2)) { presentedReadback = payload }
        let sequence = session.readbackSequence
        readbackTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1200))
            guard !Task.isCancelled, sequence == session.readbackSequence else { return }
            withAnimation(.easeInOut(duration: 0.2)) { presentedReadback = nil }
        }
    }

    // MARK: Header row (workout title + reorder — the nav bar's job, re-housed)

    private func headerRow(_ workout: Workout) -> some View {
        HStack(spacing: 8) {
            Text(workout.title.uppercased())
                .font(.system(.callout, design: .monospaced).weight(.bold))
                .kerning(1.5)
                .foregroundStyle(SettColor.bone)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 8)
            Button {
                withAnimation { isReordering = true }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SettColor.heroCyan)
                    .frame(width: 38, height: 38)
                    .background {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(TimeChamber.void.opacity(0.5))
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(SettColor.cardBorder.opacity(0.5), lineWidth: 1)
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(workout.orderedExercises.isEmpty)
            .opacity(workout.orderedExercises.isEmpty ? 0.4 : 1)
            .accessibilityLabel("Reorder exercises and sets")
        }
    }

    private var scopePicker: some View {
        HStack(spacing: 12) {
            ChamberSegments(selection: $reorderScope,
                            options: [(ReorderScope.exercises, "Exercises"),
                                      (ReorderScope.sets, "Sets")],
                            compact: true)
            Button {
                withAnimation { isReordering = false }
            } label: {
                Text("DONE")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundStyle(SettColor.heroCyan)
                    .frame(minWidth: 52, minHeight: 36)
                    .background { Capsule().strokeBorder(SettColor.heroCyan.opacity(0.4), lineWidth: 1) }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Done reordering")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(alignment: .bottom) {
            Rectangle().fill(TimeChamber.void.opacity(0.94)).ignoresSafeArea(edges: .top)
            Rectangle().fill(SettColor.heroCyan.opacity(0.25)).frame(height: 1)
        }
    }

    // MARK: Reorder list (Mode B) — native List + .onMove, dungeon showing through

    private func reorderList(_ workout: Workout) -> some View {
        List {
            switch reorderScope {
            case .exercises:
                ForEach(exerciseBlocks(workout)) { block in
                    reorderExerciseRow(block)
                }
                .onMove { session.moveExerciseBlocks(in: workout, from: $0, to: $1) }
            case .sets:
                ForEach(workout.orderedExercises.filter { !$0.orderedSets.isEmpty }, id: \.id) { we in
                    Section {
                        ForEach(we.orderedSets, id: \.id) { set in
                            reorderSetRow(set, in: we)
                        }
                        .onMove { session.moveSet(in: we, from: $0, to: $1) }
                    } header: {
                        Eyebrow(we.exerciseNameSnapshot.uppercased())
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.editMode, .constant(.active))
    }

    private func reorderExerciseRow(_ block: WorkoutExerciseBlock) -> some View {
        let first = block.members[0]
        let count = block.members.reduce(0) { $0 + $1.orderedSets.filter { !$0.isWarmup }.count }
        let planned = block.members.reduce(0) { $0 + session.plannedSetCount(for: $1) }
        return HStack(spacing: 12) {
            ExerciseIcon(name: first.exerciseNameSnapshot, equipment: first.equipment,
                         muscle: first.muscle, secondaryMuscle: first.secondaryMuscle,
                         size: 40, color: SettColor.heroCyan)
            VStack(alignment: .leading, spacing: 3) {
                if block.isSuperset {
                    Label("SUPERSET", systemImage: "link")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .kerning(1.5)
                        .foregroundStyle(SettColor.heroCyan)
                }
                Text(block.members.map(\.exerciseNameSnapshot).joined(separator: " + ").uppercased())
                    .font(.system(.callout, design: .monospaced).weight(.bold))
                    .kerning(1.5)
                    .foregroundStyle(SettColor.bone)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                // An unstarted exercise reads "3 PLANNED", not the deflating "0 SETS"
                // — mirrors ExerciseCard's stat line.
                Text(planned > 0 && count == 0 ? "\(planned) PLANNED"
                     : "\(count) SET\(count == 1 ? "" : "S")")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .kerning(1)
                    .foregroundStyle(SettColor.ash)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(height: 60)
        .background {
            let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
            shape.fill(TimeChamber.void.opacity(0.72))
            shape.strokeBorder(SettColor.cardBorder.opacity(0.5), lineWidth: 1)
        }
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 8))
    }

    private func reorderSetRow(_ set: SetEntry, in we: WorkoutExercise) -> some View {
        HStack(spacing: 0) {
            Text(setBadge(for: set, in: we))
                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(set.isWarmup ? SettColor.ash : SettColor.heroCyan)
                .frame(width: SetRowGrid.badge, height: SetRowGrid.badge)
                .background { Circle().strokeBorder(SettColor.iron.opacity(0.6), lineWidth: 1) }
            Spacer().frame(width: SetRowGrid.badgeGap)
            setValueColumns(weightText: WeightFormat.compactWithUnit(grams: set.weightGrams, unit: unit),
                            repsText: "\(set.reps)", valueColor: SettColor.bone, weight: .semibold)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SetRowGrid.hPad)
        .frame(height: SetRowGrid.rowHeight)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(TimeChamber.void.opacity(0.5))
        }
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 8))
    }

    /// Working-set ordinal for the badge, or "W" for a warm-up.
    private func setBadge(for set: SetEntry, in we: WorkoutExercise) -> String {
        if set.isWarmup { return "W" }
        var n = 0
        for s in we.orderedSets where !s.isWarmup {
            n += 1
            if s.id == set.id { return "\(n)" }
        }
        return "\(n)"
    }

    // MARK: Rest strip — remaining time derived from restEndsAt (never accumulated)

    @ViewBuilder
    private var restStrip: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let remaining = restRemaining(at: context.date)
            HStack(spacing: 12) {
                Image(systemName: "timer")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(SettColor.heroCyan)
                Text("REST")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .kerning(2)
                    .foregroundStyle(SettColor.ash)
                Text(restTimeText(remaining))
                    .font(.system(size: 22, weight: .heavy, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(SettColor.bone)
                Spacer(minLength: 8)
                restButton("−\(RestTuning.step)") { session.adjustRest(by: -RestTuning.step) }
                restButton("skip") { Haptics.light(); session.skipRest() }
                restButton("+\(RestTuning.step)") { session.adjustRest(by: RestTuning.step) }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background {
                Rectangle().fill(TimeChamber.void.opacity(0.94)).ignoresSafeArea(edges: .top)
            }
            // The hairline lives in its own overlay: sharing the background ZStack with
            // the safe-area-expanding fill shifted "bottom" and drew it THROUGH the timer.
            .overlay(alignment: .bottom) {
                Rectangle().fill(SettColor.cardBorder).frame(height: 1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Rest, \(restTimeText(remaining)) remaining")
        }
    }

    private func restButton(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                .foregroundStyle(SettColor.heroCyan)
                .frame(minWidth: 44, minHeight: 44)
                .background { Capsule().strokeBorder(SettColor.heroCyan.opacity(0.4), lineWidth: 1) }
        }
        .buttonStyle(.plain)
    }

    private func restRemaining(at date: Date) -> Int {
        guard let ends = session.restEndsAt else { return 0 }
        return max(0, Int(ends.timeIntervalSince(date).rounded(.up)))
    }

    private func restTimeText(_ remaining: Int) -> String {
        String(format: "%d:%02d", remaining / 60, remaining % 60)
    }

    private func list(_ workout: Workout) -> some View {
        let blocks = exerciseBlocks(workout)
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                headerRow(workout)
                locationRow(workout)
                ForEach(blocks) { block in
                    Group {
                        if block.isSuperset {
                            SupersetOverviewCard(exercises: block.members)
                        } else {
                            ExerciseCard(workoutExercise: block.members[0])
                        }
                    }
                        // Long-press to lift a card, drag to reorder exercises live.
                        .opacity(draggingExercise?.id == block.id ? 0.35 : 1)
                        .onDrag {
                            draggingExercise = block
                            return NSItemProvider(object: block.id.uuidString as NSString)
                        }
                        .onDrop(of: [.text], delegate: ReorderDropDelegate(
                            target: block, items: blocks,
                            dragging: $draggingExercise,
                            move: { session.moveExerciseBlocks(in: workout, from: $0, to: $1) }))
                }
                // The app-wide dashed "add" grammar (RoutineEditorView's button) —
                // not a stock bordered capsule.
                Button {
                    isShowingExercisePicker = true
                } label: {
                    Label("Add Exercise", systemImage: "plus")
                        .font(.headline)
                        .foregroundStyle(SettColor.heroCyan)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(SettColor.heroCyan.opacity(0.4),
                                              style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if workout.orderedExercises.isEmpty {
                    // Quiet hint for the stark empty chamber — ash, not cyan.
                    VStack(spacing: 8) {
                        SettSigil(size: 28, color: SettColor.ash)
                        Text("The Scanner is waiting.")
                            .font(.footnote.monospaced())
                            .foregroundStyle(SettColor.ash)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 40)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(16)
            // A card drag released outside any sibling clears the lift so it never
            // stays stuck greyed-out.
            .onDrop(of: [.text], isTargeted: nil) { _ in draggingExercise = nil; return false }
        }
        .onDisappear { draggingExercise = nil }
        .combatTextEmitter(combatText)
        .environment(combatText)
    }

    private func exerciseBlocks(_ workout: Workout) -> [WorkoutExerciseBlock] {
        workout.supersetBlocks.map(WorkoutExerciseBlock.init(members:))
    }

    /// Where this session is being fought — mirrors the finished-workout editor's row,
    /// so location is settable DURING the workout, not only after.
    private func locationRow(_ workout: Workout) -> some View {
        Button { isPickingGym = true } label: {
            HStack(spacing: 8) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SettColor.heroCyan)
                Text(workout.gymNameSnapshot?.uppercased() ?? "ADD LOCATION")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .kerning(1.2)
                    .foregroundStyle(workout.gymNameSnapshot == nil ? SettColor.ash : SettColor.bone)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(SettColor.iron)
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(TimeChamber.void.opacity(0.5))
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(SettColor.cardBorder.opacity(0.5), lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Location: \(workout.gymNameSnapshot ?? "not set")")
        .accessibilityHint("Changes this workout's gym")
    }
}

// MARK: - Interleaved superset block

/// One live card for the linked block. Rows are round-major (A1/B1, A2/B2…), and
/// only the final participating movement in a round leaves rest armed. Logged rows
/// remain tappable for corrections; each movement's next open row remains loggable.
private struct SupersetOverviewCard: View {
    let exercises: [WorkoutExercise]

    @Environment(WorkoutSessionStore.self) private var session
    @Environment(AppServices.self) private var services
    @State private var editingValues: SetEntry?
    @State private var removingExercise: WorkoutExercise?

    private var unit: WeightUnit { services.settings.unit }
    private func workingSets(_ exercise: WorkoutExercise) -> [SetEntry] {
        exercise.orderedSets.filter { !$0.isWarmup }
    }
    private func target(_ exercise: WorkoutExercise) -> Int {
        max(session.plannedSetCount(for: exercise), workingSets(exercise).count)
    }
    private var roundCount: Int { max(1, exercises.map(target).max() ?? 1) }

    var body: some View {
        SupersetBracketBlock {
            VStack(spacing: 8) {
                movementHeader
                warmupRows
                ForEach(0..<roundCount, id: \.self) { round in
                    roundRows(round)
                }
                HStack(spacing: 8) {
                    ForEach(exercises) { exercise in
                        Button {
                            session.addPlannedSet(to: exercise)
                        } label: {
                            Label("Add \(shortName(exercise)) set", systemImage: "plus")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .background {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .strokeBorder(SettColor.heroCyan.opacity(0.35),
                                                      style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                                }
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(SettColor.heroCyan)
                    }
                }
            }
        }
        .sheet(item: $editingValues) { set in
            SetValuesEditSheet(set: set, unit: unit) { weight, reps, warmup in
                session.editSet(set, weightGrams: weight, reps: reps, isWarmup: warmup)
            }
        }
        .confirmationDialog(
            removingExercise.map { "Remove \($0.exerciseNameSnapshot)?" } ?? "Remove exercise?",
            isPresented: Binding(
                get: { removingExercise != nil },
                set: { if !$0 { removingExercise = nil } }),
            titleVisibility: .visible,
            presenting: removingExercise
        ) { exercise in
            Button("Remove exercise", role: .destructive) {
                session.removeExercise(exercise)
                removingExercise = nil
            }
            Button("Keep exercise", role: .cancel) { removingExercise = nil }
        } message: { _ in
            Text("Its logged sets will be deleted from this session. The remaining movement will continue as an ordinary exercise.")
        }
        .animation(.snappy(duration: 0.22),
                   value: exercises.reduce(0) { $0 + $1.orderedSets.count })
    }

    private var movementHeader: some View {
        VStack(spacing: 6) {
            ForEach(Array(exercises.enumerated()), id: \.element.id) { index, exercise in
                HStack(spacing: 9) {
                    Text(memberLetter(index))
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                        .foregroundStyle(SettColor.etch)
                        .frame(width: 22, height: 22)
                        .background(SettColor.heroCyan, in: Circle())
                    ExerciseIcon(name: exercise.exerciseNameSnapshot, equipment: exercise.equipment,
                                 muscle: exercise.muscle, secondaryMuscle: exercise.secondaryMuscle,
                                 size: 30, color: SettColor.heroCyan)
                    Text(exercise.exerciseNameSnapshot.uppercased())
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .kerning(1)
                        .foregroundStyle(SettColor.bone)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Spacer(minLength: 4)
                    Text("\(target(exercise)) SETS")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(SettColor.iron)
                }
                .contentShape(Rectangle())
                .contextMenu {
                    Button(role: .destructive) {
                        if exercise.orderedSets.isEmpty {
                            session.removeExercise(exercise)
                        } else {
                            removingExercise = exercise
                        }
                    } label: {
                        Label("Remove exercise", systemImage: "trash")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var warmupRows: some View {
        let hasWarmups = exercises.contains { exercise in
            exercise.orderedSets.contains { $0.isWarmup }
        }
        if hasWarmups {
            HStack {
                Text("WARM-UP")
                Rectangle().frame(height: 0.5)
            }
            .font(.system(size: 9, weight: .heavy, design: .monospaced))
            .kerning(1.5)
            .foregroundStyle(SettColor.iron)

            ForEach(Array(exercises.enumerated()), id: \.element.id) { memberIndex, exercise in
                ForEach(exercise.orderedSets.filter(\.isWarmup)) { set in
                    loggedWarmupRow(set, memberIndex: memberIndex)
                }
            }
        }
    }

    @ViewBuilder
    private func roundRows(_ round: Int) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text("ROUND \(round + 1)")
                Rectangle().frame(height: 0.5)
            }
            .font(.system(size: 9, weight: .heavy, design: .monospaced))
            .kerning(1.5)
            .foregroundStyle(SettColor.iron)

            let participants = exercises.indices.filter { round < target(exercises[$0]) }
            ForEach(participants, id: \.self) { memberIndex in
                let exercise = exercises[memberIndex]
                let sets = workingSets(exercise)
                if sets.indices.contains(round) {
                    loggedRow(sets[round], exercise: exercise, memberIndex: memberIndex,
                              round: round)
                } else if round == sets.count {
                    SetEntryRow(workoutExercise: exercise,
                                badgeLabel: "\(memberLetter(memberIndex))\(round + 1)",
                                suppressRestAfterCommit: shouldSuppressRest(
                                    afterLogging: memberIndex,
                                    participants: participants,
                                    round: round),
                                isSupersetSecond: SupersetTraversal.roundInfo(
                                    exerciseIndex: memberIndex,
                                    exercises: exercises,
                                    workingOrdinal: round,
                                    targetCount: target)?.isFatiguedSecond == true)
                } else {
                    plannedRow(exercise, memberIndex: memberIndex, round: round)
                }
            }
            if let finalMember = participants.last {
                restMarker(after: finalMember, pairedRound: participants.count > 1)
            }
        }
    }

    private func loggedRow(_ set: SetEntry, exercise: WorkoutExercise,
                           memberIndex: Int, round: Int) -> some View {
        Button { editingValues = set } label: {
            HStack(spacing: 0) {
                memberTag(memberIndex, round: round)
                Spacer().frame(width: 8)
                setValueColumns(
                    weightText: WeightFormat.compactWithUnit(grams: set.weightGrams, unit: unit),
                    repsText: "\(set.reps)", valueColor: SettColor.bone, weight: .bold)
                Spacer(minLength: 8)
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(SettColor.positive)
            }
            .padding(.horizontal, SetRowGrid.hPad)
            .frame(height: SetRowGrid.rowHeight)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(TimeChamber.void.opacity(0.55))
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(SettColor.cardBorder.opacity(0.55), lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button { session.duplicateSet(set) } label: {
                Label("Duplicate set", systemImage: "plus.square.on.square")
            }
            Button(role: .destructive) { session.deleteSet(set) } label: {
                Label("Delete set", systemImage: "trash")
            }
        }
        .accessibilityLabel("\(memberLetter(memberIndex)) set \(round + 1), \(WeightFormat.compactWithUnit(grams: set.weightGrams, unit: unit)) by \(set.reps)")
        .accessibilityHint("Fixes this set")
    }

    private func loggedWarmupRow(_ set: SetEntry, memberIndex: Int) -> some View {
        Button { editingValues = set } label: {
            HStack(spacing: 0) {
                Text("\(memberLetter(memberIndex))W")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .foregroundStyle(SettColor.ash)
                    .frame(width: 30, height: 22)
                    .background { Capsule().strokeBorder(SettColor.iron.opacity(0.5), lineWidth: 1) }
                Spacer().frame(width: 8)
                setValueColumns(
                    weightText: WeightFormat.compactWithUnit(grams: set.weightGrams, unit: unit),
                    repsText: "\(set.reps)", valueColor: SettColor.ash, weight: .semibold)
                Spacer(minLength: 8)
                Text("WARM-UP")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(SettColor.iron)
            }
            .padding(.horizontal, SetRowGrid.hPad)
            .frame(height: SetRowGrid.rowHeight)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(TimeChamber.void.opacity(0.45))
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(SettColor.cardBorder.opacity(0.45), lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button { session.duplicateSet(set) } label: {
                Label("Duplicate set", systemImage: "plus.square.on.square")
            }
            Button(role: .destructive) { session.deleteSet(set) } label: {
                Label("Delete set", systemImage: "trash")
            }
        }
        .accessibilityLabel("\(memberLetter(memberIndex)) warm-up, \(WeightFormat.compactWithUnit(grams: set.weightGrams, unit: unit)) by \(set.reps)")
        .accessibilityHint("Fixes this set")
    }

    /// The overview permits logging either movement first. Rest is armed only by the
    /// commit that completes this round, rather than assuming B was always logged last.
    private func shouldSuppressRest(afterLogging memberIndex: Int,
                                    participants: [Int], round: Int) -> Bool {
        participants.contains { otherIndex in
            otherIndex != memberIndex
                && !workingSets(exercises[otherIndex]).indices.contains(round)
        }
    }

    private func plannedRow(_ exercise: WorkoutExercise, memberIndex: Int,
                            round: Int) -> some View {
        let ghost = session.ghostValues(for: exercise, slot: round)
        return HStack(spacing: 0) {
            memberTag(memberIndex, round: round)
            Spacer().frame(width: 8)
            setValueColumns(
                weightText: WeightFormat.compactWithUnit(grams: ghost.weightGrams, unit: unit),
                repsText: "\(ghost.reps)", valueColor: SettColor.ash, weight: .semibold)
            Spacer(minLength: 8)
            Text("PLANNED")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(SettColor.iron)
        }
        .padding(.horizontal, SetRowGrid.hPad)
        .frame(height: SetRowGrid.rowHeight)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(SettColor.cardBorder.opacity(0.6),
                              style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
    }

    private func memberTag(_ memberIndex: Int, round: Int) -> some View {
        Text("\(memberLetter(memberIndex))\(round + 1)")
            .font(.system(size: 10, weight: .heavy, design: .monospaced))
            .foregroundStyle(SettColor.heroCyan)
            .frame(width: 30, height: 22)
            .background {
                Capsule().strokeBorder(SettColor.heroCyan.opacity(0.4), lineWidth: 1)
            }
    }

    private func restMarker(after memberIndex: Int, pairedRound: Bool) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "timer")
            Text(pairedRound ? "REST AFTER \(memberLetter(memberIndex)) · ROUND COMPLETE"
                             : "REST AFTER \(memberLetter(memberIndex)) · UNEQUAL TAIL")
            Spacer(minLength: 0)
            let seconds = exercises[memberIndex].restSeconds ?? services.settings.defaultRestSeconds
            Text("\(seconds)s")
        }
        .font(.system(size: 9, weight: .bold, design: .monospaced))
        .kerning(0.8)
        .foregroundStyle(SettColor.iron)
        .padding(.horizontal, 10)
        .frame(height: 24)
        .accessibilityElement(children: .combine)
    }

    private func memberLetter(_ index: Int) -> String {
        String(UnicodeScalar(65 + min(index, 25))!)
    }

    private func shortName(_ exercise: WorkoutExercise) -> String {
        exercise.exerciseNameSnapshot.split(separator: " ").first.map(String.init) ?? "movement"
    }
}
