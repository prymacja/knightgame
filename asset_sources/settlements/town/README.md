# Medieval town exterior models — original Blender source

Seven grounded, human-scale, late-medieval north/central European building exteriors. These are editable 3D source assets for a **later** native-pixel bake, not sprites, game scenes, or interiors. Front is -Y, up +Z, all dimensions in metres (1 Blender unit = 1 m); collection local origin is the centre of the primary footprint at ground level. A QA-only 1.75 m mannequin stands beside each building.

| Collection | Width × depth × height (m) | Character |
|---|---:|---|
| `Town_Jettied_Burgage` | 4.69 × 8.02 × 10.05 | Narrow three-storey timber-framed shop, upper jetties and red peg tiles |
| `Town_Artisan_Workshop` | 6.30 × 6.29 × 5.09 | Low workshop with broad counter, side lean-to and chimney |
| `Town_Brick_Merchant` | 5.76 × 8.63 × 11.14 | Hanseatic brick merchant house, stepped front/back gables |
| `Town_Hall_House` | 8.27 × 6.52 × 7.28 | Wide richer home, hall roof with paired projecting upper bays |
| `Town_Tavern` | 7.67 × 7.23 × 8.27 | Broad eaves-front tavern, benches, projecting tankard sign |
| `Town_Weaver_Shop` | 5.01 × 7.28 × 7.34 | Two-storey ochre shop with awning and folded hanging cloth |
| `Town_Stone_Storehouse` | 6.21 × 7.96 × 7.85 | Rough masonry store, plank doors, loading hatch and hoist |

Open `Town Buildings.blend`: the default asset gallery shows all seven together, or use individual “Edit” scenes to inspect an exterior. For another Blender scene, append the named asset-marked collection (or use the Asset Browser) and instantiate it at the ground pivot; **do not append the QA mannequin, floor, cameras, gallery instances or gallery scene**. All asset geometry is local; gallery placement is by collection instance only. Mesh groups remain separate by construction function. Individual timber, roof tile and masonry parts are disconnected editable mesh islands. The material slots preserve differentiated wood, lime plaster, weathered clay, mortar, rubble and iron pigments; low-strength object-space noise/bump nodes are procedural, with no external image dependencies. The physical geometry, relief and apertures are independent of any eventual pixel treatment.

Rebuild deterministically with Blender 4.3+:
```sh
blender -b -t 2 -P build_town.py -- --output "./Town Buildings.blend" --preview /tmp/town-preview
```
Omit `--preview` for just the blend and manifest. Preview output contains actual orthographic front-quarter and opposite-quarter renders for **every** model plus the shared gallery. The named collections and exact local bounds, object/mesh counts and material lists are in `manifest.json`.

## Historical references and design choices

Original fictional buildings, not replicas of these surviving structures or reconstruction photos:

- [Sundkøbing, Middelaldercentret](https://www.middelaldercentret.dk/sundkoebing?lang=en) — reconstructed late-medieval trading town, workshops, working street frontage.
- [Historic England heritage record for 41 Shambles, York](https://historicengland.org.uk/listing/heritage-gateway/results/record/8fb85ebe-9746-4e59-beb1-dce060dc26ba/MYO862) — late-medieval high, narrow, timber-framed frontage and jetties.
- [North Cray medieval house, Weald & Downland Living Museum](https://www.wealddown.co.uk/buildings/medieval-house-north-cray/) — late-medieval timber hall form, contrasting materials and chamber bays.
- [Toruń Gothic houses and granaries](https://medievalheritage.eu/en/main-page/heritage/poland/torun-gothic-houses-and-granaries/) — brick townhouse/gable construction and utilitarian storehouse proportions.

A quiet palette of warm, weathered oak, muted/plaster pigment, clay and stone is intentional. Roof tiles are distinct overlapping courses, stone and brick have mortar relief, windows and doors are recessed openings. Every building has dedicated back and side geometry, avoiding billboard facades. Their varied widths/heights, roof orientations and frontage functions are designed to intermix naturally in a street.
