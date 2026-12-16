"""Add reviewed patronages to the 366-name research CSV.

Run after build_significant_saints_366_draft.py. Values are devotional
attributions and do not establish that a patronage existed in the game period.
Only explicitly selected catalog patron fields or separately cited sources
are used. Missing evidence is represented by an empty cell.
"""

import csv
import sqlite3
from pathlib import Path

HERE = Path(__file__).resolve().parent
CATALOG = HERE.parent / "saints_master.sqlite"
DATA = HERE / "significant_saints_366.csv"
EVIDENCE = HERE / "patronage_evidence.csv"

# Each entry was checked against the selected saint's patron_raw catalog field.
# Condense lists for display and omit unsupported or invocation-only wording.
CATALOG_PATRONAGES = {
    "C4": "the Universal Church, fathers and workers",
    "C305": "notaries and Venice",
    "C84": "bankers",
    "C76": "physicians and surgeons",
    "C410": "architects",
    "C109": "fishermen and singers",
    "C59": "pilgrims and Spain",
    "C91": "missions and theologians",
    "C5358": "fishermen, net makers and shipbuilders",
    "C127": "desperate causes",
    "C280": "England and Catalonia",
    "C103": "soldiers and athletes",
    "C639": "Nola",
    "C124": "childless people and dukes",
    "C329": "converts and refugees",
    "C2135": "Laoag City and Ilocos Norte",
    "C261": "hospital administrators",
    "C4345": "Groningen, Deventer and East Frisia",
    "C24": "lost things",
    "C182": "sailors",
    "C2146": "people with epilepsy",
    "C1011": "France and hairdressers",
    "C491": "Northumbria",
    "C419": "bookbinders, poets and Derry",
    "C16": "beekeepers, beggars and Milan",
    "C336": "theologians",
    "C26": "students and Europe",
    "C33": "Poland and Lithuania",
    "C36": "travelers, bachelors and gardeners",
    "C37": "marble workers",
    "C50": "animals, merchants and ecology",
    "C56": "educators and the Society of Jesus",
    "C10": "archaeologists, biblical scholars and translators",
    "C4991": "Angers",
    "C89": "Ireland",
    "C159": "young people and happy marriages",
    "C3606": "Aosta and vineyards",
    "C583": "shepherds",
    "C883": "motorcyclists",
    "C271": "metalworkers",
    "C799": "the city of St. Gall",
    "C300": "prisoners and captives",
    "C1568": "St. Asaph",
    "C555": "Ghent and Haarlem",
    "C906": "Essex and interpreters",
    "C3847": "Clermont-Ferrand",
    "C2899": "lawyers",
    "C5084": "falsely accused people and traveling merchants",
    "C373": "physicians and midwives",
    "C253": "butchers, guards and soldiers",
    "C3802": "hunters, mathematicians and opticians",
    "C774": "Cornwall",
    "C5416": "Bologna",
    "C716": "weavers and the Diocese of Augsburg",
    "C1477": "Pamiers and Palencia",
    "C868": "Massa Marittima",
    "C3559": "the abbey of Lézat",
    "C3829": "Lithuania",
    "C2451": "Cagliari",
    "C2467": "Nuremberg and Bavaria",
    "C144": "scientists and philosophers",
    "C723": "builders",
}

# Additional sources explicitly identify the selected person and patronage.
EXTERNAL_PATRONAGES = {
    "C67": ("authors, editors and writers", "https://www.archbalt.org/st-john-the-evangelist/", "Archdiocese of Baltimore identifies John the Evangelist as patron of authors, editors and writers."),
    "C5": ("carpenters and tailors", "https://adw.org/event/feast-of-saint-matthias/", "Archdiocese of Washington identifies Matthias as patron of carpenters and tailors."),
    "C241": ("tanners", "https://www.newadvent.org/cathen/13796b.htm", "Catholic Encyclopedia identifies Simon the Apostle as patron of tanners."),
    "W372": ("leatherworkers and bookbinders", "https://www.stbartholomew.org/who-is-st-bartholomew", "St. Bartholomew Catholic Church identifies the apostle as patron of leatherworkers and bookbinders."),
    "W1462": ("hatmakers and pastry chefs", "https://www.ncregister.com/blog/st-philip-the-apostle-pray-for-us", "National Catholic Register identifies Philip the Apostle as patron of hatmakers and pastry chefs."),
    "C1024": ("souls in purgatory", "https://www.vaticanstate.va/en/component/content/article/september-10-saint-nicholas-of-tolentino.html?Itemid=216&catid=51", "Vatican City State identifies Nicholas of Tolentino as patron of souls in purgatory."),
    "C291": ("apologists and catechists", "https://stpatrickslilydale.org.au/news/saint-of-the-week-st-iraneus", "St. Patrick's parish identifies Irenaeus as patron of apologists and catechists."),
}


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        reader = csv.DictReader(handle)
        return list(reader), list(reader.fieldnames)


def write_csv(path, rows, fields):
    temporary = path.with_suffix(path.suffix + ".tmp")
    with temporary.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    temporary.replace(path)


def main():
    rows, fields = read_csv(DATA)
    assert len(rows) == 366
    assert len({r["normalized_name_key"] for r in rows}) == 366
    assert [r["primary_saint_id"] for r in rows if r["normalized_name_key"] == "john"] == ["C67"]
    assert all(r["normalized_name_key"] != "jesus" for r in rows)
    for field in ("patron_of", "patronage_source_url"):
        if field not in fields:
            fields.append(field)

    evidence = []
    with sqlite3.connect(f"file:{CATALOG.as_posix()}?mode=ro", uri=True) as conn:
        conn.row_factory = sqlite3.Row
        for row in rows:
            saint_id = row["primary_saint_id"]
            patron, url, basis, detail = "", "", "", ""
            if saint_id in EXTERNAL_PATRONAGES:
                patron, url, detail = EXTERNAL_PATRONAGES[saint_id]
                basis = "external source"
            elif saint_id in CATALOG_PATRONAGES:
                source = conn.execute(
                    "SELECT patron_raw, catholic_url FROM saints WHERE saint_id=?", (saint_id,)
                ).fetchone()
                assert source and source["patron_raw"] and source["patron_raw"] != "N/A" and source["catholic_url"], saint_id
                patron = CATALOG_PATRONAGES[saint_id]
                url = source["catholic_url"]
                basis = "saints_master.sqlite saints.patron_raw"
                detail = source["patron_raw"]
            row["patron_of"] = patron
            row["patronage_source_url"] = url
            if patron:
                assert url.startswith("https://")
                evidence.append({
                    "primary_saint_id": saint_id,
                    "canonical_name": row["canonical_name"],
                    "primary_saint_name": row["primary_saint_name"],
                    "patron_of": patron,
                    "source_url": url,
                    "source_basis": basis,
                    "source_detail": detail,
                })
    write_csv(DATA, rows, fields)
    write_csv(EVIDENCE, evidence, ["primary_saint_id", "canonical_name", "primary_saint_name", "patron_of", "source_url", "source_basis", "source_detail"])
    print(f"Updated {len(rows)} unique names, with {len(evidence)} sourced patronages.")


if __name__ == "__main__":
    main()
