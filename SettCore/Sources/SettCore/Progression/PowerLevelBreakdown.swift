import Foundation

// MARK: - Power Level decomposition (what builds it / what moved it)
//
// The PL is one opaque number: strength supplies the core; recent work and
// consistency add bounded fractions of that core.
// These value types crack it open two ways — a static snapshot of what the current
// number is made of, and a fair attribution of a change between two moments.

/// A static split of the CURRENT power level into three true addends. Built from the
/// rounded levers the user actually sees and apportioned to the rounded total, so the
/// three rows reconstruct live PL exactly for the same opening ramp.
public struct PLComposition: Sendable, Hashable {
    /// The foundational strength core.
    public let strengthPL: Int
    /// The bounded recent-work bonus.
    public let volumePL: Int
    /// The bounded consistency bonus. The legacy property name is retained for
    /// source compatibility with existing views.
    public let streakBonusPL: Int
    public let consistencyMultiplier: Double

    public init(strengthPL: Int, volumePL: Int, streakBonusPL: Int,
                consistencyMultiplier: Double) {
        self.strengthPL = strengthPL
        self.volumePL = volumePL
        self.streakBonusPL = streakBonusPL
        self.consistencyMultiplier = consistencyMultiplier
    }

    private var total: Int { strengthPL + volumePL + streakBonusPL }

    /// Strength's slice of total PL, 0…1 (guards the zero case so a
    /// brand-new user's bars don't divide by zero).
    public var strengthShare: Double {
        return total > 0 ? Double(strengthPL) / Double(total) : 0
    }

    /// Recent work's slice of total PL, 0…1.
    public var volumeShare: Double {
        return total > 0 ? Double(volumePL) / Double(total) : 0
    }

    /// Consistency's slice of total PL, 0…1.
    public var consistencyShare: Double {
        total > 0 ? Double(streakBonusPL) / Double(total) : 0
    }
}

/// A signed attribution of a PL change over a window, split across the three levers
/// that drive it. `strength + volume + consistency == deltaPL` EXACTLY — the receipt
/// always balances.
public struct PLAttribution: Sendable, Hashable {
    public let deltaPL: Int
    public let strength: Int
    public let volume: Int
    public let consistency: Int
    public let fromDate: Date
    public let toDate: Date

    public init(deltaPL: Int, strength: Int, volume: Int, consistency: Int,
                fromDate: Date, toDate: Date) {
        self.deltaPL = deltaPL
        self.strength = strength
        self.volume = volume
        self.consistency = consistency
        self.fromDate = fromDate
        self.toDate = toDate
    }
}

/// One ISO week of the power-level trajectory: the PL it ended on and how much
/// that moved from the prior week's close. Rest weeks (no training) carry the
/// last close forward and read as a flat 0.
public struct WeeklyPLChange: Sendable, Hashable {
    public let weekStart: Date
    public let endPL: Int
    public let deltaPL: Int

    public init(weekStart: Date, endPL: Int, deltaPL: Int) {
        self.weekStart = weekStart
        self.endPL = endPL
        self.deltaPL = deltaPL
    }
}

public enum PowerLevelBreakdown {

