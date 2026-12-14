import Foundation
import SettCore

extension UUID {
    /// A deterministic seed from the UUID's bytes — STABLE across process launches,
    /// unlike `hashValue` (which Swift randomizes per process). Use for any seeded
    /// visual chrome that must recompute identically every launch.
    var stableSeed: Int {
        withUnsafeBytes(of: uuid) { raw in raw.reduce(0) { ($0 &* 31) &+ Int($1) } }
    }
    /// FNV-1a fold of the UUID bytes — a stable 64-bit seed for the LCG generators.
    var stableSeed64: UInt64 {
        withUnsafeBytes(of: uuid) { raw in
            raw.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }
        }
    }
}

// MARK: - Motivation (context-aware quotes between exercises)

/// The situation the lifter is in right now — chosen from sleep, layoff, and how
/// this session is actually going. Drives which pool a between-exercise quote is
/// pulled from.
enum MotivationContext {
    case push       // default — keep pushing, break limits
    case lowSleep   // ran on little sleep
    case offDay     // readiness down, or this session is underperforming
    case comeback   // first session back after a long layoff
    case cutting    // training in a deficit — celebrate retention, not just growth
}

/// The concrete state a patron reacts to beneath Home's scouter reading.  Unlike the
/// workout's broader motivation contexts, these are deliberately about what changed
/// since the user last looked (or what today asks of them).
enum HomeReadingContext: Hashable {
    case climbed
    case slipped
    case streakAtRisk
    case restDay
    case firstSessionBack
    case steady
}

/// Deterministic quote pools (never `.random` — selection is seeded so the same
/// transition always shows the same line). Voice matches the app: terse, all-caps
/// punches mixed with sharper aphorisms; DBZ-flavoured but originally phrased.
enum MotivationQuotes {
    static let push: [String] = [
        "PROGRESS OVER PERFECTION.",
        "There's one thing a warrior always keeps… THEIR PRIDE.",
        "Shatter your limits. Push into the domain of the gods.",
        "The chamber doesn't ask how you feel. Only that you enter.",
        "Every limit is a door. Kick it off the hinges.",
        "BREAK YOUR OWN RECORD. The old you was only a warm-up.",
        "Strength is what remains after you refuse to stop.",
        "ONE MORE REP. That's where the old you dies.",
        "Pride is earned in the reps nobody clapped for.",
        "The ceiling you fear is just today's floor. CLIMB PAST IT.",
        "The iron remembers effort, not potential. Spend some.",
        "Push until the weight forgets it was ever heavier than you.",
    ]

    /// Ran on little sleep — smart-effort framing, not martyrdom. Respect the lifter
    /// for showing up, then steer toward scaling down and sleeping tonight. Luma's
    /// domain: presence over heroics; the Recovery Protocol counts a light day.
    static let lowSleep: [String] = [
        "Low fuel — trim the volume, keep the habit.",
        "Show up, scale down, sleep tonight. The scanner counts presence, not heroics.",
        "Tired is data. Log a light one and rest hard.",
        "Under-slept means under-load. Keep the streak, spare the body.",
        "Half a tank still moves. Ease the sets, then go recover.",
        "Do the minimum today, then go recover. Rest is training too.",
        "A light session and a full night's sleep both count. Take both.",
        "Short on rest? Short the sets. Presence beats punishment.",
    ]

    static let offDay: [String] = [
        "You don't rise on your best days. You rise on THESE.",
        "The base is poured on bad days. Add more concrete.",
        "Anyone trains when strong; champions train when it hurts.",
        "Show up flat, leave forged — dull days sharpen the blade.",
        "You won't set records today — set STANDARDS instead.",
        "Losing to the weight today? Return and collect the debt.",
        "Slow is still forward. Ugly is still work. CONTINUE.",
        "The weight didn't get heavier — you got humble. Lift anyway.",
    ]

