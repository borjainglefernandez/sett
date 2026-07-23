import SwiftUI
import Charts
import SettCore

/// Card 2 — total volume per bucket, last 8 buckets ending now, cyan bars,
/// y-axis in thousands of the display unit. Empty buckets render as zero bars.
struct VolumeChartCard: View {
    let samples: [SetSample]
    let period: Period
    let unit: WeightUnit
    let calendar: Calendar

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// One-time on-appear grow: bars plot at zero until this flips.
    @State private var revealed = false

    private struct VolumePoint: Identifiable {
        let id: Int          // bucket ordinal — unique within one period kind
        let label: String
        let thousands: Double
    }

    private var points: [VolumePoint] {
        ProgressEngine.volumeSeries(samples: samples, period: period, endingAt: .now,
                                    count: 8, calendar: calendar)
            .map { entry in
                VolumePoint(id: entry.bucket.ordinal,
                            label: label(for: entry.bucket),
                            thousands: Double(entry.volumeGrams) / unit.gramsPerUnit / 1000.0)
            }
    }

    var body: some View {
        let points = points
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CardTitle("Volume")
                Eyebrow("LAST 8 \(period.rawValue.uppercased())S")
            }
            Chart(points) { point in
                let isLatest = point.id == points.last?.id
                BarMark(x: .value("Period", point.label),
                        y: .value("Volume", point.thousands * (revealed ? 1 : 0)))
                    // The latest bucket reads as "now" (full cyan); earlier buckets
                    // recede, and the current value is direct-labelled above it.
                    .settBar(isLatest ? SettChart.barFill() : SettChart.barFillMuted)
                    // Every bar carries its value (in the axis's ×1,000 units) so the
                    // whole trend is readable at a glance, not just the latest — the
                    // newest reads brightest, earlier ones in quiet ash.
                    .annotation(position: .top, alignment: .center, spacing: 2) {
                        if point.thousands >= 0.5 {
                            Text("\(Int(point.thousands.rounded()))")
                                .font(.system(size: 8, weight: isLatest ? .bold : .medium,
                                              design: .monospaced))
                                .foregroundStyle(isLatest ? SettColor.bone : SettColor.ash)
                                .fixedSize()
                        }
                    }
            }
            .chartXScale(domain: points.map(\.label))
            .chartYAxisLabel("×1,000 \(unit.symbol)")
            // Categorical X shows every period; cap Y at ~4 even ticks.
            .scouterChart(yCount: 4)
            .frame(height: 180)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Volume, last 8 \(period.rawValue)s")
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
    private func accessibilitySummary(_ points: [VolumePoint]) -> String {
        guard let last = points.last, last.thousands > 0 || points.count > 1 else {
            return "No volume logged yet"
        }
        let latest = "\(Int((last.thousands * 1000).rounded()).formatted()) \(unit.symbol) in \(last.label)"
        guard points.count > 1, let first = points.first else { return latest }
        let trend = last.thousands > first.thousands ? "up"
            : (last.thousands < first.thousands ? "down" : "flat")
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
