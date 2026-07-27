import Foundation

/// The patron's own words when one of THEIR badges premieres in the workout summary.
///
/// Cast law: a badge belongs to exactly one patron (see `PatronUnlocks.domains`), so
/// the line that greets a fresh medallion is spoken in that owning patron's voice and
/// no one else's — Barok weighs tonnage, Nyra keeps the streak, Torren marks the goal,
/// Luma reads the recovery, Gosi cheers the breadth, Zyn welcomes the comeback, and
/// Vego (the starter) presides over PRs and ceilings. Lines are terse, in-world, and
/// never taunt; a patron speaks only inside their own domain.
///
/// Pure and static — a plain key→line lookup with no state, so the summary can ask for
/// a line the instant a medallion lands. Unknown keys return nil (the summary simply
/// renders no line), so a config/app-version skew never trips this.
public enum PatronLines {

    /// The one-liner a patron speaks over their freshly-earned badge, or nil when the
    /// key has no line (unknown key, or a badge with no assigned voice).
    public static func line(forBadgeKey key: String) -> String? {
        lines[key]
    }

    /// badgeKey → the owning patron's line. Covers the full badge catalog in
    /// `PatronUnlocks.domains`, including keys retired from the live config, so a
    /// historical medallion still speaks. Voices, by domain:
    ///   vego = PRs & ceilings, barok = tonnage, nyra = streaks, torren = goals,
    ///   luma = sleep/recovery, gosi = breadth/dawn, zyn = comebacks.
    private static let lines: [String: String] = [
        // Vego — the Ember Prince: proud, terse, grudging respect.
        "new_ceiling":       "A new ceiling. I expected nothing less.",
        "limit_break":       "Ten times past your limit. It was never the ceiling holding you back. It was you.",
        "walking_legend":    "Fifty ceilings broken. Even I have to look up now. Slightly.",
        "triple_threat":     "Records on three fronts in one week. Show-off. Continue.",
        "scanner_breaker":   "Past nine thousand. The scanner called that impossible. The scanner was wrong.",
        "power_to_weight":   "Seven times your own weight, spread across the whole body. Pound for pound, you are a threat.",
        "rival_slayer":      "You drove the Emperor past his second form. He will not forget that. Nor will I.",
        "singularity_witness": "You forced Vexeth to begin again. Few ever have. Savor it — briefly.",

        // Barok — the Mountain: calm, earthbound, weighs everything in tonnage.
        "heavy_day":         "Your heaviest day yet. The ground felt that one.",
        "peak_week":         "A week a quarter above your own standard. The mountain moved with you.",
        "in_the_zone":       "Every muscle inside its band. Full load, nothing wasted. Stone approves.",
        "atlas_month":       "Your largest month, and not one muscle driven past its ceiling. You carried the sky and kept your footing.",
        "twenty_ton_day":    "That is real tonnage. The mountain nods.",
        "hundred_grand":     "A hundred thousand pounds moved. The ground remembers every one.",
        "million_pound_club":"A million pounds, carried piece by piece. You have moved a mountain.",
        "ten_million":       "Ten million. There is no weight left that fears you.",

        // Nyra Voss — the Tireless Android: precise, keeps the record of your streaks.
        "ignition":          "First scan logged. The record starts here. I will keep it.",
        "steady_flame":      "Four weeks held steady. Consistency is not luck. It is engineering.",
        "chamber_regular":   "Three days a week, four weeks running. The pattern holds.",
        "chamber_resident":  "Twelve weeks unbroken. You do not visit the chamber. You live here.",
        "unbroken_year":     "Fifty-two weeks, not one missed. A full orbit of discipline.",

        // Torren Vex — the Stern Mentor: goals and adherence, spare with praise.
        "goal_getter":       "You set a mark and met it. That is the whole discipline.",
        "marksman":          "Target called, target hit. No luck in that — only intent.",
        "serial_achiever":   "Ten goals closed out. You finish what you start. Rare.",
        "called_shot":       "Five shots called above your own best, across three fronts. That is not hope. That is command.",
        "by_the_book":       "Twelve sessions, each on its planned day. By the book. Good.",
        "planners_pride":    "Every planned day, four weeks straight. The plan held because you did.",

        // Luma Q. — the Genius Engineer: reads recovery as data, warmly nerdy.
        "surge_rider":       "Five sessions straight off a full rest day. Rested input, better output — the data is unambiguous.",
        "deload_discipline": "You backed off on purpose, then came back to full. A deliberate deload is the hardest experiment to run on yourself.",
        "recovery_protocol": "A full week of real sleep, and you still trained. Textbook.",
        "rested_edge":       "Six records, every one off a rested day. That isn't coincidence — that's a controlled result.",
        "lab_partner":       "Seven nights of data. Now I can actually read you. Fascinating.",
        "well_rested":       "Rested, then strong. Recovery isn't idle time — it's the experiment working.",

        // Gosi — the Bottomless: cheerful, hungry for variety and the dawn.
        "explorer":          "Twenty different lifts! I do love a full plate. What's next?",
        "perfect_form":      "Four lifts, and every single one improved. You cleaned the whole plate!",
        "full_arsenal":      "Every muscle inside a week — the whole buffet. That's my kind of appetite.",
        "bottomless":        "Forty lifts, each one properly revisited, nothing skipped. THAT is a full plate. Ha!",
        "dawn_patrol":       "Ten sunrises, ten sessions. The early iron tastes best, doesn't it?",

        // Zyn — the Hidden-Power Kid: quiet, shy strength, welcomes you back.
        "bounce_back":       "You missed a week… and answered it the next. …that's the part most people skip.",
        "momentum":          "Five in a row, all forward. …you're rolling now. Don't stop.",
        "second_wind":       "You dipped, then climbed back over your own peak. …the second wind is the real one.",
        "phoenix":           "All the way down — and then past anywhere you'd ever been. …I knew there was more in you.",
        "midnight_oil":      "Ten late nights in the chamber. …the quiet hours are ours.",
        "return_to_form":    "Three sessions after the long dark. …you found your way back.",
        "reforged":          "…you came back. Good.",
    ]
}
