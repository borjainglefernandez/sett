import SwiftUI
import Charts
import SwiftData
import SettCore

/// Card 4 — Sleep × Lifts: scatter of last night's sleep score against
/// each finished workout's session volume (display unit), with an inline
/// least-squares fit line. Teaser copy until ten paired points exist.
struct SleepImpactCard: View {
    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext
    let setSamples: [SetSample]
    let workoutSamples: [WorkoutSample]
    let sleepDays: [SleepDay]
    let unit: WeightUnit
    let calendar: Calendar

    /// Scrub position (a sleep score on the X axis) — snaps to the nearest workout dot.
    @State private var selectedScore: Double?
    /// Manual lab reading — the no-ring path to sleep data (and to Luma).
    @State private var isLoggingSleep = false

    private struct PairedPoint: Identifiable {
        let id: UUID          // workout id
        let sleepScore: Int
        let volume: Double
    }

    /// Each finished workout paired with the sleep score of its morning
    /// (`dateKey` of the workout's start day — the night that ended then).
    private var points: [PairedPoint] {
        var volumeByWorkout: [UUID: Int] = [:]
        for sample in setSamples where !sample.isWarmup {
            volumeByWorkout[sample.workoutID, default: 0] += sample.weightGrams * sample.reps
        }
        var scoreByDateKey: [Int: Int] = [:]
        for day in sleepDays {
            if let score = day.sleepScore { scoreByDateKey[day.dateKey] = score }
        }
        return workoutSamples.compactMap { workout in
            guard let score = scoreByDateKey[calendar.dateKey(for: workout.startedAt)],
                  let volumeGrams = volumeByWorkout[workout.id], volumeGrams > 0
            else { return nil }
            return PairedPoint(id: workout.id, sleepScore: score,
                               volume: Double(volumeGrams) / unit.gramsPerUnit)
        }
    }

    /// Least-squares fit y = slope·x + intercept, returned as its two endpoints.
    private func fitLine(for points: [PairedPoint]) -> [(x: Double, y: Double)]? {
        let n = Double(points.count)
        guard n >= 2 else { return nil }
        let xs = points.map { Double($0.sleepScore) }
        let ys = points.map(\.volume)
        let sumX = xs.reduce(0, +)
        let sumY = ys.reduce(0, +)
        let sumXY = zip(xs, ys).reduce(0) { $0 + $1.0 * $1.1 }
        let sumX2 = xs.reduce(0) { $0 + $1 * $1 }
        let denominator = n * sumX2 - sumX * sumX
        guard abs(denominator) > 0.0001 else { return nil }
        let slope = (n * sumXY - sumX * sumY) / denominator
        let intercept = (sumY - slope * sumX) / n
        guard let minX = xs.min(), let maxX = xs.max(), minX < maxX else { return nil }
        return [(x: minX, y: slope * minX + intercept),
                (x: maxX, y: slope * maxX + intercept)]
    }

    var body: some View {
        let points = points
        let scrubbed = nearest(to: selectedScore, in: points)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CardTitle("Sleep × Lifts", icon: "bed.double.fill")
                Spacer(minLength: 8)
                if let scrubbed {
                    readout(scrubbed)
                } else {
                    sleepActions
                }
            }
            if points.count >= 10 {
                chart(points: points, scrubbed: scrubbed)
                Text("Each dot is a workout: last night's sleep score against session volume. Drag to inspect.")
                    .font(.caption)
                    .foregroundStyle(SettColor.ash)
            } else {
                teaser(pairedCount: points.count)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
        .sheet(isPresented: $isLoggingSleep) { SleepLogSheet() }
    }

