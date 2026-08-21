# Badge audit — Borja's decisions log

Running log of accepted/reworked badge criteria from the v5.1 audit.
Format: badge · verdict · final wording · what changed.

## Accepted as proposed

**Ignition** (Nyra, bronze) — ACCEPTED
> "Train on 8 separate days."
Replaces both the shipped `threshold: 1` (one unfailable workout paid Nyra's Form I) and the
plan-relative v5 wording (`max(4, 2 x plan)`), which was farmable: `planTarget(at:)` ignores its
date argument, so dropping the plan from 4 days to 2 mid-flight halved the requirement. Same wk-2
landing, no dependency on plan history. Expected: wk 2.

**Cycle Closed** (Luma, bronze) — ACCEPTED as proposed. Expected: wk 5.

**Chain Reaction** (Zyn, silver) — ACCEPTED with corrected wording
> "Get every routine in your split rising at once — each one's latest session beating its own last,
> on at least two repeated exercises."
CORRECTION: the review copy said "eight samples per slot" and "within one 14-day window". Both wrong.
It is THREE prior sessions per slot, and there is NO window — the v5 criterion explicitly removed it
("evaluated on its MOST RECENT qualifying session REGARDLESS of recency… a parked red slot stays red
forever"). The earlier proposed rewrite carried the invented window forward; this wording does not.
Net-positive is per WORKOUT (total tonnage across referenced exercises, min 2 referenced), NOT per
exercise — individual lifts may fall. Expected: mo 4.

**Every Angle** (Gosi, silver) — ACCEPTED as proposed. Expected: wk 11.

## Reworked

**Building Charge** (Zyn, silver) — REWORKED at Borja's direction
> "After a light week, come straight back — hit your planned sessions at your normal volume within
> two weeks."
- Dip: a TRAINED week at <= 75% of the trailing 8-week median (never an absent week).
- Answer: within 2 active weeks, planned days met AND volume >= 95% of that median.
CHANGE: `answerPercent` 105 (shipped) / 110 (v5 catalog) -> **95**. Borja: do not make people
artificially inflate volume when they are already hitting recommended volume. Requiring >100% of your
own median to prove a comeback contradicts the volume-landmark system and rewards junk sets. The badge
now measures SPEED of return, not overshoot.

**Marksman** (Torren, silver) — REWORKED
> "Call a lift 3% above your best, leave the call standing two weeks, then land it."
Replaces the shipped evaluator `nthCompletedGoal(threshold: 1) { $0.kind == .prTarget }`, where ANY
completed PR-target goal paid a silver — including one set below current best. Rejected the 4-clause
proposal (freeze best + 3% + 14 open days + 3 chase days + verified crossing) as over-complex: Take Aim
(bronze) already owns declare-and-chase, Bullseye (silver) owns two-calls-plus-precision. Marksman's
distinct verb is LANDING a first real call.
PREREQUISITE: needs `targetDeclaredAt` on Goal. `GoalEditorSheet.save()` currently rewrites
`targetValue` in place, so nothing records what was called or when — no Torren fix above bronze is
enforceable until this lands.

## Batch 3 — 23 reworked/proposed badges (awaiting ruling)

Each carries how it is measured and whether its reference bar is FROZEN (captured once), MOVING (recalculated from recent training) or NONE (a plain count).

| badge | wk | ref | proposed | how it's measured |
|---|---|---|---|---|
| **Clockwork** | 17 | moving | Keep 54 of your last 60 workouts full-size — no half-sessions. | Each of your last 60 workouts is compared to a bar set by your own bigger sessions from that same stretch of 60 — a session counts as 'full' if it's at least 40% as big as that bar. That bar recalculates every time you log a new workout, and you need 54 of your last 60 sessions to clear it. |
| **Hidden Reserve** | 33 | frozen | Break a four-session plateau on three lifts you have each trained for five months. | For three lifts, the app watches for a plateau — four sessions in a row where your per-set output doesn't beat the best you'd ever hit on that lift right before the flat streak began. You pass that lift once a later session finally beats that locked-in, pre-plateau best. Each lift also needs about five months of real history behind it before a plateau can even be flagged. |
| **Full Spectrum** | 34 | none | Bank 28 weeks in which six muscle groups each get worked by two different movements. | Each week is checked against a fixed checklist, not against your own history: did six muscle groups each get worked by two different exercises with real sets on both? There's no personal average involved. You need 28 such weeks banked over your training life, in any order. |
| **True North** | 34 | frozen | Don't let any strength region fall below where it was three months ago, for 20 of the next 24 weeks. | For each major strength area, the app locks in your best lift there as of the day a 24-week tracking window opens, then checks week by week whether you're still at or above that locked-in level. You pass by staying at or above that frozen starting point in at least 20 of those 24 weeks; a fresh window with a newly locked-in level opens every week. |
| **The Clockspire Engine** | 60 | moving | Train on every one of your regular gym days in 26 different weeks. | The app looks at your last several months of active weeks to figure out which weekdays you actually train on regularly — that list updates automatically as your habits change. A week counts toward the badge only when you hit every one of those regular weekdays that same week. You need 26 such weeks total, lifetime, in any order. |
| **Called Shot** | 64 | frozen | Land a call 5% above your best in every body region, counting only one per month. | For each call you make, the app freezes your current best-ever result on that lift the instant you declare it, then sets a target 5% above that frozen number. You land the call when a later set beats that fixed target. You need one landed call in every major muscle area (six total), and only one landed call counts per calendar month, so it takes at least six months no matter how fast you go. |
| **Eternal Flame** | 66 | frozen | Hit your weekly plan 60 weeks in a row — every 4 clean weeks banks a pass, up to 3, so a week off never ends the run. | Each week is checked against your declared weekly training plan — how many days you said you'd train — with a backstop that also checks it against your actual typical practice over recent months, so a plan you've deliberately set too low can't make weeks artificially easy to pass. You need 60 such weeks in a row; every four clean weeks banks a pass (up to three) so one missed or absent week doesn't end the run. |
| **Deadeye** | 70 | frozen | Put a three-month deadline on a call, then land it before the deadline. | You declare a target 3% above your current best on a lift — frozen the moment you declare it — and commit to a deadline three to four months out, also fixed at that same moment. You pass only if a later set beats that frozen number before the deadline you named. |
| **Range Warden** | 76 | frozen | Keep a called target running in 16 separate months, and land a call in every strength region. | Whenever you name a call — a target a set percentage above your current best on a lift, frozen the moment you declare it — a month counts toward this badge if you either land that call, or spend at least three days that month lifting at 90% or more of what your best was at the moment you declared it. You need 16 such months, lifetime, non-consecutive, plus at least one landed call in every major strength area. |
| **Master of Arms** | 78 | none | Bank 56 weeks in which every muscle group got trained, each from two different angles. | Each week is checked against a fixed checklist, not your own averages: did every muscle group get real working sets that week, and — looking back over the last few months — was each group hit by at least two different exercises on at least two different days? Weeks that clear both bank a credit; you need 56 of them, lifetime, in any order. |
| **Wellspring Eternal** | 81 | moving | Cover every muscle group in 66 weeks out of any 84. | Each week, for every muscle group, you need a minimum amount of real work, plus at least 30% of what that group's typical week has looked like over your last couple of months — so the personal bar per group tracks your own recent normal and keeps recalculating as you go. You need at least 66 weeks that clear this within any rolling 84-week stretch. |
| **Age of Atlas** | 87 | frozen | Lift 5% more weight per week across six months than you did in the six before, without any muscle group's share falling by half. | The app compares two six-month chunks of your training back to back: your average weekly weight lifted in the six months right before a comparison point, versus the six months after. The 'before' number locks in once that earlier block ends. To pass, your later average has to beat that locked-in earlier number by at least 5%, without any muscle group dropping to less than half its former share of your work. |
| **Greencrown** | 89 | moving | Answer your low weeks with a normal week for 88 weeks running — six misses allowed — and set a new all-time high in three separate months. | 'Normal' is a rolling average of your last couple of months of trained weeks, recalculated continuously — a week counts as a dip if it falls to 80% or less of that rolling average. A dip is fine as long as a week in the following couple of weeks climbs back up to that same rolling average; the app tolerates up to six dips that never get answered across an 88-week run. Separately, you also need to set a genuine new lifetime-best training week in three separate calendar months somewhere in that stretch. |
| **The Great Circle** | 106 | none | Log 96 training weeks inside phases you held for 20 weeks or longer. | This one is pure counting, no comparisons: you declare a training phase (like bulking, cutting, or maintaining), and once you've held that same declared phase for 20 weeks or more in a row (short gaps allowed), every week inside it banks toward a lifetime total of 96 weeks. |
| **Peak Week** | 13 | moving | Move 25% more weight in one week than your typical training week. | Compares one big week against your own recent normal: the app looks at your last dozen or so weeks of real training, finds both the middle value and the average of how much weight you moved, and you pass if one week beats the middle value by 25% and is at least as high as the average. This keeps recalculating based on your most recent training. |
| **Steady Hand** | 16 | frozen | Hold your top-set weights on all but one muscle group for 8 straight weeks. | When you declare a training phase, the app locks in your current top-set weight for each muscle group at that moment. For the next eight weeks running, you pass each week if all but one muscle group is still at or above that locked-in weight (with a bit more slack if you've declared a cutting phase). |
| **Complete Formation** | 22 | none | Go 6 weeks adding at most one new lift, training at least 12 you already know. | Pure counting, no comparisons to your own history: over six weeks running, you can add at most one exercise you've never done before, while training at least 12 exercises you already know, at least twice a week. |
| **Rising Current** | 25 | frozen | Slip 7% off your peak training power, then climb back past it. | The app tracks your all-time-best overall training-output score. If that score drops to 93% or less of its peak, the badge arms and locks in that peak as your target. You pass when a later week's score genuinely beats — not just reaches — that locked-in target. |
| **Nothing Goes Cold** | 40 | none | Go 20 weeks without letting any muscle group sit a fortnight untouched. | For every muscle group, the app just watches the calendar: as long as you give each group real work at least once every two weeks, you're fine. Keep that up for every group, for 20 weeks running, and you pass. No comparison to your own averages — just a fixed two-week clock per group. |
| **Bottomless** | 54 | none | Train 20 different lifts on 8 separate days each. | Pure counting, no comparison to your own averages: log at least 20 different exercises, each on at least eight separate days over your training life, spread across your main muscle groups. |
| **Storm Unbound** | 58 | frozen | Fall 12% off your peak training power, then climb past it. | Same idea as a comeback badge: your all-time-best overall training-output score has to fall to 88% or less of its peak, which locks in that peak as your target. You pass only when a later week's score genuinely climbs back past that locked-in number. |
| **Still Thunder** | 68 | frozen | Reclaim three separate 5% dips with most workouts improving through each climb. | Same comeback idea as Rising Current, but three separate times over your training life: your all-time-best score has to dip by 5% (locking in that peak as the target each time), then you climb back to beat it. During each climb, at least 70% of your individual workouts also need to be real improvements over your own recent norms, not just the final number. |
| **The Keystone** | 74 | moving | Hit every muscle group's weekly set range in 8 of 12 weeks, with the quarter no lighter than usual. | Two things both have to hold. First, in eight of twelve weeks running, every muscle group's weekly work has to land inside a healthy range — a fixed range, not compared to your own history. Second, your total weight moved across the full twelve weeks has to be at least twelve times your typical week, where 'typical' is the middle value of your last several months of training and keeps recalculating as you go. |

### Two design cautions raised

- **Eternal Flame** — The design intends the weekly bar to be whatever plan was actually declared and in effect at that time (fixed per period), but the write-up itself flags that, as currently built, the app applies your CURRENT plan to your entire past history — so lowering your declared plan today can retroactively make old weeks count as met and unlock most of the badge in one move. The document calls this an unresolved 'ship blocker.' Until that's fixed, the comparison behaves as an editable, after-the-fact target rather than a genuinely frozen one, which undercuts a badge whose whole point is an honest, unbroken 60-week streak.

- **Range Warden** — The 'keep a call running' path checks your lifts against your best AT THE MOMENT you named the call — a number that stays frozen and never updates as long as you leave that declared call standing without editing it. Since real strength grows over months, a lifter can name one modest call early on and then coast indefinitely: once actual strength has moved well past that old frozen number, hitting 90% of it every month becomes trivial rather than a real chase. For a badge meant to reward sustained pursuit of a stretch target, this frozen reference gets easier over time instead of staying a genuine challenge.

### Reference-type tally
11 frozen · 6 moving · 6 none. The frozen/moving choice is the single most consequential
design decision per badge: a hold-your-ground badge on a MOVING bar can never fail you
(you drift down and the bar drifts with you), and a growth badge on a FROZEN bar gets
easier the longer you wait.

### Clockwork — measurement detail (asked directly)
"Full-size" never reads a plan. Session size = counted hard sets (primary 1.0, secondary 0.5;
warm-ups and sub-load-floor sets excluded). The bar = the 60th percentile of your last 60
sessions, recomputed each time you finish one. A session is full at >= 40% of that bar.
The 60th percentile (not the median) is deliberate: it stops junk sessions dragging the bar
down to meet themselves. Only the first session of each day counts, so one workout cannot be
split into three to pad the sample. The bar MOVES by design — Clockwork claims "I don't do
half-sessions", which only means anything relative to current training; holding volume up
over time is Undimmed's job, and that one is frozen.
