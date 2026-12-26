# Small rural medieval stone parish church

A compact original village church derived from the vocabulary of the existing
Civic Wayside Chapel, Civic Parish Church and Stone Romanesque Church, without
rescaling any larger building. Its rough polygonal fieldstones are individually
modeled against actual lime/mortar wall cores with real arched openings. A low
slate-roofed nave and distinctly smaller east chancel sit behind a squat square
west belfry with a repaired muted brown tile cap, simple stone cross, modest
round-headed oak entrance and small recessed lancets. Narrow staged buttresses,
irregular weathered masonry, sparse quoins and low tread flags are deliberately
plain rural details, not cathedral-like ornament. The open belfry contains an
actual hung bronze bell on an oak frame, positioned to remain visible at the
established low village camera. The exterior does not imply an enterable
interior or any new interactive functionality.

## Metric and raster registration

- Geometry bounds: 6.8 × 10.9 × 7.17 m, ground Z=0, frontage -Y, local centered
  XY pivot. The original source includes 33 separately editable mesh objects
  and 25,736 physical polygons.
- Recessed entrance center: (0, -5.055) m; width 1.18m and height 2.28m.
  The projecting low entrance step ends at the conservative southern footprint
  edge -5.45 m. These are human dimensions, not sprite-relative scaling.
- Native fixed south view: 166×226 pigment/material images, integer ground
  anchor (83,160), 24px/m and the common 30° orthographic elevation. Exact
  silhouette, alpha and material-response geometry are registered.
- Physical shadow: 200×181 mask, local anchor (84,112), actual source mesh
  projected along the same settlement solar direction and feathered at
  native scale. Metadata lists source SHA-256, frame, material palette,
  conservative metric bounds and entrance frontage.
- The final 38-color pigment uses the shared native Vermis hue/value
  reduction, clustered ordered dithering and coarse weathering. No
  independent pitch reduction, smoothing upscale, preapplied CRT effect
  or disconnected stray alpha pixels were added.

## Reproduce / verify

From the repository root:

```sh
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/village_church/build.py
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/village_church/bake.py
python asset_sources/settlements/village_church/validate.py
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/village_church/validate_source.py
```

Open `Village Church.blend` for the editable original fieldstone, roof,
carpentry and bell geometry with a separate 1.75m human-scale witness. Native
assets live in `abbey4/art/settlements/village_church/`, with ordinary PNG/JSON
files and Godot's lossless texture import settings (no mipmap or alpha-border
filling). The native audit passed 25 independent checks. The reopened physical
Blender model passed 122 checks, including rays checking the actual two front
recessed windows, three heights through the real entrance and the native
camera-visible suspended bronze bell.
