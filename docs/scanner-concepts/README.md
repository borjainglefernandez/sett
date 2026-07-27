# Character Scanner Concept Direction

These sheets explore a modular scanner family in which character identity comes
from the chassis silhouette, peripheral reticle rhythm, and a finite acquisition
gesture—not from the workout outcome color.

- `scanner-identity-seven-up.png`: monochrome identity exploration.
- `scanner-workout-fit-seven-up.png`: worst-case workout-content fit exploration.
- `scanner-populated-seven-up.png`: the approved populated visual reference.

The generated sheets are directional art, not pixel specifications. The runtime
geometry below is the source of truth whenever an illustrated proportion differs.

## Individual workout screen contract

- Every character uses the existing **344 × 236 pt** scanner canvas. The scanner
  must not make the non-scrolling Set Player taller.
- Preserve a centered **300 × 150 pt** dark-glass readout envelope (local bounds
  approximately `x: 22...322`, `y: 43...193`) under the complete weight, PWR, and
  reps stack.
- Keep both weight and reps rows' **44 × 44 pt** minus/plus targets stationary and
  unobstructed. A committed weight uses the same leading footprint for its lock.
- Chassis cuts, crowns, nodes, strata, scars, orbit bites, and swept rails belong
  outside the protected envelope. A decorative open rail still needs a closed
  glass vessel beneath the content.
- Do not protrude farther than the current 14 pt left emitter or add character-
  specific controls. Scanner chrome remains non-interactive, accessibility-hidden,
  and subordinate to the parent pane's horizontal set-paging gesture.
- Preserve the shared functional channels: `SCAN -> LOCK -> PEAK` at the top;
  live charge plus LAST, CEILING, and milestone markers on the bottom rail;
  overload cracks; badge etchings; and outcome-color status/telemetry accents.
- Character acquisition motion must fit the existing 350 ms window, settle fully,
  never move the controls, never repeat indefinitely, and have a complete static
  Reduce Motion rendering.
- Character animation must not delay logging, REST, readback, or the existing
  burst/overload choreography.
- Character identity is supplementary. Weight, reps, PWR, outcome, and controls
  retain their existing VoiceOver labels and may not rely on decorative shape or
  color alone.

## Fit-test content

Prototype every chassis with content at least as wide as:

- `999.9 LB` with both steppers
- `PWR 12345` plus `+999`
- `LAST 9999   CEILING 12345`
- `99 REPS` with both steppers
- the rep-cap explanatory line

Then verify all seven in settled, acquiring, committed, PEAK, overload, and Reduce
Motion states at the actual Set Player size—not only in isolated thumbnails.

## Identity mapping

| Patron | Chassis | Peripheral reticle language |
| --- | --- | --- |
| Vego | broad flame-crown crest | ascending heat bars |
| Gosi | wide orbital rotunda with an outer bite | concentric wells and orbit pips |
| Barok | low heavy structural slab | strata and oversized ticks |
| Nyra | landscape bilateral shield | twin calibration rails |
| Torren | sparse horizontal targeting optic | precise crosshair and one peripheral scar |
| Luma | rounded laboratory capsule | circuit-node mesh and contained sensor pods |
| Zyn | swept closed glass with open outer rails | staggered momentum trail |

## Production chassis assets

The seven `ScannerChassis*` image sets are frame-only neutral-metal overlays. They
contain no glass, controls, copy, telemetry, bars, or outcome color; SwiftUI owns
all of those live layers. Each source is delivered at **1032 × 708 px** (3× the
workout canvas), with transparent corners and a transparent central aperture.
`ScannerPerimeterMask` remains the runtime safety net around the protected content.

Home uses `HomeScouterLens` to render the exact same production chassis, live rail,
and protected readout geometry as the workout screen. Callers preserve the native
**344:236 aspect ratio** (about 210 × 144 pt in the reference Home layout), so all
seven identities—including Luma's paired sensor capsule—remain visually identical
without distorting or substituting the generated artwork.

## Generation provenance

The sheets and production chassis were created with the built-in image generation
workflow. Each chassis used the two seven-up sheets as identity references and the
same normalized production prompt:

> Create one orthographic, frame-only scanner chassis in layered neutral gunmetal,
> preserving the named patron's approved silhouette. Adapt it to a 3:2 landscape
> iOS UI canvas; keep all hardware outside x=5–95% and y=16–84%; render the exterior
> and central aperture as perfectly flat #ff00ff for local removal. No glass, text,
> numbers, controls, bars, ticks, UI marks, glow, shadow, color accents, or watermark.

Character-specific clauses locked the flame crown (Vego), bitten orbit (Gosi), load
slab (Barok), shield/V crest (Nyra), blade optic (Torren), paired laboratory sensors
(Luma), and swept open tail (Zyn). Targeted edits changed only side-rail or bottom-
ballast geometry when the first pass entered the protected aperture. Chroma removal
used the installed image-generation helper with a soft matte and despill, followed
by neutral-channel cleanup, an exact transparent 3× keepout punch, 1032 × 708
downsampling, and visual/runtime-mask validation.
