"""Assign one distinct male saint-name family to each Gregorian calendar day.

The base pool is the audited male pre-1500 catalog with a single fixed
catalog feast date. Seven source-backed assignments are pinned for the requested
John selection and dates not represented by the filtered catalog date field.
The remaining dates are filled using a maximum-cardinality name/date matching
that favors the prior significant-name shortlist, source-catalog identity,
saint status, and historical calendar links.
"""

import csv
import datetime as dt
import re
import sqlite3
import unicodedata
from collections import defaultdict
from pathlib import Path


HERE = Path(__file__).resolve().parent
SAINTS = HERE.parent
MASTER = SAINTS / "saints_master.sqlite"
SUBSET = SAINTS / "male_saints_before_1500.sqlite"
RANKED_DRAFT = HERE / "significant_saints_366_name_ranked_draft.csv"
ALIASES = HERE / "name_alias_candidates.csv"
OUT = HERE / "significant_saints_366_calendar.csv"
REPORT = HERE / "significant_saints_366_calendar_report.md"

MONTH_DAY = re.compile(
    r"^(January|February|March|April|May|June|July|August|September|October|November|December)\s+(\d{1,2})$",
    re.I,
)
MONTHS = {name.casefold(): index for index, name in enumerate(
    ("January", "February", "March", "April", "May", "June", "July",
     "August", "September", "October", "November", "December"), 1)}

# Every override is explicit and has a date-specific source. John follows the
# user's preferred identity. The other records fill dates absent from the
# catalog's strict male pre-1500 fixed-feast field or whose preferred witness
# differs from the catalog's alternate date.
PINNED = {
    "john": {
        "date": (12, 27), "saint_id": "C67", "canonical_name": "John",
        "display_name": "St. John the Evangelist",
        "source_url": "https://www.usccb.org/resources/2026cal.pdf#page=15",
        "source_type": "Roman Catholic calendar; explicit user identity choice",
        "note": "John is fixed to John the Evangelist as requested.",
        "day_observance": "Saint John, Apostle and Evangelist",
    },
    "oswald": {
        "date": (2, 29), "saint_id": "C798", "canonical_name": "Oswald",
        "display_name": "St. Oswald of Worcester",
        "source_url": "https://www.chiesacattolica.it/santo-del-giorno/?data-liturgia=20240229",
        "source_type": "Italian Bishops' Conference listing from the Roman Martyrology",
        "note": "Leap-day assignment. In non-leap years this commemoration is observed on February 28 in some calendars.",
        "day_observance": "Leap-day commemoration (leap years)",
    },
    "leobinus": {
        "date": (3, 14), "saint_id": "C4240", "canonical_name": "Leobinus",
        "display_name": "St. Leobinus of Chartres",
        "source_url": "https://www.chiesacattolica.it/santo-del-giorno/?data-liturgia=20240314",
        "source_type": "Italian Bishops' Conference listing from the Roman Martyrology",
        "note": "The catalog also records September 15 in another calendar tradition. This assignment follows the cited Roman Martyrology day page.",
        "day_observance": "",
    },
    "dunstan": {
        "date": (5, 19), "saint_id": "C438", "canonical_name": "Dunstan",
        "display_name": "St. Dunstan, Archbishop of Canterbury",
        "source_url": "https://www.chiesacattolica.it/santo-del-giorno/?data-liturgia=20260519",
        "source_type": "Italian Bishops' Conference listing from the Roman Martyrology",
        "note": "The Roman Martyrology day page lists Dunstan, bishop, among the saints commemorated on May 19. Historical references place his death in 988. The source-catalog lifespan is missing, so this row is a documented calendar exception to the strict subset export.",
        "day_observance": "",
    },
    "maternus": {
        "date": (9, 14), "saint_id": "C4970", "canonical_name": "Maternus",
        "display_name": "St. Maternus of Cologne",
        "source_url": "https://www.chiesacattolica.it/santo-del-giorno/?data-liturgia=20250914",
        "source_type": "Italian Bishops' Conference listing from the Roman Martyrology",
        "note": "The Roman Martyrology day page lists Maternus among the saints commemorated on this date. His inclusion is distinct from the day's principal feast.",
        "day_observance": "Exaltation of the Holy Cross",
    },
    "peter_venerable": {
        "date": (12, 25), "saint_id": "C5316", "canonical_name": "Peter",
        "display_name": "Blessed Peter the Venerable",
        "source_url": "https://www.chiesacattolica.it/santo-del-giorno/?data-liturgia=20251225",
        "source_type": "Italian Bishops' Conference listing from the Roman Martyrology",
        "note": "The Roman Martyrology page lists Blessed Peter the Venerable among the saints commemorated on December 25. The source catalog gives his principal feast as May 11. Christmas remains the day's principal observance.",
        "day_observance": "Nativity of the Lord (Christmas)",
    },
    "thomas_aquinas": {
        "date": (3, 7), "saint_id": "C2530", "canonical_name": "Thomas",
        "display_name": "St. Thomas Aquinas",
        "source_url": "https://citeseerx.ist.psu.edu/document?doi=cf670fef4eda7374ca45d1e42633b30c5ef1cf57&repid=rep1&type=pdf#page=54",
        "source_type": "Fourteenth-century Dominican liturgical calendar",
        "note": "Uses Aquinas's medieval March 7 feast. The source catalog's January 28 date reflects the later translation-feast observance. St. Thomas the Apostle is excluded so the name Thomas appears once, assigned to Aquinas.",
        "day_observance": "Medieval feast of St. Thomas Aquinas",
    },
}


