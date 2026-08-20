# sett — Catalog v5: 96 badges, 4-state domains, scouter evolutions

**Borja's locked shape (Jul 29 2026): 3 bronze / 3 silver / 3 gold / 3 legendary per character.**
Slot payouts by COUNT within a band — the **1st** badge you earn in a band pays that band's **form rung**,
the **2nd** its **scouter rung**, the **3rd** its **domain rung** (realm state). Payout order is a config
choice ("or vice versa" is one constant).

Every band has three roles: **Spark** (arrival), **Instrument** (craft), **Tenure** (holding it over time —
the one slot where duration-scaling is legitimate, once per band). Pacing is staggered inside each band so
only the band-first badge hits the original targets; the catalog is deliberately a **two-year game**:
bronze wk2-4/6/10 · silver mo1-3/3-5/5-7 · gold mo3-6/6-9/9-14 · legendary mo12/15-20/20-30.

Design provenance: 8 domain agents (salvaging the band-test criteria + every audit fix) → 3 adversarial
auditors (distinctness / pacing / laws+farm) → fix pass. 11 blockers found and fixed; audit verdicts:
the 3-role structure holds (no band's third badge is a bare rescaled number), the 96-badge curve has no
dead zone over ~4.3 weeks through month 30, rings are criterion-bound, no PR leakage outside Vego/Torren.
**Prerequisites**: the four engine-defect fixes (instant first-exposure verification, hard-set load floor,
net-positive isNew, planTarget date) + `targetDeclaredAt` (Torren) + `phaseRaw` (Orin) + the shared
`bucketFloorPercent: 50` qualifying-PR predicate.

## Art bill for image generation
- **32 realm backdrops** — 8 realms × 4 states (prompts below, REALM_BASE conventions: 9:16 full-bleed
  painterly, ~1206×2622, upper-left third calm/dark for text, no characters/faces/text).
- **~90 badge sigils** — one scene sentence per badge below, appended to SIGIL_BASE (centered heraldic
  emblem, engraved relief, thin cyan rim; rarity cues: bronze = NO frame language · silver = restrained
  brushed-steel internal relief · gold = plain molten gold · legendary = contained prismatic edge accent;
  exact counts spelled in CAPS; never an outer app-icon frame). Existing v3 sigils are reused where key
  says *reuse*.
- **0 scouter images** — all four stages per chassis are parametric vector details (specs below).
- Portraits: unchanged — the 25-portrait plan in docs/form-art-plans-2026-07.md still stands.

Generate with `Tools/gen_exercise_art.py only <key>` (model gemini-2.5-flash-image, 1:1 for sigils,
9:16 for realms) → `ART_SRC=Tools/exercise-art python3 Tools/prep_art_assets.py`. Realm-state keys:
`Realm_<char>_<state>` (extend asset_name() prefix rules for `Realm_` — already kept — and add
Character/state naming). Sigils: `Badge_<key>` (kept by prefix rule).

---

# Vego, the Ember Prince — *records / strength*

## BRONZE band — pays Form **Awakened** · scouter **iron** · realm **THRESHOLD**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **New Ceiling** `new_ceiling` (reuse) | Set your first confirmed personal record on any exercise — records start counting once you've trained a lift on 4 different days. | wk 2-4 | prEvents |
| 2nd pays SCOUTER | instrument | **Clean Break** `clean_break` (new) | Beat a personal record by 5% or more on a lift trained 6+ days that's at least half as heavy as your best in that muscle area. | wk 5-7 | Best margin ever posted on an eligible lift / 5% (a 3% break shows 60%) |
| 3rd pays DOMAIN | tenure | **Ember Vigil** `ember_vigil` (new) | Set at least one personal record every week, 4 weeks in a row, on lifts at least half as heavy as your best in that area. | wk 8-10 | Best consecutive qualifying-PR-week run / 4 |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**New Ceiling** `new_ceiling`
- Criterion: {threshold: 1}. Grant at analysis.prEvents[0]: the first day-best e1RM on any exercise that exceeds that exercise's own verified best. No bucket floor at this rung — the PR pipeline itself is the gate: an exercise's PRs only start counting on its 4th distinct training day (prVerification.minPriorDistinctDaySessions default 3), and any day-best >15% above the verified best (provisionalAboveFraction: 0.15) is quarantined until confirmed within 10% (verifyWithinFraction: 0.1) on a later distinct day.
- Gate: None — the 4-exposure PR-arming rule is the intrinsic gate; no historyWeeks key.
- Farm-proofing: The 4-exposure rule kills the never-logged-exercise instant-PR trick at the bottom of the ladder; one session yields at most one PR event per exercise; day-bests >15% above the verified best quarantine until re-proven on a later day. Nothing user-configurable feeds it.
- Ring: prEvents.count / 1 — a single arc that seals at the first verified record.
- Sigil scene: *A low engraved stone lintel split at its center, with EXACTLY ONE blue flame tongue rising through the break above the line.*

**Clean Break** `clean_break`
- Criterion: {marginPercent: 5, minPriorDistinctDays: 6, bucketFloorPercent: 50, historyWeeks: 5}. One qualifying verified PR event that beats that exercise's own previous verified best by >= 5% e1RM, on a lift with >= 6 prior distinct training days. A 5-15% jump verifies same-day and counts at the event; a >15% jump counts at its later confirmation. Craft = not scraping past your record but breaking it decisively.
- Gate: historyWeeks: 5 (loggedWeekCount >= 5 at the qualifying event).
- Farm-proofing: The 50% bucket floor makes invented feather-weight lifts ineligible — the margin must be posted on a lift that is at least half your own bucket best. minPriorDistinctDays 6 means the beaten best is not a first-week bootstrap. Residual sandbag (deliberately lowballing early exposures to make +5% cheap) costs the same six real sessions and only exists at bronze scale — accepted and noted. No optional feature (bodyweight, sleep, goals) is touched, so no conditional hole.
- Ring: Best margin ever posted on an eligible lift / 5% (a 3% break shows 60%) — criterion-bound; the wk-5 gate is a separate chip.
- Sigil scene: *An engraved basalt slab parted by EXACTLY ONE clean diagonal blade-cut, the upper half lifted slightly, a thin seam of blue flame burning in the gap.*

**Ember Vigil** `ember_vigil`
- Criterion: {consecutiveWeeks: 4, bucketFloorPercent: 50, historyWeeks: 8}. Four CONSECUTIVE ISO weeks each containing >= 1 qualifying verified PR event. Measured as the BEST run ever (permanent per the Jul 23 badges-are-permanent rule) — a later plateau never revokes it, and a broken run restarts without penalty.
- Gate: historyWeeks: 8 at the run-completing event — short by design (bronze tenure, ~wk 10 slot).
- Farm-proofing: Weeks cannot be compressed — no one-session or one-week sweep. Rotating in fake lifts fails twice: each new lift needs 4 distinct-day exposures before its PRs arm, and the 50% bucket floor forces every qualifying PR onto a substantively loaded lift. Law 5 clean: absence is never required, a missed week merely restarts the run. Inherits the fixed engine's load floor on hard sets so junk sessions cannot host the PRs.
- Ring: Best consecutive qualifying-PR-week run / 4 — four pips, the in-flight week lighting on its first PR; gate shown as a chip.
- Sigil scene: *EXACTLY FOUR small blue embers hovering in a level row above a shallow engraved brazier bowl, each ember burning one step taller than the last.*

</details>

## SILVER band — pays Form **Ember Crown** · scouter **steel** · realm **STIRRED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Triple Threat** `triple_threat` (retune) | Set personal records in 3 different muscle areas — like chest, back, and legs — within a single week. | wk 10-13 | Max buckets crowned in any single ISO week / 3 |
| 2nd pays SCOUTER | instrument | **Forge Ladder** `forge_ladder` (retune) | Set 8 personal records on one exercise, each on a different day, all within a single 20-week stretch. | mo 4 | Best in-window per-exercise qualifying-PR count / 8, rendered as a named arc ('6 of 8 on Squat'); gate chip separate |
| 3rd pays DOMAIN | tenure | **Limit Break** `limit_break` (retune) | Rack up 25 lifetime personal records, spread across at least 8 different exercises. | mo 5-6 | min(qualifying PRs / 25, distinct qualifying exercises / 8) |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Triple Threat** `triple_threat`
- Criterion: {threshold: 3, scope: "buckets", historyWeeks: 10}. One ISO week containing qualifying verified PRs in >= 3 DISTINCT STRENGTH BUCKETS (chest / triceps / biceps / shoulders / back / lowerBody; core and .other score nothing). Engine: re-key tripleThreat (ProgressionEngine.swift:1408) from event.muscle to strengthBucketIndex(for:), and add the currently missing meetsHistoryGate(def, at: event.date).
- Gate: historyWeeks: 10 (per Plan 4) — the binding constraint once PRs flow; evaluated at the week's third bucket-crowning event.
- Farm-proofing: The bucket re-key closes the live exploit where one leg day (squat + RDL + hip thrust + calf raise) read as 4 muscles — lowerBody collapses to ONE bucket, so 3 buckets genuinely requires upper-body records spread across the week. Core/.other padding is inert. Bucket membership is compile-time, not user config. The 50% bucket floor stops one-bucket-per-fake-lift seeding.
- Ring: Max buckets crowned in any single ISO week / 3 — criterion-bound; the wk-10 gate is a chip, not the fraction.
- Sigil scene: *EXACTLY THREE upward blade-chevrons fanned from a single engraved anchor point, each tip carrying a small blue flame, with restrained brushed-steel and silver internal relief cues.*

**Forge Ladder** `forge_ladder`
- Criterion: {prsPerExercise: 8, windowWeeks: 20, bucketFloorPercent: 50, historyWeeks: 12}. A SINGLE exercise produces >= 8 qualifying verified PR events on 8 distinct calendar days inside one rolling 20-week window. Group prEvents by exerciseID, slide the window, grant at the 8th in-window event. Raised from the draft's 6/16 per the pacing finding (6 fired before limit_break and before this slot's mo 3-5 window).
- Gate: historyWeeks: 12 at the 8th event, plus the intrinsic gate that the lift needs >= 4 distinct-day exposures before ANY of its PRs count — earliest possible earn is ~12 exposures of one lift.
- Farm-proofing: Applies the audit's fix verbatim: every rung must clear the 50% bucket floor, so the invented 5-lb 'lift' whose whole PR ladder is cheap is ineligible — the laddered exercise must be materially loaded relative to the lifter's own bucket best at EACH event. Day-granular events cap it at 1/day; a quarantined leap yields exactly ONE event on confirmation, never a shortcut; deleting and recreating the exercise resets its 4-exposure arming.
- Ring: Best in-window per-exercise qualifying-PR count / 8, rendered as a named arc ('6 of 8 on Squat'); gate chip separate.
- Sigil scene: *One engraved sword blade standing point-down with EXACTLY EIGHT thin rung-notches climbing its length and blue flame licking from the topmost rung, with restrained brushed-steel and silver internal relief cues.*

**Limit Break** `limit_break`
- Criterion: {threshold: 25, minDistinctExercises: 8, bucketFloorPercent: 50, historyWeeks: 20}. Grant at the 25th lifetime QUALIFYING verified PR event, with the 25 spanning >= 8 distinct exerciseIDs. Threshold 25 per Plan 4; both anti-farm clauses are the audit's fix. Engine: prCountGrant (ProgressionEngine.swift:1400) must start honoring historyWeeks; the hard-coded prestige divisor prEvents.count/10 at :319 must read threshold or the xN pin fires 2.5x too often.
- Gate: historyWeeks: 20, evaluated at the 25th qualifying event — deliberately the deepest silver gate (slot-3, mo 5-7), staggered against triple_threat's 10 and forge_ladder's 12.
- Farm-proofing: The audit's 5-training-day farm (10 invented light lifts x tiny daily bumps) dies on the 50% bucket floor — permanently-light lifts never qualify; the >= 8 distinct-exercise span stops one-lift grinding from doubling with forge_ladder; day-granularity caps each session at one event per exercise; the fixed engine's hard-set load floor and per-week plan evaluation remove the junk-set hosting path.
- Ring: min(qualifying PRs / 25, distinct qualifying exercises / 8) — both are criterion clauses; the 20-wk gate renders as a chip, never inside the fraction.
- Sigil scene: *An engraved gauge ring burst open at its crown, EXACTLY FIVE radial fracture lines escaping the gap with blue flame pressing through, with restrained brushed-steel and silver internal relief cues.*

</details>

## GOLD band — pays Form **Whiteflame** · scouter **gold** · realm **SOVEREIGN**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Scanner-Breaker** `scanner_breaker` (retune) | Push your peak Power Level to 9,000 or beyond — power that breaks the scanner. | mo 4-6 | peakPL / 9000 |
| 2nd pays SCOUTER | instrument | **Rival Slayer** `rival_slayer` (retune) | Defeat Vexeth for real — end a day with your Power Level above the rival's while it stands at Form III. | mo 6-8 | While the rival is at Form III: current PL / rivalPL (capped at 1); before Form III: highestSeenRivalForm / 3 |
| 3rd pays DOMAIN | tenure | **Power-to-Weight** `power_to_weight` (retune) | Raise your Strength Score 10-15% (scaled to your bodyweight) above a baseline locked in after 12 weeks of full-body training. | mo 10-13 | After the baseline seals: (current ssLb - SS_base) / ASK, honestly non-monotone (ssLb is a 90-day rolling bucket-best sum |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Scanner-Breaker** `scanner_breaker`
- Criterion: {threshold: 9000, historyWeeks: 12}. Peak Power Level >= 9,000 — the law-1 sole-exception PL threshold, placed as the gold ARRIVAL: power that breaks the instrument. Coexists with Plan 4's Cracked Lens feat (same event also sets the scanner crack-layer flag — one moment, two payouts, no conflict) and mirrors the Golden Sanctuary journey realm at the same figure.
- Gate: historyWeeks: 12 — the mo-3 band floor; deliberately the shallowest gold gate (slot-1), staggered against rival_slayer's 20 and power_to_weight's 32.
- Farm-proofing: PL = 4xSS x (1 + 0.15V + 0.50C) x ramp. Strength remains at least ~61% of a mature full-lane reading; recent work is strength-relative and capped at 15% of core; consistency has a 12-week half-life and never exceeds 50% of core. Existing intensity, set, same-day and verification filters apply before the math. The 12-day opening ramp blocks a first-week burst.
- Ring: peakPL / 9000 — pure criterion; gate chip separate.
- Sigil scene: *A swept hexagonal lens rendered in plain molten gold, crossed by EXACTLY ONE branching crack running corner to corner with faint blue light behind the fracture.*

**Rival Slayer** `rival_slayer`
- Criterion: {form: 3, requireDefeat: true}. The user's day PL EXCEEDS Vexeth's live PL while the rival stands at Form III. The defeat freezes visibly and counts cycle 1 immediately; rebirth waits for the complete Vego Gold set.
- Gate: historyWeeks: 20 (audit's number), reinforced by the rival machine's own floors: minDaysPerForm 21 and minSessionsPerForm 8 across 3 forms = a hard 63-day / 24-session structural floor beneath it.
- Farm-proofing: Vexeth seeds at max(2500, 1.35x settled PL), compounds independently at 0.5% per active week, and surges to 1.12x current user PL between forms. Growth is absence-frozen, so not training cannot manufacture a win; 21-day and 8-session per-form floors stop a burst from collapsing the arc. His curve never reads the user's recent PL pace.
- Ring: While the rival is at Form III: current PL / rivalPL (capped at 1); before Form III: highestSeenRivalForm / 3 — both criterion clauses, gate as chip.
- Sigil scene: *A straight ceremonial blade rendered in plain molten gold driven point-down through a shattered star of EXACTLY FOUR points, the fragments falling away from the blade.*

**Power-to-Weight** `power_to_weight`
- Criterion: {baselineWeeks: 4, baselineEndMinLoggedWeeks: 12, baselineBucketIntensityPercent: 60, gainHundredthsOfBW: 75, gainCapPercentOfSS: 15, askFloorPercentOfSS: 10, bwTrailingWeeks: 26, bwMinEntries: 3, bwMinDistinctDays: 3, historyWeeks: 32}. BASELINE = the first 4-consecutive-ISO-week window ending at or after logged week 12 in which all SIX strength buckets show verified work AND each bucket's in-window best e1RM is >= 60% of that bucket's app-history best at that time (intensity floor — closes the 90-day-rollout sandbag). SS_base = median ssLb over PER-SESSION plBreakdowns in the window (not 'daily' — breakdowns are per qualifying session). BW_base = the median over ALL bodyweight logs in the 26 weeks trailing windowEnd, VALID only if >= 3 entries on >= 3 distinct days exist in that trail; computed ONCE at the seal and frozen thereafter. ASK = max(0.10 x SS_base, min(0.75 x BW_base_lb, 0.15 x SS_base)); if BW_base is invalid (fewer than 3 distinct-day entries in the trail, including never logged at all), ASK = 0.15 x SS_base (kills the conditional hole). Earn at the first later per-session breakdown where ssLb >= SS_base + ASK. Frozen BW_base keeps the law-4 fix: a cut cannot earn it, a bulk cannot block it.
- Gate: historyWeeks: 32 at the earn — slot-3 gold (mo 9-14); the 12-week baseline-end minimum is a second structural gate.
- Farm-proofing: All three audit findings applied, plus the BW-fabrication blocker: (1) the 60% intensity floor stops setting SS_base low via light-touch presence in all six buckets after old bests age out of the 90-day window; (2) engine fix (a) removes the invented-six-exercises single-session SS spike, and bucket-best attribution should additionally respect the 4-exposure rule as defense in depth; (3) the clamp fixes both the 2x mis-banding and the body-composition unfairness — the 250-lb lifter and the 140-lb lifter both land inside [10%, 15%] of their own SS_base; (4) BW_base can no longer be a single fabricated entry: it needs >= 3 entries on >= 3 distinct days across the 26-week trail or the 0.15 x SS_base fallback applies, a lone typo or plant can never BE the median, and even wholesale fabrication buys at most the bounded 0.15 -> 0.10 softening because the hard ASK floor (0.10 x SS_base) binds regardless of bodyweight — so post-seal deletion undoes nothing AND gains nothing, closing the configure-collect-revert path on this gold tenure.
- Ring: After the baseline seals: (current ssLb - SS_base) / ASK, honestly non-monotone (ssLb is a 90-day rolling bucket-best sum — rotating away can move it backward, and the ring should say so); before sealing: baseline-window completion. Gate as chip.
- Sigil scene: *A balance scale rendered in plain molten gold, one pan bearing a carved stone counterweight and the risen pan bearing a steady blue flame.*

</details>

## LEGENDARY band — pays Form **Sovereign Flame** · scouter **prismatic** · realm **ASCENDED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Singularity Witnessed** `singularity_witness` (retune) | Beat Vexeth's final form twice: complete cycle 1, pass the Vego Gold rebirth gate, then climb and defeat all three forms again. | live forecast | rivalCyclesCompleted / 2 |
| 2nd pays SCOUTER | instrument | **Six Crowns** `six_crowns` (new) | Break records in all 6 muscle areas within 12 weeks — each on a lift trained 10+ days, beating a best that stood 8+ weeks. | mo 16-19 | Best-ever 12-week window's crowned-bucket count / 6 |
| 3rd pays DOMAIN | tenure | **Ember Dynasty** `ember_dynasty` (new) | Set 2+ personal records across 2+ muscle areas every quarter for 8 straight quarters, on lifts trained 10+ days each. | mo 24-27 | Best consecutive qualifying-quarter run / 8 |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Singularity Witnessed** `singularity_witness`
- Criterion: {cycles: 2}. rivalCyclesCompleted >= 2: two true Form-III victories, separated by the first rebirth and a complete second three-form climb.
- Gate: the rival machine itself supplies the structural gates: 21 days and 8 qualifying session-days per form, an independent 0.5%-per-active-week curve, and the complete Vego Gold set before the first rebirth.
- Farm-proofing: the cycle clause is uncompressible: each form has dwell minimums, the rival's independent curve is absence-frozen, and the first rebirth cannot occur until all three Vego Gold objectives are complete. The user cannot accelerate Vexeth by creating PL volatility.
- Ring: rivalCyclesCompleted / 2, with live sub-status for current form, remaining dwell, PL gap, and the first rebirth's Gold gate.
- Sigil scene: *EXACTLY THREE concentric engraved rings collapsing inward toward a single white-core point of blue flame, with a contained prismatic edge accent.*

**Six Crowns** `six_crowns`
- Criterion: {buckets: 6, windowWeeks: 12, minPriorDistinctDays: 10, beatenBestMinAgeWeeks: 8, bucketFloorPercent: 50, historyWeeks: 52}. One rolling 12-week window containing qualifying verified PRs in ALL SIX strength buckets, where each qualifying event (a) is on a lift with >= 10 prior distinct training days and (b) topples a MATURE record — the beaten verified best had stood >= 8 weeks (>= 8 wks since that lift's previous PR event or bootstrap). Compound mastery: breadth x lift-seniority x record-maturity held simultaneously — a deliberate all-fronts peak, not a novice's PR spray.
- Gate: historyWeeks: 52 at the sixth crowning event — but the maturity clause is the real gate: novices cannot have 8-week-old records because they PR too often, so the badge only becomes physically possible once progress has slowed and is then re-forced on every front at once.
- Farm-proofing: Bootstrap-and-break is impossible — a new lift's best is by definition young, and 10 prior distinct days is ~5 weeks of real training per lift before its PRs count; the 50% bucket floor excludes token lifts. The mild hold-back incentive (avoid PRing to age a record) is exactly an accumulation-then-peak block — legitimate periodization, not junk — and law 5 is clean: no logging gap is required, you train the lift throughout while its record stands. Flagging for the sim harness anyway.
- Ring: Best-ever 12-week window's crowned-bucket count / 6 — six pips, one per bucket; gate chip separate.
- Sigil scene: *EXACTLY SIX slender engraved crown-line arcs arranged in a ring around one central blue flame, with a contained prismatic edge accent.*

**Ember Dynasty** `ember_dynasty`
- Criterion: {consecutiveQuarters: 8, prsPerQuarter: 2, bucketsPerQuarter: 2, minPriorDistinctDays: 10, bucketFloorPercent: 50, historyWeeks: 88}. EIGHT consecutive calendar quarters (24 months) each containing >= 2 qualifying verified PR events spanning >= 2 distinct strength buckets, every qualifying event on a lift with >= 10 prior distinct training days. Best-run-ever semantics (permanent). This is the answer to the relentless fatal: cadence with a MATURITY floor and breadth per period is not automatic — PR flow decays after year one, and sustaining two substantive multi-front records per quarter into year two requires deliberate progression blocks, which is precisely the 2-year game.
- Gate: historyWeeks: 88 (~mo 20) at the run-completing event — a floor, not the content; the 8-quarter structure is uncompressible.
- Farm-proofing: No session, week, or even year can sweep it. Lift rotation cannot cheese it: a rotated-in lift needs 10 real distinct days before its PRs count, and the 50% bucket floor keeps every qualifying record substantive — after that investment its PRs ARE real training progress. The 2-bucket-per-quarter clause blocks one-lift grinding. Law 4 clean (no phase demanded), law 5 clean (a missed quarter restarts the run, absence never required). The honest failure mode is a genuine multi-quarter plateau — the intended legendary difficulty.
- Ring: Best consecutive qualifying-quarter run / 8 — eight pips, the in-flight quarter lighting at its 2nd qualifying PR in its 2nd bucket; gate chip separate.
- Sigil scene: *A tall engraved high-backed throne silhouette bearing EXACTLY EIGHT small flame marks descending its spine like a lineage column, one white-core blue flame seated at its heart, with a contained prismatic edge accent.*

</details>

## Realm: The Ember Throne — four states

*A colossal throne-hall carved from near-black navy basalt inside a dormant caldera: a high-backed obsidian throne on a stepped hexagonal dais anchored in the lower-right third, two receding rows of hexagonal basalt columns entering from the lower left, engraved floor channels radiating toward the dais, standing iron braziers between the columns, and a tall natural chimney vent rising above the throne toward a sliver of sky. The upper-left third of every state stays calm, dark cavern haze — the composition lock for overlaid text. Every flame in this hall is blue; the stone's only warmth is molten gold in the engravings, and crimson never enters (crimson is Vexeth's alone).*

### THRESHOLD
Dormant and cold — the gates just opened: unlit ash-capped braziers, hairline buried gold in the floor channels, one small blue ember hovering over the empty seat, a single pale shaft from the vent.

```
Full-bleed 9:16 painterly fantasy backdrop, 1206x2622 portrait, rich matte digital painting with soft volumetric light and crisp edge highlights. A colossal DORMANT throne-hall carved from near-black navy basalt (#0A0D12 depths, #0D1424 stone masses, #1B2A4A faintly lit planes) inside a dead volcano: a high-backed obsidian throne on a stepped hexagonal dais anchored in the LOWER-RIGHT third of the frame, two receding rows of hexagonal basalt columns entering from the lower left, engraved floor channels radiating toward the dais, cold standing iron braziers capped with ash between the columns, and a tall natural chimney vent rising above the throne. The hall has just been unsealed: everything is cold and still, thin ash motes drift in the air, a single pale blue-white moonlight shaft falls from the vent onto the dais steps, and the engraved floor channels hold only the faintest hairline glow of deep dim gold (#F5A623, buried and sleeping) as if embers wait far below the stone. EXACTLY ONE small blue ember flame (#2FB9F2 with a #7FE3FF core) hovers above the empty throne seat, its light barely touching the armrests. COMPOSITION LOCK: the upper-left third of the frame stays calm, dark and empty — only faint cavern haze — reserved for overlaid interface text. Gold appears ONLY in the #F5A623-#FFD34D family and only as the buried channel glow. No crimson, no red, no orange anywhere — all flame is blue. No characters, no figures, no faces, no creatures, no text, no letters, no digits, no watermark, no border or frame.
```

### STIRRED
Systems light, motion begins: molten gold floods the floor channels and runs toward the dais, the nearest braziers kindle low blue flames, heat shimmer rises, the throne gains a soft waking backlight.

```
Full-bleed 9:16 painterly fantasy backdrop, 1206x2622 portrait, rich matte digital painting with soft volumetric light and crisp edge highlights. A colossal WAKING throne-hall carved from near-black navy basalt (#0A0D12 depths, #0D1424 stone masses, #1B2A4A lit planes) inside a dormant volcano: a high-backed obsidian throne on a stepped hexagonal dais anchored in the LOWER-RIGHT third of the frame, two receding rows of hexagonal basalt columns entering from the lower left, engraved floor channels radiating toward the dais, standing iron braziers between the columns, and a tall natural chimney vent rising above the throne. The hall is stirring: molten-gold light (#F5A623 to #FFD34D) floods the engraved floor channels and visibly RUNS toward the dais like waking veins, the nearest braziers have just kindled with low steady blue flames (#2FB9F2, #7FE3FF cores) while the farthest remain dark, faint heat shimmer rises off the lit channels, loosened dust sifts down from the column capitals, and the throne is backlit by a soft low blue glow gathering behind its high back. COMPOSITION LOCK: the upper-left third of the frame stays calm, dark and empty — only faint cavern haze — reserved for overlaid interface text. Gold appears ONLY in the #F5A623-#FFD34D family and only in the channel glow and engraving light. No crimson, no red, no orange anywhere — all flame is blue. No characters, no figures, no faces, no creatures, no text, no letters, no digits, no watermark, no border or frame.
```

### SOVEREIGN
Full glory — the flagship: every brazier roaring blue, a towering calm mantle of banded blue flame behind the throne rising into the chimney, blazing gold fissures, ONE thin gold crown-line arc floating above the throne back, polished floor reflections.

```
Full-bleed 9:16 painterly fantasy backdrop, 1206x2622 portrait, rich matte digital painting with soft volumetric light and crisp edge highlights. A colossal throne-hall IN FULL GLORY, carved from near-black navy basalt (#0A0D12 depths, #0D1424 stone masses, #1B2A4A lit planes) inside a living volcano: a high-backed obsidian throne on a stepped hexagonal dais anchored in the LOWER-RIGHT third of the frame, two receding rows of hexagonal basalt columns entering from the lower left, engraved floor channels radiating toward the dais, standing iron braziers between the columns, and a tall natural chimney vent above the throne. Every brazier roars with tall blue flame (#2FB9F2 bodies, #7FE3FF inner tongues); behind the throne a towering CALM mantle of banded blue flame rises unhurried up into the chimney vent, its bands stepping from #2FB9F2 through #7FE3FF; the engraved floor channels and dais fissures blaze with molten gold (#F5A623 to #FFD34D); EXACTLY ONE thin gold crown-line arc floats in the air above the throne's high back; the polished obsidian floor carries long blue and gold reflections. Majesty at rest, not eruption. COMPOSITION LOCK: the upper-left third of the frame stays calm, dark and empty — only faint cavern haze above the flame-light — reserved for overlaid interface text. Gold appears ONLY in the #F5A623-#FFD34D family, only in fissures, engravings and the single crown-line. No crimson, no red, no orange anywhere — all flame is blue. No characters, no figures, no faces, no creatures, no text, no letters, no digits, no watermark, no border or frame.
```

### ASCENDED
Transfigured, physics bend: the dais levitates over a ring of white-core flame, fractured column tops hover with contained prismatic edges, the mantle burns white-core and flows upward in slow ribbons, two concentric cyan rings hang in the air, the crown-line completes into a full floating circlet, ash rises instead of falling.

```
Full-bleed 9:16 painterly fantasy backdrop, 1206x2622 portrait, rich matte digital painting with soft volumetric light and crisp edge highlights. A colossal TRANSFIGURED throne-hall carved from near-black navy basalt (#0A0D12 depths, #0D1424 stone masses, #1B2A4A lit planes) inside a volcano where physics have begun to bend: the high-backed obsidian throne and its stepped hexagonal dais LEVITATE a few feet above the floor in the LOWER-RIGHT third of the frame, suspended over a perfect ring of white-core blue flame; the tops of the hexagonal basalt columns are fractured, their broken shards hovering motionless in the air with a contained prismatic shimmer strictly along the fractured edges; the flame mantle behind the throne burns WHITE-CORE (#F4FDFF cores banding down through #7FE3FF to #2FB9F2) and flows UPWARD in slow serene ribbons through the chimney vent; EXACTLY TWO faint thin concentric cyan rings hang in the air around the floating throne; the gold crown-line has completed into a full floating gold circlet (#F5A623 to #FFD34D) above the throne back; the engraved floor channels blaze molten gold below the levitating dais, and fine ash motes drift UPWARD instead of falling. COMPOSITION LOCK: the upper-left third of the frame stays calm, dark and empty — only faint cavern haze — reserved for overlaid interface text. Gold appears ONLY in the #F5A623-#FFD34D family; prismatic light appears ONLY as the contained edge shimmer on broken stone. No crimson, no red, no orange anywhere — all flame is blue or white-core. No characters, no figures, no faces, no creatures, no text, no letters, no digits, no watermark, no border or frame.
```

## Scouter evolution — Sharp swept hexagon: an elongated hexagonal lens raked forward like a blade edge, chamfered leading bevel, trailing corner clipped. Reticle = nested blade-chevrons (thin '>' strokes) pointing along the sweep. All parametric details are vector strokes drawn in the CURRENT scouter tint — the green/amber/red outcome ramp owns the palette per Borja's locked skin constraint; rarity materials live only on the frame bevel (the sanctioned Plan-4 material axis), and the one gold crown-line is the sole chrome-color accent, arriving at tier 3.

- **iron**: ONE blade-chevron in the reticle; matte iron bevel with faint rough grain; a single small ember-notch nicked into the trailing bevel corner — the first spark caught in the frame.
- **steel**: A SECOND nested chevron joins the reticle; brushed-steel bevel with directional grain; THREE tiny flame-tooth serrations cut along the upper swept edge, echoing the hair-spike silhouette at glance size.
- **gold**: Polished gold on the leading chamfer only; the ONE gold crown-line appears — a single thin arc floated above the chevrons inside the lens; both chevrons gain a brighter core stroke in the current tint.
- **prismatic**: Contained prismatic shimmer strictly along the leading chamfer (never a full-frame glow); a THIRD nested chevron with a white-hot core stroke at the apex; the crown-line closes into a complete floating circlet ringing the reticle.

> Designer's honesty note: Weakest of the twelve, in order. (1) scanner_breaker: it is the spine wearing a Vego badge — an absolute PL floor (law 1's exception) with the documented ~4x ETA spread across starting strength, and it correlates with singularity_witness's PL clause, so two of my twelve ride the same substrate. I placed it at gold spark because 'arrival' is the one slot a spine milestone honestly fills, and the task required placing the key; if the sim shows the novice tail landing past mo 8, drop the threshold before moving the gate. (2) ember_vigil: the closest thing in my slate to a timer — 4 consecutive PR-weeks is fragile to life noise (one vacation restarts the run), and for fast novices the criterion may complete near the gate. Best-run-ever semantics soften it; if playtesting shows frustration, the pre-approved softener is 4-of-5 weeks. (3) rival_slayer: its integrity is the rival state machine's integrity — the only Vego badge not re-derivable from raw logs; the defeat retune also needs a new engine flag, so it carries the most build risk. (4) six_crowns' record-maturity clause (beaten best >= 8 wks old) creates a mild incentive to not PR a lift while aging its record; I defend it as ordinary accumulate-then-peak periodization and law-5 clean (no logging gap required), but it should be watched in the pacing sim. Tenure-scaling was used in exactly the four tenure slots, per doctrine: ember_vigil (4 weeks), limit_break (lifetime scale — 25 records; scale not duration, but same axis family), power_to_weight (a year-long climb to +clamp(min(0.75xBW, 15% SS), floor 10% SS)), ember_dynasty (8 quarters). Nowhere else — clean_break, forge_ladder, six_crowns and rival_slayer are shape-different, not number-bigger. Cross-domain findings respected: every ring is criterion-bound with the gate as a separate chip (law 8 / the 19-of-48 fatal); gates staggered per slot (5/8 · 10/12/20 · 12/20/32 · 40/52/88), never all equal; the conditional-badge census is answered — no badge requires sleep, goals, or routineID, and power_to_weight's bodyweight dependency now has both a full fallback (0.15xSS_base alone whenever fewer than 3 distinct-day entries exist in the trailing 26 weeks) and a hard ASK floor (0.10xSS_base), so zero permanent holes and no fabricable baseline — the frozen BW_base is now a 26-week 3-distinct-day median, so the configure-collect-revert blocker is closed with law 4 intact. On the wk 16-18 pileup blocker: every named fix lands in neighboring domains (chamber_resident, no_weak_link, chain_reaction gates moved; even_trace quoted at its wk-15 floor) — forge_ladder is the only Vego badge in that bin and it deliberately holds at mo 4 with historyWeeks 12, sitting inside the flattened <= 5-per-2wk curve, so no Vego ETA or gate shifts for it. relentless is REPLACED, not retuned: its cadence axis reappears only where it is honest — bronze-scale (ember_vigil) and legendary-scale with maturity floors (ember_dynasty), both strictly harder than what sits beneath them. Engine work this slate implies: new evaluators + progress cases for clean_break, ember_vigil, six_crowns, ember_dynasty, forge_ladder; the shared qualifying-PR predicate (50% bucket floor); prCountGrant honoring historyWeeks; tripleThreat re-keyed to strength buckets; power_to_weight full rewrite (now including the 26-week BW_base median + validity check + ASK floor); a rival defeat flag; config-read prestige divisors (ProgressionEngine.swift:319/:325); and twelve progress() cases so no key falls into the default-nil law-8 hole. All criteria assume engine fixes (a)-(d) are live; re-simulate the whole band with the harness (Plan 4 blocker 5) before locking numbers — especially limit_break 25/20, forge_ladder 8/20, and the six_crowns maturity clause.

---

# Barok, the Mountain — *tonnage / volume*

> **LOCKED RUNTIME CONTRACT — Aug 19, 2026.** This table supersedes every older Barok criterion in the expandable historical section below. The live app, tests, badge chart, catalog table, and phone roadmap all use these rules.

### Shared definitions

- **Productive work:** each established exercise is compared only with itself using work per set. New exercises and heavier compound substitutions are ignored; extra sets cannot increase an exercise's work-per-set score.
- **Balanced Cycle:** one fixed 14-day period after a 2-logged-week calibration. Every currently enabled muscle group needs 2+ working sets on 2 separate days. Passing cycles accumulate; failed cycles erase nothing; disabled groups never count.
- **Solid Week:** 2+ training days and at least 80% of **Usual Week** working sets. Usual Week is the median of up to 4 prior active weeks. Each calendar week can add at most one credit; missed weeks erase nothing; there is no upper ceiling.

| Band | Form payout | Scouter payout | Realm payout |
|---|---|---|---|
| Bronze | **Heavy Day** — after 10 workouts, set a same-exercise one-workout productivity record · *wk 3* | **Twice-Struck Stone** — 1 Balanced Cycle · *wk 4* | **Standing Stone** — 2 Solid Weeks · *wk 5* |
| Silver | **Peak Week** — after 6 logged weeks, +5% work/set across established exercises at 80%+ usual sets · *wk 13* | **New Seam** — 8 Balanced Cycles · *wk 18–21* | **Bedrock** — 16 Solid Weeks · *wk 21* |
| Gold | **The High Bench** — after 16 weeks, one full 28-day span at +5% work/set and 80%+ usual sets · *wk 26* | **In the Zone** — 14 Balanced Cycles · *wk 30* | **The Ascent** — 30 Solid Weeks · *wk 36* |
| Legendary | **Atlas Month** — after 48 logged weeks, beat the frozen first-year 28-day productivity record by 5% at 80%+ sets · *wk 68* | **The Keystone** — 36 Balanced Cycles · *wk 74* | **Age of Atlas** — 80 Solid Weeks · *wk 87* |

<details><summary>Superseded Barok contract history (kept for audit provenance)</summary>

## BRONZE band — pays Form **The Stone Giant** · scouter **iron** · realm **THRESHOLD**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Heavy Day** `heavy_day` | Log 10 qualifying workouts; on workout 11 or later, set a new personal record for total productive weight moved in one workout. | wk 3 | Ten-workout eligibility gate, followed by a binary single-workout record event |
| 2nd pays SCOUTER | instrument | **Twice-Struck Stone** `twice_struck` (new) | Hit each of your 3 most-trained muscle groups with 2+ sets on 2 different days, all in the same week. | wk 6 | Of the SIX required exposures (3 groups x 2 distinct days), how many are satisfied in the current ISO week |
| 3rd pays DOMAIN | tenure | **Standing Stone** `standing_stone` (new) | Train 2+ times a week for 4 straight weeks while keeping weekly total weight at 60% or more of your recent norm. | wk 10 | Consecutive held weeks in the current run / 4 |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Heavy Day** `heavy_day`
- Criterion: Grant when a qualifying workout's total productive weight strictly exceeds every earlier qualifying workout, provided at least 10 earlier qualifying workouts exist. Config: {priorSessions: 10}. The comparison is all prior qualifying workouts; there is no 12-week history gate or rolling window.
- Gate: priorSessions:10 earlier qualifying sessions (a session-count gate, not historyWeeks) — ~week 3 at 3-4x/week, sized to the wk 2-4 slot.
- Farm-proofing: Warm-ups and sets outside the app's rep, load, per-exercise, and per-workout limits do not count. Because this bronze badge intentionally measures a workout total, valid additional work can still raise it; the ten-workout gate keeps it from rewarding an onboarding outlier before a personal baseline exists.
- Progress: Binary after eligibility. The app explains that 10 earlier qualifying workouts are required; the first later all-time workout record earns the badge.
- Sigil scene: *A single colossal granite block split clean by one downward wedge stroke, with EXACTLY ONE deep engraved fissure running its full height.*

**Twice-Struck Stone** `twice_struck`
- Criterion: One ISO week in which each of your topGroups:3 muscle groups — ranked by median credited weekly sets (primary 1.0 + secondary 0.5, effective sets) over the trailing baselineWeeks:4 qualifying weeks — receives >= minSetsPerDay:2 primary effective sets on each of >= minDays:2 distinct days inside that week. Config: {topGroups: 3, baselineWeeks: 4, minSetsPerDay: 2, minDays: 2, historyWeeks: 4}.
- Gate: historyWeeks:4 (loggedWeekCount >= 4), which is also the structural baseline window — the top-3 ranking cannot exist before week 5.
- Farm-proofing: The top-3 set is derived from your own logged history, not the tracked-groups toggle, so configure-collect-revert cannot shrink it; the load floor kills token sets; needing 2 distinct days per group makes a one-session exploit impossible; never-logged-exercise tricks are irrelevant because ranking reads history. Craft claim vs Nyra: a 6-day attendee on a bro split fails this; it measures how the dose is ARRANGED (2x/week frequency on your dominant groups), not whether you showed up.
- Ring: Of the SIX required exposures (3 groups x 2 distinct days), how many are satisfied in the current ISO week — resets weekly, always criterion-bound.
- Sigil scene: *A quarry wedge driven into a granite vein, engraved with EXACTLY TWO mirrored impact bursts, one on each flank of the stone.*

**Standing Stone** `standing_stone`
- Criterion: weeks:4 consecutive ISO weeks, each containing >= minSessions:2 qualifying sessions AND weekly badgeTonnageGrams >= holdPercent:60 / 100 x the median weekly badgeTonnageGrams of the trailing medianWeeks:4 QUALIFYING weeks (weeks with >= 1 qualifying session; empty weeks excluded from the median, never zero-filled), re-evaluated at each week of the run. Config: {weeks: 4, minSessions: 2, holdPercent: 60, medianWeeks: 4, historyWeeks: 6}.
- Gate: historyWeeks:6 — gate opens week 6, the 4-week run lands the earn at ~week 10, sized to the bronze #3 slot.
- Farm-proofing: Median over qualifying weeks only (the peak_week zero-median fix applied domain-wide), so absence can never deflate the bar; sandbagging the median lowers weeks you must ALSO survive at >= 60%, so it cannot shorten the run; rep-padding closed by the badge-tonnage rep cap; 4 calendar weeks kill any one-session exploit; absence breaks the run but is never required (law 5 — presence earns). Distinct from Nyra: an attendance-perfect lifter whose loads collapse fails this; sett's streak system never sees tonnage.
- Ring: Consecutive held weeks in the current run / 4.
- Sigil scene: *A lone weathered menhir standing on a stepped plinth, ringed by EXACTLY FOUR small engraved base stones, one for each held week.*

</details>

## SILVER band — pays Form **Molten Veins** · scouter **steel** · realm **STIRRED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Peak Week** `peak_week` | Average 15% more productive work per set across established exercises while using at least 90% of your normal set budget. | wk 13 | Six-week baseline gate, then current established-exercise productivity / 115% target |
| 2nd pays SCOUTER | instrument | **New Seam** `new_seam` | Improve the same 2 established exercises for one muscle group by 5% per set in 5 of 8 weeks, without adding volume. | wk 21 | Baseline phase plus qualifying weeks banked / 5 |
| 3rd pays DOMAIN | tenure | **Bedrock** `bedrock` (retune) | Hold every regularly trained muscle group at 50%+ of its usual weekly sets for 8 straight weeks — one off week forgiven. | mo 6 | Weeks held in the current window / 8, with the shield shown as a burnable notch |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Peak Week** `peak_week`
- Criterion: After baselineWeeks:6 logged training weeks, an ISO week must average multiplePercent:115 of the baseline work per set across established exercises while completing at least setFloorPercent:90 of the baseline weekly set budget. Exercises qualify only after minBaselineDays:3 baseline days; at least minExercises:3 must be established. Config: {multiplePercent:115, baselineWeeks:6, historyWeeks:6, minExercises:3, minBaselineDays:3, setFloorPercent:90}.
- Gate: Six prior logged training weeks. The structural floor is week 7; ordinary intermediate variation and progression place the expected first qualifying peak around week 13.
- Farm-proofing: Every exercise is compared only with itself. New exercises and switches to naturally heavier compounds contribute nothing until they establish their own future baseline. The score is average productive work per set, using tapered high-rep credit, so adding sets cannot raise it; the 90% set floor prevents cherry-picking one or two top sets.
- Ring: Baseline phase fills the first 40%; the remaining 60% shows current established-exercise productivity against the 115% target, gated by the normal-set floor.
- Sigil scene: *A terraced quarry silhouette rising to EXACTLY ONE towering central peak block above the bench line, with restrained brushed-steel and silver internal relief cues along the terrace edges.*

**New Seam** `new_seam`
- Criterion: After historyWeeks:12, freeze the preceding baselineWeeks:8 trained weeks. For one enabled muscle group, the same minExercises:2 established exercises must each reach improvementPercent:5 more productive work per set in weeksNeeded:5 of a rolling trialWeeks:8 completed weeks. The group's weekly set count must remain between setFloorPercent:80 and setCeilingPercent:110 of baseline. Each exercise needs minBaselineDays:3 baseline days. Config: {historyWeeks:12, baselineWeeks:8, trialWeeks:8, weeksNeeded:5, improvementPercent:5, minExercises:2, minBaselineDays:3, setFloorPercent:80, setCeilingPercent:110}.
- Gate: Twelve logged history weeks. Five passing weeks produce a structural floor around week 17; the reference lifter lands near week 21.
- Farm-proofing: The pair is frozen from established baseline exercises, so substitutions cannot count. Work per set means extra sets do not create progress; the 80-110% budget keeps the trial representative. Failed or empty weeks use one of the eight slots but never erase already banked passing weeks.
- Ring: Baseline readiness fills 40%; each of the five passing weeks fills 12%.
- Sigil scene: *A cross-section of stratified rock with EXACTLY ONE fresh seam opening diagonally through the strata, picked out in restrained brushed-steel and silver internal relief cues.*

**Bedrock** `bedrock`
- Criterion: Over weeks:8 consecutive ISO weeks: CORE = the muscle groups with primary effective sets in >= coreGroupWeeks:5 of the baselineWeeks:8 qualifying weeks IMMEDIATELY PRECEDING the judged window (fixed before the test starts), intersected with requiredGroups(), requiring |CORE| >= minGroups:5. Every week, every CORE group's credited weekly sets must be >= holdPercent:50 of that group's own median credited weekly sets over that same preceding baseline. At most shieldWeeks:1 of the 8 weeks may fail, for any reason. Config: {weeks: 8, baselineWeeks: 8, coreGroupWeeks: 5, minGroups: 5, holdPercent: 50, shieldWeeks: 1, historyWeeks: 20}.
- Gate: historyWeeks:20 — deliberately the deepest silver gate, pinning the earn to the mo 5-7 slot.
- Farm-proofing: The circularity fatal is fixed: CORE derives from the PRECEDING window, so abandoning calves mid-test is now visible instead of silently shrinking the judged set; the law-1 fix replaces the maintenance constant with 50%-of-own-median, which also survives a textbook deload week (RP deloads halve sets) so it never fights Luma's deload_discipline — and the unconditional single shield absorbs the rest. Muting groups cannot shrink CORE (logged history + requiredGroups' 28-day grace); junk sets blocked by the load floor; 8 weeks kills session exploits. Anti-Nyra: attendance-perfect lifters who let one group's dose slide fail it.
- Ring: Weeks held in the current window / 8, with the shield shown as a burnable notch.
- Sigil scene: *A foundation course of EXACTLY EIGHT interlocked granite blocks laid in two rows of four, their mortar lines rendered in restrained brushed-steel and silver internal relief cues.*

