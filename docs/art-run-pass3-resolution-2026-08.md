# sett — Art Re-audit PASS 3 resolution

Resolved 2026-08-01 against `art-run-audit-pass3-2026-07.md`.

## Outcome

- All 11 open findings are resolved.
- All replacement raster art was generated or edited with Codex built-in ImageGen.
- Gemini generation and Gemini credits were not used.
- Shipped catalog: 102 badges, 35 portraits, 41 realms, 193.7 MiB.

## Sigil locks

| Asset | Resolved contract |
|---|---|
| `Badge_chamber_resident` | Spec clarified to three arch wedges per side plus one crown keystone: 3 + 3 + 1 = 7 arch stones. Existing art satisfies the clarified structure. |
| `Badge_bottomless` | Exactly seven concentric well courses and one central cyan point; no orbiting implements. |
| `Badge_six_crowns` | Exactly three crown arcs per side: six total around one cyan flame. |
| `Badge_in_the_zone` | Exactly eight separated horizontal masonry courses beneath the square and plumb line. |
| `Badge_keystone` | Structurally explicit six wedges per side plus one crown keystone: 6 + 6 + 1 = 13 arch stones; no jamb or plinth blocks. |

## Portrait locks

| Asset | Resolved contract |
|---|---|
| `CharacterVegoFormFinal` | Vego is the dominant foreground character; faceless void head, flame hair, shoulders, crossed arms, armor, and gold V all present. The throne is background only. |
| `CharacterNyraForm2` | One continuous centered visor slit plus one forehead gem, bright gold spine, filled dimensional armor, native-512 soft pixel art. |
| `CharacterNyraForm3` | Same single-slit face anchor and gold spine; horizontal recessed coils; exactly two arms; native-512 soft pixel art. |
| `CharacterLumaForm2` | Native-512 soft pixel art; five chest cells, four blueprint panes, three bright-gold rivets, and the shoulder globe. |
| `CharacterLumaForm3` | Native-512 soft pixel art; three bright-gold rivets, one enlarged shoulder globe, and exactly two arms. |
| `CharacterZynFormFinal` | Exactly one cyan eye slit on the viewer-right mask facet; viewer-left facet blank; character enlarged beneath the phoenix. |

The packaging gate also preserves saturated art gold in `CharacterVegoForm2` and
`CharacterVegoForm3`, preventing the 64-color grid lock from quantizing those accents
to dull khaki or removing them.

## Verification

```text
audited 102 badges, 35 portraits, 41 realms; catalog 193.7 MiB
PASS: dimensions, RGB mattes, realm bleed/title lock, portrait media/gold,
pixel grids, and rarity cues

Test run with 188 tests in 39 suites passed.
** BUILD SUCCEEDED **
```

The final Simulator build was installed from
`/tmp/sett-v2-derived-pass3/Build/Products/Debug-iphonesimulator/Sett.app` and checked
on the Power, Trophy Case, and Lineup screens.
