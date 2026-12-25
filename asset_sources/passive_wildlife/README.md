# Passive wildlife

Original geometry models of a European brown hare, red-deer hind (Doe), and red-deer stag, generated on the same fixed native pixel grid, world-space voxel geometry, and eight-direction projection as the woodland-beasts pipeline. They are not enlarged animal sprites. The hare has elongated dark-tipped ears, rounded haunches, powerful hind legs, pale/black-backed short tail and bounding gait. The hind has a narrow tapering muzzle, wide ears, cloven hooves and slender ungulate legs; the stag shares anatomically consistent proportions at 110% overall scale, with a thicker neck and branched antlers. Their Run gait uses the existing horse bake’s four-beat hoof phases and joint-length IK against their own slender forelimbs and hind stifle/hock geometry. The Stag charges with a 103-degree articulated neck/head/rack dip below shoulder level, using the same gallop during the drive. One native pixel remains two world units.

Visual reference photographs (not included or copied into the game):
- Sussex Wildlife Trust, [Brown Hare](https://sussexwildlifetrust.org.uk/species/brown-hare/)
- Woodland Trust, [Red Deer](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/animals/mammals/red-deer/) (hind and stag photographs)
- Natural History Museum Wildlife Photographer of the Year, [Rutting Call](https://www.nhm.ac.uk/wpy/gallery/2025-rutting-call?tags=loc.150.154) (red deer antlers)

Build in the repo root:
```
blender -b --python asset_sources/passive_wildlife/bake.py -- --deer-only
# Omit --deer-only to rebuild the unchanged hare as well.
godot --headless --path abbey4 --editor --import --quit
godot --headless --path abbey4 --script res://tools/append_bestiary_shadows.gd -- ../asset_sources/passive_wildlife/shadow-manifest.json
godot --headless --path abbey4 --script res://tools/bake_bestiary_previews.gd -- --passive-only
godot --headless --path abbey4 --script res://tools/bake_passive_wildlife_masks.gd
```

- Six native Idle and twelve Run frames, each in all eight headings. Stag has eighteen additional Charge frames (planted telegraph, gallop, brake and recovery).
- All 144 Hare/Doe or 288 Stag cells use fixed native foot registration, exact matching pigment/material/palette alpha, and no subtexel stray fragments.
- Cells: hare 56×56, ground pivot (28,40); doe 80×80, (40,57); stag 96×96, (48,72); larger cells are transparent margins, not resampling.
- Editable .blend files preserve named geometry and shape-key poses. Shadow tile stream has 18 poses per Hare/Doe and 36 Stag poses and shares the normal actor voxel atlas. Its append utility preserves all other registered model tiles byte-for-byte. An explicit extend-last manifest flag permits the existing Stag tail slot to grow without shifting any old indices. Accepted deer Idle pixels and the first six voxel tiles are retained byte-for-byte across rebuilds.
