# Native serpent family

Three separately editable animated models, built from original procedural swept meshes (not resized existing dragons or flat sprite rotations):

* **Giant Snake**: long sinuous tapered body, dark olive dorsal pattern, ochre belly scutes, wedge skull, amber eyes and articulated lower jaw. Low slither, then cobra-like raised neck and forward bite. The tail stays planted while the front body arches.
* **Two-Legged Snake**: the same body scale with a wider shoulder/trunk, compact horned dragon-like head and two jointed clawed forelimbs. Forepaws plant and alternate while slithering, brace or lift under the raised neck; there are no hind legs.
* **Winged Snake**: slender serpent with two folded rust-brown, jointed bat-like membranes and actual spars. Wings flare and broaden during the bite preparation, then fold back during recovery without changing attachment or topology.

The ground projection is the game-aligned orthographic east convention (x, y-z). World units are twice the authored native sprite texel scale. The mid-body planar anchor remains stable. Fixed arc-length tangent integration drives slithering and the pitch curve raises the front neck without elongating the weapon-like body. The skull and jaw dimensions remain constant, with real articulation. All three are chest-height at full raise: exact model z maxima 52.7, 54.6, 52.7 world units. The bite contact is phase .5 (Strike frame 8); maximum jaw gape frame 7, raised anticipation frames 3-6, recoil/recovery 9-15; wing flares 2-8 then folds.

Each creature uses eight directions E, SE, S, SW, W, NW, N, NE, with 50 animation poses and 400 directional frames:

| Clip | Poses |
|---|---:|
| Idle | 8 |
| Walk | 12 |
| Strike | 16 |
| Recoil | 6 |
| Fall | 8 |

## Build

Run from the root with Blender 5.3 (adjust installed path; use its NumPy):

```powershell
$shadow = Join-Path $env:TEMP 'knightgame-serpent-shadows'
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' -b --python-exit-code 1 --python asset_sources/snakes/bake.py -- $shadow
godot --headless --editor --path abbey4 --import
godot --headless --path abbey4 --script res://tools/bake_snake_masks.gd
godot --headless --path abbey4 --script res://tools/snake_art_test.gd
```

Optional `--species giant_snake` (or either other ID) rebuilds one species, including separate audit. `--preview-only` produces internal turnaround QA sheets in the provided output directory, not production sprites. Each .blend retains actual fixed-topology editable shape keys, physical materials and timeline markers. Each .tres contains clip spans, per-pose trimmed rectangles, and registered ground anchors. The code rasterizes at native pitch with 2x coverage sampling, stepped form lighting, muted colors and stable ordered dithering, **without black outlines**. Lossless packing trims only transparent space, with two native texels of clear padding around every box. The three RGBA planes have identical alpha; raw categorical material page R contains indices 1 scales, 2 eye/socket, 3 underside/mouth, 4 teeth/claws/horn, 5 wing membrane. The matching material page encodes projected normals and gloss. The baked alpha hit masks are exact imported texture alpha and avoid runtime setup stalls.

The offline raw shadows use the same actual posed triangles as the sprite, rotated canonical east. Per species the requested output directory contains `{id}_tiles.bin` (50 sequential 48x48 RGBA byte tiles, 460,800 bytes) and `{id}_bounds.json` (50 bounds in x/y/z, cell=4, zmin=-16). Each texel stores 32 vertical-occupancy bits, little-endian RGBA; xy spans -96..96 and z -16..112. These are inputs to the shared runtime enemy-shadow resource; never import the raw bytes as normal color PNG. They can be regenerated independently from the editable source.

## Audit

Exact baked contact-sheet evidence: the `*_turnaround.png` files show Idle, Walk, raised anticipation, bite, recovery and settled Fall in all eight headings; `*_motion.png` files retain every frame in the east/SE/S headings at native scale. They are drawn from the actual atlas cells, not artist mockups. Reviewed entire motion paths, the body/ground/arm/membrane continuity and all eight directional silhouettes; independent critic passed; one internal iteration refined small head/foreclaw proportions and broadened the edge-on wing flare. An early Fall cell touched the safety-cell margin; the final safety cell is 88x88, anchor 44,51, with no native scale change.

- Final full native raster: 400 frames each; actual vertex-to-sprite bounds max/median native errors 1.189/.651, 1.475/.635 and 2.406/.651. No clipping or remaining disconnected raster components; the winged variant removes only 14 single-texel isolated subpixel flecks over all 400 frames (at most one per pose).
- Packed atlas sizes 768x737, 768x787 and 768x821, eliminating about 81.7%, 80.5% and 79.6% of the padded atlas texels. All 400 frames in all three planes per creature were reconstructed byte-for-byte against the original native safety cell.
- Actual headless Game Flow / Dungeon arena painting resource loader and imported native asset/mask audit: 100 checks, zero failures. This art/source branch does not register enemy profiles or behavior; live combat, actual runtime shadow binding and game screenshots are the integration branch's responsibility. No claim is made that an offline contact-sheet image is an in-game screenshot.
