# Passive wildlife

Original geometry models of a European brown hare, red-deer hind (Doe), and red-deer stag, generated on the same fixed native pixel grid, world-space voxel geometry, and eight-direction projection as the woodland-beasts pipeline. They are not enlarged animal sprites. The hare has elongated dark-tipped ears, rounded haunches, powerful hind legs, pale/black-backed short tail and bounding gait. The hind has a narrow tapering muzzle, wide ears, cloven hooves and slender ungulate legs; the stag shares anatomically consistent proportions at 110% overall scale, with a thicker neck and branched antlers. One native pixel remains two world units.

Visual reference photographs (not included or copied into the game):
- Sussex Wildlife Trust, [Brown Hare](https://sussexwildlifetrust.org.uk/species/brown-hare/)
- Woodland Trust, [Red Deer](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/animals/mammals/red-deer/) (hind and stag photographs)
- Natural History Museum Wildlife Photographer of the Year, [Rutting Call](https://www.nhm.ac.uk/wpy/gallery/2025-rutting-call?tags=loc.150.154) (red deer antlers)

Build in the repo root:
```
blender -b --python asset_sources/passive_wildlife/bake.py
godot --headless --path abbey4 --editor --import --quit
godot --headless --path abbey4 --script res://tools/append_bestiary_shadows.gd -- ../asset_sources/passive_wildlife/shadow-manifest.json
godot --headless --path abbey4 --script res://tools/bake_bestiary_previews.gd -- --passive-only
godot --headless --path abbey4 --script res://tools/bake_passive_wildlife_masks.gd
```

- Six native Idle and twelve Run frames, each in all eight headings.
- All 144 cells per species use fixed native foot registration, exact matching pigment/material/palette alpha, and no subtexel stray fragments.
- Cells: hare 56×56, ground pivot (28,40); doe 80×80, (40,57); stag 96×96, (48,72); larger cells are transparent margins, not resampling.
- Editable .blend files preserve named geometry and shape-key poses. Shadow tile stream has 18 poses per species and shares the normal actor voxel atlas. Its append utility preserves all other registered model tiles byte-for-byte.
