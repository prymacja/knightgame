# Character creation

## Current state

Start a Game Demo slot or choose **Escape → Navigation → Character Creator** in a running expedition. The dice beside the name, cognomen, crest and head roll each choice separately. The appearance die updates skin, hair, beard and related cognomens. **Continue · Save character** at the bottom right saves identity, appearance, patron and arms to this run. The game sprite uses the available hair and beard layers. The portrait distinguishes additional cuts. Shaved is no longer a selectable cut; existing shaved profiles stay hairless and reopen as Bald. The redesigned [Long portrait swatches](creator-long-hair.png) use layered, tapered wavy locks while the actual in-game hair sprite is unchanged. The [browser preview](../character_creator_preview.html) remains a separate reference.

The screen heading is the live gold knightly title (for example **Sir John the Brave**) rather than the generic menu name. The honorific and lower-case article are display-only: the name and cognomen input, patron lookup and saved profile keep their existing values. Appearance controls and the roll die surround the existing face preview; immediately below it, three equally grounded, unarmored plain-tunic figures face north, south and north-east. This strip uses the production Wardrobe and the same confirmed appearance mapping at the exact two-logical-pixel menu pitch. It updates only when appearance changes, without touching the actual inventory; portrait-only variations still resolve to their existing in-game equivalent. `tools/creator_live_preview_test.gd` enters the real fresh expedition Creator, verifies the three native crops byte-for-byte, exercises live choices/name/cognomen and actual confirmation, and checks the compact viewport.

### Short and tonsured portrait hairstyles

The Short preview is now a late-medieval bowl cut, with a round, full crown, combed-down clustered strands, a blunt horizontal fringe directly above the eyebrows, and curved sides ending at the ears. Tonsure uses the same native hair plate and exactly the same front fringe and side band, with an oval crown region exposing subtly shaded, shaved scalp. These are portrait-only pigment masks on the established 26-column, six-screen-pixel grid. The other cuts, beard, skin tones, hairstyle identifiers and in-game Wardrobe layers are unchanged.

