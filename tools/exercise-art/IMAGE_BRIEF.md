# sett — Image Generation Brief (Jul 2026)

Hand this whole file to the image agent. Model: `gemini-2.5-flash-image` (same as
`tools/gen_exercise_art.py`). Every asset is **1:1, exported at 1254×1254 PNG**.
Batches 1–3 extend the existing exercise/muscle icon set and MUST match it exactly.
Batch 4 (badges) and Batch 5 (form emblems) are new sub-styles defined below.

---

## 0 · SHARED STYLE DNA — prepend to EVERY prompt in batches 1–3

> Square 1:1 BOLD ICON, full-bleed on a solid very dark navy background (#0a0d12) that
> fills the whole canvas edge to edge. The dark navy MUST bleed into all four corners and
> every edge — NEVER a white or light square, NEVER a rounded-rectangle app-icon frame,
> NEVER a border ring or matte around the art. An ORIGINAL abstract ENERGY WARRIOR: a
> completely FACELESS matte near-black form — no facial features, no skin tone, no
> clothing — rim-lit in electric cyan (#64D2FF) and wrapped in a crackling cyan-white
> aura. COLOR LOCK: the rim light and aura are ALWAYS electric CYAN-WHITE, never gold,
> yellow or orange. ONLY the primary working muscles blaze from WITHIN the form in molten
> gold (#FFD60A), like magma through cracked armor — the single hottest brightest region;
> keep every other area dark near-black and never let the gold leak elsewhere. This is an
> ICON, NOT a scene: ONE single big bold subject, thick simple shapes, cel-shaded glow,
> extreme high contrast. It MUST stay instantly recognizable at a 40×40px thumbnail — if a
> detail would disappear at 40px, do not draw it. Absolutely NO text, NO watermark, NO
> background scenery, NO floor. Completely original — must not resemble any existing anime,
> manga or video-game character.

**Palette lock (hex):** bg `#0a0d12` · cyan rim/aura `#64D2FF` · working-muscle gold
`#FFD60A` · (crimson `#FF453A` is Vexeth-ONLY — never appears in any icon here).

---

## BATCH 1 — New muscle-group category icons (HIGHEST PRIORITY)

We split one "legs" bucket into four. `ExArt_muscle_legs` today is quad-only and is being
wrongly reused for all four groups. Generate four **lower-body region** icons — cropped
around the waist so head/chest/arms are NOT shown, the driving legs fill the frame — each
lighting up **only** the named muscle in gold, everything else dark. Faceless energy
warrior, cyan rim, per §0.

| Asset name | Prompt tail (append after §0 + "The movement is:") |
|---|---|
| `ExArt_muscle_quadriceps` | rooted in a wide power stance, fists at hips; ONLY the QUADRICEPS on the FRONT of both thighs (hip to knee) blaze molten gold — hamstrings, glutes and calves stay dark |
| `ExArt_muscle_hamstrings` | seen from a rear three-quarter, hips hinged forward; ONLY the HAMSTRINGS on the BACK of both thighs (glute-fold to knee) blaze molten gold — the glutes above and calves below stay dark |
| `ExArt_muscle_glutes` | a rear three-quarter view, hips braced; ONLY the two round GLUTE muscles of the buttocks blaze molten gold — the hamstrings below and lower back above stay dark |
| `ExArt_muscle_calves` | a lower-leg close-up, up on the balls of both feet (calf-raise peak), cropped at the knee and ankle; ONLY the diamond CALF muscles on the back of both lower legs blaze molten gold — thighs and feet stay dark |

**Code follow-up (do after art lands):** in `ExerciseArt.swift` change `muscleAsset(for:)`
to stop folding `Muscle.lowerBody` → `.legs` and resolve each group to its own
`ExArt_muscle_<rawValue>`; keep `ExArt_muscle_legs` as the fallback for the legacy `.legs`
case. (Rebuild + `xcodegen`.)

---

## BATCH 2 — Consistency re-mint of the existing icon set

The 58 movement icons + 8 category (`muscle_*`) icons drifted across generation runs.
Run every icon through this **deviation checklist**; regenerate any that fails ANY line
(re-use the icon's original per-key prompt from `gen_exercise_art.py`, do not invent a new
pose — only re-lock the style):

- ☐ Background is full-bleed `#0a0d12` to all four edges — **no** white/light square, **no**
  rounded app-icon frame, **no** border ring or matte.
- ☐ Rim light + aura are cyan-white **only** — reject any icon with a gold/orange rim or a
  gold overall glow.
- ☐ Gold appears **only** on the movement's working muscle — nowhere else (a common failure:
  gold bleeding onto the whole torso).
- ☐ ONE bold subject, thick shapes, readable at 40px; no tiny distant full-body long shot.
- ☐ No text, no equipment on bodyweight movements, correct pose orientation (lying stays
  horizontal, hanging stays overhead — the top accuracy failures).

**Category vs exercise parity:** the `muscle_*` category icons must read as the SAME
faceless energy-warrior family as the movement icons (same rim, same gold-from-within, same
crop grammar) so a muscle chip sitting next to exercise rows looks like one set — not a
different illustration style. If any `muscle_*` icon looks more "anatomical chart" than
"energy warrior," regenerate it to match.

---

## BATCH 3 — The Forge / custom-exercise emblem

Two related fixes:

1. **`ExArt_muscle_other`** (the catch-all "Other" muscle AND the default a freshly-forged
   custom lift wears): today it's a vague "whole body veined in gold" power-up that reads as
   generic. Re-mint it as a clear **forge** emblem, still in §0 style:
   > the faceless energy warrior's fist hammering a glowing anvil dead-center; a burst of
   > molten-gold sparks erupts from the strike point — the anvil and the sparks are the one
   > gold-blazing subject, the warrior's arm and body stay near-black with a cyan rim. Reads
   > as "make your own lift." No text.

2. *(Optional, nice-to-have)* a dedicated **`ExArt_forge`** for the "Forge Exercise" sheet
   header — same anvil-and-sparks subject but composed as a standalone emblem (no warrior),
   a cyan-rimmed anvil struck into gold sparks on `#0a0d12`. Use it in `ExerciseLibraryView`'s
   forge header if you want the flow to have its own identity.

---

## BATCH 4 — Badge sigils (10) — NEW SUB-STYLE

Currently every badge renders as the same SF `medal.fill`. Replace with 10 distinct
emblems. **This is a heraldic SIGIL, not a warrior figure** — a bold iconographic symbol,
centered, gold-on-near-black. Shared style for this batch:

> Square 1:1 BOLD ACHIEVEMENT SIGIL, full-bleed on solid `#0a0d12` (edge to edge, no frame,
> no ring, no matte, no text). ONE centered heraldic emblem in molten gold (#FFD60A) with a
> thin electric-cyan (#64D2FF) rim-accent, cel-shaded, extreme contrast, engraved-relief
> feel. Instantly legible at 40px — thick simple iconography only. Original design.

Per-badge symbol (append after the shared block). The `character` is the owning patron —
use it only as tonal flavor, not a face:

| Asset | Badge (rarity · patron) | Sigil |
|---|---|---|
| `Badge_ignition` | Ignition · bronze · Nyra | a single spark igniting into a first flame — the first-ever workout |
| `Badge_new_ceiling` | New Ceiling · bronze · Vego | an upward arrow shattering a horizontal bar-line — a first PR breaking the ceiling |
| `Badge_explorer` | Explorer · bronze · Gosi | a compass rose over crossed dumbbells — 20 different lifts explored |
| `Badge_limit_break` | Limit Break · silver · Vego | a chain snapping at its center link, energy bursting through — 10 verified PRs (render frame cues in brushed steel/silver) |
| `Badge_million_pound_club` | Million-Pound Club · gold · Barok | a mountain peak with "1M" implied by a barbell so heavy it bows — a million pounds lifted (no literal digits, imply mass) |
| `Badge_chamber_resident` | Chamber Resident · gold · Nyra | a laurel-wreathed flame with 12 tick-marks around the rim — 12 weeks unbroken |
| `Badge_serial_achiever` | Serial Achiever · gold · Torren | a stack of ten struck target-rings, the top one crowned — 10 goals hit |
| `Badge_recovery_protocol` | Recovery Protocol · gold · Luma | a crescent moon cradling a rising power-arc — trained rested, 7h × 3 |
| `Badge_reforged` | Reforged · gold · Zyn | a cracked emblem re-fused by a seam of molten gold (kintsugi-style) — the comeback after a long gap |
| `Badge_scanner_breaker` | Scanner-Breaker · LEGENDARY · Vego | a scouter/monocle lens cracking apart with light flooding out, the number "9000" implied by an overloaded gauge — the RADIANT / over-9000 wink. Render the richest, prismatic-edged frame of the set. |

**Code follow-up:** `BadgeCaseView` + `WorkoutSummaryView` badge medallions currently draw
`Image(systemName: "medal.fill")` — swap to `Image("Badge_\(key)")` with the existing
rarity frame ring kept around it (bronze→iron, silver→steel, gold→gold, legendary→prismatic).

---

## BATCH 5 — Form emblems (5) — RECOMMENDED, high leverage

The Forms ladder (BASE→KINDLED→ASCENDANT→RADIANT→ZENITH) has no art. One set of five
emblems feeds FOUR surfaces at once: the summary FORM ASCENDED ceremony, the Power hero,
future widgets, and the share card — best ROI of anything here. Sigil sub-style (as Batch
4), escalating intensity:

| Asset | Form | Emblem |
|---|---|---|
| `Form_base` | BASE | a single dim ember, mostly dark — potential unlit |
| `Form_kindled` | KINDLED | that ember caught into a small steady flame |
| `Form_ascendant` | ASCENDANT | a rising winged flame-crest, cyan-cored |
| `Form_radiant` | RADIANT | a blazing gold sunburst-sigil at full corona — the 9,000 rung, the brightest |
| `Form_zenith` | ZENITH | a white-gold star collapsing to a single brilliant point — beyond radiant, near-white |

---

## Also worth generating later (lower priority, not blocking)

- **Realm plates** (6): upgraded thumbnails for the Settings chamber-domain strip —
  Nebula Void, Storm, Aurora, Volcanic Forge, Sanctuary, White — as small framed plates
  rather than cropped backdrops.
- **Equipment glyphs** (5): barbell / dumbbell / cable / machine / bodyweight in the same
  cyan-line-on-dark language, to retire the SF-symbol `EquipmentGlyph` fallback.
- **App icon**: a hero rendering of the energy warrior mid-ascension for the springboard
  icon, if the current one isn't final.

---

### Generation notes for the agent
- Style probes first: render `muscle_quadriceps`, `Badge_scanner_breaker`, `Form_radiant`
  as a 3-image probe and eyeball against the existing `ExArt_*` set before batch-running.
- Reuse `tools/gen_exercise_art.py`'s structure (`STYLE_BASE` + region crop + subject tail);
  add the new keys to its `REGION`/`SUBJECT` maps and a new `SIGIL_BASE` for batches 4–5.
- Export 1254×1254 PNG, drop each into its `.imageset` (Contents.json 1x, or scale-agnostic).
- After each batch: `xcodegen generate` (new imagesets are new project resources), build,
  and eyeball in the Icon Lab (`SETT_DEBUG_ICONLAB=1`) at 40pt — the true legibility gate.
