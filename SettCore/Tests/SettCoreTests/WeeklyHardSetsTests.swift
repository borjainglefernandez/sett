import Foundation
import Testing
@testable import SettCore

// MARK: - Fixed clock & calendar (never Date.now for engine inputs)

/// Gregorian, Monday-first, ISO-style week rule, pinned to Madrid — the app's convention.
private func madridCalendar() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
    cal.firstWeekday = 2
    cal.minimumDaysInFirstWeek = 4
    return cal
}

private func date(_ year: Int, _ month: Int, _ day: Int,
                  _ hour: Int = 12, _ minute: Int = 0) -> Date {
    var c = DateComponents()
    c.year = year
    c.month = month
    c.day = day
    c.hour = hour
    c.minute = minute
    return madridCalendar().date(from: c)!
}

// MARK: - Sample builder

private func sample(_ muscle: Muscle, at completedAt: Date, warmup: Bool = false,
                    secondary: Muscle? = nil) -> SetSample {
    SetSample(exerciseID: UUID(), muscle: muscle, secondaryMuscle: secondary,
              weightGrams: 80_000, reps: 8,
              isWarmup: warmup, completedAt: completedAt, workoutID: UUID())
}

/// Three ISO weeks of sets around now = Wednesday 2025-06-11. Only the middle
/// week (Mon 9 June 00:00 … Sun 15 June, half-open at Mon 16 June 00:00) counts.
private func threeWeekFixture() -> [SetSample] {
    [
        // Week BEFORE (Mon 2 – Sun 8 June): must never count.
        sample(.chest, at: date(2025, 6, 3, 18)),
        sample(.chest, at: date(2025, 6, 3, 18, 10)),
        sample(.back, at: date(2025, 6, 5, 18)),

        // MIDDLE week — the one containing now. Edges included on purpose:
        // Monday 00:00 opens the week, Sunday 23:59 still belongs to it.
        sample(.chest, at: date(2025, 6, 9, 0, 0)),          // Monday 00:00 edge
        sample(.chest, at: date(2025, 6, 9, 18)),
        sample(.chest, at: date(2025, 6, 9, 18, 5)),
        sample(.chest, at: date(2025, 6, 9, 17, 55), warmup: true),   // excluded
        sample(.back, at: date(2025, 6, 10, 18)),
        sample(.back, at: date(2025, 6, 15, 23, 59)),        // Sunday 23:59 edge
        sample(.quadriceps, at: date(2025, 6, 12, 18)),
        sample(.quadriceps, at: date(2025, 6, 12, 18, 5)),
        sample(.quadriceps, at: date(2025, 6, 12, 17, 50), warmup: true), // excluded
        sample(.hamstrings, at: date(2025, 6, 12, 18, 15)),
        sample(.glutes, at: date(2025, 6, 13, 18)),
        sample(.calves, at: date(2025, 6, 13, 18, 10)),

        // Week AFTER: the very first instant of next Monday belongs to the NEW
        // week (half-open interval), plus a plainly later set.
        sample(.back, at: date(2025, 6, 16, 0, 0)),
        sample(.quadriceps, at: date(2025, 6, 17, 18)),
    ]
}

/// Wednesday evening inside the middle week.
private let now = date(2025, 6, 11, 20)

// MARK: - Tests

@Suite("WeeklyHardSets — the one weekly set counter")
struct WeeklyHardSetsTests {

    @Test("total: only the ISO week containing now counts, warmups excluded, edges honored")
    func totalCountsOnlyMiddleWeek() {
        let total = WeeklyHardSets.total(samples: threeWeekFixture(),
                                         calendar: madridCalendar(), now: now)
        // chest 3 + back 2 + quads 2 + hams 1 + glutes 1 + calves 1 = 10;
        // the 2 warmups and both neighbor weeks (incl. next-Monday 00:00) are out.
        #expect(total == 10)
    }

