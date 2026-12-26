# Lord’s Will — Metric medieval settlement source kit

Editable Blender source kit, now used for the native playable settlements. All assets use metres (**1 Blender unit = 1 m**), +Z up, -Y frontage and a local ground-center collection pivot. The original models are not imported directly into the game: the native raster pipeline compiles scene-specific directional crops and ground tiles instead. The libraries are independent; model geometry, materials, roof tiles, masonry and fittings are editable in the original collections. `Settlement Review.blend` links the sources with portable project-relative paths and contains two metric study scenes: a town market frontage and a rural croft with houses, lane, gardens, well and shed. Open the source libraries to edit individual geometry, or append individual asset-marked collections into a new scene. The review scene uses collection instances and has no scaled copies or game-state dependencies.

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

Run `blender -b --python asset_sources/settlements/validate_kit.py` from the repository root. The completed kit passed 1,938 checks with no failures, including collection inventory, metric bounds, ground pivots, geometry/material assignments, packed textures, portable linked libraries and unscaled review instances. Front/back and integrated study renders were reviewed visually. The editable models remain source assets; geometry is baked separately.

## Expanded walled town and native directional bakes

The next source pass adds 20 architecture assets: nine `urban_houses` collections inspired by late-medieval London, Paris and comparable surviving boroughs, ten `stone_architecture` collections (merchant/storehouse, older church, watch and bell towers, passable gate, modular walls), and a complete Gothic cathedral in `cathedral`. Each has its own measured manifest, original editable Blender file, reproducible builder and research references. Together the earlier and expanded kits have 77 geometry asset collections, nine material swatches and a human-height witness.

The new [walled medieval town](town_layout/README.md) is a linked metric Blender scene with a central market, differentiated trading and church districts, burgage plots and a connected gate/street system. Open `town_layout/Medieval Town.blend` with the full settlement directory present to preserve its relative library paths. `Town Layout.json` contains exact metre positions and frontages, path polygons, building footprints and source asset keys.

The [directional bake](bake/README.md) produces true eight-angle native transparent pixel sprites for each geometry collection, at 24 native px/m and 30° elevation. Ordinary PNG pigment and registered material maps plus JSON frame anchors are distributed in lossless archives, with source hashes and validation. Extract the packs for individual images, or regenerate selectively from the editable sources. The original bake was a source-only asset pass; the [runtime map compiler](runtime_maps/README.md) now connects its needed frames to actual gameplay.

Design sources complement the original references: [Paris City Hall's medieval architecture guide](https://www.paris.fr/pages/sur-les-traces-du-paris-medieval-3584) and [Paris Musées' historic wall/street map](https://www.parismuseescollections.paris.fr/en/node/638366), [London Museum's Cheapside history](https://www.londonmuseum.org.uk/collections/london-stories/cheapside-londons-original-high-street/), [Historic England's medieval town plans and market at Leominster](https://historicengland.org.uk/listing/the-list/list-entry/1486465) and [Market Square at Leighton Buzzard](https://historicengland.org.uk/listing/heritage-gateway/results/record/0ee11c0-1706-4afb-977b-dfa33ddc8867/MBD16825), and [MIT's visual architectural study of Chartres](https://dome.mit.edu/handle/1721.3/68151). The layout is a fictional compact bishop's town, not a reconstruction of metropolitan London or Paris. Its broad square, narrow plots, trade lanes, church close and perimeter walls are deliberately combined from historically plausible precedents.

### Northern castle
The [castle frontage](castle/README.md) is a human-scale 42.15 m wide, 8.95 m deep, 15.92 m tall stone fortification with a closed recessed gate. The updated linked town swaps the old north postern for the castle and a continuous western curtain connection. Its single south-facing native frame, matching material map and exact source-mesh solar mask are stored in `abbey4/art/settlements/castle/`. It is a facade, not an explorable interior.

### Live settlement maps

The [runtime map compiler](runtime_maps/README.md) now prepares the playable Town and Village maps at the source-calibrated native pitch. It retains exact ground anchors and physical footprints, assigns the existing shop IDs, tiles shadow-combined continuous ground, and records reachable resident spawns. The Town has 209 separately drawn native building/prop instances and the rebuilt Village 76; drainage modules are baked directly into the continuous town ground. The castle has its own closed gate and a broad paved forecourt. See [world-map documentation](../../documentation/world-map.md) for collision, camera, migration and interaction behavior.

The [Cloister](cloister/README.md) is a separate 18.24 m-wide Gothic institutional quadrangle near the cathedral, with an open courtyard, chapel ends and twin portals. Its native image uses the same strongly clustered Vermis finish. The hospital/orphanage destination retains the historic hospital save key. The town compiler now weathers native cobbled/setts verges with whole-cell irregular removal, loose stones and coherent moss/grass intrusion; interior road courses, physical routes and geometry are preserved.

Four selected houses angle toward actual bends; each of the 44 building frontages has protected native cobble apron connected to the street network. The [drainage kit](drainage/README.md) provides 16 native gutter and bridge headings from two editable source collections. Five selective shallow street drain runs and 14 crossings blend into the ground, with pre-shaded native ripple animation sharing the same static solar shadow factor as paving. Six public wells are placed in accessible districts.

The village uses the original roadside combat arena pigment and a loosely arranged, muddy cart-tracked market, cottages and cargo-rich farmyards, with the [small fieldstone parish church](village_church/README.md), open well and simple stalls. Fifteen of the eighteen standing trees are oaks; existing combat tree and cargo sprites replace the newer orchard trees and ornamental crofts. Native low foliage, grass tufts and wet depressions make the ground uneven; the town retains its architecture and uses a smaller number of the same cargo props. No mini-garden objects are shipped into either playable settlement.

### Churchyard and rural furnishing additions

The [churchyard kit](churchyard/README.md) contains three mounded grave forms, gallows and stocks; the [new rural furnishing kit](rural_furnishings/README.md) adds two smaller weathered stone markers and a low woven hazel fence with eight true model rotations. Fifty graves now populate both cathedral-side lawns. The fence is available for user placement in the Village level editor, without changing its authored default plan.
