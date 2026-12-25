# Domestic garden and croft models

Five original, editable metric Blender collections in `Gardens and Scale.blend`: a four-bed kitchen croft with collards/leeks/medicinal herbs, dense mature cereal strip, fallow furrows, pruned low apple tree, and a three-skep wicker apiary sheltered under pitched oak boards. `Reference_Human_175m` is a **scale witness**, not a new game character. The collection instances in the gallery are only presentation; the source collections remain local at the center of their footprint. Top of earth modules is z=0; the small subground slab extends 0.09 m down. All fronts face -Y, Z up; one Blender unit is one metre. The 4 m crop bed itself tiles in the same orientation (edge foliage may extend a few centimetres).

Build/review in Blender 4.3+:
```
blender -b -t 2 --python asset_sources/settlements/gardens/build_gardens.py
```

Geometry is grouped by anatomical/constructive part and native pigment materials. Material nodes use editable procedural mottling, no external texture files. No runtime/pixel-art bakes are emitted. Exact dimensions and collection names in `manifest.json`; all source collections are marked assets. The front and rear proof renders retain the 1.75 m clothed human and meter-scale crop/roof/wicker details.

## Historical inspiration

- [Weald & Downland Living Museum: Bayleaf farmstead](https://www.wealddown.co.uk/buildings/bayleaf-farmstead-chiddingstone/) and [farmstead research booklet](https://www.wealddown.co.uk/wp-content/uploads/2020/12/The-Bayleaf-Medieval-Farmstead-booklet.pdf): household garden as vegetables, fruit, herbs; leafy brassicas/leeks and bed rotation based on period lists.
- [English Heritage: Wharram Percy village description](https://www.english-heritage.org.uk/visit/places/wharram-percy-deserted-medieval-village/history/description): peasant house plots with adjacent crofts.
- [Museum Wales: bee shelter](https://museum.wales/collections/online/object/51d8d120-7e4b-31cf-aaee-35f130b699c5/Bee-shelter/): medieval European wicker skeps and sheltered placement. [International Association of Agricultural Museums](https://www.agriculturalmuseums.org/2020/05/25/did-anybody-care-about-or-for-bees-in-the-european-middle-ages/): approximately 0.5 m high wickerwork framework. These are original idealized models, not exact reconstructions or traced reference imagery.
