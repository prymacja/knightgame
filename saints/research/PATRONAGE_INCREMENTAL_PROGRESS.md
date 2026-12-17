# Patronage research checkpoint

Updated: 2026-12-17

## Current saved baseline

- Calendar: 366 rows; 366 unique dates, canonical names, and saint IDs.
- Patronage: 346 sourced entries; 162 same-day replacements; 20 unresolved.
- User-directed pins remain John the Evangelist (Dec 27), Thomas Aquinas (Mar 7, medieval Dominican *Dies natalis*), and no Jesus entry.
- Current final outputs: `../saints_calendar_by_day_366_FINAL.csv`, `../saints_calendar_by_day_366_FINAL.xlsx`, `../patronage_evidence_FINAL.csv`, `../patronage_assignment_audit_FINAL.csv`, `../patronage_external_candidates_FINAL.csv`, `../saints_game_catalog_FINAL.sqlite`, and `../../character_creator_data.js`.
- The previous handover is `../HANDOVER_PROMPT_patronage_calendar.md`.

## Unresolved dates at this checkpoint

January 28 Palladius; February 22 Baradates, 24 Montanus, 29 Oswald; March 23 Domitius; April 4 Plato, 6 Winebald, 14 Ardalion, 22 Joseph; July 19 Arsenius; September 29 Quiriacus; November 2 Victorinus, 22 Devniolin; December 6 Abraham, 10 Mennas, 17 Briarch, 19 Anastasius, 21 Severinus, 22 Chaeromon, 25 Peter.

## Incremental work log

### Batch 0 — initial checkpoint

- Initial report-only builder output was 315 patronages, 136 replacements, 51 unresolved.
- Staging file: `patronage_external_candidates_incremental.csv` (12-column candidate schema).

### Batch 1 — January 8, 17, 25, 28, 31

- Added Erhard of Regensburg (C3167) for Jan 8: the Diocese of Regensburg gives the feast date and identifies him as a diocesan co-patron. Source is in the candidate CSV.
- Added Aidan of Ferns (C1193) for Jan 31: Catholic Encyclopedia and catalog sources give Jan 31 and his patronage of Ferns; the Diocese of Ferns identifies him as diocesan patron. The Ferns parish page says Jan 30, so the final row is medium confidence with that date conflict recorded.
- Jan 17 remains unresolved: St Anthony the Great is a strong patronage candidate, but the canonical name Anthony is already used on Dec 28; no non-colliding alternative was found in this short pass.
- Jan 25 remains unresolved: Paul the Apostle is already used Jan 15; no supported, non-colliding male candidate was found in this batch.
- Jan 28 remains unresolved: the reviewed Julian and Thomas candidates conflict with names already used elsewhere in the 366 roster.
- Applied and saved: 317 patronages, 138 replacements, 49 unresolved. Rebuilt calendar workbook, game SQLite catalog, and creator data. Report-only rerun retained these counts.
- Next batch: February 11 Adolf, February 16 Honestus, February 21 Severian, February 22 Baradates, and February 24 Montanus.

### Batch 2 — February 11, 16, 21, 22, 24

- February 11: staged St. Cædmon of Whitby (C909) as a same-day replacement for Adolf. The English Catholic Encyclopedia and Wikipedia support identity; Acta Sanctorum and Wikipedia support the Feb 11 feast tradition; Catholic Online explicitly lists his patronages as poets, singers, musicians, and English literature. The catalog record lacks usable dates, so the builder now has a reviewed exception giving death c. 680 and leaving birth unknown. Source URLs and the rationale are in `patronage_external_candidates_incremental.csv`. No 366 name collision found.
- February 16: Honestus remains unresolved. Sources confirm the feast but provide no formal patronage. Onesimus shares the date but no sufficiently supported patronage was found; do not infer patronage from his biblical enslavement story.
- February 21: Severian remains unresolved. Gundebert/Gondelbert is a same-day founder of Senones, but the reviewed sources do not establish an unambiguous saint patronage. Peter Damian conflicts with the roster's unique Peter name.
- February 22: Baradates remains unresolved. One commercial devotional page calls him patron of hermits and ascetics, but no strong independent or ecclesiastical corroboration was found. Maximian of Ravenna is a same-day saint, but reliable sources reviewed confirm his cult and local veneration rather than an explicit patronage assignment.
- February 24: Montanus remains unresolved. John Theristus has a claimed patronage of agricultural workers but would duplicate John; Sergius of Caesarea is also blocked by the unique Sergius already on the roster. No supported no-collision replacement was verified.
- Applied and saved: Cædmon of Whitby replaced Adolf on February 11, raising the totals to 318 patronages, 139 replacements, and 48 unresolved. The builder report-only selection was inspected and chose Cædmon with no name/person collision. A post-apply preview continued surfacing a previously reviewed same-ID Aphrodisius claim; Batch 3 below fixes that idempotency issue.

