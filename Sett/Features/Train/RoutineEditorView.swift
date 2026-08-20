import SwiftUI
import SwiftData
import SettCore
import UniformTypeIdentifiers

private extension View {
    /// Apply modifiers only when `cond` holds (mirrors RoutineListView.ifRotation),
    /// so a row's custom drag can be suppressed while edit mode owns the grips.
    @ViewBuilder
    func `if`<Content: View>(_ cond: Bool, _ transform: (Self) -> Content) -> some View {
        if cond { transform(self) } else { self }
    }
}

// MARK: - Local draft (value type; nothing touches the store until Save)

/// A routine plans an exercise and HOW MANY sets — never target reps/weight.
/// The session ghost-fills from last time's actual performance, so the routine's
/// only job is to line up the work and let progressive overload do the rest.
private struct RoutineDraftExercise: Identifiable {
    let id = UUID()
    /// Set when this draft mirrors a persisted RoutineExercise (editing).
    var existing: RoutineExercise? = nil
    /// Set when the exercise was picked from the library in this session.
    var pickedExercise: Exercise? = nil
    var exerciseID: UUID
    var name: String
    var muscleRaw: String
    var equipment: Equipment
    var setCount: Int = SetTuning.defaultCount
    /// Per-exercise rest override, seeded from the persisted row. nil ⇒ no override:
    /// Save falls back to the routine's default-rest control.
    var restSeconds: Int? = nil
    /// UUID string shared with the adjacent partner. The editor only creates pairs,
    /// while the stored shape remains ready for larger adjacent groups later.
    var supersetGroupRaw: String? = nil
    /// Display mirror of the catalog `Exercise.instructions` (the machine-setup
    /// field app-wide). Edits go through the shared `MachineSetupSheet`, which
    /// writes the Exercise directly; this mirror keeps the row current.
    var machineSetup: String? = nil
}

private struct RoutineDraftBlock: Identifiable {
    let memberIDs: [RoutineDraftExercise.ID]
    var id: RoutineDraftExercise.ID { memberIDs[0] }
    var isSuperset: Bool { memberIDs.count > 1 }
}

/// Shared pair chrome used by the routine editor, live overview, and history. The
/// left rail is structural (not palette-specific), while the chain glyph names the
/// relationship for VoiceOver and at a glance.
struct SupersetBracketBlock<Content: View>: View {
    var tint: Color = SettColor.heroCyan
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "link")
                Text("SUPERSET")
                    .kerning(2)
                Spacer(minLength: 0)
            }
            .font(.system(size: 10, weight: .heavy, design: .monospaced))
            .foregroundStyle(tint)
            .accessibilityElement(children: .combine)
            content()
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(TimeChamber.void.opacity(0.42))
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(tint.opacity(0.26), lineWidth: 1)
        }
        .overlay(alignment: .leading) {
            SupersetBracketShape()
                .stroke(tint.opacity(0.85), style: StrokeStyle(lineWidth: 2, lineCap: .round,
                                                               lineJoin: .round))
                .frame(width: 11)
                .padding(.leading, 5)
                .padding(.vertical, 14)
        }
    }
}

private struct SupersetBracketShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        return path
    }
}

// MARK: - Editor

