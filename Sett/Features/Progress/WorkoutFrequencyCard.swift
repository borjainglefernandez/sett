import SwiftUI
import Charts
import SettCore

/// Sessions card — workout count per bucket, last 8 buckets ending now, cyan bars,
/// y-axis a raw session count. Empty buckets render as zero bars so off-weeks/months
/// read as a gap in the wall rather than vanishing.
struct WorkoutFrequencyCard: View {
    let workouts: [WorkoutSample]
    let period: Period
    let calendar: Calendar

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// One-time on-appear grow: bars plot at zero until this flips.
    @State private var revealed = false

    private struct CountPoint: Identifiable {
        let id: Int          // bucket ordinal — unique within one period kind
        let label: String
        let count: Int
    }

    private var points: [CountPoint] {
        ProgressEngine.workoutCountSeries(workouts: workouts, period: period, endingAt: .now,
                                          count: 8, calendar: calendar)
            .map { entry in
                CountPoint(id: entry.bucket.ordinal,
                           label: label(for: entry.bucket),
                           count: entry.count)
            }
    }

    var body: some View {
        let points = points
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CardTitle("Workouts")
                Eyebrow("LAST 8 \(period.rawValue.uppercased())S")
            }
            Chart(points) { point in
                // Latest bucket lit; earlier ones recessed so "now" reads as the wall's edge.
                let isLatest = point.id == points.last?.id
                BarMark(x: .value("Period", point.label),
                        y: .value("Workouts", (revealed ? point.count : 0)))
                    .settBar(isLatest ? SettChart.barFill() : SettChart.barFillMuted)
                    // Every bar carries its count so the whole trend is readable at a
                    // glance, not just the latest — the newest reads brightest.
                    .annotation(position: .top, alignment: .center, spacing: 2) {
                        if point.count > 0 {
                            Text("\(point.count)")
                                .font(.system(size: 8, weight: isLatest ? .bold : .medium,
                                              design: .monospaced))
                                .foregroundStyle(isLatest ? SettColor.bone : SettColor.ash)
                                .fixedSize()
                        }
                    }
            }
            .chartXScale(domain: points.map(\.label))
            .chartYAxisLabel("sessions")
            // Categorical X shows every period; cap Y at ~4 even ticks.
            .scouterChart(yCount: 4)
            .frame(height: 180)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Workouts, last 8 \(period.rawValue)s")
            .accessibilityValue(accessibilitySummary(points))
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
    }

    /// Spoken summary — SwiftUI Charts expose no data to VoiceOver on their own.
    private func accessibilitySummary(_ points: [CountPoint]) -> String {
        guard let last = points.last, last.count > 0 || points.count > 1 else {
            return "No workouts logged yet"
        }
        let unit = last.count == 1 ? "workout" : "workouts"
        let latest = "\(last.count) \(unit) in \(last.label)"
        guard points.count > 1, let first = points.first else { return latest }
        let trend = last.count > first.count ? "up"
            : (last.count < first.count ? "down" : "flat")
        return "\(latest); trending \(trend) over the last \(points.count) \(period.rawValue)s"
    }

    private func label(for bucket: BucketKey) -> String {
        switch bucket.period {
        case .week:
            return "W\(bucket.ordinal % 100)"
        case .month:
            let index = bucket.ordinal % 100 - 1
            let symbols = calendar.shortMonthSymbols
            return symbols.indices.contains(index) ? symbols[index] : "\(bucket.ordinal % 100)"
        case .year:
            return "\(bucket.ordinal)"
        }
    }
}
