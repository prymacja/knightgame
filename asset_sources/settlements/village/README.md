# Village architecture — source assets

Seven original editable exterior studies for later metric orthographic pixel-art rendering. These are Blender models, not exported runtime sprites. All geometry is in seven independently asset-marked `Village_*` collections, with one Blender unit equal to one metre, Z up, fronts showing toward -Y and the intended ground pivot at (0,0,0). Open `Village_Architecture.blend` for the gallery and the 1.75 m scale figures. The gallery instances and scale standees are preview conveniences rather than asset geometry. In the Outliner/Asset Browser append the relevant source collection and instance it at the destination ground pivot. `manifest.json` records complete exterior extents (including eaves, stairs, projections), offsets, and names. The very slight negative minimum for the granary stair support is normal ground embedment (under 6 mm).

| Collection | Architecture |
|---|---|
| Village_Cot_Daub | Small cottar house, timber/straw-clay, fieldstone sill and layered steep thatch |
| Village_Log_Cottage | Notched horizontal timber walling and wooden shingles, Eastern/Central European inspiration |
| Village_Stone_Longhouse | Elongated rubble dwelling/byre with separate entrances and rear shelter |
| Village_Hall_Farmhouse | Prosperous timber hall, end chambers projecting beyond the central front, peg tiles |
| Village_Threshing_Barn | Tall agricultural double doors, timber frame and weatherboarded gables |
| Village_Raised_Granary | Compact ventilated storage on staddle-like stone supports, removable wooden steps |
| Village_Sheepcote | Lower livestock shelter, weatherboarding, low stone course and rear shelter |

Each model has editable named mesh parts, subdued materials with local procedural variations and bump, separate roof structure and surface detail, windows/recesses, and detailing on the back and gable faces. All geometry and materials are self-contained; no external textures or photographs are needed. Roofs deliberately vary between layered straw, wooden shingles, and earthen-red peg tiles. These are plausible fictional medieval structures, not replicas of particular buildings; interior rooms and runtime collision still need their own future passes.

## Historical research

- [Historic England/English Heritage: Wharram Percy](https://www.english-heritage.org.uk/visit/places/wharram-percy-deserted-medieval-village/history/description/) — medieval village plot arrangement, earthworks and building foundations; informed small agricultural homes and longhouses.
- [Herefordshire Through Time: village houses](https://htt.herefordshire.gov.uk/herefordshires-past/the-medieval-period/villages/how-were-village-houses-constructed/) — modest cottar scale, timber and wattle-and-daub construction.
- [Weald & Downland Living Museum: Medieval Building, Hangleton](https://www.wealddown.co.uk/buildings/medieval-building-hangleton/) — archaeological reconstruction of a modest house within a working agricultural settlement.
- [Bayleaf Farmstead, Chiddingstone](https://www.wealddown.co.uk/buildings/bayleaf-farmstead-chiddingstone/) — prosperous late-medieval timber-framed farmhouse and projecting end chambers.
- [Barn from Cowfold](https://www.wealddown.co.uk/buildings/barn-from-cowfold/) — near-period barn analogy dated to 1536, not an asserted exact medieval reconstruction.
- [Wolin open-air museum](https://medievalheritage.eu/en/main-page/heritage/poland/wolin-open-air-museum/) — earlier comparand for notched timber/log construction; used as general architectural inspiration, not a reconstruction of a named late-medieval house.

## Rebuild and validate

From the repository root, using Blender 4.3.2:

```sh
blender -b -t 2 --python asset_sources/settlements/village/build.py -- --preview /tmp/village-house-preview
```

Omit the preview argument to generate just the compressed source .blend and manifest. Preview mode renders fourteen orthographic views (front/rear three-quarter) at identical metric scale, with a scale standee and comparison ground excluded from production collections. These are grey-studio source previews rather than final game lighting, CRT effect, or pixel sprite output.
