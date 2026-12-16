"""Combine published 2025 boy-name counts for England, Wales, and Scotland."""

import csv
import io
import zipfile
from collections import Counter
from pathlib import Path


HERE = Path(__file__).resolve().parent
EW_SOURCE = "https://babydata.co.uk/data/names/"
SCOTLAND_SOURCE = "https://www.nrscotland.gov.uk/publications/babies-first-names-2025/"


def read_ew() -> Counter:
    counts = Counter()
    with (HERE / "babydata_names_1996_2025.csv").open(encoding="utf-8-sig", newline="") as handle:
        for row in csv.DictReader(handle):
            if row["sex"] == "boy" and row["2025"]:
                counts[row["name"]] += int(row["2025"])
    return counts


def read_scotland() -> Counter:
    counts = Counter()
    with zipfile.ZipFile(HERE / "nrs_all_names_1974_2025.zip") as archive:
        with archive.open("full-list-1974-2025.csv") as raw:
            rows = csv.DictReader(io.TextIOWrapper(raw, encoding="cp1252", newline=""))
            for row in rows:
                if row["Year"] == "2025" and row["Sex"] == "Boy":
                    counts[row["Name"]] += int(row["Number"])
    return counts


def main() -> None:
    ew = read_ew()
    scotland = read_scotland()
    assert ew["Muhammad"] == 5957 and ew["Noah"] == 4075
    assert scotland["Noah"] == 318 and scotland["Luca"] == 302
    names = sorted(ew.keys() | scotland.keys(), key=lambda name: (-(ew[name] + scotland[name]), name))
    with (HERE / "great_britain_top100_boys_2025.csv").open("w", encoding="utf-8", newline="") as handle:
        writer = csv.writer(handle)
        writer.writerow(("position", "rank", "name", "england_wales_births", "scotland_registrations", "combined_count", "year", "region", "england_wales_source", "scotland_source"))
        prev_count = None
        rank = 0
        for position, name in enumerate(names[:100], 1):
            combined = ew[name] + scotland[name]
            if combined != prev_count:
                rank = position
            writer.writerow((position, rank, name, ew[name], scotland[name], combined, 2025, "Great Britain", EW_SOURCE, SCOTLAND_SOURCE))
            prev_count = combined


if __name__ == "__main__":
    main()
