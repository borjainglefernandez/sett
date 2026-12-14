import Foundation

/// Realm keys are persisted on workouts, routines and settings. The engine
/// evaluates the current lifter's history only. The app also keeps any journey
/// realms this lifter had already equipped before realm gating was introduced.
public enum RealmUnlocks {
    public static let free: Set<String> = ["nebula", "white", "volcanic", "storm", "aurora"]
    public static let journey: Set<String> = [
        "verdant", "frostforge", "barrens", "abyss", "sanctuary", "obsidian"
    ]

    public static func domainKey(for patron: CharacterKey, rarity: BadgeRarity) -> String {
        let state = switch rarity {
        case .bronze: "threshold"
        case .silver: "stirred"
        case .gold: "sovereign"
        case .legendary: "ascended"
        }
        return "\(patron.rawValue)_\(state)"
    }

    /// Each backdrop is paid by its own badge, including when earned out of order.
    /// The special Shattered Chamber is a second reward for Zyn's Storm Unbound.
    static func badgeRewards(for keys: some Sequence<String>) -> Set<String> {
        var rewards: Set<String> = []
        for key in keys {
            if key == "phoenix" { rewards.insert("shattered_chamber") }
            guard PatronUnlocks.rewardTrack(forBadgeKey: key) == .realm,
                  let patron = PatronUnlocks.patron(forBadgeKey: key),
                  let rarity = PatronUnlocks.rewardRarity(forBadgeKey: key) else { continue }
            rewards.insert(domainKey(for: patron, rarity: rarity))
        }
        return rewards
    }

    static func milestones(input: ProgressionInput, peakPL: Int,
                           calendar: Calendar, asOf: Date) -> Set<String> {
        var rewards: Set<String> = []
        // A drop in current PL must never take away a previously reached form.
        let peakForm = UserForm.form(forPL: peakPL).index
        if peakForm >= TransformationTier.kindled.rawValue { rewards.insert("frostforge") }
        if peakForm >= TransformationTier.ascendant.rawValue { rewards.insert("abyss") }
        if peakForm >= TransformationTier.radiant.rawValue { rewards.insert("sanctuary") }
        if peakForm >= TransformationTier.zenith.rawValue { rewards.insert("high_orbit") }
        if input.rivalCyclesCompleted >= 1 { rewards.insert("obsidian") }
        if input.rivalCyclesCompleted >= 2 { rewards.insert("crimson_court") }

        // Journey milestones use finished workouts, just like Home. They do
        // not require the separate duration or set minimums used for PL.
        var finishedIDs: Set<UUID> = []
        var starts: [Date] = []
        var firstScan: Date?
        for workout in input.workouts {
            guard let end = workout.endedAt, workout.startedAt <= end, end <= asOf,
                  finishedIDs.insert(workout.id).inserted else { continue }
            starts.append(workout.startedAt)
            firstScan = min(firstScan ?? end, end)
        }
        if finishedIDs.count >= 10 { rewards.insert("barrens") }
        // One week on the Home streak, including planned rest days. A later
        // break in the streak cannot erase the best week in the history.
        let streak = StreakEngine.streakState(
            workoutDates: starts, weeklyTarget: input.plannedDaysPerWeek,
            calendar: calendar, asOf: asOf)
        if streak.bestWeeks >= 1 { rewards.insert("verdant") }
        if let firstScan,
           let anniversary = calendar.date(byAdding: .day, value: 365,
                                           to: calendar.startOfDay(for: firstScan)),
           asOf >= anniversary {
            rewards.insert("year_one")
        }
        return rewards
    }
}
