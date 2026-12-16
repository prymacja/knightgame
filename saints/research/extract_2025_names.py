"""Extract the published 2025 top-100 boy-name tables from saved HTML pages.

The upstream government datasets are linked in SOURCES.md. The saved HTML
pages transcribe those datasets and make the extraction reproducible even
when the government download endpoints block automated requests.
"""

import csv
import re
from pathlib import Path

from bs4 import BeautifulSoup


HERE = Path(__file__).resolve().parent
SOURCES = (
    (
        "us",
        "us_top100_source.html",
        "us_top100_boys_2025.csv",
        "https://namebarometer.com/us/rankings/top-100-boys",
        "https://www.ssa.gov/oact/babynames/",
    ),
    (
        "england_wales",
        "ew_top100_source.html",
        "england_wales_top100_boys_2025.csv",
        "https://ukbabynames.co.uk/by-nation/england-and-wales",
        "https://www.ons.gov.uk/peoplepopulationandcommunity/birthsdeathsandmarriages/livebirths/datasets/babynamesenglandandwalesbabynamesstatisticsboys",
    ),
)


def extract(region: str, input_name: str, output_name: str, url: str, official_url: str) -> None:
    html = (HERE / input_name).read_text(encoding="utf-8")
    tables = BeautifulSoup(html, "html.parser").find_all("table")
    table = tables[0] if region == "us" else tables[-1]
    rows = []
    for tr in table.find_all("tr"):
        cells = [cell.get_text(" ", strip=True) for cell in tr.find_all(["td", "th"])]
        if len(cells) < 3 or not re.fullmatch(r"\d+(?: joint)?", cells[0]):
            continue
        rank = int(cells[0].split()[0])
        rows.append((rank, cells[1], int(cells[2].replace(",", "")), 2025, region, official_url, url))
    assert len(rows) == 100, (region, len(rows))
    assert rows[0][0] == 1 and rows[-1][0] == 100, region
    assert len({row[1] for row in rows}) == 100, region
    with (HERE / output_name).open("w", encoding="utf-8", newline="") as handle:
        writer = csv.writer(handle)
        writer.writerow(("rank", "name", "births", "birth_year", "region", "official_source_url", "transcription_url"))
        writer.writerows(rows)


if __name__ == "__main__":
    for source in SOURCES:
        extract(*source)
