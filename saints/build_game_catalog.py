"""Build the game-facing catalog with biblical records, names, and aliases.

Run with ``python build_game_catalog.py`` from any directory. The source
``saints_master.sqlite`` is copied to a new file, then the game datasets are
added as separate tables so biblical identities and spelling aliases remain
traceable without conflating same-name people in the source catalog.
"""

import csv
import re
import shutil
import sqlite3
from pathlib import Path


ROOT = Path(__file__).resolve().parent
RESEARCH = ROOT / "research"
MASTER = ROOT / "saints_master.sqlite"
OUTPUT = ROOT / "saints_game_catalog.sqlite"

DATASETS = {
    "biblical_figure_records": RESEARCH / "biblical_figure_records.csv",
    "saints_calendar_366": RESEARCH / "significant_saints_366_calendar.csv",
    "biblical_name_recognition": RESEARCH / "biblical_name_recognition.csv",
    "name_alias_candidates": RESEARCH / "name_alias_candidates.csv",
    "common_name_resolutions": RESEARCH / "common_name_resolutions.csv",
}

INTEGER_COLUMNS = {
    "selection_rank",
    "calendar_day_number",
    "selection_score",
    "score_historical_liturgical_attestation",
    "score_liturgical_standing_proxy",
    "score_veneration_breadth_proxy",
    "score_documentation",
    "score_requested_coverage",
    "score_total",
    "england_wales_2025_rank",
    "births",
}


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def safe_identifier(value):
    if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", value):
        raise ValueError(f"Unsafe CSV column name: {value!r}")
    return value


def table_from_csv(conn, table, path, primary_key=None, unique_columns=()):
    rows = read_csv(path)
    if not rows:
        raise ValueError(f"Expected rows in {path}")
    columns = [safe_identifier(name) for name in rows[0]]
    col_defs = []
    for column in columns:
        sql_type = "INTEGER" if column in INTEGER_COLUMNS else "TEXT"
        suffix = " PRIMARY KEY" if column == primary_key else ""
        col_defs.append(f'"{column}" {sql_type}{suffix}')
    conn.execute(f'DROP TABLE IF EXISTS "{table}"')
    conn.execute(f'CREATE TABLE "{table}" ({", ".join(col_defs)})')
    placeholders = ",".join("?" for _ in columns)
    column_sql = ",".join(f'"{column}"' for column in columns)
    values = []
    for row in rows:
        record = []
        for column in columns:
            value = row.get(column, "")
            if column in INTEGER_COLUMNS:
                value = int(value) if value not in (None, "") else None
            record.append(value)
        values.append(record)
    conn.executemany(
        f'INSERT INTO "{table}" ({column_sql}) VALUES ({placeholders})', values
    )
    for column in unique_columns:
        safe_identifier(column)
        conn.execute(
            f'CREATE UNIQUE INDEX "ux_{table}_{column}" ON "{table}"("{column}")'
        )
    return len(rows)


def add_biblical_targets(conn, biblical_rows, saint_rows, alias_rows, recognition_rows):
    """Link stable game-facing BIB IDs to the fuller source figure records."""
    figures_by_id = {row.get("record_id", ""): row for row in biblical_rows}
    figures_by_name = {}
    for row in biblical_rows:
        name = (row.get("normalized_name") or "").casefold()
        figures_by_name.setdefault(name, []).append(row)

    targets = {}
    for row in saint_rows:
        target_id = row.get("primary_saint_id", "")
        if target_id.startswith("BIB_"):
            # A normalized display name can be ambiguous or differ from the
            # biblical CSV ID (for example, Daniel -> prophet_daniel). Prefer
            # the explicit record linkage already stored on the 366 row.
            linked_ids = [value.strip() for value in
                          (row.get("biblical_record_ids") or "").split(";")
                          if value.strip()]
            linked = next((figures_by_id[value] for value in linked_ids
                           if value in figures_by_id), None)
            if linked:
                targets[target_id] = linked
            else:
                name = (row.get("canonical_name") or "").casefold()
                candidates = figures_by_name.get(name, [])
                if candidates:
                    targets[target_id] = candidates[0]
    for row in recognition_rows:
        target_id = row.get("record_id", "")
        if target_id.startswith("BIB_"):
            name = (row.get("input_name") or "").casefold()
            candidates = figures_by_name.get(name, [])
            if candidates:
                targets[target_id] = candidates[0]

    # Keep the patriarch Joseph target distinct from Joseph of Nazareth.
    joseph = next((row for row in biblical_rows
                   if row.get("record_id") == "joseph_son_jacob"), None)
    if joseph:
        targets["BIB_JOSEPH_PATRIARCH"] = joseph

    # Include any accepted biblical aliases that have a direct matching name.
    for row in alias_rows:
        target_id = row.get("target_saint_id", "")
        if not target_id.startswith("BIB_") or target_id in targets:
            continue
        name = target_id[4:].replace("_", " ").casefold()
        candidates = figures_by_name.get(name, [])
        if candidates:
            targets[target_id] = candidates[0]

    conn.execute("""CREATE TABLE biblical_game_targets (
        target_id TEXT PRIMARY KEY,
        source_record_id TEXT NOT NULL,
        display_name TEXT NOT NULL,
        normalized_name TEXT NOT NULL,
        figure_type TEXT NOT NULL,
        birth_raw TEXT,
        death_raw TEXT,
        commemoration_raw TEXT,
        date_method TEXT,
        date_confidence TEXT,
        liturgical_tradition TEXT,
        source_urls TEXT,
        saint_pool_eligible TEXT NOT NULL
    )""")
    conn.executemany("""INSERT INTO biblical_game_targets VALUES
        (:target_id,:source_record_id,:display_name,:normalized_name,:figure_type,
         :birth_raw,:death_raw,:commemoration_raw,:date_method,:date_confidence,
         :liturgical_tradition,:source_urls,:saint_pool_eligible)""", [
        {
            "target_id": target_id,
            "source_record_id": row["record_id"],
            "display_name": row["display_name"],
            "normalized_name": row["normalized_name"],
            "figure_type": row["figure_type"],
            "birth_raw": row["birth_raw"],
            "death_raw": row["death_raw"],
            "commemoration_raw": row["commemoration_raw"],
            "date_method": row["date_method"],
            "date_confidence": row["date_confidence"],
            "liturgical_tradition": row["liturgical_tradition"],
            "source_urls": row["source_urls"],
            "saint_pool_eligible": row["saint_pool_eligible"],
        }
        for target_id, row in targets.items()
    ])