    @Test("byMuscle: groups by sample muscle incl. the split lower-body groups")
    func byMuscleGroupsCorrectly() {
        let counts = WeeklyHardSets.byMuscle(samples: threeWeekFixture(),
                                             calendar: madridCalendar(), now: now)
        #expect(counts == [
            .chest: 3,
            .back: 2,
            .quadriceps: 2,
            .hamstrings: 1,
            .glutes: 1,
            .calves: 1,
        ])
        // Untrained muscles are absent, not zero.
        #expect(counts[.biceps] == nil)
        // The two views can never disagree: byMuscle sums to total.
        #expect(counts.values.reduce(0, +) == WeeklyHardSets.total(
            samples: threeWeekFixture(), calendar: madridCalendar(), now: now))
    }

    @Test("now in a different week moves the window with it")
    func windowFollowsNow() {
        let priorWeekNow = date(2025, 6, 4, 20)   // Wednesday of the week BEFORE
        let counts = WeeklyHardSets.byMuscle(samples: threeWeekFixture(),
                                             calendar: madridCalendar(), now: priorWeekNow)
        #expect(counts == [.chest: 2, .back: 1])
    }

    @Test("Empty input -> zero total and empty grouping")
    func emptyInput() {
        #expect(WeeklyHardSets.total(samples: [], calendar: madridCalendar(), now: now) == 0)
        #expect(WeeklyHardSets.byMuscle(samples: [], calendar: madridCalendar(), now: now).isEmpty)
    }

    // MARK: byMuscleTotal — the PERIOD TOTAL over an interval (+ secondary credit)

    @Test("byMuscleTotal over one ISO week == the raw byMuscle count")
    func totalOverOneWeekEqualsRawCount() {
        let cal = madridCalendar()
        let week = cal.dateInterval(of: .weekOfYear, for: now)!
        let total = WeeklyHardSets.byMuscleTotal(
            samples: threeWeekFixture(), interval: week, calendar: cal)
        // A one-week interval's total IS that week's raw count.
        #expect(total == WeeklyHardSets.byMuscle(
            samples: threeWeekFixture(), calendar: cal, now: now))
    }

    /// June 2025: chest logs 1 set in ISO week 23 and 4 in week 24 (5 total, +1
    /// warmup excluded); back 1 in each (2 total). Month/edge exclusions apply.
    private func juneFixture() -> [SetSample] {
        [
            sample(.chest, at: date(2025, 6, 3, 18)),
            sample(.back, at: date(2025, 6, 5, 18)),
            sample(.chest, at: date(2025, 6, 9, 18)),
            sample(.chest, at: date(2025, 6, 10, 18)),
            sample(.chest, at: date(2025, 6, 11, 18)),
            sample(.chest, at: date(2025, 6, 12, 18)),
            sample(.chest, at: date(2025, 6, 12, 17, 50), warmup: true),   // excluded
            sample(.back, at: date(2025, 6, 10, 18)),
            sample(.chest, at: date(2025, 5, 28, 18)),                     // May — out
            sample(.chest, at: date(2025, 7, 1, 0, 0)),                    // July edge — out
        ]
    }

    @Test("byMuscleTotal: the whole window's total, not a per-week average")
    func totalSumsTheWholeWindow() {
        let cal = madridCalendar()
        let june = cal.dateInterval(of: .month, for: date(2025, 6, 15))!
        let total = WeeklyHardSets.byMuscleTotal(
            samples: juneFixture(), interval: june, calendar: cal)
        // chest 5, back 2 — TOTAL over June, never divided down. Warmup + May/July out.
        #expect(total == [.chest: 5, .back: 2])
    }

    @Test("byMuscleTotal: a secondary muscle earns half-set credit")
    func totalCreditsSecondaryMuscleFractionally() {
        let cal = madridCalendar()
        let week = cal.dateInterval(of: .weekOfYear, for: now)!
        // 3 squat sets (quads primary, glutes secondary) + 1 pure glute set this week.
        let samples = [
            sample(.quadriceps, at: date(2025, 6, 9, 18), secondary: .glutes),
            sample(.quadriceps, at: date(2025, 6, 10, 18), secondary: .glutes),
            sample(.quadriceps, at: date(2025, 6, 11, 18), secondary: .glutes),
            sample(.glutes, at: date(2025, 6, 12, 18)),
        ]
        let total = WeeklyHardSets.byMuscleTotal(samples: samples, interval: week, calendar: cal)
        // quads = 3 full sets; glutes = 1 full + 3×0.5 = 2.5 → 3 (rounded).
        #expect(total[.quadriceps] == 3)
        #expect(total[.glutes] == 3)
        // The set is still counted ONCE by `total` — secondary credit never inflates it.
        #expect(WeeklyHardSets.total(samples: samples, calendar: cal, now: now) == 4)
    }

    @Test("byMuscleTotal: empty input -> empty grouping")
    func totalEmptyInput() {
        let cal = madridCalendar()
        let june = cal.dateInterval(of: .month, for: date(2025, 6, 15))!
        #expect(WeeklyHardSets.byMuscleTotal(
            samples: [], interval: june, calendar: cal).isEmpty)
    }
}
