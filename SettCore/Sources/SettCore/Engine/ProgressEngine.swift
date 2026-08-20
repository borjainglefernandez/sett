import Foundation

/// Pure net-progress math over `SetSample` value snapshots (design-client §3).
/// Strict previous-calendar-bucket semantics: WoW/MoM/YoY compare the bucket
/// containing a date against the immediately preceding calendar bucket, even
/// when that bucket is empty. Warmup sets are always excluded; callers pass
/// samples already filtered of soft-deleted rows.
public enum ProgressEngine {

    // MARK: - e1RM (Epley, reps capped at 12)

    /// Epley's rep credit stops here: past ~12 reps the linear extrapolation stops
    /// predicting a real 1RM, and uncapped reps would let light pump sets inflate
    /// PWR/PL. Extra reps still count toward the VOLUME lever (with the progression
    /// config's high-rep taper). Named so the scanner UI can explain the freeze
    /// instead of silently ignoring the dial.
    public static let e1rmRepCap = 12

    /// Epley with reps capped: `w * (1 + min(r, cap) / 30)`, rounded to Int grams.
    public static func e1RMGrams(weightGrams: Int, reps: Int) -> Int {
        e1RMGrams(weightGrams: weightGrams, reps: reps,
                  repCap: e1rmRepCap, divisor: 30)
    }

    /// Configurable Epley calculation used by the progression engine. The public
    /// two-argument overload remains the stable scanner/default contract.
    public static func e1RMGrams(weightGrams: Int, reps: Int,
                                 repCap: Int, divisor: Int) -> Int {
        let cappedReps = min(max(reps, 0), max(0, repCap))
        let safeDivisor = max(1, divisor)
        let estimate = Double(weightGrams) * (1.0 + Double(cappedReps) / Double(safeDivisor))
        return Int(estimate.rounded())
    }

    /// The exchange rate behind per-set scoring: how many grams on the bar one
    /// extra rep is worth in e1RM terms at this (weight, reps). Falls out of Epley —
    /// adding a rep raises e1RM by `w/30`, and `Δlb` of weight raises it by
    /// `Δlb·(30+r)/30`, so a rep equals `w/(30+r)` on the bar. Uses the same rep cap
    /// as `e1RMGrams`. e.g. 250 lb × 3 → ~7.6 lb per rep. This is why a set can be
    /// scored by e1RM alone: the weight↔reps trade is priced automatically.
    public static func oneRepEquivalentGrams(weightGrams: Int, reps: Int) -> Int {
        oneRepEquivalentGrams(weightGrams: weightGrams, reps: reps,
                              repCap: e1rmRepCap, divisor: 30)
    }

    public static func oneRepEquivalentGrams(weightGrams: Int, reps: Int,
                                              repCap: Int, divisor: Int) -> Int {
        let cappedReps = min(max(reps, 0), max(0, repCap))
        return Int((Double(weightGrams) / Double(max(1, divisor) + cappedReps)).rounded())
    }

    // MARK: - Buckets

    /// The strict calendar bucket containing `date` in the given calendar.
    /// Week keys use ISO-style `(yearForWeekOfYear, weekOfYear)` so the ordinal
    /// stays comparable across year rollovers (week 53 → week 1).
    public static func bucketKey(for date: Date, period: Period, calendar: Calendar) -> BucketKey {
        switch period {
        case .week:
            let c = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
            return BucketKey(period: .week, ordinal: (c.yearForWeekOfYear ?? 0) * 100 + (c.weekOfYear ?? 0))
        case .month:
            let c = calendar.dateComponents([.year, .month], from: date)
            return BucketKey(period: .month, ordinal: (c.year ?? 0) * 100 + (c.month ?? 0))
        case .year:
            let c = calendar.dateComponents([.year], from: date)
            return BucketKey(period: .year, ordinal: c.year ?? 0)
        }
    }

