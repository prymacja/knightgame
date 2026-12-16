# Saint catalog build report

## Created files

- `saints_master.sqlite` is the consolidated source catalog.
- `saints_master.csv` is the same catalog as a UTF-8 CSV.
- `male_saints_before_1500.sqlite` is the filtered database with the same record fields.
- `male_saints_before_1500.csv` is the filtered catalog as a UTF-8 CSV.
- `name_overlap_2025.csv` lists the top-100 name matches and nonmatches.
- `build_summary.json` records build counts and name-overlap totals.
- `build_saints_database.py` rebuilds both databases and exports.

## Consolidation

The master contains **8,824 records**. It starts with 7,728 Catholic.org ID records and combines the 1,855-row `saints.csv` list when a normalized full name identifies one compatible record. All **1,855 source rows** have row-level provenance links. Entries without a unique match stay as separate records. **80 possible ambiguous matches** are listed in the `unresolved_wikipedia_matches` table for review.

The duplicate `saints2.xlsx` and calendar workbook are cataloged with their source hashes and roles. Their overlapping data is represented by the underlying CSV source once. The existing one-per-day and refined spreadsheets are tagged as step-three draft materials and are not used to select patrons.

Same-name Catholic.org records retain separate IDs because many are distinct saints. Where identity is ambiguous, rows remain separate and keep their original source row. The medieval calendar remains in its own table. Calendar names are linked only when a unique catalog record can be established from the name and available feast date. The calendar's inferred gender is retained as source metadata and is not accepted by itself as gender evidence.

The `image_path` field preserves **2,934 image links** as paths relative to this folder, under `saint_images/`.

The master retains people and non-person source pages to preserve the input catalog. Its status counts are:

- 5,906 individual saint records from Catholic.org.
- 1,096 individuals from the additional saint list.
- 971 blessed records.
- 696 group or general pages.
- 155 unmarked pages.

## Male saints born before 1500

The filtered database contains **2,043 records**. Each record must be classified as an individual saint, have direct male evidence in the biography or role data, and have a conservative date bound showing birth before 1500. A parsed death date before 1500 establishes that the person was born before 1500 when birth is missing. Rows supported only by a masculine first-name pattern or the calendar scraper's default gender are excluded.

A reviewed override corrects C1657 St. Balbina to female and excludes her from this male-only subset. The [Catholic Encyclopedia entry](https://www.newadvent.org/cathen/02216a.htm) identifies Balbina as Quirinus's daughter.

Those records contain **1,329 distinct first-name spellings** after capitalization, punctuation, and accent normalization. Repeated saints with names such as John remain separate records, while a game name picker can use one row per distinct name.

The original birth, death, feast, patronage, description, Catholic.org ID, source-row references, and image path are retained. The raw date text stays alongside parsed year bounds and an evidence label. The parser is cautious with approximate or unclear dates, so some eligible people are not included when the supplied text cannot prove the cutoff.

The master marks 3,238 records male, 663 female, and 4,923 unknown. Of the filtered rows, 1,554 have no usable raw birth date and therefore qualify through a parsed death date before 1500. 2 filtered rows have no description.

## Common-name overlap

The comparison normalizes capitalization, punctuation, and accents. It matches each current first-name spelling against saint given names. Translations, diminutives, and other name variants are not merged. These top-100 tables rank boys born or registered in 2025, so they represent recent naming trends and do not rank all living men.

- The United States list has **27 of 100** names in the filtered pool.
- The England and Wales list has **26 of 100** names in the pool.
- The Great Britain list has **25 of 100** names in the pool.

US matched names include Adrian, Alexander, Andrew, Anthony, Benjamin, Christian, Christopher, Daniel, David, Henry, Isaac, Jacob, James, John, Joseph, Julian, Leo, Luke, Matthew, Michael, Owen, Robert, Sebastian, Silas, Theodore, Thomas, William.

England and Wales matched names include Adam, Albert, Alexander, Alfred, Benjamin, Daniel, David, Felix, Frederick, George, Henry, Isaac, Jacob, James, Joseph, Leo, Louis, Michael, Ralph, Rupert, Sebastian, Theodore, Thomas, Vincent, William, Zachary.

Great Britain matched names include Adam, Albert, Alexander, Alfred, Benjamin, Daniel, David, Felix, Frederick, George, Henry, Isaac, Jacob, James, Joseph, Leo, Louis, Michael, Rupert, Sebastian, Theodore, Thomas, Vincent, William, Zachary.

The US names use [Social Security Administration 2025 baby-name data](https://www.ssa.gov/oact/babynames/). England and Wales names use the [ONS 2025 boys' dataset](https://www.ons.gov.uk/peoplepopulationandcommunity/birthsdeathsandmarriages/livebirths/datasets/babynamesenglandandwalesbabynamesstatisticsboys). The Great Britain ranking adds exact-spelling counts from ONS and [National Records of Scotland 2025](https://www.nrscotland.gov.uk/publications/babies-first-names-2025/). The datasets use slightly different periods and collection methods. `research/SOURCES.md` records transcription sources and methodology.

## Step 3 recommendation

Create a curated game calendar with one selected patron for each month and day, including an explicit February 29 rule. Describe it as a game index. It will be separate from the official General Roman Calendar. Medieval calendars varied by region and religious community, and feast rankings determined precedence when dates collided. Prefer a documented feast on that date and evidence of medieval veneration. Use universal-calendar status and feast rank as secondary signals, then sourced breadth of cult and documentation quality. Resolve ties by review and record the reason, source tradition, and date certainty. Keep Wikipedia page length as a last tie-break at most.

If the game has a fixed year, birth before 1500 alone does not establish that the saint had died or was venerated by then. Require evidence for both when available. For a button labeled random name, sample distinct normalized names with equal probability, then show that name's saint records as possible patron explanations. A separate random saint control can sample records, where repeated names receive more weight.

The [Vatican Directory on popular piety and liturgy](https://www.vatican.va/content/dam/wss/roman_curia/congregations/ccdds/documents/rc_con_ccdds_doc_20020513_vers-direttorio_en.html) distinguishes the universal calendar from local calendars. The [USCCB February 29 note](https://www.usccb.org/about/divine-worship/newsletter/upload/newsletter-2018-04.pdf) says the day has four Roman Martyrology entries and does not appear in the calendar. [Columbia's medieval calendar exhibit](https://liturgical.columbia.edu/exhibits/liturgicalyear/) describes local feast rankings. The [University of Nottingham's dating guide](https://www.nottingham.ac.uk/ManuscriptsandSpecialCollections/researchguidance/datingdocuments/juliangregorian.aspx) explains Julian and Gregorian date differences.

## Tables and rebuild

Both SQLite files contain `saints`, `source_files`, `saint_source_rows`, `calendar_entries`, and `saint_feasts`. The master also contains `unresolved_wikipedia_matches`. The `saints` table preserves raw source fields alongside parsed bounds, evidence labels, image linkage, and both source identifiers. `source_files` stores SHA-256 hashes of the input files.

Run `python build_saints_database.py` with `openpyxl` installed to rebuild the databases and CSV exports.
