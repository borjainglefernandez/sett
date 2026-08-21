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

## Plan 4 · The Unlock Economy — badges v4.2, Forms, scanners, realms (SUPERSEDES prior Plan 4)

> Full living spec + visuals (keep in sync):
> - Proposal: https://claude.ai/code/artifact/81786c79-58b2-4ea3-8d64-d2145fd2b1eb
> - Master unlock map: https://claude.ai/code/artifact/979d7560-faf7-4da5-b6c4-c4e70b5e8ac8
> - Catalog v5 (96 badges + 32 realm-state prompts + sigil prompts + scouter stages):
>   docs/unlock-catalog-v5-2026-07.md
>   (artifact: https://claude.ai/code/artifact/ddf59a4b-c053-4c63-ae87-5da69b8adf0e)
> - Unlock roadmap (timeline artifact): https://claude.ai/code/artifact/ba59794e-29a1-441d-851d-556321b12596
> - Form art plans (25 portraits, copy-paste prompts): docs/form-art-plans-2026-07.md
>   (artifact: https://claude.ai/code/artifact/a7599897-1f36-4f6e-b99b-dbe4d4bfe2ed)

### The one rule

**A domain's tier = the highest-rarity badge ever earned in it.** Pure function of the
BadgeAward ledger, recomputed like `PatronUnlocks`, retroactive, PERMANENT via
high-water mark (`max(rarityAtGrant, currentRarity)` — hang rarityAtGrant on the
existing `BadgeAward.catalogVersion` with a version→rarity table), and MONOTONE:
a gold lights bronze + silver, so nobody is gated on a skipped rung (this is also
what makes Zyn's miss-a-week Building Charge safely skippable).

### What each tier pays (the Forms ladder — Borja's design)

| Tier | Form | Also unlocks | Pacing |
|---|---|---|---|
| Bronze | Form I (awakening) | patron + voice + THEIR SCANNER CHASSIS (announce it) | < 1 month |
| Silver | Form II portrait | steel chassis accent · patron's scouter READOUT MODULE · epithet | 1–3 months |
| Gold | Form III portrait | gold accent · the patron's DOMAIN REALM | 3–6 months |
| Legendary | FINAL FORM portrait | prismatic accent · realm's ASCENDED overlay · deed-title | ~1 year |

Forms are identity ONLY (portraits/materials/voice) — never stats. PL stays the only
spine. Chassis materials give 8 geometries × 4 materials = 32 scanner looks free.

### The 8th patron: Orin, the Compass ✦ (name LOCKED Jul 28 — bible integration pending)

Fills the one roster gap vs hypertrophy virtues: PHASE DISCIPLINE — judged
phase-agnostically so **no tier ever requires changing your body** (mental-health
law, Borja's constraint): every phase is measured against its OWN promise, maintaining
is a first-class path to Final Form, no badge rewards weight-change magnitude/speed,
the cut trophy (Ceiling Defense) is an opportunistic ALTERNATE gold, and Orin's voice
never mentions the body. Ladder: Baseline (B) → Passage Proven (S) → Held Course (G,
any phase) / Ceiling Defense (G-alt) → Master of Seasons (L). Plumbing: thread
`phaseRaw` into `WorkoutSample`.

### Catalog v4.2 (36 badges: 35 core + 1 alternate, 8 domains)

Baseline v3 keys all survive (art + awards carry over). Key retunes vs shipped v3
(full table with ETAs in the proposal artifact):

- PR REBALANCE: PR events gate ONLY Vego (records) + Torren (called shots).
  `bottomless` → 20 exercises each trained on 8+ distinct days (time-depth);
  `rested_edge` → **Equilibrium**: 26 weeks holding ≥1 rest day AND the plan
  (also kills the bodyweight-core-can't-PR hole).
- Vego: limit_break 10→25 (fix hard-coded ÷10 prestige divisor to read config,
  same for explorer's ÷20); triple_threat → 3 STRENGTH BUCKETS + historyWeeks 10;
  power_to_weight → RELATIVE (+0.75×BW over own 4-week baseline);
  singularity_witness → rebirth + PL 12,000.
- Barok: heavy_day → rolling 12-week best (kills fluke-week tail); atlas_month +
  historyWeeks 40. **atlas_month precise definition (clarified Jul 28):** your
  rolling 28-day tonnage total sets an ALL-TIME personal best, AND no single week
  inside that window exceeds your volume ceiling (VolumeLandmarks weekly ceiling,
  summed over tracked groups) — the biggest month of your life, built sustainably,
  not via one insane week; 40-wk history gate so "biggest ever" compares against a
  real career. Nyra: steady_flame 4→6 wks; chamber_resident → BEAT your plan, all
  net-positive, historyWeeks 16 (was earnable day 7). **chamber_resident precise
  definition (clarified Jul 28):** one week where you complete EVERY session your
  routine schedule planned PLUS ≥1 extra qualifying session (beat the plan =
  over-attend your own promise), and every session that week is net-positive (its
  net-volume delta vs reference sets ≥ 0 — the green arrow; sessions with no
  comparable reference count as neutral, not positive). Torren: anti-farm — goals
  set ABOVE best-at-creation, minimum open durations (7d gold / 14d legendary).
  Gosi: explorer → 15 exercises each trained 2+ days; perfect_form → no
  first-exposures + 6 wks; full_arsenal → 16 lifetime coverage-weeks.
  Zyn: momentum → BRONZE at 4 sessions; bounce_back → SILVER; phoenix → 12% + 32 wks.

### Scanners beyond the cast (feats, not tiers)

Cracked Lens (scanner_breaker — crack layer flag, zero art) · The Relic (all 8
awakened) · The Emperor's Own (2 rival cycles — PURE OBSIDIAN, crimson stays
Vexeth's) · High Orbit (ZENITH — the one PL-gated scanner, keeps the spine buying).

### Realms

8 domain realms (gold): Ember Throne, Atlas Quarry, Clockspire, Rangefinder Plateau,
Stillwater, Arsenal Vault, Ashreturn, the Meridian — each with a legendary ASCENDED
overlay. Specials: Crimson Court (rival cycle 2 — crimson in ART only, needs
sign-off), Shattered Chamber (phoenix), High Orbit (ZENITH), Year One (auto, day 365).
REALM RE-GATE (Borja, Jul 28 — supersedes "11 stay free"): only **5 launch realms
stay free** (Nebula Void, White Void, Volcanic Forge, Storm Realm, Aurora Tundra);
the other six become **journey realms** paid by spines the user already climbs, so
month 1 pays realms too: Verdant Ruin = 7-day streak (~wk 1–2) · Frostforge =
KINDLED PL 2,000 (~wk 1–2) · Dust Barrens = 10 workouts (~wk 3–4) · The Abyss =
ASCENDANT PL 5,000 (~wk 2–mo 2) · Golden Sanctuary = RADIANT PL 9,000 (~mo 3) ·
Obsidian Sanctum = defeat Vexeth cycle 1 (~mo 4–6). Migration: retroactive eval off
PL high-water / best streak / workout count / rival cycles, plus a GRANDFATHER rule
(any realm already set on settings or a routine stays unlocked for that user). Their
art already ships — zero art cost; also fixes "PL only pays High Orbit".

### Mid-workout perk layer (dopamine where the reps live)

Rest-ring styles + chimes (silver) · LOG burst scales with form tier · per-patron
haptic signatures · readout modules · the earned realm as the SESSION background ·
boot lines. Out-of-workout: epithets, app icons (3 awakened), Scan Card (5 silvers),
shelf materials, Arsenal Wall (PR museum, not badge-gated).

### Blockers before any gate ships

1. rarityAtGrant high-water (catalogVersion). 2. retiredDomains needs rarity.
3. config-read prestige divisors. 4. phaseRaw → WorkoutSample. 5. re-simulate v4.2
pacing with the sim harness. 6. crimson sign-off. 7. Orin name/story.

### Band-size: DECIDED Jul 29 (Borja) = 3 / 3 / 3 / 3 — catalog v5

**Borja reaffirmed 3 bronze / 3 silver / 3 gold / 3 legendary per character (96
badges), slot payouts by COUNT within band: 1st badge of a band → FORM rung, 2nd →
SCOUTER rung, 3rd → DOMAIN (realm state) rung.** This overrides the 1/2/2/1
recommendation below (kept for the evidence). The two audit objections are answered
structurally in v5:

- **Staggered in-band pacing** kills the calendar cram: only the FIRST badge of each
  band must hit the original window (bronze <1mo, silver 1–3mo, gold 3–6mo,
  legendary ~1yr); #2 and #3 deliberately trail (bronze wk2-4/wk6/wk10 · silver
  mo1-3/3-5/5-7 · gold mo3-6/6-9/9-14 · legendary mo12/15-20/20-30). The catalog is
  deliberately a TWO-YEAR game; gates are assigned per-slot, never all equal.
- **Band roles** kill the padding: every band = one SPARK (arrival → form), one
  INSTRUMENT (craft/precision → scouter), one TENURE (holding it over time →
  domain). Tenure is the one slot where duration-scaling is legitimate — one per
  band, by construction.
- **Domain realms become 4-STATE** (slot-3 payouts): I THRESHOLD (bronze, dormant) →
  II STIRRED (silver, lights) → III SOVEREIGN (gold, the flagship look) →
  IV ASCENDED (legendary, transfigured). 8 realms × 4 states = 32 backdrops.
- Scouter rungs stay parametric (iron→steel→gold→prismatic + one character detail
  per stage) — zero art.
- v5 design run: 8 domain agents (salvaging the tested criteria + audit fixes) + 3
  auditors + fix pass; output feeds the roadmap artifact + unlock-art plans doc.

### Band-size expansion: TESTED Jul 29, evidence (recommendation was 1/2/2/1, superseded above)

Borja proposed 3 badges per rarity band, each band's 1st badge paying the FORM,
2nd the SCANNER, 3rd the DOMAIN. Eight domain agents drafted their three-and-three
against the real engine; three independent audits (farmability / distinctness /
pacing) then attacked them. Result:

- **The 3-slot payout survives — three domain badges per band does not.** Unbundling
  form/scanner/domain into separate payouts is the good idea: it kills the current
  one-burst-then-dead-zone curve and makes each unlock legible.
- **Golds cap at 2 per domain.** Two auditors independently found the 3rd gold is
  always a neighbour's verb at a bigger number (`held_course` = `set_the_course`
  with the weeks raised; `even_keel` = `trim_the_sails` re-run; `long_game` =
  `marksman` at 42 days — and it pays for NOT delivering). Confirmed distinct+
  farm-proof: ~11-13 of 24.
- **Silvers cap at 2 per domain — for calendar reasons, not criteria reasons.** Law 2
  pins the earliest silver at ~6 weeks (PR verification needs 4 distinct-day
  exposures; every median criterion needs a 12-week baseline) and the "first few
  months" target caps it at 13 — a 7-week window. 24 silvers pile up at 3.43/week
  with a 5.0/week spike (10 badges in a fortnight) bracketed by dead zones.
- **SHAPE TO SHIP: 1 bronze / 2 silver / 2 gold / 1 legendary = 6 per character,
  48 badges.** The 3rd slot in each band is paid by a SHARED CROSS-DOMAIN FEAT
  (the escape hatch this plan already uses for scanner_breaker and ceiling_defense)
  rather than 8 more per-domain criteria. Uniform 3/3/3/3 is rejected outright:
  24 sub-month bronzes = 6.9/week, and sub-month feats can only be raw counts —
  the least law-1-relative thing possible — while 16 of 24 legendaries would be
  year-2+ art nobody sees.
- **Gates must be assigned centrally** (13/18/23 weeks per domain), not picked
  per-domain — five agents independently chose 16 and created the spike.
- **Ring honesty problem:** for 19 of 48 proposed badges `progress()` returns
  `min(criterion, historyGate)` and the gate lands last, so the ring is a
  weeks-elapsed timer wearing an achievement's clothes. Fix before shipping arcs.

### Four live engine defects found by the test (VERIFIED IN CODE, affect SHIPPED badges)

Filed as a separate task. All are made permanent by the never-revoke rule.

1. **New-exercise instant verification** (ProgressionEngine.swift ~638): the first
   exposure bootstraps `verifiedBestGrams`, so one session on a never-logged lift
   inflates Strength Score → PL immediately (lower body is ONE bucket taking the
   MAX). No PR fires, so PR badges are safe; PL is not.
2. **No load floor on hard sets** (WeeklyHardSets.swift ~69): filters are only
   `!isWarmup` + interval, so 5 lb x 1 counts as a hard set — every dose badge
   including shipped `in_the_zone` is junk-farmable.
3. **"Net-positive" is arithmetic** (ProgressEngine.swift ~288): an exercise with no
   prior reference adds full tonnage and subtracts nothing, so any session with one
   new movement is automatically net-positive — hits `momentum`,
   `chamber_resident`, `perfect_form`. `NetSummary.isNew` exists and is ignored.
4. **`planTarget(at:)` ignores its date** (~1742): current-plan semantics are
   deliberate, the blast radius is not — dropping planned days to 1 retroactively
   grants the consistency ladder including the Eternal Flame LEGENDARY.

### Build order

Catalog retunes + re-sim → FormLadder + ceremonies → chassis materials + announce →
mid-workout perk layer → epithets/readouts → Vego's 3 portraits (judge, then waves) →
domain realms in waves → specials + breadth milestones + Arsenal Wall + Scan Card.

Effort: catalog+ladder+materials+perks = M–L, all pre-art; portraits/realms are the
long pole (staged).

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
5. **Badge catalog 22 → 31, RELATIVE thresholds** — SUPERSEDED by v4.2 (Jul 28):
   the relative-thresholds law survives, but the catalog is now 36 badges across
   8 domains and the badges *pay out* the unlock economy. New locked calls:
   - **One rule**: domain tier = highest-rarity badge ever earned in that domain;
     monotone (gold lights bronze+silver) and permanent (high-water via
     `BadgeAward.catalogVersion` → rarity map).
   - **Forms by rarity** (Borja's design): bronze=Form I/awaken, silver=Form II,
     gold=Form III, legendary=Final Form. Forms are identity only — never stats;
     "level by equipping" rejected (PL is a stock, not a flow).
   - **PR rebalance** (Borja's correction): PR events gate ONLY Vego + Torren.
   - **8th patron Orin, the Compass** (name LOCKED Jul 28): phase discipline judged
     PHASE-AGNOSTICALLY — never forces bulk/cut cycles (Borja: "that can be
     mentally unhealthy"); maintaining is a first-class path to Final Form.
   - **Realm re-gate (Jul 28):** 5 launch realms stay free; the other six become
     journey realms (streak 7 / KINDLED / 10 workouts / ASCENDANT / RADIANT /
     rival cycle 1), with retroactive eval + grandfather rule on migration.
   - Badges are PERMANENT (reconciler never revokes; shipped Jul 23).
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
