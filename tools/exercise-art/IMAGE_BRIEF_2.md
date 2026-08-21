# sett — Image Brief #2: realms, tab icons, more badges (+ 3 regens)

Hand to the image agent. Same pipeline/model as Brief #1. Reuse the **Style DNA** and
**palette lock** from `IMAGE_BRIEF.md` §0 unless a section overrides it. Palette recap:
bg `#0a0d12` · cyan `#64D2FF` · gold `#FFD60A` · crimson `#FF453A` (Vexeth-ONLY) ·
bone `#E8E1D0` · ash `#9B948A` · iron `#776F63`.

---

## 0 · REGEN — three muscle icons that broke in the last run

`ExArt_muscle_hamstrings`, `_quadriceps`, `_calves` came back as **full standing figures
with ambiguous gold** — they don't match the tight lower-body crop of `_glutes`/`_legs`.
Re-mint these three with the crop enforced HARD (append after Style DNA §0 + "The movement is:"):

| Asset | Fixed prompt tail |
|---|---|
| `ExArt_muscle_quadriceps` | COMPOSITION: extreme CLOSE-UP of the LOWER BODY ONLY — both thighs from hip to knee FILL the frame, cropped at the waist and the knees, NO head/chest/arms, NO feet. ONLY the QUADRICEPS on the FRONT of both thighs blaze molten gold; hamstrings, glutes, calves stay near-black. |
| `ExArt_muscle_hamstrings` | COMPOSITION: extreme CLOSE-UP of the BACK of both thighs ONLY — a rear view cropped from the glute-fold down to the knees, filling the frame, NO torso/arms, NO calves. ONLY the HAMSTRINGS on the BACK of the thighs blaze molten gold; everything else near-black. |
| `ExArt_muscle_calves` | COMPOSITION: extreme CLOSE-UP of both LOWER LEGS ONLY — a rear view from the knees down to the ankles, up on tiptoe (calf-raise peak), filling the frame, NO thighs, NO feet detail. ONLY the diamond-shaped CALF muscles blaze molten gold; everything else near-black. |

Rule that failed last time: they must be **CROPPED like `_glutes` and `_legs`** — a tight
region, never a whole standing warrior. If the model keeps rendering a full figure, add
"absolutely NO head, NO shoulders, NO full body — a cropped anatomical region only."

*(Optional touch-up: `Badge_recovery_protocol` is a bare crescent moon, plainer than the
rest of the badge set — add "cradling a small rising gold power-arc" to enrich it.)*

---

## 1 · NEW REALMS (chamber-domain backdrops) — 5

Existing realms: Nebula Void (teal-violet), Storm (indigo), Aurora, Volcanic Forge (ember),
Sanctuary, White. These new five fill unclaimed hues + moods. **Format differs from icons:**
a full-bleed **9:16 portrait scene** (export ~1206×2622) — an atmospheric cosmic
environment, deep and layered, that reads behind UI text (keep the upper-left third calm
and dark for legibility). Distant, ambient, no characters, no text. One dominant hue each.

| Asset | Realm | Palette / mood | When it fits |
|---|---|---|---|
| `Realm_abyss` | **The Abyss** | near-black water pierced by electric-cyan bioluminescent currents and slow drifting motes; a deep silent trench | night training, focus, the quiet deep |
| `Realm_frostforge` | **Frostforge** | a glacial cavern of pale blue ice and frozen anvils, cold cyan-white shafts of light, suspended frost | a cut / lean season, discipline |
| `Realm_verdant` | **Verdant Ruin** | an overgrown temple reclaimed by emerald bioluminescent vines and jade mist over broken stone | variety, growth — Gosi's realm |
| `Realm_barrens` | **Dust Barrens** | a cracked ochre desert under a bruised amber sky, wind-driven dust, a lone monolith on the horizon | the grind, a plateau, dogged work |
| `Realm_obsidian` | **Obsidian Sanctum** | a monolithic hall of black volcanic glass, thin violet edge-light along razor facets, near-total dark | severe, elite, endgame |

Prompt shape per realm: *"A vast atmospheric [scene], [palette] as the dominant hue, deep
layered depth-of-field, distant and cinematic, cosmic and otherworldly, no characters, no
text, no UI; the upper-left area quiet and dark so overlaid text stays legible; painterly,
premium, moody. Full-bleed 9:16."* Keep them **hue-distinct** from each other and the
existing six so a realm is identifiable at a glance.

---

## 2 · TAB BAR ICONS — 4 (DIFFERENT technical spec — read carefully)

