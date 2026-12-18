"""Package the saint and cognomen inputs for the browser preview and Abbey4."""

import csv
import json
import re
import unicodedata
from pathlib import Path


ROOT = Path(__file__).resolve().parent
SAINTS = ROOT / "saints"
RESEARCH = SAINTS / "research"
OUT = ROOT / "character_creator_data.js"
GODOT_OUT = ROOT / "abbey4" / "data" / "character_creator.json"
SIGNIFICANT_NAMES = SAINTS / "saints_calendar_by_day_366_FINAL.csv"
TITLE_ONLY_NAMES = {
    "pope", "the", "st", "sts", "saint", "saints", "blessed", "bishop",
    "archbishop", "abbot", "priest", "monk", "hermit", "brother", "father",
}


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def normalize(value):
    text = unicodedata.normalize("NFKD", str(value or ""))
    text = "".join(char for char in text if not unicodedata.combining(char))
    return re.sub(r"[^a-z0-9]", "", text.casefold())


def browser_normalization_map():
    """Map non-ASCII characters to the ASCII characters the preview retains."""
    replacements = {}
    for codepoint in range(128, 0x110000):
        char = chr(codepoint)
        if not char.isalnum() and not unicodedata.decomposition(char):
            continue
        key = re.sub(r"[^a-z0-9]", "", unicodedata.normalize("NFKD", char).lower())
        if key:
            replacements[char] = key
    return replacements


def clean(value):
    value = str(value or "").strip()
    if value.casefold() in {"n/a", "na", "unknown", "none", "null"}:
        return ""
    return value


def patron_subject(value):
    value = clean(value)
    value = re.sub(r"^(?:patron(?: saint)?\s+)?of\s+", "", value, flags=re.I)
    if value.casefold().startswith("against "):
        return ""
    return value


def patron_for_saint_row(row, saint_master_by_id, significant_by_key):
    saint_id = row.get("primary_saint_id", "")
    master = saint_master_by_id.get(saint_id, {})
    return {
        "id": saint_id,
        "name": clean(row.get("primary_saint_name")) or clean(master.get("name")) or clean(row.get("canonical_name")),
        "feast": clean(row.get("feast_day_assignment")),
        # Significant-list patronage has been reviewed and source-annotated.
        # An empty field means the evidence was not accepted for display, so
        # do not fall back to the less structured master raw text here.
        "patronOf": patron_subject(row.get("patron_of")),
        "status": clean(row.get("record_status")) or clean(master.get("status")),
        "recordType": clean(row.get("record_type")),
    }


def choose_source_row(rows):
    def score(row):
        status = row.get("status", "")
        feast = clean(row.get("catholic_feast_raw"))
        description = row.get("description", "")
        return (
            1 if status == "saint" else 0,
            1 if feast else 0,
            1 if row.get("birth_before_1500_evidence") else 0,
            len(description),
            row.get("saint_id", ""),
        )
    return sorted(rows, key=score, reverse=True)[0]