    static let comeback: [String] = [
        "Welcome back. The rust burns off faster than you fear.",
        "You didn't lose it. You set it down. PICK IT BACK UP.",
        "Momentum forgives the pause. Move once and it comes home.",
        "The comeback starts quiet. One session, then the fire remembers.",
        "The chamber kept the door open. Walk back through it.",
        "The layoff ends the second you touch the bar again.",
        "Every legend has a return chapter. Write yours today.",
        "You're not behind — you're reloading. Rebuild the streak.",
    ]

    /// Training in a deficit — hold the ceiling, climb pound-for-pound. A dip is
    /// the toll for getting lean, never a failure.
    static let cutting: [String] = [
        "LIGHTER FRAME, SAME FIRE. The Scanner still flags you as a threat.",
        "You held the ceiling on an empty tank. That reading counts double.",
        "Mass fell, power didn't — pound-for-pound, you just ascended.",
        "A dip in the cut is toll paid on the road to lean, not ground lost.",
        "Fuel runs low; output holds. THAT is discipline wearing a number.",
        "Defend the line. Steel doesn't rust because the plates got lighter.",
        "The bar stayed put while your bodyweight walked off. Math favors you.",
        "Every held rep in a deficit is armor you keep when the tanks refill.",
    ]

    /// Your chosen patron's own between-set push, in their voice. Only the default
    /// `.push` context routes through the patron — the situational pools (lowSleep,
    /// offDay, comeback, cutting) stay purpose-written, because "scale down and sleep"
    /// shouldn't change tone just because you follow a different voice. A patron
    /// without a bank (or none selected) falls back to the house `push` pool.
    static let pushByPatron: [CharacterKey: [String]] = [
        .vego: [   // the Ember Prince — proud, competitive, terse
            "AGAIN. The old number is beneath you now.",
            "Pride is the rep no one clapped for. Take it.",
            "You set the standard. Now outclass it.",
            "A prince doesn't plateau. CLIMB.",
        ],
        .gosi: [   // the Bottomless — cheerful, endless, hungry for more
            "MORE. There's always more in the well.",
            "Ha! Loved that one. Give me another.",
            "You're only just warm. Keep going!",
            "The well never runs dry — and neither do you.",
        ],
        .barok: [  // the Mountain — stoic, heavy, immovable
            "Move the weight. Nothing else matters.",
            "Stone doesn't rush. Set. Lift. Repeat.",
            "Heavy is honest. Pick it up.",
            "The mountain was built one stone at a time.",
        ],
        .nyra: [   // streaks & discipline — steady, warm, relentless
            "Show up. That's already the win. Now one more.",
            "Keep the flame lit. One rep feeds it.",
            "Consistency is the superpower. Prove it again.",
            "The streak is watching. Don't blink.",
        ],
        .torren: [ // goals & precision — tactical, exact
            "On target. Reset. Next rep.",
            "You called the shot. Now land it.",
            "Precision beats ferocity. Dial it in.",
            "Every rep is a checkpoint. Clear it.",
        ],
        .luma: [   // recovery & data — calm, clinical, caring
            "Readings are green. Proceed.",
            "Form's clean, output's steady. Continue.",
            "Measured effort, measured gains. Go.",
            "The body's answering well. Ask again.",
        ],
        .zyn: [    // momentum & hidden power — sly, underdog
            "Feel that? That's momentum. Don't stop.",
            "They underestimate you. Keep proving it.",
            "The kid's got another gear. Find it.",
            "Quiet power, loud results. Go.",
        ],
        .orin: [   // the Compass — patient navigator
            "Find your footing. Then take the next step.",
            "One clean rep. Keep that bearing.",
            "Long passage ahead. Choose a pace you can hold.",
            "Steady hands. Eyes on the next mark.",
        ],
    ]