/// Build or edit a routine template. All edits accumulate in local draft values;
/// the Routine and children are created/reconciled ONLY on Save — never on init
/// (the v1 flaw). Editing reconciles in place, bumping updatedAt/needsPush.
struct RoutineEditorView: View {
    let routine: Routine?

    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.activeSettCharacter) private var activeCharacter

    @State private var name = ""
    @State private var daysOfWeekMask = 0
    @State private var drafts: [RoutineDraftExercise] = []
    /// One rest value applied to every exercise in the routine (QoL: a default rest).
    @State private var defaultRestSeconds = 90
    /// The rest value the editor loaded with — lets save() tell an intentional rest
    /// change (apply to all) from an untouched save (preserve each row's own rest).
    @State private var loadedRestSeconds = 90
    @State private var isShowingExercisePicker = false
    /// When set, the picker replaces this draft instead of appending a new one.
    @State private var replacingDraftID: RoutineDraftExercise.ID?
    /// The draft whose per-exercise rest is being tuned (drives the rest sheet).
    @State private var restTarget: RoutineDraftExercise?
    /// The rest sheet's working value; committed back into the draft on SAVE.
    @State private var restDraftSeconds = 90
    /// The catalog Exercise whose machine setup is being edited in the shared sheet.
    @State private var setupTarget: Exercise?
    /// The draft that owns `setupTarget`, so its display mirror can refresh on dismiss.
    @State private var setupDraftID: RoutineDraftExercise.ID?
    /// This routine's Time Chamber realm (ChamberBackground.rawValue); nil ⇒ default.
    @State private var domainRaw: String?
    /// The patron this routine will snapshot into each workout it starts.
    @State private var plannedPatron: CharacterKey = .vego
    /// nil on the model is meaningful: resolve whichever Power patron is active when
    /// the workout starts. Keep that option explicit so editing a legacy plan never
    /// silently pins today's character forever.
    @State private var followsActivePatron = true
    /// This routine's default gym (stamped onto every workout it starts).
    @State private var defaultGymID: UUID?
    @State private var defaultGymName: String?
    @State private var isPickingGym = false
    /// The exercise row lifted for a long-press drag reorder.
    @State private var draggingDraft: RoutineDraftBlock?
    @State private var hasLoadedDraft = false
    @State private var editMode: EditMode = .inactive

    var body: some View {
        List {
            Section {
                nameField
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))

            // Rotation runs the split in order, so day assignment is meaningless there —
            // the whole section is omitted rather than shown inert.
            if !isRotation {
                Section {
                    dayChips
                    Text("Runs on the days you highlight.")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(SettColor.ash)
                        .padding(.top, 2)
                } header: {
                    Eyebrow("SCHEDULE")
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            }

            Section {
                restControl
            } header: {
                Eyebrow("DEFAULT REST")
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))

            Section {
                patronControl
            } header: {
                Eyebrow("PATRON")
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))

            Section {
                ChamberDomainStrip(selection: $domainRaw, allowsDefault: true, circular: true)
            } header: {
                Eyebrow("REALM")
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))

            Section {
                gymControl
            } header: {
                Eyebrow("DEFAULT GYM")
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))

            Section {
                ForEach(draftBlocks) { block in
                    draftBlock(block)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                        .opacity(draggingDraft?.id == block.id ? 0.35 : 1)
                        // Long-press lifts a row to reorder live (no edit mode needed).
                        // Suppressed while edit mode is active so the native .onMove grips
                        // own the drag and the two systems never fight.
                        .if(!editMode.isEditing) {
                            $0.onDrag {
                                draggingDraft = block
                                return NSItemProvider(object: block.id.uuidString as NSString)
                            }
                            .onDrop(of: [.text], delegate: ReorderDropDelegate(
                                target: block, items: draftBlocks, dragging: $draggingDraft,
                                move: moveDraftBlocks))
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) { removeBlock(block) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                }
                .onMove(perform: moveDraftBlocks)
                addExerciseButton
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            } header: {
                Eyebrow("EXERCISES")
            } footer: {
                if drafts.isEmpty {
                    Text("Line up your first lift — the day fills as you forge it.")
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(SettColor.iron)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .dungeonBackground()
        .environment(\.editMode, $editMode)
        // A drag released outside any row clears the lift so the row never stays greyed.
        .onDrop(of: [.text], isTargeted: nil) { _ in draggingDraft = nil; return false }
        // Deleting down to one row while reordering would strand edit mode (the toggle
        // button hides at <2 rows) — drop out of edit mode so it can't get stuck.
        .onChange(of: drafts.count) { _, newCount in
            if draftBlocks.count <= 1 && editMode.isEditing { withAnimation { editMode = .inactive } }
        }
        .navigationTitle(routine == nil ? "New Routine" : "Edit Routine")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if draftBlocks.count > 1 {
                    Button(editMode.isEditing ? "Done" : "Reorder") {
                        withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                    }
                    .font(.subheadline)
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .fontWeight(.semibold)
                    .disabled(trimmedName.isEmpty)
            }
        }
        .sheet(isPresented: $isShowingExercisePicker, onDismiss: { replacingDraftID = nil }) {
            RoutineExercisePickerSheet(
                allowsMultiple: replacingDraftID == nil,
                selectedID: drafts.first { $0.id == replacingDraftID }?.exerciseID
            ) { exercise in
                pick(exercise)
            }
        }
        .sheet(item: $setupTarget, onDismiss: refreshSetupMirror) { exercise in
            MachineSetupSheet(exercise: exercise)
        }
        .sheet(isPresented: $isPickingGym) {
            GymPickerSheet(currentID: defaultGymID) { gym in
                defaultGymID = gym?.id
                defaultGymName = gym?.name
            }
        }
        .sheet(item: $restTarget) { target in
            ChamberSheet(title: "Rest Time") {
                setRest(restDraftSeconds, for: target)
            } content: {
                VStack(alignment: .leading, spacing: 12) {
                    Eyebrow(restTitle(for: target))
                    ChamberStepper(value: $restDraftSeconds, in: RestTuning.range,
                                   step: RestTuning.step)
                        .frame(maxWidth: .infinity)
                    Text(isLinked(target) ? "SECONDS AFTER EACH ROUND · SHARED BY THE PAIR"
                                          : "SECONDS BETWEEN SETS · THIS EXERCISE ONLY")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .kerning(1)
                        .foregroundStyle(SettColor.iron)
                        .frame(maxWidth: .infinity)
                }
            }
            .presentationDetents([.height(240)])
        }
        .onAppear(perform: loadDraftIfNeeded)
    }

    // MARK: Pieces

    private var nameField: some View {
        TextField("", text: $name, prompt: Text("Routine name").foregroundStyle(SettColor.iron))
            .font(.system(.headline, design: .rounded, weight: .bold))
            .foregroundStyle(SettColor.bone)
            .textInputAutocapitalization(.words)
            .padding(.horizontal, 14)
            .frame(height: 44)
            // Plain card fill (matching the forge's name field) — not settCard, whose
            // gold groove/ticks are reserved for Power Level / rewards, not a text input.
            .background(SettColor.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    /// Whether the app is running the split in rotation order (vs. weekday assignment).
    /// Governs how the SCHEDULE section reads: in rotation, the day chips are inert.
    private var isRotation: Bool { services.settings.scheduleMode == .rotation }

    // MARK: Scheduled days (Sunday-first display; bit 0 = Monday semantics unchanged)

    private var dayChips: some View {
        HStack(spacing: 6) {
            ForEach(TrainDays.sundayFirstOrder, id: \.self) { day in
                let isOn = TrainDays.isSet(daysOfWeekMask, day: day)
                Button {
                    daysOfWeekMask ^= (1 << day)
                    Haptics.selection()
                } label: {
                    Text(TrainDays.letters[day])
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isOn ? SettColor.heroCyan : SettColor.cardNested,
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay {
                            if !isOn {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(SettColor.cardBorder, lineWidth: 1)
                            }
                        }
                        .foregroundStyle(isOn ? SettColor.etch : SettColor.ash)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(TrainDays.names[day])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(.top, 4)
    }

    // MARK: Planned patron (snapshotted when the routine starts)

    private var patronControl: some View {
        let displayedPatron = followsActivePatron ? availableActivePatron : plannedPatron
        return VStack(alignment: .leading, spacing: 7) {
            Menu {
                Button {
                    followsActivePatron = true
                    plannedPatron = availableActivePatron
                    Haptics.selection()
                } label: {
                    Label("Current Power patron",
                          systemImage: followsActivePatron
                              ? "checkmark.circle.fill" : "circle")
                }
                Divider()
                ForEach(CharacterKey.allCases, id: \.self) { patron in
                    let unlocked = services.progression.unlockedPatrons.contains(patron)
                    Button {
                        followsActivePatron = false
                        plannedPatron = patron
                        Haptics.selection()
                    } label: {
                        Label(patron.displayName,
                              systemImage: !followsActivePatron && patron == plannedPatron
                                  ? "checkmark.circle.fill"
                                  : (unlocked ? "circle" : "lock.fill"))
                    }
                    .disabled(!unlocked)
                }
            } label: {
                HStack(spacing: 11) {
                    CharacterAvatarView(character: displayedPatron,
                                        tier: services.progression.userFormTier,
                                        formTier: services.progression.patronFormTier(for: displayedPatron),
                                        size: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(followsActivePatron ? "Follow Power selection"
                                                : displayedPatron.displayName)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(SettColor.bone)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(followsActivePatron
                             ? "\(displayedPatron.displayName.uppercased()) NOW · SCANNER + VOICE"
                             : "SCANNER CHASSIS + VOICE")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .kerning(1.2)
                            .foregroundStyle(SettColor.ash)
                    }
                    Spacer(minLength: 8)
                    Text("CHANGE")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .kerning(1)
                        .foregroundStyle(SettColor.heroCyan)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(SettColor.iron)
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 58)
                .background(SettColor.cardNested,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(SettColor.cardBorder, lineWidth: 1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(followsActivePatron
                                ? "Planned patron follows the current Power selection, currently \(displayedPatron.displayName)"
                                : "Planned patron: \(displayedPatron.displayName)")
            .accessibilityHint("Choose the scanner and voice for workouts started from this routine")

            Text("Follow your Power selection or pin an awakened patron. You can still switch during the workout.")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(SettColor.iron)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Default gym (stamped onto every workout this routine starts)

    private var gymControl: some View {
        Button { isPickingGym = true } label: {
            HStack(spacing: 8) {
                Image(systemName: "mappin.and.ellipse")
                    .foregroundStyle(SettColor.heroCyan).font(.caption)
                Text(defaultGymName ?? "No default location")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(defaultGymName == nil ? SettColor.ash : SettColor.bone)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(SettColor.iron)
            }
            .padding(.horizontal, 12)
            .frame(height: 34)
            .background(SettColor.cardNested, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(SettColor.cardBorder, lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Default gym: \(defaultGymName ?? "not set")")
    }

    // MARK: Default rest (applies to every exercise)

    private var restControl: some View {
        HStack(spacing: 8) {
            Image(systemName: "timer").foregroundStyle(SettColor.heroCyan).font(.caption)
            Text("Default rest · applies to all")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(SettColor.ash)
            Spacer(minLength: 8)
            // Shared stepper primitive: value rolls, flanks own their haptics + clamp.
            ChamberStepControl(
                text: "\(defaultRestSeconds)s",
                onDecrement: {
                    defaultRestSeconds = max(RestTuning.range.lowerBound, defaultRestSeconds - RestTuning.step)
                },
                onIncrement: {
                    defaultRestSeconds = min(RestTuning.range.upperBound, defaultRestSeconds + RestTuning.step)
                })
        }
        .padding(.vertical, 2)
    }

    /// The app-standard ± flank (cyan outline, no fill) so the inline set-count
    /// stepper reads identically on any background — clear rows or nestedSlab.
    private func circleStepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(SettColor.heroCyan)
                .frame(width: 34, height: 34)
                .background { Circle().strokeBorder(SettColor.heroCyan.opacity(0.4), lineWidth: 1) }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Exercise row

    private var draftBlocks: [RoutineDraftBlock] {
        var blocks: [RoutineDraftBlock] = []
        for draft in drafts {
            if let group = draft.supersetGroupRaw, !group.isEmpty,
               let previousID = blocks.last?.memberIDs.first,
               let previous = drafts.first(where: { $0.id == previousID }),
               previous.supersetGroupRaw == group {
                blocks[blocks.count - 1] = RoutineDraftBlock(
                    memberIDs: blocks[blocks.count - 1].memberIDs + [draft.id])
            } else {
                blocks.append(RoutineDraftBlock(memberIDs: [draft.id]))
            }
        }
        return blocks
    }

    @ViewBuilder
    private func draftBlock(_ block: RoutineDraftBlock) -> some View {
        if block.isSuperset {
            SupersetBracketBlock {
                draftRows(block)
            }
        } else {
            draftRows(block)
                .background(Color.clear.nestedSlab(radius: 14))
        }
    }

    private func draftRows(_ block: RoutineDraftBlock) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(block.memberIDs.enumerated()), id: \.element) { offset, id in
                if let index = drafts.firstIndex(where: { $0.id == id }) {
                    exerciseRow($drafts[index])
                    if offset < block.memberIDs.count - 1 {
                        HStack(spacing: 8) {
                            Text(offset == 0 ? "A" : "B")
                            Rectangle().frame(height: 0.5)
                        }
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .foregroundStyle(SettColor.heroCyan.opacity(0.55))
                        .padding(.horizontal, 12)
                        .accessibilityHidden(true)
                    }
                }
            }
        }
    }

    private func exerciseRow(_ draft: Binding<RoutineDraftExercise>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                ExerciseIcon(name: draft.wrappedValue.name, equipment: draft.wrappedValue.equipment,
                             muscle: Muscle(rawValue: draft.wrappedValue.muscleRaw) ?? .other,
                             size: 40, color: SettColor.heroCyan)
                VStack(alignment: .leading, spacing: 2) {
                    Text(draft.wrappedValue.name)
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(SettColor.bone)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(draft.wrappedValue.equipment.rawValue.capitalized)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(SettColor.ash)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    setupLine(draft.wrappedValue)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                setCountControl(draft)
                let blockIndex = draftBlocks.firstIndex { $0.memberIDs.contains(draft.wrappedValue.id) } ?? 0
                let hasSetup = !(draft.wrappedValue.machineSetup ?? "").isEmpty
                Menu {
                    Button {
                        moveBlock(fromIndex: blockIndex, by: -1)
                    } label: { Label("Move up", systemImage: "arrow.up") }
                        .disabled(blockIndex == 0)
                    Button {
                        moveBlock(fromIndex: blockIndex, by: 1)
                    } label: { Label("Move down", systemImage: "arrow.down") }
                        .disabled(blockIndex >= draftBlocks.count - 1)
                    Divider()
                    if isLinked(draft.wrappedValue) {
                        Button {
                            unlink(draft.wrappedValue)
                        } label: { Label("Unlink superset", systemImage: "link.badge.minus") }
                    } else {
                        Button {
                            linkWithNext(draft.wrappedValue)
                        } label: { Label("Link with next", systemImage: "link.badge.plus") }
                            .disabled(!canLinkWithNext(draft.wrappedValue))
                    }
                    Button {
                        openSetup(for: draft.wrappedValue)
                    } label: {
                        Label(hasSetup ? "Edit machine setup" : "Add machine setup",
                              systemImage: "gearshape")
                    }
                    Button {
                        openRest(for: draft.wrappedValue)
                    } label: { Label("Rest time…", systemImage: "timer") }
                    Button {
                        replacingDraftID = draft.wrappedValue.id
                        isShowingExercisePicker = true
                    } label: { Label("Replace exercise", systemImage: "arrow.triangle.2.circlepath") }
                    Button(role: .destructive) { remove(draft.wrappedValue) } label: {
                        Label("Remove", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(SettColor.ash)
                        .frame(width: 26, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Exercise options")
            }
            restLine(draft.wrappedValue)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
    }

    /// Swap a block up or down the list. Linked movements always move together.
    private func moveBlock(fromIndex index: Int, by offset: Int) {
        let target = index + offset
        guard index >= 0, index < draftBlocks.count,
              target >= 0, target < draftBlocks.count else { return }
        var blocks = draftBlocks
        blocks.swapAt(index, target)
        withAnimation { applyBlockOrder(blocks) }
        Haptics.selection()
    }

    private func moveDraftBlocks(from source: IndexSet, to destination: Int) {
        var blocks = draftBlocks
        blocks.move(fromOffsets: source, toOffset: destination)
        withAnimation { applyBlockOrder(blocks) }
        Haptics.selection()
    }

    private func applyBlockOrder(_ blocks: [RoutineDraftBlock]) {
        let rows = Dictionary(uniqueKeysWithValues: drafts.map { ($0.id, $0) })
        drafts = blocks.flatMap(\.memberIDs).compactMap { rows[$0] }
    }

    // MARK: Machine setup (Exercise.instructions — what to set the machine to)

    /// Rest is primary plan data, so every row gets a dedicated, full-width readout.
    /// The effective seconds are always the largest text, with the source underneath;
    /// this remains useful when a plan inherits its routine default and avoids the old
    /// cramped equipment-line label being elided to only a timer glyph.
    private func restLine(_ draft: RoutineDraftExercise) -> some View {
        let seconds = draft.restSeconds ?? defaultRestSeconds
        let source = isLinked(draft)
            ? "SUPERSET REST"
            : (draft.restSeconds == nil ? "ROUTINE DEFAULT" : "THIS EXERCISE")
        return Button { openRest(for: draft) } label: {
            HStack(spacing: 7) {
                Image(systemName: "timer")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(SettColor.heroCyan)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(seconds) SEC REST")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundStyle(SettColor.bone)
                        .lineLimit(1)
                    Text(source)
                        .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                        .kerning(0.7)
                        .foregroundStyle(SettColor.ash)
                        .lineLimit(1)
                }
                Spacer(minLength: 3)
                Image(systemName: "chevron.right")
                    .font(.system(size: 8, weight: .heavy))
                    .foregroundStyle(SettColor.heroCyan.opacity(0.8))
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
            .background(SettColor.heroCyan.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(SettColor.heroCyan.opacity(0.28), lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Rest time, \(seconds) seconds")
        .accessibilityHint(isLinked(draft) ? "Changes rest for this superset" : "Changes rest for this exercise")
    }

    private func openRest(for draft: RoutineDraftExercise) {
        restDraftSeconds = draft.restSeconds ?? defaultRestSeconds
        restTarget = draft
    }

    /// At-a-glance setup caption under the name: the saved setup (tappable to
    /// edit) if one exists, else a quiet "Add setup" prompt. Shown for EVERY
    /// equipment type — free weights carry setup notes (grip, bench angle, stance) too.
    @ViewBuilder
    private func setupLine(_ draft: RoutineDraftExercise) -> some View {
        let setup = draft.machineSetup ?? ""
        if !setup.isEmpty {
            Button { openSetup(for: draft) } label: {
                HStack(spacing: 5) {
                    Image(systemName: "gearshape.fill").font(.system(size: 10))
                    Text(setup)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .lineLimit(1)
                }
                .foregroundStyle(SettColor.ash)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Machine setup: \(setup)")
            .accessibilityHint("Edits the machine setup")
        } else {
            Button { openSetup(for: draft) } label: {
                HStack(spacing: 5) {
                    Image(systemName: "gearshape").font(.system(size: 10))
                    Text("Add setup")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                }
                .foregroundStyle(SettColor.iron)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add machine setup")
        }
    }

    /// Resolve the catalog Exercise and hand it to the shared setup sheet.
    private func openSetup(for draft: RoutineDraftExercise) {
        guard let exercise = resolveExercise(for: draft) else { return }
        setupDraftID = draft.id
        setupTarget = exercise
    }

    /// The sheet mutated the Exercise in place; pull the fresh setup back into the
    /// draft so the row caption updates without a re-fetch on every body pass.
    private func refreshSetupMirror() {
        defer { setupDraftID = nil }
        guard let id = setupDraftID,
              let idx = drafts.firstIndex(where: { $0.id == id }),
              let exercise = resolveExercise(for: drafts[idx]) else { return }
        drafts[idx].machineSetup = exercise.instructions
    }

    private func setCountControl(_ draft: Binding<RoutineDraftExercise>) -> some View {
        HStack(spacing: 6) {
            circleStepButton("minus") {
                if draft.wrappedValue.setCount > SetTuning.range.lowerBound {
                    withAnimation(.snappy(duration: 0.15)) { draft.wrappedValue.setCount -= 1 }
                    Haptics.selection()
                }
            }
            VStack(spacing: 0) {
                Text("\(draft.wrappedValue.setCount)")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(SettColor.bone)
                    .contentTransition(.numericText(value: Double(draft.wrappedValue.setCount)))
                Text(draft.wrappedValue.setCount == 1 ? "SET" : "SETS")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .kerning(1)
                    .foregroundStyle(SettColor.iron)
            }
            .frame(minWidth: 26)
            circleStepButton("plus") {
                if draft.wrappedValue.setCount < SetTuning.range.upperBound {
                    withAnimation(.snappy(duration: 0.15)) { draft.wrappedValue.setCount += 1 }
                    Haptics.selection()
                }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(draft.wrappedValue.setCount) sets")
    }

    private var addExerciseButton: some View {
        Button {
            replacingDraftID = nil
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
        }
        .buttonStyle(.plain)
    }

    // MARK: Draft lifecycle

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var availableActivePatron: CharacterKey {
        services.progression.unlockedPatrons.contains(activeCharacter) ? activeCharacter : .vego
    }

    private func loadDraftIfNeeded() {
        guard !hasLoadedDraft else { return }
        hasLoadedDraft = true
        guard let routine else {
            defaultRestSeconds = services.settings.defaultRestSeconds
            loadedRestSeconds = defaultRestSeconds
            followsActivePatron = true
            plannedPatron = availableActivePatron
            return
        }
        name = routine.name
        daysOfWeekMask = routine.daysOfWeekMask
        domainRaw = routine.domainRaw
        followsActivePatron = routine.plannedPatron == nil
        plannedPatron = routine.plannedPatron ?? availableActivePatron
        defaultGymID = routine.defaultGymID
        defaultGymName = currentGymName(id: routine.defaultGymID,
                                        fallback: routine.defaultGymNameSnapshot)
        drafts = routine.orderedExercises.map { re in
            let catalog = catalogExercise(forID: re.exerciseID)
            return RoutineDraftExercise(
                existing: re,
                exerciseID: re.exerciseID,
                name: re.exerciseNameSnapshot,
                muscleRaw: re.muscleRaw,
                equipment: catalog?.equipment ?? .machine,
                setCount: re.plannedSetCount > 0 ? re.plannedSetCount : max(1, re.orderedPlannedSets.count),
                restSeconds: re.restSeconds,
                supersetGroupRaw: re.supersetGroupRaw,
                machineSetup: catalog?.instructions
            )
        }
        // One rest value governs a linked block. If an early/broken build persisted
        // divergent values, the first member is authoritative and Save self-heals it.
        for index in drafts.indices where index > 0 {
            if let group = drafts[index].supersetGroupRaw,
               drafts[index - 1].supersetGroupRaw == group {
                drafts[index].restSeconds = drafts[index - 1].restSeconds
            }
        }
        // The control is a broadcast tool, not a mirror of any one row — seeding it
        // from the first override (the v1 read) misrepresented mixed-rest routines.
        defaultRestSeconds = services.settings.defaultRestSeconds
        loadedRestSeconds = defaultRestSeconds
    }

    /// Gym names are live template data, unlike completed-workout snapshots. Resolve
    /// one row by identity when opening the editor instead of forcing a rename to
    /// rewrite every routine and historical workout in the store.
    private func currentGymName(id: UUID?, fallback: String?) -> String? {
        guard let id else { return fallback }
        var descriptor = FetchDescriptor<Gym>(
            predicate: #Predicate { $0.id == id && $0.deletedAt == nil }
        )
        descriptor.fetchLimit = 1
        return (try? modelContext.fetch(descriptor))?.first?.name ?? fallback
    }

    /// Fetch the catalog Exercise behind a loose `exerciseID` (equipment + machine
    /// setup live there). Returns nil if the row references a deleted exercise.
    private func catalogExercise(forID id: UUID) -> Exercise? {
        var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return (try? modelContext.fetch(descriptor))?.first
    }

    /// Picker callback: replace the flagged draft in place, else append a new one.
    private func pick(_ exercise: Exercise) {
        if let id = replacingDraftID, let idx = drafts.firstIndex(where: { $0.id == id }) {
            drafts[idx].exerciseID = exercise.id
            drafts[idx].name = exercise.name
            drafts[idx].muscleRaw = exercise.muscleRaw
            drafts[idx].equipment = exercise.equipment
            drafts[idx].machineSetup = exercise.instructions
            drafts[idx].pickedExercise = exercise
            Haptics.light()
        } else {
            drafts.append(RoutineDraftExercise(
                pickedExercise: exercise,
                exerciseID: exercise.id,
                name: exercise.name,
                muscleRaw: exercise.muscleRaw,
                equipment: exercise.equipment,
                setCount: SetTuning.defaultCount,
                machineSetup: exercise.instructions
            ))
            Haptics.light()
        }
        replacingDraftID = nil
    }

    private func block(containing draft: RoutineDraftExercise) -> RoutineDraftBlock? {
        draftBlocks.first { $0.memberIDs.contains(draft.id) }
    }

    private func isLinked(_ draft: RoutineDraftExercise) -> Bool {
        (block(containing: draft)?.memberIDs.count ?? 0) > 1
    }

    private func canLinkWithNext(_ draft: RoutineDraftExercise) -> Bool {
        guard draft.supersetGroupRaw == nil,
              let index = drafts.firstIndex(where: { $0.id == draft.id }),
              drafts.indices.contains(index + 1) else { return false }
        return drafts[index + 1].supersetGroupRaw == nil
    }

    /// v1 creates a PAIR and synchronizes only its initial set count. The two controls
    /// remain independent afterward, enabling unequal round counts by design.
    private func linkWithNext(_ draft: RoutineDraftExercise) {
        guard canLinkWithNext(draft),
              let index = drafts.firstIndex(where: { $0.id == draft.id }) else { return }
        let group = UUID().uuidString
        let sharedRest = drafts[index].restSeconds ?? drafts[index + 1].restSeconds ?? defaultRestSeconds
        withAnimation(.snappy) {
            drafts[index].supersetGroupRaw = group
            drafts[index + 1].supersetGroupRaw = group
            drafts[index + 1].setCount = drafts[index].setCount
            drafts[index].restSeconds = sharedRest
            drafts[index + 1].restSeconds = sharedRest
        }
        Haptics.medium()
    }

    private func unlink(_ draft: RoutineDraftExercise) {
        guard let group = draft.supersetGroupRaw else { return }
        withAnimation(.snappy) {
            for index in drafts.indices where drafts[index].supersetGroupRaw == group {
                drafts[index].supersetGroupRaw = nil
            }
        }
        Haptics.selection()
    }

    private func setRest(_ seconds: Int, for draft: RoutineDraftExercise) {
        let memberIDs = block(containing: draft)?.memberIDs ?? [draft.id]
        for index in drafts.indices where memberIDs.contains(drafts[index].id) {
            drafts[index].restSeconds = seconds
        }
    }

    private func restTitle(for draft: RoutineDraftExercise) -> String {
        guard let block = block(containing: draft), block.isSuperset else {
            return draft.name.uppercased()
        }
        return block.memberIDs.compactMap { id in drafts.first { $0.id == id }?.name }
            .joined(separator: " + ").uppercased()
    }

    private func remove(_ draft: RoutineDraftExercise) {
        if let block = block(containing: draft) {
            removeBlock(block)
            return
        }
        drafts.removeAll { $0.id == draft.id }
        Haptics.light()
    }

    private func removeBlock(_ block: RoutineDraftBlock) {
        let ids = Set(block.memberIDs)
        withAnimation(.snappy) { drafts.removeAll { ids.contains($0.id) } }
        Haptics.light()
    }

    // MARK: Save (the ONLY place the store is written)

    private func save() {
        let now = Date.now
        if let routine {
            routine.name = trimmedName
            routine.daysOfWeekMask = daysOfWeekMask
            routine.domainRaw = domainRaw
            routine.plannedPatron = followsActivePatron ? nil : plannedPatron
            routine.defaultGymID = defaultGymID
            routine.defaultGymNameSnapshot = defaultGymName
            reconcileExercises(into: routine, now: now)
            routine.updatedAt = now
            routine.needsPush = true
        } else {
            let created = Routine(name: trimmedName, daysOfWeekMask: daysOfWeekMask,
                                  orderIndex: nextOrderIndex(), now: now)
            created.domainRaw = domainRaw
            created.plannedPatron = followsActivePatron ? nil : plannedPatron
            created.defaultGymID = defaultGymID
            created.defaultGymNameSnapshot = defaultGymName
            modelContext.insert(created)
            for (index, draft) in drafts.enumerated() {
                guard let exercise = resolveExercise(for: draft) else { continue }
                insertRoutineExercise(from: draft, at: index, into: created,
                                      exercise: exercise, now: now)
            }
        }
        do {
            try modelContext.save()
            services.progression.invalidate(context: modelContext)
        } catch {
            assertionFailure("Failed to save routine: \(error)")
            return
        }
        Haptics.success()
        dismiss()
    }

    /// Reconcile drafts against persisted rows: mutate kept rows in place (bumping
    /// updatedAt/needsPush only when something changed), insert new, soft-delete removed.
    /// Rest precedence: a per-exercise override retuned this session wins its row;
    /// otherwise a CHANGED default-rest control floods every row ("applies to all");
    /// an untouched control preserves each exercise's own rest.
    private func reconcileExercises(into routine: Routine, now: Date) {
        let keptIDs = Set(drafts.compactMap { $0.existing?.id })
        for re in routine.orderedExercises where !keptIDs.contains(re.id) {
            re.deletedAt = now
            re.updatedAt = now
            re.needsPush = true
        }
        let restChanged = defaultRestSeconds != loadedRestSeconds
        for (index, draft) in drafts.enumerated() {
            if let existing = draft.existing {
                var changed = false
                if existing.orderIndex != index { existing.orderIndex = index; changed = true }
                // Drafts seed restSeconds from the row, so a differing value means the
                // user retuned THIS exercise — that edit outranks the global flood.
                if let override = draft.restSeconds, override != existing.restSeconds {
                    existing.restSeconds = override; changed = true
                } else if existing.restSeconds == nil || restChanged,
                          existing.restSeconds != defaultRestSeconds {
                    existing.restSeconds = defaultRestSeconds; changed = true
                }
                if existing.plannedSetCount != draft.setCount { existing.plannedSetCount = draft.setCount; changed = true }
                if existing.supersetGroupRaw != draft.supersetGroupRaw {
                    existing.supersetGroupRaw = draft.supersetGroupRaw; changed = true
                }
                if existing.exerciseID != draft.exerciseID {
                    existing.exerciseID = draft.exerciseID
                    existing.exerciseNameSnapshot = draft.name
                    existing.muscleRaw = draft.muscleRaw
                    changed = true
                }
                // Retire any legacy per-set target rows — routines no longer use them.
                for planned in existing.orderedPlannedSets {
                    planned.deletedAt = now; planned.updatedAt = now; planned.needsPush = true
                }
                if changed { existing.updatedAt = now; existing.needsPush = true }
            } else if let exercise = resolveExercise(for: draft) {
                insertRoutineExercise(from: draft, at: index, into: routine,
                                      exercise: exercise, now: now)
            }
        }
    }

    private func insertRoutineExercise(from draft: RoutineDraftExercise, at index: Int,
                                       into routine: Routine, exercise: Exercise, now: Date) {
        let re = RoutineExercise(orderIndex: index, exercise: exercise,
                                 setCount: draft.setCount, now: now)
        re.restSeconds = draft.restSeconds ?? defaultRestSeconds
        re.supersetGroupRaw = draft.supersetGroupRaw
        re.routine = routine
        modelContext.insert(re)
    }

    private func resolveExercise(for draft: RoutineDraftExercise) -> Exercise? {
        if let picked = draft.pickedExercise { return picked }
        let id = draft.exerciseID
        var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return (try? modelContext.fetch(descriptor))?.first
    }

    private func nextOrderIndex() -> Int {
        let descriptor = FetchDescriptor<Routine>()
        let routines = (try? modelContext.fetch(descriptor)) ?? []
        return (routines.map(\.orderIndex).max() ?? -1) + 1
    }
}
