# sett — Feature Plans · July 2026

Five detailed plans + an 8-item backlog, not yet implemented. Each section is
self-contained enough to hand to a future session. Grounded in the current codebase
(post chart-kit, permanent badges, secondary muscles, Fusion home).

---

## Plan 1 · Patron scanners + badge signets

### Direction (locked by earlier feedback)

The first attempt — a faint motif *emboss* on the glass — was reverted. The revisit
is **structural**: each patron gets their own scanner *geometry*, never their own
palette. The AuraTier outcome colors (green/amber/red/steel), the tier ramp, and the
overall layout skeleton (glass → reticle → gauge → emitter → lock) are untouched.
What varies is the **shape language**, derived from each patron's existing
`CharacterIconMotif` so the design vocabulary stays coherent app-wide.

### REVISED (Jul 23 audit): sequence it, and make the geometry PARAMETRIC

Two changes to how this gets built. The original spec was an L wearing an M's clothes,
and its structure invited the exact failure that killed attempt #1.

**① Build the badge halo FIRST; the scanner geometry is phase two.** The scouter is only
on screen *during an active set*; the Power hero is on screen every time the tab is
opened. The halo + etchings deliver most of the identity payoff for a fraction of the
work, and they don't touch `ScouterLens` at all — so they can't regress the instrument.

**② Do NOT hand-author seven silhouettes.** The original table specced 7 patrons ×
6 varying parts = **~42 bespoke geometry variants** across a ~300-line `ScouterLens` with
eight sub-components (`ScouterLensShape`, `targetBrackets`, `emitter`, `tickStrip`,
`scanLines`, `lockIndicator`, crack layer, sweep). That is an L, and seven independently
drawn shapes drift apart by construction — which is precisely why the first motif attempt
read as "stray rectangles" and got reverted.

**Instead: ONE parametric shape function, seven parameter tuples.**

```swift
struct ScouterSkin {           // pure data, no drawing
    var facet: Double          // 0 = fully round … 1 = hard-faceted corners
    var sweep: Double          // lateral skew of the silhouette (Zyn leans forward)
    var aspect: Double         // tall/narrow … wide/low (Barok is widest)
    var frameWeight: Double    // rim stroke multiplier
    var tickDensity: Double    // gauge ticks per unit + their cap weight
    var scanAngle: Double      // scan-line rotation in degrees (Zyn ~8°, most 0)
    var accent: Accent         // .none | .ring | .crosshair | .pillars | .chevrons
}
```

