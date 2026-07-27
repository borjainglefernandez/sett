import SwiftUI
import SwiftData
import SettCore

// MARK: - Weekly volume vs. the hypertrophy landmarks (the prescriptive lens)

/// This ISO week's hard-set count per muscle group, laid against the evidence-based
/// weekly landmarks from SettCore's `VolumeLandmarks` (floor = least volume that
/// grows, sweet spot = best return per set, ceiling = the recovery line). It leads
/// the Volume section because it answers the question the descriptive tonnage
/// charts can't: "is this enough — and is it too much?".
///
/// Zone ink is deliberately non-toxic: under the floor is quiet ash (a light week
/// is never shamed), the sweet spot is the only green, and PAST the ceiling stays
/// bone with a small ash "recovery" eyebrow — guidance, never alarm. No red
/// appears anywhere on this card.
struct VolumeLandmarksCard: View {
    let samples: [SetSample]
    /// The W/M/Y lens. `.week` shows this ISO week's raw counts; `.month`/`.year`
    /// show the period TOTAL, with the weekly landmark bands scaled up to the window
    /// (weekly landmark × weeks elapsed) so the volume and its target are normalized
    /// to the same time period.
    let period: Period
    let calendar: Calendar
    /// Planned hard sets still coming from this week's remaining scheduled workouts,
    /// per muscle — the `.week` view ghosts these past each logged bar. Empty in
    /// `.month`/`.year` (the caller passes `[:]`), so no ghost renders there.
    var projectedRemaining: [Muscle: Int] = [:]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext
    /// One-time on-appear grow: bars render at zero width until this flips.
    @State private var revealed = false
    @State private var showingExplainer = false

    // MARK: Rows

    private struct GroupRow: Identifiable {
        let muscle: Muscle
        let sets: Int
        /// Planned-but-not-yet-logged sets still scheduled this week (`.week` only).
        let projected: Int
        let landmarks: VolumeLandmarks?
        let isTracked: Bool
        var id: Muscle { muscle }
    }

    /// Where a week's count sits relative to the landmarks. Naming follows the
    /// non-toxic read: nothing below the floor is a "failure" state.
    private enum Zone {
        case rest        // zero sets — row stays visible but dimmed, a quiet gap
        case belowFloor  // some work, under the growth floor — ash, never shamed
        case building    // floor…sweet spot: a growing dose
        case sweet       // the growth zone — the card's only green
        case tapering    // sweet spot…ceiling: fine, returns thinning
        case pastCeiling // beyond the recovery ceiling — bone + ash eyebrow, no red
        case unmapped    // no landmarks (.other, legacy .legs strays)
    }