def main():
    subset_rows = read_csv(SAINTS / "male_saints_before_1500_FINAL.csv")
    master_rows = read_csv(SAINTS / "saints_master_FINAL.csv")
    # Use the current day-to-name roster for random name choice and primary
    # patron display. This is the latest finalized 366-row calendar dataset.
    significant_rows = read_csv(SIGNIFICANT_NAMES)
    biblical_rows = read_csv(SAINTS / "biblical_figure_records_FINAL.csv")
    alias_rows = read_csv(SAINTS / "male_saint_name_aliases_FINAL.csv")
    cognomen_rows = read_csv(SAINTS / "cognomens_categorized_FINAL.csv")
    common_rows = read_csv(SAINTS / "common_name_resolutions_FINAL.csv")

    master_by_id = {row["saint_id"]: row for row in master_rows}
    significant_by_key = {
        normalize(row.get("canonical_name")): row for row in significant_rows
    }
    significant_names = []
    for row in significant_rows:
        patron = patron_for_saint_row(row, master_by_id, significant_by_key)
        significant_names.append({
            "name": row.get("canonical_name", ""),
            "normalized": normalize(row.get("canonical_name")),
            "patron": patron,
        })

    by_name = {}
    for row in subset_rows:
        name = clean(row.get("given_name"))
        normalized = normalize(name)
        if not normalized or normalized in TITLE_ONLY_NAMES:
            continue
        by_name.setdefault(normalized, []).append(row)

    saint_names = []
    for normalized, rows in by_name.items():
        row = choose_source_row(rows)
        significant = significant_by_key.get(normalized)
        if significant:
            patron = patron_for_saint_row(significant, master_by_id, significant_by_key)
            name = significant.get("canonical_name") or row.get("given_name")
        else:
            name = row.get("given_name")
            patron = {
                "id": row.get("saint_id", ""),
                "name": clean(row.get("name")) or clean(name),
                "feast": clean(row.get("catholic_feast_raw")),
                "patronOf": patron_subject(row.get("patron_raw")),
                "status": clean(row.get("status")),
                "recordType": "male_saint_catalog",
            }
        saint_names.append({"name": name, "normalized": normalized, "patron": patron})

    # Every name in the 366 pool must also be recognized by the input field,
    # including canonical forms such as Jude that differ from a source label.
    known_names = {row["normalized"] for row in saint_names}
    for row in significant_rows:
        name = clean(row.get("canonical_name"))
        normalized = normalize(name)
        if not normalized or normalized in known_names:
            continue
        saint_names.append({
            "name": name, "normalized": normalized,
            "patron": patron_for_saint_row(row, master_by_id, significant_by_key),
        })
        known_names.add(normalized)

    # Biblical figures absent from the source subset remain recognized by their
    # explicit identity row. Jesus and Judas Iscariot are ineligible here.
    biblical_by_name = {}
    for row in biblical_rows:
        if row.get("saint_pool_eligible") != "candidate":
            continue
        name = "Jude" if row.get("record_id") == "judas_thaddaeus" else row.get("normalized_name")
        normalized = normalize(name)
        if not normalized or normalized in known_names:
            continue
        biblical_by_name.setdefault(normalized, (name, row))
    for normalized, (name, row) in biblical_by_name.items():
        name = clean(name)
        saint_names.append({
            "name": name,
            "normalized": normalized,
            "patron": {
                "id": "BIB_" + re.sub(r"[^A-Z0-9]+", "_", name.upper()).strip("_"),
                "name": clean(row.get("display_name")) + " (biblical figure)",
                "feast": clean(row.get("commemoration_raw")),
                "patronOf": "",
                "status": "biblical figure",
                "recordType": "biblical_figure",
            },
        })

    # Include individually reviewed common names that were absent from the
    # strict source subset, such as Oliver of Portonuovo.
    known_names = {row["normalized"] for row in saint_names}
    for row in common_rows:
        if row.get("resolution") not in {"accept_existing", "accept_biblical_addition"}:
            continue
        name = clean(row.get("name"))
        normalized = normalize(name)
        if not normalized or normalized in known_names:
            continue
        target_id = row.get("target_saint_id", "")
        target = master_by_id.get(target_id, {})
        significant = significant_by_key.get(normalized)
        if significant:
            patron = patron_for_saint_row(significant, master_by_id, significant_by_key)
        elif target:
            patron = {
                "id": target_id,
                "name": clean(row.get("target_saint_name")) or clean(target.get("name")),
                "feast": clean(target.get("catholic_feast_raw")),
                "patronOf": patron_subject(target.get("patron_raw")),
                "status": clean(target.get("status")),
                "recordType": "reviewed_catalog_record",
            }
        else:
            continue
        saint_names.append({"name": name, "normalized": normalized, "patron": patron})
        known_names.add(normalized)

    alias_entries = []
    rejected_inputs = []
    for row in alias_rows:
        decision = (row.get("decision") or "").casefold()
        if decision == "reject" and clean(row.get("input_form")):
            rejected_inputs.append(clean(row["input_form"]))
        if decision not in {"accept", "accept_exception"}:
            continue
        target_id = row.get("target_saint_id", "")
        if target_id.startswith("BIB_"):
            target_name = target_id[4:].replace("_", " ").title()
            if target_id == "BIB_JOSEPH_PATRIARCH":
                target_name = "Joseph"
            if target_id == "BIB_JESUS":
                continue
            bib_patron = next((entry["patron"] for entry in saint_names
                               if normalize(entry["name"]) == normalize(target_name)), None)
            target_patron = bib_patron or {
                "id": target_id, "name": row.get("target_saint_label", target_name),
                "feast": "", "patronOf": "", "status": "biblical figure",
                "recordType": "biblical_figure",
            }
        else:
            target_record = master_by_id.get(target_id, {})
            target_name = clean(target_record.get("given_name")) or clean(row.get("target_saint_label"))
            normalized_target = normalize(target_name)
            significant = significant_by_key.get(normalized_target)
            if significant and decision != "accept_exception":
                target_patron = patron_for_saint_row(significant, master_by_id, significant_by_key)
            else:
                target_patron = {
                    "id": target_id,
                    "name": clean(target_record.get("name")) or clean(row.get("target_saint_label")),
                    "feast": clean(target_record.get("catholic_feast_raw")),
                    "patronOf": patron_subject(target_record.get("patron_raw")),
                    "status": clean(target_record.get("status")),
                    "recordType": "saint_catalog",
                }
        alias_entries.append({
            "input": row.get("input_form", ""),
            "canonicalName": target_name,
            "targetLabel": row.get("target_saint_label", ""),
            "accepted": True,
            "exception": decision == "accept_exception",
            "patron": target_patron,
            "relationship": row.get("relationship", ""),
            "notes": row.get("notes", ""),
        })

    # The workbook includes several names that need an origin, opt-in, or
    # story event. The preview has no such controls, so leave those out of
    # automatic rolls. Reputation rolls describe a starting reputation.
    cognomens = {"generic": [], "feature": [], "reputation": []}
    category_map = {"Generic": "generic", "Feature-based": "feature",
                    "Reputation-based": "reputation"}
    event_only = {"The Conqueror", "The Great", "The Lionheart", "The Oath-Breaker", "The Unready"}
    for row in cognomen_rows:
        name = clean(row.get("Cognomen"))
        category = category_map.get(row.get("Category"))
        randomization = row.get("Randomization", "")
        if not name or not category:
            continue
        if category == "generic" and randomization != "Generic random pool":
            continue
        if category == "feature" and randomization != "Matching portrait only":
            continue
        if category == "reputation" and name in event_only:
            continue
        cognomens[category].append(name)
    appearance_map = {
        "skinTone": {
            "lightest": ["The Pale"],
            "medium": ["The Arab", "The Mede", "The Swarthy", "The Dark"],
            "darkest": ["The African", "The Ethiopian", "The Moor", "The Black", "of Ham"],
        },
        "hairstyle": {
            "short": [], "long": [], "bald": ["The Bald"],
            "shaved": [], "tonsure": ["The Pious", "The Just", "The Monk", "The Orant"],
        },
        "hairColor": {
            "blonde": ["The Fair"], "brown": [], "dark": ["The Dark"],
            "red": ["Red-Haired", "The Red-Haired"],
            "gray": ["The Gray-Haired", "The Gray", "The White", "The Old", "The Wise",
                     "The Elder", "The Storied", "The Weathered"],
            "white": ["The Gray", "The White", "The Old", "The Wise", "The Elder",
                      "The Storied", "The Weathered"],
        },
        "beard": {
            "red": ["Redbeard"], "dark": ["Blackbeard"],
            "gray": ["Greybeard", "Graybeard", "The Graybeard"],
            "white": ["Whitebeard"],
        },
    }
    mapped_features = {
        name for dimension, values in appearance_map.items()
        if dimension != "hairstyle"
        for group in values.values() for name in group
    }
    mapped_features.update(name for name in appearance_map["hairstyle"]["bald"])
    tonsure_names = set(appearance_map["hairstyle"]["tonsure"])
    appearance_names = mapped_features | tonsure_names
    # Appearance descriptors must never enter the unrestricted generic pool.
    cognomens["generic"] = [name for name in cognomens["generic"]
                            if name not in appearance_names]
    assert mapped_features.issubset(cognomens["feature"])
    assert tonsure_names.issubset(cognomens["reputation"])
    assert all(row["Randomization"] == "Tonsure only"
               for row in cognomen_rows if row["Cognomen"] in tonsure_names)

    payload = {
        "sourceNote": "Generated from the 366-day calendar CSV, the wider male saint catalog, biblical records, alias decisions, and categorized cognomen CSV.",
        "significantNames": significant_names,
        "saintNames": saint_names,
        "aliases": alias_entries,
        "rejectedInputs": sorted(set(rejected_inputs), key=str.casefold),
        "cognomens": cognomens,
        "appearanceMap": appearance_map,
        "specialNameRules": {"jesus": "Sorry, you cannot chose this name"},
    }
    serialized = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
    OUT.write_text("// Generated locally by generate_character_creator_data.py.\n"
                   "window.CHARACTER_CREATOR_DATA = " + serialized + ";\n", encoding="utf-8")
    GODOT_OUT.parent.mkdir(parents=True, exist_ok=True)
    godot_payload = dict(payload, normalizationMap=browser_normalization_map())
    GODOT_OUT.write_text(json.dumps(godot_payload, ensure_ascii=False, separators=(",", ":")) + "\n",
                        encoding="utf-8")
    print(f"Wrote {OUT} with {len(significant_names)} random names, "
          f"{len(saint_names)} recognized canonical names, and {len(alias_entries)} accepted aliases.")


if __name__ == "__main__":
    main()
