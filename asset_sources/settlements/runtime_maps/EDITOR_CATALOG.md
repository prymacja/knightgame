# In-game settlement level editor native asset catalogue

The editor catalogue provides actual native scenery poses for the town and
village. It does not rebuild or change the authored settlement layout, terrain,
services or user saves. This compiler is independent of the runtime editor UI.

## Data

abbey4/art/settlements/editor/catalog.json contains schema 1 and a list of
asset records with stable key, readable label, category and available poses.
Each pose has:

- rotation: one genuine authored 45-degree direction. Metric architectural
  0 is source frontage -Y; combat source headings retain their established
  0 E, 45 SE, 90 S, … convention. Fixed one-view trees, foliage and the
  intentional one-sided castle facade have a single 0 pose. No mirror,
  transformed flat sprite, image rotation or independent resizing is used.
- texture: absolute Godot resource path. Optional texture_region
  is a native atlas rectangle [x,y,w,h]. If absent, the full original
  production texture is used. aliases lists byte-equivalent deployed
  standalone map crop paths, including the single-view duplicate headings
  already present on the original instance layouts.
- anchor: native crop's integer ground pivot. rect is the world-unit
  rectangle relative to a placement at=[0,0], i.e. [-2ax,-2ay,2w,2h].
  Native pitch remains 24 texels/m horizontally, 12 texels/m in projected
  depth at the established 30° camera. bounds and every rectangle in
  collision are equivalently relative world-unit [x,y,w,h]. Rectangles
  preserve conservative building geometry, actual existing combat capsule
  strips and genuinely open gate apertures through all eight orientations.
  Noncolliding foliage conventions are preserved.
- sort_offset: relative world y based on foremost actual ground contact,
  or the unchanged combat anchor sorting witness. occlude is the same
  physical height threshold as production.
- shadow: absolute native grayscale projected mask texture path;
  optional shadow_region is its native atlas crop and shadow_anchor
  the independently registered native shadow pivot within that crop.
  These are the actual same physical solar masks used by the source
  settlement compiler or authored combat scenery projection. For added
  scenery, union the placed masks by maximum opacity before applying the
  single shade multiplier (no overlapping double darkening). Gutter/bridge
  ground decals deliberately carry no additional shadow: their physical
  ground pigment handles their shallow relief as in production.

Current inventory includes useful existing native town/village houses,
churches, civic buildings, walls and towers, gates, wells, market and farm
props, the original combat wagons, cargo, trees, vegetation, stumps, fallen
logs and boulders, and the existing shallow drainage modules. It excludes
source material swatches, miniature ornamental crop plots and orchard prop
that were removed from the playable village, the replaced old infirmary,
and human-scale reference witnesses. The actual wicker skep shelter remains
a distinct optional rural furnishing. The additional low wicker fence is a
2 m modular panel with eight actual model directions and thin diagonal
collision strips; two compact weathered gravestones come from the same
new rural furnishings source. Their native texture and physical shadow
regions are shared directly without repacking the existing atlas pages. All original deployed settlement
objects have a corresponding exact pose.

Existing deployed RGB/A values are reused directly from the original crop
where possible. Missing existing combat poses reference the actual source
combat atlas region rather than shipping duplicate crops. Original source
architecture archives supply the other true standardized native orientations
using the current shared Vermis finish. Both the institutional cloister and
the small village church have complete actual 3D source rotations; the seven
additional editor orientations are independently baked from those models,
while the canonical south-facing production frame is reused byte-exact.

Remaining new pigment frames and physical shadow masks are packed into
bounded native atlas pages with a zero guard gutter around each frame.
Byte-identical actual source regions share a crop. Exact indexed PNG
encoding is used whenever a page's real RGBA values fit 256 colors; this is
lossless packing, not a second quantization. Existing source asset dimensions,
alpha, colors, and all ground registration are unchanged.

## Regeneration

From repository root, with Blender 4.3+, Python Pillow, NumPy and SciPy:

```sh
python asset_sources/settlements/runtime_maps/test_editor_catalog.py --source-only
python asset_sources/settlements/runtime_maps/build_editor_catalog.py --work /tmp/settlement-editor-catalog
python asset_sources/settlements/runtime_maps/test_editor_catalog.py --work /tmp/settlement-editor-catalog
godot --headless --path abbey4 --editor --import --quit
godot --headless --path abbey4 --script "$PWD/asset_sources/settlements/runtime_maps/test_editor_import.gd"
```

For staged preparation and reusable physical source projection:

```sh
python asset_sources/settlements/runtime_maps/build_editor_catalog.py --work /tmp/settlement-editor-catalog --prepare-only
blender -b -t 2 -P asset_sources/settlements/pixel_town_preview/project_shadows.py -- --request /tmp/settlement-editor-catalog/requests.json --out /tmp/settlement-editor-catalog/shadows --resume
python asset_sources/settlements/runtime_maps/build_editor_catalog.py --work /tmp/settlement-editor-catalog --compile-only
```

The independent source test checks authorable rotation counts, gate
clearance on all sides and diagonals, real native coordinates, exact atlas
packing and zero guard gutters. The final catalogue audit independently
checks the entire inventory, every pose, all original deployed instances,
exact pigment and original shadow support, atlas regions, physical width and
height and native collision. With --work it additionally verifies every
freshly projected source mesh shadow and added special orientation against
its independently generated native data. Without --work the shipped
catalogue and other original source pose registrations remain testable.

The Godot import test also checks every newly imported atlas page against
its decoded source PNG, byte-exact RGBA after representation conversion only,
and every actual loaded native texture region at the fixed 2x world pitch.
