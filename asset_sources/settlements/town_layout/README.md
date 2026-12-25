# Medieval walled town — linked metric layout

A compact late-medieval market borough with its own cathedral close, not a reconstruction of a specific London or Paris neighborhood. Everything is authored in real metres, ground plane XY, +Z up, model main frontage -Y. The default scene is a camera-ready, **editable 3D source study**, not a runtime game map. The model libraries remain independent; every architectural element and furnishing is an unscaled, linked collection. Open `Medieval Town.blend` from the intact settlement directory.

## Historical and layout rationale

- [London Museum, Cheapside: London's original high street](https://www.londonmuseum.org.uk/collections/london-stories/cheapside-londons-original-high-street/) identifies the food and luxury trade along the historic market street and the specialized lanes branching from it; the [Cheapside view with Cross and Conduit](https://www.londonmuseum.org.uk/collections/v/object-99839/a-north-east-view-of-cheapside-with-the-cross-and-conduit-and-part-of-the-procession-of-the-queen-mother-marie-de-medicis-to-visit-her-son-and-daughter-king-charles-i-and-queen-henrietta-maria/) documents the projecting upper floors and shop frontage. The broad paved market with peripheral stalls, well, cross and guild hall leads into tighter streets with shops and workshops rather than scattering isolated buildings.
- [City of Paris, surviving medieval fabric](https://www.paris.fr/pages/sur-les-traces-du-paris-medieval-3584) illustrates timber frames, clerical districts, markets and the stone enceinte. [Philippe-Auguste's wall, Left Bank](https://www.paris.fr/pages/sur-la-piste-de-l-enceinte-medievale-philippe-auguste-rive-gauche-episode-2-2-21081) distinguishes merchant/craft districts from ample religious properties and preserves crooked streets alongside major arteries. This study has a cathedral close with low boundary walls and clear ceremonial forecourt, smaller parish churches with their own lanes, and actual connected street bends.
- [Historic England, Boston](https://historicengland.org.uk/research/current/discover-and-understand/urban-public-realm/boston/) and [Boston's market town research](https://historicengland.org.uk/images-books/publications/boston-lincolnshire/boston-lincolnshire) describe narrow lanes radiating from a wide central market, old burgage frontage and church towers. [Historic England, Leominster](https://historicengland.org.uk/listing/the-list/list-entry/1486465) preserves long narrow plots behind a north-south trade spine. Here, rear workyards follow actual building orientation, with independent storage, wattle or low masonry edges rather than imaginary broad suburban lawns.
- The rectangular defensive plan is a compact planned market borough's enclosure, not a claim that Paris and London had rectangular walls. Four round corner towers, periodically spaced square watchtowers, a principal two-tower gatehouse, two smaller posterns and the northern castle frontage form a continuous wall. The three town exits have real open passage geometry; the castle door is closed.

## Layout

- The ground board is 112 × 116 m; the walled town is approximately 104 × 104 m between curtain centerlines.
- Main market square at (-4,-3) has a generous irregular shape connected to the south commercial spine, west trade street, north residential/church routes and east warehouse road. Its well, cross and awnings leave a substantial open walking/cart area.
- A 42.15 m wide northern castle facade replaces the former north postern and five adjoining wall modules. A short connecting curtain joins the western corner; the castle gate is closed and its accessible 9.5 m-wide processional avenue and paved forecourt are the end of the northern street. Two former houses and their incidental yard details have been removed from the entrance axis, allowing an unobstructed view at the actual low gameplay camera. No castle interior is implied.
- Northeast cathedral close contains a full-sized Gothic Cathedral, low stone boundaries, a separate stone-sett forecourt and peripheral lane.
- Smaller Romanesque and parish churches, bell tower, alms/infirmary, guild market hall, inn, tavern, smithy, varied timber-frame houses, stone retailers and storehouses create a differentiated late medieval settlement skyline.
- 45 buildings, 59 defense modules (including the castle), 97 furnishings, 2 planted/tree assets, 13 explicit rear parcels, 19 human-scale witnesses. There are 222 placed geometry collection instances and 49 distinct geometry asset types. All nine new urban house designs occur at least once.
- Main roads are 5.2–6 m wide, lesser lanes 2.8–3.7 m wide. Market stalls and service yards stay on the side of walking paths. The actual conservative building extents, including roof overhangs, remain disjoint. Rear access and street junctions are traversable by a human-sized clearance disk; the two smaller posterns intentionally have a narrower passage than the main gate.
- 1.75 m dummy figures are review-only size markers. They are not an implied population count or a new character model and should be excluded from a production sprite atlas or NPC population.

## Portable build and metadata

From the repository root:

```sh
python asset_sources/settlements/town_layout/design_town.py
blender -b -t 2 --python asset_sources/settlements/town_layout/build_town_layout.py
python asset_sources/settlements/town_layout/validate_town_plan.py
blender -b -t 2 --python asset_sources/settlements/town_layout/validate_town_blender.py
```

The plan generator reads the exact metric source manifests. No models are rescaled to fit a lot. `Town Layout.json` is the authoritative deterministic geometry plan: `instances` records source file/collection, metric `x,y,z`, positive Blender Z rotation in degrees, local bounds, transformed footprint and semantic group; the 8-direction bakes use the corresponding world rotation. Every non-witness instance lies on one of the eight 45° headings. `ground.polygons` and `road_polygons` are ordered planar layers; `street_paths` records centerlines and widths. The roof footprint conservative rectangle is for design validation, not a finalized game collision mesh or occlusion mask. `burgage_plots` and `entries_m` retain the stable world-space plan. No placeholders are accepted in the final data.

The linked file retains the source relative paths `//../...` and 24 organized local instance groups. Continuous source paving UVs repeat at 2.6 m for real fist-sized cobbles and setts, 6 m for the packed earth and grass. Materials remain linked/packed; no external web assets, runtime scripts or gameplay state. There is no baked CRT effect.

Five source camera studies are named in the file: aerial, orthographic plan, market at fixed native 24 px/m with 30° elevation, west gate street close-up, and cathedral forecourt. The native market camera is 1200 px across a 50 m horizontal orthographic span; it is a projection/scale witness, not a game screenshot. For final pixels use the independent directional sprite bake with the same physical asset scale. Add `-- --render` to the Blender build command for all five images written into the temporary directory or `-- --render-market` for the native market alone.

## Verification

The standalone plan audit rasterizes roads at 8 cells/m, subtracts all conservative solid footprints and actual measured gate passages, erodes by 0.25m for a pedestrian clearance radius, then flood fills from the market. It confirms connectivity of all district entries and each outside-gate witness, each building's forward street approach, pairwise non-overlap, no building over road, disjoint rear parcels, and complete centerline coverage around the perimeter.

The Blender reopen audit independently checks every linked collection, ground pivot, exact local bounds, rotation, placement, unit scale and portable source reference. It casts 60 rays (20 per open gate) at different heights/lateral offsets against actual gate **and neighboring curtain/tower geometry** to catch blocked passages even when the planar metadata looks clear. The revised castle-town audits passed 23,545 plan assertions and 2,779 Blender reopen assertions with zero failures, including 20 closed-portal hits and 841 densely spaced northern enclosure geometry rays. Actual aerial, market, cathedral close and west-street views were inspected as well; the visual audit also found and corrected inadvertent repeated gaps in adjacent stone/wattle boundary modules. the market's initial over-fine paving was corrected by enlarging the physically repeated tile dimensions, not stretching any model.
