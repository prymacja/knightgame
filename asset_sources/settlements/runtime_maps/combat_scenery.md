# Shared combat scenery as native settlement art

`CombatScenery` adapts the already shipped combat sprites, preserving every
native pigment/alpha texel and the real ground anchor. It never uses the
settlement Vermis restyle or a resized world-map/Blender replacement.

```python
from combat_scenery import CombatScenery, CATALOG
art = CombatScenery()
image, anchor, metadata = art.pose('Combat_Wagon_Grain', 45)
footprint = art.footprint('Combat_Wagon_Grain', 4.2, -8.7, 45)
collision = art.collisions('Combat_Wagon_Grain', 4.2, -8.7, 45)
shadow, shadow_anchor = art.shadow('Combat_Wagon_Grain', 45)
```

- 43 catalogue entries: ten standing tree species (including both oaks),
  all four wagon states, grain sacks, five stumps, four boulders, ten fallen
  tree forms, individual crate/barrel and their actual existing stacks.
- `rot` is the production combat heading in multiples of 45 degrees:
  **0 E, 45 SE, 90 S, 135 SW, 180 W, 225 NW, 270 N, 315 NE**. Single-frame
  species/props use their existing one view for any heading. No mirroring.
  This is the explicitly documented combat convention, not the independent
  southern-frontage rotation convention of the source building kit.
- Frames are losslessly cropped from `abbey4/art/trees`,
  `abbey4/art/wilderness_props`, or `abbey4/art/dungeon_props`. Metadata
  records the exact source path, crop rectangle, original native anchor,
  direction and projected metric bounds. Trees draw at their actual root
  sort position (`sort_y_offset_native=0`) and the other props use the
  forward physical edge. One texel = two world units; settlement coordinates
  use 24 native px/m horizontally and 12 native px/m in depth.
- Collision comes from the production standing-tree radii, actual outdoor
  model capsules, and dungeon supply footprints. Native, tightly sliced
  conservative rectangular blockers keep empty diagonal shaft/log corners
  open rather than using the canopy or entire sprite quad as collision.
  Exact integer-boundary union reduces overlapping strips without losing or
  adding any occupied native cells (3,578 to 3,007 across all 211 poses).
  The physical native origin snaps once, including fractional metre positions.
- Shadows use the existing `WildernessArt.project_cells` and `tree_cast`
  root-support logic for silhouettes, and `WildernessProps.solar_shadow`
  projected canonical 3D samples for modeled wagons/logs/stumps/boulders.
  The default sun is the same fixed vector as the settlement architectural
  projection, derived in native projected units. The returned shadow is
  feathered .52 native texel as in the other settlement masks; `feather=False`
  exposes the exact binary production algorithm. Place the shadow at the
  same snapped root minus its own anchor and union masks by maximum opacity.

## Verification

```sh
godot --headless --path abbey4 --script "$PWD/asset_sources/settlements/runtime_maps/capture_combat_scenery.gd" -- /tmp/combat-oracle
python asset_sources/settlements/runtime_maps/test_combat_scenery.py --oracle /tmp/combat-oracle --preview /tmp/combat-scenery.png
```

The independent Godot oracle calls the actual production art registries and
shadow functions rather than the adapter. It exports every native direction,
actual registered shadow mask and physical footprint. Transparent outer
padding may differ by one texel from floating-point math, which is why the
raw shadow test compares the actual occupied texels at the registered anchor
rather than incidental empty edge pixels. Source RGB underneath alpha=0 is
preserved unchanged by the adapter even if Godot's PNG exporter normalizes it.