    /// Home reactions keep the same eight voices as the workout, but respond to a
    /// measured state instead of rotating decorative copy.  There are two lines per
    /// state so repeated readings do not become a single canned catchphrase; selection
    /// is still deterministic through `seed`.
    private static let homeByPatron: [CharacterKey: [HomeReadingContext: [String]]] = [
        .vego: [
            .climbed: ["The reading rose. Good. Make the old number look small.",
                       "Higher. As expected. Do not make me lower my standards."],
            .slipped: ["The number slipped. Your ceiling did not. Take it back.",
                       "A lower reading is an insult, not a verdict."],
            .streakAtRisk: ["The flame needs a session. Pride does not miss its mark.",
                            "Your week is asking a question. Answer it under the bar."],
            .restDay: ["Bank the rest. Tomorrow, spend it like royalty.",
                       "Even a prince sheaths the blade before the next fight."],
            .firstSessionBack: ["You returned and the scanner noticed. Continue.",
                                "Rust gone. Pride intact. Now climb."],
            .steady: ["The reading holds. Holding is only permission to climb.",
                      "Stable. Do not confuse that with finished."],
        ],
        .gosi: [
            .climbed: ["Ooh, the number grew! There's always room for more.",
                       "Higher already? Good. I'm still hungry."],
            .slipped: ["A little dip leaves more to eat on the way back up.",
                       "The well is deep. One low reading cannot empty it."],
            .streakAtRisk: ["One more session feeds the whole week. Let's eat!",
                            "The week's plate isn't clean yet. I saved you a spot."],
            .restDay: ["Rest fills the well. Let it fill all the way.",
                       "Quiet day! The appetite comes back bigger tomorrow."],
            .firstSessionBack: ["You're back! The chamber kept everything warm.",
                                "There you are. I knew the well wasn't empty."],
            .steady: ["Plenty in the tank. What shall we train next?",
                      "The number's steady and the menu is endless."],
        ],
        .barok: [
            .climbed: ["The reading rose because the work had weight.",
                       "Higher. Stone remembers every load you carried."],
            .slipped: ["Mountains weather storms. They do not move.",
                       "The reading fell. The foundation remains."],
            .streakAtRisk: ["One stone is missing from this week. Set it.",
                            "Finish the week's foundation. Then let it harden."],
            .restDay: ["Let the foundation settle. Weight can wait one day.",
                       "Stillness is part of carrying something heavy."],
            .firstSessionBack: ["You returned. The mountain kept your place.",
                                "The first weight moved again. That is enough for today."],
            .steady: ["The reading holds. Build beneath it.",
                      "Stable stone. Add the next layer when ready."],
        ],
        .nyra: [
            .climbed: ["Reading increased. The pattern is working.",
                       "Output up. Consistency has entered the result."],
            .slipped: ["Variance detected. The line survives if you return to it.",
                       "One lower sample does not break a disciplined system."],
            .streakAtRisk: ["The weekly pattern needs one more data point.",
                            "Continuity window closing. A session preserves the line."],
            .restDay: ["Recovery day logged. Consistency includes restraint.",
                       "No session required. The system is recharging."],
            .firstSessionBack: ["Signal reacquired. The record continues from here.",
                                "Return confirmed. Rebuild the line one day at a time."],
            .steady: ["Reading stable. Pattern intact.",
                      "No drift detected. Keep the system honest."],
        ],
        .torren: [
            .climbed: ["Reading up. The target moved because you hit it.",
                       "Measured gain. Set the next mark above it."],
            .slipped: ["Below the mark. Correct the miss; do not explain it.",
                       "A miss is useful when the next shot is deliberate."],
            .streakAtRisk: ["The week's target is still live. Close it out.",
                            "One objective remains. Execute."],
            .restDay: ["Stand down today. Recovery is in the plan.",
                       "No wasted motion. Rest because the schedule says rest."],
            .firstSessionBack: ["Target reacquired. Start with the shot in front of you.",
                                "You're back on the line. Aim before you add force."],
            .steady: ["On mark. Hold your form and choose the next target.",
                      "Reading steady. Precision before escalation."],
        ],
        .luma: [
            .climbed: ["Oh, that's a clean rise. Your inputs are working.",
                       "Reading up! I love it when the data behaves."],
            .slipped: ["Small downturn. Useful data, not a diagnosis.",
                       "The signal dipped. Let's recover before we overcorrect."],
            .streakAtRisk: ["The week needs one more sample—but only if recovery agrees.",
                            "A session closes the loop. Keep it measured."],
            .restDay: ["Perfect. Today the adaptation gets laboratory time.",
                       "Rest protocol active. Please don't interrupt the experiment."],
            .firstSessionBack: ["Signal restored! We'll calibrate from this session.",
                                "Welcome back. Easy inputs first; clean data follows."],
            .steady: ["Readings stable. That's a very good kind of boring.",
                      "Everything's holding. Let recovery finish its work."],
        ],
        .zyn: [
            .climbed: ["…higher. Told you there was another gear.",
                       "The number jumped. Quiet power still counts."],
            .slipped: ["It dipped. Good thing rebounds are our specialty.",
                       "Down isn't done. It's just where the spring loads."],
            .streakAtRisk: ["The week's almost gone. We only need one opening.",
                            "One session keeps the momentum from going quiet."],
            .restDay: ["Let it coil today. Tomorrow we spring.",
                       "Quiet day. Hidden power likes those."],
            .firstSessionBack: ["…there you are. Let's make the return louder than the gap.",
                                "Back already? Good. The rebound starts here."],
            .steady: ["Still there. Still stronger than they think.",
                      "The reading holds. Momentum is waiting underneath."],
        ],
        .orin: [
            .climbed: ["Higher ground. Look back at the distance you covered.",
                       "The reading rose. Mark this spot on the chart."],
            .slipped: ["A little drift. Take your bearings again tomorrow.",
                       "Headwinds today. Give yourself time to adjust."],
            .streakAtRisk: ["The week is closing. Where can you fit your next session?",
                            "Check the chart. There's still time to train this week."],
            .restDay: ["Drop anchor. Today is for rest.",
                       "A quiet harbor. Stay a while."],
            .firstSessionBack: ["Welcome back. I kept your place on the chart.",
                                "There you are. Shall we pick up the passage?"],
            .steady: ["Right on course. Hold this pace.",
                      "The compass is quiet. Keep this heading."],
        ],
    ]

