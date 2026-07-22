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

    /// A set's SECONDARY muscle earns this fraction of a hard set toward per-muscle
    /// weekly volume — a compound (squats, rows) trains it, but not as the primary
    /// driver, so half credit. The set is still counted ONCE in `total`.
    public static let secondaryCredit = 0.5

    /// Total non-warmup sets completed in the ISO week containing `now`. A set is one
    /// set — secondary-muscle credit never inflates this count.
    public static func total(samples: [SetSample], calendar: Calendar, now: Date = .now) -> Int {
        var count = 0
        forEachHardSetThisWeek(samples: samples, calendar: calendar, now: now) { _ in count += 1 }
        return count
    }

    /// Per-muscle hard sets for the ISO week containing `now` — the this-week wrapper
    /// over `byMuscleTotal`. Untrained muscles are ABSENT, not 0.
    public static func byMuscle(samples: [SetSample], calendar: Calendar, now: Date = .now) -> [Muscle: Int] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return [:] }
        return byMuscleTotal(samples: samples, interval: week, calendar: calendar)
    }

    /// Per-muscle hard sets over `interval` — the PERIOD TOTAL (a one-week interval is
    /// this week's exact count; a month/year interval is that whole window's total, so
    /// the card can scale the weekly landmark bands to the window rather than average
    /// the volume down). The PRIMARY muscle earns a full set; the SECONDARY muscle
    /// earns `secondaryCredit`. Rounded to the nearest whole set. Missing muscles are
    /// ABSENT, not 0 — callers rendering the full landmark grid default them to zero.
    public static func byMuscleTotal(samples: [SetSample], interval: DateInterval,
                                     calendar: Calendar) -> [Muscle: Int] {
        var credits: [Muscle: Double] = [:]
        forEachHardSet(samples: samples, interval: interval) { sample in
            credits[sample.muscle, default: 0] += 1
            if let secondary = sample.secondaryMuscle, secondary != sample.muscle {
                credits[secondary, default: 0] += secondaryCredit
            }
        }
        return credits.mapValues { Int($0.rounded()) }
    }

    /// This-week wrapper: resolves the ISO week containing `now`, then rides the
    /// shared interval filter — so `total` and the interval-aware `byMuscleTotal`
    /// share ONE hardness + membership rule and can't drift.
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
