# Wilderness stumps and boulders

Five new static stump variants (small birch, broad cut oak, tall split ash,
moss-covered willow, and splintered pine with bracket fungi), plus four
substantial stone variants (granite, slate, lichen limestone and ironstone).
These are separate authored meshes rather than resized existing scenery.

Rebuild from the repository root with Python 3, NumPy and Pillow:

    python asset_sources/wilderness_stumps_boulders/bake.py
    blender -b --python asset_sources/wilderness_stumps_boulders/bake.py -- --blend

The first command makes the native color/material PNGs, physical metadata, a
nearest-neighbor contact sheet and an audit. The second makes the editable
Blender model containing nine named meshes. The canonical procedural mesh is
in the script; geometry edits should be applied there to regenerate both the
atlas and actual shape data together. The Blender objects are arranged apart
for convenience and retain the original native model dimensions.

Geometry coordinates use one native texel per two world units, x east, y
south and z up. The color and material images share a fixed physical pivot,
opaque binary silhouette and transparent padding. Projection is x, y-z with
depth order y+z. Material R/G are relief normals centered on 0.5; B is actual
visible height * 2 / 128; alpha equals pigment alpha. The independent physical
metadata contains the ground anchor, footprint capsules, surface samples at
half-cell quantization and height in native units. Samples include the actual
ground-level undersides, not a projected flat disk. All nine silhouettes
passed connectivity, padding, alpha and sample bounds checks. No extra
heading poses are necessary for these stationary forms.
