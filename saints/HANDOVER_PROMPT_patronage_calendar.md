# Handover: Lord's Will patron-saint calendar

## Saved state

Workspace: `D:\Desktop\Godot\knight\saints`

The current patronage review is saved in the final datasets. The calendar has 366 rows with 366 unique dates, names, and saint IDs; 315 rows have a sourced patronage entry, 136 are same-day replacements, and 51 remain unresolved. The unresolved entries have blank `patron_of` fields. The final audit and workbook show these same counts.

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
- The builder is `research/build_patronage_calendar_FINAL.py`. It checks date/name/person collisions, carries confidence and sources, and supports `--list-unresolved` and `--apply`.
- It prefers broader documented cult reach when comparing otherwise eligible same-name candidates. In particular, Victor of Braga was selected for April 12 as a parish titular patron; Victor of Marseille for July 21 is blocked by that unique-name choice.
- The source catalog's raw Aphrodisius text describes relic processions, so that wording is excluded as a patronage claim. A separate local liturgical manuscript and local sources explicitly establish Aphrodisius as patron of Béziers; the final April 28 row uses that supported claim.
- The final roster corrects catalog identity/display metadata for Victor of Braga (C1961) and Melanius of Rennes (C429) in the calendar builder only. C1961's historicity is debated. C429 is mislabelled “Melanie” in the catalog despite referring to the male bishop; the calendar uses “Melanius” and records the January 6 versus November 6 feast-date caveat.
- Other qualified local claims remain explicitly scoped: e.g. Juvin's local folk healing cult, Stapin's historically uncertain gout invocation, and Houardon as patron of Landerneau.
- Cognomen corrections are already in `cognomens_categorized_FINAL.csv`, `cognomen_categories_FINAL.xlsx`, and the creator data: `The Gay`, `The Quiet`, `The Restless`, and `The Wild` are generic random-pool terms. `The Gay` is intended in the medieval sense “merry/cheerful.” Feature terms remain tied to portrait controls.

## Important builder caution

The builder was patched to preserve replacement status and notes on reruns and to avoid replacing curated replacement claims with raw catalog text. The final applied outputs were rebuilt, and a report-only rerun retained the 315/136/51 counts. That rerun still reports one selected no-collision candidate but does not change the counts. Inspect the candidate and audit before applying again; do not overwrite the saved outputs blindly.

## Remaining unresolved days

January: 8 Atticus; 17 Achillas; 25 Amarinus; 28 Palladius; 31 Eusebius.

February: 11 Adolf; 16 Honestus; 21 Severian; 22 Baradates; 24 Montanus; 25 Caesarius; 26 Porphyry; 29 Oswald.

March: 6 Baldred; 9 Pacian; 11 Vigilius; 23 Domitius; 28 Venturino; 31 Benjamin.

April: 4 Plato; 6 Winebald; 10 Apollonius; 14 Ardalion; 22 Joseph; 24 Egbert; 29 Wilfrid.

July: 13 Silas; 19 Arsenius; 21 Arbogast; 30 Olaf.

September: 5 Bertin; 18 Methodius; 29 Quiriacus.

October: 15 Antiochus; 23 Benedict; 25 Guesnoveus; 29 Narcissus.

November: 2 Victorinus; 21 Maurus; 22 Devniolin; 28 Fionnchu.

December: 2 Chromatius; 6 Abraham; 10 Mennas; 17 Briarch; 19 Anastasius; 21 Severinus; 22 Chaeromon; 25 Peter; 28 Anthony; 29 Aileran.

## Prompt to give the next agent

> Continue the Lord's Will patron-saint calendar task from the saved state in `D:\Desktop\Godot\knight\saints\HANDOVER_PROMPT_patronage_calendar.md`. Do not restart the consolidation, 366-name selection, or character creator work.
>
> First inspect the current final CSV, patronage audit, candidate files, and `research/build_patronage_calendar_FINAL.py`. Preserve the 366 unique dates, unique canonical names/people, John the Evangelist on Dec 27, Thomas Aquinas on Mar 7, and Jesus exclusion. Do not invent patronages: require direct identity/date evidence and a source explicitly supporting the patronage. If no suitable same-day male pre-1500 candidate exists without a name/person collision, leave the patronage blank and document the search.
>
> Focus on the 51 unresolved dates listed above, especially candidates with exact feast dates and non-colliding given names. Existing candidate sources and exclusions are recorded in the `research/patronage_external_candidates_*.csv` files. Avoid reusing a saint or canonical name already assigned. Preserve caveats for local, disputed, or historical claims.
>
> When research is complete, run the builder in report-only mode first, inspect any candidate changes and the audit trail, then apply only reviewed changes. Rebuild the Excel calendar, SQLite game catalog, and `character_creator_data.js` if the final CSV changes. Update the README and method document with the resulting counts. Do not run broad tests unless requested; perform only the validation needed to confirm 366 rows, unique dates/names/IDs, source links, and matching workbook/database counts.
>
> Preserve the user's cognomen decisions: `The Quiet`, `The Wild`, and `The Restless` are generic, not reputation-based; “gay” is medieval “merry/cheerful” and may be in the generic pool. The creator should remain plain and locally executable.
