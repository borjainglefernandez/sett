import SwiftUI
import SettCore
import UniformTypeIdentifiers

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
    @State private var draggingExercise: WorkoutExercise?
    /// The pane gets its own emitter so combat text from SetEntryRow commits rises
    /// over the list, not under it on the player root.
    @State private var combatText = CombatTextEmitter()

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
                ForEach(workout.orderedExercises, id: \.id) { we in
                    reorderExerciseRow(we)
                }
                .onMove { session.moveExercise(in: workout, from: $0, to: $1) }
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

    private func reorderExerciseRow(_ we: WorkoutExercise) -> some View {
        let count = we.orderedSets.filter { !$0.isWarmup }.count
        let planned = session.plannedSetCount(for: we)
        return HStack(spacing: 12) {
            ExerciseIcon(name: we.exerciseNameSnapshot, equipment: we.equipment,
                         muscle: we.muscle, secondaryMuscle: we.secondaryMuscle,
                         size: 40, color: SettColor.heroCyan)
            VStack(alignment: .leading, spacing: 3) {
                Text(we.exerciseNameSnapshot.uppercased())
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
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                headerRow(workout)
                locationRow(workout)
                ForEach(workout.orderedExercises) { workoutExercise in
                    ExerciseCard(workoutExercise: workoutExercise)
                        // Long-press to lift a card, drag to reorder exercises live.
                        .opacity(draggingExercise?.id == workoutExercise.id ? 0.35 : 1)
                        .onDrag {
                            draggingExercise = workoutExercise
                            return NSItemProvider(object: workoutExercise.id.uuidString as NSString)
                        }
                        .onDrop(of: [.text], delegate: ReorderDropDelegate(
                            target: workoutExercise, items: workout.orderedExercises,
                            dragging: $draggingExercise,
                            move: { session.moveExercise(in: workout, from: $0, to: $1) }))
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
