# Lord's Will saints datasets — final package

These files are the current working data package for the Lord's Will name and patron-saint feature. The game-facing calendar is `saints_calendar_by_day_366_FINAL.csv`: one distinct male saint or blessed, and one normalized given-name family, assigned to every Gregorian calendar date including February 29. It retains source dates, assignment dates, feast/commemoration sources, lifespan, description, status and sourced patronage when available.

## Archived images

The original saint images are stored in `saint_images.zip`. The game does not load them at runtime. To restore the files from the repository root in PowerShell, run `Expand-Archive -LiteralPath .\saints\saint_images.zip -DestinationPath .\saints\saint_images`. The extracted directory is ignored by Git.

## Main data

- `saints_master_FINAL.csv` / `.sqlite`: consolidated source catalog.
- `male_saints_before_1500_FINAL.csv` / `.sqlite`: filtered male pre-1500 subset, with source fields retained.
- `saints_game_catalog_FINAL.sqlite`: game-oriented database including the 366-day calendar and recognition tables.
- `saints_calendar_by_day_366_FINAL.csv` / `.xlsx`: one selected person and distinct name per calendar day; includes feast-day assignment, patronage evidence, and citations. The workbook has a compact `Calendar` sheet and a `Full Data` sheet retaining every CSV field.
- `saints_calendar_by_day_366_method_FINAL.md` and `saints_calendar_selection_methodology_FINAL.md`: selection rules, date exceptions, and limitations.
- `saints_name_significance_366_PROVISIONAL.csv`: the earlier name-level shortlist used as a scoring input. The daily calendar is the gameplay list; this separate ranking remains provisional because the available sources do not systematically encode medieval feast grades or breadth of cult.

## Recognition and supporting data

- `biblical_figure_records_FINAL.csv`: biblical figures and chronology estimates, with date basis and sources. Jesus is in the separate `biblical_name_recognition_FINAL.csv`, not the saint roster.
- `male_saint_name_aliases_FINAL.csv`: reviewed full-form aliases and special-case decisions. Luca is accepted for Luke; diminutives such as Freddie are rejected. The newly selected Dogfan and Minias also accept documented forms Doewan/Dogwan and Miniato. Arthur is represented transparently as an exception for Blessed John Thorne, who used Arthur as a religious name and died after 1500; this is not a claim that he was a canonized Saint Arthur.
- `common_name_resolutions_FINAL.csv`: decisions for common England and Wales names, including rejected names and exceptions.
- The three 2025 US, England and Wales, and Great Britain top-100 files and `common_name_overlap_2025_FINAL.csv` retain the comparison inputs.
- `patronage_evidence_FINAL.csv`: source-linked patronage claims used in the calendar, when available. Empty patronage fields mean no claim was admitted.
- `patronage_assignment_audit_FINAL.csv`: per-day decision, source, confidence, and replacement trail.
- `patronage_external_candidates_FINAL.csv`: supplemental candidate records used when a selected saint was not in the consolidated catalog.

Latest reviewed patronage build: 346 of 366 days have a source-backed patronage entry, including 162 same-day replacements. The other 20 remain explicitly unresolved after the recorded searches and name-collision checks; their `Patron Saint Of` values are blank rather than inferred. Recent assignments include Sulpicius of Bourges (Jan 17), Praejectus (Jan 25), Onesimus (Feb 16), Paterius (Feb 21), Porphyry of Gaza (Feb 26), Cædmon of Whitby (Feb 11), Fridolin of Säckingen (Mar 6), Pacian (Mar 9), Eulogius of Córdoba (Mar 11), Conon of Naso (Mar 28), Guy of Pomposa (Mar 31), Macarius of Ghent (Apr 10), Honorius of Brescia (Apr 24), Torpes of Pisa (Apr 29), Gerland/Gerlando of Agrigento (Feb 25), Eumenes of Gortyna (Sep 18), Albert of Butrio (Sep 5), Cannat (Oct 15), Allucio (Oct 23), Arbogast (July 21), James of the Marches (Nov 28), Ursus of Auxerre (July 30), Narcissus of Jerusalem (Oct 29), Constantian (Dec 2), Anthony of Lérins (Dec 28), Ebrulf of Ouche (Dec 29), Dogfan of Wales (July 13), and Minias of Florence / San Miniato (October 25); sources and confidence notes are retained in the research candidate and evidence files.

## Cognomens

- `cognomens_categorized_FINAL.csv` is the full 140-entry source table with category, comment, and randomization rule. `The Gay`, `The Quiet`, `The Restless`, and `The Wild` are generic random-pool terms; `The Gay` is interpreted in its medieval sense of merry or cheerful.
- `cognomen_categories_FINAL.xlsx` is the formatted workbook; `cognomen_sources_FINAL.csv` lists supporting references.
- The character creator's feature-based random terms are limited to the portrait controls: skin tone, hair color, and hairstyle. The Ethiopians, Moors, and Africans are mapped to the dark-skin choice because of historical complexion associations, while the workbook notes that the terms also carried broader and changing meanings. Reputation-based terms are not part of random rolls.

## Curated calendar decisions

- Thomas appears once, as Thomas Aquinas (March 7, his medieval feast); the Apostle remains in biblical records but is not selected as the Thomas patron.
- John appears once, as John the Evangelist (December 27).
- February 29 is a separate leap-day slot assigned to Oswald using the cited Martyrology listing.
- December 25 uses Blessed Peter the Venerable from the cited Martyrology page as an individual secondary commemoration. His catalog feast remains May 11, and Christmas remains the principal observance. The row is marked blessed.
- Jesus is not in the 366 list; the character creator displays `Sorry, you cannot chose this name`.

The calendar is a documented game roster drawing on Catholic and medieval-date sources. It does not claim a universal medieval European calendar. A region- and century-specific local kalendar review would be needed for stricter historical simulation.
