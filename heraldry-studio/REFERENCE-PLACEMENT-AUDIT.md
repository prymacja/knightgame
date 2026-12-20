# Placement and reference audit

## Shield placement

The studio uses the fixed Heater outline. Its lower half narrows toward the point, so the default charge area is centered at 44% of the shield height. SPQR sits at 35%, matching the supplied placement reference. The lettering layer uses a capital-height baseline adjustment for editable text.

Each PNG is cropped to its visible bounds. The measured alpha-weighted center in [art-placement.json](assets/art-placement.json) supplies a small, capped adjustment when fitting the image. Aspect ratio is preserved unless stretching is explicitly selected. Custom fitting boxes remain available for arrangements and quartered designs.

The selectable charges were visually reviewed on Heater shields, including wide lettering, tall objects, animals and compact symbols. Narrow objects retain some side space to preserve their proportions. The fitting area can be adjusted in Composition when a particular design calls for a different balance.

The [placement preview](placement-review.png) shows twelve designs rendered by the studio’s composition code. Artwork attribution and licenses are in the [main catalog](assets/catalog.json), [coverage manifest](assets/charges-coverage.json) and [AI manifest](assets/charges-ai.json).

The Moor’s head previously used an added straight band that did not follow the head and lacked tied ends. The raster artwork now includes a curved band, knot and trailing ends. Its separate ivory palette is preserved during face recoloring. The artwork is marked **AI edit**. The earlier palette approach could also recolor neutral accents on other images, so the review included multicolored charges.

## Reference coverage

The [International Heraldry home page](https://www.internationalheraldry.com/) and [examples page](https://www.internationalheraldry.com/examples.htm) are linked from the local reference catalog. The catalog contains 187 gallery records, 146 original home-page records and 185 additional studies. The new studies cover previously unmapped illustrations and use editable fields, ordinaries, charges and lettering. Some references repeat the same arms in different media.

The review excluded external ornaments, supporters, helms, mantling and mottoes as requested. Charges inside a shield remain in scope. All reconstructions use the Heater outline. The source imagery is linked for comparison. Bundled charge artwork comes from separately credited sources or is labeled as studio artwork.

All 185 new studies are marked `needs-review`. Some notes identify specific approximations such as posture, multicolored detail, unusual charges or complex placement. Other notes call for a general visual comparison. Some original records also need review. The collection does not yet establish a faithful reconstruction of every shield on the site. Compare each design against its linked image before using it as a definitive historical reproduction.

## Verification

The regression suite checks PNG palettes and provenance, optical fitting bounds, flip behavior, vair geometry, nested designs and rendering of every catalog record. Run `node --test tests/studio.test.cjs` from this folder. Exported artwork credits retain the source licenses. Review commercial-use and share-alike terms before integrating illustrations into the game.