### Batch 3 — February 25, July 30, October 29

- February 25: replaced Caesarius with St. Gerland (Gerlando) of Agrigento. The official Archdiocese of Agrigento identifies him as patron and gives his feast as February 25; the City of Agrigento resolution confirms city and archdiocesan patronage. Wikipedia and the diocesan history support the medieval identity/lifespan. The municipal celebration moved to February 26 in 2024 because the usual date fell on the Second Sunday of Lent. Sources and caveat are in `patronage_external_candidates_batch3_feb.csv`.
- July 30: replaced Olaf with St. Ursus of Auxerre. Nominis and Acta Sanctorum support his identity and July 30 feast; Wikipedia explicitly lists Auxerre as his patronage, with the local fire-prayer story preserved in Acta Sanctorum. Medium confidence; see `patronage_external_candidates_batch3_july.csv`.
- October 29: retained Narcissus of Jerusalem (C791) and added "against insect bites" from the October 29 Catholic Culture calendar, cross-checked against Wikipedia for the identity and feast. Same-saint claim, medium confidence; source is in the incremental candidate CSV.
- Fixed a builder issue: the curated local-source Aphrodisius patronage was being excluded along with its raw catalog snippet, causing it to reappear as a candidate on every preview. The builder now excludes only raw source-catalog claims for C1485 and preserves the reviewed sources.
- Applied and saved: 321 patronages, 141 replacements, 45 unresolved. Rebuilt the calendar workbook (321/141/45), SQLite game catalog (366 calendar rows), and creator data (366 random names, 1,395 recognized canonical names, 30 accepted aliases); README and method counts are current. A report-only preview confirms the same counts and zero remaining eligible replacements in the currently included candidate files.

### Batch 4 — March 6, 11, and 28

- March 6: replaced Baldred with St. Fridolin of Säckingen (C3472). The Swiss Historical Dictionary gives March 6; the Canton of Glarus names him its *Landespatron* (state patron).
- March 11: replaced Vigilius with St. Eulogius of Córdoba (C3226), patron of carpenters and coppersmiths. Catholic Online and the Archdiocese of Baltimore support his identity, death in 859, feast, and patronage. Catalog gender is unknown and the record is outside the audited subset; the sources identify him as a male priest.
- March 28: replaced Venturino with St. Conon of Naso (C6040), patron of Naso. Catholic Online and local municipal/parish sources support the date, patronage, male monastic identity, and 1139–1236 dates. Caveat retained: local sources call him Saint while the French Bishops Conference page calls him Blessed; local sources identify March 28 as his Dies Natalis while the main local patronal festival is in May.
- Saved candidate research in `patronage_external_candidates_batch3_mar_apr.csv` and an explanatory note beside it. Builder reviewed metadata records for C3226 and C6040 to preserve their sourced male/pre-1500 eligibility despite catalog omissions.
- Applied and rebuilt: 324 patronages, 144 replacements, 42 unresolved; workbook, SQLite calendar table, and creator data now reflect the CSV. A report-only rerun found zero remaining candidates in currently included files; the January and September–December research batches are still underway.

## Rules for each batch

1. Save research claims and direct source URLs before proceeding to the next batch.
2. Require evidence for the candidate's identity and exact feast date, plus an explicit patronage statement. Keep local or historically uncertain patronages narrowly described and caveated.
3. Enforce one person and one canonical name family across all 366 rows. Do not assign a second John, Thomas, Victor, Peter, or other already-used name.
4. Run the builder report-only after adding a batch. Apply only after inspecting selected rows, then rebuild the workbook, SQLite catalog, creator data, and this checkpoint.
5. If the task is paused, stop at a saved candidate CSV and updated log. Do not leave evidence only in chat.


### Batch 5 — January 17, January 25, October 23

- January 17: replaced Achillas with St. Sulpicius the Pious of Bourges (C321). The Acta Sanctorum entry supports January 17 and calls him patron of Bourges; it debates exact death-year traditions, so the calendar stores c. 647. The Diocese of Bourges page lists a local January 18 observance while also reporting his January 17 death; the traditional feast assignment remains Jan 17.
- January 25: replaced Amarinus with St. Praejectus (C5458), patron of the parish of Saint-Préjet-d’Allier. The local historical brochure explicitly limits the patronage to that parish. Praejectus was a martyr companion of Amarinus but is a distinct individual.
- October 23: replaced Benedict with Allucio of Campugliano (C1268), secondary patron of the Diocese of Pescia. The official cathedral source gives the October 23 death/cult date, c. 1070 birth, 1134 death, and patronage statement.
- January 28 remains unresolved: promising candidates collide by name; Glastian’s Kinglassie patronage is challenged by place-name scholarship. Research and exclusions are recorded in `patronage_external_candidates_batch3_jan_notes.md`. October research source/caveats are in `patronage_external_candidates_batch3_sep_dec.csv`.
- Applied and rebuilt: {patronages} patronages, {replacements} replacements, {len(unresolved)} unresolved; workbook, SQLite calendar table, and creator data are refreshed.


