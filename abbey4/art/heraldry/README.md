# Vermis heraldic plates (native 128×128)

This is the in-game pixel-art library. All 232 patterns and 263 charges
(including hidden legacy illustrations) have a 128×128 cell. The 16
losslessly compressed Godot Image pages are indexed by `manifest.json`.
The original artwork and the historical source/attribution records in
`heraldry-studio/assets/` are retained, not replaced by invented imagery.

## Art direction

- Historical charges are reference-preserving pixel reinterpretations:
  the original silhouette, anatomy, attributes and negative spaces stay
  intact. A discrete six-step engraved pigment ramp, directional relief,
  hard alpha, ordered stipple, irregular stains and occasional abrasions
  establish a worn medieval manuscript appearance. Deliberately
  polychrome artwork retains its color details.
- Every main charge is individually fitted to the actual tapered heater
  silhouette, using its optical center and largest safe size. A five-pixel
  clearance is required on all sides in both the original and mirrored
  orientation. No cropping, stretching or shield-edge overlap.
- Pattern plates preserve the heraldic geometry of each original vector
  construction, including divisions, ordinaries, furs, semy, and tierced
  regions. They encode the field, pattern and third pigment regions plus
  finely stepped wear, rather than baking a fixed palette into otherwise
  editable artwork. The field extends completely to the heater silhouette
  with no editable painted rim. Deliberate heraldic bordures remain legal
  patterns; charges remain safely inset. The physical shield edge is drawn
  separately by the knight rig. **Charge ink** affects only charge linework.
- No CRT or interpolation is baked into the game plates. The catalog
  previews use nearest filtering. The editor recolors while retaining the
  engraving; selecting 48px preview is a separate low-resolution check.
- The standalone browser studio remains the source/reference editor.
  The native Godot studio has the full new pixel appearance. Existing
  artwork IDs, aliases, metadata, credits and advanced compositions are
  retained. Scope-hidden illustrations remain hidden.

## Data and runtime

`page_00.res`–`page_15.res` contain 16 columns by two rows of 128px
cells, in the same index order as the baked historical catalog. The last
page has transparent unused cells. Each cell has binary alpha. Pattern
RGB grayscale is a region code (third, field, pattern) plus a surface level.
The original outline region code is reserved for legacy compatibility and
never recolored as charge ink. Charge grayscale is a recolorable ink/paint value ramp.

`arms_pixel_catalog.gd` loads the exact typed catalog snapshot `catalog_metadata.res` on demand, then combines the native pages into a shared atlas. The offline source `res://arms_catalog.res` is never needed by the running game. Both metadata resources are emitted by the same historical bake, and the native plate test asserts full typed equality. `pattern_edges.res` is a compact lossless coordinate/value repair
for the original pattern pages, generated from their original vector geometry;
it corrects only field pixels and leaves all 263 charge cells unchanged. New
full bakes already contain the corrected values. `heraldry_studio.gd` composes the patterned shield and main charge
directly at 128×128; no upscaled or blurred sprites. The advanced
composer continues to render the existing historical arrangements, using
native charge artwork and finishing at 128×128. Repeated main charges are
composed as a complete group before any shield clipping; the whole group is
uniformly reduced and gently inset if needed. This keeps every lion or boar
head visible with consistent size. Semé, a repeated field pattern, retains
its customary edge-truncated repeats.

New character arms payloads retain the editable project and their
Vermis-style PNG, with `pixelArtVersion: 1` and `fieldEdgeVersion: 1`. A separate optional
`pigment_png` retains flat region colors and a small charge value ramp.
`heraldry.gd` uses that image for icon, shield and cloth reductions so
grain does not swallow a tiny charge. Old payloads with only `png`
continue to load. Reopening an older known native editable design refreshes
its preview without the painted rim; its saved PNG remains unchanged until
confirmation. Older non-native artwork retains its original image until edited.

## Rebuild / validate

From the repository root:

