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

**Lossless** (Luma, bronze) — ACCEPTED as proposed. Expected: wk 5.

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

**Bounce Back** (Zyn, silver) — REWORKED at Borja's direction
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