### Batch 6 — July 21 and December 29

- July 21: retained Arbogast of Strasbourg (C1517) and added his patronage of the Diocese of Strasbourg. The French Bishops’ Conference and diocesan liturgical proper support the local July 21 date and patronage; note the tradition places him in the sixth century while the catalog records 678.
- December 29: replaced Aileran with Ebrulf of Ouche (C3032), patron of a dozen churches in the Diocese of Sens and nearby dioceses. Santi e Beati gives the Roman Martyrology date, summarizes historical sources and the 596 death tradition, and explicitly states the patronage. A different C3033 record has a conflicting 706 date; C3032 is used and the discrepancy noted.
- Candidate source rows are in `patronage_external_candidates_batch4_feb_mar_apr_jul.csv` and `patronage_external_candidates_batch3_sep_dec.csv`.
- Applied and rebuilt: 329 patronages, 148 replacements, 37 unresolved; workbook, SQLite calendar table, and creator data are refreshed.


### Batch 7 — September 18 and December 2

- September 18: replaced Methodius of Olympus with Eumenes (Eumenius) of Gortyna (C3229), patron of Ficulle. The Orthodox Church in America gives September 18 and his seventh-century death; the official Ficulle tourism site names him a town patron and records the local September 18 election/feast tradition.
- December 2: replaced Chromatius with Constantian (Constantien) of Javron (C2730), patron of the church at Javron. Nominis lists December 2 as a feast date (and also August 16 locally); the catalog lists December 1, so the final notes preserve the date discrepancy and confidence is medium. The local shrine source explicitly identifies church patronage.
- Applied and rebuilt: 331 patronages, 150 replacements, 35 unresolved; workbook, SQLite calendar table, and creator data are refreshed.


### Batch 8 — September 5, October 15, and November 21

- September 5: replaced Bertin with Albert of Butrio (supplemental EXT record), patron of the small church at his hermitage. Santi e Beati gives the September 5 feast and dates his life to around 1030–early 12th century; the Don Orione congregation publication explicitly calls him patron of the church. Details are fragmentary/traditional, and patronage is kept local.
- October 15: replaced Antiochus with St. Cannat of Marseille (C2585), patron of the village of Saint-Cannat. Nominis gives the local October 15 feast; an 1850 local history and municipal context support the patronage.
- November 21: replaced Maurus with Maurus of Poreč (supplemental EXT record), patron of Poreč and the Diocese of Poreč. Official city and diocesan sources support the date and patronage. The diocesan historical account notes medieval confusion with a same-named African monk; preserve uncertainty in the description.
- Added reviewed supplemental metadata for Albert and Maurus and taught the builder to export EXT records alongside R_ records, so those IDs and available biography fields persist outside the calendar CSV.
- Applied and rebuilt: 334 patronages, 153 replacements, 32 unresolved; workbook, SQLite calendar table, creator data, and supplemental candidates CSV are refreshed.


### Batch 9 — November 28 and December 28

- November 28: replaced Fionnchu with James of the Marches (supplemental EXT record), patron of Naples. The Vatican State source gives his 1393 birth and November 28, 1476 death; the Biblioteca Nazionale di Napoli source records his co-patronage of Naples. James is the sole James/Jacob name-family member in the 366 roster. A stale `Santiago;Tiago` variant inherited by Houardon from a prior James replacement was cleared from both calendar CSVs; future replacement applications now clear old-identity variants automatically.
- December 28: kept Anthony the Hermit (C146) and added the reported patronage of hermits and miracle-seekers. The claim is explicit in the Wikipedia article, whose only patronage citation is secondary Saintapedia; medium confidence and this limitation remain in the row notes.
- The Orthodox Michael of Tver candidate was excluded because the sources established Orthodox local veneration, not Catholic recognition in the scope of this catalog.
- Applied and rebuilt: 336 patronages, 154 replacements, 30 unresolved; workbook, SQLite calendar table, creator data, and supplemental candidates CSV are refreshed.


### Batch 10 — February 16, 21, 26; March 9, 31; April 10, 24