def name_key(text):
    text = unicodedata.normalize("NFKD", text or "")
    text = "".join(char for char in text if not unicodedata.combining(char))
    return re.sub(r"[^a-z0-9]+", "", text.casefold())


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def full_year_days():
    return [(month, day)
            for month in range(1, 13)
            for day in range(1, (dt.date(2024, month % 12 + 1, 1) - dt.timedelta(days=1)).day + 1)]


def date_label(month, day):
    return f"{dt.date(2024, month, day):%B} {day}"


def clean_source_value(value):
    value = (value or "").strip()
    return "" if value.casefold() in {"n/a", "na", "unknown", "none", "null"} else value


def patronage_for_row(source_row, prior=None):
    prior = prior or {}
    if clean_source_value(prior.get("patron_of")):
        return clean_source_value(prior.get("patron_of")), clean_source_value(prior.get("patronage_source_url"))
    value = clean_source_value(source_row.get("patron_raw"))
    value = re.sub(r"^of\s+", "", value, flags=re.I)
    return value, clean_source_value(source_row.get("catholic_url")) if value else ""


def load_calendar_links():
    with sqlite3.connect(MASTER) as conn:
        return dict(conn.execute(
            "SELECT saint_id, COUNT(*) FROM saint_feasts GROUP BY saint_id"
        ))


