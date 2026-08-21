# sett — Art Re-audit Pass 4 resolution (2026-08-02)

Pass 4 reported four remaining defects after the 2026-08-01 regeneration. All four
were repaired with Codex's built-in ImageGen. No Gemini generation endpoint, API key,
or Gemini credits were used.

## Resolved assets

| Asset | Pass 4 defect | Resolution | Mechanical release check |
|---|---|---|---|
| `Badge_chamber_resident` | The arch read as four wedges plus one keystone, with jamb blocks muddying the count. | Rebuilt the curved arch as one crown keystone plus three isolated wedge-shaped voussoirs per side. Removed masonry below the springline; the straight sides are dark wooden door leaves. | Gold-component labeling returns `7 / 3 / 1 / 3` for total / left / crown / right. |
| `Badge_bottomless` | Five thin courses plus the ornamented rim read as six, not seven. | Rebuilt from a clean radial construction with six substantial inner gold courses and one wide ornamented outer rim. The cyan center mote is not a course. | The right radial scan returns six inner gold bands plus one outer-rim group. |
| `Badge_in_the_zone` | Seven brick courses plus an unjointed thin plinth. | Promoted the base into a full-height eighth course, removed the plinth, equalized the rows, and added visible staggered vertical joints to every course. | Row profiling returns eight full-height bands; every band has at least three separated brick runs. |
| `CharacterOrin` | Dull brown/olive compass, saturated blue cloak, and a starfield with five large wisps. | Recolored the single compass motif to saturated `#F5A623`–`#FFD34D`, returned the cloak to near-black navy, and reduced the backdrop to exactly six tiny cyan square motes. | At 512px: at least 2,000 compass-gold pixels, at most 50 gold pixels outside the compass, saturated-blue fraction below 6%, and exactly six small lateral cyan components. |

## Prompt/spec corrections

- Chamber Resident now says the arch ring contains **seven stones total**: one
  keystone plus six voussoirs, three per side. It explicitly forbids masonry jamb or
  pier blocks below the springline.
- Bottomless now says **six thin courses plus one ornamented outer rim**, with the rim
  named as course seven and no extra center bezel.
- Quarry in Balance now requires **eight equal-height jointed brick courses** and explicitly
  forbids a separate plinth, cap strip, foot rail, or ninth band.
- Orin's Form I prompt now treats “bronze” as rarity only, never cloak color; it locks
  the cloak to near-black navy, the compass to saturated art gold, and the backdrop to
  exactly six small motes with no stars, wisps, halo, or scenery.

The operative prompt sources are in `tools/gen_exercise_art.py`; the catalog wording
was synchronized in `docs/ART-RUN-2026-07.md` and
`docs/unlock-catalog-v5-2026-07.md`.

## Verification

```text
$ python3 tools/audit_art_assets.py
audited 102 badges, 35 portraits, 41 realms; catalog 193.6 MiB
PASS: dimensions, RGB mattes, realm bleed/title lock, portrait media/gold,
pixel grids, rarity cues, Pass 4 counts, and Orin palette/aura

$ cd SettCore && swift test --skip DemoData
Test run with 188 tests in 39 suites passed

$ xcodebuild -project Sett.xcodeproj -scheme Sett \
    -destination 'platform=iOS Simulator,id=5FDE4AD2-9078-47C2-AF39-6B240FA4D077' build
** BUILD SUCCEEDED **
```

The complete 192-test suite still has one unrelated pre-existing failure in
`DemoDataTests.swift:48`: the demo seed does not contain an active frequency goal.
All other 191 tests pass, including every art-adjacent progression and catalog test.

## Shipped files and visual QA

- Generated source PNGs: `tools/builtin-art/Badge_chamber_resident.png`,
  `Badge_bottomless.png`, `Badge_in_the_zone.png`, and `CharacterOrin.png`.
- Packaged app assets: the matching imagesets under `Sett/Assets.xcassets`.
- Simulator captures: `art-run-pass4-trophy-case.png` and
  `art-run-pass4-chamber-resident.png`.
