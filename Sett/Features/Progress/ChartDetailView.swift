import SwiftUI
import SwiftData
import Charts
import SettCore

/// Full-screen e1RM chart for one exercise: drag-to-scrub with a `RuleMark`
/// callout (selection haptic per data point) and a gold `PointMark` on the
/// all-time max — the only gold allowed in charts.
struct ChartDetailView: View {
    let exerciseID: UUID
    let name: String

    init(exerciseID: UUID, name: String, samples: [SetSample] = []) {
        self.exerciseID = exerciseID
        self.name = name
        _samples = State(initialValue: samples)
    }

    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext

    @State private var samples: [SetSample] = []
    @State private var selectedDate: Date?

    private var unit: WeightUnit { services.settings.unit }

    private var points: [E1RMChartPoint] {
        ProgressEngine.bestE1RMSeries(samples: samples, exerciseID: exerciseID)
            .map { E1RMChartPoint(date: $0.date, value: Units.displayValue(grams: $0.e1RMGrams, unit: unit)) }
    }

    private var maxPoint: E1RMChartPoint? {
        points.max { $0.value < $1.value }
    }

    /// Nearest series point to the scrub location.
    private func scrubbed(in points: [E1RMChartPoint]) -> E1RMChartPoint? {
        guard let selectedDate, !points.isEmpty else { return nil }
        return points.min {
            abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate))
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                statsHeader
                chartCard
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .dungeonBackground()
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            // The trends card hands its already-extracted samples over; extract only
            // when deep-linked here without them (full-store re-scan is the fallback).
            if samples.isEmpty {
                samples = SampleExtractor.setSamples(context: modelContext)
            }
        }
        .onChange(of: scrubbed(in: points)?.id) { _, newValue in
            if newValue != nil { Haptics.selection() }
        }
    }

    // MARK: Header stats

    private var statsHeader: some View {
        HStack(spacing: 32) {
            VStack(alignment: .leading, spacing: 2) {
                Text(maxPoint.map { WeightText.formatted($0.value, unit: unit) } ?? "—")
                    .font(PowerFont.m())
                    .monospacedDigit()
                    .foregroundStyle(SettColor.saiyanGold)
                Text("all-time best e1RM")
                    .font(.footnote)
                    .foregroundStyle(SettColor.ash)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(points.count.formatted())
                    .font(.system(size: 26, weight: .heavy, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(SettColor.bone)
                Text("sessions")
                    .font(.footnote)
                    .foregroundStyle(SettColor.ash)
            }
            Spacer()
        }
        .settCard()
        .accessibilityElement(children: .combine)
    }

    // MARK: Chart

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Estimated 1RM per session")
                .font(.headline)
            if points.isEmpty {
                Text("Never trained. First set sets the baseline.")
                    .font(.subheadline)
                    .foregroundStyle(SettColor.ash)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                chart
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
    }

    private var chart: some View {
        let points = points
        let scrubbedPoint = scrubbed(in: points)
        // Bound the area to the data floor — the e1RM domain excludes zero, so an
        // AreaMark's default y=0 baseline would flood far below the visible range.
        let areaFloor = points.map(\.value).min() ?? 0
        return Chart {
            ForEach(points) { point in
                AreaMark(x: .value("Date", point.date),
                         yStart: .value("Base", areaFloor),
                         yEnd: .value("e1RM", point.value))
                    .foregroundStyle(SettChart.areaFill())
                    .interpolationMethod(SettChart.interpolation)
                LineMark(x: .value("Date", point.date),
                         y: .value("e1RM", point.value))
                    .foregroundStyle(SettColor.heroCyan)
                    .lineStyle(SettChart.lineStroke)
                    .interpolationMethod(SettChart.interpolation)
            }
            // Only the endpoint is dotted — "where it stands now" — never every point.
            if let last = points.last {
                PointMark(x: .value("Date", last.date),
                          y: .value("e1RM", last.value))
                    .foregroundStyle(SettColor.heroCyan)
                    .symbolSize(SettChart.endpointSize)
            }
            if let maxPoint {
                // The all-time max keeps its gold PR marker on top — the only gold in charts.
                PointMark(x: .value("Date", maxPoint.date),
                          y: .value("e1RM", maxPoint.value))
                    .foregroundStyle(SettColor.saiyanGold)
                    .symbolSize(140)
            }
            if let scrubbedPoint {
                RuleMark(x: .value("Date", scrubbedPoint.date))
                    .foregroundStyle(SettColor.ash)
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .top, spacing: 8,
                                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        callout(scrubbedPoint)
                    }
                PointMark(x: .value("Date", scrubbedPoint.date),
                          y: .value("e1RM", scrubbedPoint.value))
                    .foregroundStyle(SettColor.heroCyan)
                    .symbolSize(90)
            }
        }
        .chartXSelection(value: $selectedDate)
        .scouterChart(xCount: 4, yCount: 4)
        .chartYScale(domain: .automatic(includesZero: false))
        .frame(height: 260)
    }

    private func callout(_ point: E1RMChartPoint) -> some View {
        VStack(spacing: 2) {
            Text(point.date.formatted(date: .abbreviated, time: .omitted))
                .font(.caption2)
                .foregroundStyle(SettColor.ash)
            Text(WeightText.formatted(point.value, unit: unit))
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(SettColor.cardNested, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