    /// The first calendar day of a bucket, reconstructed from its ordinal — the
    /// inverse of `bucketKey`'s encoding. Charts use it to label axes with real
    /// dates instead of bare week ordinals. Week keys rebuild the Monday of the
    /// ISO `(yearForWeekOfYear, weekOfYear)`; month/year rebuild the first day.
    /// nil when the ordinal can't form a valid date.
    public static func bucketStartDate(_ bucket: BucketKey, calendar: Calendar) -> Date? {
        switch bucket.period {
        case .week:
            var c = DateComponents()
            c.yearForWeekOfYear = bucket.ordinal / 100
            c.weekOfYear = bucket.ordinal % 100
            guard let dayInWeek = calendar.date(from: c) else { return nil }
            return calendar.dateInterval(of: .weekOfYear, for: dayInWeek)?.start
        case .month:
            var c = DateComponents()
            c.year = bucket.ordinal / 100
            c.month = bucket.ordinal % 100
            c.day = 1
            return calendar.date(from: c)
        case .year:
            var c = DateComponents()
            c.year = bucket.ordinal
            c.month = 1
            c.day = 1
            return calendar.date(from: c)
        }
    }

    private static func component(for period: Period) -> Calendar.Component {
        switch period {
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }

    /// Start of the bucket containing `date`.
    private static func bucketStart(of date: Date, period: Period, calendar: Calendar) -> Date {
        calendar.dateInterval(of: component(for: period), for: date)?.start ?? date
    }

    /// A date guaranteed to fall inside the bucket immediately preceding the
    /// one containing `date` (the last instant of it). Buckets abut exactly,
    /// so subtracting one second from the bucket start is DST-safe.
    private static func dateInPreviousBucket(of date: Date, period: Period, calendar: Calendar) -> Date {
        bucketStart(of: date, period: period, calendar: calendar).addingTimeInterval(-1)
    }

    // MARK: - Net summaries

    /// Strict previous-calendar-bucket net for one exercise (nil = all exercises).
    public static func netSummary(samples: [SetSample], exerciseID: UUID?, period: Period,
                                  containing date: Date, calendar: Calendar) -> NetSummary {
        // Casual ("off the record") sets never participate in net comparisons —
        // on either side of the bucket delta.
        let working = samples.filter { !$0.isWarmup && !$0.isCasual && (exerciseID == nil || $0.exerciseID == exerciseID) }
        return netBetweenBuckets(working, period: period, containing: date, calendar: calendar)
    }

    /// Net per exercise for the bucket containing `date`. Includes every
    /// exercise with sets in either the current or the previous bucket.
    public static func perExerciseNets(samples: [SetSample], period: Period,
                                       containing date: Date, calendar: Calendar) -> [UUID: NetSummary] {
        let currentKey = bucketKey(for: date, period: period, calendar: calendar)
        let previousDate = dateInPreviousBucket(of: date, period: period, calendar: calendar)
        let previousKey = bucketKey(for: previousDate, period: period, calendar: calendar)

        struct Totals { var reps = 0, volume = 0, count = 0 }
        var current: [UUID: Totals] = [:]
        var previous: [UUID: Totals] = [:]
        for sample in samples where !sample.isWarmup && !sample.isCasual {
            let key = bucketKey(for: sample.completedAt, period: period, calendar: calendar)
            guard key == currentKey || key == previousKey else { continue }
            var value = key == currentKey
                ? (current[sample.exerciseID] ?? Totals())
                : (previous[sample.exerciseID] ?? Totals())
            value.reps += sample.reps
            value.volume += sample.weightGrams * sample.reps
            value.count += 1
            if key == currentKey { current[sample.exerciseID] = value }
            else { previous[sample.exerciseID] = value }
        }

        var nets: [UUID: NetSummary] = [:]
        for id in Set(current.keys).union(previous.keys) {
            let lhs = current[id] ?? Totals()
            let rhs = previous[id] ?? Totals()
            nets[id] = NetSummary(reps: lhs.reps - rhs.reps,
                                  volumeGrams: lhs.volume - rhs.volume,
                                  isNew: rhs.count == 0 && lhs.count > 0)
        }
        return nets
    }

    /// Like-for-like net for an IN-PROGRESS bucket: the current bucket summed only
    /// through `asOf`, against the previous bucket summed through the same elapsed
    /// offset. A mid-bucket dashboard reads on-pace as flat/positive instead of
    /// structurally negative (three days can never "beat" seven). Strict
    /// completed-bucket comparisons stay on `netSummary`; this is the live-glance
    /// variant. `isNew` is true only when the previous bucket had no working sets
    /// up to the same point.
    public static func netToDate(samples: [SetSample], exerciseID: UUID?, period: Period,
                                 asOf: Date, calendar: Calendar) -> NetSummary {
        guard let current = calendar.dateInterval(of: component(for: period), for: asOf) else {
            return NetSummary(reps: 0, volumeGrams: 0, isNew: false)
        }
        // The same clock offset one bucket back — DST-safe via calendar arithmetic.
        let step: (Calendar.Component, Int) = switch period {
        case .week: (.weekOfYear, -1)
        case .month: (.month, -1)
        case .year: (.year, -1)
        }
        let previousAsOf = calendar.date(byAdding: step.0, value: step.1, to: asOf) ?? asOf
        let previousStart = calendar.dateInterval(of: component(for: period), for: previousAsOf)?.start
            ?? previousAsOf

        var currentReps = 0, currentVolume = 0, currentCount = 0
        var previousReps = 0, previousVolume = 0, previousCount = 0
        for sample in samples where !sample.isWarmup && !sample.isCasual
            && (exerciseID == nil || sample.exerciseID == exerciseID) {
            let at = sample.completedAt
            if at >= current.start && at <= asOf {
                currentReps += sample.reps
                currentVolume += sample.weightGrams * sample.reps
                currentCount += 1
            } else if at >= previousStart && at <= previousAsOf {
                previousReps += sample.reps
                previousVolume += sample.weightGrams * sample.reps
                previousCount += 1
            }
        }
        return NetSummary(reps: currentReps - previousReps,
                          volumeGrams: currentVolume - previousVolume,
                          isNew: previousCount == 0 && currentCount > 0)
    }

    private static func netBetweenBuckets(_ working: [SetSample], period: Period,
                                          containing date: Date, calendar: Calendar) -> NetSummary {
        let currentKey = bucketKey(for: date, period: period, calendar: calendar)
        let previousDate = dateInPreviousBucket(of: date, period: period, calendar: calendar)
        let previousKey = bucketKey(for: previousDate, period: period, calendar: calendar)

        var currentReps = 0, currentVolume = 0, currentCount = 0
        var previousReps = 0, previousVolume = 0, previousCount = 0
        for sample in working {
            let key = bucketKey(for: sample.completedAt, period: period, calendar: calendar)
            if key == currentKey {
                currentReps += sample.reps
                currentVolume += sample.weightGrams * sample.reps
                currentCount += 1
            } else if key == previousKey {
                previousReps += sample.reps
                previousVolume += sample.weightGrams * sample.reps
                previousCount += 1
            }
        }
        return NetSummary(reps: currentReps - previousReps,
                          volumeGrams: currentVolume - previousVolume,
                          isNew: previousCount == 0 && currentCount > 0)
    }

    // MARK: - Workout-level rollup (summary screen)

    /// This workout's volume/reps minus the same exercises' totals in each
    /// exercise's most recent prior workout containing it (design-client §3.6).
    /// Exercises with no prior session contribute their full volume as bonus;
    /// `isNew` is true only when every exercise in the workout is new.
    /// A casual ("off the record") workout has no nets of its own and is never a
    /// reference for another workout, so casual sets are dropped entirely here.
    /// Called ON a casual workout's ID this returns NetSummary(0, 0, false) via the
    /// empty guard below — callers should not display it.
    public static func workoutNet(samples: [SetSample], workoutID: UUID) -> NetSummary {
        workoutNets(samples: samples)[workoutID]
            ?? NetSummary(reps: 0, volumeGrams: 0, isNew: false)
    }

    /// Every workout net in one chronological/indexed pass. This is equivalent to
    /// calling `workoutNet` for each id, but avoids filtering the full set history once
    /// per session (the old Power/history hot path was O(workouts × sets)).
    public static func workoutNets(samples: [SetSample]) -> [UUID: NetSummary] {
        let working = samples.filter { !$0.isWarmup && !$0.isCasual }
        guard !working.isEmpty else { return [:] }

        struct Totals {
            var reps = 0
            var volume = 0
        }
        var totals: [UUID: [UUID: Totals]] = [:]
        var starts: [UUID: Date] = [:]
        for sample in working {
            starts[sample.workoutID] = min(starts[sample.workoutID] ?? sample.completedAt,
                                           sample.completedAt)
            var value = totals[sample.workoutID]?[sample.exerciseID] ?? Totals()
            value.reps += sample.reps
            value.volume += sample.weightGrams * sample.reps
            totals[sample.workoutID, default: [:]][sample.exerciseID] = value
        }

        let targets = starts.map { (id: $0.key, start: $0.value) }.sorted {
            if $0.start != $1.start { return $0.start < $1.start }
            return $0.id.uuidString < $1.id.uuidString
        }
        let events = working.sorted(by: SampleExtractor.setSampleComesBefore)
        var eventIndex = 0
        var latestReference: [UUID: UUID] = [:]
        var result: [UUID: NetSummary] = [:]

        for target in targets {
            // Match the legacy strict `< workoutStart` reference rule. Consuming set
            // events means each exercise lookup is O(1), even with long history.
            while eventIndex < events.count, events[eventIndex].completedAt < target.start {
                let event = events[eventIndex]
                latestReference[event.exerciseID] = event.workoutID
                eventIndex += 1
            }

            var netReps = 0
            var netVolume = 0
            var allNew = true
            for (exerciseID, current) in totals[target.id] ?? [:] {
                netReps += current.reps
                netVolume += current.volume
                guard let referenceID = latestReference[exerciseID],
                      referenceID != target.id,
                      let reference = totals[referenceID]?[exerciseID] else { continue }
                allNew = false
                netReps -= reference.reps
                netVolume -= reference.volume
            }
            result[target.id] = NetSummary(reps: netReps, volumeGrams: netVolume,
                                           isNew: allNew)
        }
        return result
    }

    // MARK: - Chart series

    /// Best e1RM per distinct workout session, chronological, for charts.
    /// The point date is the earliest set of the exercise in that session.
    public static func bestE1RMSeries(samples: [SetSample], exerciseID: UUID) -> [(date: Date, e1RMGrams: Int)] {
        let working = samples.filter { !$0.isWarmup && $0.exerciseID == exerciseID }
        let byWorkout = Dictionary(grouping: working, by: \.workoutID)
        return byWorkout.values
            .compactMap { sets -> (date: Date, e1RMGrams: Int)? in
                guard let date = sets.map(\.completedAt).min(),
                      let best = sets.map({ e1RMGrams(weightGrams: $0.weightGrams, reps: $0.reps) }).max()
                else { return nil }
                return (date: date, e1RMGrams: best)
            }
            .sorted { $0.date < $1.date }
    }

    /// Total volume (gram·reps) per bucket, chronological, last `count` buckets
    /// ending at the bucket containing `date`. Empty buckets appear as zero.
    public static func volumeSeries(samples: [SetSample], period: Period, endingAt date: Date,
                                    count: Int, calendar: Calendar) -> [(bucket: BucketKey, volumeGrams: Int)] {
        guard count > 0 else { return [] }

        var anchors: [Date] = []
        var cursor = date
        for _ in 0..<count {
            anchors.append(cursor)
            cursor = dateInPreviousBucket(of: cursor, period: period, calendar: calendar)
        }
        anchors.reverse()

        var totals: [BucketKey: Int] = [:]
        for sample in samples where !sample.isWarmup {
            let key = bucketKey(for: sample.completedAt, period: period, calendar: calendar)
            totals[key, default: 0] += sample.weightGrams * sample.reps
        }
        return anchors.map { anchor in
            let key = bucketKey(for: anchor, period: period, calendar: calendar)
            return (bucket: key, volumeGrams: totals[key] ?? 0)
        }
    }

    /// Number of workouts per bucket, chronological, last `count` buckets ending at
    /// the bucket containing `date`. Buckets on each workout's `startedAt`. Empty
    /// buckets appear as zero — that's the off-week/off-month signal the chart wants.
    public static func workoutCountSeries(workouts: [WorkoutSample], period: Period, endingAt date: Date,
                                          count: Int, calendar: Calendar) -> [(bucket: BucketKey, count: Int)] {
        guard count > 0 else { return [] }

        var anchors: [Date] = []
        var cursor = date
        for _ in 0..<count {
            anchors.append(cursor)
            cursor = dateInPreviousBucket(of: cursor, period: period, calendar: calendar)
        }
        anchors.reverse()

        var totals: [BucketKey: Int] = [:]
        for workout in workouts {
            let key = bucketKey(for: workout.startedAt, period: period, calendar: calendar)
            totals[key, default: 0] += 1
        }
        return anchors.map { anchor in
            let key = bucketKey(for: anchor, period: period, calendar: calendar)
            return (bucket: key, count: totals[key] ?? 0)
        }
    }
}
