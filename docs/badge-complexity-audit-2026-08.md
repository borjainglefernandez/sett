# sett — Badge Catalog Complexity Audit (external catalog review)

> Historical audit snapshot. Nyra, Luma, Gosi, Zyn, and Orin's findings were resolved by locked contracts on 2026-08-20; use `docs/badge-unlock-chart.md` for live criteria. Orin now uses sequential 8-Active-Week Passages with two-workout departures, week-4 bearings, phase-specific Landfalls, and non-resetting Headwinds, superseding the older Course Session / Course Week / Season draft and every Orin finding below.

Reviewing a 96-badge catalog + 13 flagged decisions produced by another AI, against Borja's constraint: **don't make it too complex.**

## Headline

**62 of 96 badges pass. 34 do not** — 27 too complex outright, 7 needing a wording or metric fix.
The failures cluster exactly where they hurt most: **16 of the 24 legendaries fail**, and two patrons
account for 12 of the 34 (Luma 8, Orin 6). Bronze and silver are largely fine; the ladder goes illegible
precisely where it should feel most meaningful.

## The root cause — and it is my rule that caused it

The v5 design brief banned "a bare rescaled number" as a band's third badge. Designers had only one other
lever, so they **ANDed existing axes together**. The catalog says so in its own voice: *"Compound mastery,
not a bigger number."*

Stacking axes breaks all three tests at once:
- **One-sentence test** — nobody repeats four counters.
- **Ring test** — a single arc cannot represent 4 simultaneous conditions; it collapses to zero when any one
  breaks and never says which. Master of Arms' own ring is literally "conditions currently held / 4" — a
  checklist wearing an arc.
- **Memory test** — the user cannot tell which axis carried them, so the earn moment means nothing.

There was a third option nobody took: distinctness from a NEW single measurable, or a structural twist,
rather than a conjunction of old ones.

## The tell: several criteria are unrestateable even by their own authors

`Polaris` is described two different ways in two documents (40-of-44 weeks with shields vs. 10 consecutive
triple-compliant weeks in a 16-week chapter). `New Seam` has two entirely different definitions under one
key. **A criterion the designers cannot restate consistently cannot be restated by a gym-goer at all.**

## Worst offenders, with one-sentence replacements

### #87 Unified Theory (Luma, legendary, wk73)
Four independent counters running in one window: 26 plan+rest weeks, 24 stable-volume weeks, 10 strong returns, one 40-60% back-off. The catalog says the quiet part out loud — 'ALL FOUR of Luma's instruments run simultaneously.' One-sentence test: nobody repeats four counters. Ring test: the shipped ring is 'weeks compliant on all axes / 16', a single arc that collapses to zero when any one of four axes breaks and never tells you which. Memory test: fails completely — every one of the four axes is already owned by an earlier badge (Even Trace, Steady State, Controlled Descent, Equilibrium), so this is a bundle, not a skill.

**Simpler:** 'In 32 weeks, run three planned back-off weeks and return to full volume within a week each time.' Keeps Luma's identity as the lifter who deloads on purpose and stays distinct from Equilibrium; loses the stable-volume band and the strong-returns counter, which are already earned separately.

### #89 Master of Arms (Gosi, legendary, wk78)
Four simultaneous axes (balance, angles, warmth, breadth), a 10-of-12 tolerance on top, and a literal formula — max(12, 2x enabled groups) — printed in user-facing copy. Ring test: the catalog's own ring is 'conditions currently held / 4', which is a checklist wearing an arc; it will sit at 3/4 for months with no sense of distance. Memory test: each axis restates an earlier Gosi badge (No Weak Link, Every Angle, Nothing Goes Cold, Bottomless), so the earn moment carries no new meaning.

**Simpler:** 'Inside one 12-week stretch, train 24 different exercises and never let a muscle group go two weeks untouched.' Loses the balance and angles axes (already owned by No Weak Link and Every Angle) and the 10-of-12 tolerance; the 24-lift breadth requirement preserves the ~15-18 month earn because breadth accrues slowly.

### #81 Polaris (Orin, legendary, wk66)
Three Orin instruments held at once (set targets, working weights, region strength), plus 40-of-44 weeks, plus 4 shields, plus a no-back-to-back-misses rule — two separate forgiveness systems for the same failure. The strongest evidence it is too complex: the chart and the catalog describe two different badges (40 of 44 weeks with shields vs. 10 consecutive triple-compliant weeks inside a 16-week chapter). A criterion the designers cannot restate consistently across two documents cannot be restated by a gym-goer at all. Ring: 'consecutive triple weeks / 10' resets to zero on any of three axes.