def validate(conn, counts):
    assert counts["saints_calendar_366"] == 366
    assert conn.execute("""SELECT COUNT(DISTINCT normalized_name_key)
        FROM saints_calendar_366""").fetchone()[0] == 366
    assert conn.execute("""SELECT COUNT(DISTINCT calendar_day)
        FROM saints_calendar_366""").fetchone()[0] == 366
    thomas = conn.execute("""SELECT primary_saint_id, calendar_day FROM saints_calendar_366
        WHERE normalized_name_key='thomas'""").fetchall()
    assert thomas == [("C2530", "March 7")], thomas
    john = conn.execute("""SELECT primary_saint_id FROM saints_calendar_366
        WHERE normalized_name_key='john'""").fetchall()
    assert john == [("C67",)], john
    assert conn.execute("""SELECT COUNT(*) FROM saints_calendar_366
        WHERE lower(canonical_name)='jesus'""").fetchone()[0] == 0
    assert not conn.execute("PRAGMA foreign_key_check").fetchall()

    saint_ids = {row[0] for row in conn.execute("SELECT saint_id FROM saints")}
    bib_ids = {row[0] for row in conn.execute("SELECT target_id FROM biblical_game_targets")}
    primary_bib_ids = {row[0] for row in conn.execute(
        "SELECT primary_saint_id FROM saints_calendar_366 WHERE primary_saint_id LIKE 'BIB_%'")}
    assert primary_bib_ids <= bib_ids, sorted(primary_bib_ids - bib_ids)
    recognition_ids = {row[0] for row in conn.execute(
        "SELECT record_id FROM biblical_name_recognition")}
    for row in conn.execute("""SELECT input_form,target_saint_id,decision
        FROM name_alias_candidates WHERE decision IN ('accept','accept_exception')"""):
        form, target, decision = row
        assert target in saint_ids or target in bib_ids or target in recognition_ids, (form, target, decision)
    assert conn.execute("PRAGMA integrity_check").fetchone()[0] == "ok"


def main():
    missing = [str(path) for path in [MASTER, *DATASETS.values()] if not path.is_file()]
    if missing:
        raise FileNotFoundError("Missing required inputs: " + ", ".join(missing))
    shutil.copy2(MASTER, OUTPUT)
    conn = sqlite3.connect(OUTPUT)
    conn.execute("PRAGMA foreign_keys=ON")
    counts = {}
    counts["biblical_figure_records"] = table_from_csv(
        conn, "biblical_figure_records", DATASETS["biblical_figure_records"],
        primary_key="record_id")
    counts["saints_calendar_366"] = table_from_csv(
        conn, "saints_calendar_366", DATASETS["saints_calendar_366"],
        primary_key="calendar_day_number",
        unique_columns=("calendar_day", "normalized_name_key", "primary_saint_id"))
    counts["biblical_name_recognition"] = table_from_csv(
        conn, "biblical_name_recognition", DATASETS["biblical_name_recognition"],
        primary_key="record_id")
    counts["name_alias_candidates"] = table_from_csv(
        conn, "name_alias_candidates", DATASETS["name_alias_candidates"],
        unique_columns=("input_form",))
    counts["common_name_resolutions"] = table_from_csv(
        conn, "common_name_resolutions", DATASETS["common_name_resolutions"],
        unique_columns=("name",))

    biblical_rows = read_csv(DATASETS["biblical_figure_records"])
    saint_rows = read_csv(DATASETS["saints_calendar_366"])
    alias_rows = read_csv(DATASETS["name_alias_candidates"])
    recognition_rows = read_csv(DATASETS["biblical_name_recognition"])
    add_biblical_targets(conn, biblical_rows, saint_rows, alias_rows, recognition_rows)
    conn.commit()
    validate(conn, counts)
    conn.close()
    print(f"Created {OUTPUT}")
    print("Tables added: " + ", ".join(f"{name}={count}" for name, count in counts.items()))
    print(f"Biblical game targets={sqlite3.connect(OUTPUT).execute('SELECT COUNT(*) FROM biblical_game_targets').fetchone()[0]}")


if __name__ == "__main__":
    main()