    private static func pool(for context: MotivationContext) -> [String] {
        switch context {
        case .push: push
        case .lowSleep: lowSleep
        case .offDay: offDay
        case .comeback: comeback
        case .cutting: cutting
        }
    }

    /// A stable, seeded pick — recompute-safe, never `.random`.
    static func line(for context: MotivationContext, seed: Int) -> String {
        let pool = pool(for: context)
        guard !pool.isEmpty else { return "KEEP PUSHING." }
        return pool[((seed % pool.count) + pool.count) % pool.count]
    }

    /// Patron-voiced pick: the default `.push` speaks in the active patron's voice;
    /// every other (situational) context keeps its purpose-written pool.
    static func line(for context: MotivationContext, patron: CharacterKey, seed: Int) -> String {
        if context == .push, let pool = pushByPatron[patron], !pool.isEmpty {
            return pool[((seed % pool.count) + pool.count) % pool.count]
        }
        return line(for: context, seed: seed)
    }

    /// A deterministic, state-responsive Home line in the active patron's voice.
    static func homeLine(for context: HomeReadingContext, patron: CharacterKey,
                         seed: Int) -> String {
        let pool = homeByPatron[patron]?[context]
            ?? homeByPatron[patron]?[.steady]
            ?? pushByPatron[patron]
            ?? push
        guard !pool.isEmpty else { return "READING STABLE." }
        return pool[((seed % pool.count) + pool.count) % pool.count]
    }
}