```sh
node --max-old-space-size=4096 heraldry-studio/tools/game-catalog.cjs
godot --headless --path abbey4 --script res://tools/bake_arms.gd
godot --headless --path abbey4 --script res://tools/bake_pixel_arms.gd
godot --headless --path abbey4 --script res://tools/bake_pattern_edges.gd
godot --headless --path abbey4 --script res://tools/heraldry_pixel_test.gd
godot --headless --path abbey4 --script res://tools/heraldry_outline_test.gd
godot --headless --path abbey4 --script res://tools/arms_composition_test.gd
godot --headless --path abbey4 --script res://tools/studio_bridge.gd
```

To export standalone 128px PNGs for art review, append
`-- --export-plates=/absolute/path/to/output` to the pixel bake.
`patterns/` and `charges/` will contain the corresponding individual
cells. The raw pattern PNGs carry editable region codes; the rendered
shield preview shows the chosen tinctures in their actual weathered palette.

The native plate test checks every cell, binary transparency, mirrored
clearance, pigment PNG and legacy registration, then exports a sample
contact sheet. The existing composition/bridge tests cover historical
references, search, roll, edit, cancel, save/reload and character identity.
The outline regression also exercises every field pattern in both orientations,
charge-only recoloring, the advanced compositor, and old-save preview refresh.

Visual checks: [native shield sample board](../../../documentation/heraldry-pixel-preview.png)
and [Godot knight rig sample board](../../../documentation/heraldry-knight-preview.png).

[Corrected repeated-charge examples](../../../documentation/heraldry-group-fit.png).

## Divided surcoats

Straight **Per pale** (vertical) and **Per fess** (horizontal) selections
also dye the entire surcoat, including the cloth below the belt. The
vertical division follows the round torso as it turns; back and side views
show the correct anatomical side, independently of weapon handedness.
Mirroring the shield pattern swaps the vertical tinctures without mirroring
the charge. The crest overlay contains only its painted charge so it has no
separate rectangular field panel. Shield, armor, opaque cloth coverage,
material relief, existing folds, and all other patterns are unchanged.
The split is derived from the editable arms project on registration; no
new save fields are required. Advanced compositions retain their existing
behavior.

Run `godot --headless --path abbey4 --script res://tools/divided_surcoat_test.gd`
to check both divisions, a mirrored pattern, independent handedness, legacy
profile registration, charge-only projection, unchanged shield pixels, and
320 divided/solid pose pairs across the eight headings.

[Eight-direction rig preview](../../../documentation/heraldry-divided-surcoat.png).

## Miniature crest projection

The native rig samples each of the four half-size crest texels independently
from continuous projected coordinates. Rounding a parent shield row to a
pair of source rows first can replay that pair and produce a detached
crossbar; this is explicitly forbidden. The shield uses a fixed full-inset
UV origin through the tapered rows, and the surcoat's breast/back panel
uses a fixed projection radius so the changing cloth silhouette does
not shift the charge between adjacent rows. Existing palette reduction,
atlas dimensions, charge sizes, occlusion, relief, and save data are
unchanged.

`godot --headless --path abbey4 --script res://tools/heraldry_projection_test.gd`
reproduces the reported red Latin cross on a divided argent/sable field,
tests continuity on the shield and surcoat in all eight directions and
both handednesses, and renders 80 complete assembled poses.

[Before/after comparison](../../../documentation/heraldry-projection-comparison.png).

For the right-hand heater shield, reflected southeast/east pose coordinates
correspond to the actual southwest/west views. The torso-side right steel
rim remains visible in southwest and blocking west. The non-blocking west
carry is shifted two native pixels screen-right and drawn behind the torso,
partially obscuring the lined back and gripping arm. The actual chest-height
**Guard** clip remains unchanged and shows the painted face. The Sprite Studio's separate manual arm-raise
flag does not lift heater shields overhead; it remains available for other
equipment. Other Idle poses and every Guard pose are unchanged. Run
`godot --headless --path abbey4 --script res://tools/right_shield_test.gd`
for both heater materials, both armor/cloth silhouettes, Idle/Guard,
and the regression that manual raise cannot alter the heater carry.

[Right-hand shield pose reference](../../../documentation/right-hand-shield-views.png).