`ScouterLensShape` becomes one function of `(facet, sweep, aspect)`; the reticle, gauge
and scan lines read their own knobs; `accent` is the ONE small per-patron flourish (the
only place a bespoke path appears, and it's a ~10-line glyph). Coherence is guaranteed
*by construction* — every lens is literally the same shape function at different
settings, so they cannot drift into different design languages.

Effort drops from ~42 variants to **one shape + seven number tuples + five small accent
glyphs**, and tuning becomes a slider session in the Scanner Lab rather than a redraw.

Suggested starting tuples (tune in the Lab, don't trust these):

| Patron | facet | sweep | aspect | frame | ticks | scan° | accent |
|---|---|---|---|---|---|---|---|
| Vego | 0.85 | 0.10 | 1.00 | 1.0 | 1.0 | 0 | chevrons |
| Gosi | 0.15 | 0.00 | 1.00 | 0.9 | 0.8 | 0 | ring |
| Barok | 0.60 | 0.00 | 1.25 | 1.4 | 0.6 | 0 | none |
| Nyra | 0.35 | 0.00 | 0.95 | 1.1 | 1.0 | 0 | pillars |
| Torren | 1.00 | 0.00 | 0.90 | 0.8 | 1.3 | 0 | crosshair |
| Luma | 0.20 | 0.00 | 1.10 | 0.9 | 1.2 | 0 | none |
| Zyn | 0.70 | 0.35 | 1.00 | 0.9 | 1.0 | 8 | chevrons |

### Engineering

- `ScouterSkin` as above + `skin(for: CharacterKey)`; `ScouterLens`
  (Sett/Theme/TimeChamberKit.swift) gains `var skin: ScouterSkin = .vego`. Crack layer,
  sweep and charge logic are untouched.
- `SetPlayerView` passes `skin(for: activeCharacter)` (it already reads
  `\.activeSettCharacter`).
- **Scanner Lab**: a DEBUG surface (like IconLab) rendering all 7 skins × 4 tiers in a
  grid, plus live sliders for the seven knobs and a `SETT_DEBUG_SCANNERSKIN` override.
  This is the eyeball gate AND the tuning tool — with parameters, the Lab does the design
  work instead of a redraw cycle.
- Reduce Motion: no new animation; skins are static geometry. Perf: shapes are cheap; no
  `repeatForever` anywhere (CPU-trap law).
- Rollout (**decided**): the skin **auto-follows the active patron**, always. No "Classic"
  toggle — the patron choice IS the style choice.

### Image generation's role

Concept sheets only, never shipped assets (the lens is live vector: gauge fill, cracks,
tier tint). Under the parametric approach the brief also changes: ask for **one lens drawn
at the extremes of each knob** (round↔faceted, narrow↔wide, upright↔swept) rather than
seven finished designs — the goal is to art-direct the *parameter space*, then dial the
seven patrons inside it in the Lab.

### Build order for this plan

1. **Badge halo + frame etchings** (S–M) — Power hero, high visibility, zero risk to the
   scouter. Ship and judge.
2. **Parametric scouter** (M) — shape function + Lab + tuples. Gate on the Lab grid: if
   the seven don't read as one family at 4 tiers, tune knobs, don't add paths.

### Badges woven in (decided: Halo + Etchings; mastery cut)

- **A · Badge halo (decided — Borja's design).** No equip step, no signet picker:
  ALL earned badges orbit the selected patron's portrait on the **Power hero** —
  one slot per badge in a ring just outside the avatar's tier ring.
  - **Geometry:** small sigil medallions (~20pt at the 132pt hero) evenly spaced on
    the orbit circle, starting at 12 o'clock, clockwise. Each medallion = the
    `Badge_<key>` art clipped in a circle with a hairline rarity-tinted border
    (iron/steel/gold/prismatic — the existing ladder, miniaturized).
  - **Ordering:** rarity descending, then earned date — the legendaries flank the
    crown of the ring.
  - **Overflow:** the ring fits ~12 medallions legibly. With more earned, show the
    top 11 by that ordering + a 12th "+n" pip; tapping any medallion (or the pip)
    opens the Trophy Case. (22 earnable today, so overflow is reachable — design it
    from day one.)
  - **Motion:** static ring; one-shot staggered fade/scale-in on hero appear
    (Reduce Motion: no stagger). NO orbit rotation — repeatForever is banned
    (CPU-trap law), and a spinning halo would fight the odometer anyway.
  - **Where:** Power hero only. The Home/lineup avatars (34–56pt) are too small —
    the halo would read as noise there.
  - Effort: S–M.
- **B · Frame etchings (decided).** Each earned badge etches a small notch into the
  scouter's lower rail — the instrument accumulates your history (cap ~12, iron
  ink, pure subtlety). Effort: S.
- **C · Domain mastery — CUT.** Unclear how it would read/work; not pursuing.

Effort overall: **M** (7 path builders + lens refactor + Scanner Lab), plus S–M for
halo + etchings.

---

## Plan 2 · Supersets

### The training-science questions, answered

**Q: Should the burnout movement's sets count toward weekly volume?**
**Yes — full credit, no engine change.** A set taken to/near failure is the canonical
"hard set" regardless of pre-fatigue; the volume-landmark literature counts them.
`WeeklyHardSets` already excludes only warmups. Tonnage-based metrics naturally record
the lighter loads — that's honest, not a bug. (The secondary-muscle 0.5 credit is for
*secondary* muscles of a compound; superset movement B is a *primary* movement for its
muscle, so full credit is consistent.)

**Q: The dwindle — primary goes up, burnout movement goes down.**
Comparisons in sett are **slot-based per exercise** (this set vs the same exercise's
reference last time). Once a pairing is stable, that's fatigued-vs-fatigued — a fair
fight, and the drop-off mostly disappears from the deltas. The primary movement
carries the strength story (PL's strength component takes best e1RM per bucket, so
the fatigued movement can't drag PL down).

The ONE real problem is the **transition week**: the first time Leg Extension → Sissy
Squat becomes a superset, sissy squats compare against *fresh-state* history and read
as a big red drop. Fix: when the current set's superset-context differs from its
reference's context (paired now / unpaired then, or vice versa), classify the readback
as `.baseline` — "CALIBRATION — new pairing" — not `.dropped`. After one session the
references are context-matched and everything is fair forever.

Verdict: your instinct is right — no volume-counting issues, primary captures gains,
and with the transition-week guard the progress system stays trustworthy.

### Model

- `supersetGroupRaw: String? = nil` (UUID string) on **RoutineExercise** and
  **WorkoutExercise** (migration-safe nil default, same pattern as
  `secondaryMuscleRaw`). Adjacent exercises sharing an ID form one superset (model
  supports 2+; UI targets pairs). Snapshot routine → workout at `start(routine:)`.
  `SetEntry` untouched.

### Routine editor

- "Link with next" action (chain glyph) on an exercise row → the pair renders as one
  bracketed block with a SUPERSET eyebrow.
- The pair **moves/deletes as a unit** (drag keeps adjacency).
- Linking syncs `plannedSetCount` initially (editable per movement after); one rest
  value governs the pair (rest fires after each round, not between A and B).

### Session — scanner (SetPlayerView)

The signature beat: **round-based traversal**.

- A₁ → log → **no rest** → "SUPERSET ▸" hand-off interstitial (next movement name +
  ghost weight/reps, ~1s) → B₁ → log → **pair rest** → A₂ → …
- Header shows the chain glyph + `ROUND k/n` alongside the existing SET counter.
- Unequal set counts: rounds pair while both movements have sets left; the longer
  movement's remaining sets behave normally (with rest).
- Mid-session deletion of one member unlinks gracefully (group of 1 = normal).

### Session — list/overview + history

- Overview: the pair renders bracketed as one card, rounds interleaved
  (A1/B1 · A2/B2 …), the rest strip only after each B row. Logging stays tap-any-set.
- Reorder in overview moves the pair as a unit.
- WorkoutDetailView (history): same bracket + chain glyph so past supersets read.

### Readback + voice

- Context-mismatch ⇒ `.baseline` (above).
- New scanner message pool for an in-superset decline on B: exhaustion-protocol
  flavor ("The tank was already empty. Logged."), never the cold OUTPUT DOWN.

### Explicitly unchanged

`WeeklyHardSets`, volume landmarks, plan projections (`plannedSetCount` per exercise
is still the truth), PL/strength scoring, PR verification (a fatigued set simply
won't PR — fine).

### Phasing (decided)

- **v1 (L):** routine-defined PAIRS only, ONE rest value per pair (fires after each
  round) + scanner traversal + overview/history brackets + baseline guard.
- **v2:** ad-hoc mid-session linking in quick start; 3+-movement giant sets in UI
  (the model's group ID already supports them).

---

## Plan 3 · Home "Scouter Reading" hero

### Vision

The POWER tile stops being a number-in-a-box and becomes **the scanner actively
reading you** — the DBZ beat, abstracted:

- The gold numeral sits inside light scouter chrome: corner reticle brackets, a thin
  cyan rim, whisper-level scan lines. Gold stays the number's alone (color law).
- Beneath it, a **micro tick-gauge**: fill = `UserForm.progress` toward the next
  form, with a ceiling notch at the next form's floor — the Power tab's ki gauge
  in miniature, on the front door.
- **Boot beat, once per session** (the Fusion boot flag already exists): the digits
  run the deterministic acquisition scramble (same technique as SetPlayerView's
  `scanned`) → settle to the true PL → the LOCK caption blinks once to
  "SCAN COMPLETE". Reduce Motion: static settle, no scramble.
- ~~The character is the scan subject~~ — **REVISED, see below.**
- Bottom status line: one patron voice line (existing per-patron pools).

### Constraints (hard-won)

- No `repeatForever` anything; the boot TimelineView mounts only during the ~1.2s
  boot then unmounts (CPU-trap law: never-unmounted bursts pin cores).
- Tile height ≈ current so the band + corridor road layout doesn't churn.
- Crimson never appears here; chrome is cyan; gold = the numeral only.

### Reuse

`ScouterLensShape` / `CornerReticle` (TimeChamberKit), the scramble from
SetPlayerView, `UserForm.progress`, `CharacterAvatarView`. If Plan 1 lands first,
the home chrome inherits the patron's skin geometry automatically — the two plans
compound.

### Variant B (bigger swing, later)

A full-width "scan strip": the sweep crosses the avatar and *emits* the number
odometer-style. More drama, more layout churn — build v1 first, judge in hand.

### REVISED (Jul 23 audit): fix the premise, then probe before building

**① The narrative was backwards.** The original had the scanner *reading the patron* and
somehow outputting *your* number — muddled. **Invert it: the patron is the one holding the
scouter, and they are reading YOU.** The portrait sits at the tile's edge looking in at
your numeral; the scouter chrome frames the number, not the patron. The voice line below
becomes *their reaction to your reading*, which is exactly the cast's role and matches the
patron-voice system already shipped in the workout. Same art, same chrome, coherent story.

**② Tie the ceremony to a CHANGE, not to app-open.** A once-per-session boot scramble
fires whether or not anything happened — so the drama is spent on a number the user
already knows, and it's machinery running on every launch. Instead: **the scanner performs
its readout when your PL actually moved since you last looked.** The state already exists
(`lastViewedPowerLevel`, the same value driving the Power tab's odometer roll). Quiet tile
normally; a real readout when there's news. Cheaper, honest, and it makes the animation
mean something.

**③ Make the voice line responsive, not decorative.** "Rotating daily" is noise. Pick the
line from actual state — PL climbed, PL slipped, streak at risk, rest day, first session
back — using the existing per-patron pools. Then the patron is reacting to your training
rather than reciting.

**④ Probe with a still image before rebuilding the tile.** Fusion was chosen from five
*built* concepts only weeks ago; this is the sixth pass at the same surface. Mock the
scouter hero as a static SwiftUI preview screenshot and put it beside Fusion's current
tile. **If it doesn't clearly beat Fusion as a still, it won't in motion either** — motion
is a multiplier on a good composition, not a rescue for a mediocre one. That's a
30-minute gate on an M-sized rebuild, and it's the cheap version of the process that
picked Fusion.

Only after the still wins: build v1 with STREAK/WEEK side tiles untouched, screenshot on
device, judge, iterate or revert.

Effort: **M-small** (one tile rebuild + change-triggered readout), plus a ~30-min mock gate.

---

## Plan 4 · Badge catalog redesign (22 → 31, relative thresholds)

> Revised Jul 23 after an adversarial audit of the first (33-badge) draft and a
> round of owner feedback. The audit killed that draft: 5 of its 8 legendaries were
> the same "N consecutive weeks" badge, two more were reprints routing through an
> existing evaluator, and its flagship PL badge was farmable in one session. This
> section supersedes it entirely.

### The governing principle

**Every badge measures the user against their OWN body, history, or plan — never a
universal constant.** Absolute numbers (400k lb/month, 1M lb lifetime, 20k lb/session,
2× bodyweight on a named lift) all favour big, strong, high-volume lifters. A 130 lb
lifter training 3×/week and a 220 lb lifter training 6×/week must be able to earn the
same badge in comparable time.

**One deliberate exception: Power-Level badges** (Scanner-Breaker + the two rival
badges). PL is the app's absolute yardstick by design.

Corollary that resolves most of the catalog: **set counts and variety counts are
already body-neutral** — a 130 lb and a 220 lb lifter both do 10–20 sets of chest,
both can try 20 exercises. It is POUNDS that discriminate. So tonnage badges become
*beat your own record*, never *hit this number*.

Every relative badge carries a **history gate**, because a purely relative rule is
trivially earned in month 1 (your first month IS your best month).

### Why the catalog changed at all

The live 22-badge catalog is lopsided: Vego holds 7 while Torren and Luma hold 1
each — which also breaks **patron awakening pacing** (awakening Torren requires his
only badge: TEN completed goals; Luma needs a full 7h-sleep week). Every patron now
gets a complete bronze → silver → gold → legendary ladder: an early awakening path
and exactly one legendary. Vego stays deepest (protagonist + the rival pair).

Raw material: the engine still contains **dormant evaluators** from the old-roster
prune (`goal_getter`, `marksman`, `momentum`, `return_to_form`, `walking_legend`,
`by_the_book`, `lab_partner`, `well_rested`, `chamber_regular`) — reactivating one is
a config entry + partition + art + hint.

### Key decisions

- **Scanner-Breaker → GOLD, stays at 9,000.** The meme number is sacred, but the math
  showed it's a ~3-month badge: the consistency multiplier alone (+5%/wk, cap +50% at
  10 wks) carries a mid-intermediate to ~10,900 by week 10.
- **"Off the Scale" (PL > 12,000) CUT.** It routed through the *same* `scannerBreaker`
  evaluator as the gold — one badge printed twice — and was farmable in a single
  session: a never-logged exercise verifies immediately (`processExerciseDay`
  bootstrap), lower body is one bucket taking the MAX, so 3×900×8 on an untouched leg
  press adds ~772 lb of Strength Score = **+4,635 PL in one afternoon**.
- **Relative strength replaces named lifts.** "Twice your bodyweight on squat or
  deadlift" is equipment-specific. Replaced by **Power-to-Weight**: combined Strength
  Score ÷ bodyweight. Any exercise fills a bucket, so nothing is named. Measured
  ratios: novice ~3.7–4.1×, intermediate ~5.8–7.1×, advanced ~8.1× ⇒ **7× = gold**.
  Guard: bodyweight-equipment lifts already fold bodyweight into effective load
  (`LoadMath`), which is honest here (a pull-up IS your bodyweight) but must not be
  double-counted; and a nil bodyweight cannot qualify (never fall back to the default).
- **Barok moves from pounds to personal records.** Lifetime/session tonnage in pounds
  is the least body-neutral metric in the app. Million-Pound Club leaves the ladder and
  becomes a **career odometer pin** (the prestige ×N system already handles it).
- **Zyn drops the absence requirement entirely.** The old design required a ≥21-day
  layoff, which means *you had to be inconsistent to unlock the comeback patron* — a
  perverse incentive in a fitness app. A ≥7-day gate doesn't fix it either: the
  engine's own `isRested` treats a **2–15 day** gap as healthy rest (and Luma's Surge
  Rider rewards exactly that), and since nearly everyone takes a week off, it made
  Zyn's ladder a re-skin of Nyra's. **Reframed: Zyn is about rebounding from a DIP**,
  measurable in the user's own data at any scale. Consistent lifters dip too (a hard
  deload, a cut, one rough week), so everyone can earn it.
- **Luma never depends on training phase.** "Recomp" (a PR while cutting) is cut.
  Exactly ONE Luma badge depends on sleep logging; the rest read rest-day rhythm and
  the user's own volume patterns.
- **Dawn Patrol + Midnight Oil CUT** — they reward circumstance (when you train),
  not achievement.
- **Rival badges get PL floors.** Vexeth opens at PL 3,000 while a mid-intermediate's
  *week-one* PL is ~7,267 — so Rival Slayer and Singularity Witnessed fired almost
  immediately for anyone experienced, and stalled for a year for a novice. They now
  require a PL floor as well as the form, and Singularity re-points to the genuine
  climax (forcing a **rebirth**), which previously awarded nothing.
- Badges are PERMANENT (locked earlier), so retiers/retunes can never revoke.

### The catalog (31)

"Tracked groups" = the volume groups the user hasn't muted (see *Muscle-group
opt-out* below). "On-plan week" = qualifying days ≥ planned days, where the plan
resolves: active frequency goal → else scheduled routine weekdays → else 3.

**VEGO — PRs, relative strength, the rival (7)** · *feels like: beat your own ceiling*
| Tier | Badge | How to earn | History gate | Status |
|---|---|---|---|---|
| Bronze | New Ceiling | your 1st verified PR | PR pipeline needs 3 prior days on the lift | KEEP |
| Silver | Limit Break | your 10th verified PR (prestige ×N per 10) | — | KEEP |
| Silver | Triple Threat | verified PRs in 3 different muscle groups inside one ISO week | — | KEEP |
| Gold | Scanner-Breaker | Power Level > 9,000 | **≥8 weeks logged** | RETIER (was legendary) |
| Gold | **Power-to-Weight** | combined Strength Score (6 buckets) ≥ **7× your bodyweight** | **≥8 weeks logged** + a logged bodyweight | **NEW** |
| Gold | Rival Slayer | drive Vexeth past form 2 **AND** PL ≥ 6,000 | **≥8 weeks logged** | RETUNE (+PL floor) |
| Legendary | Singularity Witnessed | **force a rival rebirth** (cycle ≥ 1) **AND** PL ≥ 9,000 | **≥8 weeks logged** | RE-POINT (key/art kept) |

**BAROK — tonnage, against your own records (4)** · *feels like: outlift your past self*
| Tier | Badge | How to earn | History gate | Status |
|---|---|---|---|---|
| Bronze | **Heavy Day** | a session whose tonnage is your best ever | ≥10 prior sessions | **NEW** (replaces Hundred Grand) |
| Silver | **Peak Week** | an ISO week ≥ **1.25×** your trailing-12-week median week | ≥8 weeks logged | **NEW** (replaces Twenty-Ton Day) |
| Gold | In the Zone | one ISO week with every **tracked** group inside its `[floor…ceiling]` band | — | KEEP (+ opt-out aware) |
| Legendary | **Atlas Month** | your **biggest-ever 28-day tonnage window**, with **no tracked group over its ceiling** in any week of it | ≥16 weeks logged | **NEW** (replaces Ten Million) |

Million-Pound Club leaves the ladder → **career odometer pin** (prestige ×N).
Atlas Month's ceiling clause is the design: brute-forcing with junk sets disqualifies,
so you must add *load*, not sets.

**NYRA — the unbroken line (4)** · *feels like: never miss*
| Tier | Badge | How to earn | History gate | Status |
|---|---|---|---|---|
| Bronze | Ignition | your 1st qualifying workout | — | KEEP |
| Silver | Steady Flame | 4 straight on-plan weeks | — | RETUNE + retier (was bronze) |
| Gold | Chamber Resident | one week where you **hit your plan** and **every session is net-positive** | — | RE-POINT (was a 12-wk streak) |
| Legendary | **Eternal Flame** | a **26-week shielded streak** — the exact flame Home already displays | — | REPLACE (key `unbroken_year` kept) |

Keying the legendary to `StreakEngine.streakState` means the trophy and the flame on
Home can never disagree (badge week-runs hard-reset; the displayed streak spends a
shield and survives — they contradicted each other in the old draft).

**TORREN — the called shot (4)** · *feels like: predict it, then do it*
| Tier | Badge | How to earn | History gate | Status |
|---|---|---|---|---|
| Bronze | Goal Getter | complete your 1st goal | — | REACTIVATE |
| Silver | Marksman | complete your 1st PR-target goal | — | REACTIVATE |
| Gold | Serial Achiever | 10 completed goals | — | KEEP |
| Legendary | **Called Shot** | **5** completed PR-target goals, each whose target was **above** your verified best on that lift *when you set it*, spanning ≥3 strength buckets | — | **NEW** (replaces The Regimen) |

The above-your-best guard is load-bearing — without it the badge rewards sandbagging.
An earlier **+5% margin was cut**: it's a rounding error for a novice and a year's work
for an advanced lifter, so it made one badge mean two different things.

**LUMA — recovery & data (4, one sleep badge)** · *feels like: recover on purpose*
| Tier | Badge | How to earn | History gate | Status |
|---|---|---|---|---|
| Bronze | **Surge Rider** | 5 rested-surge sessions (trained fresh after a full rest day) | — | **NEW** (retier: plan's silver → bronze) |
| Silver | **Deload Discipline** | after ≥3 straight weeks at/above your median volume, take a week ≤**60%** of median, then return to ≥median within 2 weeks | ≥8 weeks logged | **NEW** (replaces Recomp) |
| Gold | Recovery Protocol | a 3-training-day week where every night logged 7+ h sleep | — | KEEP — the ONE sleep badge |
| Legendary | **The Rested Edge** | for **every tracked group**, at least one verified PR that landed on a **rested-surge session** — no time limit | — | **NEW** (replaces Equilibrium) |

Surge Rider gives Luma a real first-month awakening path that needs no wearable — today
her only path is a full 7h-sleep week. The legendary turns the app's existing rest
mechanic into a crown; its verb is *scheduling*, which nothing else in the roster shares.

**GOSI — the whole map, practiced (4)** · *feels like: leave nothing untrained*
| Tier | Badge | How to earn | History gate | Status |
|---|---|---|---|---|
| Bronze | Explorer | 20 distinct exercises logged (prestige ×N) | — | KEEP |
| Silver | Perfect Form | a session of 4+ exercises where **every** one is net-positive | — | MOVE Vego→Gosi, retier gold→silver |
| Gold | Full Arsenal | **every tracked group** trained within 7 days | — | RETUNE (was 6 buckets) |
| Legendary | **Bottomless** | a verified **PR on 25 distinct exercises**, collectively covering **every tracked group** | — | **NEW** (replaces Omnivore) |

Full Arsenal moves from the 6 buckets to the user's own list: keyed to buckets, ONE leg
exercise satisfied four muscle groups, so any PPL split cleared it automatically.

Bottomless requires **PRs, not visits**. The earlier "40 exercises × 3 days each" version
was slow rather than hard (≈120 exercise-days ≈ 6 weeks if chased, 1–2 years if not) and
it actively rewarded bad training — constant novelty over progressive overload. Keying it
to PRs fixes both: a first-exposure set **cannot** fire a PR (the pipeline needs 3+ prior
distinct days on that lift), so trying new things earns nothing; you must come back and
get *stronger* at 25 movements. The ≥3-days clause becomes free — the PR pipeline already
enforces it. Counts of variety are body-neutral, so this one stays a fixed count.

**ZYN — the rebound (4)** · *feels like: fall, then come back higher*
| Tier | Badge | How to earn | History gate | Status |
|---|---|---|---|---|
| Bronze | **Bounce Back** | any week under your plan → the **next** week is on-plan **and** net-positive | — | **NEW** (replaces gap-gated Reforged) |
| Silver | Momentum | 5 straight net-positive sessions of the same routine | — | REACTIVATE + retier (bronze→silver: 5 straight improving sessions is genuinely hard once gains slow) |
| Gold | **Second Wind** | your PL falls ≥**5%** off a peak → climb back **above** that peak | ≥8 weeks logged | **NEW** (replaces gap-gated Return to Form) |
| Legendary | **Phoenix** | your PL falls ≥**10%** off an all-time peak → **exceed** that peak | ≥12 weeks logged | **NEW criteria** (name/art kept) |

No gaps, no deadlines, no penalty for consistency. Nyra *accumulates*; Zyn *recovers* —
the two ladders can no longer be confused. Phoenix can't be farmed by taking time off:
after a month away WVL zeroes and CM resets, so a PL-10,375 lifter falls to ~4,800 and
CM alone needs 10 qualifying weeks to re-cap. Deliberately taking the dip is never
net-positive.

Tier totals: **7 bronze** (one per patron — every patron awakenable early),
**8 silver**, **9 gold**, **7 legendary** (exactly one each), and the seven legendaries
are seven different verbs: force a rebirth / outlift your past self / hold the flame /
call the shot / convert rest into strength / map the whole gym / rebuild past your peak.

### Advanced-lifter calibration (the second audit)

Profile: 5+ years training, ~1,600–1,800 lb combined e1RM, PRs 2–4×/year *per lift*,
stable bodyweight, trains near MRV, deloads regularly.

**The failure mode this exposed: the catalog was INVERTED for advanced lifters.** The
absolute (PL) badges land in week one — Strength Score 1,800 gives 4×1,800 = 7,200 PL
before volume even counts — while several relative badges get *harder the more advanced
you are*, because "beat your own record" approaches impossible near your ceiling. Seven
adjustments, all applied above:

| # | Problem | Fix |
|---|---|---|
| 1 | Chamber Resident's "**beat** your plan" meant train MORE than planned — punishes ambitious plans (6-day plan needs 7) and rewards overtraining in the same app where Luma preaches recovery | "**hit** your plan, every session net-positive" — quality, not quantity; plan-size neutral |
| 2 | Atlas Month self-contradicted: someone already at MRV **cannot** add 50% volume while staying under every recovery ceiling — the two clauses fought | your **biggest-ever** 28-day window (a record, not a multiple), ceiling clause kept |
| 3 | The Rested Edge wanted 6 PRs in 90 days from someone who PRs 2–4×/year per lift — effectively unearnable | **rolling window removed entirely**: for every tracked group, at least one lifetime PR off a rest day |
| 4 | Called Shot's +5% margin is a rounding error for a novice and a year's work for an advanced lifter — one badge meaning two things | margin drops to **"above your current best"**; the anti-sandbagging guard still holds |
| 5 | Phoenix's −15% dip **never happens** to a hyper-consistent lifter — ironic, since dropping the layoff gate was meant to protect exactly them | **−10%**, which any real deload or vacation triggers |
| 6 | Momentum (5 straight net-positive sessions) is hard once gains slow — mis-tiered as bronze | Momentum → **silver**, Bounce Back → **bronze** |
| 7 | Four golds landing in an advanced lifter's first month cheapens the shelf | **≥8-week history gate** on Scanner-Breaker, Power-to-Weight, Rival Slayer, Singularity Witnessed — still earned on merit, just not on day three, and the app learns your numbers first |

Deliberately NOT "fixed": Eternal Flame (26 wks) and Bottomless (variety) are
level-independent by design — elapsed time and curiosity don't care how strong you are,
which is exactly why they're good anchors.

### Your training groups (replaces the earlier "mute" design)

**One user-owned list is the primary concept: "the muscle groups I train."** Default =
all 10; configurable in Settings. Every coverage badge derives from THAT list. There is
no second "muted" concept layered on top — an earlier draft did that and produced an
incoherence (you could mute all four lower-body groups yet Full Arsenal still demanded
legs, because it keyed off the strength buckets).

- **Storage:** `trackedMuscleGroups: Set<Muscle>` in user settings (rawValue array),
  defaulting to `Muscle.volumeGroups` (all 10).
- **UI:** a checklist under Settings → Volume ("Which muscle groups do you train?"),
  plus long-press any row on the volume card → "Stop tracking calves".
- **Badges derive from it:** In the Zone, Atlas Month, Bottomless, **Full Arsenal** and
  **The Rested Edge** all read the user's list. This makes Full Arsenal meaningfully
  harder and more honest — keyed to the 6 buckets, ONE leg exercise satisfied four
  muscle groups, so any PPL split cleared it automatically.
- **Engine:** `trackedMuscleGroups` enters `ProgressionInput` exactly like
  `highestSeenRivalForm` did. One field; every coverage evaluator reads it. Simpler than
  the dual-taxonomy version it replaces.
- **Honesty rule:** an untracked group leaves the grid and the "N of M in the growth
  zone" denominator — but if it still holds logged sets, it renders greyed below a
  "NOT TRACKED" divider. The card never hides work the user actually did.
- **Effective volume:** In the Zone and the volume card both read `byMuscleTotal`
  (primary 1.0 + secondary 0.5) so they cannot disagree. Coverage badges require a
  **primary** set — a squat's glute credit doesn't count as "you trained glutes".

**The one thing the user CANNOT reconfigure: the 6 strength buckets that feed Strength
Score and Power Level** (chest / back / shoulders / biceps / triceps / lower-body-merged;
core and other score nothing). Two reasons: PL is the app's one absolute yardstick — the
deliberate exception to the relativity principle — so if buckets were user-editable a
lifter tracking 4 groups would sum fewer buckets, sit at a systematically lower PL, and
could never reach 9,000, making Scanner-Breaker and Vexeth's fixed opening PL meaningless.
And the merged lower-body bucket is precisely what made the legs-split migration unable to
move anyone's PL — user-editing it reintroduces the bug it was built to prevent.
UI copy, one line: *"Your groups shape your volume tracking and your badges. Power Level
always measures all six training areas."*

**Guards (about timing and honesty, not taxonomy):**
- **Stability gate — the real anti-farm rule.** A group counts as untracked only if it
  has been untracked for **≥4 weeks** AND has **no logged primary sets in the window
  being evaluated**. Kills configure → collect → revert (badges are permanent and
  recomputed from full history against CURRENT settings, so one toggle would otherwise
  grant forever), and you can never hide work you actually did.
- **Floor:** at least **6 groups**, and the list must include ≥1 push, ≥1 pull and ≥1
  lower-body group. Stops "I train chest only" from sweeping every completeness badge.
- **Snapshot + display:** the grant records how many groups were tracked; the trophy
  case reads "In the Zone · 7 groups", so a full-coverage earn visibly outranks a
  narrowed one.

**No custom groups.** Users choose FROM the 10; they can't invent new ones (e.g. "arms").
The volume landmarks are per-muscle research values — there is no evidence-based band for
a made-up group — and all 81 catalog exercises are tagged to the existing 10.

### Badge progress

- **A progress ring around the sealed medallion — arc only, no numbers, no criteria.**
  The user sees they're close without learning what it is; past 50% the cryptic hint
  gains a "CLOSE" line. Full reveal on earning, exactly as today. This preserves the
  trophy case's mystery while answering "how far am I?".
- **Engine:** an optional `progress(for def:) -> BadgeProgress?` returning a 0…1
  fraction (+ an optional label used only after earning). Implemented ONLY for the ~15
  badges where it's honest and cheap — counters, thresholds, streaks.
- **One-shot feats return nil and show NO ring** (Perfect Form, In the Zone, Heavy Day,
  Chamber Resident). They're binary; a fake 40% would be a lie.
- **Also:** a "CLOSEST TO EARNING" strip on the Power tab (top 3 in progress).
- **Moving targets:** relative badges (Peak Week, Atlas Month, Second Wind) compare
  against a median that rises, so progress can go DOWN. Ring only, never "7/10", and
  never animate backwards — just re-render.
- Respect the CPU-trap rules: no `repeatForever`, no per-frame recomputation across a
  30-tile grid; compute once per recompute and cache.

### Badge art (image generation) — WRITTEN, not yet run

All prompts are already committed into `tools/gen_exercise_art.py` as
**`BADGE_PROMPTS_V3`**, behind a new `badges3` mode. Nothing has been generated yet.

**Pipeline (unchanged from the shipped waves):**
```
python3 tools/gen_exercise_art.py badge3-probe   # 5 keys: eyeball the rarity cues first
python3 tools/gen_exercise_art.py badges3        # the full 21-sigil wave
ART_SRC=tools/exercise-art python3 tools/prep_art_assets.py   # flatten -> 1254x1254 -> xcassets
```
`ART_API_KEY` + `ART_MODEL` (default `gemini-2.5-flash-image`) drive generation; output
lands in `tools/exercise-art/`, then `prep_art_assets.py` flattens each onto the required
`#0A0D12` full-bleed background at 1254×1254 and writes it into the catalog under its
`Badge_<key>` name.

**Style is locked by `SIGIL_BASE`** — square 1:1, full-bleed `#0a0d12`, ONE centered
heraldic emblem in molten gold `#FFD60A` with a thin cyan `#64D2FF` rim, cel-shaded,
engraved relief, legible at 40×40, no text/digits/faces/frames. Each prompt only supplies
the subject line, in the established voice: *"Name, RARITY rarity with PATRON as tonal
patron: <symbol> …"*.

**Rarity cue contract** (kept identical to the shipped set so the family doesn't drift):

| Rarity | Frame language in the prompt |
|---|---|
| Bronze | *(none — plain gold emblem)* |
| Silver | "restrained brushed-steel and silver internal relief cues, never an outer app-icon frame" |
| Gold | *(none — plain molten gold)* |
| Legendary | "a contained prismatic edge accent" |

Exact counts are load-bearing and written in caps ("EXACTLY FIVE", "EXACTLY TWENTY-EIGHT")
— the model silently drops them otherwise, and several of these badges *are* their count.

**The wave: 21 sigils = 15 new + 6 regenerations.**

| New (15) | Patron · tier | Symbol |
|---|---|---|
| `Badge_power_to_weight` | Vego · gold | balance-scale, the small human pictogram outweighing a plate tower |
| `Badge_heavy_day` | Barok · bronze | bowing barbell across a summit peak with a record-flag |
| `Badge_peak_week` | Barok · silver | seven columns, the centre one towering |
| `Badge_atlas_month` | Barok · legendary | titan hoisting a 28-segment ring, every segment intact |
| `Badge_goal_getter` | Torren · bronze | one arrow dead centre in a target |
| `Badge_marksman` | Torren · silver | arrow splitting a ceiling-bar at the bullseye |
| `Badge_called_shot` | Torren · legendary | five arrows, five bullseyes, one arc |
| `Badge_surge_rider` | Luma · bronze | cresting wave rising from a resting crescent |
| `Badge_deload_discipline` | Luma · silver | five columns, the middle one deliberately short, crescent above |
| `Badge_rested_edge` | Luma · legendary | blade honed on a crescent whetstone, six struck sparks |
| `Badge_bottomless` | Gosi · legendary | well-mouth from above, endless rings, implement crown |
| `Badge_bounce_back` | Zyn · bronze | a sharp V — plunge then rebound higher |
| `Badge_momentum` | Zyn · silver | five ascending chevrons |
| `Badge_second_wind` | Zyn · gold | curve dipping under a high-water line then reigniting above it |
| `Badge_phoenix` | Zyn · legendary | phoenix breaking up through a former-peak line |

| Regenerate (6) | Why the shipped art now lies |
|---|---|
| `Badge_chamber_resident` | shows twelve streak ticks; the badge is now **one perfect week** → seven lit segments |
| `Badge_unbroken_year` | shows a 52-tick year-wheel; now **Eternal Flame, 26-week shielded** → 26 ticks + shield |
| `Badge_steady_flame` | tier moved bronze → **silver** — needs the brushed-steel cue (and 4 flames, not 2) |
| `Badge_scanner_breaker` | tier moved legendary → **gold** — must LOSE its prismatic legendary frame |
| `Badge_perfect_form` | moved Vego-gold → **Gosi-silver** — needs the silver cue |
| `Badge_singularity_witness` | re-pointed from "face the final form" to **forcing a rebirth** → a new star igniting through the collapsing ring |

**Retired assets** (badges cut from the catalog — art stays in the repo, unreferenced):
`Badge_dawn_patrol`, `Badge_midnight_oil`, `Badge_ten_million`, `Badge_twenty_ton_day`,
`Badge_reforged`. `Badge_million_pound_club` is **kept** — it becomes the career odometer pin.

**Verification before shipping the wave:** run `badge3-probe` first (one bronze, one
silver, one gold, one legendary, one regen) and check three things — the rarity cue reads
distinctly per tier, the exact counts survived, and each sigil is still legible shrunk to
40×40. Then run the full wave. Budget ~21 generations plus re-rolls.

### Implementation cost map

- **Config-only:** retiers (scanner_breaker legendary→gold, steady_flame bronze→silver,
  perfect_form Vego-gold→Gosi-silver), cuts (dawn_patrol, midnight_oil,
  million_pound_club→odometer), reactivations with evaluators intact (goal_getter,
  marksman, momentum).
- **New evaluators (all small, all reading data the engine already has):**
  Power-to-Weight (SS ÷ bodyweight), Heavy Day / Peak Week / Atlas Month (own-record
  and rolling-median tonnage), Chamber Resident (re-point), Eternal Flame (call
  `StreakEngine.streakState`), Called Shot (goal targets vs best-at-creation),
  Surge Rider + Deload Discipline + The Rested Edge (surge flags + own-median volume),
  Bottomless (exercise×day coverage), Bounce Back / Second Wind / Phoenix (PL drawdown
  vs peak).
- **Input threading:** `trackedMuscleGroups` and `rivalCyclesCompleted` onto
  `ProgressionInput` (same one-field pattern as `highestSeenRivalForm`); `plBreakdowns`
  handed to the BadgeEvaluator (already built in lockstep, just never passed) for the
  Zyn drawdown badges. Bodyweight already reaches the engine via `Workout.bodyweightGrams`.
  **Dropped vs the old draft:** the plan-based on-plan-week helper's routine-schedule
  threading and the BodyweightEntry→ProgressionInput job.
- **Assets + UI:** ~12 new badge arts via the existing image pipeline; cryptic-hint +
  criteria entries in BadgeCaseView for every new/renamed key; the progress ring; the
  muscle-opt-out settings surface; PatronUnlocks partition + canonicalKeys test updated
  in lockstep (the test enforces it).
- **Hygiene:** already-earned awards of CUT keys become orphans the catalog-driven
  trophy case silently hides — acceptable pre-release; optional one-shot cleanup
  hard-deletes them. Demo seed refreshed so the case previews the new roster.
- **Fix in lockstep (cheap, now load-bearing):** rival state lives in `UserDefaults`,
  not SwiftData — an in-flight cycle doesn't survive a device migration, and
  Singularity Witnessed now depends on it. Migrate `sett.rival.*` into SwiftData.

### Caveats accepted

- Muting is retroactive (history is evaluated against CURRENT settings, and permanence
  means edits only ever grant). The ≥6-tracked-groups floor is the mitigation.
- Relative badges compare against the user's own median, which rises over time — so a
  progress ring can move backwards. Presented as an arc, never a fraction.
- Nyra's plan resolves from the current plan, so lowering it can newly grant Steady
  Flame. Accepted: it's the user's own standard, and the gold/legendary rungs no longer
  key off the plan number at all.

Effort: **M** total, and *cheaper* than the 33-badge draft — that draft needed the
plan-based helper, the bodyweight threading, and three streak evaluators; this one
trades them for a set of small self-referential evaluators.

---

## Plan 5 · One-off gym stand-ins (exercise replacement) — **DEMOTE**

> **Audit verdict (Jul 23): this is not a plan, it's a button.** Two findings, both
> verified in code:
>
> **1. The capability already ships.** `WorkoutSessionStore.addExercise(_:)`
> (Sett/App/WorkoutSessionStore.swift:244) already lets a user add any exercise
> mid-session — it even assigns `quickAddTargetSets` so the queue terminates properly —
> and the in-session picker (`RoutineExercisePickerSheet`) is already wired to it. So
> today, in the hotel gym, you add the dumbbell press and skip the barbell row. The
> feature's entire UX contribution is collapsing two taps into one, plus a same-muscle
> filter on a picker that already exists.
>
> **2. The plan's own analysis argues against it.** Nearly all of Plan 5's length is
> spent proving that *nothing needs to change*: volume is muscle-keyed so a same-muscle
> swap is invisible to the landmarks card; Strength Score is bucket-keyed so the original
> still owns its bucket; first-exposure sets can't fire a PR so nothing is cheesed; slot
> readback compares against the substitute's own history. That analysis is correct — and
> it means the `standInForExerciseID` schema field buys only a cosmetic history label.
> A SwiftData migration for a caption is a bad trade.
>
> **What to keep (S, folds into the existing picker):** add a **same-muscle filter** and
> a "recent at this gym" section to `RoutineExercisePickerSheet` when it's opened
> mid-session. That is the actual friction. Everything else — the model field, the
> history badge, the net-chip exclusion — is cut.
>
> **One genuine bug this plan surfaced, worth fixing on its own merits:** a heavy one-off
> on an exercise last trained long ago and much lighter can land >15% above its stale
> verified best and sit quarantined indefinitely, because verification requires a later
> distinct-day session on that same lift. That is a live defect in the PR pipeline today,
> independent of stand-ins. File it separately.
>
> The original plan text is kept below for reference.

### The scenario

Routine says Barbell Bench; the hotel gym has dumbbells. Swap for TODAY only —
the routine template is never touched, next week at home everything is back.

### UX

- In the active session (overview or scanner): "Swap for today" on an exercise →
  picker pre-filtered to the same primary muscle, ideally surfacing exercises
  you've done AT THIS GYM (the location-aware reference system already knows).
- History (WorkoutDetailView) badges the row "stand-in for Barbell Bench".

### Model

- `standInForExerciseID: UUID? = nil` on **WorkoutExercise** (migration-safe nil,
  same pattern as `secondaryMuscleRaw`) — the original exercise this row replaced.
  Session-only; Routine/RoutineExercise untouched.

### How it folds into progress (mostly automatic — verified against the engine)

- **Weekly volume: seamless.** Volume is muscle-keyed, not exercise-keyed — a
  same-muscle substitute fills the same landmark bars (secondary-muscle credit
  included). The strongest continuity story.
- **PL: barely moves.** Strength Score takes best e1RM per BUCKET over 90 days —
  the original exercise still owns its bucket. **Verified in code:** a brand-new
  exercise's first-day sets verify IMMEDIATELY (`processExerciseDay` bootstrap:
  `verifiedBestGrams == 0` ⇒ `verifiedAt = completedAt`), so one-off tonnage counts
  toward PL and Barok badges right away. The provisional quarantine only triggers
  >15% above an EXISTING verified best.
  - Edge: a heavy one-off on an exercise last done long ago and much lighter
    (>15% above the stale best) quarantines until repeated — possibly forever.
    Rare; either accept, or let the stand-in mark relax verification for that day.
- **PRs: protected both ways.** First-exposure sets can't fire PR events
  (`minPriorSessions` gate) — a stand-in can't cheese Vego's ladder, and its own
  honest history starts accruing on its own exercise page.
- **Slot readback: honest.** The substitute compares against its own (gym-aware)
  reference, or reads CALIBRATION when new. The original's reference next week
  simply reaches back to its last real performance — a skipped week breaks nothing.
- **Net-vs-last: roughly fair** (totals-vs-totals; a comparable substitute keeps
  the number sane). Polish option for v2: exclude swapped slots from the net chips
  that session.
- **Badge interactions:** swaps mildly help Gosi (distinct exercises) — fine;
  Momentum's same-routine run survives (routineID unchanged).

### Phasing

- **v1 (S–M):** swap action in session + `standInForExerciseID` + history tag +
  same-muscle picker.
- **v2:** gym-aware picker suggestions; net-chip exclusion; stale-best
  verification relax for marked stand-ins.

---

## Backlog · additional ideas (Jul 23, 2026)

Lighter than Plans 1–5 — captured for prioritization, not yet fully specced. Ranked
by value-for-effort. Recommended next-session pick: **B1 + B2 together** (get data
in and out safely), then Plans 1 → 3.

### B1 · Data export / backup — HIGHEST PRIORITY

The whole training history lives in local SwiftData with **no escape hatch**: a lost
or reset phone erases years of logs. Until backend sync ships this is a real data-
loss risk.

- **v1:** a "Export data" row in Settings → serialize workouts/sets/exercises/
  bodyweight/goals/badges to JSON → share sheet (save to Files, AirDrop, email).
  One `Codable` pass over the SwiftData models + `ShareLink`. Half a day.
- **v2:** CSV for spreadsheet folks; JSON *import* / restore (validate + de-dup by
  id — the models already carry stable UUIDs, so a merge is tractable).
- Effort: **S.** Do this first — cheapest insurance in the app.

### B2 · HealthKit bridge

Three wins in one integration, and it dissolves the "not everyone logs sleep"
problem behind Luma's ladder (Plan 4):

- **Read sleep** — Apple Watch / Whoop / Garmin / Oura all write to Health;
  `HKCategoryType.sleepAnalysis` feeds the existing sleep pipeline (SleepDay), so
  Recovery Protocol / Equilibrium light up with zero manual logging.
- **Read bodyweight** — `HKQuantityType.bodyMass` auto-feeds the Body chart + Field
  Notes from any smart scale.
- **Write workouts** — save finished sessions as `HKWorkout` so sett closes the
  Apple rings (retention hook + credibility).
- Gated behind an explicit permission prompt; manual logging stays as the fallback.
- Effort: **M.** Highest reach on the list.

### B3 · Home-screen widget (WidgetKit)

Streak flame + today's directive + PL, rendered in scouter chrome — the scanner on
your home screen. High-retention iOS real estate; the data is already cached for
the Home tab. Small/medium sizes; deep-links into the app.
- Effort: **M** (a widget extension target + a shared snapshot the app writes).

### ~~B4 · Plate-loading readout~~ · ~~B5 · Warm-up ramp~~ — **CUT (Jul 23)**

Both chopped by the owner. Kept as a one-line record so they aren't re-proposed:
B4 was a plates-per-side readout under the set player's target weight; B5 ghosted
calibration sets (bar×10, 50%×5, 75%×3) ahead of the working sets. Neither is
blocked by anything — they were cut on judgment, not feasibility.

### B6 · Deload advisor (ties three systems together)

When someone sits **past the recovery ceiling** (volume landmarks) for N weeks while
**PL flatlines** — optionally corroborated by poor sleep/readiness — Luma prescribes
a deload week as a Home directive. The anti-burnout counterweight to Vexeth's
pressure; pure synthesis of data that already exists (VolumeLandmarks + PL history +
optional sleep). No new inputs.
- Effort: **M.** Mostly a rule + a directive card + Luma copy.

### B7 · Rest-day Home state

On a no-training day Home still talks like game day. A quiet recovery mode — "rest
is banked · surge arms tomorrow," next planned session, Luma's voice, dimmed chrome —
so the world breathes on off days instead of nagging. Detect via the schedule/plan +
"no qualifying workout today."
- Effort: **S–M** (one conditional Home state; reuses Fusion's tiles).

### B8 · Shareable scan card

A generated image of PL + form + the badge halo for sharing — the app's only viral
surface, and a natural pairing with Plan 1's halo work. Render the scouter card to
a `UIImage` → share sheet.
- Effort: **S** once the halo exists; **M** standalone.

### Cross-cutting note

B1/B2 are "data in and out" plumbing and should precede the cosmetic plans — they
de-risk the whole app (backup) and broaden three Plan-4 badges (HealthKit → sleep).
B6/B7 are the "make the world breathe on rest days" pair and complement the Home
hero (Plan 3). B8 depends on Plan 1's halo, so it can't lead.

**B1 is mis-filed as backlog.** It is not a feature idea — it is an open data-loss
risk. Every workout ever logged lives in local SwiftData with no export and no
backend sync; a lost, reset or restored-wrong phone destroys the entire training
history that every badge, PR and Power Level in this document is computed from.
The rest of the backlog is discretionary; this one is insurance, it is an S, and it
should ship before any of the cosmetic plans.

---

## Decisions (locked Jul 23, 2026)

1. **Scanners auto-follow the active patron.** No Classic toggle.
2. **Badges = halo + etchings.** All earned badges ring the patron portrait on the
   Power hero (one slot each, overflow pip past ~12); each badge also notches the
   scouter rail. Signet-equip concept dropped; domain-mastery (C) cut.
3. **Supersets: pairs only in v1, one rest value per pair** (after each round).
4. **Home hero: build v1 and judge in hand** — no pre-decision; side tiles
   untouched until judged.
5. **Badge catalog 22 → 31, RELATIVE thresholds** (Plan 4, revised after audit):
   every badge measures the user against their own body/history/plan; the ONLY
   absolute exception is Power Level. Full B/S/G/L ladder per patron, exactly one
   legendary each, seven different verbs. Scanner-Breaker gold at 9,000; Off the
   Scale CUT (duplicate evaluator + one-session exploit); relative strength =
   Power-to-Weight at 7× bodyweight (equipment-agnostic); Barok moves to
   personal-record tonnage (Million-Pound Club → career odometer pin); Zyn drops the
   absence gate entirely and becomes rebound-from-a-dip; Luma never depends on
   training phase and has one sleep badge; rival badges gain PL floors and
   Singularity re-points to forcing a rebirth; Dawn Patrol + Midnight Oil cut.
6. **User-configured training groups + badge progress** (Plan 4): ONE user-owned
   list ("the muscle groups I train", default all 10) is the primary concept — every
   coverage badge derives from it, including Full Arsenal and The Rested Edge, which
   move off the 6 strength buckets. The buckets stay fixed for Strength Score / PL
   only, because PL is the app's absolute yardstick. Guards: ≥6 groups (incl. ≥1
   push / pull / lower), a 4-week stability gate + no-logged-sets rule to kill
   configure→collect→revert, and the grant records the group count. No custom groups.
   Badge progress shows as a ring on sealed medallions — arc only, no numbers,
   criteria stay cryptic until earned; one-shot feats show no ring.
6. **Stand-ins are session-only** (Plan 5): `standInForExerciseID` tag, routine
   untouched, same-muscle picker.
