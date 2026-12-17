# Handover: Lord's Will patron-saint calendar

## Saved state

Workspace: `D:\Desktop\Godot\knight\saints`

The current patronage review is saved in the final datasets. The calendar has 366 rows with 366 unique dates, names, and saint IDs; 346 rows have a sourced patronage entry, 162 are same-day replacements, and 20 remain unresolved. The unresolved entries have blank `patron_of` fields. The workbook, SQLite game catalog, and creator data have been rebuilt from this CSV.

Main outputs already rebuilt:

- `saints_calendar_by_day_366_FINAL.csv`
- `saints_calendar_by_day_366_FINAL.xlsx` (`Calendar` and `Full Data` sheets)
- `patronage_evidence_FINAL.csv`
- `patronage_assignment_audit_FINAL.csv`
- `patronage_external_candidates_FINAL.csv`
- `saints_game_catalog_FINAL.sqlite`
- `D:\Desktop\Godot\knight\character_creator_data.js`

The 366 calendar pins John to John the Evangelist (December 27), Thomas to Thomas Aquinas (March 7, his medieval Dominican *Dies natalis*), and excludes Jesus. Thomas's January 28 date is the later translation feast. Names and people are unique across the 366 rows.

## Work and decisions already completed

- Research inputs are in `research/patronage_external_candidates_*.csv`, including `deep2` and `deep3` seasonal/global addenda. Their cited URLs and caveats are retained in the files.
- The latest incremental batches added Torpes of Pisa for April 29; Onesimus, Paterius, Porphyry of Gaza, Guy of Pomposa, Macarius of Ghent, Honorius of Brescia, and a historical confraternity patronage for Pacian (February–April); James of the Marches for November 28 and a caveated current-saint patronage for Anthony the Hermit on December 28; Albert of Butrio for September 5, Eumenes of Gortyna for September 18, Cannat for October 15, Allucio for October 23, Maurus of Poreč for November 21, Constantian of Javron for December 2, Arbogast of Strasbourg patronage for July 21, and Ebrulf of Ouche for December 29; plus Sulpicius of Bourges for January 17, Praejectus for January 25, Fridolin of Säckingen for March 6, Eulogius of Córdoba for March 11, and Conon of Naso for March 28. The Swiss Historical Dictionary and Canton of Glarus support Fridolin’s date and state patronage; the Archdiocese of Baltimore supports Eulogius’s patronage of carpenters and coppersmiths; Catholic Online and Naso municipal/parish sources support Conon’s patronage of Naso. Eulogius and Conon remain catalog-gender exceptions backed by male identity and pre-1500 evidence. Conon’s saint/blessed label and March 28 Dies Natalis vs May local festival caveats are recorded. Earlier incremental additions include Erhard of Regensburg for January 8 and Aidan of Ferns for January 31. Erhard has an official January 8 diocesan date and is a co-patron of Regensburg. Aidan's January 31 date is supported by Catholic Encyclopedia/catalog sources, while the Ferns parish page gives January 30; the row records that discrepancy at medium confidence.
- The next incremental batch added Cædmon of Whitby for February 11, replacing Adolf. The English Catholic Encyclopedia and Wikipedia support the identity; Acta Sanctorum and Wikipedia support the February 11 feast tradition; Catholic Online explicitly lists poets, singers, musicians, and English literature as patronages. The catalog record lacked usable dates, so the calendar builder includes reviewed male/pre-1500 metadata (death c. 680; birth unknown). February 16, 21, 22, and 24 remain unresolved after checking alternatives and name collisions.
- The July follow-up replaced Silas with Dogfan (Doewan) of Wales (C2918) for July 13, patron of Llanrhaiadr ym Mochnant. The History of Wales profile, based on *Lives of the British Saints*, reports July 13 in numerous 15th-century calendars; Catholic Online also lists July 13 and the traditional 5th-century period. The older 1546 Prymer gives July 12, and his chronology is legendary/uncertain. Reviewed male/pre-1500 metadata is held in the builder because the catalog gender is blank. July 19 remains unresolved: Bernold/Bernulf of Utrecht has feast and guild patronage evidence but is an alias of Benno already in the roster. See `research/patronage_external_candidates_batch5_jul13_jul19.csv` and its notes.
- The final targeted reviews added Minias of Florence / San Miniato (C5132) for October 25, patron of the Diocese of San Miniato. The Diocese's official page establishes the date, male martyr identity and compatronage, while warning that the early hagiography and historical details are uncertain. Catalog gender is blank, so reviewed metadata is in the builder. `Miniato` is an accepted alias. The final pass found no other qualifying candidate for the assigned unresolved dates; notes are in the batch 6 Jan–Apr, July/Sep, and Oct–Dec research markdown files.
- Dogfan's attested Welsh forms Doewan, Dogwan, Doewon, Doefon, Dwywan, and Dwywon were added to `male_saint_name_aliases_FINAL.csv` and the calendar's source variants. The creator data now has 1,400 recognized canonical names and 37 accepted aliases.
- The following batch added Gerland/Gerlando of Agrigento for February 25 (replacing Caesarius), Ursus of Auxerre for July 30 (replacing Olaf), and a same-saint patronage claim for Narcissus of Jerusalem on October 29. Their source rows and caveats are in the batch 3 CSVs and incremental candidate file.
- The builder is `research/build_patronage_calendar_FINAL.py`. It checks date/name/person collisions, carries confidence and sources, and supports `--list-unresolved` and `--apply`.
- It prefers broader documented cult reach when comparing otherwise eligible same-name candidates. In particular, Victor of Braga was selected for April 12 as a parish titular patron; Victor of Marseille for July 21 is blocked by that unique-name choice.
- The source catalog's raw Aphrodisius text describes relic processions, so that wording is excluded as a patronage claim. A separate local liturgical manuscript and local sources explicitly establish Aphrodisius as patron of Béziers; the final April 28 row uses that supported claim.
- The final roster corrects catalog identity/display metadata for Victor of Braga (C1961) and Melanius of Rennes (C429) in the calendar builder only. C1961's historicity is debated. C429 is mislabelled “Melanie” in the catalog despite referring to the male bishop; the calendar uses “Melanius” and records the January 6 versus November 6 feast-date caveat.
- Other qualified local claims remain explicitly scoped: e.g. Juvin's local folk healing cult, Stapin's historically uncertain gout invocation, and Houardon as patron of Landerneau.
- Cognomen corrections are already in `cognomens_categorized_FINAL.csv`, `cognomen_categories_FINAL.xlsx`, and the creator data: `The Gay`, `The Quiet`, `The Restless`, and `The Wild` are generic random-pool terms. `The Gay` is intended in the medieval sense “merry/cheerful.” Feature terms remain tied to portrait controls.

