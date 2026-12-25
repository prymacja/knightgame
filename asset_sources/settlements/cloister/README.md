# Cloister: hospital and orphanage

An original human-scale late-medieval institutional quadrangle inspired by the
provided engraved medieval building. The long low, two-storey south facade
uses a continuous crenellated parapet, understated staged stone buttresses,
large three-light Gothic chapel windows with actual carved tracery, small
upper ward windows, and two distinct recessed oak doorways with projecting
gabled stone surrounds. Slate-roofed chapel wings and a rear institutional
range with two chimneys enclose a genuine open quadrangle: roofed pointed-arch
walkways, stone paving, earthen court and a small central masonry well. This
is ecclesiastical residential architecture, not a second fortress or a
miniature cathedral. The game uses its exterior only.

## Metric and raster registration

- Geometry bounds: 18.240002 × 11.386953 × 8.13 m, ground Z=0, frontage -Y,
  centered local XY pivot. Original source collection contains 52 editable
  mesh objects and 54,097 faces. Source units are metres.
- Local door centers: (-2.39, -5.143476) and (+2.39, -5.143476); each recessed
  doorway has a 1.18m-wide by 2.42m-high opening.
- Native fixed south view: 440×274 pigment/material images, integer ground
  anchor (220,205), 24px/m and the common 30° orthographic elevation. The
  frames use real geometry, never independently resize relative to a human.
- Physical shadow: 509×198 mask, local anchor (217,126), actual source geometry
  cast along the common settlement solar direction and feathered at native
  scale. The full pigmented geometry and response have equal binary alpha
  coverage; the source hash, material palette and anchor are in the JSON.
- Final pigment uses the shared `runtime_maps/vermis.py` native value and
  hue reduction, clustered ordered dithering and coarse patina. No CRT,
  fake shade on ground, independent lower-pitch sprite or floating pixels.

## Reproduce / audit

From repository root:

```sh
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/cloister/build.py
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/cloister/bake.py
python asset_sources/settlements/cloister/validate.py
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/cloister/validate_source.py
```

The native audit checks the exact source SHA-256, frame registration, hard
alpha, source-response classes, limited shared pigment palette and projected
shadow coordinates. The Blender reopen audit checks metric transforms of
every independently editable mesh object, exact bounds, asset pivot and
materials. It casts rays through the actual two recessed door leaves, the
two chapel tracery windows, the roofless central quadrangle and the truly
open rear gallery arches.
