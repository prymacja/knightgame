# Passive wildlife

Original geometry models of a European brown hare, red-deer hind (Doe), and red-deer stag, generated on the same fixed native pixel grid, world-space voxel geometry, and eight-direction projection as the woodland-beasts pipeline. They are not enlarged animal sprites. The hare has elongated dark-tipped ears, rounded haunches, powerful hind legs, pale/black-backed short tail and bounding gait. The hind has a narrow tapering muzzle, wide ears, cloven hooves and slender ungulate legs; the stag shares anatomically consistent proportions at 110% overall scale, with a thicker neck and branched antlers. Their Run gait uses the existing horse bake’s four-beat hoof phases and joint-length IK against their own slender forelimbs and hind stifle/hock geometry. The Stag charges with a 103-degree articulated neck/head/rack dip below shoulder level, using the same gallop during the drive. One native pixel remains two world units.

Visual reference photographs (not included or copied into the game):
- Sussex Wildlife Trust, [Brown Hare](https://sussexwildlifetrust.org.uk/species/brown-hare/)
- Woodland Trust, [Red Deer](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/animals/mammals/red-deer/) (hind and stag photographs)
- Natural History Museum Wildlife Photographer of the Year, [Rutting Call](https://www.nhm.ac.uk/wpy/gallery/2025-rutting-call?tags=loc.150.154) (red deer antlers)

Build in the repo root:
```
blender -b --python asset_sources/passive_wildlife/bake.py -- --deer-only
# Omit --deer-only to rebuild all three, or use --hare-only for the hare.
godot --headless --path abbey4 --editor --import --quit
godot --headless --path abbey4 --script res://tools/append_bestiary_shadows.gd -- ../asset_sources/passive_wildlife/shadow-manifest.json
godot --headless --path abbey4 --script res://tools/bake_bestiary_previews.gd -- --passive-only
godot --headless --path abbey4 --script res://tools/bake_passive_wildlife_masks.gd
```

- Six native Idle and twelve Run frames, each in all eight headings. Stag has eighteen additional Charge frames (planted telegraph, gallop, brake and recovery). Hare has two extra ten-frame idle gestures, deer one each.
- All 304 Hare, 224 Doe or 368 Stag cells use fixed native foot registration, exact matching pigment/material/palette alpha, and no subtexel stray fragments.
- Cells: hare 56×56, ground pivot (28,40); doe 80×80, (40,57); stag 96×96, (48,72); larger cells are transparent margins, not resampling.
- Editable .blend files preserve named geometry and shape-key poses. Base shadow tile stream has 18 poses per Hare/Doe and 36 Stag poses and shares the normal actor voxel atlas. Independent idle tile streams contain 20 Hare and 10 each Doe/Stag poses. The append utility preserves all other registered model tiles byte-for-byte. Every accepted deer base pixel and voxel tile is retained byte-for-byte across rebuilds.

## Idle variations
The brown hare now has a longer, slimmer torso, longer limbs, tall black-tipped ears, amber eyes and dark-backed elongated tail; these features distinguish *Lepus europaeus* from a compact rabbit without enlarging the native ground grid. See [Mammal Society, Brown hare](https://mammal.org.uk/british-mammals/brown-hare), [Wildlife Trusts](https://www.wildlifetrusts.org/wildlife-explorer/mammals/brown-hare), and the [Woodland Trust standing hare photograph](https://www.woodlandtrust.org.uk/blog/why-do-hares-box). The two new ten-frame clips are Idle Dig (alternating shallow forepaw rakes, not a rabbit burrow) and Idle Alert (hind feet anchored, chest rising around the haunches, forepaws tucked, ears erect and face looking forwards). Doe and Stag now have a ten-frame Idle Paw in which only one foreleg rises, extends and scrapes back along the ground. All three settle back to their normal planted pose. Previous deer pigment/spec/palette and all base shadow tiles are retained byte-for-byte; hare's changed anatomy is reflected in the base and idle voxel geometry and hit mask.

New independent voxel records preserve old absolute base slots:
- `hare_idle`: frames 0–9 Idle Dig (atlas frames 18–27), 10–19 Idle Alert (28–37).
- `doe_idle`: frames 0–9 Idle Paw (atlas frames 18–27).
- `stag_idle`: frames 0–9 Idle Paw (atlas frames 36–45).

The manifest rebuild command above replaces the 18 hare base slots, preserves the deer base slots, and appends the three idle records. Pigment, material, palette, masks and 3D geometry share the original pivots. Idle Dig/Paw take 1.8 seconds and Idle Alert 2.4 seconds in the Studio/Test.

## Killer White Hare (separate aggressive creature)

The Easter-egg `killer_hare` reuses the actual hare's anatomical mesh-generating functions, not its raster. Its own ivory-white fur, pink inner ears and red orbital geometry are baked on the same 56×56 cell, ground pivot (28,40). The neutral eight-heading bounds are exactly those of the wild brown hare. Native strike animates the compressing haunches, launched torso, extended front paws, trailing hind legs and opening lower jaw with small incisors, with contact at frame 6 of 12. It has six Idle, twelve Run, twelve Strike, six Recoil and ten Fall frames, 368 registered pigment/material/palette cells and 46 independently authored physical voxel poses. It is not a recolor-family member or passive wildlife; Painting displays the Run animation for its aggressive moving state, and Sprite Studio/Test use the same gait and attack clock. The normal wild hare and all its tiles remain unchanged.

Rebuild just the special hare without rebuilding the other animals:

```sh
blender -b --python asset_sources/passive_wildlife/bake_killer_hare.py
godot --headless --path abbey4 --editor --import --quit
cd abbey4
godot --headless --path . --script res://tools/append_bestiary_shadows.gd -- ../asset_sources/passive_wildlife/killer_hare-shadow-manifest.json
godot --headless --path . --script res://tools/bake_bestiary_previews.gd -- --killer-hare-only
godot --headless --path . --script res://tools/bake_enemy_masks.gd -- --killer-hare-only
godot --headless --path . --script res://tools/killer_hare_art_test.gd
```

The art audit checks every individual cell for a connected unclipped body and identical material/palette/weapon-contact alpha, exact native spawner crops, unchanged rest dimensions relative to the ordinary hare, visibly white fur and direction-appropriate red eyes, exact closed-hold attack endpoints, mouth aperture at contact, all 46 voxel tiles and actual Studio/Test and Painting contact direction registration. The successful shadow append retained all 1,284 unrelated caster tiles byte-identically.


## Raven (stable crow assets and ID)

Original common-crow articulated geometry, not an enlarged bird raster. The silhouette uses a dark pointed bill, slender throat, curved flight-feather fans, folded wing quills, broad tail and hinged talons on a near-black charcoal and blue-black plume palette. This pigment-only rebake keeps the common-crow-derived articulated geometry and exact existing ID/shape rather than changing old spawn/save semantics. All 31,560 opaque native texels keep their original presence, while mean raw luminance drops from 66.56 to 36.93 (0–255). The relief, IDs, physical shadow and solar pages are byte-identical. The same perspective and two-world-unit texel grid are used throughout. Fixed 56×56 cell, ground pivot (28,40); six Idle, twelve Peck and sixteen Fly frames in all eight directions. Fly 0–3 take off, 4–11 flap, 12–15 land. Native ground registration and physical surfaces remain fixed during lift, so the sun shadow visibly moves away from the rising body. Every model cell has corresponding pigment/spec/palette/mask, 34 physical voxel poses and 34 true mesh solar sample sets. The editable source and regeneration commands are:

```sh
blender -b --python asset_sources/passive_wildlife/bake_crow.py
godot --headless --path abbey4 --editor --import --quit
cd abbey4
godot --headless --path . --script res://tools/append_bestiary_shadows.gd -- ../asset_sources/passive_wildlife/crow-shadow-manifest.json
godot --headless --path . --script res://tools/pack_crow_solar_points.gd -- ../asset_sources/passive_wildlife
godot --headless --path . --script res://tools/bake_bestiary_previews.gd -- --crow-only
godot --headless --path . --script res://tools/bake_passive_wildlife_masks.gd -- --crow-only
godot --headless --path . --script res://tools/crow_test.gd
```

All prior shared model voxel slots are retained byte-for-byte, and the crow-only bake switches leave the ordinary mammal sheets unchanged. The real graphical Compatibility test samples the identical registered Raven pigment in sunlight, darkness and actual equipped lantern light, as well as native motion, the exact cropped spawner bank and the renamed Studio/spawner labels.
