# sett — Art Run Audit (Jul 30 2026)
Generated art inspected against catalog v5.1 prompts + the app's art laws. 6 agents read the actual PNGs; technical checks verified independently.

**64 findings: 27 blockers, 26 notable, 11 nits.**

## Verified mechanically (not agent opinion)

1. **16 of 25 portraits ship on a WHITE background.** Barok (3), Gosi (3), Luma (3), Nyra (3), Orin (4) sample
   at RGB ~(240-255) in three corners; files are opaque RGB with no alpha, so `prep_art_assets.py` had nothing
   to flatten onto #0A0D12. Only Vego, Torren and Zyn (9 portraits) are correct. In a black app this is the
   single most visible defect in the run.
2. **14 live badges were never regenerated** — still 384x384 from Jul 27 while every other sigil is 1254x1254:
   bottomless, deload_discipline, explorer, goal_getter, new_ceiling, peak_week, perfect_form, phoenix,
   power_to_weight, recovery_protocol, rival_slayer, scanner_breaker, second_wind, surge_rider.
   These are EXACTLY the 14 the ART-RUN manifest marked "SKIP — existing art valid". The skip verdict was
   wrong twice over: the files are low-res, and the visual audit found several depict the WRONG object for
   v5 (peak_week is a 7-column bar chart, not a gantry crane; new_ceiling shows a gold arrow, not a cyan
   flame through a split lintel; goal_getter's arrow stops at the bullseye instead of passing through).
3. **Asset bundle 57 MB -> 361 MB** (Badge 129 MB / Realm 150 MB / Character 54 MB). Badges are 1254x1254 @
   2 MB for an emblem drawn at 20-120 pt. Downscaling sigils to ~512 px returns ~100 MB with no visible loss.
4. **Portrait resolution split**: existing Form I art is 512x512, new forms are 1254x1254, Vexeth is 768.
   Same ladder, three medium resolutions.
5. **Realm import crops ~18% of width.** Prompts requested 9:16 (0.5625) but the canvas is 1206x2622 (0.46) —
   my contradiction, written into the manifest. `ImageOps.fit(centering=(0.5,0.5))` resolves it by cropping
   both sides, despite a docstring claiming the upper-left safe area is preserved.
6. **Forms are wired to Power Level, not badges.** `portraitAssetName(for: TransformationTier)` promotes every
   patron at once on a PL tier change; catalog v5 pays a patron's form rung from badges in THAT patron's
   domain. Clean implementation of the wrong rule.

## Blockers by asset

### Badge_new_ceiling
Wrong object, and the locked accent is missing entirely. Spec: "a low engraved stone lintel of molten gold split at its center, with EXACTLY ONE flame tongue rising through the break above the line; the flame is the locked electric-cyan-blue accent (#64D2FF with a #7FE3FF near-white core)." The image has ZERO flames. What rises through the break is a giant solid-gold ARROW (chevron head, notched tail), and the split lintel is buried under roughly fifteen flying gold debris shards that are nowhere in the brief. Cyan survives only as thin rim-light on the shards, so the one element that was supposed to BE cyan is gold. Separately, art.png is 384x384, not the required 1254x1254 (mtime Jul 27 — it was not regenerated in the Jul 30 pass like the other ten).

*Fix:* Regenerate at 1254x1254. Re-prompt for a single low horizontal gold lintel bar split at its center with ONE cyan flame tongue (#64D2FF body, #7FE3FF core) licking up through the gap; explicitly negative-prompt "arrow, chevron, spearhead, debris, shards, flying rocks".

### Badge_goal_getter
The arrow does not skewer the ring. Spec demands a single straight arrow that "crosses on a strong diagonal and runs well past the ring on both sides, its shaft and fletching clearly breaking the circle's outline." In the image the arrow enters from the upper right and its tip TERMINATES at the bullseye center — nothing exits the lower-left side of the target at all, so it reads as an arrow stuck in a target, not one driven through it. Only the fletching breaks the outline, on one side. Separately, art.png is 384x384, not the required 1254x1254 (mtime Jul 27 — not regenerated in the Jul 30 pass).

*Fix:* Regenerate at 1254x1254 with the shaft continuing past the ring on the lower-left so both the point and the fletching sit clearly outside the outermost circle.

### Badge_ignition
Count violation: spec says "EXACTLY FOUR short straight spark-rays radiating outward from that strike point as one compact four-point burst." I counted THREE. Zooming the flint at the base shows one long ray to the left, one to the right, and one pointing straight down — and nothing in the fourth (upward) position, where the flame stems occupy the space. It renders as a three-point burst, which also breaks the "four returns" symbolism the badge is meant to carry.

*Fix:* Regenerate with a genuine 4-point burst — offset the rays to the diagonals (NE/NW/SE/SW) so the flame body cannot occlude one, or shorten the flame root so a fourth upward ray is visible.

### Badge_even_burn
Rarity-cue / art-law violation. This is a bronze-band sigil, which must be plain, and the law says "Never an outer app-icon-style frame." The emblem is enclosed in a large ornate circular frame built from four heavy gold arcs plus four cardinal diamond finials — a full decorative border ring. Knock-on effect: the frame is the largest, highest-contrast mass, so at 40x40 the badge reads as a gold ring with an unreadable smudge inside; the actual subject vanishes. (The subject itself is correct — I counted exactly FIVE evenly spaced flames on ONE horizontal rail, as specified.)

*Fix:* Delete the outer ring and finials entirely. Let the 5-flame rail fill the frame as the sole emblem, so the flames carry the 40x40 read.

### Badge_pilot_light
Count violation: spec says the keeper-flame is cupped in an open horseshoe cradle of "EXACTLY EIGHT short engraved tick-marks." I counted NINE. Blob detection on interior dark regions confirms nine tick rectangles at (256,423) (225,618) (274,808) (417,962) on the left arm, (992,424) (1021,618) (974,808) (831,962) on the right arm, and one extra at bottom-center (625,1022). Four per arm plus a ninth straddling the bottom apex. Everything else is right — one flame, cradle open at the top.

*Fix:* Regenerate with 8 ticks, four per arm and none at the bottom apex, so the symmetry itself enforces the count.

### Badge_standing_orders
Count violation: spec says the ledger stone is "cut with EXACTLY FOUR evenly spaced tally notches." I counted FIVE. Blob detection confirms five near-identical notches (~5000px each) at x = 363, 491, 617, 742, 866, all at y≈885. Since the badge's whole meaning is "four weeks lived under a standing order," the fifth notch actively misreports the criterion.

*Fix:* Regenerate the ledger stone with exactly 4 notches. Also worth noting the pennant is swallow-tailed rather than the specified "bold triangular pennant" — fix in the same pass if regenerating.

### Badge_peak_week.imageset/art.png
Wrong object entirely, and a stale low-res file. Catalog scene (barok/silver/spark) is "A stone gantry crane hoisting EXACTLY ONE massive quarry block on a taut chain far above the terrace bench line". The image shows none of that: it is a symmetric 7-column bar-chart emblem (I counted 7 gold-framed silver columns, tallest in the middle) with a small chevron/arrow floating above the center column. No crane, no mast, no chain, no quarry block, no bench line. It is also 384x384, not the 1254x1254 sigil spec — mtime Jul 27 14:06 while every sibling in this batch is Jul 30 09:57, so it was never regenerated for v5.

*Fix:* Regenerate at 1254x1254 from the catalog_v5_final sigilScene: stone gantry crane, single massive quarry block silhouetted alone at the top on a taut chain, brushed-steel/silver relief on mast and chain.

### Badge_steady_flame.imageset/art.png
Count and composition both wrong. Scene calls for "EXACTLY NINE small tallied flames curving in a single engraved arc that feeds ONE tall unwavering central flame". I counted FOUR flames — four identical, same-size, gold-with-silver-core flame emblems in a dead-straight evenly-spaced horizontal row. There is no arc, no size hierarchy, and no tall central flame being fed. Because the four repeats are identical and unclustered, it also collapses to a gold smear at 40x40 (verified on a downsample) with no readable silhouette.

*Fix:* Regenerate: nine small tally flames along one curving engraved arc, arc terminating into a single tall unwavering central flame; keep the brushed-steel/silver relief on the arc.

### Badge_marksman.imageset/art.png
Wrong object, and it duplicates its own band-mate. Scene is "a longbow drawn to full anchor with its arrow aligned through one floating reticle ring". There is no bow anywhere — no limbs, no bowstring, no anchor. What renders is a concentric target (I counted 3 gold rings) with a gold arrow flying in from the left, a silver chisel/bar shape behind the impact point, and silver shatter shards. That is the Bullseye scene, not Marksman: at 40x40 Badge_marksman and Badge_bullseye are near-indistinguishable (both read "gold target + horizontal arrow"), which is exactly the intra-band duplication the v5 catalog says it purged when it replaced long_game with bullseye.

*Fix:* Regenerate with the actual longbow: a bow drawn to full anchor, string back, one arrow nocked and aligned through a SINGLE floating reticle ring (one ring, not concentric target rings) so it cannot collide with bullseye's three-ring target.

### Badge_power_to_weight.imageset/art.png (Vego, gold)
A human FIGURE stands on the descending left pan — round head, torso, two arms, two legs, rendered as a solid gold pictogram. The scene text is explicit: "NO figure, NO body, NO face", and the sigil law forbids figures/portraits outright. Compounding it: the specified single cyan #64D2FF flame on that pan is absent (the figure replaced it), and the raised counterweight is a stack of gold weight-plate discs, not the "towering carved stone counterweight" the scene calls for. Result: nothing in the image is the cyan energy accent except the rim outline.

*Fix:* Regenerate: replace the standing figure with ONE steady electric-cyan flame (#64D2FF core #7FE3FF) on the low pan, and swap the plate stack for a carved stone monolith block on the high pan. Keep the gold scale as dominant mass.

### Badge_six_crowns.imageset/art.png (Vego, legendary)
The crown renders SEVEN arcs, not six. I counted 7 tips visually and confirmed programmatically — 7 tip clusters at x≈92, 188, 305, 449 (tallest, centre), 594, 709, 806, all rising from the single flat base band. The scene demands "EXACTLY SIX slender engraved crown-line arcs", and the badge's whole meaning is one arc per strength bucket (6), so the extra arc breaks the criterion mapping as well as the count contract.

*Fix:* Regenerate with six arcs (3 left + 3 right of the flame, no tall 7th centre spire), base band and cyan centre flame unchanged.

### Badge_ember_dynasty.imageset/art.png (Vego, legendary)
Only SEVEN small flame marks descend the throne spine; the scene requires EXACTLY EIGHT (one per consecutive quarter). I counted 7 droplets in a zoomed crop and confirmed by scanning the spine column (x 430-472): the large heart flame spans y133-341, then seven discrete cyan runs at y348-386, 391-428, 433-469, 475-511, 517-551, 556-592, 596-630, then the seat. The one larger near-white-cored flame above them is correct, and the seat is correctly empty (no figure).

*Fix:* Regenerate with eight spine flame marks; tighten their spacing so all eight fit between the heart flame and the seat.

### Badge_in_the_zone.imageset/art.png (Barok, gold)
The stone stack has SEVEN courses, not eight. Counted row by row in a zoomed crop of the stack: 3 bricks / 4 / 4 / 4 / 4 / 5 / 5 = 7 courses. The scene requires "a balanced stack of EXACTLY EIGHT stone courses" (one per required muscle group, minGroups: 8), so the count is both a contract miss and a semantic miss. Mason's square and plumb line above are correct.

*Fix:* Regenerate with eight courses (add one course, keeping the stepped silhouette so the top course still sits under the square's vertex).

### Badge_keystone.imageset/art.png (Barok, legendary)
The arch is short of stones: 5 voussoirs per side + 1 central keystone = 11 blocks total, i.e. TEN voussoirs. The scene requires "EXACTLY TWELVE voussoirs locked by ONE central keystone". Verified by sampling along the arch's mid-radius arc (R=300 about centre 450,505): 5 bright blocks left, the keystone (split visually by its engraved diamond), 5 bright blocks right.

*Fix:* Regenerate with six voussoirs per side plus the central keystone (13 stones), narrowing each wedge to fit the same arc.

### Badge_rival_slayer.imageset/art.png (Vego, gold)
The shattered star's stone face is veined with bright RED/ORANGE lava cracks — measured 0.68% of pixels as saturated red (hue 3-15 deg), with samples RGB (227,46,2), (181,9,1), (140,33,5), and the veins are the second-most eye-catching element after the blade. Crimson/red is reserved for Vexeth and permitted only in Realm_crimson_court, so this is a palette violation, and it is still legible as red at 40x40. Secondary misses on the same asset: the blade is a CURVED sabre, not the specified "straight ceremonial blade", and there is no cyan flame tongue riding its spine (only a rim glow). Star-point count is correct (four).

*Fix:* Regenerate: near-black star fragments with cold cyan fracture light instead of lava veins, a straight double-edged ceremonial blade point-down, and one small cyan flame tongue on the blade spine.

### /Users/borja/Projects/sett-v2/Sett/Assets.xcassets/Badge_momentum.imageset/art.png
Spec (zyn/bronze) is "a single forward-swept lightning bolt cut into EXACTLY FOUR ascending chevron segments". I counted FIVE ascending chevron segments (left-to-right apex heights climbing at approx x=180, 350, 500, 680, 870 of 1254) — one too many. Worse, it does not read as a lightning bolt at all: it renders as a stepped bar chart / cellular signal-strength meter. Downsampled to 40x40 it is unambiguously signal bars — the object identity is lost.

*Fix:* Regenerate: ONE continuous forward-swept bolt whose shaft is scored into exactly four chevron segments (the segments must share a single bolt silhouette with a pointed strike tip, not five free-standing bars). Verify by counting segments in the render before accepting.

### /Users/borja/Projects/sett-v2/Sett/Assets.xcassets/Badge_first_watch.imageset/art.png
Spec (orin/bronze) is "EXACTLY SIX evenly spaced watch-notches engraved along the arc". I counted SEVEN tick-notches crossing the meridian arc: full-image coords approx (128,736), (240,892), (392,992), (624,1036), (844,992), (988,892), (1088,740). Both arc termini carry a tick, which is what pushes the count from six to seven. The lantern, chain and arc themselves are correct.

*Fix:* Regenerate with exactly six ticks, or remove one terminal tick so the arc reads 6. Confirm by counting on the rendered arc, not by trusting the prompt.

### /Users/borja/Projects/sett-v2/Sett/Assets.xcassets/Badge_first_bearing.imageset/art.png
Spec (orin/bronze) is "an engraved hand-bearing compass sighting down one straight course line toward a small horizon star". The generator read "hand-bearing" literally: the image is a fully rendered anatomical HUMAN HAND — knuckles, four fingers, thumbnail, wrist and a studded gauntlet cuff — gripping a pair of draughtsman's dividers. That is a figure/body-part in a sigil, and it is the wrong instrument (dividers, not a bearing compass). The two waypoint notches and the horizon star are present and correct, but they are dwarfed by the hand. Downsampled to 40x40 the emblem is mush: an unreadable gold blob with a vague fist at the bottom.

*Fix:* Regenerate as the instrument alone — a hand-bearing compass (round sighting bezel with a prism/sight vane and a grip stub), no hand, no fingers, no cuff — sighting along one straight course line to a small star, with exactly two waypoint notches on the line. Explicitly negative-prompt "hand, fingers, arm, glove, dividers, calipers".

### Realm_zyn_ascended
COMPOSITION LOCK destroyed. The upper-left third is filled — the bottom ~55% of it is a bioluminescent green/gold tree canopy studded with bright gold sparkle points (peak luminance 247), and the top carries the left arc of the rainbow. Measured: UL-third mean L=41.3 (whole image 85.0), 3.89% of UL pixels above L=100 and 1.42% above L=140. White text contrast against the UL third is 2.7:1 at p99 and 1.4:1 at p99.9 — the worst of all 12. Overlaid WHITE UI text would be flatly illegible over the lit canopy; it would only survive in the narrow dark band across the top ~40%.

*Fix:* Regenerate. Push the regrown canopy and all gold motes out of the upper-left quadrant entirely; keep the upper-left as bare storm sky. Add an explicit negative: 'no foliage, no glowing canopy, no light motes in the upper-left third — bare dark sky only.'

### Realm_zyn_ascended
A full spectral RAINBOW arc sweeps across the top of the frame (roughly x 0.28–0.60, y 0.00–0.14), rendered as a broad multi-band rainbow with a visible RED and ORANGE band, not a contained edge accent. The prompt asked for 'contained prismatic spectral colour at its edges only'; this is a prismatic flood, and it puts red/orange into a non-crimson_court realm — a direct palette-law defect (measured red 0.021% / orange 0.058% of the top region, thin but visibly banded).

*Fix:* Regenerate with 'NO rainbow, NO spectrum band, NO iridescent arc in the sky; prismatic refraction only as a hairline shimmer along the storm disc's outer rim' plus the existing crimson ban restated as 'no red or orange band of any kind, including inside prismatic effects.'

### Realm_vego_ascended
COMPOSITION LOCK broken. Two bright prismatic crystal shards hover inside the upper-left third: a large one at roughly x 0.00–0.13, y 0.14–0.33 (hard-clipped by the left frame edge) and a smaller one at x 0.19–0.26, y 0.24–0.30. Peak luminance 253 on near-white facets. Measured: 1.95% of UL pixels above L=100, 0.78% above L=140; white-text contrast 3.6:1 at p99 and 1.6:1 at p99.9. Overlaid WHITE text crossing those facets would disappear. The other three vego states are all clean here (UL contrast 17.8–19.3:1), so this is the one state that breaks the set.

*Fix:* Regenerate: state 'the hovering fractured shards appear ONLY in the right half and lower third; the upper-left third holds nothing but faint cavern haze — no floating stone, no prismatic edge, no bright facet.'

### Realm_nyra_threshold
The clock dial carries a full ring of legible ROMAN NUMERALS — XII, I, II, III, IV, V, VI, VII, VIII, IX, X, XI are all clearly readable letterforms (X, I, V) around the dial at roughly x 0.55–1.00, y 0.06–0.33. This is a direct violation of the realm law 'NO text/letters/digits/logos/watermark'. Roman numerals are letters.

*Fix:* Regenerate with 'the clock dial bears ONLY plain undifferentiated tick marks and batons — absolutely no Roman numerals, no Arabic numerals, no letterforms, no legible characters of any kind on the dial or anywhere else.' Same guard needs adding to every nyra state prompt, since the same dial recurs.

### Realm_year_one
COMPOSITION LOCK failed. The upper-left third is a mid-value blue-grey dawn sky crossed by high-frequency bare-branch tracery and a lit frosted/green tree — not the near-black winter corner the prompt specified (#070A0F to #0D1420, 'almost no contrast or legible detail at all'). Measured: UL mean L=64.6 versus 6.5–41.3 for every other realm inspected, 5.66% of UL pixels above L=100. White text contrast is 4.6:1 at p99 and 3.1:1 at p99.9 — below WCAG AA for body text. Overlaid WHITE text would remain readable but visibly washed out and fighting the branch tracery; it is the only realm in this set where legibility is genuinely in question across a broad area rather than at isolated hotspots.

*Fix:* Regenerate. Restate the winter arc as literally near-black and push it further: 'the entire upper-left third is deep-winter pre-dawn sky at #070A0F–#0D1420, unlit, empty, no branches crossing it, no frost highlights, no blossom, no lantern glow — it must be the darkest region in the frame by a wide margin.'

### CharacterNyraForm2, CharacterNyraFormFinal, CharacterOrin, CharacterOrinForm2, CharacterOrinFormFinal, CharacterLumaFormFinal (art.png)
Six of the twelve inspected portraits ship with a WHITE / grey alpha-checkerboard background painted into the pixels. The files are opaque RGB (no alpha channel at all), so prep_art_assets.py had nothing to flatten. Sampled corners: NyraForm2 TL=(229,230,230), NyraFormFinal TL=(210,208,209), Orin TL=(249,249,249), OrinForm2 TL=(255,255,255), OrinFormFinal TL=(214,213,213), LumaFormFinal TL=(255,255,255) — and OrinFormFinal/NyraFormFinal/LumaFormFinal show the literal light-grey checkerboard squares the model drew when it was told 'fully transparent PNG background'. CharacterAvatarView.swift:406 renders these inside a Circle over SettColor.cardNested, so the avatar becomes a WHITE DISC; lineupCard (CharacterAvatarView.swift:596) renders them unclipped at 150pt, so it becomes a white square on a dark card. Note the clean split: every prompt that said 'solid full-bleed very dark navy #0a0d12 background' rendered correctly (all 3 Vego forms, ZynFormFinal, corner=(0,3,13)); every prompt that said 'fully transparent PNG background' produced this failure.

*Fix:* Regenerate all six with the Vego/Zyn wording — replace 'Fully transparent PNG background' with 'Background: flat deep navy #0A0D12 filling the entire frame edge to edge' — and add an import-time guard in prep_art_assets.py that rejects any source PNG whose mean corner luminance is above ~40, so a white/checkerboard plate can never land in Assets.xcassets again.

### CharacterOrinFormFinal.imageset/art.png
Orin's two locked identity anchors are both gone in his apex. The doc's anchor list says 'Pose never changes: frontal, symmetric, hands cradling the compass at chest' and 'the brass compass is the ONE gold motif'. The rendered Final has no hands and no compass — the cloak is closed and unbroken from the hood to the bottom crop. Gold has collapsed from 0.32% of pixels in Form I to 0.056% here: a ~6px yellow needle sliver floating in front of a cyan starburst, invisible at 40x40. What reads instead is a generic hooded star-mage; nothing carries 'compass' forward from Form I/II.

*Fix:* Regenerate with the open brass compass explicitly restored in cradled hands at chest — 'both gloved hands cradle the large open round brass compass at his chest, its dial filled molten gold #F5A623-#FFD34D, the cyan meridian line crossing the dial where the gold needle locks' — and keep the star-chart geometry strictly behind him.

### CharacterZynFormFinal.imageset/art.png
Zyn's single defining facial feature is wrong. The locked anchor is 'blade-nosed kitsune-steel face mask, ONE glowing cyan eye slit (#7FE3FF) on the right — the only facial feature, ever. No mouth, no second eye.' The Final renders TWO symmetric glowing cyan eyes. Form I is unmistakably one-eyed; side by side in the same picker the apex reads as a different masked character. Everything else on this asset is strong (dark #0A0D12 background, chunky pixels, correct ~40% frame occupancy, single gold ember trail, no crimson).

*Fix:* Regenerate with the negative hardened: 'EXACTLY ONE glowing cyan eye slit on the viewer's right side of the mask; the left eye position is solid black void with NO glow — never two eyes, never symmetric eyes.' Everything else on this image is worth keeping, so this is a targeted reroll, not a redesign.

### CharacterLumaFormFinal.imageset/art.png
A stray, fully disconnected body part is baked into the right edge — a black armored limb/gauntlet column with cyan rim light, running from y≈300 to the bottom crop at x≈1150-1254, touching nothing else in the composition. It belongs to no figure in the frame. Compounding it, the composition is not the specified 'centered, frontal, radially symmetric, frame-filling 90%': Luma's head sits in the upper-LEFT quadrant, the globe occupies the upper right, and the notation column hangs below-left, so the whole piece reads off-balance and the figure occupies maybe 45% of the canvas.

*Fix:* Full regenerate. Add to the negative list 'no detached limbs, arms, hands or body fragments anywhere in the frame; exactly one figure' and restate the framing as 'the head assembly centered on the vertical midline, the notation column directly beneath it, the globe above the viewer-right shoulder'.

## Notable

- **Badge_clean_break** — The one detail the brief emphasizes hardest did not render. Spec: the upper block is "slid decisively sideways so the two halves sit plainly OFFSET rather than stacked in line." In the image the two halves are perfectly in line — the monolith's left and right silhouette edges run continuous and unbroken straight through the cut, with zero lateral displacement. The cut is also a shallow ~20-degree 

- **Badge_limit_break.imageset/art.png** — Spelled-out count does not render. Scene requires "EXACTLY FIVE radial fracture lines escaping the gap". I counted SIX fracture lines that fully sever the ring band — left arm: the crown-side break edge, a mid-left crack (cyan bolt escaping left, ~x160 y655), a lower-left crack (~x230 y930); right arm: the crown-side break edge, a mid-right crack (cyan bolt escaping right, ~x1030 y545), a lower-ri

- **Badge_forge_ladder.imageset/art.png** — Silver rarity cue is entirely absent — the badge reads as a gold-band sigil. Scene ends "with restrained brushed-steel and silver internal relief cues", but the emblem is 100% molten gold plus a cyan rim glow: desaturated (silver/steel) pixel share measures 0.0% of the non-background mass, versus ~2-6% on the correct silver badges in this batch (triple_threat, new_seam, bedrock, long_vigil, clockw

- **Badge_under_the_call.imageset/art.png** — Silver rarity cue entirely absent — reads as a gold-band sigil. Scene ends "use restrained brushed-steel and silver internal relief cues", but the anvil, the notches and the crosshair are all gold on a cyan rim; desaturated (silver/steel) pixel share measures 0.0% of the non-background mass. Tally count is correct: I scanned the notch band and got EXACTLY TEN notches (dark runs at x=362,419,477,53

- **Badge_scanner_breaker.imageset/art.png (Vego, gold)** — Two contract misses. (1) The light flooding through the fracture is white-gold, not the locked electric-cyan accent — the scene states the light behind the crack is #64D2FF with a #7FE3FF core; cyan appears only as a thin outline on the device rim, so the badge's energy accent is missing. (2) The lens is not "crossed by EXACTLY ONE branching crack corner to corner" — it is blown open into a hole w

- **Badge_scanner_breaker / Badge_rival_slayer / Badge_power_to_weight (all three Vego gold)** — These three are stale previous-generation art: 384x384 px, file-dated Jul 27 14:06, while the other nine inspected are 1254x1254 dated Jul 30 09:57. The sigil law specifies 1254x1254. Their content also matches the pre-v5 scene text rather than the current catalog_v5_final sigilScene entries (all three are marked status: retune), which is the common root cause of the three findings above.

- **Badge_the_ascent.imageset/art.png (Barok, gold)** — The three quarry blocks are stacked as a symmetric ziggurat that gets SMALLER with height — widest block on the ground, smallest at the top carrying the engraved summit mark. The scene asks for "a stair of EXACTLY THREE colossal quarry blocks, each cut larger than the one below, climbing toward an engraved summit mark", and the badge's meaning is escalating tonnage T1 < T2 < T3. As rendered the si

- **Badge_singularity_witness / six_crowns / ember_dynasty / atlas_month / keystone / atlas_age (all 6 legendary)** — None of the six legendaries carries a prismatic edge accent, so the legendary tier is visually indistinguishable from gold. Hue histograms over all nine current-gen badges show only two families everywhere — gold 20-59 deg and cyan 180-219 deg — with zero violet/magenta/green pixels; the legendaries' edge treatment (a cyan rim line) is byte-for-byte the same idea as the one on the gold badges high

- **/Users/borja/Projects/sett-v2/Sett/Assets.xcassets/Badge_momentum.imageset/art.png** — Rarity-cue contract violation: momentum sits in zyn's BRONZE band, where the cue must be plain with no silver language, but every one of its five chevrons is filled with a prominent brushed-steel SILVER core inside a gold frame. It reads as a silver-band badge sitting in the bronze slot, which breaks the at-a-glance band ladder against its bronze siblings (quiet_answer, live_current) which are pla

- **/Users/borja/Projects/sett-v2/Sett/Assets.xcassets/Badge_surge_rider.imageset/art.png (also Badge_deload_discipline, Badge_explorer)** — Resolution law violation: sigils must be 1254x1254. These three are 384x384 — roughly 10x fewer pixels — and the imageset Contents.json declares a single universal image with no scale, so iOS upscales the 384px art on every Retina display. Content of all three is otherwise correct (surge_rider: one cresting wave out of one base crescent; deload_discipline: 5 columns with the 3rd short and a cresce

- **Realm_luma_ascended** — A field of roughly 25 invented glyph characters in bright cyan drifts through the sky, concentrated in the upper-left third — closed loops, crosses, hooks and bar-and-circle forms that read unmistakably as an alphabet/notation, i.e. as writing. This violates 'NO text/letters/digits'. They are also the brightest thing in an otherwise empty upper-left: 1.05% of UL pixels above L=100, white-text cont

- **Realm_crimson_court** — CROP CASUALTY: the single molten-gold crown-line circlet floating above the throne back — explicitly 'EXACTLY ONE' and 'the only warm note in the frame' — is hard-clipped by the RIGHT frame edge; roughly its right third is out of frame, so the claimed crown reads as a broken arc rather than a complete circlet. The four-pointed aperture's right arm is clipped too. Everything else about this asset i

- **Realm_orin_sovereign** — CROP CASUALTY at the LEFT edge: two armillary pylons are sliced by the frame — one at roughly y 0.52–0.60 with ~60% of its sphere out of frame, and the large foreground one at y 0.68–0.80 with ~35% out of frame. Otherwise this is the strongest asset inspected: upper-left third is near-black (mean L=9.8, 0% of pixels above L=100, white-text contrast 17.4:1) so white text is fully legible; no figure

- **Realm_zyn_threshold** — COUNT CONTRACT violated. The prompt specifies 'EXACTLY THREE faint ember seams'; the render has ~77 distinct ember clusters forming 8–12 separate dotted seam lines scattered across the entire ash field — left foreground (x 0.03–0.10), mid-left (x 0.15–0.24), centre (x 0.38–0.45), and far right (x 0.90–0.95). The 'ONE single tiny green shoot' beside the path bend is correct. Composition lock passes

- **Realm_vego_ascended** — FOCAL ANCHOR DRIFT. The prompt places the levitating throne and dais 'in the LOWER-RIGHT third'; the render is a dead-centre, bilaterally symmetric composition with the throne on the vertical axis. Measured bright-mass centroid x=0.65 against 0.81 (threshold), 0.60 (stirred), 0.72 (sovereign) — and unlike stirred, ascended's off-centre mass is symmetric rather than right-weighted. This is the dire

- **Realm_nyra_sovereign** — The molten-gold clock dial carries Roman-numeral baton marks — groups of one, two and three vertical strokes at the hour positions, reading as I / II / III at full size. Less flagrantly legible than nyra_threshold's dial (which spells out full numerals) but still numeral notation on a surface where the law says NO letters or digits. Composition lock otherwise passes cleanly: UL third mean L=12.8, 

- **CharacterVegoFormFinal.imageset/art.png** — The apex is not a silhouette-level change. The prompt demanded a 'colossal high-backed flame throne — two vertical white-core armrest columns flanking the shoulders, a wide horizontal seat-band behind the elbows, and a tall tapering back-panel rising to the top frame edge' so that at 40px the outline reads as a throne enclosing the bust. What rendered is two isolated white flame pillars at the lef

- **CharacterVegoFormFinal.imageset/art.png** — Gold has spread past 'one strike of gold'. Measured warm-pixel fraction (gold+orange bands, S>0.45 V>0.30) is 3.29% here versus 1.01% in Form I — a 3.3x increase — and it is no longer a motif but a treatment: gold traces every pauldron edge, both bracers, the chest outline, the abdominal segments, the crown and the collar. The figure reads as gold-plated armour rather than a black paper-cut with a

- **CharacterVegoFormFinal.imageset/art.png** — Style match is weakest of the Vego ladder. Compared at native resolution against Form I and Form II (same relative crop, nearest-neighbor blow-up), Form I and Form II both hold hard-edged flat clusters with 2-3 crisp value steps; the Final's flame is smoothly gradient-blended between bands and the gold crown carries soft anti-aliased shading with blended midtones, no visible step boundaries. It is

- **CharacterNyraFormFinal.imageset/art.png** — Silhouette-first is lost. The anchor is a matte near-black navy #10182B body 'defined by rim light', but the whole chassis has been filled with a saturated mid-blue scale/wireframe texture at roughly equal value to the aura, so she reads as a bright blue armoured figure rather than a black paper-cut lit from behind. Separately, the two afterimage echoes rendered as two full-size heads flanking her

- **CharacterNyraForm2.imageset/art.png, CharacterNyraFormFinal.imageset/art.png** — The two hard angular eye-slits render as a scowl and change who Nyra is. Form I has NO eyes at all — a smooth ovoid helmet, black void faceplate, one small cyan forehead dot, reading serene. Both new forms give her two narrow upswept slits that read as an angry glare, and the cast-wide contract in the same doc caps this at 'at most one glowing eye or a single forehead dot'. The word 'serene' is in

- **CharacterVegoForm3.imageset/art.png** — Escalation dips at Form III. Because the aura was deliberately 'compressed', Form III is the darkest and least luminous image in the ladder — on a 40x40 downscale sheet Form II (full-frame blue flame) reads as more powerful than Form III (dark wide mass, small halo). The tier order I < II < III < Final does not survive at thumbnail size. Secondary: the gold circlet rendered as a flat, clean, near-

- **CharacterOrin.imageset/art.png, CharacterOrinForm2.imageset/art.png, CharacterOrinFormFinal.imageset/art.png** — Style: Orin is a different medium from the shipped cast. Compared at native resolution on matched crops, the seven 512px Form I portraits use flat hard-edged clusters at ~2-4px blocks with visible step boundaries; Orin's cloak is smoothly airbrushed from navy into black with no discernible steps, his pixel grid is noticeably finer relative to the frame, and his metal (clasps, chains, compass rim) 

- **CharacterOrin.imageset/art.png** — Form I is over-dressed for its tier. The plan specifies iron/bronze = 'matte, unornamented cloak, frayed drifting hem; ZERO trim'. The rendered Form I carries two silver gem-set shoulder brooches, a silver chest chain, silver-trimmed bracers, a silver belt buckle, and a hanging silver-framed gem pendant. That is steel-tier ornament arriving at bronze, which collapses the I -> II material step: For

- **CharacterLumaFormFinal.imageset/art.png** — Style: softest asset in the batch. On matched native-resolution crops, Luma Form I holds crisp flat clusters on the goggle housing; the Final's goggle rims are rendered as smooth gold-and-silver metallic gradients with continuous specular falloff, the hair is soft-edged with blended tones rather than stepped spikes, and the hair has lost its cyan rim entirely. It is the clearest case in this set o

- **All 8 new-form art.png files (Vego 2/3/Final, Nyra 2/Final, Orin I/2/Final, Zyn Final, Luma Final)** — Medium mismatch with the shipped cast at the file level: every shipped Form I is 512x512 RGBA with real transparency; every new form is 1254x1254 opaque RGB with a full-bleed background baked in. In the circular avatar (CharacterAvatarView.swift:406) the clip hides it, but lineupCard (CharacterAvatarView.swift:596) renders the image unclipped at 150pt on a card — so even the correctly-coloured #0A

## Nits

- **Badge_heavy_day** — Spec calls for "a single colossal granite block" bearing "EXACTLY ONE deep engraved fissure running its full height." The render cleaves the block fully into two separate slabs with a wide V-shaped through-void rather th

- **Badge_standing_stone** — Counts and structure are correct — one menhir, stepped plinth, EXACTLY FOUR base stones. But the four base stones carry seasonal pictographs (waves, a spiral, a leaf, a snowflake) that are not in the brief, which asks on

- **Badge_forge_ladder.imageset/art.png** — An engraved sunburst (half-disc with radiating rays) fills the triangular stringer panel on the right. It is not in the sigilScene, which specifies only the stepped profile plus one flame on the top step. It does not vio

- **Badge_high_bench.imageset/art.png (Barok, gold)** — The emblem sits inside a decorative outer ring — an open gold arc sweeping over the top with diamond finials at all four cardinal points — which functions as an outer frame. The rarity contract says gold is plain molten 

- **Badge_atlas_month.imageset/art.png (Barok, legendary)** — Silhouette collision: atlas_month renders as a two-pan balance scale on a central pillar, which at 40x40 is nearly identical to Badge_power_to_weight (Vego gold) — in the thumbnail sheet the two are hard to tell apart. T

- **/Users/borja/Projects/sett-v2/Sett/Assets.xcassets/Badge_full_circle.imageset/art.png** — Spec says the ring is "built from EXACTLY SIX straight carved wellstone slabs joined corner to corner". The six long slabs are there and the course is correctly angular/hexagonal (not a bead circle), and the central well

- **/Users/borja/Projects/sett-v2/Sett/Assets.xcassets/Badge_quiet_answer.imageset/art.png** — Counts are right — I counted exactly two vertically stacked bolts and exactly three echo strokes trailing the upper one. But the spec wants "the lower one fractured mid-shaft and the upper one WHOLE": in the render the u

- **Realm_luma_ascended** — CROP CASUALTY at the right edge: the outermost standing water column is cut roughly in half by the frame, and the observatory sphere's outer orbiting ring clips out at the top right. Right-edge gradient energy is 7.4 ver

- **Realm_zyn_ascended** — Several small dark shapes in the mid-field (notably at ~x 0.63, y 0.376 and ~x 0.60, y 0.63) read as birds in flight at thumbnail scale. At 100% they resolve into leaf and debris silhouettes with no head or body, so this

- **Realm_year_one** — 22% of the upper-right sky and foliage sits in the orange hue band (16–32°, mean RGB [198,171,146]) rather than the art-gold band (32–58°, where #F5A623 is 37° and #FFD34D is 45°). Frame-wide, orange is 32.4% and amber-g

- **CharacterLumaFormFinal.imageset/art.png** — The drifting 'notation glyphs' rendered as letter- and digit-like forms — recognisable G, A, E, L, 7 and 4 shapes are scattered across the field — against the prompt's own negative 'no text, letters, digits, watermarks' 

## Agent summaries

- Inspected 12 badge sigils (all bronze band, so all must be plain — no frame, silver relief, or prismatic edge). 3 fully clean: ember_vigil (counted exactly 4 ascending cyan embers over the gold brazier), twice_struck (counted 3 pillars, 2 mirrored strike bands each, 1 wedge at the center base), take_aim (crosshair over summit with exactly 2 lower-axis range ticks). 6 have blockers, 1 notable, 2 nits. No faces, eyes, figures, or patron likenesses appear in any of the 12, and there is no crimson, red, or orange anywhere — every asset is gold plus cyan on near-black, so the palette and no-figure laws are fully respected. The dominant failure mode is spelled-out counts not rendering exactly: 4 of 12 miss (pilot_light 9 ticks vs 8, standing_orders 5 notches vs 4, ignition 3 spark-rays vs 4, and new_ceiling rendering an arrow where 1 cyan flame was required). Second theme: two assets (new_ceiling, goal_getter) are stale 384x384 files dated Jul 27 that were skipped by the Jul 30 regeneration pass and are undersized against the 1254x1254 spec — both also have content defects, so they need a rerun regardless.

- Inspected 12 badge sigils (all silver band; vego 3, barok 3, nyra 3, torren 3) against their catalog_v5_final sigilScene text. 6 are clean: triple_threat (3 blades / 3 cyan flames), new_seam (1 seam), bedrock (8 blocks in 2 rows of 4), clockwork (12 flame ticks, single-bar hands), long_vigil (2 shield bosses, no figure), bullseye (3 rings, 2 brackets). 6 have defects, 3 of them blockers. No faces, eyes or figures anywhere; no crimson/red anywhere (red pixel share 0.00-0.03% across all 12, orange only as gold/shadow antialiasing); all read acceptably at 40x40 except steady_flame. Dominant failure mode is content, not palette: two assets depict the wrong object outright (peak_week is a bar chart instead of a gantry crane and is a stale 384x384 file; marksman has no longbow and duplicates bullseye's target), one renders 4 flames where 9 are specified, one renders 6 fracture lines where 5 are specified, and two (forge_ladder, under_the_call) ship with zero brushed-steel/silver relief so they read as gold-band rather than silver.

- Inspected all 12 badge sigils (full-size, zoomed crops, and 40x40 thumbnails, with programmatic count and hue verification). 3 are clean against their catalog_v5_final scenes: singularity_witness (exactly three concentric gold rings collapsing to one cyan flame), atlas_age (exactly six strata bands), and high_bench's content (1 colossal + exactly 3 equal benches + sun disc, ring surround aside). 9 have defects, 6 of them blockers. The dominant failure mode is COUNT: four sigils miss a spelled-out count by exactly one — six_crowns renders 7 arcs (need 6), ember_dynasty 7 spine flames (need 8), in_the_zone 7 stone courses (need 8), keystone 10 voussoirs (need 12). Two further blockers are law violations: power_to_weight contains a human figure standing on the scale pan, and rival_slayer is veined with saturated red/orange lava (crimson outside Realm_crimson_court). A secondary systemic cause: scanner_breaker, rival_slayer and power_to_weight are stale 384x384 Jul-27 assets that predate the v5 scene rewrite while the other nine are 1254x1254 Jul-30. Separately, no legendary carries the required prismatic edge accent — all nine current-gen badges use gold + cyan only, so gold and legendary tiers are visually identical.

- Inspected 16 badge sigils (surge_rider, lossless, duty_cycle, deload_discipline, even_trace, steady_state, explorer, full_circle, well_tended, momentum, quiet_answer, live_current, baseline, first_bearing, first_watch, trim_the_sails). 11 are clean on content; 3 blockers, 2 notable, 2 nits. Verified counts, all matching spec unless noted: lossless 2 mirrored arcs + 1 rest line; duty_cycle 4 blocks (2 up, 2 down); deload_discipline 5 columns with the 3rd short; even_trace 6 identical peaks inside 2 band-lines; steady_state 3 peaks then flat; explorer 4-point rose over 2 dumbbells; full_circle 6 slabs; well_tended 6 stones + 6 drops in one row with bucket at right; quiet_answer 2 bolts + 3 echoes; live_current 4 outward nodes with consistent clockwise current and an empty centre; baseline 3 depth-notches; first_bearing 2 waypoint notches; trim_the_sails 4 guide-notches. MISCOUNTS: momentum has 5 chevron segments (spec: exactly 4); first_watch has 7 arc notches (spec: exactly 6). No crimson/red/orange anywhere — a hue scan over all 16 found red-range pixels only as sub-0.1% anti-alias fringe, and all backgrounds are correct near-black. No faces or eyes anywhere. The one figure violation is first_bearing, which renders an anatomical human hand and gauntlet cuff. Dominant failure mode is literal-minded prompt reading: the generator turned "hand-bearing compass" into a hand holding a compass, and turned a segmented lightning bolt into free-standing signal bars — both then also failed the 40x40 legibility test. Secondary systemic issue: 20 of 102 badge arts (3 in this sample) are still legacy 384x384 instead of the required 1254x1254.

- Inspected all 12 realm backdrops visually at full resolution plus targeted zooms, backed by per-region luminance, white-text contrast and hue-bucket measurements. 3 are fully clean (Realm_vego_threshold, Realm_vego_stirred, Realm_vego_sovereign); 5 have blockers; the rest have notable or cosmetic issues. The dominant failure mode is the COMPOSITION LOCK on the transfigured/ascended states — every 'ascended' asset inspected put bright detail in the upper-left third (zyn_ascended's glowing canopy, vego_ascended's prismatic shards, luma_ascended's glyph field), because transfiguration prompts scatter luminous debris across the whole sky and the models distribute it symmetrically. Realm_year_one fails the lock differently, by never making its winter corner dark at all. Answering the specific checks: (a) 8 of 12 pass the lock outright with white-text contrast of 13.7:1 or better and zero UL pixels above L=100 — vego_threshold/stirred/sovereign, nyra_threshold, nyra_sovereign, zyn_threshold, orin_sovereign, crimson_court; white text stays fully legible on all 8. It fails on zyn_ascended (2.7:1 at p99, illegible over the canopy), vego_ascended (3.6:1, text vanishes on the shard facets), year_one (4.6:1 broad-area wash, readable but degraded), and marginally on luma_ascended (5.3:1, text strokes collide with glyph strokes). (b) No characters, figures, faces or creatures found in any of the 12; the two bird-like shapes in zyn_ascended resolve to leaf silhouettes at 100%, and crimson_court's four-pointed aperture reads as architecture, not an eye. (c) Text found in two places: nyra_threshold's clock dial spells out a full ring of legible Roman numerals (blocker), nyra_sovereign's dial carries numeral batons, and luma_ascended's sky is filled with invented glyph characters that read as writing — the luma prompt itself asks for 'equation-glyph shapes' and needs editing at source. (d) No crimson outside crimson_court: red-hue coverage is 0.23% or less in every other realm and those pixels are dark desaturated stone (mean RGB ~[75,47,40]), not red light. The single genuine exception is the red band inside zyn_ascended's rainbow. crimson_court itself is exemplary — 1.03% red-hue coverage, 0.066% strong red, mean [88,56,55], dull dried rust rim-lines on black stone, decisively not a red-washed screen. (e) The vego 4-state set DOES read as one place progressing: the stepped-chevron throne with its central diamond emblem, the hexagonal dais, the basalt columns and the hex floor with radiating gold channels are consistent across all four, and the beat sequence is legible (one cyan ember over an empty seat -> channels flooded gold with near braziers kindled and far ones dark -> all braziers blazing with a gold crown-line appearing -> dais levitating over a cyan flame ring with the circlet completed). Two wobbles: the natural rock chimney and moonlight shaft dominating threshold/stirred is replaced by a wall of blue flame in sovereign/ascended (defensible as the vent filling), and the colossal carved pillar directly behind the throne in threshold/stirred is absent later. (f) Crop damage is real and right-biased — right-edge gradient energy exceeds left in 11 of 12 files. Confirmed clipped subjects: crimson_court's one gold crown circlet (cut by the right edge, reading as a broken arc), orin_sovereign's two armillary spheres (cut by the left edge), luma_ascended's outermost water column (halved at the right edge), and vego_ascended's large prismatic shard (cut at the left edge).

- Inspected 12 portraits (Vego I/II/III/Final, Nyra I/II/Final, Orin I/II/Final, Zyn Final, Luma Final) plus the Zyn and Luma Form I baselines for style reference, using full-size reads, native-resolution matched-crop blow-ups to judge pixel grid, a 40x40 thumbnail sheet for silhouette read, and pixel-hue analysis for the palette laws. Only ONE new asset is fully clean: CharacterVegoForm2 (correct dark background, chunky hard-edged pixels, void face, cyan aura, gold collar + crown-line, no crimson). The dominant failure mode is a background disaster: six of twelve assets (NyraForm2, NyraFormFinal, Orin, OrinForm2, OrinFormFinal, LumaFormFinal) are opaque RGB with a WHITE or literal alpha-checkerboard background painted into the pixels — they will render as white discs/squares in the dark UI. The split is perfectly explained by prompt wording: every prompt that said 'solid full-bleed dark navy #0a0d12' came back correct, every prompt that said 'fully transparent PNG background' came back white. Beyond that: three identity breaks (OrinFormFinal has lost the cradled compass AND effectively all its gold, ZynFormFinal has two eyes where Zyn's one-eye slit is a locked anchor, LumaFormFinal has a stray disembodied armored limb welded to the right edge). On (c), the style question: Vego II and III genuinely match the chunky 512 medium and Zyn Final is close; Vego Final, Luma Final and all three Orin images are measurably smoother — airbrushed cloth, gradient-shaded metal, finer grid — and will read as a different medium beside Form I. On (d) faces are void everywhere, but Nyra's new twin eye-slits read as a scowl and exceed the cast's 'at most one glowing eye' rule. On (e) crimson is clean across all twelve (red pixels <0.02% everywhere, all of it gold anti-aliasing) and cyan is correct, but gold discipline fails at both ends — Vego Final triples its gold footprint into gold-plated armour, while Orin Final and Zyn Final shrink theirs below thumbnail visibility. On (f) Orin belongs conceptually — hooded bell silhouette, void face, cyan rim, single compass motif, reads at 40px — but not in rendering, and his Form I is over-ornamented for bronze.
