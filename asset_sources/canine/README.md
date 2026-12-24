# Canine models and native directional bakes

Original parametric geometry, not rescaled image art. `bake.py` builds the editable, part-named shape-key models `Wolf.blend` and `Dog.blend`, each with the five clip timeline markers, and rasterizes their same evaluated meshes into game atlases at a fixed 30-degree orthographic elevation and upper-left light. The short-haired dog has a smaller, narrower frame, hanging ears, thinner raised tail and less pronounced ruff. The wolf has a broader chest, elevated pointed ears, tapered snout and down-swept bushy tail. Eye color is material-specific; red for wolves, pale yellow on black dogs, dark on lighter dogs. An anterolateral eye visibility gate keeps the rear skull free of stray eye pixels. The two species share the lateral-sequence walk joint solver (stance and lifted return; elevated hind hock), and bite articulation rotates the jaw at its hinge as the forequarters advance; the head recoils, then the whole animal settles sideways to the ground during the Fall clip.

Reproduce everything from repo root in Blender 5.3 with its bundled NumPy:

```powershell
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' -b --python asset_sources/canine/bake.py
# Or just one family:
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' -b --python asset_sources/canine/bake.py -- --family wolf
```

Each atlas variant has 352 native 64x64 cells, fixed pivot (32,40), east-first headings E, SE, S, SW, W, NW, N, NE, plus exact material and palette alpha registration. Per clip frame counts: Idle 8, Walk 12, Strike 12 (contact index 6–7), Recoil 4, Fall 8. `*_turn_palette.png` has red byte 1 for fur, 2 for eyes, 3 for teeth; neutral material specular response is shared among color variants. `audit.json` records actual idle bounds, counts and registrations; the `.png` contact sheets show native rasters magnified by integral nearest-neighbor pixels, not runtime sprites. Source `COLORS` provides each fixed fur/eye/teeth palette.

`wolf-shadow.bin` and `dog-shadow.bin` store 44 concatenated 48x48 RGBA occupancy tiles in clip frame order; one tile = 9,216 bytes, row y then x, little-endian 32-height-column bits. Grid = 4 world units, origin (-96,-96,-16), +X forward/east, +Z upward. Mesh triangle sampling at <=1 world unit conservatively voxelizes actual limbs, chest, head and tail without filling spaces between legs. Each companion JSON stores measured occupied bounds per frame, in `[minX,minY,minZ,maxX,maxY,maxZ]` order. This portable input is intended for appending to the existing shared body-shadow resource; it is not a second runtime texture or a cylinder approximation.

Verify native atlas contract with `res://tools/canine_asset_test.gd`. Runtime entity registration and actual light/contact timing are integrated and verified by the creature runtime pass.