Historical visual studies (original portrait art, not copied assets): [Portrait of a Man, attributed to Rogier van der Weyden, Museo Nacional Thyssen-Bornemisza](https://www.museothyssen.org/en/collection/artists/weyden-rogier-van-der-attributed/portrait-man), whose rounded cap and straight forehead fringe establish the haircut; [Charles the Bold, Schloss Ambras](https://www.schlossambras-innsbruck.at/object/2460?cHash=83372ce9dd39209f3bd4b99c2e6d2b39), for the rounded side volume and textured ends; and [Getty, medieval hair care](https://www.getty.edu/news/medieval-hair-care/), including the early-fifteenth-century *Initial C: Monks Singing*, and the [Getty's medieval Aragon law-code illumination of tonsured monks](https://www.getty.edu/art/collection/object/103SAK), for the recognizable circular shaved crown and remaining hair. These inform the silhouettes and clustered pigment values, not the sitter's facial identity.

`tools/creator_bowl_hair_test.gd` checks 54 skin, hair-color and beard combinations for identical fringe and sides in Short and Tonsure, unmasked eyes and face, shaved-crown skin, existing native bounds and actual Creator selection. Graphical mode renders both complete Creator views and portrait crops.
## Coat of Arms

Use the die beside the large shield to roll immediately, or choose **Heraldry Studio** (**Edit crest** once arms are assigned) to change the design. The native Godot editor has three tabs. Scroll through Pattern and Charge, then use Colors to pick a palette, individual tinctures or custom colors. Each scrolling gallery has its own clipped interior nested within the ornamental frame; partial tiles, captions, selection highlights and scrollbar never overlap the gilded border. The existing five-pattern/four-charge columns and outer panel layout are preserved. **Charge ink** (formerly Outline) colors only the selected charge's linework; field and pattern tinctures continue all the way to the silhouette, and the knight's physical shield rim is rendered separately. Heraldic bordures remain available as patterns. The equipment showcase uses three actual native idle knights: rear-facing heraldic cape, front-facing detailed heraldic surcoat, and a side-facing knight exposing the physical heater shield. A sideways horse in the live heraldic caparison appears below them at the same two-logical-pixel native pitch. Every draft field, charge, palette and mirror edit updates the whole preview; the horse cloth correctly carries the rectangular background only, not the charge. The artwork is centered without further texture scaling, and the original crest design and action controls retain their layout. The horse gear pages load when the editor opens, never at title startup. **Use these arms** returns the edit to the creator. **Continue · Save character** applies it to the expedition. Cancel discards the Studio draft. Returning from the creator without confirming leaves the run untouched.

At fresh character confirmation, the plain starting surcoat takes the dominant field tincture from the selected project, counted on the full rectangular field rather than the tapered shield or its overlaid charge. Truly equal fields (such as per pale, per fess and chequy) choose one of their two colors at random. The tunic independently uses a random natural dye. Both colors persist with the equipment; later crest edits change the heraldic shield but do not reroll the plain starting cloth.

The run stores both the editable project and a transparent 128 × 128 PNG. Existing saved images remain valid. Opening an older native editable design in the Studio refreshes its preview to the rim-free field style; the run is unchanged until the new design is confirmed. Older non-native layered images keep their original image until edited. Changing a design in the simplified editor replaces its old composition when confirmed. Older runs can select arms in Navigation. Old preset arms remain editable. A blank crest stays blank on reload. The standard gameplay HUD and Creator reference that same cached 128-pixel weathered display plate; the separate reduced shield, surcoat and inventory patterns retain their existing pigment sampling.

The design comes from the **Consolidate saint database** chat (`01a27b41-b4f6-7fd1-b47f-8b64584f797f`). A player can enter a recognized Christian name and receive a patron saint. An unrecognized name requires confirmation and can continue without a patron. A dice button chooses a name from the 366-day roster. The preview also explores appearance-linked cognomens and a Coat of Arms placeholder.

## Name and patron selection

- The consolidated source catalog preserves identities and provenance. The male pre-1500 subset uses direct evidence of sex and a conservative birth-date bound, including a dated death when birth is unknown. A birth cutoff alone does not establish medieval veneration.
- `saints_calendar_by_day_366_FINAL.csv` is the game roster with one distinct person and normalized name family for each date, including February 29. This is a curated Western Catholic game calendar. Local and historical feast traditions can differ.
- The generated bundle also recognizes names from the wider male catalog, eligible biblical figures and reviewed additions. `male_saint_name_aliases_FINAL.csv` records accepted and rejected forms. Full linguistic variants can be accepted with evidence. Diminutives are not expanded automatically.
- The preview normalizes case, accents and punctuation. It prefers the roster's patron for a matching name, then uses the reviewed source record or alias. Jesus is explicitly blocked. Arthur is a documented exception for Blessed John Thorne, who used Arthur as a religious name and died after 1500.
- The latest calendar has 346 sourced patronages, 162 same-day replacements and 20 unresolved dates. Unresolved patronage stays blank. Identity, date, sources and historical caveats matter when adding or replacing a patron.

## Appearance and cognomens

The read-only cognomen field rolls from generic terms plus those unlocked by the selected appearance. Within each Creator session, the eligible titles form a no-replacement deck: all available titles are used before the deck refreshes, and the displayed title is excluded from the next draw, including across cycle boundaries. Appearance changes retain the deck history while restricting candidates to currently eligible terms. The unlocked-list and roll-explanation text are not displayed. The controls cover skin tone, hairstyle, hair color and beard. Beard color follows the hair color selection. Gray or white hair also unlocks the selected age-related terms, and tonsure unlocks The Pious, The Just, The Monk and The Orant. Reputation and story-event terms stay out of automatic rolls unless explicitly supported by the appearance rules.

The game design maps some historical ethnonyms to portrait choices. Their meanings varied by period and context, so retain the notes in the cognomen workbook and review wording when changing the mapping. `cognomens_categorized_FINAL.csv` records category and randomization decisions. `generate_character_creator_data.py` contains the current appearance map and filters the generated pools.

## Files and data flow

| File | Role |
| --- | --- |
| `saints/saints_master_FINAL.csv` and `.sqlite` | Consolidated source records and identities. |
| `saints/male_saints_before_1500_FINAL.csv` and `.sqlite` | Conservative filtered subset. |
| `saints/saints_calendar_by_day_366_FINAL.csv` and `.xlsx` | Daily roster and source fields. |
| `saints/patronage_evidence_FINAL.csv`, `patronage_assignment_audit_FINAL.csv` | Source-linked claims and decision history. |
| `saints/biblical_figure_records_FINAL.csv`, `male_saint_name_aliases_FINAL.csv`, `common_name_resolutions_FINAL.csv` | Biblical identities, reviewed name variants and common-name decisions. |
| `saints/cognomens_categorized_FINAL.csv`, `cognomen_categories_FINAL.xlsx` | Categorized cognomens and explanatory notes. |
| `saints/saints_game_catalog_FINAL.sqlite` | Game-oriented SQLite catalog, including the calendar and recognition tables. |
| `generate_character_creator_data.py` → `character_creator_data.js`, `abbey4/data/character_creator.json` | Packages the same CSV inputs for the browser and Abbey4. The Godot bundle includes a Unicode normalization lookup. |
| `character_creator_preview.html`, `.css`, `.js` | Standalone interface, appearance controls and selection behavior. |
| [abbey4/character_creator.gd](../abbey4/character_creator.gd) | Godot screen, interactive appearance sample, patron and cognomen rules, and profile confirmation. |

## Updating the data

1. Review the source identity and feast date, then record evidence and any uncertainty in the appropriate `saints/research` files. Keep one name family and one person per calendar date. Record the original selection when replacing a saint.
2. Preview the patronage rebuild with `python saints/research/build_patronage_calendar_FINAL.py`. Use `--apply` only after reviewing the report and intended changes. The script writes the calendar and evidence outputs.
3. Rebuild the game catalog with `python saints/build_game_catalog_FINAL.py` and both UI bundles with `python generate_character_creator_data.py` from the repository root. Consult the dataset methodology for any additional workbook rebuild steps. Commit both generated bundles when the shared inputs change.
4. Verify 366 unique dates, IDs and name families. Check the alias and exception behavior, sourced patronage, unresolved blanks and the appearance-specific random pool. Open the browser preview and the in-game screen to exercise recognized, unrecognized and blocked names.

## Future integration

Keep the curated source data and name resolution separate from the UI. Retain the data provenance for debugging.

## Tracing a preview result

1. The browser loads `character_creator_data.js` before the preview script. The generated bundle carries the calendar, recognized names, aliases, rejected inputs and appearance rules. A stale bundle can make a correct CSV edit appear to have no effect.
2. The preview normalizes names with Unicode decomposition, removes combining marks and punctuation, and compares lowercase keys. It checks the explicit Jesus block, rejected inputs, accepted aliases and direct catalog matches. A match in the daily roster takes priority when choosing the patron.
3. An alias can carry a documented exception. The Arthur entry points to Blessed John Thorne under his religious name. Keep the exception visible to the player and preserve its source record when editing the catalog.
4. The cognomen roll combines generic terms with terms unlocked by the selected appearance. Hair color contributes when hair is present, and a beard can use the selected hair color's beard terms. Changing appearance can reset a previously selected feature cognomen that is no longer unlocked.
5. Continue displays the preview result. Unknown names require confirmation and can proceed without a patron. A blank name and the blocked name stop the flow. No character is written to a save file.

## Review a data change

Check the source identity and feast evidence before editing the daily roster. Preserve the audit trail for replacements and leave unsupported patronage blank. Rebuild the bundle, then test a roster name, a reviewed alias, an unknown name, Jesus and Arthur. Change hairstyle, hair color and beard independently to check the unlocked list and the random pool.

The browser preview uses CSS classes for portrait choices. The in-game screen draws a shaded head using the same options. The coat of arms appears separately under Identity. One appearance choice can unlock several cognomens. Removing its qualifying trait resets a selected cognomen when no other trait still qualifies it.

The Godot screen can receive a previous profile before it enters the tree. `character_confirmed` emits the current confirmed profile and `back_requested` returns control to its navigation host. If exporting Abbey4, include `data/character_creator.json` in the export filters so it can be opened through `FileAccess`.

The Creator uses a compact **Seed** field. Only up to ten ASCII decimal digits are retained; partial entry is left-padded with zeroes on focus exit or confirmation. An empty field continues to request a random world. Values above 2147483647 are rejected rather than silently converted. Patronage lines are displayed only when recorded; the crest action is always named Edit Crest.
