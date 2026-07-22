import Foundation

// MARK: - Weekly hard-set counting (the ONE source of truth)

/// Counts hard (non-warmup) working sets inside the ISO week containing `now`.
///
/// This is THE one way any surface counts weekly hard sets — the Home tiles,
/// the muscle zones, and the volume-landmarks card must ALL route through here
/// so they can never disagree about "sets this week". If a surface needs a
/// different slice, it filters the output of the same week window; it never
/// re-derives its own idea of "this week" or its own warmup rule.
///
/// Week semantics: the interval is the passed calendar's
/// `dateInterval(of: .weekOfYear, for: now)` (the app pins a Monday-first,
/// ISO-style calendar), treated as half-open `[start, end)` so a set completed
/// exactly at next Monday 00:00 counts in the NEW week, never in both.
public enum WeeklyHardSets {

    /// Total non-warmup sets completed in the ISO week containing `now`.
    public static func total(samples: [SetSample], calendar: Calendar, now: Date = .now) -> Int {
        var count = 0
        forEachHardSetThisWeek(samples: samples, calendar: calendar, now: now) { _ in count += 1 }
        return count
    }

    /// Non-warmup sets in the ISO week containing `now`, grouped by the muscle
    /// each sample was logged against. Untrained muscles are ABSENT, not 0 —
    /// callers rendering the full landmark grid default missing keys to zero.
    public static func byMuscle(samples: [SetSample], calendar: Calendar, now: Date = .now) -> [Muscle: Int] {
        var counts: [Muscle: Int] = [:]
        forEachHardSetThisWeek(samples: samples, calendar: calendar, now: now) { sample in
            counts[sample.muscle, default: 0] += 1
        }
        return counts
    }

    /// Per-muscle hard sets averaged over the ACTIVE weeks inside `interval` — the
    /// week-normalized count the Month/Year lenses show, so the per-week MEV/MAV/MRV
    /// landmark bands stay valid over a window longer than one week. "Active week" =
    /// a distinct ISO week in `interval` that held ≥1 hard set (across all muscles);
    /// dividing by active — not calendar — weeks means a month with two training
    /// weeks reads as the TYPICAL training week, never a total diluted by the weeks
    /// you rested. Rounds to the nearest whole set for the bar.
    ///
    /// A one-week interval has exactly one active week (or none), so the divisor is
    /// 1 and this degenerates to that week's raw `byMuscle` count — the `.week` lens
    /// keeps its exact numbers. Missing muscles are ABSENT, not 0, like `byMuscle`.
    public static func byMuscleTypicalWeek(samples: [SetSample], interval: DateInterval,
                                           calendar: Calendar) -> [Muscle: Int] {
        var totals: [Muscle: Int] = [:]
        var activeWeeks: Set<Int> = []
        forEachHardSet(samples: samples, interval: interval) { sample in
            totals[sample.muscle, default: 0] += 1
            let c = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: sample.completedAt)
            activeWeeks.insert((c.yearForWeekOfYear ?? 0) * 100 + (c.weekOfYear ?? 0))
        }
        let weeks = max(activeWeeks.count, 1)
        return totals.mapValues { Int((Double($0) / Double(weeks)).rounded()) }
    }

    /// This-week wrapper: resolves the ISO week containing `now`, then rides the
    /// shared interval filter — so `total`/`byMuscle` and the period-aware
    /// `byMuscleTypicalWeek` share ONE hardness + membership rule and can't drift.
    private static func forEachHardSetThisWeek(samples: [SetSample], calendar: Calendar,
                                               now: Date, _ body: (SetSample) -> Void) {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return }
        forEachHardSet(samples: samples, interval: week, body)
    }

    /// The single shared filter every entry point rides: non-warmup samples whose
    /// completion lands inside `interval`, treated half-open `[start, end)` so a set
    /// at the next boundary's first instant counts in the NEW window, never in both.
    private static func forEachHardSet(samples: [SetSample], interval: DateInterval,
                                       _ body: (SetSample) -> Void) {
        for sample in samples
        where !sample.isWarmup && sample.completedAt >= interval.start && sample.completedAt < interval.end {
            body(sample)
        }
    }
}
