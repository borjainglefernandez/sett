import Foundation

/// The patron's own words when one of THEIR badges premieres in the workout summary.
///
/// Cast law: a badge belongs to exactly one patron (see `PatronUnlocks.domains`), so
/// the line that greets a fresh medallion is spoken in that owning patron's voice and
/// no one else's — Barok weighs productive capacity, Nyra keeps the streak, Torren marks the goal,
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
    ///   vego = PRs & ceilings, barok = productive capacity, nyra = streaks, torren = goals,
    ///   luma = sleep/recovery, gosi = breadth/dawn, zyn = comebacks,
    ///   orin = phase Passages and navigation.
    private static let lines: [String: String] = [
        // Vego — the Ember Prince: proud, terse, grudging respect.
        "new_ceiling":       "A new ceiling. I expected nothing less.",
        "clean_break":       "Three percent clear after four honest meetings. The issued scanner is yours in truth now.",
        "ember_vigil":       "Three weeks, three new flames. Even one dark week could not end the vigil.",
        "limit_break":       "Eighty limits broken across the forge. It was never the ceiling holding you back. It was you.",
        "walking_legend":    "Fifty ceilings broken. Even I have to look up now. Slightly.",
        "triple_threat":     "Records on three fronts in one week. Show-off. Continue.",
        "forge_ladder":      "Six rungs carved into one lift. Now the steel belongs there.",
        "scanner_breaker":   "Eleven thousand five hundred. The scanner called that impossible. The scanner was wrong.",
        "power_to_weight":   "Ten percent beyond the strength you froze across your enabled frame. The scales remember.",
        "rival_slayer":      "You drove the Emperor past his second form. He will not forget that. Nor will I.",
        "singularity_witness": "You forced Vexeth to begin again. Few ever have. Savor it — briefly.",
        "six_crowns":        "Every enabled crown taken in one season. The frame can barely contain it.",
        "ember_dynasty":     "Twelve crowned months. This is no streak. It is a dynasty.",

        // Barok — the Mountain: calm, earthbound, values useful work and patient capacity.
        "heavy_day":         "The same stone yielded more today. The ground felt that one.",
        "twice_struck":      "Every enabled stone, struck twice. The first cycle holds.",
        "standing_stone":    "Two solid weeks banked. Stone does not hurry. Neither did you.",
        "peak_week":         "The same tools. Nearly the same sets. Five percent more from each one.",
        "new_seam":          "Eight balanced cycles. A deeper seam has opened.",
        "bedrock":           "Sixteen solid weeks. This is no longer effort. It is foundation.",
        "high_bench":        "A full month raised from the same stone. The higher bench holds.",
        "in_the_zone":       "Fourteen balanced cycles. The whole enabled quarry now carries as one.",
        "the_ascent":        "Thirty solid weeks, one honest step at a time. The ascent is yours.",
        "atlas_month":       "Your first-year summit is behind you. The same stone now yields more.",
        "keystone":          "Thirty-six balanced cycles. The arch can bear its own age now.",
        "atlas_age":         "Eighty solid weeks. You did not move a mountain. You became one.",
        "twenty_ton_day":    "That is real tonnage. The mountain nods.",
        "hundred_grand":     "A hundred thousand pounds moved. The ground remembers every one.",
        "million_pound_club":"A million pounds, carried piece by piece. You have moved a mountain.",
        "ten_million":       "Ten million. There is no weight left that fears you.",

        // Nyra Voss — the Tireless Android: precise, keeps the record of your streaks.
        "ignition":          "One Active Week banked. The record has begun.",
        "even_burn":         "Three of four weeks stayed active. The burn is even.",
        "pilot_light":       "Four of five weeks stayed lit. The pilot holds.",
        "steady_flame":      "Eight Active Weeks banked. Consistency is no longer an accident.",
        "clockwork":         "Three Rhythm Blocks complete. The cadence now keeps its own time.",
        "long_vigil":        "Seventeen of twenty weeks answered. The vigil held through imperfection.",
        "chamber_regular":   "Three days a week, four weeks running. The pattern holds.",
        "chamber_resident":  "Twenty-four Active Weeks. You do not visit the chamber. You live here.",
        "undimmed":          "Seven Rhythm Blocks banked. The signal does not dim.",
        "unbroken_cadence":  "Twenty-eight of thirty-two weeks answered. The pendulum never lost the road.",
        "kept_year":         "Fifty-two Active Weeks kept. A full year now belongs to the record.",
        "clockspire_engine": "Fifteen Rhythm Blocks banked. The Engine now keeps your time.",
        "unbroken_year":     "Seventy-two of eighty-four weeks stayed lit. The flame is now eternal.",

        // Torren Vex — the Stern Mentor: goals and adherence, spare with praise.
        "goal_getter":       "You set a mark and met it. That is the whole discipline.",
        "take_aim":          "The target is named and the first two pursuit days are logged. Your aim is no longer vague.",
        "standing_orders":   "Two weeks under a standing call. A target held is a target taken seriously.",
        "marksman":          "Target called, target hit. No luck in that — only intent.",
        "bullseye":          "Second call. Exact landing. You did not merely reach the mark; you owned it.",
        "under_the_call":    "Sixteen near-max days beneath a live target. Pressure has become familiar.",
        "spread_shot":       "Four enabled fronts, three months, every landing called first. The range is opening.",
        "serial_achiever":   "Ten called shots across four lifts. You finish what you name. Rare.",
        "called_shot":       "Six shots called five percent high across the enabled frame. That is not hope. That is command.",
        "raised_bar":        "You raised the standard, then lived there. That is a promise made measurable.",
        "deadeye":           "A long-trained lift, twenty-eight days under the call, and a clean landing. Deadeye.",
        "range_warden":      "Two years on the range. Every enabled front called, three landed clean. You command the distance.",
        "by_the_book":       "Twelve sessions, each on its planned day. By the book. Good.",
        "planners_pride":    "Every planned day, four weeks straight. The plan held because you did.",

        // Luma Q. — the Genius Engineer: reads recovery as data, warmly nerdy.
        "surge_rider":       "Five sessions straight off a full rest day. Rested input, better output — the data is unambiguous.",
        "lossless":          "You marked the descent, took what recovery required, and closed the cycle clean.",
        "duty_cycle":        "Seven recovery weeks. Work and rest are finally sharing the circuit.",
        "even_trace":        "Twenty rested workouts, all on the same clean signal. Repeatable results are beautiful.",
        "deload_discipline": "Two chosen deloads and two full returns. That is recovery with intent.",
        "steady_state":      "Eighteen recovery weeks banked. The system holds without strain.",
        "verified_hypothesis":"Forty-four rested workouts. We are well past coincidence now.",
        "controlled_descent":"Four declared descents and four clean returns. Textbook control.",
        "recovery_protocol": "Thirty recovery weeks. No sleep score or rigid plan required — the training itself proves it.",
        "rested_edge":       "Ninety-six rested workouts. Work and recovery have reached equilibrium.",
        "unified_theory":    "Eight complete recovery cycles. Every descent has its return. Beautiful.",
        "perpetual_motion":  "Eighty recovery weeks. The machine moves because it knows when to rest.",
        "lab_partner":       "Seven nights of data. Now I can actually read you. Fascinating.",
        "well_rested":       "Rested, then strong. Recovery isn't idle time — it's the experiment working.",

        // Gosi — the Bottomless: cheerful, hungry for variety and complete coverage.
        "explorer":          "Twelve arsenal marks already! You came back for seconds. I like you.",
        "full_circle":       "Three complete coverage weeks. Every enabled group got a seat at the table.",
        "well_tended":       "Three of four weeks fully covered. The whole garden is fed.",
        "many_angles":       "One hundred twenty arsenal marks. You keep finding another way in!",
        "no_weak_link":      "Eleven complete coverage weeks. Nothing on the plate was forgotten.",
        "perfect_form":      "Four coverage blocks banked. Every enabled front holds formation—beautiful!",
        "full_arsenal":      "Two hundred eighty arsenal marks. Every tool looks used now.",
        "full_spectrum":     "Twenty-six complete coverage weeks. The whole spectrum keeps returning.",
        "no_cold_corners":   "Eight coverage blocks. Nothing goes cold when you keep coming back.",
        "bottomless":        "Six hundred arsenal marks. I can still see the bottom—no, wait. Ha!",
        "master_of_arms":    "Sixty complete coverage weeks. Every enabled group knows your name.",
        "wellspring_eternal":"Twenty coverage blocks. The well is not merely deep. It is endless.",
        "dawn_patrol":       "Ten sunrises, ten sessions. The early iron tastes best, doesn't it?",

        // Zyn — the Hidden-Power Kid: quiet, shy strength, welcomes you back.
        "momentum":          "Four sessions moving forward. …there it is. Keep it quiet. Keep it going.",
        "quiet_answer":      "Three forward weeks. No speech. Just the answer.",
        "live_current":      "Three weeks out of four carried you forward. …the current is alive now.",
        "bounce_back":       "Twenty-eight forward sessions. …the charge is building now.",
        "chain_reaction":    "Ten forward weeks banked. One session became a chain.",
        "undercurrent":      "Four current blocks. Even the quiet weeks are pulling you somewhere.",
        "second_wind":       "Seventy-two forward sessions. …the current keeps rising without being forced.",
        "hidden_reserve":    "Twenty-six forward weeks. You had more in reserve than anyone could see.",
        "unbowed":           "Nine current blocks. A bad week can slow you. It can't erase you.",
        "phoenix":           "One hundred seventy-six forward sessions. …the storm cannot bind you now.",
        "still_thunder":     "Fifty-four forward weeks. Quiet does not mean weak.",
        "greencrown":        "Twenty current blocks. The burned ground is green again. …all of it.",
        "midnight_oil":      "Ten late nights in the chamber. …the quiet hours are ours.",
        "return_to_form":    "Three sessions after the long dark. …you found your way back.",
        "reforged":          "…you came back. Good.",

        // Orin — the Navigator: calm, exact, reads commitment as a course held.
        "baseline":          "Two true departures on one phase. Passage one now has a frozen line.",
        "first_bearing":     "Four Active Weeks. The first Passage has found its bearing.",
        "first_watch":       "Passage one has made Landfall. The first voyage is yours.",
        "trim_the_sails":    "The second departure is charted. Trim the sails for what follows.",
        "steady_hand":       "Passage two has reached its midpoint. The needle is steady in your hand.",
        "set_the_course":    "A second Landfall. The Passage is proven from departure to shore.",
        "cross_bearing":     "Three voyages behind you; Passage four now has its crossing line.",
        "true_north":        "Passage four has reached its bearing. Your direction is true.",
        "held_course":       "Four Passages complete. Weather changed; your direction did not.",
        "master_of_seasons": "Seven voyages behind you. The eighth departure belongs to every season.",
        "polaris":           "Passage eight has found Polaris.",
        "great_circle":      "Eight Passages complete. The voyage closes into one great circle.",
    ]
}
