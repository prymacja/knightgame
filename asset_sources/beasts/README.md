# Giant rat and giant toad

Rebuild from the repository root in Blender 5.3:

    blender -b --python asset_sources/beasts/bake.py

The editable .blend files are identical shape-key meshes used by the CPU native raster. Their frame timeline contains Idle (1–8), Walk (9–16), Strike (17–26), Recoil (27–30), Fall (31–38). The 8 ordinal headings are east, southeast, south, southwest, west, northwest, north, northeast. The native atlas is 1024×1216, consisting of fixed 64×64 transparent cells and a shared (32,34) ground pivot. Model +Y is forward; each model unit corresponds to one native world texel. Projection x, y−z and a consistent upper-left light are shared with the geometry-shadow coordinate convention; there is no scaled source art or black contour. Broad shade ramps quantize at seven-channel increments, with a small two-by-two dither.

Rat anatomy: broad furred rump, narrower shoulder and tapered snout, rounded ears and dark amber eyes, incisors and attached whiskers, low four-foot gait, articulated tapered banded tail. East-facing rest including tail is 42 native pixels long. Toad anatomy: squat warty olive back, wide face and amber eyes, articulated folded hind thighs, pale gular sac, four-digit splayed forefeet; face and hind limbs are geometry rather than painted-on details. East width at rest is 23 native pixels. Walk is a ground-to-ground hop with height offsets [0,0,.7,3.8,5.8,4,1,0] native units. Both attacks telegraph at frames 1–3, extend into contact at frame 5 (0-indexed) and recover at 6–9. The rat bites. The toad retains only a recessed tongue root inside the mouth; its muted flesh ribbon is rendered independently by abbey4/toad_tongue.gd at the actual committed attack distance, with the exact native mouth anchor. The static voxel tiles follow the rebaked body without an artificially fixed tongue extension.

Pigment, material and palette use exact registered alpha. The palette index is in red: 1 body, 2 eyes, 3 underside/appendages, 4 teeth/whiskers. The bake explicitly removes disconnected subtexel raster islands, checks full padding and exact material/palette coverage for every native frame, and emits all directional contact sheets for inspection.

Canonical east-facing shadow geometry is supplied as 38 consecutive (48×48×4) raw RGBA tiles, not a row-packed image. Each byte stores eight little-endian vertical occupancy bits of 4-world-unit surface voxels. World bounds X/Y -96..96, Z -16..112. JSON records the per-pose occupied bounds, including the raised body during the hop and the elongated rat tail. Integrate these tiles in the common runtime shadow atlas in clip order; do not resize or color-convert them. Each clip frame supplies all eight visual headings by rotation and one canonical occupancy tile.

For a scoped toad update, run the Blender command with -- giant_toad, use a manifest containing only the giant-toad tile stream with tools/append_bestiary_shadows.gd, and rebuild the exact mask via tools/bake_enemy_masks.gd -- --toad-only. The Idle preview bank stays byte-identical.

No external images are embedded. The geometry is original to the project. Contact sheets provide enlarged nearest-neighbor views for QA; only the native atlas and registered maps are used in play. Runtime registration and actual scene-lit checks are part of the integrated enemy pass.

## Alternate rat coats

After the original Blender bake (or with its checked-in atlas), run

    python asset_sources/beasts/rat_coats.py
    godot --headless --path abbey4 --editor --import --quit
    godot --headless --path abbey4 --script res://tools/bake_bestiary_previews.gd -- --rats-only

using Python with Pillow and NumPy. The script changes the albedo of the four physical fur/underfur materials using the original specular material values to identify them; their original per-pixel shade and native dither determine the recolored ramp. Flesh, tail, teeth and whiskers, and the original eye colors stay unchanged. All 304 native directional frames retain the exact original silhouette and pivots, and registered material/palette/metadata maps are copied verbatim; gameplay shares the original rat's baked hit mask and canonical geometry. The standalone preview resources crop the native Idle cells without changing pixel pitch.

The giant toad now collapses onto its abdomen rather than rotating its broad horizontal body upright. Its short front and long hind limbs splay out as its head lowers; the eye gleam is extinguished. Rebuild only the 64 Fall cells and corresponding eight true shadow tiles with `blender -b --python asset_sources/beasts/rebake_toad_fall.py`. All other atlas cells and tongue/attack registration are retained.