    /// The calendar window the counts cover, derived from the period exactly like
    /// `MuscleBalanceCard` — week → `.weekOfYear`, month → `.month`, year → `.year`.
    private var interval: DateInterval? {
        let component: Calendar.Component = switch period {
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
        return calendar.dateInterval(of: component, for: .now)
    }

    /// The ten landmark groups in `volumeGroups` order (fixed, prescriptive — this
    /// card never re-sorts by count), plus any landmark-less stray that actually
    /// holds sets this period (.other, un-migrated legacy .legs): hiding logged work
    /// would undercut the card's honesty, but at zero sets those rows just vanish.
    ///
    /// Counts come through `WeeklyHardSets.byMuscleTotal` — the PERIOD TOTAL (this
    /// week's exact numbers on `.week`; the whole window's total on `.month`/`.year`,
    /// including the fractional secondary-muscle credit). To keep the weekly
    /// MEV/MAV/MRV bands meaningful over a longer window, the landmarks are SCALED by
    /// the weeks elapsed in the period, so a month reads as "this month's volume vs a
    /// month-sized target". The projection is week-only and layers on the logged count.
    private var rows: [GroupRow] {
        let counts: [Muscle: Int] = interval.map {
            WeeklyHardSets.byMuscleTotal(samples: samples, interval: $0, calendar: calendar)
        } ?? [:]
        let weeks = weeksInPeriod
        // Projection only rides the week lens; longer windows pass `[:]` anyway.
        let projected = period == .week ? projectedRemaining : [:]
        let tracked = services.settings.trackedMuscleGroups
        var rows = Muscle.volumeGroups.filter(tracked.contains).map {
            GroupRow(muscle: $0, sets: counts[$0] ?? 0, projected: projected[$0] ?? 0,
                     landmarks: VolumeLandmarks.landmarks(for: $0).map { scaled($0, by: weeks) },
                     isTracked: true)
        }
        // Work is never hidden: an opted-out group with logged effective volume stays
        // visible in a quiet second block, but leaves the growth-zone denominator.
        rows += Muscle.volumeGroups.filter { !tracked.contains($0) && (counts[$0] ?? 0) > 0 }.map {
            GroupRow(muscle: $0, sets: counts[$0] ?? 0, projected: 0,
                     landmarks: VolumeLandmarks.landmarks(for: $0).map { scaled($0, by: weeks) },
                     isTracked: false)
        }
        for muscle in Muscle.allCases where VolumeLandmarks.landmarks(for: muscle) == nil {
            let sets = counts[muscle] ?? 0
            let proj = projected[muscle] ?? 0
            if sets > 0 || proj > 0 {
                rows.append(GroupRow(muscle: muscle, sets: sets, projected: proj,
                                     landmarks: nil, isTracked: false))
            }
        }
        return rows
    }

    /// Weeks elapsed in the current period (1 for `.week`) — the multiplier that
    /// scales the weekly landmark bands up to the window, so a month/year total is
    /// judged against a month/year-sized target. ELAPSED, not full-calendar, weeks:
    /// mid-period the bands track how much of the window has actually passed, so the
    /// read stays "are you on pace" rather than "you're behind a full month".
    private var weeksInPeriod: Double {
        switch period {
        case .week: return 1
        case .month, .year:
            guard let interval else { return 1 }
            let elapsed = min(Date.now, interval.end).timeIntervalSince(interval.start)
            return max(1, (elapsed / (7 * 24 * 3600)).rounded())
        }
    }

    /// The weekly landmarks scaled up by `weeks` (rounded) — used verbatim by the
    /// bands, ticks, count label and zone logic, so those four can never disagree.
    private func scaled(_ marks: VolumeLandmarks, by weeks: Double) -> VolumeLandmarks {
        guard weeks > 1 else { return marks }
        func up(_ value: Int) -> Int { Int((Double(value) * weeks).rounded()) }
        return VolumeLandmarks(floor: up(marks.floor), sweetLow: up(marks.sweetLow),
                               sweetHigh: up(marks.sweetHigh), ceiling: up(marks.ceiling),
                               maintenance: up(marks.maintenance))
    }

    /// Any projected sets to show at all — gates the legend and (per row) the ghost.
    private var hasProjection: Bool {
        period == .week && projectedRemaining.values.contains { $0 > 0 }
    }

    /// The period register above the bars: the exact ISO week range on `.week`,
    /// the month name on `.month`, the year on `.year` — always from the SAME
    /// calendar+now the counts read, so the label and the numbers can't drift.
    /// It also keeps this card from being confused with the multi-week Volume
    /// chart below it. POSIX locale: a mono eyebrow label, not prose.
    private var windowLabel: String {
        switch period {
        case .week: return weekWindowLabel
        case .month: return periodNameLabel("MMMM yyyy")
        case .year: return periodNameLabel("yyyy")
        }
    }

    /// "MON 20 - SUN 26 JUL" — the exact ISO week the counts cover. The month
    /// appears once when the week stays inside it, on both ends when the week
    /// straddles a boundary ("MON 29 JUN - SUN 5 JUL").
    private var weekWindowLabel: String {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: .now),
              let last = calendar.date(byAdding: .day, value: 6, to: week.start)
        else { return "" }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let sameMonth = calendar.isDate(week.start, equalTo: last, toGranularity: .month)
        formatter.dateFormat = sameMonth ? "EEE d" : "EEE d MMM"
        let start = formatter.string(from: week.start)
        formatter.dateFormat = "EEE d MMM"
        let end = formatter.string(from: last)
        return (start + " - " + end).uppercased()
    }

