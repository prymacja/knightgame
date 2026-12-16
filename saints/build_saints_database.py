"""Build the reproducible saint catalog and its cautious medieval male subset.

Run with the Codex bundled Python, or any Python with openpyxl installed:
    python build_saints_database.py

The source spreadsheets and images are read only. The output SQLite files are
replaced atomically on each successful run.
"""

from __future__ import annotations

import csv
import hashlib
import json
import re
import sqlite3
import unicodedata
from collections import Counter, defaultdict
from datetime import datetime
from pathlib import Path

import openpyxl


ROOT = Path(__file__).resolve().parent
MASTER = ROOT / "saints_master.sqlite"
SUBSET = ROOT / "male_saints_before_1500.sqlite"
MONTHS = {m.lower(): i for i, m in enumerate(
    ("January", "February", "March", "April", "May", "June", "July",
     "August", "September", "October", "November", "December"), 1)}
MISSING = {"", "n/a", "na", "unknown", "none", "?"}


def clean(value):
    if value is None:
        return None
    if isinstance(value, datetime):
        return value.date().isoformat()
    value = str(value).strip()
    return value or None


def present(value):
    return bool(value and str(value).strip().casefold() not in MISSING)


def name_key(name):
    value = unicodedata.normalize("NFKD", name or "")
    value = value.encode("ascii", "ignore").decode().casefold()
    value = re.sub(r"^(?:pope\s+)?(?:saint|st\.?|blessed|bl\.?)\s+", "", value)
    return re.sub(r"[^a-z0-9]+", " ", value).strip()


def given_name(name):
    value = name_key(name)
    first = value.split(" ", 1)[0] if value else ""
    return first.capitalize() or None


def date_bounds(raw):
    """Return conservative inclusive year bounds and parsing class.

    The bounds are used only for the <1500 filter; raw dates are retained.
    Approximate years receive a ten-year margin. Unclear expressions remain
    unparsed rather than being silently converted to an exact year.
    """
    if not present(raw):
        return (None, None, "missing")
    s = str(raw).strip().casefold()
    s = re.sub(r"\[\d+\]", "", s)
    s = s.replace("–", "-").replace("—", "-").replace("�", "-")
    bc = bool(re.search(r"\b(?:bc|bce)\b", s))
    ords = {"first": 1, "second": 2, "third": 3, "fourth": 4,
            "fifth": 5, "sixth": 6, "seventh": 7, "eighth": 8,
            "ninth": 9, "tenth": 10}
    for word, number in ords.items():
        s = re.sub(rf"\b{word}\b", str(number), s)
    century = re.search(r"\b(\d{1,2})(?:st|nd|rd|th)?\s+century\b", s)
    if century:
        n = int(century.group(1))
        if bc:
            return (-100 * n, -(100 * (n - 1) + 1), "century_bc")
        return (100 * (n - 1) + 1, 100 * n, "century")
    decade = re.fullmatch(r"(?:c\.?\s*|~\s*)?(\d{1,3}0)s", s)
    if decade:
        n = int(decade.group(1))
        return (n, n + 9, "decade")
    broad = re.search(r"\b(\d{1,4})s\b", s)
    if broad:
        n = int(broad.group(1))
        return (n, n + (99 if n % 100 == 0 else 9), "period")
    years = [int(x) for x in re.findall(r"(?<!\d)(\d{1,4})(?!\d)", s)]
    if not years:
        return (None, None, "unparsed")
    # A full written date has day and year; ignore the day.
    if any(month in s for month in MONTHS):
        years = [n for n in years if n > 31] or years
    if bc:
        years = [-n for n in years]
    if "after " in s:
        return (min(years), None, "after")
    if "before " in s:
        return (None, max(years) - 1, "before")
    if len(years) == 1:
        n = years[0]
        approximate = bool(re.search(r"(?:\bc\.|circa|around|about|~|\?)", s))
        if approximate:
            return (n - 10, n + 10, "approx_year")
        return (n, n, "year")
    # "1150 or 1172", "1045-1074", and similar expressions.
    if len(years) <= 4 and any(token in s for token in (" or ", "-", "/")):
        return (min(years), max(years), "range")
    return (None, None, "unparsed")


def feast_date(raw):
    if not present(raw):
        return (None, None)
    m = re.fullmatch(r"\s*([A-Za-z]+)\s+(\d{1,2})\s*", str(raw))
    if not m or m.group(1).lower() not in MONTHS:
        return (None, None)
    month, day = MONTHS[m.group(1).lower()], int(m.group(2))
    try:
        datetime(2024, month, day)
        return (month, day)
    except ValueError:
        return (None, None)


