# International Heraldry gallery coverage

The inventory in [international-presets.json](assets/international-presets.json) follows the images on the [Examples page](https://www.internationalheraldry.com/examples.htm). It contains 182 original image records and five additional records for individual shields in the Howden Minster window photograph. Several images repeat the same arms in different media. The separate [home-page inventory](assets/international-home-presets.json) covers the introductory examples.

## Scope and status

The target is the content **inside the shield**, including charges, field divisions, ordinaries, quartering, impalement, and any inescutcheon. External mottoes, mantling, crests, helms, supporters, compartments and hatchment frames are excluded. Crowns borne by charges remain in scope. Photographs with several shields have been separated where the individual shields can be distinguished.

The gallery contains 187 structured designs, with 116 marked `ready` and 71 marked `needs-review`.

| Status | Meaning |
| --- | --- |
| `ready` | The field, tinctures, principal charges and arrangement have a structured design using available artwork. |
| `needs-review` | A structured design is available, with a specific uncertainty about the pictured field, placement, posture, details or identification recorded in `notes`. |

These statuses describe heraldic reconstruction. They do not certify a pixel-identical reproduction. Drawings in the source use different shield shapes and artistic conventions. The studio renders all shields in the fixed Heater shape. `source` and `image` link each entry to its caption and reference illustration. The gallery itself includes modern arms and historical depictions, so inclusion is not a claim of medieval origin.

## Complex examples

| Example | Reconstruction and remaining questions |
| --- | --- |
| New Zealand | Quartered fields and a central pale with three ships. Star borders and mining-tool angles are approximate. |
| Newton of Newton and Pownall | Six independent quarters. The double-tailed lion and wrens use related figures. |
| Tannatt of Broxton | Nine quarters, including a counterchanged lion. Horse heads and the patterned quarter use local artwork. Beak details need comparison. |
| Fitton of Goseworth | Eleven divisions and a quartered escutcheon of pretence. The narrow panels and flagons need visual comparison. |
| Royal arms | England, Scotland and Ireland are separately arranged. The Scottish tressure and harp details remain approximate. The Stuart examples also quarter France. |
| Maryland | Calvert and Crossland quarters use a counterchanged bend and edge-reaching cross bottony. The flag is interpreted within a Heater shield. |
| Cambridge | An ermine cross, four lions and a book. The lions use the available passant variant. |
| Saltmarsh | The three cinquefoils and crosslets are represented, with separate records for the impaled examples. The sinister halves of photographed examples remain provisional. |
| Greece, 1863–1936 | The dynastic shield includes Denmark, Schleswig, Holstein and Lauenburg, with an inner escutcheon. The leaf and the cross of Dannebrog need closer artwork. |
| Howden Minster | Individual shields are extracted from the window photograph. Several small charges and tinctures remain uncertain. |

## Verification

The preset records use the editor’s normalized design format. The [studio tests](tests/studio.test.cjs) check supported field types, layouts, local artwork IDs, unique record IDs and source links recursively, including `field.parts` and escutcheons. Run `node --test heraldry-studio/tests/studio.test.cjs` from the repository root.

Compare a preview against its linked image before changing a review status to ready. Check division geometry, tinctures, charge posture and count, and charges placed on ordinaries. The source pictures carry mixed credits. Use the local artwork manifest for the provenance and license of each PNG used in a reconstruction. The [site acknowledgements](https://www.internationalheraldry.com/acknowledgements.htm) describe source-image credits. The site images are linked for reference and are not bundled as artwork. See the [later reference studies](assets/international-studies.json) for additional examples and the [placement audit](REFERENCE-PLACEMENT-AUDIT.md) for remaining limits.