    /// The month/year label ("JULY 2026" / "2026"), formatted from `.now` in the
    /// same calendar so it names exactly the `.month`/`.year` interval the counts
    /// cover — a period TOTAL, which the eyebrow spells out alongside it.
    private func periodNameLabel(_ format: String) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        return formatter.string(from: .now).uppercased()
    }

    /// The eyebrow tag: every lens is a hard-set TOTAL for its window; the bands
    /// scale to match, so a month is judged against a month-sized target.
    private var eyebrowText: String {
        switch period {
        case .week: "HARD SETS · THIS WEEK"
        case .month: "HARD SETS · THIS MONTH"
        case .year: "HARD SETS · THIS YEAR"
        }
    }

    /// The card title, period-aware so a month/year total isn't labelled "Weekly".
    private var titleText: String {
        switch period {
        case .week: "Weekly volume"
        case .month: "Monthly volume"
        case .year: "Yearly volume"
        }
    }

    // MARK: Body

    var body: some View {
        let rows = rows
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    CardTitle(titleText)
                    HStack(spacing: 5) {
                        Eyebrow(eyebrowText)
                        // (i) → the landmarks manual, discoverable right where the
                        // bands raise the question.
                        Button { showingExplainer = true } label: {
                            Image(systemName: "info.circle")
                                .font(.caption2)
                                .foregroundStyle(SettColor.ash)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("What the volume landmarks mean")
                    }
                }
                // The window, spelled out: this card is THIS period only, so it
                // can never be confused with the multi-week Volume chart that
                // follows it in the section.
                Text(windowLabel)
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .kerning(1)
                    .foregroundStyle(SettColor.iron)
            }
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if !row.isTracked && (index == 0 || rows[index - 1].isTracked) {
                        HStack(spacing: 8) {
                            Rectangle().fill(SettColor.cardBorder).frame(height: 1)
                            Text("NOT TRACKED")
                                .font(.system(size: 8, weight: .bold, design: .monospaced))
                                .kerning(1)
                                .foregroundStyle(SettColor.iron)
                            Rectangle().fill(SettColor.cardBorder).frame(height: 1)
                        }
                        .accessibilityHidden(true)
                    }
                    groupRow(row, index: index)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilitySummary(rows))
            // Only appears when the plan actually projects sets still to come this
            // week — the swatch mirrors the ghost's translucent ki so the legend
            // reads as the mark it names.
            if hasProjection {
                HStack(spacing: 6) {
                    Capsule()
                        .fill(SettColor.heroCyan.opacity(0.28))
                        .frame(width: 14, height: 4)
                    Text("PROJECTED FROM PLAN")
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .kerning(1)
                        .foregroundStyle(SettColor.ash)
                }
                .accessibilityHidden(true)
            }
            Text(footerText(rows))
                .font(.footnote)
                .foregroundStyle(SettColor.ash)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .settCard()
        .onAppear { revealed = true }   // bar .animation drives the stagger; RM = direct
        .sheet(isPresented: $showingExplainer) {
            VolumeLandmarksExplainer()
        }
    }

    // MARK: One group row — mono chip · banded track · mono count

    private func groupRow(_ row: GroupRow, index: Int) -> some View {
        let zone = zone(for: row)
        return VStack(alignment: .trailing, spacing: 3) {
            HStack(alignment: .top, spacing: 10) {
                Text(row.muscle.shortLabel)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .kerning(1)
                    .foregroundStyle(SettColor.ash)
                    .frame(width: 76, alignment: .leading)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                VStack(alignment: .leading, spacing: 1) {
                    track(row, index: index)
                        .frame(height: 10)
                    thresholdTicks(row)
                }
                countLabel(row, zone: zone)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: 60, alignment: .trailing)
            }
            if zone == .pastCeiling {
                // Recovery guidance in the quiet register — ash eyebrow, no alarm.
                Text("PAST RECOVERY CEILING")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .kerning(1)
                    .foregroundStyle(SettColor.ash)
            }
        }
        // Zero-set groups the user has landmarks for stay on the card at reduced
        // opacity: the gap is visible, but quiet — never a red flag.
        .opacity(zone == .rest ? 0.45 : 1)
        .opacity(row.isTracked ? 1 : 0.38)
        .frame(minHeight: 16)
        .contextMenu {
            if row.isTracked, Muscle.volumeGroups.contains(row.muscle) {
                Button {
                    if services.settings.setMuscle(row.muscle, tracked: false) == nil {
                        services.progression.invalidate(context: modelContext)
                        Haptics.selection()
                    }
                } label: {
                    Label("Stop tracking \(row.muscle.displayName.lowercased())",
                          systemImage: "eye.slash")
                }
                .disabled(!services.settings.canStopTracking(row.muscle))
            }
        }
    }

    /// The banded track: cardNested base, an iron floor→ceiling band (structure,
    /// not signal), the sweet spot as the only green — a FILL, so green never
    /// claims the user's number unless the count itself lands inside — and the
    /// week's bar in ki cyan riding thinner over the bands.
    private func track(_ row: GroupRow, index: Int) -> some View {
        GeometryReader { geo in
            let width = geo.size.width
            let domain = domainMax(row)
            ZStack(alignment: .leading) {
                Capsule().fill(SettColor.cardNested)
                if let marks = row.landmarks {
                    band(from: marks.floor, to: marks.ceiling, domain: domain,
                         width: width, color: SettColor.iron.opacity(0.22))
                    band(from: marks.sweetLow, to: marks.sweetHigh, domain: domain,
                         width: width, color: SettColor.positive.opacity(0.18))
                }
                // Projected-from-plan ghost: a translucent ki capsule reaching to
                // logged + remaining-planned, drawn UNDER the solid bar so only the
                // still-to-come tail shows. Week view only, and only when the plan
                // has sets left — a fully-logged week shows no ghost. (Behind ⇒ the
                // solid count always stays the brighter, truthful mark.)
                if hasProjection, row.projected > 0 {
                    let reach = Double(row.sets + row.projected)
                    Capsule()
                        .fill(SettColor.heroCyan.opacity(0.28))
                        .frame(width: width * CGFloat(reach / domain) * (revealed ? 1 : 0),
                               height: 4)
                        .animation(reduceMotion ? nil : Animation.snappy.delay(Double(index) * 0.04),
                                   value: revealed)
                }
                Capsule()
                    // The kit's top-lit cyan gradient so the logged bar reads as one
                    // family with the section's BarMarks — same ki hue, added depth.
                    .fill(SettChart.barFill())
                    .frame(width: max(row.sets > 0 ? 3 : 0,
                                      width * CGFloat(Double(row.sets) / domain))
                                * (revealed ? 1 : 0),
                           height: 4)
                    // ~40 ms per-row stagger so the card sweeps top-down; RM = no animation.
                    .animation(reduceMotion ? nil : Animation.snappy.delay(Double(index) * 0.04),
                               value: revealed)
            }
        }
    }

    private func band(from lo: Int, to hi: Int, domain: Double,
                      width: CGFloat, color: Color) -> some View {
        let x0 = width * CGFloat(Double(lo) / domain)
        let x1 = width * CGFloat(Double(hi) / domain)
        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(color)
            .frame(width: max(x1 - x0, 2))
            .offset(x: x0)
    }

    /// The band's anatomy in numerals: the FLOOR number sits under the band's
    /// floor edge and the CEILING number under its ceiling edge (8pt iron
    /// mono), so chest reads "6 … 20" per row without opening the info sheet.
    /// Structure ink only — the ticks never take zone color, and they share
    /// `domainMax` with the bands so they can't drift off the edges they name.
    /// Landmark-less strays have no band, so no ticks.
    @ViewBuilder
    private func thresholdTicks(_ row: GroupRow) -> some View {
        if let marks = row.landmarks {
            GeometryReader { geo in
                let width = geo.size.width
                let domain = domainMax(row)
                ZStack(alignment: .topLeading) {
                    tickNumeral(marks.floor)
                        .position(x: width * CGFloat(Double(marks.floor) / domain), y: 4)
                    tickNumeral(marks.ceiling)
                        .position(x: width * CGFloat(Double(marks.ceiling) / domain), y: 4)
                }
            }
            .frame(height: 8)
        }
    }

    private func tickNumeral(_ value: Int) -> some View {
        Text("\(value)")
            .font(.system(size: 8, weight: .semibold, design: .monospaced))
            .foregroundStyle(SettColor.iron)
            .fixedSize()
    }

    /// "n / s-S" — the week's count in its zone ink against the sweet-spot
    /// range in iron ("2 / 10-16"): the done-vs-target read at the row's edge,
    /// with the range in structure ink so the user's own number keeps the
    /// color story. Strays without landmarks show the bare count.
    private func countLabel(_ row: GroupRow, zone: Zone) -> Text {
        let count = Text("\(row.sets)")
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundStyle(countInk(zone))
        guard let marks = row.landmarks else { return count }
        return count
            + Text(" / \(marks.sweetLow)-\(marks.sweetHigh)")
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(SettColor.iron)
    }

    /// Track domain: 12% headroom past the ceiling so an over-ceiling bar visibly
    /// ESCAPES the band instead of clamping flush at the edge; an extreme week
    /// stretches the domain (the band compresses, the story stays legible). The
    /// projection ghost's reach (logged + planned) is folded into the anchor too,
    /// so a big plan can't push the ghost off the end of the track.
    /// Landmark-less strays get a nominal 20-set domain for proportionality.
    private func domainMax(_ row: GroupRow) -> Double {
        let reach = row.sets + row.projected
        // Landmark-less strays get a period-scaled nominal domain (20/wk) so a
        // month/year stray keeps proportional headroom, not a flush-full week bar.
        let strayDomain = max(reach, Int((20 * weeksInPeriod).rounded()))
        let anchor = row.landmarks.map { max($0.ceiling, reach) } ?? strayDomain
        return Double(anchor) * 1.12
    }

    // MARK: Zone semantics (law-safe, non-toxic)

    private func zone(for row: GroupRow) -> Zone {
        guard let marks = row.landmarks else { return .unmapped }
        if row.sets == 0 { return .rest }
        if row.sets < marks.floor { return .belowFloor }
        if row.sets < marks.sweetLow { return .building }
        if row.sets <= marks.sweetHigh { return .sweet }
        if row.sets <= marks.ceiling { return .tapering }
        return .pastCeiling
    }

    private func countInk(_ zone: Zone) -> Color {
        switch zone {
        case .rest, .belowFloor: SettColor.ash        // quiet — under-volume is never shamed
        case .sweet: SettColor.positive               // the growth zone earns the green
        case .building, .tapering: SettColor.bone
        case .pastCeiling: SettColor.bone             // bone + the ash eyebrow; NO red
        case .unmapped: SettColor.bone
        }
    }

    // MARK: Footer + VoiceOver

    /// "6 of 10 groups in the growth zone" — the denominator is every landmark
    /// group, not just the trained ones, so the summary carries the gaps too.
    private func footerText(_ rows: [GroupRow]) -> String {
        let tracked = rows.filter(\.isTracked)
        let inZone = tracked.filter { zone(for: $0) == .sweet }.count
        return "\(inZone) of \(tracked.count) groups in the growth zone"
    }

    /// Spoken lede — matches the eyebrow so VoiceOver reads the same lens the
    /// numbers are in (raw weekly count vs. per-active-week average).
    private var spokenLede: String {
        switch period {
        case .week: "Weekly hard sets"
        case .month: "Hard sets this month"
        case .year: "Hard sets this year"
        }
    }

    /// Spoken summary — the banded bars expose nothing to VoiceOver on their own.
    private func accessibilitySummary(_ rows: [GroupRow]) -> String {
        let active = rows.filter { $0.sets > 0 }
        guard !active.isEmpty else {
            let none = period == .week ? "none logged yet this week" : "none logged yet"
            return "\(spokenLede): \(none)"
        }
        let parts = active.map { row in
            "\(row.muscle.displayName) \(row.sets)\(zonePhrase(zone(for: row)))"
                + (row.isTracked ? "" : ", not tracked")
        }
        let projectionNote = hasProjection ? " Your plan projects more sets still to come this week." : ""
        return "\(spokenLede): " + parts.joined(separator: ", ")
            + ". \(footerText(rows))." + projectionNote
    }

    private func zonePhrase(_ zone: Zone) -> String {
        switch zone {
        case .sweet: ", in the growth zone"
        case .belowFloor: ", under the growth floor"
        case .pastCeiling: ", past the recovery ceiling"
        default: ""
        }
    }
}

