# Expanded medieval urban house library

Nine original, editable late-medieval European urban house collections, developed as companion pieces to the first settlement kit. Metric geometry (1 Blender unit = 1 m), +Z up, -Y frontage, ground-centred collection origin; full local extents including signs, jetties and roof overhangs are in `manifest.json`. Every collection can be appended independently. Root-level edit scenes and the shared gallery are presentation only. The 1.75 m scale witness is separate from all geometry.

| Collection | Width × depth × height (m) | Design |
|---|---:|---|
| `Urban_Paris_Narrow_Shop` | 4.25 × 8.24 × 12.03 | Tall narrow Parisian gable-fronted shop, ashlar lower storey, spandrel X braces. |
| `Urban_Paris_Twin_Gables` | 7.74 × 7.87 × 9.64 | Adjacent contrasting timber-fronted tenements and independent steep gables. |
| `Urban_London_Corner_Jetty` | 6.65 × 8.09 × 10.01 | Double jettied corner commercial house with return frontage, timber oriels and carved support. |
| `Urban_London_Close_Studded` | 6.17 × 8.04 × 8.43 | Close-studded street house, paired shallow oriels, eaves-on-front peg-tile roof and dormer. |
| `Urban_Galleried_Inn` | 8.27 × 10.18 × 8.27 | Substantial stone-ground-floor inn and rear covered timber chamber gallery. |
| `Urban_Stone_Underframe` | 5.71 × 8.30 × 8.24 | Wealthy merchant dwelling on dressed stone arcade with timber upper storey and glazed oriel. |
| `Urban_Flint_Rubble_House` | 5.26 × 7.07 × 8.13 | High-status urban flint and rubble house with long-and-short limestone quoins, steep framed gable. |
| `Urban_Row_Annex` | 4.16 × 7.03 × 5.79 | Modest artisan tenement with low chamber, small shuttered windows and pent roof. |
| `Urban_Drapers_Arcade` | 7.95 × 8.32 × 7.94 | Open-front drapers row with oak bearing posts, three counters, close-studded chambers and muted folded wares. |

## Historical research and geometry

These are original fictional assets informed by surviving buildings, historic photographs and plans. Several standing London houses have post-medieval rebuilding or significant alterations; the designs intentionally retain the historically documented timber frame/jetty principles but not later sash windows or modern shop glazing. Age, street frontage, dimensions and materials vary across the set. The surviving rue François-Miron buildings are restored, and are not an untouched medieval streetscape.

- [Ville de Paris, Sur les traces du Paris médiéval](https://www.paris.fr/pages/sur-les-traces-du-paris-medieval-3584) — surviving medieval lanes, exposed timber-framed houses at 11/13 rue François-Miron and rue des Barres.
- [Paris Musées, 13 rue François-Miron corner building](https://www.parismuseescollections.paris.fr/en/node/95101) — historic visual record of a narrow late-medieval gabled townhouse, shops below living rooms.
- [11–13 rue François-Miron, Structurae photographic survey](https://structurae.net/fr/ouvrages/11-13-rue-francois-miron) — quarter-view visual reference for paired tall gable fronts, post-and-brace rhythms, tightly spaced lots.
- [Historic England, Abbot’s House, Butcher Row, Shrewsbury (historic photograph)](https://historicengland.org.uk/education/schools-resources/educational-images/abbots-house-butcher-row-shrewsbury-shropshire-9715) — documented 1457–59 timber-framed corner town house with ground-level shop units, oversailing levels and commercial street face.
- [Historic England, The Old Cottage, Cheam and Sutton area heritage photos](https://historicengland.org.uk/local/locations/sutton/) — late fifteenth-century timber-framed cottage fabric and examples of later timber construction; modest tenements and restrained wattle-and-daub frames.
- [Historic England, Staple Inn and Holborn Bars](https://historicengland.org.uk/listing/the-list/list-entry/1246103) — sixteenth-century (not medieval) London survivals used as a comparative example of timber-frame oriel glazing and dense gabled shops; pared down to earlier forms.
- [Historic England, 34–38 Watergate Row, Chester](https://historicengland.org.uk/listing/the-list/list-entry/1376437) — early-mid fourteenth-century domestic remains, timber framing, recessed shop fronts, sandstone undercroft and oak bracket support.
- [Historic England, Blakeney medieval undercroft](https://historicengland.org.uk/listing/the-list/list-entry/1014237) — rarer high-status urban flint-and-stone domestic building with dressed stone jambs. Flint use is reserved for a comparatively affluent house.
- [Historic England, Saracen’s Head Inn, Maldon](https://historicengland.org.uk/listing/heritage-gateway/results/record/47e876d1-227a-40b9-af73-135787c45ed2/MEX1013766) — documented medieval town inn and mixed shop/parlour forms; service yard and rear dwelling access.

## Reproducible source

```sh
blender -b -t 2 -P build_urban.py -- --output "./Urban Houses.blend" --preview /tmp/urban-preview
```

Omit preview to regenerate the blend and exact dimensional manifest only. Common construction primitives derive from the earlier project-authored town generator. This extension adds actual three-centred arch masonry (spandrels and individual voussoirs), fitted arched plank door panels, knapped irregular flint cells, splayed oriel glass planes and hoods, two-sided corner jetties, broader structural street arcade and covered rear first-floor gallery. Different grades of plaster, worn oak, weathered clay, flint, limestone, shaded lead and muted colored wool are local procedural materials. Geometric facade relief remains editable and independent of later pixel quantization. No third-party textures, photographs or models are embedded.

The `--preview` option outputs front and rear quarter-turn orthographic review images at identical scale and an assembly gallery. Source model dimensions, placement and actual renders were audited; game-side placement and sprite lighting are handled by the shared settlement bake/integration pipeline.
