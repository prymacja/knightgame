# Methodology for the 366-day patron roster

## Selection goal

The game roster assigns one distinct male saint or blessed to each Gregorian calendar day, including February 29. Each row has one individual, one canonical given-name family, and a documented feast or commemoration date. Repeated names are not used to fill additional days. Jesus is kept out of the roster and handled as a special name-entry rule in the character creator.

## Candidate and date evidence

The normal candidate pool is the audited male pre-1500 catalog. Candidates need a fixed month/day in the catalog's Catholic feast field. The roster retains the source text and URL. Biblical male figures and requested common-name exceptions are carried in separate source tables, with estimated dates and explicit evidence notes rather than being silently mixed into the historical catalog.

The date format is Gregorian month/day for the game. The catalog can combine different regional and historical traditions; this roster does not claim that every date was universal across medieval Europe. If a date or identity needs a curated exception, its evidence, source URL, and reason are recorded in the row. February 29 has an explicit leap-day rule.

## One-to-one matching and significance proxy

The generator first reserves seven documented or user-directed choices: John the Evangelist (the requested John), Oswald for February 29, Leobinus for March 14, Dunstan for May 19, Maternus for September 14, Peter the Venerable for December 25, and Thomas Aquinas for March 7. It then uses maximum-cardinality bipartite matching to fill the remaining days and unique name families from the fixed-feast candidates.

Candidate preference is a transparent sorting proxy, not a measure of holiness. It combines inclusion and rank in the previous 366-name shortlist, matching saint identity, canonized saint rather than blessed status, linked calendar attestations, explicit pre-1500 evidence, and available biography detail. The matching prioritizes filling every day while preventing a repeated name family. A more rigorous significance ranking would need a defined medieval region and period, its local calendars and feast grades, and systematic data on cult breadth and historical veneration.

## Explicit exceptions and limits

- Thomas is represented once, by Thomas Aquinas (C2530) on his medieval March 7 feast; Thomas the Apostle remains in biblical records but is not a second Thomas entry.
- John is represented once, by John the Evangelist (C67), on December 27.
- Oswald is assigned to the distinct leap-day slot from the cited Martyrology listing. This does not claim February 29 as his only or ordinary-year date.
- Blessed Peter the Venerable is the individual listed in the cited Roman Martyrology page for December 25. His catalog feast of May 11 remains visible in a separate field, and Christmas remains the day's principal observance. The row is explicitly marked `blessed`; it is not presented as a canonized saint.
- Maternus is a secondary commemoration on September 14; the Exaltation of the Holy Cross remains the principal observance.
- The catalog's single-date values may represent different local or later Catholic traditions. The dataset preserves the source date, while a future historical-calendar pass should select a specific medieval locale and century and validate its contemporary kalendars.

## Name recognition and aliases

The creator recognizes canonical male saint names from the wider filtered database, the 366 roster, biblical records, and explicitly reviewed additions. Full linguistic forms such as Luca for Luke may be accepted where the alias table records the equivalence and source. Diminutives such as Freddie are rejected rather than expanded automatically. Arthur is a separately documented exception: the historical person was Blessed John Thorne, who used Arthur as a religious name and died after 1500; the data does not mislabel him as a canonized Saint Arthur. Muhammad and spelling forms such as Mohammed are not linked to Christian saints.

Jesus is not a selectable saint name and is blocked with the character-creator message `Sorry, you cannot chose this name`.

## Rebuild

From the project root, run `python saints/research/build_significant_saints_366_draft.py`, then `python saints/research/build_calendar_saints_366.py`, `python saints/build_game_catalog.py`, and `python generate_character_creator_data.py`. The generated 366-day CSV is the game-facing calendar roster; the SQLite game catalog exposes it as `saints_calendar_366`.

## Selected evidence sources

- [Orthodox Church in America's Forefathers commemoration](https://www.oca.org/saints/lives/0999/12/22/81-sunday-before-the-nativity) for Old Testament figures' liturgical context.
- [Vatican, *Sacrosanctum Concilium*, paragraph 111](https://www.vatican.va/archive/hist_councils/ii_vatican_council/documents/vat-ii_const_19631204_sacrosanctum-concilium_en.html) on universal and particular saint calendars.
- [Columbia's medieval liturgical-year exhibit](https://liturgical.columbia.edu/exhibits/liturgicalyear/) on the sanctorale and historical feast rankings.
- [University of Nottingham's Julian and Gregorian guide](https://www.nottingham.ac.uk/ManuscriptsandSpecialCollections/researchguidance/datingdocuments/juliangregorian.aspx) on calendar conversion history.
- Date-specific sources are stored directly in each exception row of the calendar dataset.
