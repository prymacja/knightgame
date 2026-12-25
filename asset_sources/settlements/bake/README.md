# Directional settlement sprites — native, metric source bake

These are the first actual 2D asset bakes of the settlement Blender libraries, not gameplay installation. The editable source geometry remains authoritative. The individual images and their metadata are grouped in small lossless `packs/*.zip` archives for efficient version control. The ZIP entries are ordinary PNG and JSON files, with no custom container format. No game project files are overwritten.

## Native scale and axes

Every separate model uses **24 native pixels per metre**, at the same **30° orthographic elevation** as the existing actor rasterizer. The physical ground origin is projected onto an integer pixel grid. There is no normalized-icon scaling: a three-storey building is taller than a cottage, and the cathedral is intentionally large. The 1.75 m standing human yields approximately 36.4 native vertical pixels before foot depth, in line with the measured native male Wardrobe 35–38 pixels. This is the common calibration for future settlement import; verify in-game when the town view actually consumes the sprites. The game uses two world units per native texel.

- Model source `+Z` up, `-Y` frontage; `+X` world east and `+Y` world north.
- The camera sees from `(0,-cos 30°,sin 30°)`, so `x_px=24*x`, `y_px=-12*y-24*cos(30°)*z`.
- Order matches the actor headings: **E, SE, S, SW, W, NW, N, NE**.
- From the original -Y front, rotate the model about +Z by 90°, 45°, 0°, -45°, -90°, -135°, -180°, -225° while the camera and key light stay fixed in world coordinates. S shows the front. Each heading is a real geometric rendering, not a flip or warp.
- `frames[n].rect = [x,y,w,h]` is the frame crop in its atlas. `frames[n].anchor = [ax,ay]` is **relative to that crop**, in native pixels measured from the top-left corner to the projected local ground origin (pixel boundaries); absolute atlas anchor is `(x+ax,y+ay)`. To place it at ground screen position `(gx,gy)`, paste the cropped frame at `(gx-ax,gy-ay)`. Anchors can be outside an individual trim. Snap screen origin and use nearest-neighbor sampling; do not center frames by their bounding rectangles.
- `metric_bounds` records full three-dimensional source bounds. Images are not automatically collision/occlusion geometry. For runtime, choose appropriate source footprint and openings, and solve overlap, sorting, camera/foreground fading separately. Large structures and passable gates cannot be treated as circular props.

## Pigment and registered material response

Blender Cycles renders actual modeled stone courses, framing, tiles, procedural relief and weathering with a neutral sky and a soft, directional upper-left key. Native hard alpha is extracted at 50% coverage. Thin ropes and wicker rods receive 64 samples and an additional geometry-coverage ridge test to preserve fully connected one-texel silhouettes; no hand-drawn fill outside measured alpha. Color is subdued, stepped to 8-byte channel values with restrained four-texel ordered dither (phase anchored at the projected collection origin). No black outline, CRT, smoothing upscale, vignette, ground shadows or player lighting baked into the images. Palette reduction remains inside the geometric silhouette; nearby materials retain their differences.

`<collection>.png` is the pigment atlas and `<collection>_spec.png` is the exactly registered material response atlas. The latter is a true Blender material AOV (raw, non-color-managed data), classified by source material family and snapped to the discrete authored response palette. Red = response strength, green = gloss, blue = warm metallic tint (below reserved runtime tags), alpha = exact same hard coverage as pigment. This is generic source material response, not final per-prop renderer tag or depth/normal map. It avoids embedding bright specular lobes or fabricating a normal from color alone. Later dynamic lighting should assign the existing renderer's appropriate prop material and receiver tags. Existing runtime lighting is unchanged.

The CUDA/GPU is not required: each asset's directions render as spaced collection instances in an orthographic sheet, splitting automatically when the conservative sheet would exceed the pixel budget. Cells are physically separated beyond their source geometry and conservative light-ray reach so one asset instance cannot shadow the next. The camera mathematically checks projected metre lengths and each anchor before rendering. The alpha-mask trim leaves one transparent pixel of gutter, and the packer preserves every RGBA texel exactly if switching to indexed PNG.

## Reproduce / extract / verify

From the repository root, using Blender 4.3+ and its Python with NumPy/Pillow:

```bash
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/bake/bake.py -- --kit town --samples 16
# Add --asset regex (repeatable) to focus on specific collections.
# Omit --kit to discover all independent libraries under settlements/.
# Add --skip-existing to resume a bake. Do not use this flag for changed source.
python asset_sources/settlements/bake/pack.py pack
python asset_sources/settlements/bake/pack.py verify --source-root asset_sources/settlements
python asset_sources/settlements/bake/pack.py extract --out /tmp/settlement-sprites
python asset_sources/settlements/bake/contact_sheet.py --sprites /tmp/settlement-sprites --kit town --headings S,SE,SW --cols 2 --out /tmp/town-sprite-review.png
```

The Python archive/validation tools require Python 3, NumPy and Pillow. The generated individual outputs in `sprites/` are ignored, as are duplicate extracted atlases. Packs are deterministic in naming and archive timestamps. Each pack contains triples of files and `packs/index.json` records their collection/source names and exact Blender SHA-256, frame counts, dimensions, and SHA-256 per archive. Validation checks every direction, rect/anchor, projected metric bounds, border gutters, alpha identity, binary coverage, material class registry, atlas padding, archive CRC/digest and round-trip metadata. It fails loudly on any mismatch.

## Scope

All selected asset-marked geometry is baked; material showcase swatches and human-height reference standees are excluded. Ground modules represent the source geometry at the same scale; use their original seamless texture maps or dedicated orthographic floor pipeline for repeated contiguous terrain. Compositing ground modules without taking their footprint/gutter into account may produce artificial seams. No runtime, interaction, collision, navmesh or live lighting changes are part of this source-only asset bake.

## Delivered audit (2026-12-25)

Nine metric source libraries, **77 asset collections / 616 native directional frames** (15,615,618 covered native texels), six prior kits plus nine new urban buildings, ten new stone architecture modules, and one full Gothic cathedral. The nine compressed packs total 9,654,040 bytes, including the 3,786×1,982 cathedral atlas (2.65 MB archive with its material map and JSON). The cathedral alone took 124 seconds to render with two CPU threads at 16 samples; typical small props render much faster, and timber buildings in seconds. All 9 exact source Blender SHA-256 fingerprints and complete model-manifest inventories matched, every frame/alpha/geometry/material/archive test passed, and the extracted PNG/metadata triples were independently reopened.

Native front, side, diagonal and rear render reviews preserve jetties, carved windows, fitted roof shapes, nested masonry and flying buttresses. Coverage-component auditing found no detached one-/two-texel islands in the architecture, props, towers or cathedral; the only 32 small isolated islands across all 616 frames are the intentionally independent grain-strip seed heads. Thin draw-well rope gaps initially exposed by the native review were corrected with supported coverage ridges, then verified across all eight directions. No runtime asset or mechanic has changed.