</details>

## GOLD band — pays Form **Cliff-Faces** · scouter **gold** · realm **SOVEREIGN**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **The High Bench** `high_bench` (new) | Lift 15% more total weight over 28 days than your recent monthly norm, without pushing any muscle group past its ceiling. | mo 5 | Current rolling 28-day badgeTonnageGrams / (1 |
| 2nd pays SCOUTER | instrument | **In the Zone** `in_the_zone` (retune) | Land a week where 8+ muscle groups each fall inside their recommended weekly set range — nothing under, nothing over. | mo 7 | Groups currently in-band this ISO week / 8 |
| 3rd pays DOMAIN | tenure | **The Ascent** `the_ascent` (retune) | Grow total weight lifted 3 blocks running — each 28-day block 3%+ bigger than the last — without overloading any muscle. | mo 10 | Thirds of the arc: blocks banked in the current candidate triplet (0-3) plus the live block's tonnage vs its required +3 percent step |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**The High Bench** `high_bench`
- Criterion: A rolling windowDays:28 badgeTonnageGrams total >= multiplePercent:115 / 100 x the median badgeTonnageGrams of the trailing blocks:3 non-overlapping 28-day blocks immediately preceding the window, each trailing block containing >= minSessionsPerBlock:8 qualifying sessions (sparser blocks do not form a baseline — no zero-deflation at block scale), AND atlasCeilingsHold(in: window) (no required group above its VolumeLandmarks ceiling in any ISO week inside). Config: {windowDays: 28, blocks: 3, multiplePercent: 115, minSessionsPerBlock: 8, historyWeeks: 16}.
- Gate: historyWeeks:16, matching the structural floor (3 x 28-day baseline blocks + the 28-day window = 16 weeks).
- Farm-proofing: Rep-padding closed by badgeTonnageGrams; junk-set piling trips the ceiling guard; the baseline is a median of three session-dense blocks, so one light month cannot deflate it and empty months cannot form it. Residual path disclosed: tapering 2 of 3 baseline blocks then spiking is possible, but it costs 8 weeks of deliberate under-training that simultaneously breaks bedrock and standing_stone runs and lowers PL's recent-work bonus — the cost exceeds the single payoff.
- Ring: Current rolling 28-day badgeTonnageGrams / (1.15 x trailing 3-block median), ceilings clause as a binary tick.
- Sigil scene: *A grand quarry bench of EXACTLY THREE ascending terraced steps crowned by a rising sun disc, rendered in plain molten gold.*