// MARK: - The landmarks manual (info sheet)

/// Floor / sweet spot / ceiling in sentence-case chamber voice. The whole-week
/// numbers read from SettCore's `VolumeLandmarks` constants so the prose can't
/// drift from the bands it explains (the HowPowerWorks rule).
private struct VolumeLandmarksExplainer: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Reading the bands", systemImage: "chart.bar.xaxis")
                        .font(.headline)
                        .foregroundStyle(SettColor.bone)
                    bullet("""
                        A hard set is any working set — warmups don't count. \
                        The week runs Monday to Sunday. On the Month and Year \
                        lenses the bar is the period's total and the bands scale \
                        up to match, so volume and target stay the same size.
                        """)
                    bullet("""
                        A compound also trains a secondary muscle (squats work \
                        the glutes, rows the biceps) — those earn half a set of \
                        volume credit toward the second group.
                        """)
                    bullet("""
                        The floor is the least weekly volume that reliably grows \
                        a muscle. Under it isn't failure — holding what you've \
                        built costs surprisingly little.
                        """)
                    bullet("""
                        The green band is the sweet spot — the range where most \
                        lifters get the best return per set.
                        """)
                    bullet("""
                        The ceiling is the recovery line. Past it, extra sets \
                        mostly add fatigue, not growth — pulling back is the \
                        productive move.
                        """)
                    bullet("""
                        The small numbers under each bar are that band's two \
                        edges: floor — grows · sweet spot — brightest · \
                        ceiling — recovery line.
                        """)
                    bullet("""
                        Across all groups, most lifters land between \
                        \(VolumeLandmarks.weeklyTotalRange.lowerBound) and \
                        \(VolumeLandmarks.weeklyTotalRange.upperBound) total hard \
                        sets a week, and about \(VolumeLandmarks.perSessionMax) per \
                        muscle in a single session is the useful max.
                        """)
                    footnote("""
                        Ranges from the hypertrophy literature — Schoenfeld, \
                        Baz-Valle, RP landmarks.
                        """)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .settCard()
                .padding(16)
            }
            .dungeonBackground()
            .navigationTitle("Volume landmarks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("·")
                .font(.headline)
                .foregroundStyle(SettColor.heroCyan)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(SettColor.bone)
        }
    }

    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(SettColor.ash)
    }
}