    /// Bucket the per-day trajectory into ISO weeks — each week's close is the PL of
    /// its last training day — then walk week-by-week from the first training week to
    /// the latest, carrying the last close across empty weeks so a rest week reports a
    /// flat 0 rather than a gap. deltaPL is the close minus the prior week's close (the
    /// first week measures from 0, the ground the user started on). Returns the trailing
    /// `weeks` entries, oldest first.
    public static func weeklyChanges(history: [PLPoint], calendar: Calendar,
                                     weeks: Int) -> [WeeklyPLChange] {
        guard !history.isEmpty else { return [] }

        // Last close per ISO week (history is oldest-first, so the later point wins).
        var closeByWeek: [Date: Int] = [:]
        for point in history {
            let weekStart = calendar.dateInterval(of: .weekOfYear, for: point.date)?.start
                ?? calendar.startOfDay(for: point.date)
            closeByWeek[weekStart] = point.pl
        }
        let weekStarts = closeByWeek.keys.sorted()
        guard let first = weekStarts.first, let last = weekStarts.last else { return [] }

        var result: [WeeklyPLChange] = []
        var priorClose = 0            // pre-history ground is 0 PL
        var carried = 0               // last known close, carried across empty weeks
        var cursor = first
        while cursor <= last {
            if let close = closeByWeek[cursor] { carried = close }
            result.append(WeeklyPLChange(weekStart: cursor, endPL: carried,
                                         deltaPL: carried - priorClose))
            priorClose = carried
            guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: cursor) else { break }
            cursor = next
        }
        return Array(result.suffix(weeks))
    }

    /// Split the current PL into its strength / recent-work / consistency pieces.
    /// `openingRamp` is the same 0…1 calibration factor `buildPLBreakdowns` applies over
    /// the lifter's first qualifying days. It MUST be passed through, or during those
    /// days the "what builds it" rows would sum to a bigger number than the PL on screen
    /// — the exact class of trust bug the streak row already had.
    public static func composition(strengthScore: Int, weeklyVolumeLb: Int,
                                   consistencyMultiplier: Double,
                                   openingRamp: Double = 1,
                                   config: ProgressionConfig) -> PLComposition {
        let plc = config.powerLevel
        let ss = Double(strengthScore)
        let vol = Double(weeklyVolumeLb)
        let cm = consistencyMultiplier
        let ramp = min(1, max(0, openingRamp))
        let core = plc.strengthWeight * ss
        let volumeReadiness = ProgressionEngine.powerVolumeReadiness(
            strengthScoreLb: ss, weeklyVolumeLb: vol, config: plc)
        let consistencyFraction = min(plc.maxConsistencyBonus, max(0, cm - 1))
        let pieces = [core,
                      core * plc.maxVolumeBonus * volumeReadiness,
                      core * consistencyFraction].map { $0 * ramp }
        let total = Int(pieces.reduce(0, +).rounded())
        let apportioned = apportion(pieces, toSum: total)

        return PLComposition(strengthPL: apportioned[0], volumePL: apportioned[1],
                             streakBonusPL: apportioned[2], consistencyMultiplier: cm)
    }

    /// Attribute the raw-PL change between two history points across the three
    /// factors {strength, volume, consistency}, using an EXACT Shapley decomposition
    /// of the bounded additive-bonus formula.
    ///
    /// WHY Shapley and not a partial-derivative split: both bonuses scale from the
    /// strength core, and the volume target itself is strength-relative, so the levers
    /// interact. Moving two in the same window creates terms belonging to neither alone. A naive
    /// "hold the others, vary one" split double-counts (or drops) that cross term and
    /// wouldn't sum back to the delta. Shapley is the unique attribution that is fair
    /// (symmetric, order-independent) AND additive: averaging each factor's marginal
    /// contribution over all 3! orderings makes the three shares sum EXACTLY to
    /// f(to) − f(from). We then round the three real shares to ints with the
    /// largest-remainder method so they still sum exactly to deltaPL.
    public static func attribution(from: PLPoint, to: PLPoint,
                                   config: ProgressionConfig) -> PLAttribution {
        let plc = config.powerLevel
        // f over the three factors, indexed 0 = strength, 1 = volume, 2 = consistency.
        func f(_ v: [Double]) -> Double {
            ProgressionEngine.rawPowerLevel(strengthScoreLb: v[0],
                                            weeklyVolumeLb: v[1],
                                            consistencyFactor: v[2],
                                            config: plc)
        }

        let fromVals = [Double(from.strengthScore), Double(from.weeklyVolumeLb),
                        from.consistencyMultiplier]
        let toVals = [Double(to.strengthScore), Double(to.weeklyVolumeLb),
                      to.consistencyMultiplier]

        // For a subset (bitmask), a factor takes its "to" value iff it's in the set,
        // else its "from" value — the coalition that has already moved.
        let n = 3
        func vals(forSubset mask: Int) -> [Double] {
            (0..<n).map { (mask >> $0) & 1 == 1 ? toVals[$0] : fromVals[$0] }
        }

        // Standard Shapley weights |S|!·(n−|S|−1)! / n!  (n = 3 -> 1/3, 1/6, 1/3).
        var phi = [Double](repeating: 0, count: n)
        for i in 0..<n {
            for mask in 0..<(1 << n) where (mask >> i) & 1 == 0 {
                let s = (0..<n).filter { (mask >> $0) & 1 == 1 }.count
                let weight = factorial(s) * factorial(n - s - 1) / factorial(n)
                phi[i] += weight * (f(vals(forSubset: mask | (1 << i))) - f(vals(forSubset: mask)))
            }
        }

        // deltaPL is defined on the ROUNDED raw endpoints (round(raw_to) −
        // round(raw_from)), matching how the stored PLs round — apportion the real
        // shares to hit it exactly.
        let deltaPL = Int(f(toVals).rounded()) - Int(f(fromVals).rounded())
        let ints = apportion(phi, toSum: deltaPL)

        return PLAttribution(deltaPL: deltaPL, strength: ints[0], volume: ints[1],
                             consistency: ints[2], fromDate: from.date, toDate: to.date)
    }

    // MARK: - Helpers

    private static func factorial(_ n: Int) -> Double {
        n <= 1 ? 1 : (2...n).reduce(1.0) { $0 * Double($1) }
    }

    /// Largest-remainder (Hamilton) rounding: floor every value, then hand the
    /// leftover units to the largest fractional remainders (or reclaim from the
    /// smallest) so the ints sum EXACTLY to `target`, regardless of tiny FP drift in
    /// the Shapley shares.
    private static func apportion(_ values: [Double], toSum target: Int) -> [Int] {
        var result = values.map { Int($0.rounded(.down)) }
        let deficit = target - result.reduce(0, +)
        guard deficit != 0 else { return result }
        // Factors ordered by descending fractional part — the fairest to round up.
        let order = values.indices.sorted {
            (values[$0] - values[$0].rounded(.down)) > (values[$1] - values[$1].rounded(.down))
        }
        if deficit > 0 {
            for k in 0..<deficit { result[order[k % order.count]] += 1 }
        } else {
            for k in 0..<(-deficit) { result[order[order.count - 1 - (k % order.count)]] -= 1 }
        }
        return result
    }
}
