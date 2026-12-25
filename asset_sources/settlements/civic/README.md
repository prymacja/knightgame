# Civic buildings — settlement source kit

Six deliberately distinct, editable architectural models for later orthographic pixel-art baking. Their scale is 1 Blender unit = 1 metre, Z up, main elevation facing -Y. Collection origins are centered on their ground footprint, with all ground contacts at Z=0. The enclosed vignettes are not in-game sprites or a proposed final settlement layout.

| Collection (prefix Civic_) | Width × depth × height (m) | Character |
|---|---:|---|
| Parish_Church | 6.450 × 13.275 × 8.755 | Modest Gothic nave, chancel, bell tower, recessed tracery, buttresses |
| Guild_Market_Hall | 8.517 × 9.120 × 8.581 | Brick hall over an open masonry market arcade; external stair, stepped gables |
| Town_Gatehouse | 13.240 × 4.710 × 7.205 | Twin towers and short curtain walls; genuine open through-passage and swung gates |
| Wayside_Chapel | 3.776 × 5.540 × 6.200 | Small stone chapel with roof-mounted bellcote, simple lancets and devotional cross |
| Open_Front_Smithy | 5.569 × 6.650 × 5.882 | Timber-and-masonry trade workshop, open working bay with hearth, anvil and bench |
| Almshouse_and_Infirmary | 11.325 × 7.317 × 5.925 | Low institutional ward range, multiple entries, central pointed porch and benches |

## Using the kit

Open `Civic Buildings.blend`. The default scene is the overview gallery of collection instances. Select a model's **Source** scene for an individual building with the original editable meshes, separate 1.75 m reference figure and orthographic QA camera. All `Civic_*` collections are marked as assets. Append the desired collection (not the whole source or gallery scene) into a scene for later baking; it needs no scale correction or XY/Z translation. The figure, neutral ground and QA lights belong only to the fixture scenes, not the model collections. The manifest records stable collection names, precise dimensions, origins and instance offsets.

Mesh parts are grouped by architectural semantics (e.g. masonry, roof tiles, timber, ironwork). Wall and roof materials use restrained muted, varied values and procedural surface roughness; the roofs have individual tile classes and the masonry features actual coursing and recessed fenestration. They are intentionally weathered but not embellished beyond their scale. No external texture files, image references, or dependencies.

Regenerate the deterministic source from Blender 4.3+:
```sh
blender -b --python build.py
blender -b --python build.py -- --render-dir /tmp/civic-previews
blender -b 'Civic Buildings.blend' --python validate.py
```

Validation checks six asset collections, finite geometry, nonempty material bindings, dimensions and centered ground pivots, linked source scenes, six overview instances, reference figure height and external dependencies. Twelve horizontal collision rays at human and near-horse height across the center of the gatehouse confirm the arch is actually open.

## Historical research and interpretation

These are original fictional, late-medieval northern/central-European inspired assets rather than reconstructions of specific monuments. Historic form and material vocabulary inform the models; scale and details are simplified for later native-pixel readability.

- [Historic England — St Peter, Yaxham](https://historicengland.org.uk/listing/the-list/list-entry/1077296) and [St Mary, Lidgate](https://historicengland.org.uk/listing/the-list/list-entry/1376756): staged tower buttressing, stone church proportions, Gothic openings, bell-stage louvers, masonry and quoins.
- [Historic England — Guildhall of the Holy and Undivided Trinity, King's Lynn](https://historicengland.org.uk/listing/the-list/list-entry/1211953): fifteenth-century brick guildhall, street-facing gable, undercroft and stair to the upper hall. The model's open market arcade is a creative adaptation, not the historic building's plan.
- [English Heritage — Thetford Priory](https://www.english-heritage.org.uk/visit/places/thetford-priory/history/description/) and [St Briavels Castle](https://www.english-heritage.org.uk/visit/places/st-briavels-castle/history/): late-medieval and late-thirteenth-century gateway form, flanking towers and traversable passage, adapted to a compact town gate.
- [English Heritage — Duxford Chapel](https://www.english-heritage.org.uk/visit/places/duxford-chapel/history/): modest medieval chapel architecture and the possible association with a hospital. This source inspires the chapel and the separate infirmary model without asserting that the historical site had the model's layout.
- [Middelaldercentret — Sundkøbing](https://www.middelaldercentret.dk/sundkoebing?lang=en): reconstructed fifteenth-century Danish market town, including trades and workshops; informs the open-front smithy, functional tools and honest timber framing.