    /// Hand-log a night — same capsule voice as ChamberSheet's chrome.
    private var sleepActions: some View {
        HStack(spacing: 7) {
            if !services.healthSleep.isConnected {
                Button {
                    Task { @MainActor in
                        await services.healthSleep.requestAccessAndSync()
                        services.progression.recompute(context: modelContext)
                    }
                } label: {
                    Text("HEALTH")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .kerning(0.8)
                        .foregroundStyle(SettColor.positive)
                        .frame(minWidth: 54, minHeight: 28)
                        .background {
                            Capsule().strokeBorder(SettColor.positive.opacity(0.45), lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
                .disabled(!services.healthSleep.isAvailable
                          || services.healthSleep.status == .syncing)
                .accessibilityLabel("Connect Apple Health sleep")
            }
            logButton
        }
    }

    /// Hand-log a night — same capsule voice as ChamberSheet's chrome.
    private var logButton: some View {
        Button {
            isLoggingSleep = true
        } label: {
            Text("LOG")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .kerning(1)
                .foregroundStyle(SettColor.heroCyan)
                .frame(minWidth: 44, minHeight: 28)
                .background { Capsule().strokeBorder(SettColor.heroCyan.opacity(0.4), lineWidth: 1) }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Log sleep")
    }

    /// The workout dot nearest the scrubbed sleep score — snaps the readout + rule to a
    /// real session rather than floating between dots. nil when not scrubbing.
    private func nearest(to score: Double?, in points: [PairedPoint]) -> PairedPoint? {
        guard let score, !points.isEmpty else { return nil }
        return points.min {
            abs(Double($0.sleepScore) - score) < abs(Double($1.sleepScore) - score)
        }
    }

    /// The scrubbed dot's sleep score + session volume, shown beside the title.
    private func readout(_ point: PairedPoint) -> some View {
        HStack(spacing: 6) {
            Text("sleep \(point.sleepScore)")
                .foregroundStyle(SettColor.ash)
            Text("\(Int(point.volume.rounded()).formatted()) \(unit.symbol)")
                .foregroundStyle(SettColor.bone)
                .monospacedDigit()
        }
        .font(.system(size: 11, weight: .semibold, design: .monospaced))
        .transition(.opacity)
    }

    private func teaser(pairedCount: Int) -> some View {
        // No ring required: the LOG button writes the same nights a sync would.
        Text(sleepDays.isEmpty
             ? "Connect Apple Health to count automatic recovery nights. Log a sleep score by hand to build this correlation chart."
             : "\(pairedCount) of 10 paired nights logged — the correlation chart unlocks at 10.")
            .font(.subheadline)
            .foregroundStyle(SettColor.ash)
    }

    private func chart(points: [PairedPoint], scrubbed: PairedPoint?) -> some View {
        Chart {
            ForEach(points) { point in
                let isPicked = scrubbed?.id == point.id
                PointMark(x: .value("Sleep score", Double(point.sleepScore)),
                          y: .value("Volume", point.volume))
                    .foregroundStyle(SettColor.heroCyan.opacity(
                        isPicked ? 1 : (scrubbed == nil ? 0.65 : 0.28)))
                    // Kit dot sizes: the standard scatter dot (28), swelling to the
                    // kit's emphasized-endpoint size for the scrubbed "you are here".
                    .symbolSize(isPicked ? SettChart.endpointSize : 28)
            }
            if let fit = fitLine(for: points) {
                ForEach(Array(fit.enumerated()), id: \.offset) { entry in
                    LineMark(x: .value("Sleep score", entry.element.x),
                             y: .value("Volume", entry.element.y))
                        .foregroundStyle(SettColor.ash.opacity(0.8))
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 4]))
                }
            }
            if let scrubbed {
                RuleMark(x: .value("Sleep score", Double(scrubbed.sleepScore)))
                    .foregroundStyle(SettColor.ash.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
        }
        .chartXSelection(value: $selectedScore)
        .chartXScale(domain: .automatic(includesZero: false))
        .chartXAxisLabel("sleep score")
        .chartYAxisLabel(unit.symbol)
        // Was shipping Charts' stock axis chrome — bring it into the chamber voice.
        .scouterChart(xCount: 4, yCount: 4)
        .frame(height: 220)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sleep versus lifts")
        .accessibilityValue(accessibilitySummary(for: points))
    }

    /// A spoken summary of the scatter so VoiceOver isn't handed an empty chart.
    private func accessibilitySummary(for points: [PairedPoint]) -> String {
        let trend: String
        if let fit = fitLine(for: points) {
            trend = fit[1].y > fit[0].y ? "trending up"
                  : fit[1].y < fit[0].y ? "trending down" : "flat"
        } else {
            trend = "no clear trend"
        }
        return "\(points.count) workouts plotted, \(trend) with sleep score."
    }
}