- February 16: replaced Honestus with Onesimus of Colossae (C4908), patron of servants and slaves. Catholic Online gives the feast and identity; an academic study and Irish Jesuit source support patronage. Retain the identity-conflation caveat around later Onesimus traditions.
- February 21: replaced Severian with Paterius of Brescia (C5240), titular/guardian patron of the Paisco parish church. Acta Sanctorum and the catalog give the feast; a Brescia historical study provides the local claim.
- February 26: retained Porphyry of Gaza (C5554) and added Gaza patronage. Catholic Online gives the Western February 26 feast; the Palestinian Higher Presidential Committee for Church Affairs directly calls him bishop and patron of Gaza. The Orthodox source gives March 10; this calendar retains the catalog's Catholic date.
- March 9: retained Pacian (C5193) and added the historical patronage of Barcelona's confraternity of St. Pacian, supported by a study citing a 1639 notarial record. Keep the claim narrowly scoped to that historical confraternity.
- March 31: replaced Benjamin with Guy/Guido of Pomposa (C474), patron of Speyer and its diocese. Catholic Online and a City of Speyer publication support the March 31 date and patronage.
- April 10: replaced Apollonius with Macarius of Ghent (C4384), invoked in Flanders against plague and epidemic disease. The Catholic Church in Norway biography gives the date and patronage.
- April 24: replaced Egbert with Honorius of Brescia (C3799), locally invoked for headache relief. Catholic Online gives the date; Acta Sanctorum documents the Brescia custom, especially on April 24.
- Applied and rebuilt: 343 patronages, 159 replacements, 23 unresolved; workbook, SQLite calendar table, creator data, and supplemental candidates CSV are refreshed.


### Batch 11 — April 29

- Replaced Wilfrid the Younger with St. Torpes of Pisa (C2358), patron of Saint-Tropez. The City of Pisa identifies April 29 as the liturgical feast; the official city of Saint-Tropez calls him the city's patron. Catholic Online and Nominis support identity/date. The source catalog has no gender value, so the builder now includes reviewed male identity and pre-1500 evidence; early-life and exact death-year traditions remain unreliable and are noted.
- Applied and rebuilt: 344 patronages, 160 replacements, 22 unresolved; workbook, SQLite calendar table, creator data, and supplemental candidates CSV are refreshed.


### Batch 12 — July 13

- Replaced Silas with St. Dogfan (Doewan, C2918), patron of Llanrhaiadr ym Mochnant in Wales. The History of Wales profile, drawing on *Lives of the British Saints*, reports his patronage and July 13 in numerous 15th-century calendars; Catholic Online independently gives July 13 and the traditional 5th-century period. The 1546 Prymer gives July 12, and the legendary chronology is uncertain, so confidence is medium. Because the catalog gender field is blank, the builder now records reviewed male/pre-1500 evidence without changing the source catalog. Sources, caveats, and rejected leads are in `patronage_external_candidates_batch5_jul13_jul19.csv` and its adjacent note.
- July 19 remains unresolved. Bernold/Bernulf has strong July 19 and guild patronage evidence but is explicitly aliased as Benno, already represented June 16; the candidate is excluded to preserve one name family. Other reviewed leads had disputed dates or unsupported patronage.
- Applied and rebuilt: 345 patronages, 161 replacements, 21 unresolved; workbook, SQLite calendar table, creator data, and supplemental candidates CSV are refreshed. Validation confirms 366 unique dates, IDs, and canonical name keys; the game database contains 366 calendar rows.


### Batch 13 — October 25 and final unresolved-date pass

- Replaced Guesnoveus with Minias of Florence / San Miniato (C5132), diocesan compatron, on October 25. The official Diocese of San Miniato gives the feast, identifies him as a male martyr, and calls him the diocese's compatron; it also cautions that his historicity and early hagiography are uncertain. The catalog gender field is blank, so the builder now carries reviewed male/pre-1500 evidence. `Miniato` is included as a sourced name variant. See `patronage_external_candidates_batch6_oct_dec.csv` and its notes.
- The final targeted reviews added no other qualifying candidates for the remaining dates. January–April findings are in `patronage_external_candidates_batch6_jan_apr_final_review.md`; July 19/September 29 findings are in `patronage_external_candidates_batch6_jul19_sep29.md`; October–December findings are in `patronage_external_candidates_batch6_oct_dec_notes.md`. Bernold/Bernulf was excluded because he is an alias of roster Benno; other prominent leads failed date, Catholic-scope, collision, or explicit-patronage checks.
- Added Dogfan's attested Welsh forms Doewan, Dogwan, Doewon, Doefon, Dwywan, and Dwywon as recognized variants in the alias table; the source-name-variants field and builder metadata preserve the linkage.
- Applied and rebuilt: 346 patronages, 162 replacements, 20 unresolved; workbook, SQLite calendar table, and creator data are refreshed. The final focused builder preview reports zero eligible replacements in the included evidence files.