**In the Zone** `in_the_zone`
- Criterion: One ISO week where every group in requiredGroups() that received primary work that week has credited weekly sets (effective sets, primary 1.0 + secondary 0.5) between its VolumeLandmarks.floor and ceiling inclusive, with >= minGroups:8 such groups. Config: {minGroups: 8, historyWeeks: 24} (Plan-4's 20 raised to 24 for slot-2 staggering).
- Gate: historyWeeks:24 (loggedWeekCount >= 24) — moves the gold instrument into the mo 6-9 slot behind high_bench.
- Farm-proofing: The audit's junk-floor purchase is closed by the fixed engine (defect b: hard sets now carry a load floor), so the floor edge can no longer be bought in three minutes with 5 lb sets; both edges enforced means extra sets past ceiling actively void the week; requiredGroups' 28-day untrack grace plus the primary-work override block configure-collect-revert; a full 8-group in-band week needs ~60+ effective sets across the week — no session exploit.
- Ring: Groups currently in-band this ISO week / 8 — the criterion at full fidelity, never min(criterion, gate); the 24-week gate is a separate 'unlocks in N weeks' chip.
- Sigil scene: *A mason's square and hanging plumb line centered over a balanced stack of EXACTLY EIGHT brick courses of equal height, each with visible vertical mortar joints. The eighth is a normal full-height jointed course; there is no separate base plinth, cap strip, foot rail or ninth thin band. Rendered in plain molten gold.*

**The Ascent** `the_ascent`
- Criterion: Three consecutive non-overlapping blockDays:28 blocks with badgeTonnageGrams T1 < T2 < T3, each step >= minStepPercent:3 above the previous (noise floor); T1 >= the median of the trailing medianBlocks:3 preceding 28-day blocks (anti-sandbag); and atlasCeilingsHold over all three measured blocks. Config: {blockDays: 28, blocks: 3, minStepPercent: 3, medianBlocks: 3, historyWeeks: 36}.
- Gate: historyWeeks:36 — the structural floor is 24 weeks (3 baseline + 3 measured blocks); the 36-week gate pins the earn to the mo 9-14 slot, and the pacing fix (medianBlocks 3->2) is deliberately NOT taken because the new gold #3 window makes the stronger anti-sandbag affordable.
- Farm-proofing: The audit's 4x-per-set inflation lever (30-rep sets at 40% load) is closed by the badgeTonnageGrams rep-12 cap — the fix the finding demanded, applied engine-wide; junk-piling trips the ceiling guard; sandbagging is blocked by T1 >= trailing 3-block median; block granularity makes session exploits meaningless. Pure own-history ratchet: no PR, no phase, no bodyweight.
- Ring: Thirds of the arc: blocks banked in the current candidate triplet (0-3) plus the live block's tonnage vs its required +3 percent step — criterion-bound; the 36-week gate is a separate chip.
- Sigil scene: *A stair of EXACTLY THREE colossal quarry blocks, each cut larger than the one below, climbing toward an engraved summit mark, rendered in plain molten gold.*

</details>

## LEGENDARY band — pays Form **The Peak** · scouter **prismatic** · realm **ASCENDED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Atlas Month** `atlas_month` | After 48 logged weeks, beat your frozen best established-exercise 28-day work per set by 5% at a normal set budget and below every group ceiling. | mo 15-16 | First-year gate, then current sustainable 28-day productivity / frozen +5% target |
| 2nd pays SCOUTER | instrument | **The Keystone** `keystone` (new) | Hit the recommended set range for all muscle groups in 8 of 12 straight weeks while lifting at least your usual total volume. | mo 16 | Zone weeks banked in the best live 12-week window / 8, with the magnitude clause as a secondary tick |
| 3rd pays DOMAIN | tenure | **Age of Atlas** `atlas_age` (new) | Post your biggest 26-week total ever while keeping every core muscle group steadily trained the whole way through. | mo 22 | Current rolling 26-week badgeTonnageGrams / previous all-time best 26-week total, with continuity and ceiling clauses as binary ticks |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Atlas Month** `atlas_month`
- Criterion: When historyWeeks:48 logged weeks open the gate, freeze each exercise's pre-gate work-per-set reference and the best eligible rolling windowDays:28 average. A full post-gate 28-day window must beat that benchmark by marginPercent:5, contain at least candidateSetFloorPercent:90 of the benchmark's set count, and pass every enabled group's weekly ceiling. Exercises need minBaselineDays:4 pre-gate days; at least minExercises:3 are required. Config: {windowDays:28, historyWeeks:48, marginPercent:5, minExercises:3, minBaselineDays:4, benchmarkSetFloorPercent:80, candidateSetFloorPercent:90}.
- Gate: The 48th logged week freezes the benchmark, near calendar week 53 for the reference lifter. A complete post-gate month is mandatory; the expected 5% climb lands around week 68.
- Farm-proofing: Every set is normalized to its own exercise's frozen pre-gate work per set with tapered high-rep credit. New machines or heavier compound substitutions are excluded, extra sets cannot raise the average, the 90% set floor prevents cherry-picking, and weekly group ceilings reject junk-volume spikes.
- Ring: History fills the first 50%; after the freeze, the second half shows the best sustainable post-gate month against the frozen +5% target and set-count floor.
- Sigil scene: *A titan's stone shoulder-yoke bearing EXACTLY TWO hemispherical carved worlds in perfect balance, finished with a contained prismatic edge accent.*

**The Keystone** `keystone`
- Criterion: A span of windowWeeks:12 consecutive ISO weeks containing >= zoneWeeks:8 weeks that each satisfy the full in_the_zone criterion (every required group trained that week in [floor, ceiling], >= minGroups:8), AND the span's total badgeTonnageGrams >= windowWeeks x the median weekly badgeTonnageGrams of the trailing baselineWeeks:26 qualifying weeks — precision cannot be earned by tapering. Config: {windowWeeks: 12, zoneWeeks: 8, minGroups: 8, baselineWeeks: 26, historyWeeks: 56}.
- Gate: historyWeeks:56 (~mo 14), sized to the legendary #2 slot; structurally also requires the dosing skill in_the_zone certifies.
- Farm-proofing: Compound mastery, not a longer timer: two axes held simultaneously that cannot be bought separately — tapering to make in-band weeks easy fails the magnitude clause (a full normal quarter by your own 26-week median), while piling tonnage breaches ceilings and voids zone weeks. Baseline median over qualifying weeks only (zero-median fix); rep-padding closed; 12 weeks of dual constraint is the anti-farm; no PR, phase, or bodyweight involvement.
- Ring: Zone weeks banked in the best live 12-week window / 8, with the magnitude clause as a secondary tick.
- Sigil scene: *A monumental stone arch built from EXACTLY SIX wedge-shaped voussoirs on the left and EXACTLY SIX matching wedge-shaped voussoirs on the right, plus ONE distinct central keystone at the crown — 6 + 6 + 1 = EXACTLY THIRTEEN arch stones total — finished with a contained prismatic edge accent.*

**Age of Atlas** `atlas_age`
- Criterion: A rolling windowWeeks:26 span whose total badgeTonnageGrams sets an ALL-TIME 26-week personal best, AND every ISO week inside the span holds every CORE group (bedrock's derivation: groups present in >= 5 of the baselineWeeks:8 qualifying weeks preceding the span, |CORE| >= minGroups:5) at >= holdPercent:50 of its own preceding-baseline median with at most shieldWeeks:2 failing weeks, AND atlasCeilingsHold over the entire span. Config: {windowWeeks: 26, baselineWeeks: 8, minGroups: 5, holdPercent: 50, shieldWeeks: 2, historyWeeks: 80}.
- Gate: historyWeeks:80 (~mo 20) — the deepest gate in the domain, opening the mo 20-30 slot of the 2-year game.
- Farm-proofing: Three axes held simultaneously for half a year: career-best magnitude (monotone — sandbagging is pointless against an all-time best), per-muscle dose continuity (no group you feed may starve), and ceiling sustainability (no group may fry). None is purchasable in a session; rep-padding closed by badgeTonnageGrams; the 2-week shield absorbs life without ever requiring absence (law 5). This is the biggest half-year of your life in which nothing was sacrificed to build it.
- Ring: Current rolling 26-week badgeTonnageGrams / previous all-time best 26-week total, with continuity and ceiling clauses as binary ticks — never folded into the gate.
- Sigil scene: *A mountain rendered as EXACTLY SIX stacked strata bands from root to summit, each band engraved deeper than the one below, finished with a contained prismatic edge accent.*

</details>

</details>

## Realm: The Atlas Quarry — four states

*A titanic granite quarry carved into the heart of a mountain: colossal stepped benches descend in monumental terraces toward a deep central pit, monolithic cut blocks resting on the ledges, stone gantry cranes silhouetted against the rim. Veins of ore thread the rock faces between the terrace courses. In every state the sky above the upper-left rim stays calm and dark, and all heat in the scene is amber-gold — never red.*

### THRESHOLD
Cold pre-dawn dormancy — slate-blue granite, silent gantries, a single faint amber vein glimmering deep in the pit, the megalithic gate ramp just opened.

```
Painterly full-bleed 9:16 fantasy backdrop, approximately 1206x2622. A titanic dormant granite quarry carved into the heart of a mountain at cold pre-dawn: colossal stepped stone benches descend in monumental terraces toward a deep central pit; monolithic cut blocks rest untouched on the ledges; stone gantry cranes stand silent against the rim. A just-opened megalithic gate ramp yawns at the lowest terrace, dust still hanging where it moved. Palette: cold slate-blue, charcoal and granite gray with a thin drifting dust haze; a SINGLE faint amber-gold vein (warm #F5A623 family, barely lit) glimmers far down at the pit floor — the only warmth in the frame — and the faintest cyan whisper touches distant rock edges. Absolutely no red or crimson light anywhere. No characters, no faces, no creatures, no text, no lettering. COMPOSITION LOCK: the upper-left third of the frame is calm, dark, near-empty pre-dawn sky above the quarry rim, kept quiet for overlaid text.
```

### STIRRED
First light and waking veins — thin molten amber-gold seams kindle along the terrace joints, warm glow pooling up from the lower benches, one gantry chain drawn taut over a block beginning to lift.

```
Painterly full-bleed 9:16 fantasy backdrop, approximately 1206x2622. A titanic granite quarry at first light, waking: colossal stepped stone benches descend in monumental terraces toward a deep central pit, monolithic cut blocks on the ledges, stone gantry cranes on the rim. Thin molten amber-gold veins (#F5A623 to #FFD34D family) kindle along the seams between terrace courses, warm light pooling up from the lower benches through drifting dust; one gantry's chain is drawn taut over a block just beginning to lift; faint warm motes ride an updraft out of the pit. Palette: granite gray and slate blue giving way to rising amber-gold from below, with a restrained cyan whisper on the rim edges. Absolutely no red or crimson light anywhere. No characters, no faces, no creatures, no text, no lettering. COMPOSITION LOCK: the upper-left third of the frame remains calm, dark early-morning sky above the rim, uncluttered for overlaid text.
```

### SOVEREIGN
Full molten glory — every terrace seam ablaze in gold veinwork, shafts of amber light flooding up out of the pit, colossal monoliths mid-hoist on stone gantries against a storm-dark sky.

```
Painterly full-bleed 9:16 fantasy backdrop, approximately 1206x2622. A titanic granite quarry in full sovereign glory: colossal stepped stone benches descend in monumental terraces toward a deep central pit, and every seam between the terrace courses runs with brilliant molten amber-gold veinwork (#F5A623 to #FFD34D family), golden light flooding up out of the pit in great shafts through the dust. Colossal cut monoliths hang mid-hoist from stone gantry cranes; ember-gold motes rise like slow reversed snowfall; the brink of every bench glows. Palette: deep granite blacks and grays struck through with radiant amber-gold, cyan whisper accents on the highest rim edges, and a storm-dark sky above the rim that makes the gold blaze. All heat is gold-amber — absolutely no red or crimson light anywhere. No characters, no faces, no creatures, no text, no lettering. COMPOSITION LOCK: the upper-left third of the frame is calm storm-dark sky, kept clean for overlaid text.
```

### ASCENDED
Transfigured — quarried monoliths levitate in slow orbit above the pit, molten-gold veins arc up into the sky like inverted lightning, a thin contained prismatic shimmer on the floating stone, dust falling upward.

```
Painterly full-bleed 9:16 fantasy backdrop, approximately 1206x2622. A titanic granite quarry transfigured, physics bending: dozens of quarried monoliths levitate in a slow spiral orbit above the deep central pit, trailing dust that falls UPWARD; molten amber-gold veins (#F5A623 to #FFD34D family) leave the rock and arc into the sky like inverted lightning, connecting the floating stones; a thin contained prismatic shimmer runs the edges of the levitating monoliths only. Below, the colossal stepped terraces glow with quiet residual gold, as if the mountain has given its heart to the sky. Palette: deep void-dark blues and granite blacks, radiant amber-gold arcs, restrained prismatic edge light, a cyan whisper on the far rims. Absolutely no red or crimson light anywhere. No characters, no faces, no creatures, no text, no lettering. COMPOSITION LOCK: the upper-left third of the frame is deep, calm, dark sky — the emptiest region of the image — reserved for overlaid text.
```

## Scouter evolution — Barok's Plan-1 parametric chassis: a wide, low trapezoid lens (aspect 1.25, facet 0.60, sweep 0, frameWeight 1.4, tickDensity 0.6, accent none) with HEAVY CORNER BLOCKS at all four corners — square-cut block glyphs seated on the frame, the one bespoke element. Every stage below is a parameter or stroke change on this single shape function (offsets, stroke weights, gradient stops, opacity); no new art, no palette change — material tiers only.

- **iron**: Chassis arrival: the wide-low trapezoid renders in matte iron with the four corner blocks at cornerBlockScale 0.8, plain square cut, and a single lower rail — the widest, heaviest silhouette in the fleet, unadorned.
- **steel**: Corner blocks grow to cornerBlockScale 1.0 and take a chamfered bevel (block-local facet +0.05); a second 'stacked course' hairline rail is drawn beneath the lower rail like a masonry course line; gauge tick caps square off in brushed steel.
- **gold**: A molten seam inlay — a 1pt gradient stroke from #F5A623 to #FFD34D — runs the full length of the lower rail and up the inner edges of the two lower corner blocks; each corner block gains an engraved keystone notch; gauge tick caps fill gold.
- **prismatic**: A contained prismatic edge light traces the trapezoid perimeter as a thin angular gradient stroke; the four corner blocks detach and float at a 1.5pt parametric offset from the frame (static, no animation — CPU-trap law); three faint parallel strata hairlines cross the glass at 8 percent opacity.

> **Current contract note — Aug 19, 2026:** Barok's locked runtime contract is the compact table at the start of this chapter. All four scouter badges share Balanced Cycles, all four realm badges share cumulative Solid Weeks, and the form lane uses same-exercise productive work. The older design record remains collapsed for provenance only.

> Designer's honesty note: Weakest of the 12, in order: (1) twice_struck — for a 5-6x/week full-body or upper/lower lifter it grants semi-passively in the first arranged week; I accepted that because the bronze instrument must be reachable by week 6 on 4 weeks of history, and it still genuinely fails every bro-split week (the target user for the frequency nudge). (2) high_bench — the spark lane is deliberately a scale ladder (day -> week -> month -> career), so this is peak_week's verb at month scale; its residual farm (taper 2 of 3 baseline blocks) is disclosed and costed rather than closed. (3) standing_stone — Nyra-adjacent in the way the audit flagged for bedrock; the defense (tonnage-held vs attendance) is real but a faithful attendee with stable loads earns both together. (4) atlas_age is partly a composite of atlas_month stretched to 26 weeks plus bedrock's continuity clause — but that composition is the point of the tenure lane, and the three simultaneous axes keep it from being a longer timer. Tenure-scaling was used ONLY in the sanctioned tenure slots: standing_stone (4 wk), bedrock (8 wk), the_ascent (3 ratcheting blocks), atlas_age (26 wk). Two engine dependencies must land before any of this ships: badgeTonnageGrams (per-set credit = weight x min(reps, 12), effective sets only) is a NEW entry point demanded by the farm audit and assumed by 8 of the 12 criteria — without it the whole tonnage layer stays ~4x rep-paddable; and all medians here use qualifying weeks only (zero-fill retained solely for consecutiveness), per the peak_week finding. Law-1 gray zone acknowledged: in_the_zone and keystone use VolumeLandmarks floor/ceiling as TARGETS (inherited precedent from shipped in_the_zone); high_bench, the_ascent, atlas_month and atlas_age use ceilings only as sustainability GUARDS; every NEW dose bar elsewhere (bedrock, new_seam, standing_stone, atlas_age continuity) is relative to the user's own median. All 12 are computable from the training log alone — no sleep, goals, bodyweight, phase, or routineID conditionality, so this domain contributes zero holes to the conditional-badge census. BLOCKER REVISIONS (Jul 29), both sim-verified: (a) peak_week historyWeeks 8 -> 11 (ETA wk 12, still inside silver #1's mo 1-3 window) drains the wk 8-12 congestion; the residual ~5 badges/2wk at wk 9-10 is purely the eight locked bronze #3 tenure badges landing together and is RECORDED AS INTENTIONAL — marksman and many_angles are other domains' badges and are moved in their own designs. (b) atlas_month historyWeeks 40 -> 48 plus a +5% margin over the FROZEN pre-gate best 28-day total: re-verified in the harness (live-engine sweep in scratchpad/barok plus a day-granularity margin sim calibrated against it — replication matched the engine at hw=40 median wk ~56-57, range 41-69). Results: the trending-up archetype the blocker centers now earns wk 61.1 (mo 14.1, at the mo-14 bound) instead of at gate-open (wk 41, mo 9.4); noisy 10-seed earliest earn moves mo 11.3 -> 13.0, i.e. every grant is now criterion-driven, not gate-driven. Honest caveat: the noisy-population median sits at ~mo 15.1 (range 13.0-19.7) — but that position is created by the gate raise the blocker itself dictated (the live engine's hw=48 sweep shows the same, median wk 68 of those earned in 90w); the +5% margin's marginal effect on the median is +0.1 wk (~1 day), so the margin does not push the median — it only removes the pinned-ring pathology. etaTarget updated from mo 12 to mo 14 to reflect the verified archetype; if the team later wants the noisy median nearer mo 14, historyWeeks 44 + 5% gives median mo 14.4 at the cost of earliest mo 10.7, which cuts too close to the month-10 line — rejected here in favor of the dictated 48.

---

# Nyra Voss, the Tireless — *consistency*

> **LOCKED RUNTIME CONTRACT — Aug 20, 2026:** Nyra now has one vocabulary and three visible counters. Nothing in this ladder reads a declared workout plan, workload, start time, workout duration, sleep, vacations, deloads, or shield passes.

- **Active Week:** a completed calendar week with qualifying workouts on at least 2 different days. Sett's qualifying-workout filter requires at least 25 active minutes and 8 effective working sets, so token check-ins do not count.
- **Presence lane → forms:** bank Active Weeks in any order. A missed week adds nothing and erases nothing.
- **Rhythm lane → scouters:** fixed, non-overlapping 4-week blocks. A block banks when at least 3 of its 4 weeks are Active. A failed block adds nothing and erases nothing.
- **Reliability lane → realms:** meet one visible Active-Weeks-within-calendar-weeks target in a rolling window. The spare weeks are the entire forgiveness system; there are no shields or hidden resets.
- **Farm resistance:** one calendar week can contribute at most one Active Week, one four-week span can contribute at most one Rhythm Block, same-day doubles collapse to one day, and extra sessions never accelerate any counter.

| Tier | Payout | Badge | Locked criterion | Reference ETA |
|---|---|---|---|---|
| Bronze | Form I | **Ignition** `ignition` | Bank 1 Active Week. | wk 2 |
| Bronze | Iron scouter | **Even Burn** `even_burn` | Bank 1 Rhythm Block. | wk 5 |
| Bronze | Threshold realm | **Pilot Light** `pilot_light` | Complete 4 Active Weeks inside any 5-week window. | wk 6 |
| Silver | Form II | **Steady Flame** `steady_flame` | Bank 8 Active Weeks. | wk 9 |
| Silver | Steel scouter | **Clockwork** `clockwork` | Bank 3 Rhythm Blocks. | wk 13 |
| Silver | Stirred realm | **The Long Vigil** `long_vigil` | Complete 17 Active Weeks inside any 20-week window. | wk 21 |
| Gold | Form III | **Chamber Resident** `chamber_resident` | Bank 24 Active Weeks. | ~wk 26 |
| Gold | Gold scouter | **Undimmed** `undimmed` | Bank 7 Rhythm Blocks. | ~wk 29 |
| Gold | Sovereign realm | **Unbroken Cadence** `unbroken_cadence` | Complete 28 Active Weeks inside any 32-week window. | ~wk 33 |
| Legendary | Final form | **The Kept Year** `kept_year` | Bank 52 Active Weeks. | ~wk 57 |
| Legendary | Prismatic scouter | **The Clockspire Engine** `clockspire_engine` | Bank 15 Rhythm Blocks. | ~wk 61 |
| Legendary | Ascended realm | **Eternal Flame** `unbroken_year` | Complete 72 Active Weeks inside any 84-week window. | ~wk 85 |

<details><summary>Superseded Nyra contract history (retained for provenance)</summary>

## BRONZE band — pays Form **The Android Sentinel** · scouter **iron** · realm **THRESHOLD**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Ignition** `ignition` (retune) | Log two weeks' worth of your plan in total training days — twice your weekly target, and at least 4 days. | wk 2 | distinct qualifying days / max(4, 2 x planInEffect) |
| 2nd pays SCOUTER | instrument | **Even Burn** `even_burn` (retune) | Train on 6+ days inside a 3-week stretch without ever letting more than about 4-5 days pass between real workouts. | wk 6 | longest current clean run of days (all gaps <= maxGap, days substantive) / 21 |
| 3rd pays DOMAIN | tenure | **Pilot Light** `pilot_light` (new) | Work out at least 2 days every week (or your plan if it's lower) for 8 weeks in a row. | wk 9-10 | current run of floor-weeks / 8 |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Ignition** `ignition`
- Criterion: Lifetime distinct qualifying days >= max(minDaysFloor 4, planMultiplier 2 x planInEffect(today)). Config: {minDaysFloor: 4, planMultiplier: 2, distinctDays: true} — replaces shipped {threshold: 1}. Two weeks' worth of your own promise, counted in days: plan 3 -> 6 days, plan 2 -> 4, plan 5 -> 10, all landing ~wk 2 regardless of plan.
- Gate: None needed — intrinsic (>= 4 distinct calendar days by construction; this is the band's #1).
- Farm-proofing: Distinct-DAY counting kills same-day session stuffing; the qualifying gate + load floor (fixed-engine b) kills 10-minute junk check-ins; retro-lowering the plan to 1 only drops the bar to the floor of 4 (and targetDeclaredAt closes retro edits entirely); nothing configurable, nothing revertible. The floor of 4 deliberately mirrors the 4-exposure PR verification floor.
- Ring: distinct qualifying days / max(4, 2 x planInEffect) — fills from day one, criterion only.
- Sigil scene: *Ignition, bronze rarity with Nyra as tonal patron: a single struck spark blooming into ONE steady upright flame above a short arc of EXACTLY FOUR engraved clock ticks, symbolizing the flame that only catches after four returns.*

**Even Burn** `even_burn`
- Criterion: Exists a 21-day window (windowDays 21) whose first and last days are qualifying days, containing >= minDays 6 distinct qualifying days, in which EVERY gap between consecutive qualifying days <= maxGap(W) (clamped 4-5 from planInEffect only), and every gap-bounding day is substantive at substantiveFractionPercent 60 once >= minPriorSessionsForSubstance 6 prior sessions exist (before that the qualifying gate stands alone). Config: {windowDays: 21, maxGapMinDays: 4, maxGapMaxDays: 5, gapSlackDays: 1, substantiveFractionPercent: 60, minPriorSessionsForSubstance: 6, minDays: 6, historyWeeks: 5}.
- Gate: historyWeeks: 5 (loggedWeekCount >= 5); the 21-day window may sit INSIDE the history so the gate paces rather than serializes.
- Farm-proofing: Audit fixes applied: maxGap derives from planInEffect ONLY and is clamped 4-5, so raising your real frequency never tightens the rule (the Mon-Thu 4x split's Thu->Mon 4-day gap always passes) and retro-lowering to plan 1 widens it to at most 5, not 8; the 60% substantive filter blocks the 3-set-check-in-every-4th-day farm the audit flagged; gaps are computed on qualifying DAYS so double-logging buys nothing; a 21-day all-gaps predicate has no one-session path.
- Ring: longest current clean run of days (all gaps <= maxGap, days substantive) / 21.
- Sigil scene: *Even Burn, bronze rarity with Nyra as tonal patron: EXACTLY FIVE identical small flames spaced at perfectly equal intervals along a single horizontal engraved rail, symbolizing fire that returns on rhythm.*

**Pilot Light** `pilot_light`
- Criterion: 8 consecutive completed ISO weeks (weeks 8) each containing >= weeklyFloorDays distinct qualifying days, where weeklyFloorDays = min(2, planInEffect(W)) — 2 matches powerLevel.streakMinDaysPerWeek, the PL spine's own continuity floor. No shields at bronze. Config: {weeks: 8, weeklyFloorDays: 2, usePlanFloorMin: true}.
- Gate: Intrinsic — the 8 completed weeks ARE the gate (bronze tenure uses a short duration per the band brief).
- Farm-proofing: Plan-independent above plan 1 (nothing to lower), distinct-day counted, qualifying + load floor gated, and an 8-week consecutive aggregate has no burst or revert path. Deliberately BELOW plan: the 2-day floor means a lifter falling short of their promise still keeps the pilot light — this is the never-zero flame, not the at-plan streak, so a below-plan week that would break long_vigil's run still keeps the pilot light burning.
- Ring: current run of floor-weeks / 8.
- Sigil scene: *Pilot Light, bronze rarity with Nyra as tonal patron: one small unwavering keeper-flame cupped inside an open ring of EXACTLY EIGHT short engraved tick-marks, symbolizing the flame that never goes out.*

</details>

## SILVER band — pays Form **Seams Lit** · scouter **steel** · realm **STIRRED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Steady Flame** `steady_flame` (retune) | Hit your planned number of workout days in 9 total weeks — they don't need to be consecutive. | wk 9-11 (mo 2-3) | lifetime on-plan week count / 9 |
| 2nd pays SCOUTER | instrument | **Clockwork** `clockwork` (retune) | Keep a rhythm for 4 weeks: 70% of workouts start within 90 minutes of your usual time, or run within 25% of your usual length. | mo 3.5-4 | max(hour-path fraction / 0 |
| 3rd pays DOMAIN | tenure | **The Long Vigil** `long_vigil` (new) | Hit your weekly plan 20 weeks in a row — every 4 clean weeks banks a pass (max 2) that can cover a missed week. | mo 5-6 | shieldedStreak |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Steady Flame** `steady_flame`
- Criterion: 9 LIFETIME completed ISO weeks — non-consecutive, order-free — each with distinct qualifying days >= effectiveTarget(W). A count, not a hold: the arrival proof that the on-plan habit exists, mirroring the count-vs-hold split Vego already uses (limit_break lifetime count vs ember_vigil consecutive run); The Long Vigil is this band's only streak. Config: {lifetimeWeeks: 9, requireConsecutive: false, planFromGoalHistory: true, medianFloorWeeks: 12, medianFloorCapAbovePlan: 1} — reuses the per-week predicate of onPlanRun (ProgressionEngine.swift:1754-1781) with planTarget(at:) replaced by effectiveTarget(W) (the R1/R2 fix for the confirmed live exploit at :1742-1746), but accumulates a lifetime tally instead of a consecutive run.
- Gate: Intrinsic — nine on-plan weeks require >= 9 logged weeks (earliest wk 9); R2's median falls back to planInEffect when fewer than 12 prior weeks exist (honest for month-1 users).
- Farm-proofing: Distinct-day counting kills multi-session stuffing; R1 (per-week plan-in-effect, contingent on targetDeclaredAt landing) kills the retro-lowering exploit that grants the shipped badge today; R2's median floor kills prospective lowballing; the qualifying gate + load floor kills junk days. Count-shaped is also gap-proof by construction: there is no streak to protect, so no incentive to log token weeks to keep a run alive — every counted week must independently clear effectiveTarget.
- Ring: lifetime on-plan week count / 9 — criterion only, no gate folded in.
- Sigil scene: *Steady Flame, silver rarity with Nyra as tonal patron: EXACTLY NINE small tallied flames curving in a single engraved arc that feeds one tall unwavering central flame, with restrained brushed-steel and silver internal relief cues along the arc, never an outer app-icon frame, symbolizing on-plan weeks gathered in any order.*

**Clockwork** `clockwork`
- Criterion: EITHER path in a 28-day window (windowDays 28) containing >= minSessionsFactor 4 x effectiveTarget qualifying days: (HOUR path) >= minFractionInBand 70% of those days' FIRST qualifying sessions start within +/-90 min of the window's own circular median start time (bandMinutes 180, minutes-from-midnight, circular so a 23:30/00:15 lifter is not split); OR (HOURGLASS path) >= 70% of those days' first sessions have ACTIVE duration (endedAt - startedAt - pausedSeconds) within +/- durationBandPercent 25% of the window's own median active duration. Config: {windowDays: 28, bandMinutes: 180, durationBandPercent: 25, minFractionInBand: 70, minSessionsFactor: 4, historyWeeks: 14}.
- Gate: historyWeeks: 14 — paces to mo 3.5-4 and prevents trivially 'punctual' thin early data.
- Farm-proofing: Start times and durations are logged facts with no config surface and nothing to revert; only the first session per day is sampled so micro-sessions cannot pad either band; the 4 x effectiveTarget day floor (median-floored) means you cannot earn it on a thin month; both medians are window-internal so a lifter who legitimately moves their hour or lengthens their sessions re-qualifies at the new normal. ACCESSIBILITY (audit fix, adapted): the hourglass path replaces the draft's even_burn pairing — a rotating-shift worker whose hours are chaos but whose craft is steady sessions still has a real path, and it is not a rescale of bronze's rhythm badge.
- Ring: max(hour-path fraction / 0.70, hourglass-path fraction / 0.70), clamped — the ring shows the better of the two paths.
- Sigil scene: *Clockwork, silver rarity with Nyra as tonal patron: a bold gear-rimmed clock face whose EXACTLY TWELVE tick-marks are tiny flames and whose two hands are forged as a single lifting bar, with restrained brushed-steel and silver internal relief cues in the gear teeth, never an outer app-icon frame.*

**The Long Vigil** `long_vigil`
- Criterion: Shielded streak of >= weeks 20 consecutive completed ISO weeks at distinct qualifying days >= effectiveTarget(W); a missed week SPENDS a shield instead of breaking the run (shieldEarnEvery 4, shieldCap 2), reusing StreakEngine.streakState semantics with effectiveTarget substituted. Config: {weeks: 20, shieldEarnEvery: 4, shieldCap: 2, planFromGoalHistory: true, medianFloorWeeks: 12, medianFloorCapAbovePlan: 1}.
- Gate: Intrinsic — 20 shielded weeks are the gate.
- Farm-proofing: Same R1/R2 + distinct-day + qualifying stack as steady_flame; shields are earned only by clean weeks and have no config surface; a 20-week aggregate cannot be bursted, and retro-conjuring it requires the same goal-history rewrite that targetDeclaredAt blocks.
- Ring: shieldedStreak.weeks / 20.
- Sigil scene: *The Long Vigil, silver rarity with Nyra as tonal patron: a watchtower lantern-flame burning atop a tall fluted column flanked by EXACTLY TWO small shield bosses, with restrained brushed-steel and silver internal relief cues on the column flutes, never an outer app-icon frame.*

</details>

## GOLD band — pays Form **Panels Open** · scouter **gold** · realm **SOVEREIGN**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Chamber Resident** `chamber_resident` (retune) | Beat your weekly plan by one extra training day, in a week where no workout slips backward in volume. | mo 3.5-4 | For the best week in the trailing 4: net-clean qualifying days / (effectiveTarget + 1) |
| 2nd pays SCOUTER | instrument | **Undimmed** `undimmed` (retune) | Keep weekly volume at 85%+ of your recent norm for 12 straight weeks — one light week allowed, real deloads don't count against you. | mo 6.5-7.5 | weeks-in-band / 11 within the current window |
| 3rd pays DOMAIN | tenure | **Unbroken Cadence** `unbroken_cadence` (new) | Go 24 straight weeks never letting more than about 4-5 days pass between real workouts — an occasional longer gap can be forgiven. | mo 10-11 | current clean-cadence run in weeks / 24 |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Chamber Resident** `chamber_resident`
- Criterion: One completed ISO week with distinct qualifying days >= effectiveTarget(W) + extraSessions 1 (over-attend your own promise; day-count form used because the engine has no weekday-mask plumbing, per the draft's verified note), AND every qualifying session that week has REFERENCED-ONLY net volume >= 0 (fixed-engine c: NetSummary excludes unreferenced exercises; a session with referencedExerciseCount 0 counts NEUTRAL, never positive — Jul 28 clarification). Config: {extraSessions: 1, requireAllNetNonNegative: true, referencedNetOnly: true, historyWeeks: 14}. Replaces shipped week-1-earnable {weeks: 1}.
- Gate: historyWeeks: 14 — deliberately claims the empty wk-13-16 rung the pacing audit found ('the criterion is one week, so the gate is free to move'); beating your plan only means something once the plan is a habit.
- Farm-proofing: Day-counted, so a second same-day session cannot manufacture the +1; the surplus is measured against the median-floored effectiveTarget, so lowering the promise does not cheapen it; nets are referenced-only under fixed-engine c, so the audit's rotate-in-new-exercises exploit (workoutNets crediting full unreferenced tonnage) is closed and junk sets cannot flip a referenced delta; the 14-week gate kills bursts.
- Ring: For the best week in the trailing 4: net-clean qualifying days / (effectiveTarget + 1) — a two-part criterion ring, never the gate timer.
- Sigil scene: *Chamber Resident, gold rarity with Nyra as tonal patron: an open vaulted chamber door in plain molten gold with a steady flame on a pedestal within, beneath a curved arch ring containing EXACTLY SEVEN stones total — ONE blazing central keystone flanked by SIX wedge-shaped voussoirs, THREE per side, so 3 + 1 + 3 = 7. Below the springline there are ZERO masonry jamb or pier blocks; use plain dark wooden door leaves only. Symbolizes the week kept beyond its promise.*

**Undimmed** `undimmed`
- Criterion: 12 consecutive completed weeks (windowWeeks 12) in which >= 11 weeks have a weekly hard-set total (effective-set filtered with the load floor, primary 1.0 + secondary 0.5 via WeeklyHardSets.byMuscleTotal over tracked groups) >= floorPercent 85 of that week's TRAILING median weekly hard sets over the medianWeeks 12 ACTIVE weeks (weeks with >= 1 qualifying session) preceding it — the median is recomputed per week, not frozen before the window; at most allowedLowWeeks 1 non-exempt low week and never two consecutive (maxConsecutiveLow 1); any week passing the deload test (total <= deloadLowPercent 60 of median AND followed within returnWindowWeeks 2 by a week >= median) is EXEMPT and never counts as low. Config: {windowWeeks: 12, floorPercent: 85, medianWeeks: 12, activeWeeksMedian: true, rollingMedian: true, allowedLowWeeks: 1, maxConsecutiveLow: 1, deloadExempt: true, deloadLowPercent: 60, returnWindowWeeks: 2, historyWeeks: 26}.
- Gate: historyWeeks: 26 — the structural floor is already wk 24 (12 baseline weeks + 12 window weeks), so the gate barely leads the criterion and the ring stays criterion-bound.
- Farm-proofing: All three audit fixes applied and the inversion is closed: the median is now TRAILING and recomputed weekly, so in-window junk padding raises the bar as fast as the numerator and defeats itself; the load floor (fixed-engine b) makes 5-lb set-stuffing worthless; the floor is 85%, not 70%, so 30% volume decay no longer passes; the median runs over ACTIVE weeks only; muting muscle groups shrinks numerator and median alike under the 4-week untrack-stability rule; the deload EXEMPTION (audit's preferred form) makes this badge cooperate with Luma's deload_discipline instead of punishing the recovery it rewards.
- Ring: weeks-in-band / 11 within the current window — criterion only.
- Sigil scene: *Undimmed, gold rarity with Nyra as tonal patron: a wide flame in plain molten gold burning at full height inside an engraved level-gauge of EXACTLY TWELVE rising notches with none left dark, symbolizing a season of volume held bright.*

**Unbroken Cadence** `unbroken_cadence`
- Criterion: A span of >= spanWeeks 24 consecutive completed weeks in which every gap between consecutive distinct qualifying days <= maxGap(W) (clamped 4-5 from planInEffect only) with gap-bounding days substantive at substantiveFractionPercent 60 (trailing 12-active-week median hard sets/session); ONE over-gap of <= forgivenGapMaxDays 8 may be forgiven per earned gap-shield (gapShieldEarnWeeks 8 clean weeks each, cap gapShieldCap 2) so one illness or trip does not void half a year. Config: {spanWeeks: 24, maxGapMinDays: 4, maxGapMaxDays: 5, substantiveFractionPercent: 60, medianWeeks: 12, gapShieldEarnWeeks: 8, gapShieldCap: 2, forgivenGapMaxDays: 8, historyWeeks: 30}. REPLACES the fatal ninety_days: no record framing, no saturating high-water mark — a held predicate that a perfectly consistent lifter earns by staying perfectly consistent.
- Gate: historyWeeks: 30 — paces the grant to mo 10-11 inside the gold #3 window.
- Farm-proofing: Rhythm can only be produced by attending: padding sets neither shortens a gap nor substitutes for a day; maxGap is plan-derived and clamped so neither raising real frequency nor retro-lowering the plan moves it more than one day; substantive filter blocks token check-in days; gap-shields are earned, uncapped-by-config, and unrevertible; a 24-week all-gaps predicate has no burst path. Tenure legality: this is Even Burn's virtue held half a year — duration-scaling confined to the tenure slot, where it is explicitly allowed.
- Ring: current clean-cadence run in weeks / 24.
- Sigil scene: *Unbroken Cadence, gold rarity with Nyra as tonal patron: a long pendulum in plain molten gold swinging across EXACTLY FIVE evenly spaced flame-stations along an engraved arc with no station unlit, symbolizing half a year of unbroken rhythm.*

</details>

## LEGENDARY band — pays Form **Prime** · scouter **prismatic** · realm **ASCENDED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **The Kept Year** `kept_year` (new) | Deliver 90% of your planned training days across a full 52-week year — the total counts, not any single week. | mo 12-13 | Sum of qualifying days over the trailing 52 completed weeks / (0 |
| 2nd pays SCOUTER | instrument | **The Clockspire Engine** `clockspire_engine` (new) | Hold 16 straight weeks of hitting your plan, never gapping 4-5+ days, and keeping volume at 85% of your norm — one pass allowed. | mo 16-19 | current all-three-axes hold run / 16 |
| 3rd pays DOMAIN | tenure | **Eternal Flame** `unbroken_year` (retune) | Hit your weekly workout plan 84 weeks in a row, with up to 3 banked passes to cover missed weeks. | mo 21-26 | shieldedStreak |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**The Kept Year** `kept_year`
- Criterion: Exists a span of 52 consecutive completed ISO weeks (windowWeeks 52) in which the SUM of distinct qualifying days >= keptFractionPercent 90 of the SUM of effectiveTarget(W) over the span. A ledger, not a streak: no per-week requirement and no shields — the year as a whole must close at 90% of the promise as it stood each week. Rolling, so a rough first year never locks it out. Config: {windowWeeks: 52, keptFractionPercent: 90, planFromGoalHistory: true, medianFloorWeeks: 12, medianFloorCapAbovePlan: 1}.
- Gate: Intrinsic — 52 completed weeks ARE the gate; no additional historyWeeks.
- Farm-proofing: R1 per-week plan reconstruction (contingent on targetDeclaredAt) makes the year's denominator un-rewritable; R2's median floor blocks a year of deliberate lowballing; distinct days + qualifying gate + load floor close the junk paths; a 52-week sum has no burst, no clean-stretch shortcut, and no config to revert — 90% of a whole year's promise must simply exist in the ledger.
- Ring: Sum of qualifying days over the trailing 52 completed weeks / (0.90 x sum of effectiveTarget over the same weeks); for accounts younger than 52 weeks the not-yet-logged weeks count at planInEffect in the denominator, so the ring fills honestly toward the first possible year.
- Sigil scene: *The Kept Year, legendary rarity with Nyra as tonal patron: a closed annular ring of EXACTLY TWELVE flame-tipped clock glyphs encircling a single upright key, with a contained prismatic edge accent tracing only the ring's outer rim, symbolizing a year's promise sealed.*

**The Clockspire Engine** `clockspire_engine`
- Criterion: A span of holdWeeks 16 consecutive completed weeks in which ALL THREE axes hold every week simultaneously: (a) ATTENDANCE — distinct qualifying days >= effectiveTarget(W); (b) CADENCE — no gap between qualifying days > maxGap(W) (clamped 4-5), gap-bounding days substantive at 60%; (c) SUBSTANCE — weekly hard sets >= floorPercent 85 of the trailing 12-active-week median (a week passing the deload test passes (c) automatically but must still meet (a) and (b) — a deload is lighter loads, not absence). One shield may forgive ONE failing week on any single axis, earned after shieldEarnEvery 8 clean weeks, cap shieldCap 1. Config: {holdWeeks: 16, floorPercent: 85, medianWeeks: 12, maxGapMinDays: 4, maxGapMaxDays: 5, substantiveFractionPercent: 60, deloadExempt: true, shieldEarnEvery: 8, shieldCap: 1, historyWeeks: 60}. Compound mastery, not a longer timer: silver-and-gold virtues held at once. (Renamed from perpetual_motion to break the flat-namespace collision with Luma's legendary; behavior and config unchanged.)
- Gate: historyWeeks: 60 — earliest ~mo 14, paces the realistic grant to mo 16-19 inside the legendary #2 window.
- Farm-proofing: The union of three separately farm-proofed self-relative axes, with the simultaneity removing the remaining slack: junk-padding to hold (c) raises the rolling median and breaks a later week of (c); token days that patch (b) fail the substantive filter; day-stuffing never helps (a). Nothing configurable, nothing revertible, and no single good month resembles it.
- Ring: current all-three-axes hold run / 16.
- Sigil scene: *The Clockspire Engine, legendary rarity with Nyra as tonal patron: EXACTLY THREE interlocked gear-rings turning around one central flame, each ring bearing a distinct engraved glyph — a stair-step, a pendulum, a filled gauge — with a contained prismatic edge accent limited to the outermost gear teeth.*

**Eternal Flame** `unbroken_year`
- Criterion: StreakEngine.streakState().weeks >= weeks 84 at distinct qualifying days >= effectiveTarget(W) per week, with the forgiving shielded walk retained and widened for the two-year game: shieldEarnEvery 4, shieldCap 3 (raised from 2 — over ~20 months a human deserves three banked passes). Config: {weeks: 84, planFromGoalHistory: true, medianFloorWeeks: 12, medianFloorCapAbovePlan: 1, shieldEarnEvery: 4, shieldCap: 3}. Retuned 26 -> 84: fixes the band-inversion fatal (26 shielded weeks undercut three golds) under the locked mo 20-30 slot-3 window; The Long Vigil (20) now owns the 6-month streak trophy at silver.
- Gate: Intrinsic — 84 shielded weeks are the gate (earliest possible mo ~19.5).
- Farm-proofing: R1 is the fix that matters most here — today this legendary is retroactively conjurable by dropping the frequency goal to 1/week; with per-week plan-in-effect (post-targetDeclaredAt) plus R2's median floor, only 84 real weeks of the promise you actually held can pay it. Shields are earned, capped, and configuration-free; the ledger-audit item from the findings should re-check any award already granted under current-plan semantics before rarityAtGrant becomes a gate.
- Ring: shieldedStreak.weeks / 84 (the shape already implemented at ProgressionEngine.swift:1275).
- Sigil scene: *Eternal Flame, legendary rarity with Nyra as tonal patron: a tall torch-flame seated in a twin-pillared cradle and encircled by EXACTLY TWO engraved concentric year-rings, with a contained prismatic edge accent along only the outer ring, symbolizing the flame carried through a second year.*

</details>

</details>

## Realm: The Clockspire — four states

*A colossal clockwork tower rising through cold night mist, seen from a low gallery vantage: tiers of navy-and-bronze gearwork galleries spiral upward to a giant shield-arched clock face set high on the right, and two monumental twin pillars flank the open gatehouse at the base. Cyan seam-light is the tower's lifeblood, running the machinery like circuitry; the night sky and mist hold the calm dark upper-left in every state. The four states are one scene at four hours of its life: frozen, waking, reigning, and unmoored from time.*

### THRESHOLD
Dormant and dark: gears frozen mid-tooth under frost, the clock face dead, one tiny cyan pilot light deep in the just-opened gatehouse.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. The realm is: the Clockspire, dormant — a colossal clockwork tower standing as an unlit near-silhouette in cold blue-grey night mist, tiers of gearwork galleries spiraling up to a giant shield-arched clock face high on the right, its hands stopped and its dial dark, every gear frozen mid-tooth under a film of dust and frost; at the base, two monumental twin pillars flank gatehouse doors parted just enough to reveal a single faint electric-cyan (#64D2FF) pilot light deep inside — small, steady, and the only light source in the scene; empty night sky and drifting mist hold the calm dark upper-left. Palette: near-black navy and cold grey-blue with that one sparse cyan ember; NO gold, NO warm light, NO crimson or red of any kind.
```

### STIRRED
First motion: the lowest gear tiers turn, cyan seams climb the machinery, a great pendulum swings in the gate, the clock hands begin to creep.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. The realm is: the Clockspire, stirring — the colossal clockwork tower waking in night mist: its lowest gear tiers have begun to turn, hairline electric-cyan (#64D2FF) seam-light spreading up the machinery like circuitry coming alive, a great pendulum swinging in a slow luminous arc within the open gatehouse between the twin pillars, faint cyan motes drifting off newly moving gear teeth; the giant shield-arched clock face high on the right is still dim but its hands have begun to creep, and thinning mist glows softly along the lower right; the upper-left third stays calm night sky, dark and sparse. Palette: deep navy darks with rising electric-cyan seam-light as the single dominant accent; NO gold yet, NO crimson or red of any kind.
```

### SOVEREIGN
Full glory: every tier alive and synchronized, cyan lattice blazing, the great clock face burning molten gold with gold lantern-flames lining the galleries.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. The realm is: the Clockspire, in full glory — the colossal clockwork tower fully alive in the night: every gear tier turning in perfect synchronized motion, electric-cyan (#64D2FF) seam-light blazing along the lattice of the machinery, the giant shield-arched clock face high on the right burning molten gold (#F5A623 to #FFD34D) with radiant gold hands mid-sweep, disciplined gold lantern-flames lining the spiral galleries, and the twin gate pillars crowned with gold capitals; the strongest light floods the mid-right while the upper-left third remains calm dark night mist. Palette: deep navy base, dominant electric-cyan seam-light, molten gold strictly confined to the clock face, lantern-flames and pillar capitals; NO crimson or red of any kind.
```

### ASCENDED
Transfigured: the upper tiers unmoor and orbit the summit, phantom clock faces echo behind the burning gold dial, time visibly bends, prismatic shimmer on the floating gear rims.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. The realm is: the Clockspire, transfigured — the tower's upper tiers have unmoored from the spire and hover in slow orbit, free rings of gearwork circling the summit with gravity-loosed cogs suspended mid-air, the great molten-gold clock face (#F5A623 to #FFD34D) burning at the center of visibly bending time while two fainter phantom clock faces echo behind it, gear teeth and sweeping hands trailing ribbons of cyan light, electric-cyan (#64D2FF) lattice blazing down the still-rooted lower tower and twin gate pillars; a contained prismatic near-white shimmer traces ONLY the outermost rims of the floating gear rings — a thin edge accent, never a rainbow flood; the upper-left third stays calm, dark, sparse night sky. Palette: deep navy, blazing electric-cyan lattice, molten gold confined to the clock faces, prismatic strictly as thin edge light; NO crimson or red of any kind.
```

## Scouter evolution — Nyra's chassis: a shield-arched visor lens seated between two vertical twin-pillar struts, surfaced with her android-lattice seam lines in cyan (#64D2FF seams, #7FE3FF cores). All stage changes below are parametric — counts, colors, and animation values on the same vector geometry; no new art.

- **iron**: Dormant matte iron plate: a SINGLE hairline cyan seam traces the arch crest, the pillars stay plain, and the lens tick-ring renders 4 of 12 tick-marks faintly lit (seamCount 1, ticksLit 4/12, pulse off).
- **steel**: Brushed-steel plate: the seam multiplies into a 3-line lattice down each pillar strut, the tick-ring lights 8 of 12, and a slow pendulum sweep-line oscillates along the lens baseline (seamCount 3/pillar, ticksLit 8/12, pendulumPeriod ~4s).
- **gold**: Molten-gold accents (#F5A623-#FFD34D) applied ONLY to the arch rim and the two pillar capitals; all 12 tick-marks lit; miniature gold clock hands appear at the lens center pivot and complete one sweep per scan; the seam lattice pulses on a steady metronome beat (ticksLit 12/12, handSweepPerScan 1, pulseBPM steady).
- **prismatic**: Contained prismatic edge sheen confined to the arch outline and pillar outer edges; the tick-ring gains a SECOND counter-rotating outer ring — two year-rings, echoing the Eternal Flame sigil; the lattice seams phase-shift with ghosted cyan afterimage offsets (ringCount 2, counterRotate on, afterimageOffset 2-3px, prismatic edge-stroke only, never a fill).

> Designer's honesty note: Weakest of the 12, in order: (1) clockwork — the two-path OR criterion is the least legible ring in the set ('the better of two fractions'), and the hourglass path is idle-farmable at the margins (a user could pad active duration to sit in the band), mitigated only by the 4x-effectiveTarget attendance floor; it remains the accessibility compromise the audit demanded, redesigned so the alternate path is not a rescale of bronze even_burn. (2) even_burn at bronze — before 6 prior sessions exist the substantive filter is off, so a determined check-in-every-4th-day farmer can take it; accepted at bronze stakes and closed at every higher rung. (3) kept_year's ring for accounts younger than 52 weeks projects the denominator (unlogged weeks at planInEffect), the softest ring statement in the package; the criterion itself is clean. (4) ignition's floor of 4 days is a universal constant wearing a plan-relative coat (max(4, 2x plan)); I defend the floor via the 4-exposure PR-verification convention, but it is a law-1 judgment call. Tenure-scaling was used ONLY in the four tenure slots, as permitted: pilot_light (the never-zero floor held 8 weeks), long_vigil (the at-plan virtue held 20 shielded weeks — now the band's ONLY streak), unbroken_cadence (even_burn's virtue held 24 weeks — this REPLACES the fatal ninety_days with a held predicate instead of a saturating high-water record), and Eternal Flame at 84 shielded weeks (the 2-year hold; a big jump from shipped 26, forced jointly by the band-inversion fatal and the locked mo 20-30 slot-3 window — The Long Vigil at 20 weeks now provides the 6-month streak trophy the old number actually was). Non-tenure slots contain no duration rescales: sparks are arrival events (plan-scaled day count, nine on-plan weeks banked in any order, first surplus week, the closed year-ledger) and instruments are craft axes (gap rhythm, punctuality-or-session-craft, volume floor vs rolling own-median, triple-axis simultaneity). Blocker fixes applied this pass: the legendary instrument was renamed clockspire_engine / 'The Clockspire Engine' to break the flat-namespace key+name collision with Luma's perpetual_motion — renaming Nyra's side resolves the collision no matter which fix Luma's revision adopts (keep or waterwheel), and the interlocked-gears sigil already read as Clockspire machinery, so only the key, display name, and sigil header changed; and steady_flame was reshaped from a 6-consecutive-week run into a 9-lifetime-week COUNT (non-consecutive, order-free) so the silver spark is an arrival proof rather than a rescaled sibling of long_vigil — mirroring Vego's limit_break-vs-ember_vigil count-vs-hold split — which cost ~2 weeks of ETA (wk 7-8 -> wk 9-11, still inside the silver #1 mo 1-3 window and comfortably ahead of clockwork). Load-bearing dependencies, all flagged in the findings and assumed here: targetDeclaredAt + deletedAt on Goal/GoalSample is a HARD BLOCKER for every plan-relative badge (GoalEditorSheet.save rewrites targetValue in place, so R1 is currently built on sand — R2's median floor only caps the damage at plan+1); fixed-engine assumptions (b) hard-set load floor and (c) referenced-only nets are relied on by even_burn/undimmed/chamber_resident; progress(for:) needs explicit ring cases for all 12 keys (it currently ends in 'default: return nil', which silently violates law 8); and the one-time ledger audit of steady_flame/unbroken_year awards granted under current-plan semantics should run before rarityAtGrant gates anything — steady_flame's audit now also covers the shape change (run -> lifetime count), since weeks that never formed a run may retroactively count. Finally, retuning ignition off threshold-1 moves Nyra's awakening (Form I + voice + chassis) from day 1 to ~week 2 — if Borja wants a day-one patron hello, keep threshold 1 and accept bronze #1 landing before its wk 2-4 window; everything else stands unchanged.

---

# Torren Vex, the Stern Mentor — *goals / called shots*

## BRONZE band — pays Form **The Scarred Mentor** · scouter **iron** · realm **THRESHOLD**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Goal Getter** `goal_getter` (retune) | Complete your first goal of any kind after letting it stand for at least 3 days. | wk 2-3 | daysStood/3 on the oldest open goal until day 3, then binary complete on first delivery |
| 2nd pays SCOUTER | instrument | **Take Aim** `take_aim` (new) | Declare a target 3%+ above your best on a lift trained 3+ days, then work that lift on 2 different days within 2 weeks. | wk 5-6 | chaseDays/2 under the current qualifying declaration; empty with a 'declare a call above your best' hint when none stands |
| 3rd pays DOMAIN | tenure | **Standing Orders** `standing_orders` (new) | Keep a declared lift target standing 4+ days a week and train that lift at least once weekly, for 4 total weeks. | wk 8-10 | qualifiedWeeks/4, monotone lifetime count |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Goal Getter** `goal_getter`
- Criterion: First goal of ANY kind with completedAt != nil AND deletedAt == nil AND (completedAt - targetDeclaredAt) >= `minOpenDays: 3` days. Config: `goal_getter: {rarity: bronze, character: torren, threshold: 1, minOpenDays: 3, historyWeeks: 0}`. Uses targetDeclaredAt (not createdAt) so editing the target restarts the 3-day hold.
- Gate: historyWeeks: 0 — bronze slot 1 must wake Torren in week 1-2; the 3-day declaration-precedes-delivery hold IS the gate.
- Farm-proofing: Closes the shipped two-tap farm: a .frequency goal with targetValue 1 currently completes the same session it is created; minOpenDays 3 forces the intention to precede the delivery. Edit-to-trivial is dead because targetDeclaredAt bumps on any targetValue/exerciseID edit. .volumeTarget still completes by accumulation, but only after standing 3 days with a real declared number — acceptable at the teaching rung.
- Ring: daysStood/3 on the oldest open goal until day 3, then binary complete on first delivery. No gate chip (gate is 0).
- Sigil scene: *Goal Getter, bronze rarity with Torren as tonal patron: one bold target ring pierced dead-center by a single straight arrow, symbolizing a first declared goal delivered.*

**Take Aim** `take_aim`
- Criterion: First PROPERLY SIGHTED declaration worked under. QUALIFYING DECLARATION := goal.kind == .prTarget AND exerciseID != nil AND deletedAt == nil AND B > 0, where B := max verified e1RM on that exerciseID over effectiveSets with completedAt < targetDeclaredAt AND verifiedAt <= targetDeclaredAt (existing `qualifyingCalledShot` filter at ProgressionEngine.swift:1682, re-keyed createdAt -> targetDeclaredAt), AND >= `minPriorDaysOnLift: 3` distinct qualifying training days on that lift before targetDeclaredAt, AND targetValue >= B * (1 + `marginPercent: 3`/100). Earn: one qualifying declaration plus >= `chaseDays: 2` distinct calendar days carrying >= 1 effective set on that exerciseID within `windowDays: 14` of targetDeclaredAt. Outcome-independent. Config: `take_aim: {rarity: bronze, character: torren, threshold: 1, marginPercent: 3, minPriorDaysOnLift: 3, chaseDays: 2, windowDays: 14, historyWeeks: 4}`.
- Gate: historyWeeks: 4, plus the structural gate that B > 0 requires ~4 distinct-day exposures under the PR verification floor, so the lift itself must be ~2-3 weeks old.
- Farm-proofing: Deliberately the softest badge in the package — it teaches the called-shot mechanic. Not two-tap: it needs a verified best (4 exposures), a target genuinely above your own best, and two separate effective-set days under the standing, unedited declaration (edits bump targetDeclaredAt and restart the window). Junk sets can't chase (effective-set filter: rep band, 40% load floor, 6-set cap). No never-logged-lift trick: B = 0 excludes fresh lifts even with the fixed instant-verify engine.
- Ring: chaseDays/2 under the current qualifying declaration; empty with a 'declare a call above your best' hint when none stands. Gate chip ('unlocks in N wk') shown separately, never folded in.
- Sigil scene: *Take Aim, bronze rarity with Torren as tonal patron: a fine crosshair reticle settling over a small raised summit mark, with EXACTLY TWO notched range ticks on its lower axis, symbolizing a shot properly sighted before it is taken.*

**Standing Orders** `standing_orders`
- Criterion: Live under a standing order for a month of weeks. Accumulate `weeks: 4` ISO weeks (lifetime, NOT required consecutive) where BOTH: a qualifying declaration (take_aim definition, unedited through the counted days) stood on >= `minStandingDaysPerWeek: 4` days of that week, AND the week contains >= `minChaseDaysPerWeek: 1` distinct day with an effective set on the called exerciseID. Calls may rotate freely — deliver one, declare the next; delivery never loses credit. Config: `standing_orders: {rarity: bronze, character: torren, weeks: 4, minStandingDaysPerWeek: 4, minChaseDaysPerWeek: 1, marginPercent: 3, minPriorDaysOnLift: 3, historyWeeks: 7}`.
- Gate: historyWeeks: 7 — staggered above take_aim's 4; earliest arithmetic path is first qualifying declaration ~wk 3 + 4 covered weeks = wk 7.
- Farm-proofing: Declare-and-idle is dead: a week with a standing call but no chase day on the called lift never counts, so pure waiting earns nothing (the .volumeTarget 'satisfied by time passing' failure mode is excluded — only .prTarget declarations qualify). No withhold incentive (the long_game fatal): delivering early and re-declaring keeps weeks counting, so the optimal play is to keep hunting. Law 5 safe: weeks need not be consecutive, no gap is ever required. One-session exploit impossible — the unit is calendar weeks.
- Ring: qualifiedWeeks/4, monotone lifetime count. Gate chip separate.
- Sigil scene: *Standing Orders, bronze rarity with Torren as tonal patron: a compact stone watchpost pole flying one steady pennant above EXACTLY FOUR evenly spaced horizontal ledger notches, symbolizing four weeks lived under a standing order.*

</details>

## SILVER band — pays Form **The Scar Glows** · scouter **steel** · realm **STIRRED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Marksman** `marksman` (retune) | Call your shot and land it — hit a lift target set 3%+ above your best, held 2+ weeks, with 4+ training days on that lift. | mo 2-2.5 | min(bestVerifiedE1RMinWindow/targetValue, daysStood/14, chaseDays/4) on the closest standing call |
| 2nd pays SCOUTER | instrument | **Bullseye** `bullseye` (new) | Nail a called shot dead-on — complete a lift goal with your finishing record within 2.5% of the number you declared. | mo 3.5-5 | Same standing-call composite as marksman while open; on each delivery, shows landing accuracy (target/E, capped at 1) |
| 3rd pays DOMAIN | tenure | **Under the Call** `under_the_call` (retune) | Log 10 heavy days within 12 weeks — top sets at 90%+ of your best on a lift you've declared a target for. | mo 5-6.5 | heavyChaseDays/10 over the trailing 84 days (rolling |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Marksman** `marksman`
- Criterion: First DELIVERED QUALIFYING CALL. QUALIFYING CALL/DELIVERY := qualifying declaration (take_aim definition: B > 0, >= `minPriorDaysOnLift: 3` prior distinct days, targetValue >= B * 1.03) AND completedAt != nil AND (completedAt - targetDeclaredAt) >= `minOpenDays: 14` AND >= `minChaseDays: 4` distinct calendar days inside [targetDeclaredAt, completedAt] carrying >= 1 effective set on that exerciseID. Config: `marksman: {rarity: silver, character: torren, threshold: 1, marginPercent: 3, minPriorDaysOnLift: 3, minOpenDays: 14, minChaseDays: 4, historyWeeks: 6}`.
- Gate: historyWeeks: 6 (existing loggedWeekCount/meetsHistoryGate), plus the structural 14-day hold and 3 prior distinct days on the lift.
- Farm-proofing: Salvaged intact from the draft with the audit's one blocker applied: declaredAt is targetDeclaredAt, so declare-impossible-then-edit-down is dead (any edit resets B, the margin check, the hold, and the chase count). 14-day hold + 4 chase days spans two weeks minimum — no one-session path. B > 0 + 3 prior days kills the fresh-lift trick; minPriorDaysOnLift aligns with prVerification.minPriorDistinctDaySessions so the closing set can legally fire a PR (law 3: PRs gate only Vego + Torren). Effective-set filter blocks junk chasing; no trackedMuscleGroups read, so no configure-collect-revert surface.
- Ring: min(bestVerifiedE1RMinWindow/targetValue, daysStood/14, chaseDays/4) on the closest standing call — pure criterion; gate chip separate (fixes the draft's law-8 wording).
- Sigil scene: *Marksman, silver rarity with Torren as tonal patron: a longbow drawn to full anchor with its arrow aligned through one floating reticle ring; use restrained brushed-steel and silver internal relief cues, never an outer app-icon frame.*

**Bullseye** `bullseye`
- Criterion: REPLACES long_game (fatal x2: paid for late delivery; nested in marksman). Precision of the call itself: one qualifying DELIVERY (full marksman gates: margin >= `marginPercent: 3`, hold >= `minOpenDays: 14`, >= `minChaseDays: 4` chase days) where the COMPLETING verified e1RM E (the first-crossing set that GoalEvaluator closes on, stamped onto GoalSample at completion) satisfies E <= targetValue * (1 + `landingPercent: 2.5`/100). You called the number and landed ON it — not 8% past it. Config: `bullseye: {rarity: silver, character: torren, threshold: 1, marginPercent: 3, landingPercent: 2.5, minPriorDaysOnLift: 3, minOpenDays: 14, minChaseDays: 4, historyWeeks: 14}`.
- Gate: historyWeeks: 14 — staggered above marksman's 6 so slot 2 trails slot 1 by ~2 months even when one delivery satisfies both.
- Farm-proofing: A genuinely different measured quantity than marksman (landing distance vs. declared distance) — chosen over the auditors' margin-depth suggestion (+8%), which is marksman with one parameter raised, i.e. the exact intra-band padding pattern being purged. Overshoot denial creates a mild hold-back-the-test-day incentive, but the behavior it rewards — controlled microloaded progression to a declared number — is the virtue itself. No sandbag path: B is the all-time verified best at declaration, so you cannot 'already be able' to do +3% on paper. targetDeclaredAt kills edit games; all marksman farm-proofing inherited.
- Ring: Same standing-call composite as marksman while open; on each delivery, shows landing accuracy (target/E, capped at 1). Gate chip separate.
- Sigil scene: *Bullseye, silver rarity with Torren as tonal patron: EXACTLY THREE concentric target rings with a single arrow buried in the exact center pip; use restrained brushed-steel and silver internal relief cues on the outer rings, never an outer app-icon frame.*

**Under the Call** `under_the_call`
- Criterion: Sustained HEAVY work under standing calls, outcome-independent. Accumulate >= `heavyChaseDays: 10` distinct calendar days within a rolling `windowDays: 84` window where BOTH: a qualifying declaration (take_aim definition, unedited) stands on that day for some exerciseID, AND that day's top-set e1RM on that exerciseID is >= `chaseIntensityPercent: 90`% of that call's B. Calls may rotate; a day counts if ANY standing qualifying call's lift got a 90%+ top set. Config: `under_the_call: {rarity: silver, character: torren, heavyChaseDays: 10, chaseIntensityPercent: 90, windowDays: 84, marginPercent: 3, minPriorDaysOnLift: 3, historyWeeks: 20}`.
- Gate: historyWeeks: 20 — the slot-3 gate; criterion itself needs 10 heavy days across up to 12 weeks.
- Farm-proofing: Both audit fixes applied, one amended with reason. (1) Applied as specified: chase days must carry a top set >= 90% of best-at-declaration — 'work under the call, not just work' — so incidental main-lift volume no longer earns it and the free-silver finding is closed; 10 deliberate near-max days in 12 weeks is real heavy practice. (2) Amended: the 'still OPEN at grant' fix is replaced by a DAY-LEVEL standing requirement (every counted day must have the call open and unedited), because open-at-grant recreates the long_game withhold incentive — deliver on day 20 with 6/10 and you'd lose them; here delivery + re-declaration keeps the count alive, so finishing early is never punished. Junk sets blocked twice (effective-set filter AND the 90% floor). No PR event needed — keeps the domain from collapsing into Vego under law 3.
- Ring: heavyChaseDays/10 over the trailing 84 days (rolling — can decrease; label the window in UI). Gate chip separate.
- Sigil scene: *Under the Call, silver rarity with Torren as tonal patron: a thick anvil-block bearing EXACTLY TEN bold tally notches beneath one fine hovering crosshair, symbolizing ten heavy days worked while the call stood; use restrained brushed-steel and silver internal relief cues, never an outer app-icon frame.*

</details>

## GOLD band — pays Form **The Reticle Eye** · scouter **gold** · realm **SOVEREIGN**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Spread Shot** `spread_shot` (retune) | Deliver called-shot goals in 4 different muscle areas, spread across at least 3 different calendar months. | mo 4-5.5 | min(coveredBuckets/4, distinctDeliveryMonths/3) |
| 2nd pays SCOUTER | instrument | **Raise the Bar** `raised_bar` (retune) | Promise one more workout day per week than your recent norm, then deliver it in 8 of the next 10 weeks. | mo 6-8 | qualifyingWeeks/8 with the 10-week window position shown |
| 3rd pays DOMAIN | tenure | **Serial Achiever** `serial_achiever` (retune) | Deliver 8 called-shot goals across 4+ different lifts — only 2 per month count, so it takes at least 4 months. | mo 9-11 | min(countedCalls/8, distinctLifts/4) |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Spread Shot** `spread_shot`
- Criterion: Delivered qualifying calls (full marksman gates: `minOpenDays: 14`, `minChaseDays: 4`, `marginPercent: 3`) covering >= `buckets: 4` DISTINCT STRENGTH BUCKETS — bucket := `ProgressionEngine.strengthBucketIndex(for:)` (ProgressionEngine.swift:227) over the muscle of the pre-declaration evidence, the same 6-bucket partition Strength Score uses — AND (audit fix) the counted deliveries' completedAt dates span >= `distinctMonths: 3` distinct calendar months. Config: `spread_shot: {rarity: gold, character: torren, buckets: 4, distinctMonths: 3, minOpenDays: 14, minChaseDays: 4, marginPercent: 3, minPriorDaysOnLift: 3, historyWeeks: 14}`.
- Gate: historyWeeks: 14 (lowered from the draft's 16 per the pacing auditor's 13-week-rung note; the 3-distinct-months requirement is the real floor).
- Farm-proofing: Audit fix applied: batch-declaring four calls in week 1 and delivering all in week 3 no longer works — deliveries must span 3 calendar months, so the pacing is breadth-over-time, not a timer. Bucket keying is mute-proof (buckets are not user-mutable; lowerBody is ONE bucket so leg-split inflation is impossible). Distinctness auditor's Vego entailment (4 delivered calls entail PRs in 4 buckets, overlapping triple_threat) is ACCEPTED EXPLICITLY per their offered fix — record the entailment in the master unlock map; the declaration wrapper (margin + 14-day hold + chase days per bucket) remains a real added constraint Vego does not ask for.
- Ring: min(coveredBuckets/4, distinctDeliveryMonths/3). Gate chip separate.
- Sigil scene: *Spread Shot, gold rarity with Torren as tonal patron: EXACTLY FOUR small target rings arranged at the four compass points around one central crosshair, each ring pierced by its own short bolt, symbolizing called shots landed across the whole body.*

**Raise the Bar** `raised_bar`
- Criterion: The craft of calibrating your own ask — raise the bar exactly as far as you can keep it, then keep it. QUALIFYING RAISE := goal.kind == .frequency with targetValue >= BF + `raiseBy: 1`, where BF := max(median qualifying days/week over the `baselineWeeks: 8` completed ISO weeks before targetDeclaredAt, median over the `longBaselineWeeks: 26` completed ISO weeks before targetDeclaredAt), both from `qualifyingDaysPerWeek` (ProgressionEngine.swift:914). Delivery: in the `windowWeeks: 10` completed ISO weeks after targetDeclaredAt, >= `hitWeeks: 8` have qualifying days/week >= targetValue. Read targetValue off the GoalSample directly — NOT `resolvedPlanTarget`, because a frequency goal auto-completes in its first satisfied week and the plan target silently reverts; the evaluation runs on the declared number regardless of the goal's completion state. Config: `raised_bar: {rarity: gold, character: torren, raiseBy: 1, baselineWeeks: 8, longBaselineWeeks: 26, hitWeeks: 8, windowWeeks: 10, historyWeeks: 26}`.
- Gate: historyWeeks: 26 (retuned up from the draft's 12 to seat slot 2 in mo 6-9); the raise is additionally unmeasurable until 8 completed baseline weeks exist.
- Farm-proofing: Bar is relative to the user's OWN trailing frequency, never a constant (law 1). Reverse-farming the baseline — train little for 8 weeks so the median drops, then 'raise' to your normal — is blocked by max(8-week, 26-week) median: a recent slump cannot lower the ask. 8-of-10 weeks means no gap is required and two bad weeks don't void it (law 5). No PR event (law 3 clean). Ten-week-wide measurement kills any one-week exploit. Distinct from Nyra: her ladder measures consecutive weeks against the CURRENT plan; this measures non-consecutive weeks against a bar the user explicitly raised above their own dual-median history.
- Ring: qualifyingWeeks/8 with the 10-week window position shown. Gate chip separate.
- Sigil scene: *Raise the Bar, gold rarity with Torren as tonal patron: a horizontal bar set one rung higher on a vertical notched upright, with a taut plumb-line hanging perfectly straight beside it, symbolizing a self-raised standard held true.*

**Serial Achiever** `serial_achiever`
- Criterion: `threshold: 8` delivered qualifying calls (full marksman gates), counted with a hard cap of `maxPerCalendarMonth: 2` (a delivery in a month that already has 2 counted is skipped, not queued — forces >= 4 distinct calendar months), AND (audit fix) the counted calls span >= `distinctExercises: 4` distinct exerciseIDs. Config: `serial_achiever: {rarity: gold, character: torren, threshold: 8, maxPerCalendarMonth: 2, distinctExercises: 4, minOpenDays: 14, minChaseDays: 4, marginPercent: 3, minPriorDaysOnLift: 3, historyWeeks: 36}`.
- Gate: historyWeeks: 36, plus the 2-per-month cap making 4 months the arithmetic floor from first delivery.
- Farm-proofing: The shipped version is the domain's biggest hole (10 one-day-per-week frequency goals = a 10-tap gold); the retune kills it three ways — only qualifying prTarget calls count, each clears its own margin/hold/chase gates, and the monthly cap makes batch-declaring pointless. Audit fix applied: >= 4 distinct exerciseIDs, so 8 sequential +3% calls on one novice lift no longer satisfy it and the tenure label is honest (sustained practice across months AND lifts). Key, art, and prior awards carry over (Plan 4: v3 keys survive).
- Ring: min(countedCalls/8, distinctLifts/4). Gate chip separate.
- Sigil scene: *Serial Achiever, gold rarity with Torren as tonal patron: a compact ascending stack of EXACTLY EIGHT struck target-rings with the topmost ring crowned, symbolizing eight called shots delivered across the months (regenerate the existing ten-ring sigil to match the retuned count).*

</details>

## LEGENDARY band — pays Form **True Sight** · scouter **prismatic** · realm **ASCENDED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Called Shot** `called_shot` (retune) | Deliver 6 goals spanning 5 muscle areas, each set 5%+ above your best and held 3+ weeks with 6+ training days on the lift. | mo 11-13 | min(qualifyingCalls/6, coveredBuckets/5) |
| 2nd pays SCOUTER | instrument | **Deadeye** `deadeye` (new) | Land one perfect shot: on a lift trained 24+ days, hit a target 8% above your best after 4+ weeks and 8 heavy days, within 2%. | mo 15-19 | On the best standing deadeye-eligible call: min(daysStood/28, heavyChaseDays/8, bestVerifiedE1RMInWindow/targetValue); landing shown at delivery |
| 3rd pays DOMAIN | tenure | **Range Warden** `range_warden` (new) | Stay on the range 14 of 20 months, deliver called shots in all 6 muscle areas, and land 2 of them within 2.5% of the target. | mo 20-26 | min(coveredMonths/14, coveredBuckets/6, preciseCalls/2) with the three sub-meters listed on the detail sheet |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Called Shot** `called_shot`
- Criterion: The marksman's capstone — every axis stacked: `threshold: 6` delivered qualifying calls across `buckets: 5` distinct strength buckets (of 6), each with `marginPercent: 5` (target >= 1.05 * best-at-declaration) and each held >= `minOpenDays: 21` with >= `minChaseDays: 6` chase days. Config: `called_shot: {rarity: legendary, character: torren, threshold: 6, buckets: 5, marginPercent: 5, minOpenDays: 21, minChaseDays: 6, minPriorDaysOnLift: 3, historyWeeks: 40}`.
- Gate: historyWeeks: 40 (~mo 9), plus six independent 21-day holds across five body regions — realistically a year.
- Farm-proofing: All marksman-family protections inherited on every one of the six calls (targetDeclaredAt edit-reset, B > 0, prior-days floor, effective-set chase, no muscle-group read). Deeper margin (5%) plus 21-day holds plus 5-bucket coverage cannot be compressed or collapsed onto one lift or one region. Key, art, and prior awards carry over.
- Ring: min(qualifyingCalls/6, coveredBuckets/5) — the draft's loggedWeeks/40 term is REMOVED from the ring (it folded the gate, violating law 8); gate chip separate.
- Sigil scene: *Called Shot, LEGENDARY rarity with Torren as tonal patron: one grand master-reticle whose outer ring is set with EXACTLY FIVE inward-pointing sight-marks and whose center seats a single arrow, with a contained prismatic edge accent along the outer ring.*

**Deadeye** `deadeye`
- Criterion: The one perfect shot — depth, precision, and pursuit on a single call, on a MATURE lift. One delivered qualifying call where ALL hold simultaneously: the lift has >= `minPriorDaysOnLift: 24` distinct qualifying training days before targetDeclaredAt (a lift you have genuinely built, where +8% over an ALL-TIME best is a real climb); targetValue >= B * (1 + `marginPercent: 8`/100); (completedAt - targetDeclaredAt) >= `minOpenDays: 28`; >= `heavyChaseDays: 8` distinct days in the open interval with a top-set e1RM >= `chaseIntensityPercent: 90`% of B on that lift; and the completing e1RM E <= targetValue * (1 + `landingPercent: 2`/100). Config: `deadeye: {rarity: legendary, character: torren, threshold: 1, marginPercent: 8, landingPercent: 2, minOpenDays: 28, heavyChaseDays: 8, chaseIntensityPercent: 90, minPriorDaysOnLift: 24, historyWeeks: 56}`.
- Gate: historyWeeks: 56 (~mo 13), plus the structural 24-prior-days maturity floor on the called lift.
- Farm-proofing: Compound mastery, not a longer timer: four axes must hold on ONE call, so no single number can be ground out. No sandbag path — B is the all-time verified best, which never decays, so +8% cannot be manufactured by detraining (the detraining-sandbag hole the auditors found in ssLb-based badges does not exist here). The 24-day maturity floor kills the novice-gains route (+8% on a fresh lift is trivial; on a 24-session lift it is a season's work). Heavy chase days block junk logging twice; the 28-day hold blocks any one-session path; targetDeclaredAt blocks edit games; the +2% landing window makes lowballing self-defeating.
- Ring: On the best standing deadeye-eligible call: min(daysStood/28, heavyChaseDays/8, bestVerifiedE1RMInWindow/targetValue); landing shown at delivery. Gate chip separate.
- Sigil scene: *Deadeye, LEGENDARY rarity with Torren as tonal patron: an unblinking heraldic eye-and-reticle emblem — a round lens-like eye whose iris is a fine crosshair — crossed by one clean diagonal scar line, with a contained prismatic edge accent along the eye's rim.*

**Range Warden** `range_warden`
- Criterion: The two-year crown: the called-shot discipline held so long it becomes identity. THREE axes simultaneously: (1) TENURE — within the trailing `windowMonths: 20` calendar months, >= `coveredMonths: 14` months qualify (a month qualifies if it contains >= 1 qualifying delivery OR >= `monthChaseDays: 3` heavy chase days at >= `chaseIntensityPercent: 90`% under a standing qualifying declaration); (2) BREADTH — lifetime delivered qualifying calls cover ALL `buckets: 6` strength buckets (one deeper than called_shot's 5 — the whole body, no exceptions); (3) PRECISION — >= `preciseCalls: 2` lifetime bullseye deliveries (completing e1RM within `landingPercent: 2.5`% of target). Deliveries use full marksman gates (`marginPercent: 3`, `minOpenDays: 14`, `minChaseDays: 4`). Config: `range_warden: {rarity: legendary, character: torren, coveredMonths: 14, windowMonths: 20, monthChaseDays: 3, chaseIntensityPercent: 90, buckets: 6, preciseCalls: 2, landingPercent: 2.5, marginPercent: 3, minOpenDays: 14, minChaseDays: 4, minPriorDaysOnLift: 3, historyWeeks: 80}`.
- Gate: historyWeeks: 80 (~mo 18.5); the 14-of-20-month coverage is the real clock and cannot start before the first qualifying declaration.
- Farm-proofing: Compound, not a scaled timer: months cannot be compressed (calendar-unit tenure — the one slot where duration-scaling is licensed), the 6/6 bucket axis demands real above-best calls on every body region including the weakest, and the precision axis demands controlled landings, so no single behavior grinds all three. Months qualify only through delivery or heavy (90%+) work under a standing unedited call — declare-and-idle months never count. 14-of-20 tolerates six dead months, so no gap is required and life events don't void it (law 5). All marksman-family edit/junk/fresh-lift protections inherited on every counted event.
- Ring: min(coveredMonths/14, coveredBuckets/6, preciseCalls/2) with the three sub-meters listed on the detail sheet. Gate chip separate.
- Sigil scene: *Range Warden, LEGENDARY rarity with Torren as tonal patron: a high mesa watch-beacon crowned by one wide horizon arc bearing EXACTLY SIX small target pips, symbolizing every range of the body watched and won across the seasons, with a contained prismatic edge accent tracing the horizon arc.*

</details>

## Realm: the Rangefinder Plateau — four states

*A vast high-altitude granite mesa seen from its summit shelf: a broad stone survey terrace in the lower third, cut with thin sightline grooves radiating toward the cliff edge, low cairns, and a line of ancient stone survey pylons along the rim, each pierced by a hollow ring aperture like a natural rangefinder frame. Beyond the rim, an enormous open valley of distant flat-topped buttes recedes to a far horizon under a towering, impossibly clear sky. Palette law across all four states: cool slate granite and steel-blue dominate; electric-cyan #64D2FF is the only technological light; any gold stays in the #F5A623-#FFD34D family; crimson or red never appears.*

### THRESHOLD
Pre-dawn dark; pylons unlit, sightline grooves bare stone; the valley lost in deep blue gloom; one faint cyan glint waking inside the nearest pylon's ring aperture.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left, toward the lower-right. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. PALETTE LAW: cool slate granite and steel-blue dominate; electric-cyan #64D2FF is the only technological light; crimson or red must not appear anywhere; no gold in this state. The realm is: the Rangefinder Plateau at THRESHOLD — a high granite mesa summit before dawn, its broad stone survey terrace filling the lower third, cut with thin dormant sightline grooves of bare unlit stone radiating toward the cliff edge past low cairns; along the rim stand ancient unlit stone survey pylons, each pierced by a hollow ring aperture, and inside only the nearest pylon's ring a single faint electric-cyan glint has just woken; beyond the rim an enormous valley of distant flat-topped buttes lies almost lost in deep steel-blue gloom under a vast near-black pre-dawn sky; the air is still, cold, and silent — a place that exists and waits, gates just opened, nothing yet moving.
```

### STIRRED
Cold first light; the etched grooves wake with thin running cyan light; the nearest pylon projects one faint half-formed reticle ring over the valley; dust stirs; buttes emerge as silhouettes.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left, toward the lower-right. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. PALETTE LAW: cool slate granite and steel-blue dominate; electric-cyan #64D2FF is the only technological light; crimson or red must not appear anywhere; no gold in this state. The realm is: the Rangefinder Plateau STIRRED — the same high granite mesa summit at cold first light, its broad stone survey terrace in the lower third now waking: the thin etched sightline grooves run with newly lit threads of electric-cyan light flowing from the terrace toward the cliff edge, and the nearest of the ancient ring-pierced survey pylons projects one faint, half-formed translucent cyan reticle ring out over the valley; wind stirs low dust across the middle distance as the far flat-topped buttes emerge from steel-blue shadow as hard silhouettes; the upper-left sky remains deep, dark, and calm — systems lighting, motion beginning.
```

### SOVEREIGN
Full clear daybreak at altitude; every pylon alive, concentric cyan reticle rings locked onto the distant buttes; grooves blazing steady cyan; the far horizon and tallest butte crowned in molten gold — the flagship look.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left, toward the lower-right horizon. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. PALETTE LAW: cool slate granite and steel-blue dominate; electric-cyan #64D2FF is the technological light; gold appears ONLY in the #F5A623-#FFD34D molten-gold family and only where named; crimson or red must not appear anywhere. The realm is: the Rangefinder Plateau SOVEREIGN — the high granite mesa summit in full clear daybreak at altitude: every ancient ring-pierced survey pylon along the terrace rim is alive, each projecting concentric translucent electric-cyan reticle rings that reach across the enormous valley and lock onto the distant flat-topped buttes; the etched sightline grooves blaze with steady cyan light across the lower-third stone terrace; on the lower-right horizon the sky burns molten gold in the #F5A623-#FFD34D family and the tallest far butte is crowned in that same gold light — the realm at full glory, every range found; the upper-left third of the sky stays deep indigo, sparse, and calm.
```

### ASCENDED
Night sky opened to aurora and stars; sightlines visibly curve with the planet, stacked reticle rings climb into the stratosphere, terrace shards float in alignment; pale white-gold shimmer with faint contained prismatic refraction along the light arcs.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left, toward the lower-right. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. PALETTE LAW: cool slate granite and steel-blue dominate; electric-cyan #64D2FF is the technological light; any gold stays a pale white-gold within the #F5A623-#FFD34D family; a faint contained prismatic refraction may appear ONLY along the named light arcs; crimson or red must not appear anywhere. The realm is: the Rangefinder Plateau ASCENDED — the high granite mesa summit transfigured under a night sky opened to a slow aurora and dense starfield: the projected sightlines no longer run straight but visibly CURVE with the planet, great arcs of cyan-white light bending over the valley's rim and beyond the horizon, while translucent reticle rings stack upward into the stratosphere like a climbing ladder of light; shards of the stone terrace have lifted free and float in perfect alignment along the sightlines, and the distant flat-topped buttes hover subtly off their bases; a pale white-gold shimmer with faint contained prismatic refraction traces the light arcs; physics bend to the sightline here — the upper-left third of the sky remains near-black, sparse, and utterly calm.
```

## Scouter evolution — Torren chassis per Plan 1's ScouterSkin table (facet 1.00, sweep 0.00, aspect ~1.3): a thin exact rectangle lens with a fine hairline crosshair centered on the lens. Every stage detail below is a stroke-only parametric overlay on the existing crosshair layer of ScouterLens, rendered in that stage's material stroke — no new art assets.

- **iron**: Zeroing tick — one short calibration notch added to the lower vertical arm of the crosshair, matte iron stroke: the instrument has been sighted-in.
- **steel**: Mil-dot pips — EXACTLY TWO small brushed-steel dots flanking center on the horizontal crosshair arm, and a hairline aperture gap opening at the crosshair's intersection: a marksman's eye forming.
- **gold**: Range ring — one thin concentric reticle ring in the gold material stroke around the crosshair center, with four tiny ticks where it crosses the arms: the crosshair becomes a true rangefinder.
- **prismatic**: The scar — the range ring doubles into a fine twin ring, and one hairline diagonal scar-line crosses the lens's lower-left corner in the prismatic stroke: Torren's mark, earned rather than painted.

> Designer's honesty note: Weakest of the 12, in order. (1) take_aim (bronze instrument) is deliberately the softest badge: a well-formed declaration plus 2 chase days is near-free for anyone who trains a main lift — I kept it because bronze slot 2 must teach the called-shot mechanic before silver can demand it, and every gate it introduces (B>0, margin, edit-reset) is load-bearing for the rest of the ladder. (2) standing_orders (bronze tenure) and under_the_call (silver tenure) are visibly cousins — weeks-with-a-call-plus-any-work vs. days-of-90%-work-under-a-call; the measured units and quality bars differ, but they interrogate the same object and I won't pretend otherwise. (3) raised_bar's 'instrument' tag is the biggest role-stretch in the package: it is sustain-flavored (10-week window), and I tagged it instrument on the calibrated-raise/promise-precision reading while serial_achiever took tenure via its months-spread cap; the alternative (a third delivered-call counter as gold instrument, e.g. 3 bullseyes across 3 lifts) was cut because it would have made all three golds counts of the same delivery event, the exact crowding the distinctness audit flagged. (4) marksman and bullseye can grant off the same delivery; the count-based slot payout plus bullseye's 14-week gate keeps slot pacing honest, but the second grant is then gate-bound, mitigated only by the criterion-ring + 'unlocks in N wk' chip convention adopted package-wide (law 8). Tenure-scaling was used exactly where licensed and nowhere else: 4 weeks (bronze) / rolling-84-day accumulation (silver) / 8-deliveries-over->=4-months (gold) / 14-of-20 months (legendary), and both legendary #2/#3 are compound (deadeye: 4 simultaneous axes on one call; range_warden: tenure x 6/6-bucket breadth x precision) rather than longer timers. Standing assumptions that MUST hold or this package doesn't ship: targetDeclaredAt on Goal + threaded into GoalSample (declared blocker, assumed per task), deletedAt on GoalSample (soft-delete evidence hole), one NEW small plumbing item I'm adding to that list — the evaluator must stamp the COMPLETING e1RM onto GoalSample at close, or bullseye/deadeye/range_warden's precision axis is unreadable — and the pacing auditor's adoption fatal is answered on the product side, not the criterion side: I assume Torren prompts a called shot after each PR and onboarding seeds a frequency goal; every ETA above is measured from those prompts, and a user who ignores the goals sheet still shifts this whole ladder right, which is irreducible for the goals patron. Finally, spread_shot's entailment of Vego-style bucket PRs is accepted explicitly per the auditor's option B and should be recorded in the master unlock map.

---

# Luma Q., the Genius Engineer — *recovery* · simplified override (2026-08-20)

This override replaces the original Luma criteria preserved below for design history. The live contract now uses only three cumulative, plan-free counters:

- **Rested Workout** — the first 25-minute, 8-effective-set qualifying workout of local day D when the previous qualifying workout was 2–15 calendar days earlier. A 1-day gap has no full rest day; a 16+-day gap is a comeback and does not count.
- **Recovery Week** — qualifying workouts on 2 different days plus at least 1 Rested Workout.
- **Recovery Cycle** — bank 4 Recovery Weeks, explicitly mark a later week as a deload in Settings, then bank a Recovery Week at 80%+ of the four-week median within 2 weeks. The marked deload can be completely off or contain no more than 60% of that median. An unmarked empty week is absence, not a deload; completed cycles never reset.

| Tier | Form / Rested Workouts | Scouter / Recovery Cycles | Realm / Recovery Weeks |
|---|---|---|---|
| bronze | **Surge Rider** — 5 · wk 3 | **Lossless** — 1 · wk 7 | **Duty Cycle** — 7 · wk 8 |
| silver | **Even Trace** — 20 · wk 11 | **Deload Discipline** — 2 · wk 16 | **Steady State** — 18 · wk 20 |
| gold | **Verified Hypothesis** — 44 · wk 24 | **Controlled Descent** — 4 · wk 30 | **Recovery Protocol** — 30 · wk 33 |
| legendary | **Equilibrium** — 96 · wk 53 | **Unified Theory** — 8 · wk 68 | **Perpetual Motion** — 80 · wk 87 |

The evaluator reads no declared workout plan, sleep log, lifted weight, muscle selection, or exercise roster. Working-set count is used only to recognize the marked deload/return shape of a Recovery Cycle, so getting stronger or changing equipment cannot disqualify progress. The lifter may choose "as needed" or an advisory 4–12-week cadence in Settings; 6–8 weeks is shown only as a starting suggestion. The cadence never backfills deloads—the actual week must be marked, so changing the schedule cannot manufacture historical cycles.

## Archived Luma v5 design rationale — superseded by the override above

## BRONZE band — pays Form **The Engineer** · scouter **iron** · realm **THRESHOLD**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Surge Rider** `surge_rider` (reuse) | Start 5 workouts fully rested — a complete rest day before, with your last session 2 to 15 days earlier. | wk 2-3 | Rested sessions / 5 (shipped) |
| 2nd pays SCOUTER | instrument | **Lossless** `lossless` (new) | Return from rest at full power 3 times — top sets at 92%+ of your recent best on 2+ established lifts in each rested session. | wk 5-6 | Credited lossless sessions / 3 |
| 3rd pays DOMAIN | tenure | **Duty Cycle** `duty_cycle` (new) | Take at least 1 full rest day AND hit your planned workout days every week for 4 weeks straight. | wk 8-10 | Consecutive compliant weeks / 4 |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Surge Rider** `surge_rider`
- Criterion: The 5th qualifying workout that started with the rested surge armed — WorkoutSample.isRestedSurge, banked at session START via ProgressionEngine.isRested: the previous local calendar day contained ZERO qualifying workouts and the last training day was 2-15 days back; a day can bank the surge at most once. Config unchanged: {threshold: 5}.
- Gate: None — a count of distinct qualifying days, not a self-comparison; the 15-day recency cap already zeroes long absences (law 5 safe: rest days are chosen, gaps pay nothing).
- Farm-proofing: isRestedSurge is persisted at session start so it can never be backfilled; one credit per day; junk sets cannot make a workout qualify (>=8 effective sets with the load floor per fixed engine (b), >=25 active minutes).
- Ring: Rested sessions / 5 (shipped).
- Sigil scene: *Surge Rider, bronze rarity with Luma as tonal patron: one bold cresting energy-wave rising out of a small resting crescent at its base, symbolizing power gathered during a rest day and released on return*

**Lossless** `lossless`
- Criterion: 3 qualifying rested-surge sessions (WorkoutSample.isRestedSurge) in which the session contains >= minEligibleExercises 2 exercises each having >= minPriorDays 4 prior distinct training days, and EVERY such eligible exercise's top-set e1RM that day is >= retentionPercent 92 of that exercise's own best e1RM over the trailing lookbackDays 42. Config: {threshold: 3, retentionPercent: 92, minEligibleExercises: 2, minPriorDays: 4, lookbackDays: 42, historyWeeks: 3}.
- Gate: historyWeeks: 3, plus the structural minPriorDays 4 per-exercise floor (mirrors the 4-exposure PR floor) so a week-2 user cannot compare against a one-day 'best'.
- Farm-proofing: The comparator is the trailing BEST e1RM, not a reference session — sandbagging cannot lower it inside 42 days; junk sets are irrelevant (only the top e1RM per exercise counts) and the 4-distinct-day floor kills the never-logged-exercise trick; one credit per rested day, and the day itself requires a genuine rest day banked at session start. The minimal 'exploit' (two practiced lifts at >=92% intensity off rest) IS the desired behavior. No PR events anywhere (law 3 clean).
- Ring: Credited lossless sessions / 3.
- Sigil scene: *Lossless, bronze rarity with Luma as tonal patron: EXACTLY TWO identical bold power-arcs mirrored perfectly above and below one thin calm horizontal rest-line, symbolizing strength carried across rest with nothing lost*

**Duty Cycle** `duty_cycle`
- Criterion: 4 consecutive calendar weeks each satisfying both: (a) >= minRestDaysPerWeek 1 full rest day (a local calendar day with zero qualifying workouts); (b) qualifying days >= that week's plan target (input.plannedDaysPerWeek, evaluated per-week historically per fixed engine (d)). Config: {weeks: 4, minRestDaysPerWeek: 1, historyWeeks: 4}.
- Gate: historyWeeks: 4 — the four compliant weeks are themselves the history; short by design (bronze tenure, ~wk 10).
- Farm-proofing: Fixed engine (d) makes plan evaluation per-week historical, so dropping plannedDaysPerWeek cannot retroactively grant it, and a 1-day plan still costs four real training weeks plus weekly rest days; junk sets cannot create qualifying days; law 5 posture: the weekly rest day is prescribed recovery (Equilibrium precedent) — a 7-day trainer is asked to change a schedule, never a phase or a body.
- Ring: Consecutive compliant weeks / 4.
- Sigil scene: *Duty Cycle, bronze rarity with Luma as tonal patron: one bold engraved square-wave line rising and falling in EXACTLY FOUR equal pulses across the emblem, symbolizing work and rest alternating in engineered rhythm*

</details>

## SILVER band — pays Form **Schematics Orbit** · scouter **steel** · realm **STIRRED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Deload Discipline** `deload_discipline` (retune) | Run a real deload: build 3+ weeks at your normal volume, drop to 60% or less for a week, then return to full within 2 weeks. | mo 3 (wk 11-13) | LAW-8 FIX (progress(for:) returns nil today |
| 2nd pays SCOUTER | instrument | **Even Trace** `even_trace` (retune) | Hit your plan 6 straight weeks with steady volume — within 25% of your recent average and never below 80% of your norm. | mo 4 (wk 15-18) | Consecutive compliant weeks / 6 |
| 3rd pays DOMAIN | tenure | **Steady State** `steady_state` (new) | Come back strong from rest in 12 of 16 weeks — each with a rested workout keeping top sets at 92%+ of your recent best. | mo 6 (earliest wk 24) | Credited weeks in the current 16-week window / 12 |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Deload Discipline** `deload_discipline`
- Criterion: Unchanged shipped shape: >= buildWeeks 3 consecutive weeks each with weekly VERIFIED tonnage >= own trailing medianWeeks 12 median; then a low week <= lowPercent 60 of that median; then a return week >= the median within returnWindowWeeks 2. Config: {historyWeeks: 10 (raised from 8), buildWeeks: 3, lowPercent: 60, returnWindowWeeks: 2, medianWeeks: 12}.
- Gate: historyWeeks: 10 — a first deload cannot land inside month two off a thin baseline; the 12-week trailing median must exist and be > 0.
- Farm-proofing: Every number is the lifter's own trailing median; the low week must FOLLOW three at-or-above-median weeks so starting low earns nothing, and the return must clear the median within 2 weeks so quitting earns nothing; verified tonnage only (junk sets blocked by effective-set caps + load floor), group-agnostic so muscle-muting is inert; five distinct calendar weeks minimum — no one-session path. Law 5: a zero-training low week is permitted, never required.
- Ring: LAW-8 FIX (progress(for:) returns nil today — listed as a binary feat at ProgressionEngine.swift:1329): 3-stage arc — build weeks banked (x/3 → 1/3), low week logged (2/3), return cleared (3/3). The gate renders as a separate 'unlocks in N wk' chip, never folded into the arc.
- Sigil scene: *Deload Discipline, silver rarity with Luma as tonal patron: EXACTLY FIVE thick column-bars where the middle column drops deliberately short and the columns after it return to full height, with a small crescent resting above the short column, symbolizing a planned deload set between hard blocks; use restrained brushed-steel and silver internal relief cues, never an outer app-icon frame*

**Even Trace** `even_trace`
- Criterion: 6 consecutive calendar weeks each satisfying: (a) qualifying days >= plan target; (b) weekly verified tonnage within ±bandPercent 25 of the mean of the own preceding meanWeeks 4 weeks; (c) weekly tonnage >= floorPercent 80 of own trailing medianWeeks 12 median. NEW deloadPause: true — weeks belonging to a completed deload_discipline cycle (low week + return) PAUSE the count instead of resetting it, so the two silvers never fight. Config: {weeks: 6, bandPercent: 25, meanWeeks: 4, floorPercent: 80, medianWeeks: 12, deloadPause: true, historyWeeks: 10}.
- Gate: historyWeeks: 10, plus 4 completed tonnage weeks must precede the first candidate week (the rolling mean must exist) — structural floor ~wk 15.
- Farm-proofing: Clause (c) kills six-identical-tiny-weeks (perfectly smooth but under the 80% own-median floor); clause (a) kills 'train once a week very smoothly'; the band is a ratio of the OWN rolling mean so any absolute load qualifies (law 1); ±25% tolerates ~8%/wk compounding growth (verified against Barok) so it never fights progressive overload; six calendar weeks minimum, verified tonnage only, group-agnostic, no PR/e1RM term.
- Ring: Consecutive compliant weeks / 6 — criterion only (the draft's min-with-gate wording is DROPPED per law 8 and the cross-domain ring finding; the gate is a separate chip).
- Sigil scene: *Even Trace, silver rarity with Luma as tonal patron: one steady engraved oscilloscope trace running level between two thin parallel band-lines, with restrained brushed-steel and silver internal relief cues on the bands, never an outer app-icon frame*

**Steady State** `steady_state`
- Criterion: >= weeksRequired 12 distinct weeks inside a rolling windowWeeks 16 window, each containing >= 1 lossless reentry — a qualifying rested-surge session passing the Lossless test ({retentionPercent: 92, minEligibleExercises: 2, minPriorDays: 4, lookbackDays: 42}). Config: {windowWeeks: 16, weeksRequired: 12, historyWeeks: 12}.
- Gate: historyWeeks: 12 before any week credits — staggered above the other silvers (10/10/12) so it lands the mo 5-7 slot.
- Farm-proofing: Inherits Lossless's anti-farm core (trailing-best comparator, 4-day exercise floor, top-e1RM-only); credit is per-WEEK so clustering buys nothing and 12 distinct weeks force ~4 months of real rest-then-train rhythm; a week can only credit if a genuine rest day preceded a training day (surge banked at start, never backfillable); the 12-of-16 tolerance keeps it an effort curve rather than a reset-on-miss streak. Tenure defense: this is the bronze instrument's virtue HELD over a season — the one slot where same-virtue scaling is sanctioned.
- Ring: Credited weeks in the current 16-week window / 12.
- Sigil scene: *Steady State, silver rarity with Luma as tonal patron: an engraved wave that begins tall and settles smoothly into one perfectly level line toward the right, with restrained brushed-steel and silver internal relief cues along the settled line, never an outer app-icon frame*

</details>

## GOLD band — pays Form **Data-Mantle** · scouter **gold** · realm **SOVEREIGN**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Verified Hypothesis** `verified_hypothesis` (retune) | Deload properly (a light week, still training 2+ days), then set an all-time strength high within 3 weeks of returning. | mo 5 (wk 19-24) | 4-stage arc: build banked (1/4) → active low week logged (2/4) → return cleared (3/4) → peak window open, current ssLb vs prior peak (4/4) |
| 2nd pays SCOUTER | instrument | **Controlled Descent** `controlled_descent` (new) | Execute a textbook deload — one week at 40-60% volume while still training 2+ days, then back to full volume within a week. | mo 7 | 3-stage arc: build banked (1/3), in-band active low week logged (2/3), plan-met return cleared (3/3) |
| 3rd pays DOMAIN | tenure | **Recovery Protocol** `recovery_protocol` (retune) | Hit your workout plan and sleep well — 5+ nights at 90% of your usual sleep — in 8 out of 10 consecutive weeks. | mo 10 | LAW-8 FIX (nil-progress binary feat today): credited weeks in the current rolling 10-week window / 8 |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Verified Hypothesis** `verified_hypothesis`
- Criterion: A completed deload cycle (deload_discipline detector: buildWeeks 3 at/above own trailing 12-week median → low week <= lowPercent 60 → return >= median within returnWindowWeeks 2) whose low week retains >= lowWeekMinDays 2 qualifying days (= powerLevel.streakMinDaysPerWeek, so the CM streak survives — killing the fatal where the blessed rest-week path made the payoff arithmetically unearnable), followed within peakWindowWeeks 3 of the return week's end by a new ALL-TIME ssLb high (strictly > every prior plEvals ssLb point — payoff measured on STRENGTH, not PL, so neither volume-term recovery nor the CM ramp can pay or block it), where every bucket-best driving the increment comes from an exercise with >= minPriorDays 4 distinct training days. Config: {buildWeeks: 3, lowPercent: 60, lowWeekMinDays: 2, returnWindowWeeks: 2, peakWindowWeeks: 3, payoffMetric: 'ssLb', minPriorDays: 4, historyWeeks: 16}.
- Gate: historyWeeks: 16 — also structurally self-gating: an all-time ssLb high needs a real strength career and the cycle itself spans 5+ calendar weeks.
- Farm-proofing: A 5-week structural pattern that cannot be compressed; ssLb is a 90-day rolling best-per-bucket sum no setting can flip; the minPriorDays 4 clause is belt-and-suspenders over fixed engine (a) against the instant-verify SS spike; junk sets cannot raise a best e1RM; no PR event anywhere (law 3 clean). Zyn collision resolved: second_wind arms on a PL drawdown — an ACTIVE low week (2 qualifying days) barely dents PL, and the payoff currency differs (ssLb vs PL), so one behavior no longer lights two domains' golds.
- Ring: 4-stage arc: build banked (1/4) → active low week logged (2/4) → return cleared (3/4) → peak window open, current ssLb vs prior peak (4/4). Criterion only; the gate is a separate chip.
- Sigil scene: *Verified Hypothesis, gold rarity with Luma as tonal patron: an engraved power-line descending into one deliberate valley then rising past its old summit, crowned at the new peak by one bold check tick, symbolizing the predicted backoff paying off in new strength*

**Controlled Descent** `controlled_descent`
- Criterion: A textbook deload executed to specification: >= buildWeeks 3 at/above own trailing medianWeeks 12 median; a low week with tonnage INSIDE the band lowPercentMin 40 to lowPercentMax 60 of that median AND >= lowWeekMinDays 2 qualifying days (an ACTIVE deload — deliberate reduction, not disappearance); return within returnWindowWeeks 1 at >= 100% of the median WITH the plan met that week (returnPlanMet: true). Config: {buildWeeks: 3, lowPercentMin: 40, lowPercentMax: 60, lowWeekMinDays: 2, returnWindowWeeks: 1, returnPlanMet: true, medianWeeks: 12, historyWeeks: 24}.
- Gate: historyWeeks: 24 (gold band staggered 16/24/32) — deliberately a SECOND-or-later cycle: the wk-11 first deload cannot credit it, which also stops one cycle paying two gold rungs in the same week.
- Farm-proofing: All numbers are own-median ratios; the 40% floor kills the vanish-for-a-week path and the 2-day active-low floor makes absence strictly non-earning (the cleanest law-5 posture in the band); the 1-week return + plan-met clause kills quitting after the backoff; five+ distinct calendar weeks, verified tonnage only, group-agnostic, no PR/e1RM term. Instrument-role defense, stated openly: same event family as the silver spark BY DESIGN — the role measures execution QUALITY (band precision, active low week, tight plan-met return), not completion, and its clauses are exactly the audit's prescribed fixes (the active low week teaches the CM-preserving deload).
- Ring: 3-stage arc: build banked (1/3), in-band active low week logged (2/3), plan-met return cleared (3/3).
- Sigil scene: *Controlled Descent, gold rarity with Luma as tonal patron: a heavy engraved plumb-bob lowered on a taut line exactly onto a small marked cradle between two bracket stops, symbolizing a descent executed precisely to specification*

**Recovery Protocol** `recovery_protocol`
- Criterion: >= weeksRequired 8 of weeks 10 consecutive calendar weeks where each credited week has: (a) qualifying days >= plan target (usePlannedDays: true, replacing the shipped universal daysPerWeek 3); (b) >= nightsPerWeek 5 of 7 nights with logged totalSleepSeconds >= sleepBarPercent 90 of own trailing medianWeeks 12 MEDIAN nightly duration — replacing BOTH the shipped universal sleepHours 7 (law-1 violation) AND the draft's fatal median-vs-median bar: at 90% of a lagging median, sleeping more monotonically raises the pass rate (steady-state passes ~76-90% of nights instead of a coin-flip ~50%). Nights with no record are misses, never skips. Config: {weeks: 10, weeksRequired: 8, nightsPerWeek: 5, sleepBarPercent: 90, medianWeeks: 12, minNightsLogged: 60, usePlannedDays: true, historyWeeks: 32}.
- Gate: historyWeeks: 32 AND minNightsLogged: 60 — the 12-week sleep median must be a career median, and the pacing audit showed the old gate understated the structural floor by 5+ weeks; this lands the mo 9-14 slot.
- Farm-proofing: The bar is a FRACTION of the own lagging median, so inflating entries raises the own bar (self-limiting) while selective logging is a penalty (a missing night is a miss); the plan clause means sleep alone can never earn it; ten calendar weeks minimum; 8-of-10 keeps it an effort curve, not a perfection coin-flip (the lesson written into the shipped evaluator at ProgressionEngine.swift:1869-1875). DISCLOSED HOLE: SleepSample carries no createdAt, so fabricated constant values pass — unenforceable until the HealthKit bridge (B2). Ship this gate WITH B2 or add a 4th alternate gold; re-simulate the 90% bar against a real sleep distribution (SD ~50-60 min) before locking, per the audit.
- Ring: LAW-8 FIX (nil-progress binary feat today): credited weeks in the current rolling 10-week window / 8.
- Sigil scene: *Recovery Protocol, gold rarity with Luma as tonal patron: a crescent moon cradling a rising power-arc, calm and restorative while still strong*

</details>

## LEGENDARY band — pays Form **Unified Theory** · scouter **prismatic** · realm **ASCENDED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Equilibrium** `rested_edge` (retune) | Balance a half-year: a rest day plus your plan met every week for 26 weeks, including 2 full deload cycles — rare misses shielded. | mo 12-13 | Consecutive compliant weeks / 26, with 2 cycle pips alongside |
| 2nd pays SCOUTER | instrument | **Unified Theory** `unified_theory` (new) | Run the full playbook for 16 weeks: weekly rest days, plan met, one textbook deload, steady volume, and 10 strong rested returns. | mo 16-17 | Weeks in the current window compliant on all applicable axes / 16, with the deload cycle as a pip |
| 3rd pays DOMAIN | tenure | **Perpetual Motion** `perpetual_motion` (new) | Sustain a whole year — rest day and plan met all 52 weeks, 4 deload cycles, and 26 strong rested returns (rare misses shielded). | mo 22-26 | Consecutive compliant weeks / 52, with cycle pips (x/4) and reentry-week count (x/26) as sub-indicators |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Equilibrium** `rested_edge`
- Criterion: 26 consecutive calendar weeks (StreakEngine shield semantics: 1 shielded miss per shieldEveryWeeks 8, matching Nyra's 26-week badge so one bad week never vaporizes half a year) in which EVERY week has (a) >= minRestDaysPerWeek 1 full rest day and (b) qualifying days >= plan target, AND the run contains >= deloadCycles 2 completed deload_discipline cycles. Config: {weeks: 26, minRestDaysPerWeek: 1, deloadCycles: 2, shieldEveryWeeks: 8, historyWeeks: 48}. This is Plan 4's retune of the rested_edge slot (killing its law-3 PR dependency and the bodyweight-core-can't-PR hole), strengthened with the cycle clause so it is not Nyra's Eternal Flame plus a free rest-day rider. Key stays rested_edge so v3 art and awards carry over; display name becomes Equilibrium.
- Gate: historyWeeks: 48, rendered as a separate 'unlocks in N wk' chip (law 8 convention) — deliberately DECOUPLED from the 26-week run, which was previously the gate and let a week-1 start complete at ~mo 6-7: the run pre-fills before the gate opens and renders earned-and-pending exactly like Zyn's unbowed, so the earliest possible award is mo 11.0 and the stated ETA stays honest. The run itself stays 26 weeks (Nyra's Eternal Flame 26-wk precedent intact).
- Farm-proofing: Attendance alone cannot earn it — the embedded cycles demand real build/low/return blocks measured on own trailing medians; fixed engine (d) blocks the plan-drop retro-grant; shields keep it humane without making misses free; the 48-wk gate chip closes the early-completion hole (a wk-1 compliant run with both cycles inside it now waits, earned-and-pending, until mo 11) without lengthening the run; law 5: the weekly rest day is prescribed recovery — a 7-day trainer changes a SCHEDULE, never a phase or a body. Spark defense: the arrival proof of the ascended tier — the equilibrium state achieved for the first time; the year-scale hold lives in slot 3.
- Ring: Consecutive compliant weeks / 26, with 2 cycle pips alongside — never min'd with anything; the 48-wk gate renders as its own 'unlocks in N wk' chip, never folded into the arc, and a complete run before the gate shows earned-and-pending.
- Sigil scene: *Equilibrium, LEGENDARY rarity with Luma as tonal patron: a perfectly level engraved beam-balance holding a small flame on one pan and a crescent moon on the other at exactly equal height, with a contained prismatic edge accent along the beam, symbolizing training and rest brought into permanent balance*

**Unified Theory** `unified_theory`
- Criterion: ONE rolling windowWeeks 16 window in which ALL FOUR of Luma's instruments run simultaneously: (a) every week has >= 1 full rest day AND the plan met; (b) the window contains >= 1 textbook deload cycle to Controlled Descent spec ({lowPercentMin: 40, lowPercentMax: 60, lowWeekMinDays: 2, returnWindowWeeks: 1}); (c) >= losslessWeeks 10 of the 16 weeks contain a lossless reentry (retentionPercent 92 spec); (d) every non-cycle week holds the Even Trace band (within ±bandPercent 25 of own preceding meanWeeks 4 mean AND >= floorPercent 80 of own trailing medianWeeks 12 median). Config: {windowWeeks: 16, losslessWeeks: 10, bandPercent: 25, floorPercent: 80, meanWeeks: 4, medianWeeks: 12, lowPercentMin: 40, lowPercentMax: 60, lowWeekMinDays: 2, returnWindowWeeks: 1, historyWeeks: 44}.
- Gate: historyWeeks: 44 (legendary band staggered 48/44/52) — the axes it compounds are month-6+ skills; earlier windows should not count.
- Farm-proofing: Compound mastery, not a timer — the answer to 'legendary #2 must be worthy': each axis is individually farm-proofed (own-median ratios, trailing-best e1RM comparator, active-low floor, plan clauses) and their JOINT satisfaction inside one 16-calendar-week window is the content; no session, week, or setting flip can touch four axes at once. Sleep is deliberately excluded so the compound stays earnable by non-sleep-loggers.
- Ring: Weeks in the current window compliant on all applicable axes / 16, with the deload cycle as a pip.
- Sigil scene: *Unified Theory, LEGENDARY rarity with Luma as tonal patron: EXACTLY FOUR thin engraved elliptical orbit-rings sharing one bright central nucleus like a unified schematic diagram, with a contained prismatic edge accent on the outermost ring, symbolizing every law of recovery proven in one system*

**Perpetual Motion** `perpetual_motion`
- Criterion: 52 consecutive calendar weeks (shielded: 1 per shieldEveryWeeks 8, max 6 shields) each with >= minRestDaysPerWeek 1 full rest day AND the plan met, containing >= deloadCycles 4 completed deload_discipline cycles AND >= losslessWeeks 26 distinct weeks with a lossless reentry — the whole doctrine held for a full year. Config: {weeks: 52, minRestDaysPerWeek: 1, deloadCycles: 4, losslessWeeks: 26, shieldEveryWeeks: 8, historyWeeks: 52}.
- Gate: historyWeeks: 52, structurally self-gating — the year-run is the history; in practice it CONTINUES the Equilibrium run, so the earliest credible completion trails Equilibrium by 6+ months.
- Farm-proofing: Tenure slot using the sanctioned duration-scaling (the 26-week Equilibrium spine held to 52) but compounded so it is not just a longer timer: 4 own-median deload cycles and 26 reentry-craft weeks must live INSIDE the run — attendance alone fails both added axes; shields keep a real year humane; absence never pays (rest days are scheduled, gaps break the run); every sub-criterion inherits its parent badge's anti-farm properties.
- Ring: Consecutive compliant weeks / 52, with cycle pips (x/4) and reentry-week count (x/26) as sub-indicators.
- Sigil scene: *Perpetual Motion, LEGENDARY rarity with Luma as tonal patron: one bold engraved waterwheel whose EXACTLY TWELVE paddles are small moon-phases completing a full cycle around the rim, turning forever on a thin stream of calm water, with a contained prismatic edge accent on the wheel rim*

</details>

## Realm: The Stillwater — four states

*A vast night lake held mirror-calm inside a ring of dark glass-and-steel laboratory terraces, with segmented readout cells glowing beneath the water's surface like sleeping instruments. Above the far shore rests a great lattice observatory sphere — Luma's shoulder globe at architectural scale — beneath a thin crescent moon, and schematic light-traces run along the walkway edges. The water itself is the instrument: everything the lab measures is written in light beneath its glass-still surface.*

### THRESHOLD
Dormant and dark — instruments asleep, black-mirror water, one faint cyan standby line, the thinnest crescent, cold mist; the gates have just opened and the lab has not woken.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. The realm is: the Stillwater at THRESHOLD — a vast night lake held perfectly mirror-calm inside a ring of dark, dormant glass-and-steel laboratory terraces, every instrument asleep; beneath the black glass surface a row of segmented readout cells waits unlit, with EXACTLY ONE faint electric-cyan (#64D2FF) standby line glowing low across the lower-right water; above the far shore a great dark lattice observatory sphere rests powered down beneath the thinnest sliver of crescent moon, thin cold mist hugging the shoreline; near-black ink-navy and desaturated deep teal dominate, hushed and expectant — the gates have just opened and the lab has not yet woken; no warm light, no gold anywhere, and never any crimson or red.
```

### STIRRED
Systems light, motion begins — first slow ripple rings cross the mirror, readout cells wake in sequence beneath the surface, walkway traces start running, the sphere half-lit.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. The realm is: the Stillwater at STIRRED — the same vast night lake and ring of glass-and-steel laboratory terraces now waking: slow concentric ripple rings cross the mirror surface from the lower-right, segmented readout cells light one after another in sequence beneath the water, and thin electric-cyan (#64D2FF) schematic light-traces begin to run along the walkway edges; the great lattice observatory sphere above the far shore is half-lit, its lower hemisphere glowing in wireframe teal (#5FD8D8), and the crescent moon burns a little brighter; deep ink-navy water with awakening cyan and teal accents dominates — quiet motion everywhere, no glare; keep the upper-left water dark and undisturbed; no gold yet, and never any crimson or red.
```

### SOVEREIGN
Full glory, the flagship look — the whole lab luminous, cyan schematics projected across the water, the sphere fully lit projecting a crescent, and ONE calm molten-gold seam lying across the lower water.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. The realm is: the Stillwater at SOVEREIGN — the lake laboratory in full glory: the mirror-calm water carries luminous electric-cyan (#64D2FF) schematic projections — lattice grids, orbit arcs, and glyph-light rising from the segmented readout cells beneath the surface; the great lattice observatory sphere blazes fully lit in wireframe teal (#5FD8D8), projecting a large luminous crescent above the far shore, and EXACTLY ONE calm molten-gold seam of light (#F5A623 to #FFD34D) lies across the lower-right water like a single still golden channel — the only warm light in the realm; walkway traces at full brightness, with the strongest light and richest detail kept to the lower-right and center; saturated cyan and deep teal over ink-navy dominate; the upper-left third stays calm dark water; gold appears nowhere except that single seam, and never any crimson or red.
```

### ASCENDED
Transfigured, physics bend — water stands in motionless glass columns, droplets hang frozen, equation-glyphs drift like snow, the sphere levitates with separated rings, and the mirror reflects a different star-dense sky; contained prismatic shimmer on edges.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. The realm is: the Stillwater at ASCENDED — the lake transfigured, physics bending: columns of water stand motionless like glass pillars off the lower-right shore, droplets hang frozen mid-air catching cyan light, and luminous equation-glyphs and schematic fragments (#64D2FF with #7FE3FF highlights) drift down like slow snow across the scene; the great lattice observatory sphere levitates above the far shore with its wireframe rings separated and orbiting around it, and the mirror surface reflects a DIFFERENT sky than the one above — a star-dense cosmos in the reflection beneath a near-empty night sky; one calm molten-gold seam (#F5A623 to #FFD34D) still crosses the lower water, doubled by its impossible reflection; a thin contained prismatic near-white shimmer edges only the standing water columns and the sphere's outermost ring; deep ink-navy, electric cyan, and teal dominate; the upper-left third stays calm and dark; never any crimson or red.
```

## Scouter evolution — Luma's chassis on the shared parametric ScouterLens (Plan 1): facet 0.20 (softly rounded corners), sweep 0, aspect 1.10 (wide, low readout lens), frameWeight 0.9, tickDensity 1.2, scanAngle 0. Her one accent glyph (~10-line path) is the SEGMENTED FIVE-CELL READOUT BAND on the lower rail — the 'rest ledger' already canon in her Form II portrait. All four stages vary only materials plus that band's parameters; zero new art, no animation loops (CPU-trap law).

- **iron**: The five-cell readout band debuts on the lower rail: five segmented cells etched in matte iron, all dark, their separators sharing the rim's iron stroke at frameWeight 0.9.
- **steel**: Brushed-steel rim and steel cell bezels; the cells now FILL with dim cyan mapped statically to the set gauge's charge level — a parametric fill fraction re-rendered per state change, never a repeatForever loop.
- **gold**: One continuous molten-gold hairline (#F5A623 family) runs the lower rail through all five cell bezels — the 'stillwater line' from her Form III art; cell separators turn gold, and at full charge the cells read solid cyan behind the gold seam.
- **prismatic**: All five cells lit with a static prismatic gradient graded across the band; a faint lat-long wireframe arc pair (the shoulder-globe motif) etched at 20% opacity in the lens's upper-right glass; the rim gains the contained prismatic edge stroke.

> Designer's honesty note: Weakest three of my 12, in order: (1) duty_cycle (bronze tenure) — attendance-shaped and near-free for anyone who already keeps a weekly rest day; I accept it because it is the ~wk-10 bronze tenure (lowest stakes), the plan-met clause gives it real cost for under-planners, and fixed engine (d) closes the plan-drop farm. (2) controlled_descent (gold instrument) — the most derivative axis in the slate: the same deload event family as the silver spark with precision clauses; my defense is that the instrument role is DEFINED as execution-quality and its clauses are exactly the audit's prescribed fixes (the active low week teaches the CM-preserving deload), but an auditor could still read it as 'silver spark with adjectives'. (3) recovery_protocol (gold tenure) — the statistical fatal is fixed (a 90%-of-lagging-median bar is monotone-trainable, unlike the median-split) but it still rides manual sleep logging with no SleepSample.createdAt, so fabricated constant values are undetectable; it is deliberately the ONLY sleep badge among the 12, yet it sits in gold, so a non-logger permanently caps at 2 of 3 golds — ship its gate with HealthKit B2 or add a 4th alternate gold candidate, and re-simulate the 90% bar (and even_trace's new deloadPause) in the sim harness before locking (Plan 4 blocker 5). Tenure-scaling was used deliberately and only where sanctioned: the rest+plan spine scales duty_cycle 4wk → rested_edge/Equilibrium 26wk → perpetual_motion 52wk, with the top two compounded (embedded deload cycles, lossless-reentry weeks) so they are not pure timers; and the Lossless virtue scales bronze instrument → steady_state silver tenure. Two structural caveats: streak-shaped ETAs (equilibrium, perpetual_motion) are dominated by when the final successful run STARTS — though Equilibrium's new 48-wk gate chip now hard-floors it at mo 11.0 regardless of run start, so only the upside variance remains — and those targets are medians with wide variance; and Equilibrium is tenure-SHAPED but tagged spark because it is the arrival proof of the ascended tier at mo 12 — role and slot cannot both be perfectly honored there, and I chose slot pacing. Engine line-items this slate requires: progress(for:) cases for all 9 non-shipped keys plus rings for deload_discipline and recovery_protocol (both nil today, law-8 violations), gates rendered as separate 'unlocks in N wk' chips per the cross-domain ring finding — including Equilibrium's 48-wk chip with the earned-and-pending pre-fill exactly like Zyn's unbowed — and the return_on_rest draft is CUT per three fatal findings (its salvageable conversion idea survives at bronze scale as Lossless, rebuilt on trailing-best e1RM instead of Zyn's net-vs-reference currency).

---

# Gosi, the Bottomless — *variety / breadth*

> **LIVE CONTRACT OVERRIDE — 2026-08-20.** The detailed Gosi design below is retained as art and pacing provenance; its old criteria are archived. Live Gosi uses only three plan-free counters. **Arsenal Marks** pay forms at 12 / 120 / 280 / 600; one mark needs 2+ effective sets on the same exercise on two distinct qualifying workout days. **Complete Coverage Weeks** pay scouters at 3 / 11 / 26 / 60; each completed week needs qualifying workouts on two days and 2+ set-credits for every enabled group, with primary sets worth 1 and compound secondary muscles worth 1/2. Fixed four-week **Coverage Blocks** pay realms at 1 / 4 / 8 / 20; each block passes with three Complete Coverage Weeks. A qualifying workout is 25+ active minutes and 8+ effective working sets. Misses never erase banked progress, and no live Gosi badge reads a plan, PR, load, rep range, fixed roster, or minimum enabled-group count. Authoritative names, ETAs, and unlocks are in `docs/badge-unlock-chart.md`.

## BRONZE band — pays Form **The Cheerful Powerhouse** · scouter **iron** · realm **THRESHOLD**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Explorer** `explorer` (reuse) | Try 15 different exercises, putting in real working sets on at least 2 separate days for each. | wk 3 | Distinct lifts with >= 2 logged days / 15 (criterion-bound; no gate exists to pollute it) |
| 2nd pays SCOUTER | instrument | **Full Circle** `full_circle` (new) | Cover your whole body in one week — 2+ working sets for each of 6+ muscle groups, across at least 2 training days. | wk 6 | Groups fed >= 2 primary sets this ISO week / |requiredGroups| - live within the week, resets at the week boundary |
| 3rd pays DOMAIN | tenure | **Well-Tended** `well_tended` (new) | Tend every muscle group for 6 straight weeks — never let one go 14 days without a day of at least 2 working sets. | wk 10 | Weeks held in the current warm span / 6; on a reset the label names the group that went cold (law-8 legibility fix from the audit) |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Explorer** `explorer`
- Criterion: >= threshold(15) distinct exerciseIDs, each with non-warmup EFFECTIVE sets (load-floor filtered, fixed engine) on >= minDays(2) distinct local calendar days inside qualifying sessions; earned at the set that gives the 15th lift its 2nd day. Config {threshold: 15, minDays: 2}. Evaluator rewrite required: the shipped one (ProgressionEngine.swift:1980) counts bare first sightings, and badgeCounts at :325 hard-codes the /20 prestige divisor - both must read config (Plan 4 blocker 3).
- Gate: None by design: a month-1 raw accumulation, not a best-of comparison, so law 2 does not bite; the minDays(2)-per-lift rule is the structural anti-tourism gate (a lift poked once never counts).
- Farm-proofing: One session advances at most one day per lift, so no single-session path. Junk sets excluded by the effective-set load floor. Rename-farming needs real logged sets on 2 separate days per fake name - the user-owned exercise-identity hole is shared catalog-wide and accepted at bronze stakes.
- Ring: Distinct lifts with >= 2 logged days / 15 (criterion-bound; no gate exists to pollute it).
- Sigil scene: *Explorer, bronze rarity with Gosi as tonal patron: a bold four-point compass rose over crossed dumbbells, symbolizing a first arsenal of lifts explored*

**Full Circle** `full_circle`
- Criterion: One completed ISO week in which every group in requiredGroups(week) receives >= minSetsPerGroup(2) PRIMARY effective sets, |R| >= minGroups(6), and the week has >= minQualifyingDays(2) qualifying days. An untracked group joins that week's R only at >= strayAdmissionSets(4) credited sets (stray-set audit fix). The qualityEdge (each group >= qualityEdgePercent(30)% of its OWN trailing-8-week median credit) is waived while logged history < 4 weeks, so the bronze stays reachable. Config {minSetsPerGroup: 2, minGroups: 6, minQualifyingDays: 2, strayAdmissionSets: 4, qualityEdgePercent: 30, historyWeeks: 4}. This is the coverage-week ATOM that full_arsenal later banks - bronze teaches it once, done well.
- Gate: historyWeeks 4 (loggedWeekCount at grant). Relativity: R is the user's own tracked group set, resolved by the shipped 28-day-stability + primary-work rule.
- Farm-proofing: The unit is a whole ISO week with >= 2 qualifying days - no session exploit. Primary-only credit plus the load floor kills junk filler. Muting is handled by requiredGroups; the admission rule means one stray experimental set cannot void the week (the audit's punish-curiosity fix). Group-level unit, so rename-farming buys nothing.
- Ring: Groups fed >= 2 primary sets this ISO week / |requiredGroups| - live within the week, resets at the week boundary.
- Sigil scene: *Full Circle, bronze rarity with Gosi as tonal patron: one unbroken thick ring of EXACTLY SIX identical round wellstones evenly spaced around an open well-mouth center, symbolizing one week that fed every corner*

**Well-Tended** `well_tended`
- Criterion: A span of spanWeeks(6) consecutive completed ISO weeks in which every group required at any point (per-week requiredGroups with the strayAdmissionSets(4) admission rule) never exceeds maxGapDays(14) between touch days, where a touch = a local day carrying >= minSetsPerTouch(2) primary effective sets for that group; |R| >= minGroups(6). A touch in the 14 days before the span start seeds each group's clock, so the leading edge is real. Config {spanWeeks: 6, maxGapDays: 14, minSetsPerTouch: 2, minGroups: 6, strayAdmissionSets: 4, historyWeeks: 8}. Short duration by design - the bronze tenure teaches the continuity virtue the gold tenure holds for 20 weeks.
- Gate: historyWeeks 8, plus the 6-consecutive-week span itself (earliest credible start is week 3, landing the grant at week 9-10).
- Farm-proofing: A 6-week worst-case span cannot be manufactured in a session. A single junk set neither ticks nor rescues a clock (2-set touch + load floor). Untracking mid-gap never repairs a recorded gap - it only stops future judgment. The 14-day tolerance survives a normal split plus a 10-day trip, so it does not become a stealth attendance badge. Rename-proof (group-level unit).
- Ring: Weeks held in the current warm span / 6; on a reset the label names the group that went cold (law-8 legibility fix from the audit).
- Sigil scene: *Well-Tended, bronze rarity with Gosi as tonal patron: a compact stone well-mouth wrapped by EXACTLY SIX evenly spaced rope coils with a full raised bucket at its center, symbolizing six weeks with no corner gone cold*

</details>

## SILVER band — pays Form **A Broader Grin** · scouter **steel** · realm **STIRRED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Every Angle** `many_angles` (reuse) | Work 6 muscle groups from multiple angles in 8 weeks — 2 different exercises per group, each done on 2 or more days. | wk 10 | Groups served by >= 2 movements / 6 |
| 2nd pays SCOUTER | instrument | **No Weak Link** `no_weak_link` (retune) | Train 8+ days in 4 weeks and give every muscle group at least 40% of the work your most-trained groups get. | mo 4 | Required groups at or above the bar / |R| (e |
| 3rd pays DOMAIN | tenure | **Perfect Form** `perfect_form` (retune) | Polish what you know for 6 weeks — 12+ familiar exercises, 2+ training days a week, and at most 1 brand-new movement. | mo 6 | Clean weeks in the current run / 6, with the run-breaking exposure named on reset |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Every Angle** `many_angles`
- Criterion: Over the trailing windowDays(56): R = requiredGroups(window), require |R| >= minGroups(6); groupsNeeded = min(coverGroups(6), |R|). A group is SERVED when >= exercisesPerGroup(2) distinct exerciseIDs each have PRIMARY effective sets for it (SetSample.muscle == g; secondary credit does not count - an angle must be aimed at the group) on >= minDaysPerExercise(2) distinct days in-window. Grant when served groups >= groupsNeeded. Config {windowDays: 56, exercisesPerGroup: 2, minDaysPerExercise: 2, coverGroups: 6, minGroups: 6, historyWeeks: 8}. Deliberately 6 groups, not all - the in_the_zone/rested_edge split-shape lesson.
- Gate: historyWeeks 8, plus the rolling 56-day window with 2-day minimums per movement (earliest grant is structurally past month 1). Relativity: judged against the user's own tracked groups and own movement inventory.
- Farm-proofing: 6 groups x 2 movements x 2 days = 12 exercise-days minimum spread across the calendar - no session path. Muting below 6 groups makes it unearnable rather than easier (correct direction for variety). Junk day-ticks blocked by the load floor. HONEST HOLE, documented: exercise identity is user-owned, so a duplicate custom name can fake an angle; the provenance plumbing (isCatalogExercise/createdAt on SetSample) was ruled out, so this ships on the same accepted basis as explorer/bottomless - a fake still costs 2 real training days per fake name.
- Ring: Groups served by >= 2 movements / 6.
- Sigil scene: *Every Angle, silver rarity with Gosi as tonal patron: EXACTLY SIX identical arrowheads striking one shared round target-stone from six evenly spaced directions, with restrained brushed-steel and silver internal relief cues on the arrowheads*

**No Weak Link** `no_weak_link`
- Criterion: Over the trailing windowDays(28): R = tracked required groups PLUS any untracked group with >= strayAdmissionSets(4) credited sets in-window (audit fix 1 - a stray set no longer obligates you, real work still does); require |R| >= minGroups(6) and >= minQualifyingDays(8) qualifying days in-window. c(g) = effective-set credit (primary 1.0 + secondary 0.5, load-floor filtered - audit fix 3). Let P75 = 75th percentile of {c(g): g in R}. Grant when every g in R has c(g) >= minSharePercent(40)% of P75 AND c(g) >= minSetsPerGroup(2). Config {windowDays: 28, minSharePercent: 40, minGroups: 6, minSetsPerGroup: 2, minQualifyingDays: 8, strayAdmissionSets: 4, historyWeeks: 14}. P75 replaces the draft's median so a bimodal fed/starved body fails (audit fix 2); 40 vs 45 percent is the sim-harness dial (Plan 4 blocker 5).
- Gate: historyWeeks 14 - sized to the silver #2 slot (mo 3-5). The criterion itself needs no best-of gate: it is a within-window distribution test against the user's own groups, so month 1 is never trivially the best month.
- Farm-proofing: Purely relative - no absolute number to game. Thin-window shrinkage blocked by the 8-qualifying-day floor. Configure-collect-revert requires 28 days of genuine abandonment and re-enters R at >= 4 sets. Junk sets excluded by the load floor; secondary credit means compounds already feed weak groups, so no filler-isolation incentive. Rename-proof (group unit).
- Ring: Required groups at or above the bar / |R| (e.g. '8 of 9 fed') - criterion-bound; the 14-week gate renders as a separate 'unlocks in N wk' chip, never folded into the fraction.
- Sigil scene: *No Weak Link, silver rarity with Gosi as tonal patron: a closed circular chain of EXACTLY EIGHT identical stout links with none thinner than its neighbors, with restrained brushed-steel and silver internal relief cues*

**Perfect Form** `perfect_form`
- Criterion: A run of cleanWeeks(6) consecutive completed ISO weeks in which (a) at most graceExposures(1) first-ever exposure occurs across the whole run (first non-warmup set of a never-logged exerciseID) - the rotator-friendly form of the audit fix, since the catalog-flag alternative needs ruled-out plumbing; (b) every week has >= minDaysPerWeek(2) qualifying days; (c) >= minExercises(12) distinct exercises are trained across the run. Granted at the last qualifying session of the 6th clean week. Config {cleanWeeks: 6, graceExposures: 1, minDaysPerWeek: 2, minExercises: 12, historyWeeks: 22}. Replaces the shipped net-positive-session implementation (ProgressionEngine.swift:1422) per Plan 4.
- Gate: historyWeeks 22 - sized to the silver #3 slot (mo 5-7) - plus the structural gate that matters more: clause (c) means the run must span a 12-lift arsenal, so you must own breadth before settling into it counts. If a user's clean run completes before week 22, the ring holds full with the explicit 'unlocks in N wk' chip (cross-domain law-8 fix).
- Farm-proofing: The unit is 6 consecutive weeks - no session exploit. Absence breaks the run (clause b), narrowing breaks clause (c), and rename-farming actively HURTS: a duplicate custom name registers a first exposure and burns the single grace. Junk sets buy nothing (nothing is volume-counted). The grace exposure resolves the punishes-exploration tension the distinctness audit flagged, without the unavailable catalog flag.
- Ring: Clean weeks in the current run / 6, with the run-breaking exposure named on reset.
- Sigil scene: *Perfect Form, silver rarity with Gosi as tonal patron: a flawless mirror-symmetric crest resting over a calm well-mouth, polished, balanced, and uncracked, with restrained brushed-steel and silver internal relief cues*

</details>

## GOLD band — pays Form **The Well Glows** · scouter **gold** · realm **SOVEREIGN**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Full Arsenal** `full_arsenal` (retune) | Bank 16 whole-body weeks (in a row or not) — every muscle group getting 2+ solid sets near its usual weekly amount. | mo 5 | Coverage weeks banked / 16 - failed weeks do not advance it, so it is not a calendar timer |
| 2nd pays SCOUTER | instrument | **Full Spectrum** `full_spectrum` (new) | Train 6 muscle groups both heavy (6 reps or fewer near your best) and high-rep (10+), each style on 2+ days, within 8 weeks. | mo 7 | Zone-cells filled / 12 (6 groups x 2 zones), each cell labeled heavy/volume per group |
| 3rd pays DOMAIN | tenure | **Nothing Goes Cold** `no_cold_corners` (retune) | Go 20 straight weeks without letting any muscle group sit idle 14+ days — a day with 2 working sets keeps it warm. | mo 11 | Weeks held in the current span / 20, with the coldest group and its gap named on reset (law-8 legibility fix) |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Full Arsenal** `full_arsenal`
- Criterion: Accumulate coverageWeeks(16) distinct completed ISO weeks (non-consecutive fine), each passing the full_circle atom: every g in that week's R gets >= minSetsPerGroup(2) primary effective sets AND >= qualityEdgePercent(30)% of g's OWN trailing-8-week median credit (the audit's quality edge, so a token week does not bank and the 16 weeks measure something the lifter can influence), |R| >= minGroups(6), >= minDaysPerWeek(2) qualifying days, untracked groups admitted at strayAdmissionSets(4). Granted at the last qualifying session of the 16th banked week. Config {coverageWeeks: 16, minSetsPerGroup: 2, qualityEdgePercent: 30, minGroups: 6, minDaysPerWeek: 2, strayAdmissionSets: 4, historyWeeks: 18}. Replaces the shipped rolling-7-day version (ProgressionEngine.swift:1995).
- Gate: historyWeeks 18; the 16-week accumulation is itself the dominant gate - this cannot exist in month 1 by construction.
- Farm-proofing: Weeks are banked, not streaked - no boundary gaming, and a missed week costs nothing but time. Token coverage killed twice: minSetsPerGroup 2 and the per-group own-median quality edge. Anti-mute hardening: minGroups 6 closes the shipped hole where untracking 8 groups made weeks trivially complete; the admission rule means a stray experimental set cannot void a week. Rename-proof (group unit).
- Ring: Coverage weeks banked / 16 - failed weeks do not advance it, so it is not a calendar timer.
- Sigil scene: *Full Arsenal, gold rarity with Gosi as tonal patron: a semicircular rack fanning EXACTLY NINE distinct silhouetted armaments above an open well-mouth, the whole emblem in plain molten gold*

**Full Spectrum** `full_spectrum`
- Criterion: Over the trailing windowDays(56): R = requiredGroups (strayAdmissionSets(4) applies), require |R| >= minGroups(6); groupsNeeded = min(coverGroups(6), |R|). A group is SPANNED when it has primary effective sets in BOTH loading zones - heavy: reps <= heavyRepMax(6) AND the set's e1RM >= heavyIntensityPercent(80)% of that exercise's OWN trailing heavyIntensityWindowDays(42)-day best e1RM (the intensity floor: a heavy-zone set must actually be heavy for YOU, not merely low-rep); volume: reps >= volumeRepMin(10) passing the standard effective-set load floor - each zone on >= minDaysPerZone(2) distinct days. Config {windowDays: 56, heavyRepMax: 6, heavyIntensityPercent: 80, heavyIntensityWindowDays: 42, volumeRepMin: 10, minDaysPerZone: 2, coverGroups: 6, minGroups: 6, historyWeeks: 28}. heavyRepMax 6 (not 8) so a standard 8-12 straight-sets program does not auto-fill both zones - the badge measures a deliberate loading CHOICE. New axis: vary the LOAD, not just the movement - the craft gold of the variety domain, unclaimed by any other domain (Vego's buckets are exercises, Barok's is tonnage).
- Gate: historyWeeks 28 - sized to the gold #2 slot (mo 6-9). Relativity: the rep boundaries are structural constants (like '2 days' or '6 groups'), while both qualifying loads are relative to the user's own e1RM per law 1 - the volume zone against own best (standard floor), the heavy zone against own trailing-42-day best at 80%.
- Farm-proofing: The intensity floor kills the token path the audit caught: a 40%-of-best warm-up double now computes e1RM ~43% of trailing best against an 80% bar - rejected (simulated: 56kg x2 -> e1RM 59.7 vs floor 112.0 for a lifter whose best is 100kg x12). The cheapest qualifying heavy set is a double at ~75% of own best e1RM or a 6-rep set at ~67% - genuine heavy work by that lifter's own standard, self-scaling because the 42-day trailing best moves with them. Re-simulated the 8-12 straight-sets persona: zero sets pass reps <= 6, heavy zone stays EMPTY, so the badge is unreachable without a real loading change - fixing the old contradiction where 8-rep sets counted as heavy. Honest calendar pricing: heavy days are shareable across groups, so the minimum path is ~2 heavy days + 2 volume days total, not 12 - the price is the 80%-intensity loading itself, which cannot be tokenized, not calendar volume. The 42-day trailing window also blocks sandbagging (detraining to lower the bar costs more strength than it saves, and law 5 already forbids requiring absence). Rename-farming buys nothing: a fresh exerciseID has no trailing best, and under the fixed engine (defect a) a first-day lift cannot instantly anchor a favorable one - its first heavy sets ARE its best, so the 80% bar is met only by working at that new lift's own top end anyway. Muting below 6 groups blocks it rather than easing it.
- Ring: Zone-cells filled / 12 (6 groups x 2 zones), each cell labeled heavy/volume per group.
- Sigil scene: *Full Spectrum, gold rarity with Gosi as tonal patron: a perfectly level balance beam bearing ONE massive round stone on one side and EXACTLY FIVE small identical stones on the other, symbolizing heavy and light work held in equal measure, in plain molten gold*

**Nothing Goes Cold** `no_cold_corners`
- Criterion: A span of spanWeeks(20) consecutive completed ISO weeks in which every group required at any point in the span (per-week requiredGroups + strayAdmissionSets(4) admission - audit fix) has consecutive touch-day gaps <= maxGapDays(14), where a touch = a local day carrying >= minSetsPerTouch(2) primary effective sets for that group; a touch in the 14 days before span start seeds the clock; |R| >= minGroups(6). The draft's every-week-attendance clause is REMOVED (Nyra-leak fix): only per-group gaps matter, so a 10-day trip survives and the badge measures corner-tending, not showing up. Config {spanWeeks: 20, maxGapDays: 14, minSetsPerTouch: 2, minGroups: 6, strayAdmissionSets: 4, historyWeeks: 36}.
- Gate: historyWeeks 36 plus the 20-consecutive-week worst-case span - sized to the gold #3 slot (mo 9-14); realistic earning includes a reset or two.
- Farm-proofing: A 20-week worst-case metric is unmanufacturable in any burst. Junk sets cannot tick a touch (2-set + load floor). Untracking never repairs a recorded gap - the gap is logged while the group is still required. Distinct from full_arsenal in both directions: a 2-week A/B rotation holds this and never banks a complete week, while banked weeks can hide a 5-week calf blackout. Rename-proof (group unit).
- Ring: Weeks held in the current span / 20, with the coldest group and its gap named on reset (law-8 legibility fix).
- Sigil scene: *Nothing Goes Cold, gold rarity with Gosi as tonal patron: a well-mouth hub radiating EXACTLY EIGHT spokes, each tipped with an identical glowing node and none dimmed, in plain molten gold*

</details>

## LEGENDARY band — pays Form **The Boundless** · scouter **prismatic** · realm **ASCENDED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Bottomless** `bottomless` (reuse) | Build deep variety — 20 different exercises, each trained on 8+ separate days, spread across 6 muscle groups. | mo 12 | Exercises at >= 8 logged days / 20 |
| 2nd pays SCOUTER | instrument | **Master of Arms** `master_of_arms` (new) | Hold everything for 12 weeks: balanced volume, 2 exercises per group, no muscle idle 14+ days, and 24+ lifts trained twice. | mo 17 | Conditions currently held / 4, each labeled (Balance, Angles, Warmth, Breadth) with its own sub-fraction |
| 3rd pays DOMAIN | tenure | **Wellspring Eternal** `wellspring_eternal` (new) | Sustain breadth for a year — in each of 4 straight quarters, bank 8 whole-body weeks and work 6 groups from multiple angles. | mo 24 | Quarter-blocks completed in the current run / 4, with a sub-ring of coverage weeks banked in the active block / 8 |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Bottomless** `bottomless`
- Criterion: >= threshold(20) distinct exerciseIDs, each with primary effective sets on >= minDays(8) distinct days, spread across >= min(groups(6), |requiredGroups|) of the lifter's tracked groups. Config {threshold: 20, minDays: 8, groups: 6, historyWeeks: 40}. Exactly Plan 4's PR-rebalance retune: deletes the prEvents walk in the shipped evaluator (ProgressionEngine.swift:2064), making the whole domain law-3 clean and fixing the bodyweight-core-cannot-PR hole. 160 exercise-days minimum - the arrival proof of legendary-tier depth, the namesake badge.
- Gate: historyWeeks 40; the 8-days-per-lift depth requirement is the real gate - accessory lifts 16-20 take most of a year to reach 8 exposures.
- Farm-proofing: One day per lift per session maximum - no burst path. Junk sets excluded by the load floor. Muting floor via the groups term. The exercise-identity hole is shared and accepted: a fake name needs 8 real training days, the costliest fake in the domain.
- Ring: Exercises at >= 8 logged days / 20.
- Sigil scene: *Bottomless, LEGENDARY rarity with Gosi as tonal patron: a well shaft seen from above descending through EXACTLY SEVEN gold ring courses total to one tiny brilliant point at infinite depth — SIX thin concentric courses plus ONE wide ornamented outer rim, with that rim counted as course seven — with broad near-black gaps between courses and a contained prismatic edge accent on the outermost rim.*

**Master of Arms** `master_of_arms`
- Criterion: One trailing windowDays(84) evaluation in which FOUR conditions hold SIMULTANEOUSLY: (1) BALANCE - every g in R has in-window credit >= balanceSharePercent(40)% of the P75 of {c(g)} (no_weak_link's bar over the longer window); (2) ANGLES - >= coverGroups(6) groups each served by >= 2 distinct exercises with primary effective sets on >= 2 days each; (3) WARMTH - no g in R has a touch-day gap > maxGapDays(14) anywhere in-window (touch = 2 primary effective sets/day); (4) BREADTH - >= breadthLifts(24) distinct exercises trained on >= 2 days each in-window. |R| >= minGroups(6); strayAdmissionSets(4) admission applies throughout. Config {windowDays: 84, balanceSharePercent: 40, coverGroups: 6, maxGapDays: 14, breadthLifts: 24, minGroups: 6, strayAdmissionSets: 4, historyWeeks: 60}. Compound mastery, not a bigger number: each axis alone is a silver or gold - holding all four inside one 12-week window is the legendary craft.
- Gate: historyWeeks 60 (~mo 14) - sized to the legendary #2 slot (mo 15-20); the simultaneity requirement keeps the criterion from completing early against the gate.
- Farm-proofing: Inherits every component's proofing (load floor, admission rule, group units), and simultaneity is itself the defense: 24 lifts x 2 days = 48 exercise-days that must land inside the same window that also stays balanced and warm - any burst, narrowing, or farm that serves one clause breaks another. The only fake path is the shared identity hole, and it would require sustaining fake names against clauses 1-3 at once.
- Ring: Conditions currently held / 4, each labeled (Balance, Angles, Warmth, Breadth) with its own sub-fraction.
- Sigil scene: *Master of Arms, LEGENDARY rarity with Gosi as tonal patron: EXACTLY FOUR distinct armaments - sword, hammer, bow, and staff - crossed behind one round shield bearing a small well-mouth boss, with a contained prismatic edge accent on the shield rim*

**Wellspring Eternal** `wellspring_eternal`
- Criterion: quarterBlocks(4) consecutive 13-week blocks (52 consecutive completed ISO weeks, evaluated as a rolling partition anchored to the run's first week) in which EVERY block contains >= coverageWeeksPerBlock(8) coverage weeks passing the full_arsenal atom (2 primary effective sets per required group + 30% own-median quality edge + minGroups 6) AND >= coverGroups(6) groups angle-served within the block (the many_angles condition: 2 distinct primary movements, 2 days each). Config {quarterBlocks: 4, coverageWeeksPerBlock: 8, coverGroups: 6, historyWeeks: 80}. A full year of sustained breadth judged quarter by quarter - compound (coverage AND angles per quarter), not a longer timer.
- Gate: historyWeeks 80; the dominant gate is the 52-week quality run itself, which cannot begin in earnest until the user is already gold-competent (~mo 6+).
- Farm-proofing: Nothing bursts a quarter: 8 quality coverage weeks per 13 tolerates real life (5 down weeks per quarter) but cannot be crammed. A failed quarter slides the 52-week window forward rather than zeroing banked blocks. Inherits atom-level proofing: quality edge kills token weeks, admission rule protects curiosity, load floor kills junk, group units kill renames. Absence is never required - law 5 clean; it is presence held for a year.
- Ring: Quarter-blocks completed in the current run / 4, with a sub-ring of coverage weeks banked in the active block / 8.
- Sigil scene: *Wellspring Eternal, LEGENDARY rarity with Gosi as tonal patron: a stone well overflowing into one self-returning loop of water that pours back into its own mouth, with EXACTLY FOUR small season-stones - bud, sun-disc, leaf, and snowflake - set evenly around the rim, and a contained prismatic edge accent along the water loop*

</details>

## Realm: The Arsenal Vault — four states

*A colossal cylindrical well-shaft armory: ring-galleries carved into the curved umber-bronze masonry of a vast circular vault, descending level below level toward an unseeable depth, every gallery lined with racked silhouetted armaments behind aged-brass rails touched with verdigris patina. Slender stone bridges cross the open central shaft, and the vantage looks across and slightly down into the well so the galleries recede beneath the viewer. All light is warm lantern gold (#F5A623-#FFD34D) and thin electric-cyan (#64D2FF) rune accents; crimson never appears.*

### THRESHOLD
Dormant and just unsealed: galleries dark, racks mostly empty and shrouded, one lone lantern, a single hairline of cyan rune-light on the well rim, cold grey-teal gloom.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. The realm is: The Arsenal Vault (Threshold) - a colossal cylindrical well-shaft armory just unsealed and still dormant: ring-galleries carved into curved umber-bronze masonry descend level below level into an unseeable black depth, their weapon racks standing mostly empty or shrouded in dust cloth behind aged-brass rails dulled by verdigris. One lone lantern near the lowest visible stone bridge casts the only faint warm amber glow (#F5A623 family, scarce), while a single hairline of electric-cyan (#64D2FF) rune-light traces the well rim as if the gates only just opened. Still air, hanging dust motes, no motion anywhere; the mouth of the deep shaft is barely lit and swallows the eye downward. Dominant hues are deep umber-bronze stone and cold grey-teal shadow; gold is a whisper, cyan a thread, and crimson (#FF453A) must never appear.
```

### STIRRED
Systems light, motion begins: the first two galleries kindle lantern by lantern, racks half-stocked, faint cyan orbit-motes start a slow ring around the shaft, a soft glow stirs far below.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. The realm is: The Arsenal Vault (Stirred) - the colossal cylindrical well-shaft armory waking: along the upper two ring-galleries carved into umber-bronze masonry, small lanterns kindle one by one down the aged-brass rails, their warm gold light (#F5A623-#FFD34D) catching verdigris patina and the first half-stocked racks of silhouetted armaments. Faint electric-cyan (#64D2FF) orbit-motes begin a slow drifting ring around the open central shaft, and far below a soft amber glow stirs, hinting at depth without revealing it; the lowest galleries remain dark. Dust motes drift through waking air above the slender stone bridges. Dominant hues are deep umber-bronze and grey-teal yielding to spreading warm gold in the mid-frame and lower-right; cyan stays a thin accent, and crimson (#FF453A) must never appear.
```

### SOVEREIGN
Full glory, the flagship: every gallery blazing warm gold, racks brimming with countless armaments, banners between bridges, the shaft glowing amber down into radiant haze, cyan mote-rings at several depths.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. The realm is: The Arsenal Vault (Sovereign) - the colossal cylindrical well-shaft armory in full glory: every visible ring-gallery of umber-bronze masonry blazes with warm molten-gold lantern light (#F5A623-#FFD34D), the racks behind polished aged-brass rails brimming with countless silhouetted armaments of every distinct shape, long dark banners hanging between the slender stone bridges. The great central shaft glows amber level after level until its depth dissolves into radiant golden haze, and rings of electric-cyan (#64D2FF) orbit-motes circle the shaft at several depths like slow halos. Verdigris patina glints between gold reflections; the scene is abundance made architecture. Keep the strongest radiance in the center-right and lower frame, leaving the upper-left third dark calm stone; dominant hues are rich lantern gold over deep umber-bronze with cyan accents, and crimson (#FF453A) must never appear.
```

### ASCENDED
Transfigured, physics bend: galleries repeat past reason into a luminous abyss, the lowest rings float free and tilt, armaments drift weightless in slow orbit spirals, prismatic shimmer edges the floating rings, teal-gold aurora rises from the deep.

```
Use case: stylized-concept. Asset type: full-screen chamber-domain backdrop for a mobile app, composed as a full-bleed 9:16 portrait scene for export near 1206x2622 pixels. A vast atmospheric environment with deep layered depth-of-field, distant cinematic scale, and a cosmic otherworldly mood. Painterly, premium, moody, and richly dimensional while still usable behind interface text. COMPOSITION LOCK: keep the upper-left third calm, sparse, low-contrast, and substantially darker than the focal region so overlaid white text stays legible; place the strongest light and environmental detail away from the upper-left. Full-bleed art touches every edge with no frame, border, matte, rounded rectangle, UI, characters, creatures, faces, text, letters, digits, logos, or watermark. The realm is: The Arsenal Vault (Ascended) - the well-shaft armory transfigured beyond physics: its ring-galleries of umber-bronze masonry now repeat past reason into a luminous abyss, and the lowest rings have broken free of the wall entirely, floating slowly tilted above the depths. Silhouetted armaments drift weightless out of their aged-brass racks, rising in slow spiral orbits around the open shaft among gravity-bent dust and hanging droplets. A contained prismatic shimmer edges only the floating ring fragments and drifting relics, while the impossible depth exhales a soft aurora of teal and warm gold (#F5A623-#FFD34D); electric-cyan (#64D2FF) rune-light threads every rail. The mood is serene, mythic, bottomless. Keep the upper-left third near-black calm stone; dominant hues are deep umber-bronze, aurora teal, and warm gold with prismatic accents strictly contained to edges, and crimson (#FF453A) must never appear.
```

## Scouter evolution — Rounded superellipse lens - facet 0.15 (near-round), sweep 0.00, aspect 1.00, frame 0.9, ticks 0.8, scan 0 degrees, accent = ring: one inset concentric ORBIT RING carrying Gosi's orbit-dot emitter. Cheerful mass reads through the soft, fully rounded silhouette. Every stage below is a live-vector parameter change on this single shape - zero new art, static geometry only (repeatForever banned per the CPU-trap law), and the silhouette itself never changes (Borja's keep-shape/feel constraint).

- **iron**: The orbit ring debuts: one hairline concentric ring inset from the rim carrying a SINGLE static orbit dot parked at 12 o'clock, stroked in iron ink.
- **steel**: A second, tighter orbit ring appears and the dots become TWO, offset 180 degrees across the lens; the rim ticks sharpen one weight; all ring strokes restroke in brushed steel.
- **gold**: Orbit dots become THREE, evenly spaced 120 degrees apart, each gaining a hairline halo circle (tiny well-mouths); rings and rim accents restroke in the gold family (#F5A623-#FFD34D).
- **prismatic**: Orbit dots become FOUR concentric double-dots (the well-mouth motif at full depth) and both orbit rings restroke with a static prismatic gradient; superellipse silhouette, aspect, and frame remain untouched.

> Designer's honesty note: Weakest of the 12, in order: (1) full_spectrum (gold instrument) - its rep-zone boundaries (<=6 / >=10) are structural constants, the domain's closest brush with law 1; I judge them shape-of-training constants like '2 days' or '6 groups' (both qualifying LOADS are relative to own e1RM - the heavy zone at 80% of the trailing-42-day best, the volume zone at the standard floor). Post-fix it is honestly a badge a disciplined straight-sets 8-12 lifter CANNOT earn without changing loading - re-simulated: zero of their sets pass reps <= 6, and the old token path (40%-of-best warm-up doubles) is dead against the 80% intensity floor (sim: e1RM 59.7 vs floor 112.0); that exclusivity is now the design intent, but it makes this the domain's only badge that demands a programming change rather than rewarding what breadth-minded lifters already do, and the 80/42 dials need the Plan 4 blocker-5 sim harness before shipping. A soft residual: a lifter detraining a lift for 42+ days lowers its trailing best, but sandbagging costs more strength than it saves and law 5 keeps absence un-required. (2) many_angles - ships with the documented user-owned exercise-identity hole (a duplicate custom name fakes an angle) because the provenance plumbing (isCatalogExercise/createdAt on SetSample) was ruled out with new_ground's replacement; explorer, bottomless, and perfect_form's grace carry smaller versions of the same hole. (3) full_arsenal as gold SPARK is a role stretch - a banked accumulation certifying arrival; I kept it because the coverage atom is the domain's flagship and the alternative was a rescaled many_angles, which is the exact padding disease. Similarly bottomless-as-legendary-spark is accumulation-as-arrival. (4) no_cold_corners retains a soft Nyra attendance leak even after removing the draft's weekly-attendance clause: a true 15+ day full absence still breaks every group at once. Tenure-scaling used exactly where sanctioned: well_tended (6-week span) -> no_cold_corners (20-week span) is the same continuity verb held longer across the two tenure slots; full_circle (1 coverage week, bronze instrument) -> full_arsenal (16 banked, gold spark) is a deliberate cross-band teach-the-atom-then-bank-it ladder (Nyra precedent), not in-band padding; wellspring_eternal deliberately avoids single-number scaling (coverage AND angles per quarter, 4 quarters). Rings: full_circle's resets weekly and perfect_form/no_weak_link can complete before their gates - all three adopt the cross-domain fix (criterion-bound ring + separate 'unlocks in N wk' chip). ETAs for full_circle (wk 6) and full_arsenal (mo 5) depend on calf/core coverage habits - re-simulate under Plan 4 blocker 5, and full_spectrum's mo-7 ETA now assumes the lifter actually adds a heavy block once the badge surfaces the axis. Incidental: the shipped Badge_perfect_form art brief in tools/gen_exercise_art.py mislabels it 'gold rarity with Vego as tonal patron' - regenerate with the silver/Gosi scene given here; the explorer /20 prestige divisor at ProgressionEngine.swift:325 must read config before these numbers ship.

---

# Zyn, the Hidden-Power Kid — *momentum / comeback*

## BRONZE band — pays Form **The Quiet Kid** · scouter **iron** · realm **THRESHOLD**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Momentum** `momentum` (retune) | String together 4 straight workouts that each come out ahead — more volume on your repeat lifts than the time before. | wk 3 | Best consecutive judged-green run / 4 (de-slotted bestMomentumRun) |
| 2nd pays SCOUTER | instrument | **Quiet Answer** `quiet_answer` (new) | Answer a down workout with a stronger next one, 3 separate times — each comeback at least a week apart. | wk 6 | Answered dips counted / 3 |
| 3rd pays DOMAIN | tenure | **Live Current** `live_current` (new) | Train 2+ times a week for 4 straight weeks with more improving workouts than declining ones every week. | wk 10 | Current consecutive majority-green weeks / 4; the fraction is the criterion, the 6-week gate is a separate chip |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Momentum** `momentum`
- Criterion: threshold: 4 consecutive judged qualifying sessions, GLOBAL order (routineID slot-keying REMOVED — the shipped evaluator's `guard routineID != nil` is deleted so quick-start lifters can earn Zyn's bronze), each referenced-net-positive: NetSummary.referencedExerciseCount >= minReferencedExercises: 2 AND referencedVolumeGrams > 0. Sessions with < 2 referenced lifts are neutral and are SKIPPED (neither extend nor break the run); a judged session with referencedVolumeGrams <= 0 resets the run. Config: threshold: 4, minReferencedExercises: 2, historyWeeks: 2.
- Gate: historyWeeks: 2 logged weeks (loggedWeekCount) — the smallest gate in the domain; references only exist after first exposures, so the structure itself already forbids a day-1 grant.
- Farm-proofing: Green requires beating your OWN latest reference on already-logged lifts, so the never-logged-exercise trick is dead by construction (all-new sessions are neutral, not green, and minReferencedExercises: 2 kills the one-token-lift session). Junk sets cannot make a session green (hard-set load floor, defect b fixed; net compares tonnage to reference). No one-session exploit: 4 distinct qualifying sessions. Group muting is inert — nets are exercise-keyed.
- Ring: Best consecutive judged-green run / 4 (de-slotted bestMomentumRun). Never min'd with the gate; the 2-week gate renders as a separate 'unlocks in N wk' chip.
- Sigil scene: *A single forward-swept lightning bolt cut into EXACTLY FOUR ascending chevron segments, each segment engraved slightly deeper than the last, climbing left-to-right like a stair of storms.*

**Quiet Answer** `quiet_answer`
- Criterion: occurrences: 3 answered session-dips. A PAIR = a judged session (>= minReferencedExercises: 2 referenced lifts) with referencedVolumeGrams <= 0, whose NEXT judged qualifying session (neutrals skipped) has referencedVolumeGrams > 0. Counted pairs' answer dates must be >= pairSpacingDays: 7 apart. Config: occurrences: 3, pairSpacingDays: 7, minReferencedExercises: 2, historyWeeks: 4.
- Gate: historyWeeks: 4 logged weeks — sized to the ~wk-6 slot; 3 spaced pairs need >= 3 calendar weeks structurally on top of the gate.
- Farm-proofing: The only manufacture path is deliberately sandbagging a full qualifying session (3+ load-floored effective sets that fail to beat your own references) and then training normally — each farmed pair burns a real backward session, three times, a week apart; the exploit costs more than the badge. The answer must genuinely beat references, which is just training. Neutrals can't be used as cheap dips (< 2 referenced lifts = excluded). No one-session path: 6+ sessions across >= 3 weeks.
- Ring: Answered dips counted / 3 — criterion only, gate shown as its own chip.
- Sigil scene: *Two slender engraved bolts at the center, the lower one fractured mid-shaft and the upper one whole and rising past it, with EXACTLY THREE faint echo strokes trailing the risen bolt.*

**Live Current** `live_current`
- Criterion: weeks: 4 consecutive completed ISO weeks, each containing >= minSessionsPerWeek: 2 qualifying sessions, and in each week the judged referenced-net-positive sessions STRICTLY outnumber the judged net-non-positive ones (neutral sessions excluded from both counts). Config: weeks: 4, minSessionsPerWeek: 2, minReferencedExercises: 2, historyWeeks: 6.
- Gate: historyWeeks: 6 logged weeks — with the 4-week structural span this lands the grant at wk 8-10, the bronze #3 slot; short duration is legitimate here (the band's one tenure slot).
- Farm-proofing: 8+ real sessions across 4 distinct calendar weeks — no one-session or one-week exploit. Majority-green can't be padded with neutral all-new sessions (excluded) or junk sets (load floor + must beat own references). An empty week breaks consecutiveness, so absence is penalized, never required or rewarded. Muting groups changes nothing (exercise-keyed nets).
- Ring: Current consecutive majority-green weeks / 4; the fraction is the criterion, the 6-week gate is a separate chip.
- Sigil scene: *A low horizontal current line engraved across the emblem with EXACTLY FOUR small lightning sprigs budding upward from it at even intervals, each sprig taller than the one before.*

</details>

## SILVER band — pays Form **Power Leaks** · scouter **steel** · realm **STIRRED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Bounce Back** `bounce_back` (retune) | Turn a light week around — after a week at 70% or less of your norm, come back hitting your plan and 110% of your usual volume. | mo 3 | Unarmed until a qualifying dip week exists (arc hidden); once armed, ring = the best candidate answer week's min(qualifying days / effectiveTarget, tonnage / 110%-of-median) |
| 2nd pays SCOUTER | instrument | **Chain Reaction** `chain_reaction` (retune) | Get all your routines rising at once — the latest session of each of 3+ routines beating its previous numbers. | mo 4 | Green judged slots / max(3, judged slot count) |
| 3rd pays DOMAIN | tenure | **Undercurrent** `undercurrent` (retune) | Keep 60% of your workouts improving across 12 weeks (30+ sessions), without pushing any muscle group past its weekly ceiling. | mo 6 | min(green-rate / 60%, judged sessions / 30) over the best current 12-week window |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Bounce Back** `bounce_back`
- Criterion: occurrences: 1 answered week-dip (the arrival: your first true comeback). DIP = a completed ISO week containing >= dipMinDays: 1 qualifying day (a LIGHT week, never a lost one — law 5) whose verified tonnage is <= dipPercent: 70% of the median of the trailing medianWeeks: 8 completed weeks THAT CONTAIN >= 1 qualifying session (zero-inflation fix applied). ANSWER = the immediately following completed week with qualifying days >= effectiveTarget(week) (per-week historical plan target, defect d fixed — NOT input.plannedDaysPerWeek) AND verified tonnage >= answerPercent: 110% of that same median (an answer, not a return to par). Config: dipPercent: 70, answerPercent: 110, medianWeeks: 8, dipMinDays: 1, occurrences: 1, historyWeeks: 8. Shipped rule (priorDays < planTarget, i.e. REQUIRED missing your plan) is replaced — key, name, and art carry over.
- Gate: historyWeeks: 8 — the dip is judged against your own trailing 8-qualifying-week median, which does not exist before month 2, so it cannot fire early even without the gate.
- Farm-proofing: Audit-deepened thresholds (70% dip, 110% answer) put it outside ordinary +/-20% weekly fluctuation — it fires on a real trough answered above par, not on noise. The manufacture path is a deliberate light week followed by a full-attendance above-median week: a healthy deload plus real work, costing a week and returning nothing unearned. Verified tonnage excludes provisional/quarantined junk. effectiveTarget(week) closes the drop-plan-to-1-day hole. Absence is neither required (dip week must contain a session) nor rewarded (a zero week is not a dip).
- Ring: Unarmed until a qualifying dip week exists (arc hidden); once armed, ring = the best candidate answer week's min(qualifying days / effectiveTarget, tonnage / 110%-of-median). Criterion-bound; gate is a separate chip.
- Sigil scene: *A deep engraved valley whose descending stroke shatters into ash flecks and whose ascending stroke leaves the emblem as one clean unbroken bolt, rendered with restrained brushed-steel and silver internal relief cues.*

**Chain Reaction** `chain_reaction`
- Criterion: Breadth as craft: every judged routine slot is green AT ONCE. Slot identity = workout.routineID, else the normalized (case-folded, trimmed) workout title — quick-start lifters with stable session names participate. JUDGED SET = every slot with >= minPriorSessions: 3 lifetime qualifying sessions, evaluated on its MOST RECENT qualifying session REGARDLESS of recency (audit fix: a parked red slot stays red forever — no 21-day escape window). GRANT when judged slots >= minSlots: 3 AND every judged slot's latest session is referenced-net-positive (minReferencedExercises: 2). Retirement path: a routine may rest permanently green if its final session was green — leave every road on a rise. Config: minSlots: 3, minPriorSessions: 3, minReferencedExercises: 2, historyWeeks: 14.
- Gate: historyWeeks: 14 — sized to silver slot #2 (mo 3-5); the per-slot gate (3 prior sessions before a slot is judged) is structural on top.
- Farm-proofing: The configure-and-avoid exploit is closed: recency no longer removes a red slot from the judged set, renaming creates a NEW slot needing 3 sessions while the old red slot stays judged, and deleting nothing helps because slots are keyed on logged history. Fresh-routine exploit dead (3 prior sessions per slot). Nets are exercise-keyed, so muscle-group muting is inert. No one-session path: >= 9 qualifying sessions across >= 3 slots minimum, all simultaneously green.
- Ring: Green judged slots / max(3, judged slot count) — a red retired slot visibly holds the ring down, which is the badge's actual demand. Gate as separate chip.
- Sigil scene: *EXACTLY THREE parallel forward-swept bolts striking upward in relay, each igniting from the tip of the one before it, detailed with restrained brushed-steel and silver internal relief cues.*

**Undercurrent** `undercurrent`
- Criterion: A rolling windowWeeks: 12 window in which >= netPositivePercent: 60% of judged qualifying sessions are referenced-net-positive over >= minSessions: 30 judged sessions (neutrals excluded from numerator AND denominator), AND no ISO week inside the window puts any requiredGroups muscle above its VolumeLandmarks ceiling (the exact atlasCeilingsHold(in:) check over WeeklyHardSets.byMuscleTotal, now load-floored per defect b). Config: windowWeeks: 12, minSessions: 30, netPositivePercent: 60, minReferencedExercises: 2, historyWeeks: 20. Retuned from the 8-wk/20-session draft up to the silver #3 slot.
- Gate: historyWeeks: 20, plus the structural gate of 30 judged sessions inside 12 weeks — unreachable before ~month 3 at 3-4x/week, and the gate holds it to mo 5+.
- Farm-proofing: The ceiling guard voids any window where a tracked group was pushed past its recovery ceiling, so the rate cannot be bought with added sets; requiredGroups carries the 4-week mute-stability rule, so configure-collect-revert on muscle groups is already handled. Referenced-only judging kills the never-logged-exercise trick. The 30-session floor kills one-session and one-week exploits. Absence is neutral — an empty week just supplies no sessions (and stalls the count).
- Ring: min(green-rate / 60%, judged sessions / 30) over the best current 12-week window — both terms are the criterion; gate is a separate chip.
- Sigil scene: *A wide braided river of EXACTLY SIX thin current lines all flowing one direction beneath a single calm engraved surface line, worked in restrained brushed-steel and silver internal relief cues.*

</details>

## GOLD band — pays Form **Quiet Lightning** · scouter **gold** · realm **SOVEREIGN**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Second Wind** `second_wind` (retune) | Slip 7% below your peak training Power Level, then climb all the way back past the old peak. | mo 5 | reboundProgress on the core series: climb from trough back toward the armed peak; unarmed shows no arc (nothing yet to answer) |
| 2nd pays SCOUTER | instrument | **Hidden Reserve** `hidden_reserve` (retune) | Break plateaus on 3 lifts across 2+ muscle areas — after 4 stalled sessions each, push your per-set output to a new best. | mo 7 | Lifts with a completed stall-to-break / 3, with the in-progress lift's break proximity (current best density / pre-stall best) as the fractional part |
| 3rd pays DOMAIN | tenure | **Unbowed** `unbowed` (new) | Let no slump stand for 30 weeks — answer any low week within 2 weeks, and finish the stretch as strong as you started it. | mo 10 | Current compliant span weeks / 30 (span restarts when a dip goes unanswered) |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Second Wind** `second_wind`
- Criterion: Rebound machinery uses CORE PL: `4×SS×(1+0.15V)×ramp`, with the consistency bonus removed. At some evaluation the core series falls to <= (100 - dropPercent: 7)% of its running all-time core peak, and a later evaluation strictly exceeds that frozen peak. Config: dropPercent: 7, basis: "core", historyWeeks: 16. The drawdown measures strength plus recent productive work, not streak bookkeeping.
- Gate: historyWeeks: 16 logged weeks checked at the grant moment (meetsHistoryGate), so the reclaim happens on a real career, not a week-3 wobble.
- Farm-proofing: The payoff cannot be faked: the grant requires core PL to strictly exceed its own prior all-time peak. Strength uses 90-day verified bucket bests; the 28-day recent-work lane is strength-relative, filtered, and capped at 15% of core. Buckets are fixed, so group muting is inert. Absence can produce a drawdown but is never required; a deliberate lighter block can arm it without making streak loss the cheapest route.
- Ring: reboundProgress on the core series: climb from trough back toward the armed peak; unarmed shows no arc (nothing yet to answer). Criterion-bound, gate as separate chip.
- Sigil scene: *A bolt of plain molten gold plunging below a single engraved horizon groove and returning above it twice as tall, its crest breaking into EXACTLY FIVE radiant sparks.*

**Hidden Reserve** `hidden_reserve`
- Criterion: lifts: 3 distinct exercises spanning >= buckets: 2 strength buckets, each showing a STALL then a BREAK on per-set DENSITY (audit fix — no raw session tonnage). Per exercise per qualifying session: density = tonnage(sum weightGrams x reps over its effective sets) / effectiveSetCount. Best density to date ratchets per exercise. STALL = stallSessions: 4 consecutive sessions of that exercise, each with effectiveSetCount within +/- setCountTolerance: 1 of the session holding the pre-stall best density, none exceeding that best. BREAK = a later session with density > the PRE-stall best AND setCount within +/- 1 of the best-density session's. Config: lifts: 3, buckets: 2, stallSessions: 4, setCountTolerance: 1, historyWeeks: 26. No e1RM, no prEvents — law 3 holds; the only Zyn badge that looks BELOW the session.
- Gate: historyWeeks: 26, plus structural depth: 5+ comparable-set-count sessions per lift across 3 lifts (~3-4 months of real per-lift history on its own).
- Farm-proofing: The audit's manufacture path is closed: density does not ratchet on set count, so one deliberate 6-set session no longer sets an unreachable session-tonnage bar — and the +/-1 set-count parity on stall AND break means a 1-set density spike neither ratchets the judged regime nor breaks it. Sandbagging 4 sessions cannot lower the bar (the break must beat the PRE-stall best). maxSetsPerExercisePerWorkout: 6 bounds everything; first exposures cannot start a stall (no prior best). ~15+ real sessions minimum, no one-session path, exercise-keyed so muting is inert.
- Ring: Lifts with a completed stall-to-break / 3, with the in-progress lift's break proximity (current best density / pre-stall best) as the fractional part. Gate as separate chip.
- Sigil scene: *A cracked stone core split open at center to reveal a dense coiled charge of plain molten gold, EXACTLY FOUR hairline fissures glowing outward from the seam.*

**Unbowed** `unbowed`
- Criterion: REPLACES escape_velocity (fatal x2: CM-driven plateau was impossible pre-week-20 and the 1-day-week hole paid detraining). A span of windowWeeks: 30 consecutive completed ISO weeks in which NO dip goes unanswered: any week (including empty weeks) whose verified tonnage is <= dipPercent: 80% of the trailing medianWeeks: 8 qualifying-week median must be followed within answerWeeks: 2 by a week with verified tonnage >= that median; AND the span's final 4-week verified tonnage total >= its first 4-week total (the season ends no lower than it began). A span with zero dips passes clause one vacuously — the badge never REQUIRES an adverse event. Config: windowWeeks: 30, dipPercent: 80, answerWeeks: 2, medianWeeks: 8, historyWeeks: 38.
- Gate: historyWeeks: 38 — with the 30-week structural span the earliest grant is ~wk 38-40 (mo 9-10), inside gold slot #3 (mo 9-14).
- Farm-proofing: Absence cannot help: an empty week IS a dip (tonnage 0 <= 80%) that must be answered at full median within 2 weeks, and three consecutive empty weeks break the span — absence is penalized, never required (law 5 both ways). Junk cannot answer a dip: tonnage is verifiedTonnageGrams. The end>=start clause cannot be gamed by sandbagging the opening month without risking dips against your own median. No one-week exploit across a 30-week shape; muting is inert (tonnage is not group-scoped).
- Ring: Current compliant span weeks / 30 (span restarts when a dip goes unanswered). Criterion-bound; the 38-week gate renders as its own chip — for a flawless lifter the arc can fill ~8 weeks before the gate opens, shown as earned-and-pending per the law-8 fix.
- Sigil scene: *A long unbroken ridgeline engraved in plain molten gold that dips EXACTLY THREE times and rises higher after each dip, ending in a single ascending point.*

</details>

## LEGENDARY band — pays Form **Unleashed** · scouter **prismatic** · realm **ASCENDED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Phoenix** `phoenix` (retune) | Rise from a true setback — after your training Power Level falls 12% from its peak, climb all the way past the old high. | mo 12 | reboundProgress on the core series at 12%: climb from trough toward the armed all-time peak; unarmed = no arc |
| 2nd pays SCOUTER | instrument | **Still Thunder** `still_thunder` (new) | Pull off 3 clean comebacks — reclaim each 5%+ Power Level dip with 70%+ improving workouts and no overworked muscle groups. | mo 17 | Clean reclaims completed / 3, with the current reclaim's rebound fraction as partial credit toward the next third |
| 3rd pays DOMAIN | tenure | **Greencrown** `greencrown` (new) | Cap a year where no dip goes unanswered, Power Level hits new highs in 3+ different months, and 55%+ of workouts improve. | mo 23 | Current compliant span weeks / 52, with per-axis sub-ticks (dips answered, new-high months banked / 3, green-rate vs 55%) so a broken clause is legible |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Phoenix** `phoenix`
- Criterion: The great fall and the greater return, on the same CORE-PL basis as Second Wind: core series falls to <= 88% of its running all-time core peak (dropPercent: 12), and a later evaluation strictly exceeds the armed peak. Config: dropPercent: 12, basis: "core", historyWeeks: 44 (retuned from the v4.2-locked 32 to the v5 legendary #1 slot, ~mo 12). With CM factored out the 7/12 separation is finally mechanical: sqrt-damped volume math means a ~1-week disruption arms 7% but only a 2-week+ break, an extended illness, or a genuine multi-week regression arms 12% — different EVENTS, not the same event behind a longer timer.
- Gate: historyWeeks: 44 logged weeks at grant — a 10-month career minimum before the domain's mythic fall-and-return can be stamped.
- Farm-proofing: Identical spine to Second Wind: the grant demands a NEW all-time core peak, which no session, junk set, or configuration can fabricate (fixed defects a+b, fixed buckets, sqrt-damped volume). Deliberately engineering a 12% core drawdown costs weeks of lost training and the reclaim still requires out-climbing your entire career. Absence is a permitted antecedent, never required — a long deload or life event qualifies, and answering it is the whole point of the domain.
- Ring: reboundProgress on the core series at 12%: climb from trough toward the armed all-time peak; unarmed = no arc. Gate as separate chip.
- Sigil scene: *A great bolt-winged ember rising vertically from a bed of engraved ash, its wings swept forward like twin parallelograms trailing speed lines, finished with a contained prismatic edge accent.*

**Still Thunder** `still_thunder`
- Criterion: Compound mastery of the reclaim — three comebacks executed CLEANLY. occurrences: 3 distinct core-PL drawdowns of >= dropPercent: 5 (a new arm only after the prior reclaim completes), each fully reclaimed (strictly exceeding its armed peak), where every reclaim run (trough date to reclaim date) satisfies BOTH: >= netPositivePercent: 70% of its judged qualifying sessions referenced-net-positive, AND no ISO week in the run puts any requiredGroups muscle above its VolumeLandmarks ceiling (atlasCeilingsHold). Config: occurrences: 3, dropPercent: 5, netPositivePercent: 70, basis: "core", minReferencedExercises: 2, historyWeeks: 64. Three axes held simultaneously, three times: drawdown-reclaim x session quality x recovery-ceiling discipline — not a longer timer.
- Gate: historyWeeks: 64 (~mo 15), plus the structural cost of three sequential drawdown-reclaim cycles at ~6-10 weeks each.
- Farm-proofing: Each reclaim demands a new all-time core peak — three times — so the 'manufacture a dip' path costs three real regressions and returns three real career highs. The 70% green-rate clause forbids junk-rebound grinding (sessions must beat their own references), and the ceiling guard voids any reclaim bought with volume past a group's recovery ceiling — the two classic dirty-rebound paths are both closed. Verified/load-floored data throughout; no PR gate; muting inert (fixed buckets + mute-stability rule).
- Ring: Clean reclaims completed / 3, with the current reclaim's rebound fraction as partial credit toward the next third — a reclaim that breaks a quality clause visibly drops its partial credit. Gate as separate chip.
- Sigil scene: *A perfectly balanced storm cell held inside a still engraved sphere, EXACTLY SEVEN quiet lightning filaments arcing inward without ever touching the walls, finished with a contained prismatic edge accent.*

**Greencrown** `greencrown`
- Criterion: The Ashreturn's regrowth completed: spanWeeks: 52 consecutive completed ISO weeks holding THREE axes at once. (a) No unanswered dip: any week (empty weeks included) with verified tonnage <= dipPercent: 80% of the trailing medianWeeks: 8 qualifying-week median is answered within answerWeeks: 2 by a week >= that median (vacuously satisfied if no dips — never requires adversity). (b) Growth continued: core PL sets a new ALL-TIME high in >= newHighMonths: 3 distinct calendar months inside the span. (c) Quality held: >= netPositivePercent: 55% of the span's judged qualifying sessions are referenced-net-positive. Config: spanWeeks: 52, dipPercent: 80, answerWeeks: 2, medianWeeks: 8, newHighMonths: 3, netPositivePercent: 55, basis: "core", minReferencedExercises: 2, historyWeeks: 78. A year in which nothing stayed down AND the forest kept growing — compound, not a longer Unbowed.
- Gate: historyWeeks: 78 (~mo 18) — with the 52-week structural span and the realism that a first fully-clean year is almost always year two, the grant lands mo 20-26.
- Farm-proofing: Clause (b) demands three separate months of genuine all-time core-PL highs across a year — unbuyable with junk (load floor, sqrt-damped volume, fixed buckets, no first-exposure spike). Clause (a) makes extended absence span-breaking (3 consecutive empty weeks = an unanswerable dip) while requiring nothing adverse. Clause (c) forbids a year of attendance-without-direction. No single week, month, or configuration touches all three axes; muting is inert everywhere it could matter.
- Ring: Current compliant span weeks / 52, with per-axis sub-ticks (dips answered, new-high months banked / 3, green-rate vs 55%) so a broken clause is legible. Criterion-bound; gate as separate chip.
- Sigil scene: *A charred tree crown regrown into a full living canopy whose EXACTLY NINE leaves are tiny forward-swept lightning bolts, new growth threading through the old ash-line engraving, finished with a contained prismatic edge accent.*

</details>

## Realm: The Ashreturn — four states

*A burned pine valley seen from the valley floor: charred black trunks rise like dark columns toward a high ridge on the right, the ground a quilt of pale grey ash and fallen carbonized timber. A narrow switchback path climbs through the trunks toward the ridgeline, and low mist pools between the stumps. The sky above the upper-left third stays deep, calm, and dark in every state — the quiet eye the whole realm keeps.*

### THRESHOLD
Dormant char and ash; three faint ember seams barely breathing under the ash; one tiny unlit green shoot at the path's first bend; thick still mist; starless slate sky.

```
Full-bleed 9:16 painterly fantasy backdrop, 1206x2622, atmospheric matte-painting style. NO characters, NO faces, NO creatures, NO text or lettering of any kind. COMPOSITION LOCK: the upper-left third of the frame stays calm, dark, and low-detail for overlaid interface text. Scene: a burned pine valley at its threshold, seen from the valley floor — charred black trunks rising as bare columns toward a high ridge on the right, the ground a quilt of pale grey ash and fallen carbonized timber, a narrow switchback path climbing through the trunks toward the ridgeline. Thick low mist pools between the stumps; everything is utterly still, gates just opened, nothing yet awake. Under the ash, EXACTLY THREE faint ember seams breathe a dim muted amber glow, nearly out; beside the path's first bend stands ONE single tiny green shoot, unlit. Palette: charcoal black, ash grey, cold slate-blue shadow, the faintest muted amber — absolutely NO red or crimson tones anywhere. Soft diffuse dusk light, no visible sun, hushed and dormant.
```

### STIRRED
Ember seams brighten to amber along fallen logs; first fern colonies and moss edge the path; thin pale-teal static filaments flicker between two trunks; mist begins to lift.

```
Full-bleed 9:16 painterly fantasy backdrop, 1206x2622, atmospheric matte-painting style. NO characters, NO faces, NO creatures, NO text or lettering of any kind. COMPOSITION LOCK: the upper-left third of the frame stays calm, dark, and low-detail for overlaid interface text. Scene: a burned pine valley beginning to stir, seen from the valley floor — charred trunks rising toward a high ridge on the right, a narrow switchback path climbing through them. The ember seams along the fallen logs have brightened into warm amber veins, faint heat shimmer rising off them; colonies of young ferns and spring-green shoots now edge the lower path, moss creeping over the nearest stumps. Between two mid-frame trunks, thin filaments of pale teal static electricity flicker quietly — the first quiet lightning of the wood waking. The low mist is beginning to lift and drift. Palette: charcoal black, ash grey, warm amber ember-light, fresh spring green, pale teal electric accents — absolutely NO red or crimson tones anywhere. Diffuse early light, motion just beginning.
```

### SOVEREIGN
Flagship: young green canopy floods the mid-slope; golden light breaks across the ridge; ember seams become gold-amber veins up the standing trunks; quiet teal-white lightning arcs gently through the new canopy.

```
Full-bleed 9:16 painterly fantasy backdrop, 1206x2622, atmospheric matte-painting style. NO characters, NO faces, NO creatures, NO text or lettering of any kind. COMPOSITION LOCK: the upper-left third of the frame stays calm, dark, and low-detail for overlaid interface text. Scene: the burned valley in full regrowth glory, seen from the valley floor — a surging young green canopy now fills the mid-slope between the old charred trunks, and rich golden light strictly in the #F5A623 to #FFD34D family breaks across the high ridge on the right, pouring down the switchback path whose edges are fully green. The old ember seams have become luminous gold-amber veins running up the standing black trunks like living circuitry, and quiet teal-white lightning arcs gently and slowly through the new canopy, soft and controlled, never violent. Remaining mist glows as thin golden haze low on the right. Palette: charcoal black, deep forest green, spring green, molten gold #F5A623-#FFD34D, pale teal-white lightning — absolutely NO red or crimson tones anywhere. Triumphant but calm; the upper-left sky stays deep and dark.
```

### ASCENDED
Transfigured: colossal regrown trees with bioluminescent green-gold canopies; ash streams fall UPWARD and ignite into drifting emberlight; a vast silent storm disc rotates above the ridge, laced with contained prismatic lightning; leaves and light motes hang suspended.

```
Full-bleed 9:16 painterly fantasy backdrop, 1206x2622, atmospheric matte-painting style. NO characters, NO faces, NO creatures, NO text or lettering of any kind. COMPOSITION LOCK: the upper-left third of the frame stays calm, dark, and low-detail for overlaid interface text. Scene: the valley transfigured — the forest fully regrown into colossal ancient trees whose canopies glow with bioluminescent green-gold light (gold strictly in the #F5A623 to #FFD34D family), the old charred trunks now pillars wrapped in luminous growth. Physics bend: streams of pale ash fall slowly UPWARD from the forest floor and ignite mid-air into drifting motes of amber emberlight; loose leaves hang suspended, weightless. Above the ridge on the right, a vast silent storm disc rotates slowly, laced with quiet, contained prismatic lightning refracting soft spectral color at its edges only. The switchback path glows faintly, remade in living green. Palette: deep charcoal, ash silver, bioluminescent green, molten gold #F5A623-#FFD34D, pale teal and contained prismatic accents — absolutely NO red or crimson tones anywhere. Mythic, weightless, serene; the upper-left sky remains the calm dark eye of the storm.
```

## Scouter evolution — Forward-swept parallelogram lens, raked hard toward the leading edge, with EXACTLY THREE speed-line grooves cut into the trailing housing — the silhouette of motion held still. All stage changes below are parametric (skew angle, groove length, stroke duplication, opacity, glow) — zero new art.

- **iron**: Matte cast-iron housing; a single hairline lightning score etched along the bottom edge of the lens, unlit — the hidden power present but dormant.
- **steel**: Brushed-steel housing; the three trailing speed-line grooves gain a kinetic taper (each groove parametrically longer than the one above), and the lightning score picks up a faint pale-teal underglow that pulses ONCE on boot, then goes quiet.
- **gold**: Molten-gold accents in the #F5A623-#FFD34D family; the forward rake steepens by 4 degrees (parametric skew on the parallelogram), and the lightning score forks once at its tip, both branches inlaid gold — momentum made permanent in the metal.
- **prismatic**: Contained prismatic edge; the speed-line grooves emit a trailing afterimage — a low-opacity offset duplicate of the lens outline — and the forked lightning score runs a slow quiet-lightning shimmer along the prismatic rim, never flashing, always moving.

> Designer's honesty note: Weakest of the twelve, in order: (1) chain_reaction — the routine/title slot identity is the domain's one residual conditionality; a chaotic quick-start logger with no stable session names cannot form 3 slots, and under pay-by-count that can stall silver at 2/3 and block realm state II (STIRRED). The title fallback narrows the hole the audit flagged but does not close it; if the fix pass wants zero conditionality here, swap the slot identity to strength buckets at the cost of the 'your whole split' story. (2) bounce_back at occurrences: 1 — its ETA is a timing lottery on the first natural <=70% week; near-universal by month 3 (deloads, travel, life) but not guaranteed, so the silver SPARK can slip its window for unusually steady lifters. I chose the audit's deepened thresholds over guaranteed timing deliberately: the 85% version was 'essentially automatic' noise. (3) phoenix — it is Second Wind's machinery at 12%, and I will not pretend the spark line isn't one verb at four scales (run, answered week, reclaimed drawdown, great fall); the defense is that on the CM-free core basis the events are now mechanically different in kind (~1-week disruption arms 7%; only a 2-week+ break or true regression arms 12%), which the shipped CM-detonating version could not claim. (4) unbowed — a never-dipping lifter passes clause one vacuously, so for flawless users the ring can fill ~8 weeks before the 38-week gate; per law 8 it renders as earned-and-pending, but it is the closest thing here to a timer tail. Tenure-scaling was used exactly where the band contract sanctions it and nowhere else: the four tenure slots escalate 4 wk (live_current) -> 12 wk (undercurrent) -> 30 wk (unbowed) -> 52 wk (greencrown); the legendary tenure is deliberately compound (answered dips x 3 new-high months x 55% green rate), not a longer Unbowed, and still_thunder is quality-constrained multiplicity, not a bigger phoenix. Engineering assumptions the build list must carry: all criteria assume fixed defects (a)-(d), especially the per-exercise referenced-net fields on NetSummary (referencedExerciseCount, referencedVolumeGrams — the isNew flag alone is insufficient, per the farm audit); the core-PL basis (second_wind, phoenix, still_thunder, greencrown clause b) needs a CM-free series exposed to the rebound machinery — small new plumbing, not currently in ProgressionEngine; every one of these 12 keys needs a progress(for:) case (the default-nil hole is a standing law-8 violation); and the two dormant gap-keyed evaluators returnToForm and reforged (ProgressionEngine.swift ~2265/~2288) must STAY unwired — they are the easy-looking law-5 trap this domain must never ship.

---

# Orin, the Compass — *phase discipline*

## BRONZE band — pays Form **The Wanderer** · scouter **iron** · realm **THRESHOLD**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Baseline** `baseline` (retune) | Declare your training phase (bulk, cut, or maintain), then log 3 workouts under it without switching. | wk 2 | Qualifying sessions logged under the declared banner / 3 |
| 2nd pays SCOUTER | instrument | **First Bearing** `first_bearing` (new) | Steer your weekly volume the way your declared phase points — up, down, or steady — for 2 weeks within any 4-week span. | wk 6 | On-direction weeks in the trailing 4-week window / 2 |
| 3rd pays DOMAIN | tenure | **First Watch** `first_watch` (new) | Hold one declared phase for 6 straight weeks, training 2+ days each week — one quiet week won't break it. | wk 9-10 | Current chapter run / 6 weeks; the 8-week gate renders as a separate 'unlocks in N wk' chip, never min()'d into the arc (law 8) |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Baseline** `baseline`
- Criterion: An affirmative phase declaration exists (settings.phaseDeclaredAt stamped only on a user action — the onboarding picker counts; the defaulted non-optional 'maintaining' NEVER opens a chapter), then `priorSessions: 3` qualifying workouts (>=8 effective sets with the load floor, >=25 active min) logged under that same banner with no banner change between them. Grant fires on the 3rd; the snapshot freezes the chapter's opening references the whole ladder reads: opening ssLb, per-group weekly hard-set dose, per-group median top-set e1RM. phaseRaw: String? is stamped on WorkoutSample at session START so chapters cannot be backfilled by editing history.
- Gate: None beyond the 3-qualifying-session floor itself — a first-declaration feat; the floor is the slot-sized gate (law 2 satisfied by construction).
- Farm-proofing: Toggling the phase setting alone earns nothing (3 qualifying sessions required under the banner); session-start stamping kills retroactive backfill; the qualifying floor (8 load-floored effective sets + 25 active min) blocks junk sessions.
- Ring: Qualifying sessions logged under the declared banner / 3 — pure criterion, nothing folded in.
- Sigil scene: *A single plumb-straight compass needle standing upright over an engraved horizon line, EXACTLY THREE small tick marks rising along its shaft.*

**First Bearing** `first_bearing`
- Criterion: Single dial, right direction — the teaching atom trim_the_sails deepens per-group at silver (the Gosi/Nyra teach-the-atom precedent). Statistic: whole-body weekly hard-set total (WeeklyHardSets total, load-floored). Reference = max(the chapter's opening whole-body dose frozen by baseline's snapshot, the median of the same statistic over up to `refWeeks: 4` logged weeks ending at chapter open when any exist), FROZEN at chapter open. A logged week (>= `minDaysPerWeek: 2` qualifying days) is on-direction when the total moves the declared banner's way versus that reference: bulking -> total >= `bulkFloorPercent: 100`; cutting -> total <= `cutCeilingPercent: 100` AND >= `cutFloorPercent: 70` (still training, just capped); maintaining -> total within +/- `maintainBandPercent: 20`. Grant on `directionWeeks: 2` on-direction weeks inside any `windowWeeks: 4` span of consecutive logged weeks in one chapter. Nothing is consecutive-run based: a deload week is merely not counted, never a reset — no deloadPause clause is needed, and it cannot break on the <=60% week Luma's deload_discipline rewards.
- Gate: `historyWeeks: 5` lifetime logged weeks.
- Farm-proofing: The reference is frozen at chapter open and backstopped by the pre-declaration trailing median via max(), so sandbagging the opening cannot deflate the bulk bar; the 2-qualifying-day week floor means an unlogged or empty week never counts as a 'cutting' week (law 5) and the cut floor blocks the junk-week path; load-floored hard sets keep junk sets out of the dial; two distinct weeks defeat any one-session exploit; a banner change re-freezes the reference and restarts the window, so configure-collect-revert is strictly negative.
- Ring: On-direction weeks in the trailing 4-week window / 2.
- Sigil scene: *An engraved hand-bearing compass sighting down one straight course line toward a small horizon star, EXACTLY TWO waypoint notches marked along the line.*

**First Watch** `first_watch`
- Criterion: One unbroken chapter run of `chapterWeeks: 6` consecutive logged weeks under a single affirmatively declared banner, each week with >= `minDaysPerWeek: 2` qualifying days (streakMinDaysPerWeek, deliberately NOT planTarget so Nyra keeps plan-attendance and Orin keeps banner-continuity), no banner change inside any week; up to `maxGapWeeks: 1` unlogged week is neutral pass-through, never credited; a banner change resets the run to 0.
- Gate: `historyWeeks: 8` lifetime logged weeks.
- Farm-proofing: Six distinct weeks x 2 qualifying days — no single-session path; switching the banner destroys the run rather than banking it, so configure-collect-revert is strictly negative; junk sets buy nothing (only load-floored qualifying days count); the gap week is tolerated, never required.
- Ring: Current chapter run / 6 weeks; the 8-week gate renders as a separate 'unlocks in N wk' chip, never min()'d into the arc (law 8).
- Sigil scene: *A watch-lantern hung from a curved meridian arc, EXACTLY SIX evenly spaced watch-notches engraved along the arc beneath it.*

</details>

## SILVER band — pays Form **The Needle Stops** · scouter **steel** · realm **STIRRED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Trim the Sails** `trim_the_sails` (retune) | Match your training dose to your declared phase — most muscle groups and total volume on prescription — for 4 weeks of any 6. | wk 11-12 (mo ~3) | On-prescription weeks in the trailing 6-week window / 4 |
| 2nd pays SCOUTER | instrument | **Steady Hand** `steady_hand` (retune) | Keep your working weights from slipping for 8 straight weeks, with nearly every muscle group holding its line for your phase. | mo 4 | Consecutive holding weeks / 8 |
| 3rd pays DOMAIN | tenure | **Set the Course** `set_the_course` (retune) | Stay the course on one declared phase for 14 straight weeks, training 2+ days per week — one quiet week allowed. | mo 5-6 | Current chapter run / 14 weeks; gate shown as a separate chip |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Trim the Sails** `trim_the_sails`
- Criterion: Dose matched to the declared course, against your own frozen bar. Reference = per-group median weekly hard sets (WeeklyHardSets.byMuscleTotal, load-floored) over `medianWeeks: 8` logged weeks ending at the chapter's first evaluable week, FROZEN there. A week is on-prescription when, for >= `groupPercent: 70` of requiredGroups(in: week) AND the whole-body total: bulking -> group >= 100% of reference and total >= `totalBulkPercent: 105`; maintaining -> group within `maintainFloorPercent: 85`-`maintainCeilingPercent: 125` and total within +/-15%; cutting -> group >= `cutFloorPercent: 80` and total <= `cutTotalCapPercent: 100` (protect the stimulus, cap the total). Grant on `weeksNeeded: 4` on-prescription weeks inside any `windowWeeks: 6` span of one chapter. Zero universal constants — no VolumeLandmarks number appears.
- Gate: `historyWeeks: 9` lifetime logged weeks (staggered against its bandmates' 14 and 20; the frozen reference itself needs 8 logged weeks to exist).
- Farm-proofing: Frozen own-median reference: spike weeks cannot help and the bar cannot be drifted down after the freeze; requiredGroups' 28-day untrack grace plus its primary-work-in-window clause defeats mute-and-revert; the fixed engine's hard-set load floor kills the junk-set path outright; 4-of-6 weeks defeats any one-session exploit.
- Ring: On-prescription weeks in the trailing 6-week window / 4.
- Sigil scene: *A taut triangular sail bisected by a vertical meridian line, its trailing edge trimmed to EXACTLY FOUR guide-notches, rendered with restrained brushed-steel and silver internal relief cues.*

**Steady Hand** `steady_hand`
- Criterion: The working weights held the line — a different stream from set counts and Strength Score. Per required group per week: max e1RMGrams per exercise (analysis.effectiveSets, verified sets only), then the MEDIAN across the group's exercises = the group's working line. Reference per group = max(the same statistic over the chapter's first 2 logged weeks, the same statistic over the `referenceWeeks: 8` logged weeks ending at chapter open — mirroring trim_the_sails' frozen pre-chapter median), FROZEN at chapter open; a missing term (brand-new lifter with no pre-chapter history) simply drops out of the max. Grant when `holdWeeks: 8` CONSECUTIVE logged weeks each satisfy: all-but-`allowedGroupMisses: 1` of requiredGroups hold >= banner tolerance x their frozen line — `bulkHoldPercent: 100`, `maintainHoldPercent: 97`, `cutHoldPercent: 94`. Median-of-top-sets, not a max: no PR event anywhere (law 3), no bodyweight term (law 4).
- Gate: `historyWeeks: 14` lifetime logged weeks, plus the 2-week in-chapter reference window.
- Farm-proofing: Cannot be one-sessioned (8 consecutive weeks). The configure-collect sandbag is closed: opening a chapter during a deload no longer deflates the bar, because the trailing pre-declaration 8-week line backstops the reference via max() — declare at the start of a deload and you freeze the pre-deload line, not the deload; any banner change re-freezes against the same trailing history, so re-declaring buys nothing. Junk light sets cannot raise a median of TOP sets. Muted groups fall under requiredGroups' grace. Known soft spot kept deliberately: bodyweight-equipment e1RM is frozen (e1rm.repCap constant load) so calisthenics-dominant groups auto-pass — the trade that prevents another unearnable bottomless.
- Ring: Consecutive holding weeks / 8.
- Sigil scene: *A bodiless level compass needle floating perfectly parallel to one straight horizon rule above a low engraved plinth, with EXACTLY EIGHT calm separate ripple lines beneath — FOUR on the left and FOUR on the right — rendered in restrained brushed-steel and silver internal relief; NO hand, fingers, palm, glove, gauntlet, arm, figure, body, or face.*

**Set the Course** `set_the_course`
- Criterion: One unbroken chapter of `chapterWeeks: 14` consecutive logged weeks under a single affirmatively declared banner, each week >= `minDaysPerWeek: 2` qualifying days, no banner change inside any week; `maxGapWeeks: 1` unlogged week is neutral and uncounted; any banner change resets to 0. (Retuned 6 -> 14 weeks to land in silver slot 3; the 6-week rung moved down to bronze tenure as first_watch.)
- Gate: `historyWeeks: 20` lifetime logged weeks.
- Farm-proofing: Fourteen distinct weeks each needing 2 load-floored qualifying days; banner change destroys the run (no configure-collect-revert); reads streakMinDaysPerWeek rather than planTarget so the fixed planTarget defect and Nyra's attendance ladder stay out of scope; absence tolerated once, never required.
- Ring: Current chapter run / 14 weeks; gate shown as a separate chip.
- Sigil scene: *A ship's wheel fused into a compass rose, its rim lashed to a fixed meridian arc by EXACTLY SEVEN engraved lashings, with restrained brushed-steel and silver internal relief cues.*

</details>

## GOLD band — pays Form **The Compass Rose** · scouter **gold** · realm **SOVEREIGN**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Cross-Bearing** `cross_bearing` (new) | Hold both dials at once for 6 straight weeks — dose matched to your phase AND working weights holding their line. | mo 4-5 | Consecutive dual-compliant weeks / 6 |
| 2nd pays SCOUTER | instrument | **True North** `true_north` (retune) | Keep recent strength within 8-12% (by phase) of its peak across a 14+ week phase — a bulk must also end above where it began. | mo 7-8 | Consecutive breach-free week closes / 14 |
| 3rd pays DOMAIN | tenure | **Held Course** `held_course` (retune) | Hold one phase 24 weeks with 16+ weeks fully on-prescription for every muscle group — never 2 off weeks in a row. | mo 10-12 | min(chapter run / 24, keel weeks / 16) |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Cross-Bearing** `cross_bearing`
- Criterion: A navigator confirms position by two bearings. Within one chapter, `holdWeeks: 6` consecutive logged weeks in which BOTH silver instruments hold simultaneously: the week is on-prescription by the trim_the_sails rule (>= `groupPercent: 70` of requiredGroups + the whole-body banner band, same frozen reference) AND holds working lines by the steady_hand rule (all-but-1 requiredGroups >= banner tolerance x steady_hand's frozen reference line, the max of opening-2-week and trailing pre-declaration lines). Arrival at gold = you can hold two dials at once; a new composition, not a bigger number on either silver.
- Gate: `historyWeeks: 16` lifetime logged weeks.
- Farm-proofing: Inherits both frozen references — including steady_hand's max() backstop, so the deload-open sandbag is closed here too — and the two instruments close each other's exploits: padding dose with extra light work cannot lift a median of top sets, and cherry-picking heavy singles to hold lines fails the dose band; 6 consecutive dual weeks make one clean week worthless; a banner change re-freezes everything and restarts.
- Ring: Consecutive dual-compliant weeks / 6.
- Sigil scene: *EXACTLY TWO molten-gold sight-lines crossing at a single raised pivot star above a quartered compass rose.*

**True North** `true_north`
- Criterion: The ceiling never sagged below your banner's promise, measured on an instrument that actually moves. Badge-local statistic ssLb42 = best e1RM per FIXED strength bucket over the trailing `badgeStrengthWindowDays: 42` days (not the 90-day PL window, whose bests are near-monotone across a chapter). Inside one chapter of >= `chapterWeeks: 14` logged weeks, at every week close ssLb42 >= (100 - drawdown%) x the chapter's running PEAK ssLb42, with `drawdownBulkPercent: 8`, `drawdownMaintainPercent: 10`, `drawdownCutPercent: 12` (widened from 3/4/6 so ordinary exercise rotation and Gosi's new_ground adoption never score as a sag). Bulking only additionally requires closing ssLb42 >= opening ssLb42 (that banner's own promise); maintaining and cutting are judged on drawdown alone — maintaining is a first-class route.
- Gate: `historyWeeks: 26` lifetime logged weeks.
- Farm-proofing: The 42-day window decays when heavy work stops, so there is something real to defend (fixes the attendance-grant finding); SS reads verified sets across six fixed, non-configurable buckets — no muting path; the fixed engine's first-exposure verification defect closes the one-session SS spike; no PR event required (law 3), no bodyweight term (law 4); banner change closes the chapter and restarts the 14.
- Ring: Consecutive breach-free week closes / 14.
- Sigil scene: *A molten-gold compass needle locked hard on a small raised north star while EXACTLY FOUR engraved storm-swirl lines break around it.*

**Held Course** `held_course`
- Criterion: The two fatals merged into one honest tenure gold, exactly per the farm audit's fix: one unbroken chapter of `chapterWeeks: 24` consecutive logged weeks under a single affirmatively declared banner (>= `minDaysPerWeek: 2` qualifying days each, `maxGapWeeks: 2` total non-consecutive neutral weeks), OF WHICH >= `keelWeeks: 16` are on-prescription by the trim_the_sails rule evaluated at `groupPercent: 100` (EVERY requiredGroup, the old even_keel breadth clause) with never `maxConsecutiveMisses: 2` off-prescription weeks in a row. Duration alone no longer grants — 'don't touch the phase button' is worthless without the keel.
- Gate: `historyWeeks: 36` lifetime logged weeks.
- Farm-proofing: Absorbs trim's full stack (frozen own-median reference, requiredGroups 28-day grace, load-floored sets); a dropped group burns one of the 8 allowed misses and two consecutive kill the run; 24 distinct weeks defeat any exploit window; banner change destroys everything; earnable while permanently maintaining.
- Ring: min(chapter run / 24, keel weeks / 16) — both terms ARE the criterion; the history gate stays a separate chip (law 8).
- Sigil scene: *An unbroken molten-gold wake line running dead straight across EXACTLY FIVE curved engraved meridian arcs toward a distant fixed star.*

</details>

## LEGENDARY band — pays Form **True North** · scouter **prismatic** · realm **ASCENDED**
| # | Role | Badge | How you earn it | ETA | Ring shows |
|---|---|---|---|---|---|
| 1st pays FORM | spark | **Master of Seasons** `master_of_seasons` (retune) | Spend 52 weeks inside committed phases (each 12+ weeks long), with 40 of those weeks matching your phase's training dose. | mo 12-14 | min(qualifying chaptered weeks / 52, kept weeks / 40) |
| 2nd pays SCOUTER | instrument | **Polaris** `polaris` (new) | Hold all three lines for 10 straight weeks in one phase — right dose, working weights held, and strength never sagging. | mo 16-18 | Consecutive triple-compliant weeks / 10 |
| 3rd pays DOMAIN | tenure | **The Great Circle** `great_circle` (new) | Log 96 weeks in committed phases, including one 40-week phase and 24 weeks holding both dose and working weights at once. | mo 22-26 | min(chaptered weeks / 96, longest chapter / 40, dual-compliant weeks / 24) |

<details><summary>Exact criteria + farm-proofing + sigil prompts</summary>

**Master of Seasons** `master_of_seasons`
- Criterion: Phase-agnostic by definition — never 'run all three phases'. `chapteredWeeksNeeded: 52` lifetime logged weeks spent inside chapters that each reached >= `minChapterWeeks: 12` logged weeks (a year of banner-flapping never qualifies), of which >= `keptWeeks: 40` were on-prescription by the trim_the_sails rule. A lifter who declares maintaining once and never changes it earns this on identical terms to one who ran cut/bulk/maintain chapters — switching is neither required nor punished (law 4). Arrival at the legendary tier of this domain IS a governed year.
- Gate: `historyWeeks: 52` — subsumed by the criterion itself.
- Farm-proofing: A year of real load-floored logged weeks judged only against the lifter's own frozen references; short throwaway chapters contribute zero; no bodyweight, PR, or banner-change term anywhere; nothing can be crammed, configured, or reverted.
- Ring: min(qualifying chaptered weeks / 52, kept weeks / 40).
- Sigil scene: *A great annual ring of EXACTLY TWELVE engraved meridian segments closing into one complete circle around a central compass rose, finished with a contained prismatic edge accent.*

**Polaris** `polaris`
- Criterion: The fixed star by which all navigation is trued — compound mastery, not a longer timer. Within ONE chapter of >= `chapterWeeks: 16` logged weeks: `holdWeeks: 10` consecutive weeks in which all THREE instruments hold simultaneously — on-prescription dose (trim_the_sails rule, groupPercent 70), working lines held (steady_hand rule, all-but-1 groups at banner tolerance against its max-backstopped frozen reference), and zero true_north breaches (ssLb42 within the banner drawdown of the running chapter peak). Extends cross_bearing by composition count (2-of-3 -> 3-of-3 axes held at once), not by duration scaling.
- Gate: `historyWeeks: 60` lifetime logged weeks.
- Farm-proofing: The three instruments close each other's exploits: dose padding cannot lift top-set medians, heavy-single cherry-picking fails the dose band, and detraining any bucket breaches the 42-day drawdown; 10 consecutive triple weeks make a single clean week worthless; all references freeze at chapter open with the working lines backstopped by the pre-declaration trailing line, so sandbagging is closed and a banner change means restarting a 16-week chapter.
- Ring: Consecutive triple-compliant weeks / 10.
- Sigil scene: *A single crowned north star at the apex of EXACTLY THREE converging engraved instrument arcs — a sail line, a needle, and a meridian — with a contained prismatic edge accent.*

**The Great Circle** `great_circle`
- Criterion: The two-year game: scale, depth, and quality all at once. Three clauses, all required: (a) `chapteredWeeks: 96` lifetime logged weeks inside qualifying chapters (each >= `minChapterWeeks: 12` logged weeks); (b) at least ONE single chapter of >= `longChapterWeeks: 40` logged weeks — the great circle itself, one truly long passage; (c) >= `dualWeeks: 24` lifetime weeks that were dual-compliant by the cross_bearing rule (dose + working lines simultaneously). Duration-scaling lives here because tenure is the sanctioned slot, but the 40-week-chapter and 24-dual-week clauses make it compound endurance, not a doubled timer.
- Gate: `historyWeeks: 96` — subsumed by clause (a).
- Farm-proofing: Two years of load-floored logged weeks in real chapters; the 40-week single-chapter clause cannot be assembled from fragments; the 24 dual-compliant weeks import the compound instruments' full anti-farm stack; absence never required — gaps merely pause chapters within maxGapWeeks.
- Ring: min(chaptered weeks / 96, longest chapter / 40, dual-compliant weeks / 24).
- Sigil scene: *One vast engraved great-circle arc wrapping a small globe of nested meridian rings, EXACTLY NINE graduation marks along its sweep, with a contained prismatic edge accent.*

</details>

## Realm: the Meridian — four states

*A vast high-altitude observatory plain: an enormous star-chart inlaid across dark basalt paving — concentric meridian arcs, graduated rings, and one great central compass rose — ringed at its outer circle by slender pewter armillary pylons, with a low horizon of distant mountain silhouettes beyond. The open night sky fills the upper third of the frame, camera fixed low over the chart looking toward the central rose. The upper-left third of the sky is always the calmest, darkest region.*

### THRESHOLD
Dormant and dust-veiled: every etched line unlit, armillary rings frozen at odd angles, heavy slate-indigo overcast with a few faint stars, one thin cold cyan pre-dawn glow low on the right horizon.

```
Full-bleed 9:16 painterly backdrop, 1206x2622. A vast high-altitude observatory plain at dead of night: an enormous star-chart lies inlaid across dark basalt paving — concentric meridian arcs, graduated rings, and one great central compass rose — ringed at its outer circle by slender pewter armillary pylons, with a low horizon of distant mountain silhouettes beyond. DORMANT STATE: every etched line is unlit and half-veiled in fine dust; the armillary rings hang frozen at odd angles; the sky is a heavy slate-indigo overcast with only a scatter of faint stars breaking through, and one thin, cold cyan pre-dawn glow sits low on the right-hand horizon. Palette: near-monochrome deep indigo, slate, and pewter with faint cool cyan; NO red or crimson anywhere; NO gold anywhere. COMPOSITION LOCK: the sky fills the upper third of the frame and the upper-left third stays calm, dark, and empty for overlaid text. No characters, no figures, no faces, no creatures, no text, no lettering, no numerals. Painterly, atmospheric, hushed.
```

### STIRRED
Systems lighting: soft cyan current spreads through the etched lines from the rose outward, cardinal points lit as four small lamps, nearest pylons slowly turning, sky cleared to a sharp star field with a faint pale-cyan aurora low right.

```
Full-bleed 9:16 painterly backdrop, 1206x2622. A vast high-altitude observatory plain at night: an enormous star-chart inlaid across dark basalt paving — concentric meridian arcs, graduated rings, and one great central compass rose — ringed at its outer circle by slender pewter armillary pylons, distant mountain silhouettes on a low horizon. AWAKENING STATE: soft cyan light kindles in the etched lines and spreads outward from the central rose along the meridian arcs like current through channels; the four cardinal points of the rose glow as small lamps; the nearest armillary pylons have begun to turn slowly, their rings catching thin cyan edge-light; the overcast has broken into a sharp, clear star field, and one faint pale-cyan aurora ribbon hangs low on the right-hand horizon. Palette: deep indigo night, pewter instruments, cool cyan-white light only; NO red or crimson anywhere; NO gold anywhere. COMPOSITION LOCK: sky fills the upper third; keep the aurora and all brightest glow to the right and lower regions so the upper-left third stays calm and dark for overlaid text. No characters, no figures, no faces, no text, no lettering, no numerals. Painterly, quiet momentum.
```

### SOVEREIGN
Full glory: the entire chart blazes in layered cyan-white, all pylons spin in synchrony, constellations joined by hairline light, a luminous meridian beam rises center-right from the rose to the zenith, restrained warm-gold inlay on the cardinal ring only.

```
Full-bleed 9:16 painterly backdrop, 1206x2622. A vast high-altitude observatory plain at night: an enormous star-chart inlaid across dark basalt paving — concentric meridian arcs, graduated rings, and one great central compass rose — ringed at its outer circle by slender pewter armillary pylons, distant mountain silhouettes on a low horizon. FULL-GLORY STATE: the entire star-chart blazes in layered cyan-white light, every meridian arc and graduated ring lit; all armillary pylons spin in perfect synchrony, their rings drawing luminous circles in the air; the sky is dense with constellations joined by faint hairline light, and a single luminous meridian beam rises from the compass rose's center to the zenith, placed center-right of frame. A restrained warm-gold inlay (strictly the #F5A623 to #FFD34D family) traces only the cardinal ring and the rose's points — gold appears nowhere else. NO red or crimson anywhere. COMPOSITION LOCK: sky fills the upper third; the beam and the brightest sky are kept center-right so the upper-left third stays calm and dark for overlaid text. No characters, no figures, no faces, no text, no lettering, no numerals. Painterly, triumphant but precise.
```

### ASCENDED
Transfigured: the chart lifts off the stone as a rotating 3D hologram of nested celestial spheres, stars fall like slow luminous snow, the horizon curves as if the plain rides the crown of the world, prismatic shimmer confined to the outermost arc's edge.

```
Full-bleed 9:16 painterly backdrop, 1206x2622. A vast high-altitude observatory plain at night: an enormous star-chart inlaid across dark basalt paving — concentric meridian arcs, graduated rings, and one great central compass rose — ringed at its outer circle by slender pewter armillary pylons, distant mountain silhouettes on a low horizon. TRANSFIGURED STATE: the inlaid star-chart has lifted free of the basalt and hangs above the plain as a slowly rotating three-dimensional hologram of nested celestial spheres and meridian rings; stars drift down out of the sky like slow luminous snow; the horizon curves visibly, as if the plain rides the crown of the world; immense arcs of cyan-white meridian light wrap the entire sky. A contained prismatic shimmer runs only along the outermost arc's edge; a restrained warm-gold inlay (strictly the #F5A623 to #FFD34D family) remains only on the stone rose beneath the hologram. NO red or crimson anywhere. COMPOSITION LOCK: sky fills the upper third; the hologram, falling stars, and prismatic edge are kept center-right and low so the upper-left third stays calm and dark for overlaid text. No characters, no figures, no faces, no text, no lettering, no numerals. Painterly, mythic, physics gently bent.
```

## Scouter evolution — Compass-round lens: a perfectly circular lens dial with cardinal tick marks at N/E/S/W, a thin outer bezel ring, and a hairline meridian arc crossing the glass — all parametric strokes drawn over the shared scouter chassis in the CURRENT tint (skin = emboss/geometry only, never a palette change, per Borja's constraint).

- **iron**: Bare iron dial: only the four cardinal ticks, engraved flat into the bezel, plus one faint static meridian hairline across the lens.
- **steel**: Brushed-steel bezel gains the four intercardinal ticks (an 8-point rose) and a thin graduated degree ring; the meridian hairline doubles into a fine crosshair pair.
- **gold**: Gold bezel etched with the full 16-point compass rose; a slender needle indicator swings and settles onto the readout like a compass finding north on each boot (parametric rotation, no new art).
- **prismatic**: A detached armillary halo — one inclined meridian ring floating just outside the bezel, slowly precessing; tick marks pick up a contained prismatic edge refraction and the rose's center gains a tiny north-star stud.

> Designer's honesty note: Weakest of the 12, in order: (1) first_bearing (bronze instrument) — a direction-only 2-of-4-weeks check against a frozen reference is deliberately gentle (it is the taught atom trim_the_sails deepens per-group at silver, per the Gosi/Nyra precedent), and a maintainer on a fixed routine passes the ±20% band nearly for free; honest bronze-grade work, but the softest criterion here. (2) cross_bearing vs polaris — 2-of-3 versus 3-of-3 instruments held simultaneously; I defend it as composition-count, not duration-scaling, but it is the closest thing to cross-band rescaling outside the tenure slot. (3) trim_the_sails lands at wk 11-12, the very top of the silver #1 window — a 2x/week trainee slips past mo 3. Tenure-scaling was used exactly where sanctioned: first_watch 6wk -> set_the_course 14wk -> held_course 24wk (with the merged 100%-groups keel clause so the gold is never a bare timer, per the farm audit's fix) -> great_circle (96 lifetime chaptered weeks + one 40-week chapter + 24 dual-compliant weeks). Both audit fatals are resolved: held_course/keel padding by the merge-and-replace above, and the non-optional banner substrate by requiring settings.phaseDeclaredAt (affirmative declaration only; the defaulted 'maintaining' never opens a chapter) plus phaseRaw: String? stamped on WorkoutSample at session start. Both true_north fixables applied: badge-local 42-day strength window so the statistic actually decays, and caps widened to 8/10/12%. Both revision blockers resolved: even_keel is CUT (cross-domain duplicate of Luma's even_trace under a near-identical name, and it broke on the exact <=60% deload week Luma's deload_discipline rewards) and replaced by first_bearing — an Orin-native single-dial phase-fit whose 2-of-4 window means a deload week is merely uncounted, never a reset, so no deloadPause clause is even needed; steady_hand's configure-collect sandbag is closed by re-freezing its reference as max(opening-2-week line, trailing-8-week pre-declaration line) — declaring a banner at the start of a deload now freezes the pre-deload line, and cross_bearing and polaris inherit the fixed reference automatically. Prerequisites before any of this ships: the phaseRaw/phaseDeclaredAt plumbing (Plan 4 blocker 4), a progress(for:) case for all 12 keys (the cross-domain law-8 fatal — every ring above is specified criterion-bound with the gate as a separate chip), and the onboarding phase picker surfaced for everyone so the domain is not hidden (no sleep, bodyweight, goal, or PR dependencies anywhere in the 12 — Orin is fully clear of the conditional census). Acknowledged residuals: tenure rungs will partially co-fire with Nyra for consistent lifters (mitigated by reading streakMinDaysPerWeek, never planTarget, and by banner-reset semantics Nyra lacks); steady_hand's bodyweight-e1RM auto-pass soft spot is retained deliberately as the anti-bottomless trade. ceiling_defense: under count-based 3/3/3/3 payouts an in-band alternate can no longer pay a slot without displacing a native badge — retire it or reshelve it as a cross-domain feat scanner alongside scanner_breaker.

---