def candidates_by_day(old_rows, feast_counts):
    old_by_key = {row["normalized_name_key"]: row for row in old_rows}
    candidates = defaultdict(dict)
    with sqlite3.connect(SUBSET) as conn:
        conn.row_factory = sqlite3.Row
        for raw in conn.execute("""
            SELECT * FROM saints
            WHERE gender='male' AND status IN ('saint','blessed')
        """):
            row = dict(raw)
            match = MONTH_DAY.fullmatch((row.get("catholic_feast_raw") or "").strip())
            if not match:
                continue
            date = (MONTHS[match.group(1).casefold()], int(match.group(2)))
            key = name_key(row.get("given_name"))
            if not key or key == "jesus":
                continue
            prior = old_by_key.get(key)
            prior_rank = int(prior["selection_rank"]) if prior else 10_000
            score = 0
            if prior:
                score += 1_000 + max(0, 366 - prior_rank) * 2
                if prior.get("primary_saint_id") == row.get("saint_id"):
                    score += 250
            score += 90 if row.get("status") == "saint" else 40
            score += min(5, feast_counts.get(row["saint_id"], 0)) * 14
            score += 18 if row.get("birth_before_1500_evidence") else 0
            score += min(20, len(row.get("description") or "") // 180)
            current = candidates[date].get(key)
            if current is None or score > current["selection_score"]:
                patron_of, patronage_url = patronage_for_row(row, prior)
                candidates[date][key] = {
                    "canonical_name": row["given_name"],
                    "normalized_name_key": key,
                    "primary_saint_id": row["saint_id"],
                    "primary_saint_name": row["name"],
                    "record_status": row["status"],
                    "gender": row.get("gender") or "male",
                    "gender_evidence": row.get("gender_evidence") or "Included from audited male pre-1500 subset",
                    "pre_1500_evidence": row.get("birth_before_1500_evidence") or "Included from audited male pre-1500 subset",
                    "birth": clean_source_value(row.get("birth_raw")),
                    "death": clean_source_value(row.get("death_raw")),
                    "description": row.get("description") or "",
                    "catalog_feast_day": clean_source_value(row.get("catholic_feast_raw")),
                    "catalog_record_url": row.get("catholic_url") or "",
                    "feast_day_assignment": date_label(*date),
                    "feast_assignment_source_type": "Fixed date in male pre-1500 catalog",
                    "feast_assignment_source_url": row.get("catholic_url") or "",
                    "calendar_observance": "",
                    "assignment_notes": "Selected from an explicitly dated male pre-1500 saint record. Other same-day candidates remain in the source databases.",
                    "patron_of": patron_of,
                    "patronage_source_url": patronage_url,
                    "source_name_variants": prior.get("accepted_input_forms", "") if prior else "",
                    "selection_score": score,
                    "selection_method": "Maximum-cardinality date/name matching; provisional significance proxies",
                }
    return candidates, old_by_key


def insert_pinned(candidates, old_by_key):
    with sqlite3.connect(MASTER) as conn:
        conn.row_factory = sqlite3.Row
        for key, spec in PINNED.items():
            row = conn.execute("SELECT * FROM saints WHERE saint_id=?", (spec["saint_id"],)).fetchone()
            if row is None:
                raise ValueError(f"Pinned source record is missing: {spec['saint_id']}")
            row = dict(row)
            day = spec["date"]
            normalized = name_key(spec["canonical_name"])
            prior = old_by_key.get(normalized, {})
            patron_of, patronage_url = patronage_for_row(
                row, prior if prior.get("primary_saint_id") == spec["saint_id"] else None
            )
            candidates[day][normalized] = {
                "canonical_name": spec["canonical_name"],
                "normalized_name_key": normalized,
                "primary_saint_id": spec["saint_id"],
                "primary_saint_name": spec["display_name"],
                "record_status": row.get("status") or "saint",
                "gender": "male",
                "gender_evidence": "Identity verified from the cited church calendar or historical source; see assignment notes.",
                "pre_1500_evidence": {
                    "C67": "Biblical-era Apostle; absolute birth and death years are unknown.",
                    "C798": "Died in 992; birth year not established.",
                    "C4240": "Died in the sixth century; retained in the strict pre-1500 subset.",
                    "C438": "Died in 988.",
                    "C4970": "Died in 325.",
                    "C5316": "Born 1092 and died 1156; source record identifies him as a medieval blessed.",
                    "C2530": "Born 1226 and died 1274; catalog dates retained.",
                }[spec["saint_id"]],
                "birth": clean_source_value(row.get("birth_raw")),
                "death": clean_source_value(row.get("death_raw")),
                "description": row.get("description") or "",
                "catalog_feast_day": clean_source_value(row.get("catholic_feast_raw")),
                "catalog_record_url": row.get("catholic_url") or "",
                "feast_day_assignment": date_label(*day),
                "feast_assignment_source_type": spec["source_type"],
                "feast_assignment_source_url": spec["source_url"],
                "calendar_observance": spec["day_observance"],
                "assignment_notes": spec["note"],
                "patron_of": patron_of,
                "patronage_source_url": patronage_url,
                "source_name_variants": prior.get("accepted_input_forms", ""),
                "selection_score": 100_000,
                "selection_method": "Pinned source-verified date, medieval feast, or explicit user preference",
            }
    # A pinned name may occupy only its assigned day.
    reserved = {name_key(spec["canonical_name"]): spec["date"] for spec in PINNED.values()}
    for day, by_name in list(candidates.items()):
        for candidate_key in list(by_name):
            if candidate_key in reserved and day != reserved[candidate_key]:
                del by_name[candidate_key]


def maximum_matching(candidates):
    days = full_year_days()
    missing_slots = [day for day in days if not candidates.get(day)]
    if missing_slots:
        raise ValueError("No date candidates for " + ", ".join(date_label(*day) for day in missing_slots))
    ordered_days = sorted(days, key=lambda day: (len(candidates[day]), day))
    name_to_day = {}
    day_to_name = {}
    pinned_days = {spec["date"] for spec in PINNED.values()}

    def assign(day, seen_names):
        choices = sorted(candidates[day].items(),
                         key=lambda item: (-item[1]["selection_score"], item[0]))
        for key, _ in choices:
            if key in seen_names:
                continue
            seen_names.add(key)
            previous_day = name_to_day.get(key)
            if previous_day in pinned_days:
                continue
            if previous_day is None or assign(previous_day, seen_names):
                name_to_day[key] = day
                day_to_name[day] = key
                return True
        return False

    for day in ordered_days:
        pinned_key = next((name_key(spec["canonical_name"])
                           for spec in PINNED.values() if spec["date"] == day), None)
        if pinned_key:
            if pinned_key not in candidates[day]:
                raise ValueError(f"Pinned name {pinned_key} unavailable on {date_label(*day)}")
            name_to_day[pinned_key] = day
            day_to_name[day] = pinned_key
            continue
        if not assign(day, set()):
            raise ValueError(f"No unique saint name could be assigned to {date_label(*day)}")
    if len(day_to_name) != 366 or len(name_to_day) != 366:
        raise AssertionError(f"Expected a perfect 366-day/name matching, got {len(day_to_name)}")
    return [(day, candidates[day][day_to_name[day]]) for day in days]


def main():
    old_rows = read_csv(RANKED_DRAFT)
    feast_counts = load_calendar_links()
    candidates, old_by_key = candidates_by_day(old_rows, feast_counts)
    insert_pinned(candidates, old_by_key)
    selected = maximum_matching(candidates)

    fields = [
        "calendar_day_number", "calendar_day", "canonical_name", "normalized_name_key",
        "primary_saint_id", "primary_saint_name", "record_status", "gender",
        "gender_evidence", "pre_1500_evidence", "birth", "death", "description",
        "feast_day_assignment", "feast_assignment_source_type", "feast_assignment_source_url",
        "catalog_feast_day", "catalog_record_url", "calendar_observance", "patron_of", "patronage_source_url",
        "source_name_variants", "assignment_notes", "selection_method", "selection_score",
    ]
    output = []
    for ordinal, (day, row) in enumerate(selected, 1):
        output.append({"calendar_day_number": ordinal,
                       "calendar_day": date_label(*day), **row})
    assert len({row["normalized_name_key"] for row in output}) == 366
    assert len({(day[0], day[1]) for day, _ in selected}) == 366
    assert not any(row["normalized_name_key"] == "jesus" for row in output)
    assert next(row for row in output if row["normalized_name_key"] == "john")["primary_saint_id"] == "C67"
    with OUT.open("w", encoding="utf-8-sig", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(output)

    method = """# 366-day patron-saint assignment draft

This file assigns one male saint or blessed to each Gregorian month/day, including February 29. It is the game's date-to-patron roster, so the 366 rows are ordered by calendar day and have one distinct normalized name family and individual per day. Jesus is not a saint-name entry. Blessed Peter the Venerable is assigned to December 25 from the Roman Martyrology listing, with Christmas retained as the day's principal observance and his May 11 catalog feast preserved separately. Thomas appears once, as Thomas Aquinas, whose medieval feast is March 7; the Apostle Thomas is excluded.

## Selection method

1. Use the filtered male pre-1500 database as the normal candidate pool. A candidate must have a single fixed month/day date in the source catalog. Preserve that catalog date and its direct source URL.
2. Resolve the 366 day slots and canonical given-name families as a one-to-one maximum-cardinality matching. This prevents one popular name from occupying several days. Candidate preference is a provisional score combining inclusion and rank in the earlier significant-name shortlist, matching source identity, a saint rather than blessed status, linked medieval calendar entries, and explicit pre-1500 evidence.
3. Pin the user-requested John to John the Evangelist on December 27. Use explicit date-source exceptions where the strict subset lacks a usable entry or a more specific Catholic calendar source is chosen. Every exception has its rationale and source URL in the row. For medieval calendar fidelity, pin Thomas Aquinas to March 7 as attested in a fourteenth-century Dominican calendar, rather than his later January 28 translation feast.
4. Do not silently force a date where sources disagree. Preserve the catalog date beside the selected calendar assignment and describe the selected witness in the notes. December 25 and September 14 retain their principal observances separately from the featured saint.

## Scope and limitations

The roster is a game assignment using Western Catholic and medieval-date evidence. It does not claim that every listed saint had the same rank or universal celebration everywhere in medieval Europe. Date traditions vary by place and period. The pinned date decisions are documented separately. The assignment score is a sorting aid, not a measure of holiness. A later historical calendar should select a specific medieval region and century, check contemporary local kalendars, and preserve alternate observances. This is a one-per-day calendar roster, not a global top-366 ranking. Candidate rank, liturgical and historical links, available documentation, and date coverage are combined, and names are matched one-to-one so no person or name family appears twice.

For February 29, the game has a distinct leap-day slot. St. Oswald is assigned there based on the leap-day Martyrology commemoration; his ordinary-year date may appear as February 28 in calendars. The Roman Catholic calendar on December 25 centers on the Nativity, and the September 14 principal observance is the Exaltation of the Holy Cross. The selected saint for each of those dates is secondary to the day's principal observance. John, Oswald, Leobinus, Dunstan, Maternus, Peter the Venerable, and Aquinas require explicit curation because the source catalog lacks strict-subset date or identity metadata, records an alternate date, or treats them as blessed. Their source evidence and the catalog values are retained in separate columns.
"""
    REPORT.write_text(method, encoding="utf-8")
    print(f"Built {len(output)} unique names on {len(selected)} calendar days: {OUT}")
    print("Exceptions: " + ", ".join(
        f"{date_label(*spec['date'])}={spec['canonical_name']}"
        for spec in PINNED.values()))


if __name__ == "__main__":
    main()