**Simpler:** 'Hit your weekly set targets and hold your working weights, 20 weeks running.' Loses the region-strength axis (that is the entirety of True North) and all shield accounting; the cost is real — Polaris becomes Cross-Bearing's endurance version rather than a three-axis compound, which is exactly the distinctness the catalog was trying to avoid, and is the trade Borja's constraint demands.

### #40 New Seam (Barok, silver, wk21)
Six clauses in one sentence: after 12 history weeks, nominate one group, raise its verified work per hard set by 5%, in 5 of 8 on-plan weeks, across 2 exercises, without exceeding 110% of baseline set count. It turns on 'verified work per hard set' — a derived number the user never sees. And the catalog defines a completely different badge under the same key (150% surge or +6 sets, 8-week baseline, 4-week run, every other group holding 50%), which again shows the criterion is unrestateable. Worst offender at silver tier.

**Simpler:** 'In five of eight weeks, get 5% more work out of one muscle group's sets without adding any.' Loses the two-exercise spread and the explicit 110% cap, which is folded into 'without adding any'.

### #91 Greencrown (Zyn, legendary, wk89)
Three axes across 88 weeks: every dip answered within 2 weeks, new all-time highs in 3 distinct months, and 55% of 4-week blocks positive. Ring: 88 weeks of arc that zeroes on any of three clauses. Memory test fails hardest of any badge in the catalog — after two years no user can say which clause carried them or which one nearly cost them.

**Simpler:** 'Go 88 weeks answering every dip within two weeks, and set a new all-time high in three different months along the way.' Loses the 55%-of-blocks-positive quality clause (Undercurrent already owns net-positive rate); keeps two axes so it stays distinct from Unbowed rather than being a bare rescale of it.

### #76 The Clockspire Engine (Nyra, legendary, wk60)
Three axes (plan, cadence, normal volume) across 40 of 48 weeks, plus 4 declared off weeks that 'spend shields and pause the gap clock'. That is three forgiveness mechanisms stacked — N-of-M slack, shields, and a pausable clock. A pausable clock cannot be repeated to a friend, and it cannot be drawn as a ring, because the denominator itself moves.

