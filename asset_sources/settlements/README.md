# Lord’s Will — Metric medieval settlement source kit

Editable Blender source only, for the later native sprite bake. All assets use metres (**1 Blender unit = 1 m**), +Z up, -Y frontage and a local ground-center collection pivot. Do **not** import these models into the game or substitute them for the current simplified settlement views yet. The libraries are independent; model geometry, materials, roof tiles, masonry and fittings are editable in the original collections. `Settlement Review.blend` links the sources with portable project-relative paths and contains two metric study scenes: a town market frontage and a rural croft with houses, lane, gardens, well and shed. Open the source libraries to edit individual geometry, or append individual asset-marked collections into a new scene. The review scene uses collection instances and has no scaled copies or game-state dependencies.

## Inventory

| Library | Editable assets | Contents |
|---|---:|---|
| `town/Town Buildings.blend` | 7 | jettied burgage, artisan workshop, stepped brick merchant house, hall house, tavern, weaver shop, stone storehouse |
| `village/Village_Architecture.blend` | 7 | daub cot, log cottage, rubble-stone longhouse, hall farmhouse, threshing barn, raised granary, sheepcote |
| `civic/Civic Buildings.blend` | 6 | Gothic parish church, guild market hall, passable town gatehouse, wayside chapel, open-front smithy, almshouse/infirmary |
| `props/Settlement Props.blend` | 18 | open masonry well, windlass well, sweep well, trough, barrel/bucket, market stand/produce display, signs, wattle fence and gate, stone boundary modules, woodpile, hitching rail, wayside cross, bench |
| `surfaces/Settlement Surfaces.blend` | 23 | eight 4 m terrain/street modules including cobbles, setts/drain, worn market pavers, curb/corner, earth lane, ruts, village green; six construction panels; nine material swatches, 27 packed and separately supplied seamless color/height/roughness maps |
| `gardens/Gardens and Scale.blend` | 5 + scale witness | kitchen croft, grain, fallow furrows, mature orchard tree, shelter with wicker skeps; separate neutral 1.75 m human scale witness |

**Total:** 66 source asset collections including the nine material swatches (57 geometry modules/props/models), plus the scale witness, original build scripts, material textures, dimensional manifests and historical citations in each subdirectory. Preview assembly contains representative examples, not every variation.

## Native bake calibration — later, not applied yet

The existing tunic-clad adult male Wardrobe in actual `Idle` frame 0, with no shield/weapon/hat/cape, measures **35–38 native pixels high** across the eight headings (south-facing 36). The art is projected, not an actual 3D metre figure. Taking a reference adult of 1.75 m, at the established 30° orthographic elevation and allowing for foot-depth projection, a sensible initial common calibration is approximately **24 native pixels per metre**, i.e. 48 world units per metre at the game's fixed 2-world-unit native texel pitch. Before producing actual sprites, verify this in a real capture against the Wardrobe, doors, steps, window heights and existing horse/prop native scale. Never shrink houses independently to fit an arbitrary cell. Deliberately realistic grand 9–11 m tall buildings will be substantially taller than the knight; occlusion and camera treatment are future gameplay decisions.

- Use one consistent projection/camera elevation and fixed native pixel pitch for all buildings and surfaces; make directional variants only when the future map needs them.
- Prepare transparent pigment and registered material maps separately, using geometry/actual anchors; bake lighting/shadows according to the existing game pipeline, not the study's daylight.
- Paving modules are intended to meet at the 4 m nominal footprint; dimension metadata includes minor true edge relief or foliage, not a rescaling rule.
- Preserve restored masonry/wood/reed roughness and silhouette detail at native scale. The models are editable neutral material sources with restrained colors rather than final Vermis pixel sprites, no CRT effect, no rendered shadows baked into the textures.

## Research direction

These are original plausible 14th–15th-century northern/central European designs rather than exact reconstructions. The compact town includes shop/workshop frontage and tall burgage buildings, contrasted with countryside structures built at lower eaves, modest openings and more room for crofts/outbuildings. Anchor references include:

- [Middelaldercentret, Sundkøbing](https://www.middelaldercentret.dk/sundkoebing?lang=en): evidence-led reconstruction of a late-medieval market town and mixed domestic/workshop uses.
- [Lübeck's Founding Quarter archaeological research](https://ads22intarch0.york.ac.uk/journal/issue70/15/full-text.html): northern-European urban development, timber and brick gables.
- [English Heritage, Wharram Percy description](https://www.english-heritage.org.uk/visit/places/wharram-percy-deserted-medieval-village/history/description): peasant longhouses, outbuildings and toft/croft organization.
- [Weald & Downland Living Museum, Hangleton medieval building](https://www.wealddown.co.uk/buildings/medieval-building-hangleton/) and [Bayleaf farmstead](https://www.wealddown.co.uk/buildings/bayleaf-farmstead-chiddingstone/): rural house, farmyard and garden arrangements.
- [Museum of London Archaeology, Northampton market-square excavations](https://her.northamptonshire.gov.uk/Source/SNN116794): medieval stone construction, cobbles, drains, historic water supply.
- [Museum Wales, bee shelter](https://museum.wales/collections/online/object/51d8d120-7e4b-31cf-aaee-35f130b699c5/Bee-shelter/): medieval wicker skeps as a source of honey/wax, sheltered in the domestic garden.

More precise asset references, measured bounds, validation and reconstruction commands are in each library README and manifest. To reproduce the two study scenes from the committed libraries:
```
blender -b -t 2 --python asset_sources/settlements/assemble_review.py -- --render
```
Review renders are written to the temporary directory, not to the runtime art. All library paths stored relative; moving the complete `settlements` folder preserves links.

## Source validation

Run `blender -b --python asset_sources/settlements/validate_kit.py` from the repository root. The completed kit passed 1,938 checks with no failures, including collection inventory, metric bounds, ground pivots, geometry/material assignments, packed textures, portable linked libraries and unscaled review instances. Front/back and integrated study renders were reviewed visually. The source models are not yet runtime assets.
