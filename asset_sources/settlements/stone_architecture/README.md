# Medieval stone architecture

Ten original, editable stonework assets for the existing metric settlement kit. All are asset-marked Blender collections with independent local coordinates (1 unit = 1 metre, +Z up, primary front -Y, local ground center at the origin). These are exterior architecture models for future orthographic pixel-art production, not exact reconstructions or furnished interior levels.

| Collection | Width × depth × height (m) | Character |
|---|---:|---|
| Stone_Round_Wall_Tower | 5.35 × 5.35 × 10.00 | Radial coursed masonry, corbelled upper walk, recessed arrowslits and circular crenels |
| Stone_Square_Watch_Tower | 5.05 × 5.26 × 11.77 | Tall dressed-quoin stone tower, staggered narrow openings and square crenellations |
| Stone_Curtain_Straight | 8.00 × 1.40 × 5.25 | Exterior crenellated parapet and protected continuous rear wall walk |
| Stone_Curtain_Short | 4.00 × 1.40 × 5.25 | Matching half-length curtain section, useful beside gates and towers |
| Stone_Curtain_Corner | 4.86 × 4.86 × 5.25 | L-shaped corner with separate large stone pier and continuous wall walk |
| Stone_Postern_Gate | 6.49 × 3.65 × 7.33 | Roofed postern chamber, rounded open arch, physically traversable passage and swung gates |
| Stone_Merchant_House | 5.89 × 8.26 × 9.84 | Tall stone shop-house, rough rubble courses, dressed quoins, pointed upper windows and shuttered merchant's counter |
| Stone_Granary_Storehouse | 6.42 × 10.26 × 7.38 | Port-town stone warehouse with cart threshold, ventilating apertures and cantilever loading hoist |
| Stone_Romanesque_Church | 7.60 × 15.82 × 10.54 | Older Romanesque nave, rounded portals, square belfry and radial semicircular apse |
| Stone_Bell_Tower | 4.37 × 4.37 × 12.15 | Freestanding civic belfry, genuine open bell stage and steep slate hip roof |

## Use

Open `Stone Architecture.blend`. The default scene contains unscaled instances in a gallery. Every individual **Source** scene includes the original collection, a separate 1.75 m scale witness, camera, neutral ground and lights. Append or link the named `Stone_*` collection only, not its source scene; the witness, lights, and ground do not belong to any asset.

The straight and short curtain modules have exact joins at local X = ±4 m and ±2 m respectively. The corner's two join centers are recorded exactly in `manifest.json`; the wall walk is at Z = 4.13 m. The outer parapet is on -Y for straight sections. The postern is a real through opening (minimum tested width 1.8 m at 2.52 m height, with additional available clearance lower down), not a painted arch. Allow a modest intersection of connecting curtains into the main tower/gate masonry to avoid tiny outdoor light gaps; roof overhangs/parapet extents are not structural wall widths.

Weathered mortar behind irregular masonry, cut radial sectors, genuine recesses, sloped clipped gable courses, restrained earth color modulation, separately editable timber, forged iron, glass, stone and tiled roof sections are actual parts of the geometry or procedural materials. The asset geometry does not depend on image files or external Blender libraries. Source colors are subdued, but the eventual pigment/material and directional lighting bake should use the existing game pipeline; do not make separately resized giant buildings or bake the source study ground/sky into them.

## Research and interpretation

These fictional late-medieval streets and older surviving buildings use photographs, architectural records and historical descriptions for proportion and construction vocabulary, rather than modern tourist façades or direct reproductions.

- [City of Paris, Philippe Auguste wall, right-bank route](https://www.paris.fr/pages/sur-la-piste-de-l-enceinte-medievale-philippe-auguste-rive-droite-episode-1-2-20729) and [left-bank route](https://www.paris.fr/pages/sur-la-piste-de-l-enceinte-medievale-philippe-auguste-rive-gauche-episode-2-2-21081) document surviving city masonry and drum towers. These inspired the modular curtain and round mural tower.
- [Historic England, Southampton heritage hub](https://historicengland.org.uk/local/locations/southampton/) describes the late-medieval stone walls, half drum towers, surviving warehouses and merchant houses. [English Heritage, build a Norman castle](https://www.english-heritage.org.uk/learn/histories/1066-and-the-norman-conquest/build-a-norman-castle/) illustrates arched entries, narrow apertures and defensive parapets; the tower and gateway use these structural principles in a smaller fortified town.
- [Historic England, 58 French Street photograph](https://historicengland.org.uk/education/schools-resources/educational-images/58-french-street-southampton-southampton-ioe01-02716-11) and [Medieval Merchant's House listing](https://historicengland.org.uk/listing/the-list/list-entry/1092048) record a narrow stone shop-house with chamber blocks and undercroft. [King John's Palace photograph](https://historicengland.org.uk/education/schools-resources/educational-images/king-johns-palace-southampton-southampton-ioe01-00658-29) provides examples of upper-floor dwelling and ground-floor storage arrangements. The new house combines these features in a fictional shop-front, not a reconstruction of any one house.
- [Historic England, the Wool House](https://historicengland.org.uk/listing/the-list/list-entry/1092060/) describes the medieval rubble-stone warehouse with dressed corner blocks. The storehouse adds working wagon doors, upper loading hatch and a simple timber hoist inspired by commercial needs.
- [English Heritage, medieval architecture](https://www.english-heritage.org.uk/learn/story-of-england/medieval/architecture/) and [Edvin Loach old church](https://www.english-heritage.org.uk/visit/places/edvin-loach-old-church/history/) inform the older nave/chancel/west-tower arrangement, arched apertures and thick wall proportions. Historic photos of [St Mary's, Lastingham](https://www.geograph.org.uk/photo/2585584) and [St Athernase](https://www.geograph.org.uk/photo/7265677) informed the semi-circular chancel and its radial wall treatment. The resulting building is intentionally distinct from the kit's later Gothic church and cathedral.
- [UNESCO, Belfries of Belgium and France](https://whc.unesco.org/en/list/943/) records civic communal bell towers and their central role in northern French and Flemish town life. The compact town bell tower is a scaled fictional example, not a model of any UNESCO monument.

No site photographs, copyrighted architectural drawings or external texture scans are distributed with these models.

## Reproduction and validation

The generator is self-contained; general mesh helpers are adapted from the project's sibling civic source library. Run with Blender 4.3+:

```sh
blender -b -t 2 --python build.py
blender -b -t 2 --python build.py -- --render-dir /tmp/stone-previews
blender -b -t 2 'Stone Architecture.blend' --python validate.py
```

All ten source collections reopened successfully and passed 667 checks, including exact measured bounds, centered ground pivots, asset tags, material assignments, finite geometry, source scenes, 25 unobstructed rays through the postern at human/rider height, six nominal modular walk joins, unscaled gallery instances and scale witnesses. The source review renders inspect both opposing orthographic angles. These checks cover source assets only; the native sprite bake and gameplay placement remain separate passes.
