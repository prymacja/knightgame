# Northern castle frontage

Original editable castle architecture, not a reconstruction of any single historic site. The north end of the borough has a massive late-medieval stone double-drum gatehouse, offset end towers, crenellated curtains and an older square keep behind, with a steep slate stair-turret roof and an eastern domestic hall. The portal has a real shaped stone arch, recessed closed oak doors, forged straps and a partially raised grille. The castle has no explorable interior. It is intentionally authored for one fixed southward projection: the town's north landmark, not a free-rotating equipment icon.

The source is metric with front -Y and Z up, grounded pivot at gate centre in X and the actual footprint centre in Y. Actual full geometry bounds are approximately 42.155 × 8.947 × 15.915 m. The frontage occupies x=-49.077..-6.923, y=49.076..58.024 m in the town's metric plan, with visible forecourt and closed gate approach at (-28,48.5). The original north exit was replaced with the closed gate, while the three other town passages stay open.

## Reproduce

From the repository root:

```sh
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/castle/build.py
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/castle/bake.py
python asset_sources/settlements/castle/validate.py
python asset_sources/settlements/town_layout/design_town.py
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/town_layout/build_town_layout.py
python asset_sources/settlements/town_layout/validate_town_plan.py
blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/town_layout/validate_town_blender.py
```

The native S view uses the same physically calibrated camera and lighting as the eight-direction settlement bake: 24 pixels/metre, elevation 30°, integer ground anchor at (507,385) in a 1014×437 crop. The ordinary PNG trio in `abbey4/art/settlements/castle` consists of pigment, registered material response and a physically projected ground shadow (1179×264, anchor [504,210]). The latter is projected from the actual mesh faces along the same soft upper-left sun, not the flat sprite; the map can use it in a max-union shadow layer without double-darkening. The companion JSON records exact source hash, projection, bounds, frame rect, anchor, material palette and shadow metadata. No texture is enlarged independently or post-processed with CRT effects.

The ordinary full-turnaround archive from the previous pass remains unchanged: the single south-facing castle is a separately produced runtime resource. Source town assembly links relative paths. For the native town composition proof, simply copy the castle PNG/JSON trio beside the existing extracted atlas triples and use the updated town plan.

## Native Vermis finish refinement

The final pigment pass is intentionally more abstract than the direct Blender
raster. `finish.py` attenuates only shallow material-detail differences,
clusters mild coarse stone patina and longer water streaks, and joins minor
warm/cool stone variations. Strong arch, mortar-joint, beam, crenellation and
moulding edges remain legible. The common `runtime_maps/vermis.py` pass then
uses the shared limited hue/value ramps and clustered ordered native-cell
dithering. It is not a reduction in spatial resolution: the exact same crop,
anchor, 317,492 opaque texels, registered material PNG and physical shadow PNG
are preserved. The pigment has 32 visible colors rather than the earlier 119.
No detached pixels, invented outline, CRT treatment or runtime shader change
was introduced. The castle material/shadow PNG hashes, original alpha hash,
limited palette and source hash are verified by the native asset audit.
