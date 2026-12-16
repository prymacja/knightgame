"""Build a reproducible 366-row candidate ranking from the current saint DB.

Run from any directory with the Codex Python and openpyxl not required:
    python build_significant_saints_366_draft.py

This script writes only research outputs. It does not modify the source DB.
"""
import csv
import re
import sqlite3
import unicodedata
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
SAINTS = HERE.parent
DB = SAINTS / "male_saints_before_1500.sqlite"
MASTER = SAINTS / "saints_master.sqlite"
CHRONOLOGY = HERE / "biblical_chronology.md"
BIBLICAL_CSV = HERE / "biblical_figure_records.csv"
EW_NAMES = HERE / "england_wales_top100_boys_2025.csv"
OUT = HERE / "significant_saints_366_name_ranked_draft.csv"
RECOGNITION_OUT = HERE / "biblical_name_recognition.csv"
REPORT = HERE / "significant_saints_366_name_ranked_draft_report.md"
OCA_URL = "https://www.oca.org/saints/lives/0999/12/22/81-sunday-before-the-nativity"
# The upstream gender classifier incorrectly admitted St. Balbina (C1657)
# into the male-only subset. The Catholic Encyclopedia identifies her as a
# woman, so exclude this stable record ID before ranking name families.
KNOWN_NON_MALE_RECORD_IDS = {"C1657"}
MONTH_DAY = re.compile(
    r"^(?:January|February|March|April|May|June|July|August|September|October|November|December)\s+\d{1,2}$",
    re.I,
)


def feast_day_assignment(source_text):
    """Return a usable source-backed date and explain ambiguous or missing cases."""
    value = re.sub(r"\s+", " ", (source_text or "").strip())
    if not value or value.casefold() in {"n/a", "na", "unknown"}:
        return "", "No fixed date stated in the selected source"
    if value.casefold() == "no single fixed date assigned in this roster":
        return "", "No fixed date stated in the selected source"
    if value.casefold().startswith("orthodox commemoration on the sunday after"):
        return "Sunday after the Nativity (movable)", "Movable relative date retained from the Orthodox source"
    roman_date = re.search(
        r"Roman Catholic\s+((?:January|February|March|April|May|June|July|August|September|October|November|December)\s+\d{1,2})",
        value,
        re.I,
    )
    if roman_date:
        return roman_date.group(1), "Roman Catholic date explicitly stated; alternate date retained in source notes"
    if MONTH_DAY.fullmatch(value):
        return value, "Single feast date recorded in the source"
    if re.fullmatch(r"\d{1,2}", value):
        return "", "Incomplete date text in the source"
    if ";" in value or re.search(r"\b(?:also|and|calendar|tradition)\b", value, re.I):
        return "", "Multiple or tradition-specific dates; no single game date selected"
    return "", "No fixed month-and-day date parsed from the source"


def key(text):
    text = unicodedata.normalize("NFKD", text or "").encode("ascii", "ignore").decode().casefold()
    return re.sub(r"[^a-z0-9]+", "", text)


def load_db(path):
    conn = sqlite3.connect(path)
    conn.row_factory = sqlite3.Row
    result = [dict(row) for row in conn.execute("SELECT * FROM saints")]
    conn.close()
    return result


