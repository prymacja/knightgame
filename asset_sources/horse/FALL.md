# Studio horse defeat pose

`blender -b --python asset_sources/horse/bake_fall.py` derives twelve eight-heading native cells from the original jointed horse: the front limbs buckle first, poll/mane lower, rear legs relax, and the barrel settles on its flank. The same geometry transform drives the existing separate linen, heraldic UVs, tack, barding and depth/coverage maps. Five coat pages use the existing material-selective recoloring. The horse's live movement, grazing and idle-action pages are unchanged; the dedicated Fall sheets are loaded only for the detached Sprite Studio and Test area. No horse mortality or ownership mechanism is introduced.

The source includes a standalone editable `Horse-fall.blend` and exact per-pose audit. `tools/horse_fall_art_test.gd` checks 96 native poses, all five coat palettes, all four covering combinations, and the real Studio selector/material/coverage path.
