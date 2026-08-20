import SwiftUI
import SwiftData
import SettCore

/// Sheet from the Home gear (design-ux §2): units, weight increment, default
/// rest, integrations, invite a friend, about. Account rows arrive with sync.
/// Native controls (segmented, steppers, share) re-housed in the Dark Chamber:
/// dungeon backdrop, mono ash section headers, rows on the card slab.
struct SettingsView: View {
    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    /// DEBUG ceremony preview — presents a WorkoutSummaryView with a tailored mock.
    @State private var demoCeremony: WorkoutSummaryData?
    @State private var trackingGuardMessage: String?

    /// The Home design-concept switcher (five parallel front doors).
    @AppStorage(HomeConcept.storageKey) private var homeConceptRaw = HomeConcept.fusion.rawValue

    private var selectedHomeConcept: HomeConcept {
        HomeConcept(rawValue: homeConceptRaw) ?? .classic
    }

    /// 1.25 lb / 2.5 lb / 5 lb expressed in canonical grams.
    private static let standardIncrementsGrams = [567, 1134, 2268]

    var body: some View {
        @Bindable var settings = services.settings
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow("WEIGHT UNIT")
                        ChamberSegments(selection: $settings.unit,
                                        options: [(WeightUnit.lb, "lb"), (WeightUnit.kg, "kg")],
                                        compact: true)
                    }
                    .padding(.vertical, 4)
                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow("WEIGHT INCREMENT")
                        ChamberSegments(selection: $settings.incrementGrams,
                                        options: incrementOptions.map { ($0, settings.displayWeight($0)) },
                                        compact: true)
                    }
                    .padding(.vertical, 4)
                    HStack {
                        Text("Default rest")
                            .foregroundStyle(SettColor.bone)
                        Spacer()
                        ChamberStepControl(
                            text: restText,
                            onDecrement: {
                                settings.defaultRestSeconds = max(RestTuning.range.lowerBound,
                                                                  settings.defaultRestSeconds - RestTuning.step)
                            },
                            onIncrement: {
                                settings.defaultRestSeconds = min(RestTuning.range.upperBound,
                                                                  settings.defaultRestSeconds + RestTuning.step)
                            })
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow("WORKOUT VIEW")
                        ChamberSegments(selection: $settings.startsInList,
                                        options: [(false, "Scanner"), (true, "List")],
                                        compact: true)
                    }
                    .padding(.vertical, 4)
                } header: {
                    Eyebrow("UNITS")
                } footer: {
                    Text("Scanner is the full-screen scouter; List is the overview of every set.")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(SettColor.ash)
                }
                .listRowBackground(SettColor.card)
                .listRowSeparatorTint(SettColor.cardBorder)

                Section {
                    Toggle("Pause badge clocks this week", isOn: vacationWeekBinding)
                        .foregroundStyle(SettColor.bone)
                    Picker("Deload cadence", selection: deloadCadenceBinding) {
                        Text("As needed").tag(0)
                        ForEach(4...12, id: \.self) { weeks in
                            Text("Every \(weeks) weeks").tag(weeks)
                        }
                    }
                    .foregroundStyle(SettColor.bone)
                    if let nextDeloadSuggestion {
                        LabeledContent("Next suggestion", value: nextDeloadSuggestion)
                            .foregroundStyle(SettColor.bone)
                    }
                    Toggle("Mark this week as a deload", isOn: deloadWeekBinding)
                        .foregroundStyle(SettColor.bone)
                } header: {
                    Eyebrow("RECOVERY SCHEDULE")
                } footer: {
                    Text("Choose your own cadence; 6–8 weeks is only a starting suggestion. The reminder never changes past badge progress. Mark the week you actually deload. It may be fully off or lighter training, and vacation and deload remain mutually exclusive.")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(SettColor.ash)
                }
                .listRowBackground(SettColor.card)
                .listRowSeparatorTint(SettColor.cardBorder)

                Section {
                    Text("Which muscle groups do you train?")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SettColor.bone)
                    ForEach(Muscle.volumeGroups, id: \.self) { muscle in
                        Button {
                            let isTracked = settings.trackedMuscleGroups.contains(muscle)
                            if let message = settings.setMuscle(muscle, tracked: !isTracked) {
                                trackingGuardMessage = message
                                Haptics.warning()
                            } else {
                                services.progression.invalidate(context: modelContext)
                                Haptics.selection()
                            }
                        } label: {
                            HStack {
                                Text(muscle.displayName)
                                    .foregroundStyle(SettColor.bone)
                                Spacer()
                                Image(systemName: settings.trackedMuscleGroups.contains(muscle)
                                      ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(settings.trackedMuscleGroups.contains(muscle)
                                                     ? SettColor.heroCyan : SettColor.iron)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityValue(settings.trackedMuscleGroups.contains(muscle)
                                            ? "Tracked" : "Not tracked")
                    }
                } header: {
                    Eyebrow("VOLUME")
                } footer: {
                    Text("Your enabled groups shape volume, badges, and Strength Score. Disabled regions do not penalize you after the 90-day anti-toggle window; enabled strength is normalized to a six-region equivalent. Keep at least six groups, including push, pull and lower body.")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(SettColor.ash)
                }
                .listRowBackground(SettColor.card)
                .listRowSeparatorTint(SettColor.cardBorder)

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow("PHASE")
                        ChamberSegments(selection: phaseBinding,
                                        options: TrainingPhase.allCases.map { ($0, $0.title) },
                                        compact: true)
                    }
                    .padding(.vertical, 4)
                    HStack(spacing: 8) {
                        Image(systemName: settings.phase.symbolName)
                            .foregroundStyle(SettColor.heroCyan)
                        Text(settings.phase.creed)
                            .font(.system(.footnote, design: .rounded).weight(.medium))
                            .foregroundStyle(SettColor.bone)
                    }
                } header: {
                    Eyebrow("TRAINING PHASE")
                } footer: {
                    Text(phaseFooter)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(SettColor.ash)
                }
                .listRowBackground(SettColor.card)
                .listRowSeparatorTint(SettColor.cardBorder)

                Section {
                    ChamberDomainStrip(selection: Binding(
                        get: { settings.chamberBackground },
                        set: { if let value = $0 { settings.chamberBackground = value } }
                    ))
                    .listRowInsets(EdgeInsets(top: 4, leading: 14, bottom: 4, trailing: 14))
                } header: {
                    Eyebrow("DEFAULT REALM")
                } footer: {
                    Text("Your default training realm. Routines can override it.")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(SettColor.ash)
                }
                .listRowBackground(SettColor.card)
                .listRowSeparatorTint(SettColor.cardBorder)

                Section {
                    Picker("Home style", selection: $homeConceptRaw) {
                        ForEach(HomeConcept.allCases) { concept in
                            Text(concept.title).tag(concept.rawValue)
                        }
                    }
                    .foregroundStyle(SettColor.bone)
                    Text(selectedHomeConcept.pitch)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(SettColor.ash)
                } header: {
                    Eyebrow("HOME STYLE")
                } footer: {
                    Text("Five parallel takes on the front door — switch live, judge in the hand.")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(SettColor.ash)
                }
                .listRowBackground(SettColor.card)
                .listRowSeparatorTint(SettColor.cardBorder)

                Section {
                    Button {
                        Task { @MainActor in
                            await services.healthSleep.requestAccessAndSync()
                            services.progression.recompute(context: modelContext)
                        }
                    } label: {
                        HStack {
                            Label(services.healthSleep.isConnected
                                  ? "Refresh Apple Health" : "Connect Apple Health",
                                  systemImage: "heart.text.square.fill")
                            Spacer()
                            if services.healthSleep.status == .syncing {
                                ProgressView()
                            }
                        }
                    }
                    .disabled(!services.healthSleep.isAvailable
                              || services.healthSleep.status == .syncing)
                    Text(services.healthSleep.statusLabel)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(SettColor.ash)
                } header: {
                    Eyebrow("INTEGRATIONS")
                } footer: {
                    Text("Read-only. Sleep from Apple Watch or another HealthKit source is merged by night; manual logging remains available.")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(SettColor.ash)
                }
                .listRowBackground(SettColor.card)
                .listRowSeparatorTint(SettColor.cardBorder)

                // Invite codes are issued by the (not-yet-wired) backend; sharing a fake
                // CHAMBER-XXXXXX on an invite-only app is worse than nothing, so the row
                // stays hidden until real codes exist. Re-enable by restoring
                // ShareLink(item: inviteMessage) here once the backend issues codes.
                Section {
                    Label("Invites arrive with sync", systemImage: "person.badge.plus")
                        .foregroundStyle(SettColor.ash)
                } header: {
                    Eyebrow("FRIENDS")
                }
                .listRowBackground(SettColor.card)
                .listRowSeparatorTint(SettColor.cardBorder)

                #if DEBUG
                Section {
                    Button("Seed demo data") {
                        DemoData.seedIfRequested(context: modelContext)
                        services.progression.recompute(context: modelContext)
                        Haptics.success()
                    }
                } header: {
                    Eyebrow("DEBUG")
                }
                .listRowBackground(SettColor.card)
                .listRowSeparatorTint(SettColor.cardBorder)

                // Fire the ceremonies that only happen at rare moments (form ascension,
                // big-reward finishes) or on a fixed day (the weekly reading), so they
                // can be seen on demand without waiting for the real trigger.
                Section {
                    Button("Power gain") { demoCeremony = .debugMock }
                    Button("Form ascension (ceiling break)") { demoCeremony = .debugMockAscension }
                    Button("Badges + goal complete") { demoCeremony = .debugMockRewards }
                    Toggle("Force weekly reading on Home", isOn: Binding(
                        get: { UserDefaults.standard.bool(forKey: "sett.debug.forceReading") },
                        set: { UserDefaults.standard.set($0, forKey: "sett.debug.forceReading") }))
                    // Surfaces the persistent level-up banner on Home/Power (anim #2) and
                    // the Power-tab odometer roll (anim #1) without waiting for a real
                    // crossing — visit Home / Power after tapping.
                    Button("Show level-up banner (Home + Power)") {
                        // Close Settings FIRST, then arm the banner a beat later, so it
                        // mounts on the now-visible Home and its entrance animation +
                        // ember burst actually play on screen (not behind this sheet).
                        dismiss()
                        Task { @MainActor in
                            try? await Task.sleep(for: .milliseconds(450))
                            services.progression.debugForcePendingAscension()
                            Haptics.success()
                        }
                    }
                    Button("Arm Power-tab roll (rewind viewed PL)") {
                        // Rewind the viewed PL, then close Settings — open the Power tab
                        // and its odometer rolls from the rewound value up to the live PL.
                        services.progression.debugRewindLastViewedPowerLevel()
                        Haptics.selection()
                        dismiss()
                    }
                    // Barok stands in for any patron — the awakening banner reads the
                    // forced key ahead of the real derivation, so the Power tab and the
                    // summary ceremonies show it without earning a tonnage badge first.
                    // Tapping the banner acknowledges it and clears the override.
                    Button("Preview patron awakening") {
                        services.progression.debugForcedAwakening = .barok
                        Haptics.selection()
                    }
                    // Forget which awakenings were seen — already-unlocked patrons
                    // re-fire their banners on the next visit, badges untouched.
                    Button("Reset patron awakening acks") {
                        UserDefaults.standard.removeObject(forKey: "sett.patrons.acknowledged")
                        Haptics.success()
                    }
                } header: {
                    Eyebrow("DEBUG — CEREMONIES")
                } footer: {
                    Text("Weekly reading shows on Home once toggled on. Tap a ceremony to preview it; Done returns here. The level-up banner and Power roll appear when you next open Home / Power. Patron awakening previews as Barok on Power and in summaries; resetting acks re-fires banners for patrons already unlocked.")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(SettColor.ash)
                }
                .listRowBackground(SettColor.card)
                .listRowSeparatorTint(SettColor.cardBorder)
                #endif

                Section {
                    LabeledContent("Version", value: versionText)
                        .foregroundStyle(SettColor.bone)
                } header: {
                    Eyebrow("ABOUT")
                }
                .listRowBackground(SettColor.card)
                .listRowSeparatorTint(SettColor.cardBorder)
            }
            .scrollContentBackground(.hidden)
            .dungeonBackground()
            .tint(SettColor.heroCyan)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onChange(of: settings.unit) { _, newUnit in
                // Changing the unit resets the increment to that unit's default step.
                // ChamberSegments already fires the selection haptic on tap.
                settings.incrementGrams = newUnit.defaultIncrementGrams
            }
            .sheet(item: $demoCeremony) { WorkoutSummaryView(summary: $0) }
            .alert("Training groups", isPresented: Binding(
                get: { trackingGuardMessage != nil },
                set: { if !$0 { trackingGuardMessage = nil } }
            )) {
                Button("OK", role: .cancel) { trackingGuardMessage = nil }
            } message: {
                Text(trackingGuardMessage ?? "")
            }
        }
    }

    private var vacationWeekBinding: Binding<Bool> {
        Binding(
            get: { services.settings.isVacationWeek() },
            set: { declared in
                services.settings.setVacationWeek(declared)
                services.progression.invalidate(context: modelContext)
            })
    }

    private var deloadWeekBinding: Binding<Bool> {
        Binding(
            get: { services.settings.isDeloadWeek() },
            set: { declared in
                services.settings.setDeloadWeek(declared)
                services.progression.invalidate(context: modelContext)
            })
    }


    /// The standard steps, plus the current value if it isn't one of them
    /// (e.g. the 1250 g kg-default) so the picker always has a selected row.
    private var incrementOptions: [Int] {
        var options = Self.standardIncrementsGrams
        if !options.contains(services.settings.incrementGrams) {
            options.append(services.settings.incrementGrams)
            options.sort()
        }
        return options
    }

    private var restText: String {
        "\(services.settings.defaultRestSeconds) s"
    }

    private var phaseBinding: Binding<TrainingPhase> {
        Binding(
            get: { services.settings.phase },
            set: {
                // ChamberSegments already fires the selection haptic on tap.
                services.settings.trainingPhase = $0.rawValue
                services.settings.hasChosenPhase = true
                services.session.syncActiveWorkoutPhase()
            }
        )
    }

    private var deloadCadenceBinding: Binding<Int> {
        Binding(
            get: { services.settings.deloadCadenceWeeks },
            set: { services.settings.setDeloadCadenceWeeks($0) }
        )
    }

    private var nextDeloadSuggestion: String? {
        guard let date = services.settings.nextSuggestedDeloadWeekStart() else { return nil }
        let currentWeekStart = Calendar.settISO()
            .dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        let prefix = date < currentWeekStart ? "Due · " : "Week of "
        return prefix + date.formatted(.dateTime.month(.abbreviated).day())
    }

    private var phaseFooter: String {
        switch services.settings.phase {
        case .cutting: "On a cut, holding your ceiling IS the win — a small dip is the toll for getting lean, not a failure. We track pound-for-pound so relative power can still climb."
        case .bulking: "Fueled to grow — every session pushes for more. A flat set is a nudge to add a rep, not a loss."
        case .maintaining: "Holding at altitude — steady strength is the target, and the flat line is a win."
        }
    }

    private var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(version) (\(build))"
    }
}