Replace the SF symbols on the four tabs (Home / Train / Progress / Power). **These are NOT
the gold art** — iOS tab icons are **template images**: a SINGLE flat colour that the system
tints (cyan when selected, gray when not). So each must be a **flat, single-colour
(pure white on transparent), single-weight line/silhouette glyph** — no gold, no gradient,
no aura, no background. Simple enough to read at **24–28pt**. Export ~120×120 PNG,
transparent background, as an SF-symbol-grade template.

Provide TWO weights per tab (the app uses outline=unselected, filled=selected):

| Asset base | Tab | Glyph concept (keep it dead simple) |
|---|---|---|
| `Tab_home` | Home | a **chamber portal-arch** (rounded-top doorway) — nods to the Chamber concept; outline vs solid-filled |
| `Tab_train` | Train | a **clean barbell** (bar + two plates) — the plainest read; outline vs filled plates |
| `Tab_progress` | Progress | a **rising telemetry line** peaking to the upper-right inside an implied frame — a scouter curve |
| `Tab_power` | Power | a **four-point ki-star / power sigil** (the app's spark motif) — outline vs filled |

Deliver each as `Tab_<name>_outline` and `Tab_<name>_fill`. Flat white silhouettes ONLY —
if any comes back with colour, a gradient, or a background, it's wrong for a tab template.

---

## 3 · MORE BADGES TO EARN — 12 new sigils

Same **badge sigil sub-style** as Brief #1 §Batch 4 (centered heraldic emblem, molten gold
on `#0a0d12`, thin cyan rim-accent, engraved relief, 40px-legible, no text). Each is owned
by a patron (tonal flavor only) and fills a real gap in the ladder. Assets: `Badge_<key>`.

| Asset | Badge (rarity · patron) | Trigger | Sigil |
|---|---|---|---|
| `Badge_steady_flame` | Steady Flame · bronze · Nyra | 4-week streak | twin flames burning steady, side by side |
| `Badge_unbroken_year` | Unbroken Year · **legendary** · Nyra | 52-week streak | an eternal flame ringed by a full 52-tick year-wheel |
| `Badge_twenty_ton_day` | Twenty-Ton Day · silver · Barok | 20,000 lb in one session | a mountain pressing down on a bowing scale-beam |
| `Badge_ten_million` | Ten Million · **legendary** · Barok | 10M lifetime lb | a titan-atlas hoisting a barbell strung with planets |
| `Badge_triple_threat` | Triple Threat · silver · Vego | 3 PRs in one session | three stacked ceiling-bars each shattered by an arrow |
| `Badge_perfect_form` | Complete Formation · gold · Vego | every working set beats last time | a flawless symmetrical crest, uncracked, mirror-clean |
| `Badge_dawn_patrol` | Dawn Patrol · bronze · Gosi | train before 6am | a sunrise cresting over crossed dumbbells |
| `Badge_midnight_oil` | Midnight Oil · bronze · Zyn | train after 10pm | a lit lamp/torch behind a slim crescent moon |
| `Badge_full_arsenal` | Full Arsenal · gold · Gosi | every major muscle group in one week | a radiating fan of gym implements (bar, bell, cable, handle) |
| `Badge_in_the_zone` | Quarry in Balance · gold · Barok | all muscle groups in their sweet-spot volume in one week | a target whose rings all glow, the bullseye molten gold — ties to the volume-landmarks feature |
| `Badge_rival_slayer` | Rival Slayer · gold · Vego | out-climb a Vexeth form | a gold blade cleaving a shattered dark star (the rival implied — keep crimson to a faint ember, gold dominant) |
| `Badge_singularity_witness` | Singularity Witnessed · **legendary** · system | face Vexeth's final form | a gold-white event-horizon ring / accretion sigil — awe, not menace (YOUR badge, so gold not crimson) |

**Engine note (not art):** these need config + grant logic in `progression_config.json` +
`ProgressionEngine` to actually be earnable — say the word and I'll wire the triggers. The
art can be generated independently now.

---

### Generation order + gates (agent)
1. **Regens first** (§0) — they block a clean muscle set.
2. Badge sigils (§3) — reuse the Batch-4 sigil base; probe `Badge_singularity_witness`,
   `Badge_in_the_zone` against the existing 10-badge sheet for family match.
3. Tab icons (§2) — flat white templates; verify by tinting one cyan + one gray at 24pt.
4. Realms (§1) — probe one (`Realm_abyss`) full-screen behind sample UI text before the run.
- Every asset → its `.imageset` (badges/muscles/tabs 1× or scale-agnostic; realms full-bleed).
- `xcodegen generate`, build, eyeball in the Icon Lab (`SETT_DEBUG_ICONLAB=1`) at true size.
