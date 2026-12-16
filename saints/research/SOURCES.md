# Contemporary name coverage lists

The three rankings contain the top 100 boys' names for 2025. They are recent
baby-name trends, not a census of names among all living men. They help measure
how often current popular spellings appear in the saint-name catalog.

| File | Region | Official data source | Saved table source |
| --- | --- | --- | --- |
| `us_top100_boys_2025.csv` | United States | [Social Security Administration](https://www.ssa.gov/oact/babynames/) | [NameBarometer ranking](https://namebarometer.com/us/rankings/top-100-boys) |
| `england_wales_top100_boys_2025.csv` | England and Wales | [Office for National Statistics, 2025 boys' names](https://www.ons.gov.uk/peoplepopulationandcommunity/birthsdeathsandmarriages/livebirths/datasets/babynamesenglandandwalesbabynamesstatisticsboys) | [UK Baby Names ranking](https://ukbabynames.co.uk/by-nation/england-and-wales) |
| `great_britain_top100_boys_2025.csv` | England, Wales, and Scotland | ONS and [National Records of Scotland, 2025](https://www.nrscotland.gov.uk/publications/babies-first-names-2025/) | [BabyData full ONS table](https://babydata.co.uk/data/names/) and the [NRS full-name archive](https://www.nrscotland.gov.uk/media/0ytjopcq/all-names-given-to-babies-between-1974-to-2025.zip) |

The Great Britain ranking is a local calculation in `build_gb_2025.py`. It adds
the ONS England and Wales count to the NRS Scotland count for each exact
spelling, then ranks by the combined count. ONS counts births occurring in
2025. NRS counts births registered in 2025. Their periods and collection
methods differ slightly. The GB table is a practical comparison list, not an
official harmonized statistic. Northern Ireland is outside Great Britain and
is not included. The source tables suppress rare names that cannot affect the
top 100.

SSA and ONS download endpoints challenged or denied automated access during
collection. The US and England and Wales lists were transcribed from the saved
HTML tables in this folder. Their top ten values match the official releases.
The Great Britain data combines an ONS-derived full table with the NRS archive.
The CSVs preserve source URLs, year, rank, counts, and region. Each has 100
distinct spellings. Spelling variants remain separate.

Official references include the [SSA's 2025 release](https://www.ssa.gov/news/en/press/releases/2026-05-08.html), the [ONS 2025 release](https://www.ons.gov.uk/releases/babynamesinenglandandwales2025), and the [NRS 2025 publication](https://www.nrscotland.gov.uk/publications/babies-first-names-2025/).