def xlsx_rows(path):
    wb = openpyxl.load_workbook(path, read_only=True, data_only=True)
    ws = wb.active
    iterator = ws.iter_rows(values_only=True)
    headers = [str(x) for x in next(iterator)]
    for row_number, values in enumerate(iterator, 2):
        yield row_number, {key: clean(value) for key, value in zip(headers, values)}
    wb.close()


def csv_rows(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        for row_number, row in enumerate(csv.DictReader(handle), 2):
            yield row_number, {key: clean(value) for key, value in row.items()}


def compatible(cath, wiki):
    """Reject an exact-name join when two bounded dates cannot refer to one life."""
    for a, b in ((cath.get("Birth"), wiki.get("Date of birth")),
                 (cath.get("Death"), wiki.get("Date of death"))):
        amin, amax, _ = date_bounds(a)
        bmin, bmax, _ = date_bounds(b)
        if None not in (amin, amax, bmin, bmax):
            if amax + 10 < bmin or bmax + 10 < amin:
                return False
    return True


def status(name, from_wiki=False):
    if from_wiki:
        return "saint_list"
    s = name.casefold().strip()
    if re.match(r"^(?:sts\.|bls\.)", s) or re.search(
            r"\b(?:martyrs|companions|popular saints|all saints|apostles)\b|\s&\s|\sand\s", s):
        return "group_or_page"
    if re.match(r"^(?:pope\s+)?(?:st\.?|saint)\s", s):
        return "saint"
    if re.match(r"^(?:bl\.?|blessed)\s", s):
        return "blessed"
    return "unmarked_page"


MALE_ROLE = re.compile(r"\b(?:bishop|archbishop|pope|priest|monk|abbot|friar|cardinal|king|brother|hermit)\b", re.I)
FEMALE_ROLE = re.compile(r"\b(?:nun|abbess|sister|mother|queen|widow|virgin)\b", re.I)
MALE_PRONOUN = re.compile(r"\b(?:he|his|him)\b", re.I)
FEMALE_PRONOUN = re.compile(r"\b(?:she|her|hers)\b", re.I)

# The source description for Balbina was misclassified by a calendar-role row
# that mentions Pope St. Alexander. The Catholic Encyclopedia describes her as
# the daughter of Quirinus, so preserve the catalog record but correct gender.
MANUAL_GENDER_OVERRIDES = {
    "C1657": ("female", "reviewed_New_Advent_Catholic_Encyclopedia"),
}


def direct_gender(record):
    description = record.get("description") or ""
    opening = description[:260]
    body = description[:3000]
    male = len(MALE_PRONOUN.findall(body))
    female = len(FEMALE_PRONOUN.findall(body))
    female_role = bool(FEMALE_ROLE.search(opening))
    male_role = bool(MALE_ROLE.search(opening))
    if female >= 3 and female >= 3 * max(male, 1):
        return ("female", "biography_pronouns")
    if male >= 3 and male >= 3 * max(female, 1) and not female_role:
        return ("male", "biography_pronouns")
    if female_role and not male_role and male == 0:
        return ("female", "opening_role")
    if male_role and not female_role and female == 0:
        return ("male", "opening_role")
    return ("unknown", None)


def hash_file(path):
    h = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def build_records():
    catholic = list(xlsx_rows(ROOT / "catholic_saints.xlsx"))
    wikipedia = list(csv_rows(ROOT / "saints.csv"))
    calendar = list(csv_rows(ROOT / "medieval_saints_calendar.csv"))
    records = {}
    cath_by_name = defaultdict(list)
    source_links = []
    for row_number, raw in catholic:
        source_id = int(raw["ID"])
        entity_id = f"C{source_id}"
        name = raw["Name"] or f"Catholic.org record {source_id}"
        image = raw.get("Image")
        rec = {
            "saint_id": entity_id, "name": name, "name_key": name_key(name),
            "given_name": given_name(name), "status": status(name),
            "catholic_id": source_id, "catholic_url":
                f"https://www.catholic.org/saints/saint.php?saint_id={source_id}",
            "wikipedia_list_row": None, "wikipedia_name": None,
            "catholic_feast_raw": raw.get("Feastday"),
            "birth_raw": raw.get("Birth"), "death_raw": raw.get("Death"),
            "catholic_birth_raw": raw.get("Birth"),
            "catholic_death_raw": raw.get("Death"),
            "wikipedia_birth_raw": None, "wikipedia_death_raw": None,
            "patron_raw": raw.get("Patron"),
            "description": raw.get("Description"),
            "image_path": ("saint_images/" + image) if image else None,
            "gender": "unknown", "gender_evidence": None,
            "birth_before_1500_evidence": None,
        }
        records[entity_id] = rec
        cath_by_name[rec["name_key"]].append(entity_id)
        source_links.append((entity_id, "catholic_saints.xlsx", "Sheet1", row_number, "source_id"))

    unresolved_wiki = []
    for row_number, raw in wikipedia:
        name = raw["Name"] or ""
        key = name_key(name)
        matches = [entity_id for entity_id in cath_by_name[key]
                   if compatible({"Birth": records[entity_id]["catholic_birth_raw"],
                                  "Death": records[entity_id]["catholic_death_raw"]}, raw)]
        if len(matches) == 1:
            entity_id = matches[0]
            rec = records[entity_id]
            rec["wikipedia_list_row"] = row_number
            rec["wikipedia_name"] = name
            rec["wikipedia_birth_raw"] = raw.get("Date of birth")
            rec["wikipedia_death_raw"] = raw.get("Date of death")
            if not present(rec["birth_raw"]) and present(raw.get("Date of birth")):
                rec["birth_raw"] = raw["Date of birth"]
            if not present(rec["death_raw"]) and present(raw.get("Date of death")):
                rec["death_raw"] = raw["Date of death"]
            source_links.append((entity_id, "saints.csv", "", row_number, "unique_name_compatible_dates"))
        else:
            entity_id = f"W{row_number}"
            rec = {
                "saint_id": entity_id, "name": name, "name_key": key,
                "given_name": given_name(name), "status": status(name, True),
                "catholic_id": None, "catholic_url": None,
                "wikipedia_list_row": row_number, "wikipedia_name": name,
                "catholic_feast_raw": None,
                "birth_raw": raw.get("Date of birth"),
                "death_raw": raw.get("Date of death"),
                "catholic_birth_raw": None, "catholic_death_raw": None,
                "wikipedia_birth_raw": raw.get("Date of birth"),
                "wikipedia_death_raw": raw.get("Date of death"),
                "patron_raw": None, "description": None, "image_path": None,
                "gender": "unknown", "gender_evidence": None,
                "birth_before_1500_evidence": None,
            }
            records[entity_id] = rec
            source_links.append((entity_id, "saints.csv", "", row_number,
                                 "unmatched_or_ambiguous"))
            if matches:
                unresolved_wiki.append((row_number, name, ",".join(matches)))

    by_name = defaultdict(list)
    for rec in records.values():
        by_name[rec["name_key"]].append(rec["saint_id"])

    feasts = []
    calendar_seen = set()
    calendar_rows = []
    for row_number, raw in calendar:
        date = raw["Date"]
        name = raw["Name"] or ""
        other = raw.get("Other info")
        key = (date, name, other)
        if key in calendar_seen:
            continue
        calendar_seen.add(key)
        month, day = feast_date(date)
        candidates = by_name[name_key(name)]
        # A same-name calendar item is linked only when it denotes one catalog
        # person. A matching Catholic feast can resolve a homonym.
        feast_matches = [entity_id for entity_id in candidates
                         if month and day and feast_date(records[entity_id]["catholic_feast_raw"]) == (month, day)]
        resolved = feast_matches if feast_matches else candidates
        entity_id = resolved[0] if len(resolved) == 1 else None
        match_method = ("unique_name_and_feast" if entity_id and feast_matches else
                        "unique_name" if entity_id else "ambiguous_name" if candidates else "unmatched")
        calendar_rows.append((row_number, date, month, day, name, raw.get("Gender"),
                              other, entity_id, match_method))
        if entity_id and month and day:
            feasts.append((entity_id, month, day, date, "medievalist.net", row_number))

    # Direct biographical evidence has priority. The scraped calendar's
    # default-Male heuristic is never sufficient by itself.
    for rec in records.values():
        gender, evidence = direct_gender(rec)
        rec["gender"], rec["gender_evidence"] = gender, evidence
    for row in calendar_rows:
        row_number, _, _, _, _, cal_gender, other, entity_id, method = row
        if not entity_id or records[entity_id]["gender"] != "unknown":
            continue
        if method != "unique_name_and_feast":
            continue
        detail = other or ""
        male_role = bool(MALE_ROLE.search(detail))
        female_role = bool(FEMALE_ROLE.search(detail))
        if male_role and not female_role:
            records[entity_id]["gender"] = "male"
            records[entity_id]["gender_evidence"] = f"calendar_role_row_{row_number}"
        elif female_role and not male_role:
            records[entity_id]["gender"] = "female"
            records[entity_id]["gender_evidence"] = f"calendar_role_row_{row_number}"
    for entity_id, (gender, evidence) in MANUAL_GENDER_OVERRIDES.items():
        if entity_id in records:
            records[entity_id]["gender"] = gender
            records[entity_id]["gender_evidence"] = evidence
    for rec in records.values():
        bmin, bmax, bkind = date_bounds(rec["birth_raw"])
        dmin, dmax, dkind = date_bounds(rec["death_raw"])
        rec["birth_year_min"], rec["birth_year_max"] = bmin, bmax
        rec["death_year_min"], rec["death_year_max"] = dmin, dmax
        rec["birth_parse_kind"], rec["death_parse_kind"] = bkind, dkind
        if bmax is not None and bmax < 1500:
            rec["birth_before_1500_evidence"] = "birth_latest_year_below_1500"
        elif not present(rec["birth_raw"]) and dmax is not None and dmax < 1500:
            rec["birth_before_1500_evidence"] = "death_latest_year_below_1500"
    return records, source_links, calendar_rows, feasts, unresolved_wiki


SAINT_COLUMNS = (
    "saint_id name name_key given_name status catholic_id catholic_url "
    "wikipedia_list_row wikipedia_name catholic_feast_raw birth_raw death_raw "
    "catholic_birth_raw catholic_death_raw wikipedia_birth_raw wikipedia_death_raw "
    "birth_year_min birth_year_max birth_parse_kind death_year_min death_year_max "
    "death_parse_kind patron_raw description image_path gender gender_evidence "
    "birth_before_1500_evidence"
).split()


def create_database(path, records, source_links, calendar_rows, feasts,
                    unresolved_wiki, subset=False):
    temp = path.with_suffix(".building.sqlite")
    if temp.exists():
        temp.unlink()
    conn = sqlite3.connect(temp)
    conn.execute("PRAGMA foreign_keys=ON")
    conn.executescript("""
        CREATE TABLE saints (
            saint_id TEXT PRIMARY KEY, name TEXT NOT NULL, name_key TEXT NOT NULL,
            given_name TEXT, status TEXT NOT NULL, catholic_id INTEGER UNIQUE,
            catholic_url TEXT, wikipedia_list_row INTEGER, wikipedia_name TEXT,
            catholic_feast_raw TEXT, birth_raw TEXT, death_raw TEXT,
            catholic_birth_raw TEXT, catholic_death_raw TEXT,
            wikipedia_birth_raw TEXT, wikipedia_death_raw TEXT,
            birth_year_min INTEGER, birth_year_max INTEGER, birth_parse_kind TEXT,
            death_year_min INTEGER, death_year_max INTEGER, death_parse_kind TEXT,
            patron_raw TEXT, description TEXT, image_path TEXT,
            gender TEXT NOT NULL, gender_evidence TEXT,
            birth_before_1500_evidence TEXT
        );
        CREATE INDEX saints_given_name ON saints(given_name);
        CREATE INDEX saints_name_key ON saints(name_key);
        CREATE TABLE source_files (
            filename TEXT PRIMARY KEY, role TEXT NOT NULL, sha256 TEXT NOT NULL,
            note TEXT NOT NULL
        );
        CREATE TABLE saint_source_rows (
            saint_id TEXT NOT NULL REFERENCES saints(saint_id),
            filename TEXT NOT NULL REFERENCES source_files(filename),
            sheet_name TEXT NOT NULL, row_number INTEGER NOT NULL,
            match_method TEXT NOT NULL,
            PRIMARY KEY(filename, sheet_name, row_number)
        );
        CREATE TABLE calendar_entries (
            source_row INTEGER PRIMARY KEY, date_raw TEXT NOT NULL,
            month INTEGER, day INTEGER, name TEXT NOT NULL,
            source_gender TEXT, other_info TEXT,
            saint_id TEXT REFERENCES saints(saint_id), match_method TEXT NOT NULL
        );
        CREATE INDEX calendar_date ON calendar_entries(month,day);
        CREATE TABLE saint_feasts (
            saint_id TEXT NOT NULL REFERENCES saints(saint_id),
            month INTEGER NOT NULL, day INTEGER NOT NULL, date_raw TEXT NOT NULL,
            source_name TEXT NOT NULL, source_row INTEGER NOT NULL,
            PRIMARY KEY(saint_id,month,day,source_name,source_row)
        );
        CREATE TABLE unresolved_wikipedia_matches (
            source_row INTEGER PRIMARY KEY, name TEXT NOT NULL,
            possible_catholic_ids TEXT NOT NULL
        );
    """)
    roles = {
        "catholic_saints.xlsx": ("primary", "Catholic.org biographies; source ID is the stable identity key."),
        "saints.csv": ("primary", "Wikipedia Catholic-saints table; Before 1600? is unreliable and is not used."),
        "medieval_saints_calendar.csv": ("primary_calendar", "Medievalist.net feast observations; scraped Gender is heuristic and not trusted alone."),
        "saints2.xlsx": ("derivative", "Working sheets duplicate or alter saints.csv and calendar; includes spreadsheet conversion artifacts."),
        "medieval_saints_calendar.xlsx": ("derivative", "Excel serialization of the calendar CSV."),
        "saints_calendar_one_per_day.xlsx": ("step_3_draft", "Prior one-per-day draft; not an independent saint source or selected game calendar."),
        "saints_calendar_refined.xlsx": ("step_3_draft", "Prior refined calendar draft; not an independent saint source or selected game calendar."),
    }
    for filename, (role, note) in roles.items():
        conn.execute("INSERT INTO source_files VALUES (?,?,?,?)",
                     (filename, role, hash_file(ROOT / filename), note))
    selected = {key: rec for key, rec in records.items()
                if not subset or (rec["status"] in ("saint", "saint_list")
                                  and rec["gender"] == "male"
                                  and rec["birth_before_1500_evidence"])}
    placeholders = ",".join("?" for _ in SAINT_COLUMNS)
    conn.executemany(f"INSERT INTO saints VALUES ({placeholders})",
                     (tuple(rec.get(col) for col in SAINT_COLUMNS)
                      for rec in selected.values()))
    conn.executemany("INSERT INTO saint_source_rows VALUES (?,?,?,?,?)",
                     (row for row in source_links if row[0] in selected))
    conn.executemany("INSERT INTO calendar_entries VALUES (?,?,?,?,?,?,?,?,?)",
                     (row for row in calendar_rows if not subset or row[7] in selected))
    conn.executemany("INSERT INTO saint_feasts VALUES (?,?,?,?,?,?)",
                     (row for row in feasts if row[0] in selected))
    if not subset:
        conn.executemany("INSERT INTO unresolved_wikipedia_matches VALUES (?,?,?)",
                         unresolved_wiki)
    conn.commit()
    conn.close()
    temp.replace(path)
    return selected


def export_csv(database, output):
    conn = sqlite3.connect(database)
    conn.row_factory = sqlite3.Row
    rows = conn.execute("SELECT * FROM saints ORDER BY name_key, saint_id").fetchall()
    with output.open("w", encoding="utf-8-sig", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=SAINT_COLUMNS)
        writer.writeheader()
        writer.writerows(dict(row) for row in rows)
    conn.close()
    return len(rows)


def csv_dicts(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def name_norm(value):
    value = unicodedata.normalize("NFKD", value or "")
    return re.sub(r"[^a-z0-9]+", "", value.encode("ascii", "ignore").decode().casefold())


def make_name_overlap():
    source_paths = {
        "US": ROOT / "research" / "us_top100_boys_2025.csv",
        "England and Wales": ROOT / "research" / "england_wales_top100_boys_2025.csv",
        "Great Britain": ROOT / "research" / "great_britain_top100_boys_2025.csv",
    }
    rankings = {region: {name_norm(row["name"]): row for row in csv_dicts(path)}
                for region, path in source_paths.items()}
    conn = sqlite3.connect(SUBSET)
    conn.row_factory = sqlite3.Row
    saint_names = defaultdict(list)
    for row in conn.execute("SELECT saint_id,name,given_name FROM saints"):
        if row["given_name"]:
            saint_names[name_norm(row["given_name"])].append(row)
    conn.close()
    union = sorted(set().union(*(set(x) for x in rankings.values())))
    rows = []
    for key in union:
        match = {region: data.get(key) for region, data in rankings.items()}
        # Preserve whichever observed spelling represents this normalized name.
        display = next((region[key]["name"] for region in rankings.values() if key in region), key)
        saint_rows = saint_names.get(key, [])
        rows.append({
            "name": display,
            "us_rank": match["US"]["rank"] if match["US"] else "",
            "us_births": match["US"]["births"] if match["US"] else "",
            "england_wales_rank": match["England and Wales"]["rank"] if match["England and Wales"] else "",
            "england_wales_births": match["England and Wales"]["births"] if match["England and Wales"] else "",
            "great_britain_rank": match["Great Britain"]["rank"] if match["Great Britain"] else "",
            "great_britain_combined_count": match["Great Britain"]["combined_count"] if match["Great Britain"] else "",
            "matched_pre1500_male_saint": bool(saint_rows),
            "matching_saint_ids": ";".join(row["saint_id"] for row in saint_rows),
            "matching_saint_records": ";".join(row["name"] for row in saint_rows),
        })
    output = ROOT / "name_overlap_2025.csv"
    with output.open("w", encoding="utf-8-sig", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    return rows


def verify_outputs():
    for path in (MASTER, SUBSET):
        conn = sqlite3.connect(path)
        assert conn.execute("PRAGMA integrity_check").fetchone()[0] == "ok", path
        assert not conn.execute("PRAGMA foreign_key_check").fetchall(), path
        conn.close()
    conn = sqlite3.connect(MASTER)
    image_paths = [row[0] for row in conn.execute(
        "SELECT image_path FROM saints WHERE image_path IS NOT NULL")]
    assert all((ROOT / path).is_file() for path in image_paths), "Broken image path found"
    assert len(set(image_paths)) == len(image_paths), "Duplicate image path found"
    assert len(image_paths) == sum(1 for path in (ROOT / "saint_images").iterdir() if path.is_file())
    assert conn.execute("SELECT COUNT(*) FROM saint_source_rows").fetchone()[0] == 7728 + 1855
    assert conn.execute("SELECT COUNT(*) FROM calendar_entries").fetchone()[0] == 2906
    conn.close()
    conn = sqlite3.connect(SUBSET)
    conn.row_factory = sqlite3.Row
    assert conn.execute("SELECT COUNT(*) FROM saints WHERE status NOT IN ('saint','saint_list')").fetchone()[0] == 0
    assert conn.execute("SELECT COUNT(*) FROM saints WHERE gender <> 'male'").fetchone()[0] == 0
    assert conn.execute("SELECT COUNT(*) FROM saints WHERE birth_before_1500_evidence IS NULL").fetchone()[0] == 0
    csv_count = conn.execute("SELECT COUNT(*) FROM saints").fetchone()[0]
    conn.close()
    assert len(csv_dicts(ROOT / "male_saints_before_1500.csv")) == csv_count
    master_count = sqlite3.connect(MASTER).execute("SELECT COUNT(*) FROM saints").fetchone()[0]
    assert len(csv_dicts(ROOT / "saints_master.csv")) == master_count


def write_report(master, subset, overlap):
    conn = sqlite3.connect(MASTER)
    conn.row_factory = sqlite3.Row
    statuses = {r["status"]: r["n"] for r in conn.execute(
        "SELECT status,COUNT(*) n FROM saints GROUP BY status")}
    genders = {r["gender"]: r["n"] for r in conn.execute(
        "SELECT gender,COUNT(*) n FROM saints GROUP BY gender")}
    image_count = conn.execute("SELECT COUNT(*) FROM saints WHERE image_path IS NOT NULL").fetchone()[0]
    source_links = {r["filename"]: r["n"] for r in conn.execute(
        "SELECT filename,COUNT(*) n FROM saint_source_rows GROUP BY filename")}
    unresolved = conn.execute("SELECT COUNT(*) FROM unresolved_wikipedia_matches").fetchone()[0]
    conn.close()
    conn = sqlite3.connect(SUBSET)
    conn.row_factory = sqlite3.Row
    missing_birth = conn.execute(
        "SELECT COUNT(*) FROM saints WHERE birth_raw IS NULL OR lower(birth_raw) IN ('n/a','unknown','?')").fetchone()[0]
    missing_description = conn.execute(
        "SELECT COUNT(*) FROM saints WHERE description IS NULL OR trim(description)=''").fetchone()[0]
    unique_given_names = conn.execute(
        "SELECT COUNT(DISTINCT given_name) FROM saints WHERE given_name IS NOT NULL").fetchone()[0]
    evidence = {r["gender_evidence"]: r["n"] for r in conn.execute(
        "SELECT gender_evidence,COUNT(*) n FROM saints GROUP BY gender_evidence")}
    conn.close()
    name_matches = {}
    for region, column in (("US", "us_rank"), ("England and Wales", "england_wales_rank"),
                           ("Great Britain", "great_britain_rank")):
        name_matches[region] = sorted(r["name"] for r in overlap
                                      if r[column] and r["matched_pre1500_male_saint"])
    lines = [
        "# Saint catalog build report", "",
        "## Created files", "",
        "- `saints_master.sqlite` is the consolidated source catalog.",
        "- `saints_master.csv` is the same catalog as a UTF-8 CSV.",
        "- `male_saints_before_1500.sqlite` is the filtered database with the same record fields.",
        "- `male_saints_before_1500.csv` is the filtered catalog as a UTF-8 CSV.",
        "- `name_overlap_2025.csv` lists the top-100 name matches and nonmatches.",
        "- `build_summary.json` records build counts and name-overlap totals.",
        "- `build_saints_database.py` rebuilds both databases and exports.", "",
        "## Consolidation", "",
        f"The master contains **{len(master):,} records**. It starts with 7,728 Catholic.org ID records and combines the 1,855-row `saints.csv` list when a normalized full name identifies one compatible record. All **{source_links.get('saints.csv', 0):,} source rows** have row-level provenance links. Entries without a unique match stay as separate records. **{unresolved} possible ambiguous matches** are listed in the `unresolved_wikipedia_matches` table for review.", "",
        "The duplicate `saints2.xlsx` and calendar workbook are cataloged with their source hashes and roles. Their overlapping data is represented by the underlying CSV source once. The existing one-per-day and refined spreadsheets are tagged as step-three draft materials and are not used to select patrons.", "",
        "Same-name Catholic.org records retain separate IDs because many are distinct saints. Where identity is ambiguous, rows remain separate and keep their original source row. The medieval calendar remains in its own table. Calendar names are linked only when a unique catalog record can be established from the name and available feast date. The calendar's inferred gender is retained as source metadata and is not accepted by itself as gender evidence.", "",
        f"The `image_path` field preserves **{image_count:,} image links** as paths relative to this folder, under `saint_images/`.", "",
        "The master retains people and non-person source pages to preserve the input catalog. Its status counts are:", "",
        f"- {statuses.get('saint', 0):,} individual saint records from Catholic.org.",
        f"- {statuses.get('saint_list', 0):,} individuals from the additional saint list.",
        f"- {statuses.get('blessed', 0):,} blessed records.",
        f"- {statuses.get('group_or_page', 0):,} group or general pages.",
        f"- {statuses.get('unmarked_page', 0):,} unmarked pages.", "",
        "## Male saints born before 1500", "",
        f"The filtered database contains **{len(subset):,} records**. Each record must be classified as an individual saint, have direct male evidence in the biography or role data, and have a conservative date bound showing birth before 1500. A parsed death date before 1500 establishes that the person was born before 1500 when birth is missing. Rows supported only by a masculine first-name pattern or the calendar scraper's default gender are excluded.", "",
        "A reviewed override corrects C1657 St. Balbina to female and excludes her from this male-only subset. The [Catholic Encyclopedia entry](https://www.newadvent.org/cathen/02216a.htm) identifies Balbina as Quirinus's daughter.", "",
        f"Those records contain **{unique_given_names:,} distinct first-name spellings** after capitalization, punctuation, and accent normalization. Repeated saints with names such as John remain separate records, while a game name picker can use one row per distinct name.", "",
        "The original birth, death, feast, patronage, description, Catholic.org ID, source-row references, and image path are retained. The raw date text stays alongside parsed year bounds and an evidence label. The parser is cautious with approximate or unclear dates, so some eligible people are not included when the supplied text cannot prove the cutoff.", "",
        f"The master marks {genders.get('male', 0):,} records male, {genders.get('female', 0):,} female, and {genders.get('unknown', 0):,} unknown. Of the filtered rows, {missing_birth:,} have no usable raw birth date and therefore qualify through a parsed death date before 1500. {missing_description:,} filtered rows have no description.", "",
        "## Common-name overlap", "",
        "The comparison normalizes capitalization, punctuation, and accents. It matches each current first-name spelling against saint given names. Translations, diminutives, and other name variants are not merged. These top-100 tables rank boys born or registered in 2025, so they represent recent naming trends and do not rank all living men.", "",
        f"- The United States list has **{len(name_matches['US'])} of 100** names in the filtered pool.",
        f"- The England and Wales list has **{len(name_matches['England and Wales'])} of 100** names in the pool.",
        f"- The Great Britain list has **{len(name_matches['Great Britain'])} of 100** names in the pool.", "",
        f"US matched names include {', '.join(name_matches['US'])}.", "",
        f"England and Wales matched names include {', '.join(name_matches['England and Wales'])}.", "",
        f"Great Britain matched names include {', '.join(name_matches['Great Britain'])}.", "",
        "The US names use [Social Security Administration 2025 baby-name data](https://www.ssa.gov/oact/babynames/). England and Wales names use the [ONS 2025 boys' dataset](https://www.ons.gov.uk/peoplepopulationandcommunity/birthsdeathsandmarriages/livebirths/datasets/babynamesenglandandwalesbabynamesstatisticsboys). The Great Britain ranking adds exact-spelling counts from ONS and [National Records of Scotland 2025](https://www.nrscotland.gov.uk/publications/babies-first-names-2025/). The datasets use slightly different periods and collection methods. `research/SOURCES.md` records transcription sources and methodology.", "",
        "## Step 3 recommendation", "",
        "Create a curated game calendar with one selected patron for each month and day, including an explicit February 29 rule. Describe it as a game index. It will be separate from the official General Roman Calendar. Medieval calendars varied by region and religious community, and feast rankings determined precedence when dates collided. Prefer a documented feast on that date and evidence of medieval veneration. Use universal-calendar status and feast rank as secondary signals, then sourced breadth of cult and documentation quality. Resolve ties by review and record the reason, source tradition, and date certainty. Keep Wikipedia page length as a last tie-break at most.", "",
        "If the game has a fixed year, birth before 1500 alone does not establish that the saint had died or was venerated by then. Require evidence for both when available. For a button labeled random name, sample distinct normalized names with equal probability, then show that name's saint records as possible patron explanations. A separate random saint control can sample records, where repeated names receive more weight.", "",
        "The [Vatican Directory on popular piety and liturgy](https://www.vatican.va/content/dam/wss/roman_curia/congregations/ccdds/documents/rc_con_ccdds_doc_20020513_vers-direttorio_en.html) distinguishes the universal calendar from local calendars. The [USCCB February 29 note](https://www.usccb.org/about/divine-worship/newsletter/upload/newsletter-2018-04.pdf) says the day has four Roman Martyrology entries and does not appear in the calendar. [Columbia's medieval calendar exhibit](https://liturgical.columbia.edu/exhibits/liturgicalyear/) describes local feast rankings. The [University of Nottingham's dating guide](https://www.nottingham.ac.uk/ManuscriptsandSpecialCollections/researchguidance/datingdocuments/juliangregorian.aspx) explains Julian and Gregorian date differences.", "",
        "## Tables and rebuild", "",
        "Both SQLite files contain `saints`, `source_files`, `saint_source_rows`, `calendar_entries`, and `saint_feasts`. The master also contains `unresolved_wikipedia_matches`. The `saints` table preserves raw source fields alongside parsed bounds, evidence labels, image linkage, and both source identifiers. `source_files` stores SHA-256 hashes of the input files.", "",
        "Run `python build_saints_database.py` with `openpyxl` installed to rebuild the databases and CSV exports."
    ]
    (ROOT / "saints_database_report.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


def main():
    records, source_links, calendar_rows, feasts, unresolved = build_records()
    master = create_database(MASTER, records, source_links, calendar_rows,
                             feasts, unresolved)
    subset = create_database(SUBSET, records, source_links, calendar_rows,
                             feasts, unresolved, subset=True)
    master_csv_count = export_csv(MASTER, ROOT / "saints_master.csv")
    subset_csv_count = export_csv(SUBSET, ROOT / "male_saints_before_1500.csv")
    overlap = make_name_overlap()
    subset_unique_given_names = sqlite3.connect(SUBSET).execute(
        "SELECT COUNT(DISTINCT given_name) FROM saints WHERE given_name IS NOT NULL").fetchone()[0]
    overlap_summary = {}
    for region, column in (("US", "us_rank"), ("England and Wales", "england_wales_rank"),
                           ("Great Britain", "great_britain_rank")):
        overlap_summary[region] = {
            "top_100_names": sum(bool(row[column]) for row in overlap),
            "matching_subset_names": sum(bool(row[column]) and row["matched_pre1500_male_saint"] for row in overlap),
            "unmatched_names": [row["name"] for row in overlap if row[column] and not row["matched_pre1500_male_saint"]],
        }
    verify_outputs()
    write_report(master, subset, overlap)
    # Save a machine-readable run summary beside the databases.
    (ROOT / "build_summary.json").write_text(json.dumps({
        "master_records": len(master), "subset_records": len(subset),
        "master_csv_records": master_csv_count, "subset_csv_records": subset_csv_count,
        "subset_unique_given_names": subset_unique_given_names,
        "name_overlap": overlap_summary,
    }, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps({
        "master_records": len(master),
        "medieval_male_records": len(subset),
        "statuses": dict(Counter(r["status"] for r in master.values())),
        "gender": dict(Counter(r["gender"] for r in master.values())),
        "subset_gender_evidence": dict(Counter(r["gender_evidence"] for r in subset.values())),
        "subset_date_evidence": dict(Counter(r["birth_before_1500_evidence"] for r in subset.values())),
        "calendar_entries": len(calendar_rows),
        "calendar_links": sum(row[7] is not None for row in calendar_rows),
        "unresolved_wikipedia_matches": len(unresolved),
        "name_overlap": overlap_summary,
    }, indent=2))


if __name__ == "__main__":
    main()
