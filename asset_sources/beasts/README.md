# Giant rat and giant toad

Rebuild from the repository root in Blender 5.3:

    blender -b --python asset_sources/beasts/bake.py

The editable .blend files are identical shape-key meshes used by the CPU native raster. Their frame timeline contains Idle (1–8), Walk (9–16), Strike (17–26), Recoil (27–30), Fall (31–38). The 8 ordinal headings are east, southeast, south, southwest, west, northwest, north, northeast. The native atlas is 1024×1216, consisting of fixed 64×64 transparent cells and a shared (32,34) ground pivot. Model +Y is forward; each model unit corresponds to one native world texel. Projection x, y−z and a consistent upper-left light are shared with the geometry-shadow coordinate convention; there is no scaled source art or black contour. Broad shade ramps quantize at seven-channel increments, with a small two-by-two dither.

Rat anatomy: broad furred rump, narrower shoulder and tapered snout, rounded ears and dark amber eyes, incisors and attached whiskers, low four-foot gait, articulated tapered banded tail. East-facing rest including tail is 42 native pixels long. Toad anatomy: squat warty olive back, wide face and amber eyes, articulated folded hind thighs, pale gular sac, four-digit splayed forefeet; face and hind limbs are geometry rather than painted-on details. East width at rest is 23 native pixels. Walk is a ground-to-ground hop with height offsets [0,0,.7,3.8,5.8,4,1,0] native units. Both attacks telegraph at frames 1–3, extend into contact at frame 5 (0-indexed) and recover at 6–9. The rat bites, and the toad extends and retracts a muted flesh tongue approximately 8 native pixels beyond its mouth.

Pigment, material and palette use exact registered alpha. The palette index is in red: 1 body, 2 eyes, 3 underside/appendages, 4 teeth/whiskers. The bake explicitly removes disconnected subtexel raster islands, checks full padding and exact material/palette coverage for every native frame, and emits all directional contact sheets for inspection.

Canonical east-facing shadow geometry is supplied as 38 consecutive (48×48×4) raw RGBA tiles, not a row-packed image. Each byte stores eight little-endian vertical occupancy bits of 4-world-unit surface voxels. World bounds X/Y -96..96, Z -16..112. JSON records the per-pose occupied bounds, including the raised body during the hop and the elongated rat tail. Integrate these tiles in the common runtime shadow atlas in clip order; do not resize or color-convert them. Each clip frame supplies all eight visual headings by rotation and one canonical occupancy tile.

No external images are embedded. The geometry is original to the project. Contact sheets provide enlarged nearest-neighbor views for QA; only the native atlas and registered maps are used in play. Runtime registration and actual scene-lit checks are part of the integrated enemy pass.
