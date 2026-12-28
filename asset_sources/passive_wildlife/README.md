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

The common-raven revision preserves the articulated bird's original body, flight motion, wingspan and native scale. For identification and anatomy, the [Cornell Lab Common Raven identification photographs](https://www.allaboutbirds.org/guide/Common_Raven/id), [US Fish & Wildlife Service side-profile photograph](https://www.fws.gov/media/common-raven-sidejpg), and [RSPB Raven photographs](https://www.rspb.org.uk/birds-and-wildlife/raven) informed the heavier, longer black bill, slightly downward pointed tip, elongated throat feathers and graduated wedge tail; no photographs are used as texture pixels or tracing. Two closed black jaw surfaces share seam vertices and taper through a curved distal third to a common pointed tip; this is a subtle raven down-curve rather than an eagle hook. The previous long side-view bill ended horizontally at row 31; each new cardinal Idle pose retains the tip at X 37/18 but curves down 2–3 native pixels relative to the proximal ridge, ending at row 33. Front-quarter projected tips descend to row 40; rear-quarter perspective changes the previously upward tip to row 26. The head stops against the physical ground-contact plane during Peck instead of straightening the curved beak; the last visible tip is at row 38 just above the fixed (28,40) pivot. The plumage uses much darker neutral charcoal and slight cool highlights, not gray or blue feather masses. Mean raw pigment luma drops from the prior revision's 36.93 to 21.55 (0–255), with at least twelve discrete dark colors in every native pose. The small bird is still visible by authored native feather planes under available light.

The stable `crow` ID, two-world-unit texel grid, fixed 56×56 cell, ground pivot (28,40), six Idle, twelve Peck and sixteen Fly frames in all eight directions remain. Fly 0–3 take off, 4–11 flap, 12–15 land. Native ground registration and physical surfaces remain fixed during lift, so the sun shadow visibly moves away from the rising body. The new beak/hackle/tail geometry is re-rasterized together into all paired pigment/spec/palette/mask, 34 physical voxel poses and 34 true mesh solar sample sets; no unrelated caster slots or actor art change. The editable source and regeneration commands are:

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

All unrelated shared model voxel slots are retained byte-for-byte; the 34 bird slots replace their old contents without changing any frame ID. The crow-only bake switches leave the ordinary mammal sheets unchanged. The real graphical Compatibility test samples the identical registered Raven pigment in sunlight, darkness and actual equipped lantern light, as well as native motion, the exact cropped spawner bank and the renamed Studio/spawner labels.


## Tranes

Original mythical bestiary model based on the [Tranes description and manuscript image](https://bestiary.ca/beasts/beast107311.htm). A combative russet hare-like form scales the articulated meshes in model space (1.58× length/height, 1.88× width). Folded ears follow the actual skull, a short faceted steel bucket helmet has its own muted body/rim/slit material registrations and rests over the skull through pounce, recoil and fall. No existing Hare raster is enlarged. The 64×64 native cells keep pivot (32,46) and world pitch two. Six Idle, twelve Run, twelve Strike, six Recoil, ten Fall frames × eight headings = 368 connected paired cells; 46 physical voxel frames. The original shared bake calls keep their default material registration and unchanged old output. Rebuild only this creature:

```sh
blender -b --python asset_sources/passive_wildlife/bake_tranes.py
godot --headless --path abbey4 --editor --import --quit
cd abbey4
godot --headless --path . --script res://tools/append_bestiary_shadows.gd -- ../asset_sources/passive_wildlife/tranes-shadow-manifest.json
godot --headless --path . --script res://tools/bake_bestiary_previews.gd -- --tranes-only
godot --headless --path . --script res://tools/bake_enemy_masks.gd -- --tranes-only
godot --headless --path . --script res://tools/tranes_test.gd
```

The shadow append retained all 1,364 unrelated original poses byte-identically. The editable Tranes.blend and all registered native source sheets are separate from the ordinary Hare and Killer White Hare.

## Grounded defeat animations

The new append-only Fall bank retains every previously accepted texel, atlas cell, anchor and live shadow ID. Four 12-frame eight-heading sequences start from the exact authored standing pixels: forequarters yield and legs fold, head and ears/antlers lower, then the body rolls onto its flank. The raven briefly opens both articulated wings asymmetrically before they settle. Ground registration uses each actual mesh's lowest pose surface and terminal frames are stable; the stag shifts only its Fall UV anchor upward by exactly 12 native pixels to provide clearance (world pivot unchanged). Each new pose has registered pigment, material, palette, masks, lamp voxel geometry, and the raven has independent native solar sample sets.

Reproduce the supplemental cells with `blender -b --python asset_sources/passive_wildlife/bake_deaths.py`. Pack the combined manifest `asset_sources/enemy_shadows/death_manifest.json` with `abbey4/tools/append_bestiary_shadows.gd`, extend `crow_solar_points.res` using `tools/pack_crow_solar_points.gd`, and regenerate the existing wildlife contact masks after import. Old mesh and locomotion resources are untouched.

The bird's closing wings settle against its flank; the new underside and folded feather ramps have subtle ordered native pigment grain, retaining the original near-black appearance. Grounded raven caster height ends at 16 world units, versus 24 at rest.