**Simpler:** 'Hit your plan in 40 of 48 weeks without ever going more than four days between sessions.' Loses the volume-normality axis (Undimmed's job) and every shield/pause rule — the 8 spare weeks already absorb declared time off.

### #52 Recovery Protocol (Luma, gold, wk27)
Five clauses plus a second data source: 90 logged sleep nights as a gate, then 8 of 10 weeks, each requiring the plan met AND 4-5 nights at 90% of your own rolling 12-week median, with a pause rule when sleep data is missing. The bar is a fraction of a moving self-referencing median, so the user cannot tell in advance whether a night counts. The catalog also discloses the sleep data is unverifiable until the HealthKit bridge lands.

**Simpler:** 'Sleep at or above your usual amount on five nights a week for eight weeks.' Loses the plan-adherence coupling (Nyra's ladder covers attendance three times already) and the 90-night calibration gate, which becomes an invisible eligibility floor instead of badge text.

### #64 True North (Orin, gold, wk34)
Four moving parts for one idea: every enabled region near a frozen 90-day reference, in 20 of 24 weeks, with 2 shielded weeks allowed. The 20-of-24 allowance and the 2 shields are two independent forgiveness systems doing the same job — a user asked 'how many weeks can I miss?' cannot answer. 'Frozen 90-day reference' is an invisible number.

**Simpler:** 'Don't let any strength region fall below where it was three months ago, for 20 of the next 24 weeks.' Loses the shields entirely (redundant with four spare weeks); the frozen reference should become a visible line on the strength chart rather than a phrase in the badge.

### #82 Range Warden (Torren, legendary, wk94)
Three axes plus an undefined term of art. 'Pass 18 of 24 active months' never says what passing a month means — the catalog's answer is 'one qualifying delivery OR three heavy chase days at 90%+ under a standing unedited declaration', none of which is in the sentence. Then add every-region breadth and 3 landings within 5%. Ring is min of three sub-meters, pinned by the slowest.

**Simpler:** 'Keep a called target running in 18 of 24 months, covering every strength region.' Loses the precision clause — Bullseye and Deadeye already own landing accuracy, so nothing new leaves the ladder.

### #71 Held Course (Orin, gold, wk39)
Four clauses: a baseline-exists gate, one phase held for 24 active weeks, region targets hit in 16 of them, and never missing two weeks back to back. The back-to-back rule is a third forgiveness concept layered on top of the 8-week allowance, and 'active weeks' vs. calendar weeks is a distinction the sentence never explains.

**Simpler:** 'Hold one training phase for 24 weeks and hit your region targets in 16 of them.' Loses the no-back-to-back-misses rule, which the 8 spare weeks already imply.

### #96 The Great Circle (Orin, legendary, wk106)
Three clauses in two different units of account: 96 weeks inside 12+ week blocks, one single 40+ week block, and 24 weeks that hit both sets and weights. Ring is min(96, 40, 24) — a min-arc pinned by whichever clause lags, so a lifter two years in sees a ring that has barely moved. For the catalog's finale, the memory test matters most and it fails: the user will remember the two years, not the 24 dual-compliant weeks.

**Simpler:** 'Log 96 weeks of training that include one unbroken 40-week phase.' Loses the 24 dual-compliant weeks (Cross-Bearing and Polaris own that axis); the finale becomes about the length of one passage, which is what the name promises anyway.

### #65 Hidden Reserve (Zyn, gold, wk33)
Four clauses, one of them perverse: three lifts across two movement types, each needing FOUR sessions of no improvement before a breakthrough at a matched set count. It asks the user to stall on purpose — a lifter who progresses steadily is structurally locked out. Memory test fails in the worst way: the user will not know they earned it for plateauing.

**Simpler:** 'Beat your best on three lifts that had each been stuck for a month — without adding sets.' Loses the two-movement-type spread and the explicit +/-1 set-count parity, which should stay an internal fairness rule rather than badge text.

### #25 Chain Reaction (Zyn, silver, wk11)
Four ideas, three of them jargon: 'enabled split slot', '8 prior samples per slot', 'net-positive session', 'same trailing 14-day window'. The catalog adds a fifth invisible rule — a retired slot stays judged forever. The ring ('green slots / judged slots') is arithmetically honest but moves for reasons the user cannot see, because the judged-slot set is never shown. At silver this is the earliest badge a user simply cannot explain.

**Simpler:** 'Beat your own numbers in every workout of your split inside the same two weeks.' Loses nothing user-facing — the 3-prior-sessions gate and the retired-slot rule stay as invisible eligibility rules, which is where they belong, and the earn-time is preserved because the gate still binds.

### #86 Deadeye (Torren, legendary, wk70)
Five clauses: a lift trained 24+ days, a call 8% above best, held 28 days, with 8 near-max sessions, landing within 3%. Four of the five are the definition of a valid call, restated here for the eleventh time across Torren's ladder. Every Torren badge re-teaches the mechanic instead of counting it.

**Simpler:** 'Call 8% above your best on a lift you have trained for months, and land within 3% of it.' Loses the explicit hold and chase counts — define 'a call' once in the app as a target held four weeks and chased, then every Torren badge just counts calls.

## Also needing a fix (wording/metric)

- **#38 Steady Hand (Orin, silver, wk16)** — I part company with the other AI's ranking here — the sentence IS repeatable ('keep your top-set weights near your starting level in all but one group for 12 weeks') and the ring 'weeks held / 12' is honest. It fails only the memory test, and for one reason: 'typical top-set weight' is a derived num
  *Simpler:* Keep the criterion as written — 'Keep your top working weight at or above where you started in every muscle group but one, for 12 weeks' — but only ship it once the app draws that per-group line on a chart. Nothing is lost; this is a UI dependency, not a criterion change.

- **#88 The Keystone (Barok, legendary, wk74)** — Three clauses (8 groups in range, 8 of 12 weeks, total workload near yearly normal) where the third is near-redundant — the per-group set ranges already have ceilings, so the total cannot run away without breaking a range.
  *Simpler:* 'Land every muscle group in its weekly set range in 8 of 12 weeks.' Loses the total-workload anchor, which the ceilings largely enforce anyway.

- **#84 Still Thunder (Zyn, legendary, wk68)** — 'Five drop-and-recover cycles over a year or more' is a strong single image that passes all three tests on its own. The trailing clause — 'keeping 70% of each recovery's workouts moving up' — is a third axis nobody will track and cannot verify in the moment.
  *Simpler:* 'Complete five drop-and-recover cycles of 5% or more across a year or longer.' Loses the recovery-quality clause; Undercurrent already grades net-positive rate.

- **#27 Every Angle (Gosi, silver, wk11)** — Four numbers in one sentence at silver: 6 groups, 3 exercises each, 2 separate days each, inside 8 weeks. The idea survives intact at three numbers; the fourth is evidence-gathering, not the skill.
  *Simpler:* 'Work every muscle group with three different exercises inside 8 weeks.' Loses the 2-separate-days spread per exercise, which shortens the earn slightly — hold the 8-week window to compensate.

- **#75 Bottomless (Gosi, legendary, wk54)** — Wording defect, not just complexity: 'Log 24 different exercises on 48 separate days each' parses literally as 24 x 48 = 1,152 exercise-days, which is impossible. The catalog's actual criterion is 20 exercises x 8 distinct days = 160 exercise-days. This ambiguity will ship as written.
  *Simpler:* 'Train 24 different exercises on at least 8 separate days each.' Nothing is lost — this is a repair, and it should be reconciled against the catalog's 20/8 before either number is locked.

- **#77 Storm Unbound (Zyn, legendary, wk58)** — The criterion is one clean idea and passes all three tests. The user-facing row then appends a design note — 'Record 4-week volume is celebrated as bonus evidence, never required' — which is a message from the designers to the auditors, not to a lifter. Two badges (#77, #63) fail purely on copy that
  *Simpler:* 'Fall 7% off your all-time high in training power, then climb past it.' Nothing is lost — delete the second sentence.

- **#68 Nothing Goes Cold (Gosi, gold, wk35)** — 'At least once every 17 days' is an engineering number pretending to be a rule of thumb, and the row then explains its own answer ('twice a week is the safe way') — a tell that the stated rule is not the usable rule.
  *Simpler:* 'Touch every muscle group at least once a fortnight for 30 weeks.' Loses three days of per-group slack, which the badge's own guidance says nobody should be using anyway.

- **42 Complete Formation** — The defect is REAL: perfectForm (ProgressionEngine.swift:1566) grants on the FIRST qualifying session with ≥4 exercises whose per-exercise nets are all positive. A silver badge named for a training block is one good Tuesday. The three-clause replacement (12 exercises, 2 days/week, ≤1 new movement) i
  *Simpler:* 'Train the same 12 exercises for 6 weeks, twice a week, adding at most one new movement.' Cost versus the AI's version: earned ~2 months sooner, which is exactly where the locked pacing puts it.

- **55 Rising Current** — Real but shallow, and the proposed fix treats the symptom. rebound (ProgressionEngine.swift:3909) grants when `power > armedPeak` on Ints, so peak+1 pays a gold — the AI is right about that. But the reason a 5% drawdown is trivially armed is not rounding: PL includes the consistency multiplier, so p
  *Simpler:* 'Drop 7% below your peak, then climb back past it' — flip second_wind's usesCorePower to true and dropPercent 5→7. Two values, no new clause, fixes the arming side the margin proposal ignores. Cost: users who dipped only via a missed week no longer arm it — which is the point.

- **75 Bottomless** — The PR dependency is a REAL shipped defect and the code comments already concede it. bottomless (ProgressionEngine.swift:3622) counts distinct exerciseIDs that produced prEvents; stable accessory and bodyweight work can never contribute, and where requiredGroups is exactly 6 the min(groups, required
  *Simpler:* Use the locked line as-is: '20 different exercises, each trained on 8 separate days, across 6 muscle groups.' Cost: nothing — it is strictly simpler than the proposal and already written, reviewed and paced at mo 12.

- **Ignition (the headline question)** — THE PLAN SHOULD WIN, but not as written. Three reasons the day-1 grant is wrong, none of them 'the doc is newer': (1) Ignition pays Nyra's FORM I — form + patron voice + scouter chassis, the single most valuable unlock type in the payout table. Shipped code hands it over for one workout. A criterion
  *Simpler:* "Train on 8 separate days." One sentence, no plan dependency, no floor clause, no max(), no plan-history fix required, and farm-proof for free. Lands wk 2 for the 4-day reference lifter — identical to the plan's own arithmetic. The only cost: a 2-day/week user waits 4 weeks instead of 2 (arguably correct — their proof of showing up SHOULD take longer in calendar time).

## The 13 flagged decisions — 6 real, 5 category errors

- `agree` **29 Marksman** — REAL and worse than stated. ProgressionEngine.swift:1243 dispatches marksman to nthCompletedGoal(threshold:1){$0.kind == .prTarget} — there is no margin check at all, so a PR-target set BELOW your current best, completed in the same session, pays a silver. Not 'an ordinary completed PR goal': a free one. The fix is also cheaper than it lo

- `category-error` **32 Peak Week** — The '125% drifting from the 115% catalog contract' is backwards. The LOCKED catalog (docs/unlock-catalog-v5-2026-07.md:249,255) says multiplePercent 125, and shipped progression_config.json says 125 — code and locked spec AGREE. 115% appears only in docs/badge-unlock-chart.md, which the other AI itself last wrote (mtime Aug 6 00:16, three

- `disagree` **40 New Seam** — Category error on the premise, then the most over-built fix in the batch. new_seam is not in progression_config.json's `badges` block at all and has no evaluator in ProgressionEngine.swift — it exists only in the AI's own badgeAttention block. So there is no shipped contract that 'rewarded adding sets'. The contract it is criticizing is t

- `category-error` **49 Scanner-Breaker** — The clearest category error of the thirteen, and it points the wrong way. The locked catalog states threshold 9,000 twice (docs/unlock-catalog-v5-2026-07.md:108 and :114), with its entire farm-proofing paragraph and its mo 4-6 ETA calibrated to that figure: 'PL = (4×SS + 8×sqrt(weeklyVolume)) × CM × ramp … make 9,000 unreachable by any bu

- `agree` **72 Serial Achiever** — The single worst hole in the shipped set and the AI is right. ProgressionEngine.swift:1247 is nthCompletedGoal(threshold:10){ _ in true } — ANY ten completed goals of any kind pay a GOLD. Frequency goals auto-complete in their first satisfied week (noted in the catalog's raised_bar entry), so this is roughly a ten-tap gold. The catalog is

- `category-error` **74 Equilibrium** — Not a 'contract collision' — a documented, deliberate retune the AI read as a conflict. The catalog states it outright: 'Key stays rested_edge so v3 art and awards carry over; display name becomes Equilibrium' (docs/unlock-catalog-v5-2026-07.md:839). There is nothing to choose between. Killing the shipped PR dependency IS right, and for a

- `agree` **80 Called Shot** — Worth defending against the complexity objection, because those five clauses are not the AI's invention — they are the locked catalog verbatim (docs/unlock-catalog-v5-2026-07.md:659,665: threshold 6, buckets 5, marginPercent 5, minOpenDays 21, minChaseDays 6). The shipped version genuinely is hollow: qualifyingCalledShot (ProgressionEngin

- `agree` **83 Atlas Month** — REAL and the most severe pacing defect found. atlasMonth (ProgressionEngine.swift:2677) walks sessions, compares each session's trailing-28-day tonnage against `priorBest` — the running max over strictly earlier sessions — and grants on the first strict improvement past historyWeeks 16. Consecutive windows overlap by 26 of 28 days, so 'be

- `agree` **93 Eternal Flame** — The inversion is REAL: eternalFlame (ProgressionEngine.swift:3303) grants a LEGENDARY at 26 shielded weeks while gold chamber_resident needs 20 of 24 and gold unbroken_cadence needs 32. Raising to 84 with 3 banked shields is a pure config change (weeks 26→84, shieldEarnEvery 4, shieldCap 3) — zero added user-facing complexity, the best co

- `agree` **CROSS-1 targetDeclaredAt** — The blocker under decisions 29, 72 and 80, verified: there is no `targetDeclaredAt` anywhere in the codebase, and GoalEditorSheet.swift:287 assigns `goal.targetValue = prTargetGrams` in place while createdAt is untouched. So every hold-duration contract is defeated by one edit: declare an ambitious PR target on day 0, train normally for 1

- `agree` **CROSS-2 retroactive plan rescoring** — Not on the AI's list of thirteen and it should have been. Because planTarget (ProgressionEngine.swift:2989) is current-plan and is applied across all history by StreakEngine and by onPlan(), lowering plannedDaysPerWeek retroactively re-scores your entire past. This is a one-setting exploit against steady_flame/onPlanRun, chamber_resident,

- `category-error` **CROSS-3 which document is canon** — The systematic error behind #32, #42, #49, #74 and #75. The two plan docs disagree, and the AI silently sided with the wrong one every time. docs/unlock-catalog-v5-2026-07.md (Aug 2, the v5 spec Borja locked, with per-badge criteria, config blocks, farm-proofing and simulated ETAs) says 125% / 6 weeks / 9,000 / 26-week run / 20×8. docs/ba

- `category-error` **Scope: the 13 'problems' vs the actual job** — RECONCILIATION, the number nobody produced. 96 planned badges (badge-unlock-chart.md and a doc the brief did not mention, docs/badge-catalog-v51-table.md, both hold exactly 96 rows and their names align 1:1 with zero orphans either way). 46 badge keys shipped in progression_config.json. Result: 50 planned badges have NO shipped evaluator 

- `disagree` **Rising Current — ETA 'mo 8-14'** — HARD CONTRADICTION and the AI is wrong. It says mo 8-14 (wk 35-61). Both v5.1 docs say wk 25 = mo 5.8 — 2.2 months before the AI's own floor. Three independent supports for wk 25: (a) badge-catalog-v51-table.md carries explicit arithmetic showing a clean one-week miss moves core PL only -4.2%, deliberately chosen so a normal missed week d

- `disagree` **Atlas Month — ETA 'mo 13-15'** — Both v5.1 docs say wk 68 = mo 15.7, outside the AI's ceiling. badge-catalog-v51-table.md shows the working: gate opens at loggedWeekCount 48, which is calendar wk 53 (48 x 12/11 = 52.4), then the +5% climb over the frozen pre-gate best pushes the grant to wk 68. The AI's own proposedFix names the same 48-week gate, so it contradicts its o

- `disagree` **Complete Formation — ETA 'wk 14-20'** — The floor is arithmetically impossible under the AI's own proposed contract. It asks for 12+ exercises held for 14 STRAIGHT weeks; week 1 is dirty for every user (every exercise is a first-ever exposure), so the earliest pure run is wks 2-15, and badge-catalog-v51-table.md notes the reference lifter keeps broadening rotation through wks 2

- `disagree` **Serial Achiever — ETA 'mo 6-10'** — Floor unreachable by its own criterion. It requires 7 called shots at max 2 per calendar month and says so ('so it takes at least 4 months'). The first landable call is Marksman at wk 12. badge-catalog-v51-table.md computes 7 deliveries at the ~4-week steady cadence from wk 12 = wk 36 raw, +2 weeks drag for the one-missed-week-in-12 rate 

- `disagree` **Bottomless — proposedFix '24 exercises x 8 distinct days'** — The AI treated the chart's '48 separate days' as a garbled number and reverted it to 8. It is not garbled — badge-catalog-v51-table.md derives it: a settled ~27-lift rotation at 4 days x ~7 slots gives ~0.95 exposures per calendar week per lift, so 48 days / 0.95 = ~50 calendar weeks, landing wk 54. Under that same arithmetic the AI's 24 

- `disagree` **Range Warden — chart wk 94 vs v5.1 table wk 67** — The largest unreconciled fork in the plan, and nobody flagged it. Three different numbers exist for one badge: badge-catalog-v51-table.md says wk 67 and marks itself with a self-warning ('MISSES ITS WINDOW ON THE LOW SIDE BY ~21 WEEKS — my arithmetic disagrees with the consolidator's 88'); the consolidator said wk 88; badge-unlock-chart.m

- `disagree` **Chart vs v5.1 table — 15 badges drift** — The two v5.1 documents disagree on the expected week for 15 of 96 badges. Most of it is coherent and benign: Clockwork 17/15, Recovery Protocol 27/24, Undimmed 28/26, True North 34/32, Full Spectrum 34/30, Unbowed 34/33, Held Course 39/37, Clockspire Engine 60/57, Unified Theory 73/70, Master of Arms 78/74, Age of Atlas 87/88 — in every o

- `disagree` **Payout-order violations (Luma gold, Zyn silver)** — Real plan-internal incoherence, found by sorting the chart's own rows. The stated rule is: within a band, the 1st badge earned pays the FORM, the 2nd the SCOUTER, the 3rd the REALM. Two bands break it. Luma gold: Verified Hypothesis wk 24 = FORM III, Recovery Protocol wk 27 = the Stillwater SOVEREIGN (realm), Controlled Descent wk 30 = SC

- `agree` **Deload Discipline** — The defect is real and correctly diagnosed: shipped params are buildWeeks 3 / lowPercent 60 / returnWindowWeeks 2 with NO minimum sessions in the low week, so a fully untrained week qualifies as a successful deload — the app rewards absence. But the chart row that is meant to encode the fix DROPS the fix: it reads 'Log 6 weeks at or above

- `agree` **Scanner-Breaker** — Verdict agrees but the label 'threshold drift' is a category error that hides the real problem. The claim that 'the current catalog places this at 11,500' is only true of v5.1 — the locked v5 catalog (unlock-catalog-v5-2026-07.md line 108) says 9,000 explicitly. The actual justification is far stronger than drift and lives in docs/badge-p

- `agree` **ETAs that check out (8 of 13)** — Spot-checked all 13 badgeAttention ETAs against both v5.1 documents. These eight are consistent and I would not touch them: New Seam wk 18-22 vs chart wk 21; Marksman wk 8-14 vs wk 12; Deload Discipline wk 12-20 vs wk 12 (sits on the floor, and the wk-20 ceiling is 8 weeks of unexplained slack); Scanner-Breaker wk 20-28 vs wk 23; Equilibr

## Bottom lines

62 of 96 pass all three tests. 27 fail outright as too-complex; 7 more need a wording or metric fix (verdict 'simplify'). The failures are not evenly spread — they cluster hard in gold and legendary (16 of the 24 legendary badges fail), and two characters account for 12 of the 34: Luma Q. (8) and Orin (6). Bronze and silver are mostly fine; the ladder gets illegible exactly where it should feel most meaningful.

ROOT CAUSE, and it is a design rule the catalog states about itself: the adversarial auditors banned "a bare rescaled number" as a band's third badge, so designers reached for the only other lever they had — ANDing existing axes together. The catalog says this in its own voice repeatedly: "Compound mastery, not a bigger number." Stacking axes is the single move that breaks all three of your tests simultaneously: it makes the sentence unrepeatable, it makes the ring a lie, and it makes the earn moment meaningless because the user cannot tell which axis carried them. There was a third option nobody took — distinctness from a NEW single measurable, or from a structural twist on one axis (Every Crown' record-maturity clause and The Great Circle's 40-week block are both good examples of this done right, on one axis).

FOUR MECHANICAL EDITS THAT FIX ROUGHLY HALF THE LIST WITHOUT ANY DESIGN WORK:
1. Never state two forgiveness systems at once. Pick N-of-M slack OR shields OR a pausable clock — never two. This alone repairs True North, Polaris, Clockspire Engine, Held Course, Undimmed and Equilibrium, because in every case the shields are arithmetically redundant with the spare weeks already granted.
2. Define the mechanic once, then count it. "A call", "a strong return off rest", "a back-off week" are each redefined inside every badge that uses them. Torren's ladder re-teaches the call mechanic eleven times with three different hold durations (14/21/28 days) and two different region counts (5 vs 6) for no reason a user could name. Define a call in the app, then let badges just count calls; the same move fixes Cycle Closed → Steady State → Unified Theory.
3. Delete the legalese. "— or all enabled groups if fewer —" appears in about ten rows; "every muscle group you track" says the same thing. Likewise the literal max(12, 2x enabled groups) formula in Master of Arms.
4. Keep implementation notes out of user copy. Full Spectrum and Storm Unbound fail only because spec text leaked into the row; no engine change needed.

THE MODEL TO COPY IS ALREADY IN THE CATALOG: #70 Tip the Scales has ten internal parameters (baseline windows, intensity floors, bodyweight validity rules, a clamped ASK formula) and one clean user sentence — "train every region hard for a month to set your baseline, then add roughly 10% to your total strength." Complexity in the CRITERION is fine and often necessary for farm-proofing. Complexity in the SENTENCE is the defect. That separation is the whole audit in one line.

RING TEST SPECIFICALLY: four badges ship rings that are checklists wearing an arc — Master of Arms ("conditions currently held / 4"), Unified Theory ("weeks compliant on all axes / 16"), The Great Circle (min of three), Polaris ("consecutive triple weeks / 10"). These four should be cut or rewritten first regardless of anything else; a ring that sits at 3/4 for four months teaches the user that the ring does not mean anything.

CAVEAT ON THE TWO PLAN DOCS: badge-unlock-chart.md (v5.1) and unlock-catalog-v5-2026-07.md disagree on the numbers for at least eight badges — Clean Break (3%/4 days vs 5%/6 days), Limit Break (80 vs 25 PRs), Scanner-Breaker (11,500 vs 9,000 PL), Forge Ladder (6 vs 8), Greencrown (88 vs 52 weeks), Range Warden (18-of-24 vs 14-of-20 months), Unified Theory (32 vs 16 weeks), Bottomless (24x48 vs 20x8). I judged the chart's wording throughout, since that is the user-facing text. Note this is plan-vs-PLAN drift, a different thing from the plan-vs-code category error you flagged — but it is corroborating evidence for the same conclusion: criteria that cannot be restated consistently by their own authors across two documents are past the complexity budget.

Six of the thirteen are real, exploitable shipped defects worth fixing: 29 Marksman (any completed PR-target goal pays a silver, even one set below your current best), 72 Serial Achiever (any ten completed goals of any kind pay a gold — the worst hole in the set), 80 Called Shot (five same-day +1g calls pay a legendary), 83 Atlas Month (overlapping 28-day windows make a legendary reachable ~week 16 against a mo-14 target), 30 Deload Discipline (weekVolumes zero-fills untrained weeks, so a holiday pays a silver), and 93 Eternal Flame (legendary at 26 shielded weeks, under two golds). Five are category errors from comparing the code against the wrong document — 32 Peak Week, 49 Scanner-Breaker, 42 Complete Formation, 74 Equilibrium and 75 Bottomless all cite badge-unlock-chart.md, which the same AI session last edited, against the v5 catalog Borja locked; on 49 the shipped 9,000 already matches the locked spec and raising it would break the gold band's pacing. One (40 New Seam) attacks a contract that isn't shipped and is already farm-proofed as written. On complexity: the clause counts are mostly not the AI's invention — they are the locked catalog's, and for Torren they are one shared 'qualifying call' definition (margin, hold, chase) reused across eight badges, so the cost is paid once, not eight times; that is the cheapest structure available and I would keep it. The genuinely over-built ones are 30 (which also collides with the gold Controlled Descent — the whole fix should be 'the light week must still be a training week'), 40 (a brand-new density metric that duplicates Hidden Reserve), 55 (a +3% reclaim margin where flipping second_wind to the existing core-PL basis is two values and fixes the actual cause), and 32 (a set-count cap where the real hole is empty weeks dragging the median down). The two most important findings are not on the AI's list: goals have no targetDeclaredAt and GoalEditorSheet.swift:287 rewrites targetValue in place, so every hold-based Torren fix — including shipped Bullseye — is defeated by editing the target down after the clock runs; and planTarget returns the CURRENT plan applied across all history, so setting your plan to one day a week retroactively conjures every streak badge. Ship those two schema fixes first, then 72 → 83 → 30 → 93 (highest value per unit of complexity), and re-derive 32/42/49/74/75 from the locked catalog rather than the chart.

Ignition: the plan wins, but simplify it. Kill the threshold-1 grant — it hands over the game's most valuable unlock type (Nyra's FORM I) for one workout that cannot be failed, and the chart's own starter exception already gives new users day-zero equipment, so nothing about onboarding requires it. But do NOT ship the plan's wording: `max(4, 2 x plan)` depends on plan history the engine does not have (planTarget(at:) at ProgressionEngine.swift:2989 ignores its date argument and returns the current plan), so a user can drop their plan from 4 days to 2 mid-flight and halve the requirement — a one-tap farm on the first badge in the game. Use "Train on 8 separate days." Same wk-2 landing, one sentence, no dependency. Reconciliation: 96 planned, 46 shipped, so 50 badges have no evaluator at all, 22 shipped keys are retuned, 24 ship as-is, and ZERO are dropped (rested_edge survives renamed as Equilibrium). v5.1 is 72 engine work-items, not 13 — the other AI's list covers 18% of the job and none of the 50 new builds. Of its 13 items, 8 are genuine shipped defects (Marksman, Deload Discipline, Serial Achiever, Rested Edge, Bottomless, Called Shot, Eternal Flame, Atlas Month — several of which let a SILVER or LEGENDARY fire months early), 3 are mislabelled retunes or plan-vs-plan drift (New Seam has no shipped evaluator to be wrong; Scanner-Breaker's real problem is that PL 9,000 fires in week 4, not "drift"; Peak Week cites a 115% contract the AI itself authored), and 2 of its fixes are actively worse than what they replace (Bottomless 8 days would drop a legendary to ~wk 12, contradicting its own ETA by nine months; the Deload Discipline chart row drops the anti-empty-week clause that was the whole fix). Four ETAs are wrong — Rising Current by 2.2 months and structurally impossible (it is a band-FIRST gold), Atlas Month, and unreachable floors on Complete Formation and Serial Achiever. Two things nobody caught and Borja should decide: Range Warden has three different published weeks (67 / 88 / 94) with two different contracts, and the chart violates its own band-payout rule in Luma's gold band (realm pays before scouter).