## Important builder caution

The builder was patched to preserve replacement status and notes on reruns, avoid replacing curated replacement claims with raw catalog text, and preserve the reviewed Aphrodisius local-source claim while rejecting its raw catalog snippet. Cædmon, Gerland, Ursus, Torpes, Dogfan, and Minias were inspected in report-only selection before applying. Latest apply reported 346/162/20; a post-apply preview retained those counts and found zero eligible candidates in the currently included files. Keep the unresolved roster explicit below.

## Remaining unresolved days

January 28 Palladius; February 22 Baradates, 24 Montanus, 29 Oswald; March 23 Domitius; April 4 Plato, 6 Winebald, 14 Ardalion, 22 Joseph; July 19 Arsenius; September 29 Quiriacus; November 2 Victorinus, 22 Devniolin; December 6 Abraham, 10 Mennas, 17 Briarch, 19 Anastasius, 21 Severinus, 22 Chaeromon, 25 Peter.

## Prompt to give the next agent

> Continue the Lord's Will patron-saint calendar task from the saved state in `D:\Desktop\Godot\knight\saints\HANDOVER_PROMPT_patronage_calendar.md`. Do not restart the consolidation, 366-name selection, or character creator work.
>
> First inspect the current final CSV, patronage audit, candidate files, and `research/build_patronage_calendar_FINAL.py`. Preserve the 366 unique dates, unique canonical names/people, John the Evangelist on Dec 27, Thomas Aquinas on Mar 7, and Jesus exclusion. Do not invent patronages: require direct identity/date evidence and a source explicitly supporting the patronage. If no suitable same-day male pre-1500 candidate exists without a name/person collision, leave the patronage blank and document the search.
>
> Focus on the 20 unresolved dates listed above, especially candidates with exact feast dates and non-colliding given names. Existing candidate sources and exclusions are recorded in the `research/patronage_external_candidates_*.csv` files and the batch 6 review notes. Avoid reusing a saint or canonical name already assigned. Preserve caveats for local, disputed, or historical claims.
>
> When research is complete, run the builder in report-only mode first, inspect any candidate changes and the audit trail, then apply only reviewed changes. Rebuild the Excel calendar, SQLite game catalog, and `character_creator_data.js` if the final CSV changes. Update the README and method document with the resulting counts. Do not run broad tests unless requested; perform only the validation needed to confirm 366 rows, unique dates/names/IDs, source links, and matching workbook/database counts.
>
> Preserve the user's cognomen decisions: `The Quiet`, `The Wild`, and `The Restless` are generic, not reputation-based; “gay” is medieval “merry/cheerful” and may be in the generic pool. The creator should remain plain and locally executable.
