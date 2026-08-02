# sett — Art Re-audit, PASS 5 (after the 08/02 regeneration)

**3 fixed · 12 clean · 1 still broken** (16 checks). Mechanicals verified: 0 light backgrounds, all portraits/badges 512px, all 41 realms 1206x2622, bundle 215 MB.

## Verdict: ONE badge left in the entire run.

### The four open items
- **Badge_in_the_zone — FIXED.** Eight full stone courses with visible joints, no plinth; count stable at every threshold from 0.55 to 0.80.
- **Badge_chamber_resident — FIXED.** Exactly one flame keystone + six wedges, three per side, mirror-symmetric, no jamb blocks. The restated buildable spec worked on the first try.
- **CharacterOrin — FIXED**, all three defects measured closed: compass highlights squarely in the #F5A623-#FFD34D family with 0.000% olive; saturated mid-blue down from 12.6% to 1.35% of canvas (below Zyn's 4.18% reference); aura reduced to ~7 sparse sky motes, no starfield, no wisps.
- **Badge_bottomless — STILL BROKEN.** Component labeling proves exactly SIX gold ring courses (five thin eccentric rings + the ornamented rim) against the required seven. The rings are eccentric (depth perspective), which defeats naive radial counting — component analysis is authoritative. Third consecutive miss on this badge; the re-roll restyled the rings without adding the missing course.

### Regression sample: 12 of 12 clean
keystone (12+1 held), six_crowns (3+3), power_to_weight (no figure, pans correct), first_bearing (no hand), ignition (4 rays), kept_year (12 teeth), VegoFormFinal (Vego present, void face, one gold V), NyraForm2 (one slit), ZynFormFinal (one eye), nyra_threshold (rivet studs, no numerals), barok_stirred (upper-left measurably darkest cell of the top row), zyn_ascended (full-bleed, 0.0% red).

## Full check log

- `still-broken` **/Users/borja/Projects/sett-v2/Sett/Assets.xcassets/Badge_bottomless.imageset/art.png** — SIX gold ring courses, not seven: 5 thin rings + ornamented rim. Method: connected-component labeling on a dim-gold mask (R>1.25B, R>35, morphological closing r=2, 8-connectivity) — exactly 6 gold components in the entire image, at median radii 43.5 / 69.2 / 96.4 / 127.7 / 161.8 

- `fixed` **/Users/borja/Projects/sett-v2/Sett/Assets.xcassets/Badge_in_the_zone.imageset/art.png** — EIGHT full stone courses with joints, no plinth. Method: scanline profiling of gold fraction across wall rows (x112-399): 8 bands at y 284-308, 313-336, 340-363, 367-390, 394-416, 421-444, 448-470, 475-494 — count is stable at every threshold from 0.55 to 0.80; 7 mortar lines det

- `fixed` **/Users/borja/Projects/sett-v2/Sett/Assets.xcassets/Badge_chamber_resident.imageset/art.png** — Arch ring counts exactly ONE flame keystone + SIX wedges, THREE per side. Method: component labeling of bright-gold pixels — exactly 7 blocks over 3000px: keystone centroid (y120.7, x252.5) with flame emblem confirmed in zoom crop; left wedges at (141.9,183.7), (185.2,138.8), (24

- `fixed` **/Users/borja/Projects/sett-v2/Sett/Assets.xcassets/CharacterOrin.imageset/art.png** — All three pass-4 defects cleared. (a) Compass gold: brightest-quartile mean RGB (237,181,18) at median hue 45.9deg, value percentiles p50 0.52 / p75 0.82 / p90 0.98 / p95 1.0 — highlights squarely in the #F5A623-#FFD34D family; the 0.45-0.52 midtones are dial-face form shading, n

- `clean` **Badge_keystone** — Arch intact after re-roll: counted 6 voussoirs on the left half and 6 on the right half via 2x half-crops (each half also shows its share of the central trapezoid), plus exactly 1 central keystone = 12 voussoirs + 1 keystone. Gold on near-black, cyan edge glow, no frame ring.

- `clean` **Badge_six_crowns** — Counted via 2x half-crops: exactly 3 gold crown arcs on the left side and 3 on the right side = 6 total, with a central cyan flame. Tips carry a subtle pale pink/violet prismatic highlight (no red/orange, not a rainbow gradient) consistent with prior passes.

- `clean` **Badge_power_to_weight** — No human figure anywhere. Balance scale tilts correctly: cyan flame pan sits LOW (lower-left), stone pan sits HIGH (upper-right). Gold scale on near-black.

- `clean` **Badge_first_bearing** — No anatomical hand. Emblem is now a gold compass rose inside a ring with an 8-point star above — centered, gold on near-black, cyan rim glow.

- `clean` **Badge_ignition** — Counted exactly 4 spark-rays, one per diagonal corner (upper-left, upper-right, lower-left, lower-right), around a central gold arrowhead with cyan flame. No extra rays.

- `clean` **Badge_kept_year** — Counted exactly 12 flame-tipped teeth by clock position on the full image (one at each of 12,1,2,...,11 o'clock) and cross-checked with 2x quadrant crops (2 full teeth per quadrant + 4 teeth straddling the 12/3/6/9 seams = 12). Central key intact. Minor violet fringing on the low

- `clean` **CharacterVegoFormFinal** — Vego PRESENT: seated/enthroned figure with crossed arms, throne back visible behind him (arched frame with two flame-topped posts). Face is a featureless void inside the flame-crowned silhouette. Exactly ONE gold accent: the V chevron on the chest; everything else cyan/near-black

- `clean` **CharacterNyraForm2** — Zoomed helmet crop: exactly ONE horizontal cyan visor slit. A small round cyan forehead dot sits above the slit (a dot, not a slit — noting it for the record); single gold accent is the vertical node-spine on the torso.

- `clean` **CharacterZynFormFinal** — Zoomed face crop: exactly ONE glowing cyan eye (viewer-right); the left side of the visor is fully dark with no second glow. Single gold accent is the diagonal spark trail; rest is cyan energy on near-black.

- `clean` **Realm_nyra_threshold** — Zoomed the clock dial at full res: hour markers are 12 plain round rivet studs, hands only — NO Roman numerals and no text of any kind. No figures; painterly 1206x2622; upper-left third is calm dark sky.

- `clean` **Realm_barok_stirred** — Measured regional luminance (Rec.709, 3x3 grid on 1206x2622): upper-left third mean 21.45 vs 22.54 mean for the rest of the image — upper-left IS darker than the rest, and is the darkest cell of the top row (21.45 vs 29.98 and 27.42). It is calm dark sky. Gold seams read as art-g

- `clean` **Realm_zyn_ascended** — No letterbox: all four 40px edge strips have content-level variance (means 18.3-56.0, stds 22.5-50.9 — uniform black bars would be ~0), so full-bleed confirmed. No rainbow: hue histogram of saturated+bright pixels shows 0.0% red and zero pixels in all magenta/purple bins; hues ar

## Remaining work

1. Regenerate `Badge_bottomless` once more — suggest drawing the seven courses as a numbered stepped descent ("seven steps down the well, each ring smaller") so each course is a distinct terrace rather than adjacent thin rings that merge.
2. Realm re-encode: 160 MB of the 215 MB bundle is 36 realm PNGs at ~4 MB. HEIC or higher PNG compression would roughly halve app asset weight.