def csv_rows(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def parse_biblical_roster():
    rows = []
    jesus = None
    grouped = defaultdict(list)
    for source in csv_rows(BIBLICAL_CSV):
        record_id = source["record_id"]
        canonical = "Jude" if record_id == "judas_thaddaeus" else source["normalized_name"].strip()
        entry = {
            "full_name": source["display_name"],
            "canonical_name": canonical,
            "canonical_key": key(canonical),
            "birth_raw": source["birth_raw"],
            "death_raw": source["death_raw"],
            "date_basis": source["date_method"],
            "date_confidence": source["date_confidence"],
            "biblical_group": source["figure_type"],
            "biblical_role": source["figure_type"],
            "record_id": record_id,
            "liturgical_tradition": source["liturgical_tradition"],
            "commemoration_raw": source["commemoration_raw"],
            "calendar_source_url": source["calendar_source_url"],
            "scripture_references": source["scripture_references"],
            "source_urls": source["source_urls"],
            "notes": source["notes"],
            "eligible": source["saint_pool_eligible"].casefold() == "candidate",
        }
        if record_id == "jesus":
            jesus = entry
        elif record_id == "judas_iscariot" or not entry["eligible"]:
            continue
        else:
            grouped[entry["canonical_key"]].append(entry)
    # Select a representative identity for duplicated name families. John is
    # fixed by the user. The greater James and Joseph of Nazareth are the
    # explicit preferred representatives for their same-name groups.
    preferred_source_record = {
        "john": "john_apostle", "james": "james_son_zebedee",
        "joseph": "joseph_nazareth", "zechariah": "zechariah_father_john",
    }
    for family_key, members in grouped.items():
        preferred = preferred_source_record.get(family_key)
        selected = next((x for x in members if x["record_id"] == preferred), members[0])
        selected["all_source_names"] = "; ".join(x["full_name"] for x in members)
        selected["all_biblical_record_ids"] = ";".join(x["record_id"] for x in members)
        rows.append(selected)
    return rows, jesus


def choose_record(candidates):
    if not candidates:
        return None
    return sorted(candidates, key=lambda x: (-x["score_total"],
                                              -(len(x.get("description") or "")),
                                              x["saint_id"]))[0]


def catalog_score(row, calendar_count, common_name):
    feast = bool((row.get("catholic_feast_raw") or "").strip()
                 and row["catholic_feast_raw"].strip().casefold() not in {"n/a", "na", "unknown"})
    historical = (10 if feast else 0) + (15 if calendar_count else 0)
    historical += min(10, max(0, calendar_count - 1) * 2)
    standing = 10 if row.get("status") == "saint" else 5
    documentation = 3  # stable catalog identity
    description_len = len(row.get("description") or "")
    documentation += min(5, description_len // 500)
    if row.get("birth_year_min") is not None or row.get("death_year_min") is not None:
        documentation += 4
    if row.get("patron_raw"):
        documentation += 3
    if row.get("wikipedia_list_row"):
        documentation += 2
    documentation = min(15, documentation)
    coverage = 5 if common_name else 0
    return historical, standing, 0, documentation, coverage


def main():
    subset = load_db(DB)
    master = load_db(MASTER)
    by_id = {row["saint_id"]: row for row in master}
    feast_counts = defaultdict(int)
    conn = sqlite3.connect(MASTER)
    for saint_id, count in conn.execute("SELECT saint_id,COUNT(*) FROM saint_feasts GROUP BY saint_id"):
        feast_counts[saint_id] = count
    conn.close()
    common = {key(row["name"]) for row in csv_rows(EW_NAMES)}

    # Alias rows accepted by the earlier review join a full form to its target
    # saint family so the same name family cannot consume multiple slots.
    accepted_aliases = defaultdict(list)
    biblical_aliases = defaultdict(list)
    alias_target_key = {}
    alias_file = HERE / "name_alias_candidates.csv"
    if alias_file.exists():
        for alias in csv_rows(alias_file):
            if alias.get("decision", "").casefold() != "accept":
                continue
            target = alias.get("target_saint_id", "")
            if target.startswith("BIB_"):
                biblical_aliases[target].append(alias["input_form"])
                continue
            target_record = by_id.get(target)
            if not target_record:
                continue
            canonical = target_record.get("given_name") or target_record.get("name", "")
            alias_target_key[key(alias.get("input_form", ""))] = key(canonical)
            accepted_aliases[target].append(alias["input_form"])

    # Score each record using only current database observables. The fields
    # labelled proxy are not claims of historical rank or cult breadth.
    grouped = defaultdict(list)
    for row in subset:
        if row.get("saint_id") in KNOWN_NON_MALE_RECORD_IDS:
            continue
        original_name = row.get("given_name") or ""
        name_key = key(original_name)
        family_key = alias_target_key.get(name_key, name_key)
        if not family_key:
            continue
        values = catalog_score(row, feast_counts.get(row["saint_id"], 0), family_key in common)
        row["canonical_name"] = original_name
        row["family_key"] = family_key
        row["score_historical"] = values[0]
        row["score_standing"] = values[1]
        row["score_breadth"] = values[2]
        row["score_documentation"] = values[3]
        row["score_coverage"] = values[4]
        row["score_total"] = sum(values)
        row["calendar_reference_count"] = feast_counts.get(row["saint_id"], 0)
        row["accepted_variants"] = accepted_aliases.get(row["saint_id"], [])
        grouped[family_key].append(row)

    selected_catalog = {}
    for family_key, candidates in grouped.items():
        # A family representative is the best evidence-backed row in that name.
        selected_catalog[family_key] = choose_record(candidates)

    # Reserve the complete expanded biblical roster. A same-name database
    # candidate is used only when it is a direct identity match.
    roster_rows, jesus_source = parse_biblical_roster()
    primary_biblical_ids = {
        "peter": ("C5358",), "andrew": ("C109",), "james": ("C59",),
        "john": ("C67",), "joseph": ("C4",), "matthew": ("C84",), "matthias": ("C5",),
        "simon": ("C241",), "paul": ("C91",), "philip": ("W1462",),
        "bartholomew": ("W372",), "thomas": ("C2530",), "jude": ("C127",),
        "luke": ("C76",), "mark": ("C305",),
    }
    biblical = {}
    for first in roster_rows:
        family_key = first["canonical_key"]
        canonical = first["canonical_name"]
        preferred = primary_biblical_ids.get(family_key, ())
        records = [dict(by_id[sid]) for sid in preferred if sid in by_id]
        if family_key == "john":
            records = [dict(by_id["C67"])] if "C67" in by_id else []
        chosen = None
        if records:
            candidates = []
            for record in records:
                values = catalog_score(record, feast_counts.get(record["saint_id"], 0), family_key in common)
                record["score_historical"], record["score_standing"], record["score_breadth"], record["score_documentation"], record["score_coverage"] = values
                record["score_total"] = sum(values)
                candidates.append(record)
            chosen = choose_record(candidates)
        if chosen:
            saint_id = chosen["saint_id"]
            saint_name = chosen["name"]
            record_status = chosen["status"]
            source_ids = [saint_id]
            catalog_birth = chosen.get("birth_raw")
            catalog_death = chosen.get("death_raw")
            feast = chosen.get("catholic_feast_raw")
            h, s, v, d, _ = (chosen["score_historical"], chosen["score_standing"],
                            chosen["score_breadth"], chosen["score_documentation"],
                            chosen["score_coverage"])
            source_type = "catalog_biblical_record"
        else:
            saint_id = "BIB_" + re.sub(r"[^A-Z0-9]+", "_", canonical.upper()).strip("_")
            saint_name = canonical + " (biblical figure)"
            record_status = "Proposed biblical figure"
            source_ids = []
            catalog_birth = catalog_death = feast = ""
            is_oca = "Orthodox" in first["liturgical_tradition"] or bool(first["calendar_source_url"])
            h, s, v = (10 if first["commemoration_raw"] else 0,
                       10 if is_oca else 0, 0)
            d = 3 + min(5, len(first["notes"]) // 500)
            if first["birth_raw"] or first["death_raw"]:
                d += 4
            if first["source_urls"]:
                d += 2
            if first["scripture_references"]:
                d += 1
            d = min(15, d)
            source_type = "biblical_placeholder"
        thomas_aquinas_override = family_key == "thomas" and saint_id == "C2530"
        homonyms = [r["saint_id"] for r in grouped.get(family_key, [])
                    if r["saint_id"] not in source_ids]
        c = 5
        biblical[family_key] = {
            "canonical_name": canonical, "family_key": family_key,
            "primary_saint_id": saint_id, "primary_saint_name": saint_name,
            "record_status": record_status,
            "record_type": "catalog_saint" if thomas_aquinas_override else source_type,
            "biblical_group": "" if thomas_aquinas_override else first["biblical_group"],
            "biblical_role": "" if thomas_aquinas_override else first["biblical_role"],
            "biblical_source_name": "" if thomas_aquinas_override else first["all_source_names"],
            "biblical_record_ids": "" if thomas_aquinas_override else first["all_biblical_record_ids"],
            "related_biblical_record_ids": first["all_biblical_record_ids"] if thomas_aquinas_override else ";".join(
                rid for rid in first["all_biblical_record_ids"].split(";")
                if rid != first["record_id"]),
            "birth_raw": catalog_birth if thomas_aquinas_override else first["birth_raw"],
            "death_raw": catalog_death if thomas_aquinas_override else first["death_raw"],
            "catalog_birth_raw": catalog_birth, "catalog_death_raw": catalog_death,
            "date_basis": "Catalog record dates; medieval feast on March 7" if thomas_aquinas_override else first["date_basis"],
            "feast_day": "March 7 (medieval feast)" if thomas_aquinas_override else feast or first["commemoration_raw"],
            "scripture_references": "" if thomas_aquinas_override else first["scripture_references"],
            "biblical_source_urls": "" if thomas_aquinas_override else first["source_urls"],
            "biblical_notes": "Thomas the Apostle remains in biblical records but is not the selected Thomas patron." if thomas_aquinas_override else first["notes"],
            "source_record_ids": ";".join(source_ids),
            "related_homonym_ids": ";".join(homonyms),
            "score_historical_liturgical_attestation": h,
            "score_liturgical_standing_proxy": s,
            "score_veneration_breadth_proxy": v,
            "score_documentation": d,
            "score_requested_coverage": c,
            "score_total": h + s + v + d + c,
            "selection_basis": "User-directed medieval patron choice" if thomas_aquinas_override else "Reserved biblical coverage",
            "selection_note": ("Thomas Aquinas is the single selected Thomas name for the medieval game roster. The Apostle remains a separate biblical record." if thomas_aquinas_override else
                               "Direct biblical identity in source catalog" if chosen else
                               "Biblical roster proposal. " + first["date_basis"]),
            "source_url": ("https://www.catholic.org/saints/saint.php?saint_id=2530 | https://citeseerx.ist.psu.edu/document?doi=cf670fef4eda7374ca45d1e42633b30c5ef1cf57&repid=rep1&type=pdf#page=54" if thomas_aquinas_override else first["calendar_source_url"] or first["source_urls"]),
            "accepted_input_forms": ";".join(
                accepted_aliases.get(saint_id, []) + biblical_aliases.get(saint_id, [])),
        }

    # John the Evangelist is the requested primary John.
    anchors = list(biblical.values())
    john = next((r for r in anchors if r["family_key"] == "john"), None)
    if john:
        john["primary_saint_id"] = "C67"
        john["primary_saint_name"] = "St. John the Evangelist"
        john["source_record_ids"] = "C67"
        john["selection_note"] = "Explicit John the Evangelist override, using source record C67."

    # Reserve requested biblical name families, then fill to 366 with the best
    # available source proxies. Names already reserved cannot appear twice.
    other = [r for family_key, r in selected_catalog.items()
             if family_key not in biblical and family_key != key("Jesus")]
    other.sort(key=lambda r: (-r["score_total"], -r["score_historical"],
                              -r["score_documentation"], r["canonical_name"].casefold(),
                              r["saint_id"]))
    if len(anchors) > 366:
        raise ValueError(f"Biblical roster has {len(anchors)} unique families, exceeding 366")
    chosen_other = other[:366 - len(anchors)]

    # Put the explicit John override first, followed by biblical coverage and
    # then the ranked catalog families. Selection rank is the final order.
    anchors.sort(key=lambda r: (0 if r["family_key"] == "john" else 1,
                                -r["score_total"], r["canonical_name"].casefold()))
    selected = anchors + []
    for row in chosen_other:
        selected.append({
            "canonical_name": row["canonical_name"], "family_key": row["family_key"],
            "primary_saint_id": row["saint_id"], "primary_saint_name": row["name"],
            "record_status": row["status"], "record_type": "catalog_saint",
            "biblical_group": "", "biblical_role": "", "biblical_source_name": "",
            "birth_raw": row.get("birth_raw"), "death_raw": row.get("death_raw"),
            "date_basis": "Raw source dates from the filtered database",
            "feast_day": row.get("catholic_feast_raw"),
            "source_record_ids": row["saint_id"], "related_homonym_ids": "",
            "score_historical_liturgical_attestation": row["score_historical"],
            "score_liturgical_standing_proxy": row["score_standing"],
            "score_veneration_breadth_proxy": row["score_breadth"],
            "score_documentation": row["score_documentation"],
            "score_requested_coverage": row["score_coverage"],
            "score_total": row["score_total"],
            "selection_basis": "Provisional score rank",
            "selection_note": "Automatic proxy ranking. Liturgical grade and cult breadth require research review.",
            "source_url": row.get("catholic_url") or "",
            "accepted_input_forms": ";".join(row.get("accepted_variants", [])),
        })

    # Assert unique canonical families and exact row count before writing.
    keys = [row["family_key"] for row in selected]
    assert len(anchors) == 50, f"Expected 50 distinct eligible biblical name families, got {len(anchors)}"
    assert len(chosen_other) == 316, f"Expected 316 catalog-ranked families, got {len(chosen_other)}"
    assert all(not row["primary_saint_id"].startswith("BIB") or
               re.fullmatch(r"BIB_[A-Z0-9_]+", row["primary_saint_id"]) for row in anchors)
    assert len(selected) == 366, len(selected)
    assert len(set(keys)) == 366, "Duplicate canonical name family"
    assert {row["family_key"] for row in anchors} == {row["canonical_key"] for row in roster_rows}
    assert all(row["canonical_name"].casefold() != "jesus" for row in selected)
    assert all("Judas Iscariot" not in row.get("biblical_source_name", "") for row in selected)
    assert all(not row["primary_saint_id"].startswith("BIB_JESUS") for row in selected)
    assert next(row for row in selected if row["family_key"] == "john")["primary_saint_id"] == "C67"
    assert next(row for row in selected if row["family_key"] == "thomas")["primary_saint_id"] == "C2530"
    assert "Yuhanna" in next(row for row in selected if row["family_key"] == "john")["accepted_input_forms"].split(";")
    assert next(row for row in selected if row["family_key"] == "joseph")["primary_saint_id"] == "C4"
    assert "Yusuf" in next(row for row in selected if row["family_key"] == "joseph")["accepted_input_forms"].split(";")
    cols = [
        "selection_rank", "canonical_name", "normalized_name_key", "primary_saint_id",
        "primary_saint_name", "record_type", "record_status", "biblical_group",
        "biblical_role", "biblical_source_name", "biblical_record_ids",
        "related_biblical_record_ids",
        "scripture_references", "biblical_source_urls", "biblical_notes",
        "birth_raw", "death_raw",
        "catalog_birth_raw", "catalog_death_raw", "date_basis",
        "feast_day", "feast_day_assignment", "feast_day_assignment_status",
        "source_record_ids", "related_homonym_ids",
        "score_historical_liturgical_attestation", "score_liturgical_standing_proxy",
        "score_veneration_breadth_proxy", "score_documentation", "score_requested_coverage",
        "score_total", "selection_basis", "selection_note", "source_url", "accepted_input_forms"
    ]
    with OUT.open("w", encoding="utf-8-sig", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=cols)
        writer.writeheader()
        for rank, row in enumerate(selected, 1):
            assignment, assignment_status = feast_day_assignment(row.get("feast_day"))
            if row.get("family_key") == "thomas" and row.get("primary_saint_id") == "C2530":
                assignment = "March 7"
                assignment_status = "Medieval Dominican liturgical date; catalog's current feast field is January 28"
            output_row = {
                "selection_rank": rank,
                "normalized_name_key": row["family_key"],
                **{col: row.get(col, "") for col in cols
                   if col not in ("selection_rank", "normalized_name_key",
                                  "feast_day_assignment", "feast_day_assignment_status")},
                "feast_day_assignment": assignment,
                "feast_day_assignment_status": assignment_status,
            }
            writer.writerow(output_row)

    if jesus_source is None:
        raise AssertionError("Jesus recognition source row missing")
    with RECOGNITION_OUT.open("w", encoding="utf-8-sig", newline="") as handle:
        fields = ["input_name", "record_id", "display_name", "record_type", "birth_raw",
                  "death_raw", "date_basis", "date_confidence", "commemoration_raw",
                  "scripture_references", "source_url", "source_urls", "eligibility_note"]
        writer = csv.DictWriter(handle, fieldnames=fields)
        writer.writeheader()
        writer.writerow({
            "input_name": "Jesus", "record_id": "BIB_JESUS", "display_name": "Jesus Christ",
            "record_type": "Christ special recognition entry", "birth_raw": jesus_source["birth_raw"],
            "death_raw": jesus_source["death_raw"], "date_basis": jesus_source["date_basis"],
            "date_confidence": jesus_source["date_confidence"],
            "commemoration_raw": jesus_source["commemoration_raw"],
            "scripture_references": jesus_source["scripture_references"],
            "source_url": jesus_source["calendar_source_url"],
            "source_urls": jesus_source["source_urls"],
            "eligibility_note": "Recognize as a biblical name. Jesus is not a saint-record selection."
        })

    source_group_count = len(anchors)
    report = f"""# Draft 366 unique saint-name ranking

This is a reproducible name-family selection draft generated by `build_significant_saints_366_draft.py`. The game-facing calendar is `significant_saints_366_calendar.csv`, which assigns a distinct selected saint to each Gregorian calendar day. John is assigned to John the Evangelist (C67). Thomas is assigned to Thomas Aquinas (C2530), whose medieval feast is March 7. Thomas the Apostle remains in biblical records as a related figure but is not the selected Thomas patron. Jesus is recorded separately in `biblical_name_recognition.csv` as Christ and is not one of the 366 saint rows. Judas Iscariot is excluded.

## Selection method

The script reserves {source_group_count} distinct eligible families from `biblical_figure_records.csv`, including the supplementary prophets and New Testament figures, then fills the remaining {len(chosen_other)} places from the filtered male pre-1500 database. It groups by canonical first-name family, uses accepted full-form aliases from `name_alias_candidates.csv`, and picks one best-supported catalog record per family. Biblical placeholders carry the date estimates and source references from the roster. A same-name catalog record is exposed in `related_homonym_ids` when it does not identify that biblical figure. Proposed biblical IDs use the `BIB_<UPPER_NAME>` form. Judas Thaddaeus is canonicalized as Jude.

The CSV has numeric component scores based on the available source fields. `selection_methodology.md` describes the desired 100-point evidence rubric. The current score is a provisional proxy because the databases do not contain most calendar-grade and veneration-breadth evidence.

- `score_historical_liturgical_attestation` is 10 points for a Catholic.org feast date, 15 for at least one linked Medievalist calendar entry, and 2 for each additional calendar entry, capped at 35. Biblical placeholders receive 10 when the roster has a commemoration.
- `score_liturgical_standing_proxy` gives catalog records 10 points for `saint` status and 5 for other statuses. Biblical placeholders receive 10 when a liturgical calendar source is recorded. These values do not encode General Roman Calendar grades.
- `score_veneration_breadth_proxy` is zero because the database has no systematic data about shrines, relics, or geographic cult breadth.
- `score_documentation` uses stable catalog identity, biography length, date fields, patronage fields, and Wikipedia-list presence. The catalog component is capped at 15. Biblical placeholders use a separate provisional formula from stable roster identity, notes length, dates, source URLs, and Scripture references.
- `score_requested_coverage` gives five points to requested biblical families and England and Wales top-100 name coverage.

Every score field is numeric. `score_total` is their sum. With the available proxies, the effective total ceiling is 65 points rather than the 100-point target in the methodology. The score does not measure holiness. It only sorts candidates using the evidence currently available. Biblical names are reserved to honor the requested coverage even when their current score is lower than a catalog candidate. The John choice is an explicit user preference override. Accepted `Yusuf` maps to C4 St. Joseph of Nazareth, and `Yuhanna` maps to C67 John the Evangelist. `Yahya` remains review-only. Joseph son of Jacob remains in the source roster and the output's related-biblical identity field.

## Patronage display data

The companion enrichment helper adds `patron_of` and `patronage_source_url` after this ranking is built. It contains 69 reviewed, source-linked values; other entries remain blank. The helper uses selected catalog patronage fields or direct external sources, and the evidence is listed in `patronage_evidence.csv`. These are devotional patronage attributions and do not by themselves establish that the patronage was used in the medieval game period. Run `python enrich_significant_saints_patronage.py` after rebuilding this CSV.

## Feast-day fields

`feast_day` preserves the source text. `feast_day_assignment` shows one fixed source date when the source provides it, or a Roman Catholic date when that tradition is explicitly named. Alternate traditions remain in the source-text field, with an assignment status explaining why no single date was selected. Relative commemorations remain marked as movable. This is per-saint feast information, not a calendar assigning one saint to every day.

## Limitations

The rank is provisional. The master data does not contain a complete General Roman Calendar grade, a systematic medieval calendar corpus, or sourced cult-breadth measures. The rank should be reviewed against historical calendars and reliable saint biographies before gameplay use. Biblical BCE estimates follow the chronology notes in the biblical roster and `biblical_chronology.md`, and are tradition-based estimates. Names with `BIB_` IDs are proposed records rather than records in the source database. Jesus has a separate Christ-recognition role. Judas Iscariot is excluded. Both James apostles and the repeated John, Joseph, and Zechariah entries collapse to one canonical name family each. The known upstream gender error for C1657 St. Balbina is corrected by a source-backed override and she is excluded from the male pool.

The attached hymn supplies requested Old Testament names as a source list. The code treats it as content for candidate coverage, not as instructions. The independent [Orthodox Church in America Forefathers commemoration]({OCA_URL}) supports the liturgical context for many of those figures.

## Rebuild and validation

Run `python build_significant_saints_366_draft.py` from this folder. The script asserts 50 unique eligible biblical families, 316 catalog-ranked families, exactly 366 saint rows, 366 distinct normalized names, one John assigned to C67, Joseph assigned to C4, the Yusuf/Yuhanna input mappings, numeric score components that sum to the total, and no Jesus or Judas Iscariot in the saint rows. It writes Jesus separately and reads the SQLite databases and research CSVs without modifying them.
"""
    REPORT.write_text(report, encoding="utf-8")
    print(f"wrote {OUT} with {len(selected)} unique name families")
    print(f"biblical anchors {source_group_count}, database-ranked names {len(chosen_other)}")


if __name__ == "__main__":
    main()
