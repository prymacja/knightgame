# Fallen trees (Abbey4)
Ten independent hollow/rotted timber meshes derived visually from the existing standing species in `abbey4/art/trees/pack_01` and `pack_02`. No standing sprites are rotated, scaled, or sampled for textures. In wilderness `TREE_PATHS` order: birch, dead ash, fir, oak I, willow, beech, chestnut, hornbeam, linden, oak II.

The source maintains crooked tapered bark tubes, annular broken ends, snapped root/limb forks, and inward-facing cavity surfaces. Large decayed species have irregular open splits revealing the rotten cavity from overhead; moss is restricted to oak I, willow and linden, with small bracket fungi on oak I, beech and oak II. The pale birch has dark interrupted transverse bark marks; fir is narrow, reddish and densely branched; beech retains smoother light bark; old oak and chestnut have deep longitudinal grooves. Colors are a subdued quantized native pigment ramp, with stable procedural bark detail and fixed upper-left light rather than a black outline.

## Reproduce
From repository root, with Python 3, NumPy and Pillow:

```bash
python asset_sources/fallen_trees/bake.py --contact /tmp/fallen-trees-review.png --mesh-json /tmp/fallen-trees-mesh.json
blender -b -t 1 -P asset_sources/fallen_trees/blender_source.py -- /tmp/fallen-trees-mesh.json
```

The Python source is the authoritative deterministic mesh generator and CPU orthographic raster; the included **Fallen Trees.blend** has the exact ten editable polygonal models, each with a ground origin, named mesh and separate material assignments. To export the Blender model data without re-rendering the atlases, pass `--skip-bake --mesh-json ...`. The Blender viewport's materials have the base pigments; the native raster applies the procedural surface detail and fixed lighting.

## Runtime contract
Each index supplies `fallen_<index>.png`, `fallen_<index>_spec.png` and `fallen_<index>.json` in `abbey4/art/wilderness_props`.

- Eight horizontal 112×112 native cells, identical ground anchor (56,66).
- Canonical physical coordinates: native texels, +X east, +Y south, +Z above ground. Heading zero faces east and the rest advance clockwise at 45-degree intervals. One native texel is two world units.
- Orthographic shear projection: screen x = ground x; screen y = ground y − z. The raster uses depth y+z, geometrical visibility and upper-left world lighting for all rotations.
- Color and material coverage register exactly; R/G of the material atlas encode bounded relief gradients and B encodes the winning surface's true world height / 128.
- `capsules`: [ax, ay, bx, by, radius] in native canonical model coordinates. Substantial branches can contribute their own capsules, not thin fork tips.
- `shadow_points`: integer-native lattice samples of the exact model triangle surfaces, with surface subdivisions spaced no greater than one native texel. Includes ground contact, hollow ends, bark ridges and broken branch geometry. `height` is maximum actual mesh z in native units, not screen sprite height.
- `audit.json` records each of 80 pose bounds, per-model maximum height and shadow/capsule counts. The bake asserts all masks match, all frames have transparent padding, all frames are silhouette-connected and distinct. Raster-only isolated fragments of at most five texels are discarded rather than decorating the transparency.

World scene integration and actual game captures belong to the wilderness runtime and game tests.
