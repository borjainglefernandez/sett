import SwiftUI
import SwiftData
import Charts
import SettCore

/// Bodyweight card — last 90 days of standalone entries as a smoothed cyan line
/// (kit area + endpoint spec), latest value as the headline, min/max in the
/// footnote. Tap to open the full entry list (edit or delete individual weigh-ins).
struct BodyweightCard: View {
    let entries: [BodyweightEntry]
    let unit: WeightUnit

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// One-time on-appear grow: the line plots at zero until this flips.
    @State private var revealed = false
    @State private var isShowingEntries = false
    /// The window the chart covers — 90 days by default, up to all-time.
    @State private var range: BodyweightRange = .d90

    /// Which window the chart shows. `days == nil` ⇒ every weigh-in ever.
    enum BodyweightRange: String, CaseIterable, Identifiable {
        case d90, y1, all
        var id: String { rawValue }
        var days: Int? { switch self { case .d90: 90; case .y1: 365; case .all: nil } }
        var chip: String { switch self { case .d90: "90D"; case .y1: "1Y"; case .all: "ALL" } }
        var spoken: String { switch self { case .d90: "last 90 days"; case .y1: "last year"; case .all: "all time" } }
    }

    /// Entries inside the selected window, oldest first (chart order).
    private var recent: [BodyweightEntry] {
        let live = entries.filter { $0.deletedAt == nil }
        let windowed: [BodyweightEntry]
        if let days = range.days, let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: .now) {
            windowed = live.filter { $0.loggedAt >= cutoff }
        } else {
            windowed = live
        }
        return windowed.sorted { $0.loggedAt < $1.loggedAt }
    }

    var body: some View {
        let recent = recent
        VStack(alignment: .leading, spacing: 12) {
            // Title + range switcher live OUTSIDE the tap area, so picking a window
            // never also opens the entry list.
            HStack {
                CardTitle("Bodyweight")
                Spacer()
                rangePicker
            }
            Button {
                isShowingEntries = true
            } label: {
                chartStats(recent)
            }
            .buttonStyle(PressableSlabStyle(haptic: .light))
            .accessibilityHint("Opens the bodyweight entry list")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
        .onAppear {
            if reduceMotion {
                revealed = true
            } else {
                withAnimation(.snappy) { revealed = true }
            }
        }
        .sheet(isPresented: $isShowingEntries) {
            BodyweightEntriesSheet(unit: unit)
        }
    }

    /// The compact 90D / 1Y / ALL window switcher.
    private var rangePicker: some View {
        HStack(spacing: 4) {
            ForEach(BodyweightRange.allCases) { option in
                Button {
                    withAnimation(.snappy) { range = option }
                    Haptics.selection()
                } label: {
                    Text(option.chip)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(range == option ? SettColor.etch : SettColor.ash)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(range == option ? AnyShapeStyle(SettColor.heroCyan)
                                                    : AnyShapeStyle(SettColor.cardNested),
                                    in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.spoken)
                .accessibilityAddTraits(range == option ? [.isSelected] : [])
            }
        }
    }

    private func chartStats(_ recent: [BodyweightEntry]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let latest = recent.last {
                Text(BodyweightFormat.valueWithUnit(grams: latest.weightGrams, unit: unit))
                    .font(.title2.bold())
                    .monospacedDigit()
                    .foregroundStyle(SettColor.bone)
                // The y-domain floats (bodyweight never nears zero), so the area is
                // bounded to the domain FLOOR — an AreaMark's default y=0 baseline
                // sits far below the visible range and floods past the card. Reveal
                // is a fade, since a grow-from-zero would start off-domain.
                let domain = yDomain(recent)
                Chart {
                    ForEach(recent) { entry in
                        let y = displayValue(entry.weightGrams)
                        AreaMark(x: .value("Date", entry.loggedAt),
                                 yStart: .value("Base", domain.lowerBound),
                                 yEnd: .value("Weight", y))
                            .foregroundStyle(SettChart.areaFill())
                            .interpolationMethod(SettChart.interpolation)
                        LineMark(x: .value("Date", entry.loggedAt), y: .value("Weight", y))
                            .foregroundStyle(SettColor.heroCyan)
                            .lineStyle(SettChart.lineStroke)
                            .interpolationMethod(SettChart.interpolation)
                    }
                    // ONE endpoint dot — "you are here" — never per-point symbols.
                    if let last = recent.last {
                        PointMark(x: .value("Date", last.loggedAt),
                                  y: .value("Weight", displayValue(last.weightGrams)))
                            .foregroundStyle(SettColor.heroCyan)
                            .symbolSize(28)
                    }
                }
                .chartYScale(domain: domain)
                .frame(height: 140)
                .scouterChart(xCount: 4, yCount: 4)
                .opacity(revealed ? 1 : 0)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Bodyweight, \(range.spoken)")
                .accessibilityValue(accessibilitySummary(recent, latest: latest))
                if let footnote = minMaxFootnote(recent) {
                    Text(footnote)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(SettColor.ash)
                }
            } else {
                Text("Log your bodyweight from Home")
                    .font(.subheadline)
                    .foregroundStyle(SettColor.ash)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 32)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    /// Spoken chart summary — latest weight + net change over the window (Charts give
    /// VoiceOver nothing on their own).
    private func accessibilitySummary(_ entries: [BodyweightEntry], latest: BodyweightEntry) -> String {
        let now = BodyweightFormat.valueWithUnit(grams: latest.weightGrams, unit: unit)
        guard let first = entries.first, first.id != latest.id else { return "\(now), one entry" }
        let deltaGrams = latest.weightGrams - first.weightGrams
        let dir = deltaGrams > 0 ? "up" : (deltaGrams < 0 ? "down" : "no change")
        let deltaText = BodyweightFormat.value(grams: abs(deltaGrams), unit: unit)
        return deltaGrams == 0 ? "\(now), \(dir) over the \(range.spoken)"
            : "\(now), \(dir) \(deltaText) \(unit.symbol) over the \(range.spoken)"
    }

    private func displayValue(_ grams: Int) -> Double {
        Double(grams) / unit.gramsPerUnit
    }

    private func yDomain(_ entries: [BodyweightEntry]) -> ClosedRange<Double> {
        let values = entries.map { displayValue($0.weightGrams) }
        guard let low = values.min(), let high = values.max() else { return 0...1 }
        let pad = max(0.5, (high - low) * 0.15)
        return (low - pad)...(high + pad)
    }

    private func minMaxFootnote(_ entries: [BodyweightEntry]) -> String? {
        let values = entries.map(\.weightGrams)
        guard let low = values.min(), let high = values.max() else { return nil }
        let lowText = BodyweightFormat.value(grams: low, unit: unit)
        let highText = BodyweightFormat.value(grams: high, unit: unit)
        return "min \(lowText) · max \(highText) \(unit.symbol)"
    }
}

// MARK: - Entries sheet (every weigh-in, editable)

/// The full bodyweight ledger: newest-first rows ("182.4 lb · Jul 12"),
/// swipe-left soft-deletes, tap re-opens the quick logger prefilled for editing.
/// Queries its own entries so deletes and edits refresh the list live.
private struct BodyweightEntriesSheet: View {
    let unit: WeightUnit

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(AppServices.self) private var services

    @Query private var entries: [BodyweightEntry]
    @State private var editingEntry: BodyweightEntry?

    init(unit: WeightUnit) {
        self.unit = unit
        let filter = #Predicate<BodyweightEntry> { $0.deletedAt == nil }
        _entries = Query(filter: filter,
                         sort: [SortDescriptor(\BodyweightEntry.loggedAt, order: .reverse)])
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(entries) { entry in
                    row(entry)
                        .listRowBackground(SettColor.card)
                }
                .onDelete(perform: delete)
            }
            .scrollContentBackground(.hidden)
            .dungeonBackground()
            .navigationTitle("Bodyweight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(item: $editingEntry) { entry in
                BodyweightLogSheet(latest: nil, editing: entry)
            }
        }
    }

    private func row(_ entry: BodyweightEntry) -> some View {
        Button {
            editingEntry = entry
        } label: {
            HStack {
                Text(BodyweightFormat.valueWithUnit(grams: entry.weightGrams, unit: unit))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(SettColor.bone)
                Text("· \(entry.loggedAt.formatted(.dateTime.month(.abbreviated).day()))")
                    .font(.subheadline)
                    .foregroundStyle(SettColor.ash)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(SettColor.iron)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Edits this entry")
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            let entry = entries[index]
            entry.deletedAt = .now
            entry.updatedAt = .now
            entry.needsPush = true
        }
        do {
            try modelContext.save()
            services.progression.invalidate(context: modelContext)
        } catch {
            assertionFailure("Failed to delete bodyweight: \(error)")
        }
        Haptics.light()
    }
}
