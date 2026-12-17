"""Merge reviewed patronage evidence into the 366-day calendar.

Run without flags for a report-only preview. Pass --apply to write the root
final CSV, the research source CSV, the source-linked patronage evidence file,
the application audit, and supplemental rows for candidates absent from the
consolidated source catalog.
"""

import argparse
import csv
import re
import unicodedata
from collections import defaultdict
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
RESEARCH = ROOT / "research"
CALENDAR = ROOT / "saints_calendar_by_day_366_FINAL.csv"
RESEARCH_CALENDAR = RESEARCH / "significant_saints_366_calendar.csv"
MASTER = ROOT / "saints_master_FINAL.csv"
SUBSET = ROOT / "male_saints_before_1500_FINAL.csv"
ALIASES = ROOT / "male_saint_name_aliases_FINAL.csv"
OUTPUT_EVIDENCE = ROOT / "patronage_evidence_FINAL.csv"
OUTPUT_AUDIT = ROOT / "patronage_assignment_audit_FINAL.csv"
OUTPUT_EXTERNAL = ROOT / "patronage_external_candidates_FINAL.csv"

FIRST_PASS = [
    RESEARCH / "patronage_review_jan_apr.csv",
    RESEARCH / "patronage_review_may_aug.csv",
    RESEARCH / "patronage_review_sep_dec.csv",
]
ADDENDA = [
    RESEARCH / "patronage_addendum_jan_apr.csv",
    RESEARCH / "patronage_review_may_aug_addendum.csv",
    RESEARCH / "patronage_review_sep_dec_addendum.csv",
    RESEARCH / "patronage_review_sep_dec_shortlist.csv",
]
EXTERNAL_CANDIDATE_FILES = [
    RESEARCH / "patronage_external_candidates_jan_apr.csv",
    RESEARCH / "patronage_external_candidates_may_aug.csv",
    RESEARCH / "patronage_external_candidates_sep_dec.csv",
    RESEARCH / "patronage_external_candidates_deep_jan_apr.csv",
    RESEARCH / "patronage_external_candidates_deep_may_aug.csv",
    RESEARCH / "patronage_external_candidates_deep_sep_dec.csv",
    RESEARCH / "patronage_external_candidates_deep2_jan_apr.csv",
    RESEARCH / "patronage_external_candidates_deep2_may_aug.csv",
    RESEARCH / "patronage_external_candidates_deep2_sep_dec.csv",
    RESEARCH / "patronage_external_candidates_deep3_global.csv",
    RESEARCH / "patronage_external_candidates_deep3_jan_apr.csv",
    RESEARCH / "patronage_external_candidates_deep3_may_aug.csv",
    RESEARCH / "patronage_external_candidates_deep3_sep_dec.csv",
    RESEARCH / "patronage_external_candidates_incremental.csv",
    RESEARCH / "patronage_external_candidates_batch3_feb.csv",
    RESEARCH / "patronage_external_candidates_batch3_july.csv",
    RESEARCH / "patronage_external_candidates_batch3_mar_apr.csv",
    RESEARCH / "patronage_external_candidates_batch3_jan.csv",
    RESEARCH / "patronage_external_candidates_batch3_sep_dec.csv",
    RESEARCH / "patronage_external_candidates_batch4_feb_mar_apr_jul.csv",
    RESEARCH / "patronage_external_candidates_deep4_feb_apr.csv",
    RESEARCH / "patronage_external_candidates_batch5_jul13_jul19.csv",
    RESEARCH / "patronage_external_candidates_batch6_oct_dec.csv",
]

FIELDS = [
    "patronage_source_type", "patronage_confidence", "patronage_research_status",
    "patronage_research_notes", "replaced_original_saint_id", "replaced_original_name",
]

# These are equivalent name families for uniqueness checks, even when spellings differ.
NAME_FAMILIES = [
    {"ulric", "ulrich", "uodalric", "odalric"},
    {"sava", "sabas", "sabbas"},
    {"juan", "john", "johannes", "yuhanna", "yohanan"},
    {"james", "jacob", "jacobus", "santiago", "tiago", "thiago"},
    {"anthony", "antony", "antonio", "antonius"},
    {"nicholas", "nicolas"},
    {"lawrence", "lorenzo", "laurence"},
]

EXTERNAL_ID_MAP = {
    "edward the confessor": "C223",
    "ildephonsus of toledo": "C396",
    "ildephonsus": "C396",
    "valerius of saragossa": "C1926",
    "heribert of cologne": "C3735",
    "joachim": "W972",
    "matthew the apostle": "BIB_MATTHEW",
    "matthew the apostle and evangelist": "BIB_MATTHEW",
}

# These C IDs were omitted from the source subset for missing or incorrect
# catalog fields. Their male identity and pre-1500 period are supported by the
# cited candidate sources, so preserve corrected display metadata on the
# curated calendar row without rewriting the original source catalog.
REVIEWED_CANDIDATE_DATA = {
    "C1961": {
        "canonical_name": "Victor",
        "display_name": "St. Victor of Braga",
        "gender": "male",
        "gender_evidence": "Archdiocese of Braga calendar identifies São Vítor as a male martyr; Wikipedia identifies him as a male martyr. The historical existence of the individual is debated.",
        "birth": "c. 3rd century",
        "death": "c. 300",
        "pre_1500_evidence": "Traditional 3rd-century martyr; identity and c. 300 death are source-supported, though historicity is debated.",
    },
    "C429": {
        "canonical_name": "Melanius",
        "display_name": "St. Melanius of Rennes",
        "gender": "male",
        "gender_evidence": "C429 is a male bishop of Rennes; diocesan and historical sources identify him as Melaine/Melanius. The source catalog's `Melanie` given-name spelling is erroneous for this male saint.",
        "birth": "",
        "death": "c. 530",
        "pre_1500_evidence": "Sixth-century bishop; source-supported death c. 530. The catalog entry omitted dates and is labeled with an erroneous given-name spelling.",
    },
    "C909": {
        "canonical_name": "Caedmon",
        "display_name": "St. Cædmon of Whitby",
        "gender": "male",
        "gender_evidence": "The catalog record identifies Caedmon as a man; Bede's account and independent Catholic hagiographic sources identify him as an Anglo-Saxon poet and monk.",
        "birth": "",
        "death": "c. 680",
        "pre_1500_evidence": "Died c. 680 according to the Catholic Online saint profile and Catholic Encyclopedia; clearly before 1500.",
    },
    "C321": {
        "canonical_name": "Sulpicius",
        "display_name": "St. Sulpicius the Pious of Bourges",
        "gender": "male",
        "gender_evidence": "The Catholic Online profile and ecclesiastical sources identify Sulpicius as a bishop of Bourges.",
        "birth": "",
        "death": "c. 647",
        "pre_1500_evidence": "Acta Sanctorum and the Diocese of Bourges place his death in the seventh century (traditionally 647); unquestionably before 1500.",
    },
    "C2358": {
        "canonical_name": "Torpes",
        "display_name": "St. Torpes of Pisa",
        "gender": "male",
        "gender_evidence": "Catholic Online and the official cities of Pisa and Saint-Tropez identify Torpes/Torpè as a male martyr; gender is missing from the source catalog record.",
        "birth": "",
        "pre_1500_evidence": "The catalog and municipal sources place the martyrdom in the first century (with a traditional date in 65 or 68); before 1500.",
    },
    "EXT-ALBERT-OF-BUTRIO": {
        "canonical_name": "Albert",
        "display_name": "St. Albert of Butrio",
        "gender": "male",
        "gender_evidence": "Santi e Beati identifies Albert as an abbot and hermit.",
        "birth": "c. 1030",
        "death": "early 12th century",
        "pre_1500_evidence": "Santi e Beati dates Albert to the 11th/early 12th century.",
        "description": "Abbot and hermit; founded and led the Hermitage of Butrio. Biographical details are fragmentary and partly traditional.",
    },
    "EXT-MAURUS-OF-POREC": {
        "canonical_name": "Maurus",
        "display_name": "St. Maurus of Poreč",
        "gender": "male",
        "gender_evidence": "The Poreč–Pula diocesan publication identifies Maurus as a bishop and martyr.",
        "birth": "3rd century",
        "death": "c. 304",
        "pre_1500_evidence": "The diocesan publication places Maurus in the 3rd century and gives his martyrdom around 304; his precise historical identity is uncertain.",
        "description": "Early bishop and martyr of Poreč; the diocesan historical account notes medieval confusion with an identically named African monk.",
    },
    "EXT-JAMES-OF-MARCHES": {
        "canonical_name": "James",
        "display_name": "St. James of the Marches",
        "gender": "male",
        "gender_evidence": "The Governorate of Vatican City State identifies James as a Franciscan priest and preacher.",
        "birth": "1393",
        "death": "1476",
        "pre_1500_evidence": "Vatican State gives his birth as 1393 and death as November 28, 1476.",
        "description": "Franciscan priest, preacher, and diplomat; promoted peace between Italian cities and founded Monti di Pietà. The Governorate of Vatican City State gives his life dates as 1393–1476.",
    },
    "C3226": {
        "canonical_name": "Eulogius",
        "display_name": "St. Eulogius of Córdoba",
        "gender": "male",
        "gender_evidence": "Catholic Online identifies Eulogius as a priest; the Archdiocese of Baltimore identifies him as a priest and martyr of Córdoba.",
        "birth": "",
        "death": "859",
        "pre_1500_evidence": "The Archdiocese of Baltimore and Catholic Online give his death as 859, establishing that he lived before 1500.",
    },
    "C6040": {
        "canonical_name": "Conon",
        "display_name": "St. Conon of Naso",
        "gender": "male",
        "gender_evidence": "Catholic Online and the local parish identify Conon as a Basilian monk; the Municipality of Naso names him as its patron.",
        "birth": "1139",
        "death": "1236",
        "pre_1500_evidence": "Catholic Online and local Naso sources give his dates as 1139–1236.",
    },
    "C2918": {
        "canonical_name": "Dogfan",
        "display_name": "St. Dogfan (Doewan)",
        "gender": "male",
        "gender_evidence": "Catholic Online identifies Dogfan as a Welsh martyr; the History of Wales profile, citing Lives of the British Saints, identifies him as a male son of Brychan. The source catalog's gender field is blank.",
        "birth": "5th century (traditional; uncertain)",
        "death": "5th century (traditional; uncertain)",
        "pre_1500_evidence": "The catalog and Welsh hagiographic tradition place Dogfan in the 5th century; exact dates and historicity are uncertain, but the traditional period is well before 1500.",
        "source_name_variants": "Doewan; Dogwan; Doewon; Doefon; Dwywan; Dwywon",
    },
    "C5132": {
        "canonical_name": "Minias",
        "display_name": "St. Minias of Florence (San Miniato)",
        "gender": "male",
        "gender_evidence": "The Diocese of San Miniato identifies him as a male martyr of Florence; the source catalog's gender field is blank.",
        "birth": "",
        "death": "250 (traditional; uncertain)",
        "pre_1500_evidence": "The Diocese of San Miniato gives the traditional martyrdom in 250 and cautions that the hagiography is legendary; in any case this is pre-1500.",
        "source_name_variants": "Miniato",
    },
}
REVIEWED_MALE_PRE1500_EXCEPTIONS = set(REVIEWED_CANDIDATE_DATA)

# Source-catalog text can describe an invocation or relic procession without
# establishing a patronage. Exclude these raw narrative snippets from the
# Patron Saint Of field unless later reviewed evidence states an actual patronage.
EXCLUDED_PATRONAGE_RECORDS = {
    "C1485": "Catalog text describes procession of Aphrodisius's relics during drought or plague, not an established patronage; no patronage claim is entered.",
}


def read_csv(path):
    if not path.is_file():
        return []
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def write_csv(path, rows, fields):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8-sig", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def clean(value):
    value = str(value or "").strip()
    return "" if value.casefold() in {"n/a", "na", "unknown", "none", "null"} else value


def fold(value):
    value = unicodedata.normalize("NFKD", str(value or ""))
    value = "".join(ch for ch in value if not unicodedata.combining(ch))
    return re.sub(r"[^a-z0-9]+", " ", value.casefold()).strip()


def canonical_name(value):
    value = clean(value)
    value = re.sub(r"^(?:st\.?|saint|bl\.?|blessed|pope|bishop)\s+", "", value, flags=re.I)
    value = value.split(" (", 1)[0].strip()
    value = re.split(r"\s+(?:of|the)\s+", value, maxsplit=1, flags=re.I)[0]
    return value.strip(" .,;:()")


def family_key(name, alias_to_key):
    simple = fold(canonical_name(name)).replace(" ", "")
    if not simple:
        return ""
    if simple in alias_to_key:
        simple = alias_to_key[simple]
    for group in NAME_FAMILIES:
        folded = {fold(item).replace(" ", "") for item in group}
        if simple in folded:
            return min(folded)
    return simple


def urls(value):
    return "; ".join(dict.fromkeys(
        item.strip() for item in re.split(r"\s*;\s*", str(value or ""))
        if item.strip().startswith("https://")
    ))


def source_rank(source_type, confidence):
    source = str(source_type or "").casefold()
    confidence = str(confidence or "").casefold()
    rank = 1
    if "wikipedia" in source or any(term in source for term in ("diocese", "archdiocese", "official", "vatican", "city source")):
        rank = 4
    elif any(term in source for term in ("catholic", "catalog", "encyclopedia", "reference")):
        rank = 3
    if confidence in {"high", "very high"}:
        rank += 1
    if confidence == "low":
        rank -= 1
    return rank


def candidate_preference_rank(candidate):
    """Use source quality first, then prefer wider documented cult reach in name collisions."""
    rank = source_rank(candidate["source_type"], candidate["confidence"])
    patronage = fold(candidate["patronage"])
    if any(term in patronage for term in ("city patron", "civic patron", "diocese", "archdiocese", "kingdom", "region")):
        rank += 2
    elif any(term in patronage for term in ("city", "province", "country", "nation")):
        rank += 1
    if any(term in patronage for term in ("parish", "chapel", "local church")):
        rank -= 1
    if "invocation" in patronage or patronage.startswith("against "):
        rank -= 1
    return rank


MONTH_NAMES = {
    "january": 1, "february": 2, "march": 3, "april": 4, "may": 5,
    "june": 6, "july": 7, "august": 8, "september": 9,
    "october": 10, "november": 11, "december": 12,
}


def feast_matches(feast_value, calendar_day):
    month_text, day_text = calendar_day.rsplit(" ", 1)
    target = (MONTH_NAMES[month_text.casefold()], int(day_text))
    text = str(feast_value or "")
    for month, number in MONTH_NAMES.items():
        for match in re.finditer(rf"\b{month}\.?\s+(\d{{1,2}})\b", text, flags=re.I):
            if (number, int(match.group(1))) == target:
                return True
    return False


def load_name_aliases(master_by_id, calendar_rows):
    target_keys = {r["primary_saint_id"]: family_key(r["canonical_name"], {}) for r in calendar_rows}
    for saint_id, row in master_by_id.items():
        target_keys.setdefault(saint_id, family_key(row.get("given_name") or row.get("name"), {}))
    alias_to_key = {}
    for row in read_csv(ALIASES):
        alias = fold(row.get("input_form", "")).replace(" ", "")
        target = row.get("target_saint_id", "")
        if alias and target in target_keys and row.get("decision", "").casefold().startswith("accept"):
            alias_to_key[alias] = target_keys[target]
    return alias_to_key


def add_claim(claims, saint_id, value, source_url, source_type, confidence, notes):
    # Exclude only the raw catalog narrative for Aphrodisius. Its separate,
    # reviewed local-source patronage claim is valid and must survive reruns.
    if saint_id in EXCLUDED_PATRONAGE_RECORDS and clean(source_type).casefold().startswith("source catalog"):
        return
    value = clean(value)
    if not saint_id or not value or not urls(source_url):
        return
    if value.casefold().startswith(("no patronage", "not established", "not verified", "unresolved")):
        return
    candidate = {
        "patron_of": value,
        "source_url": urls(source_url),
        "source_type": clean(source_type) or "Reviewed source",
        "confidence": clean(confidence) or "medium",
        "notes": clean(notes),
        "rank": source_rank(source_type, confidence),
    }
    existing = claims.get(saint_id)
    if not existing:
        claims[saint_id] = candidate
    elif fold(existing["patron_of"]) == fold(value):
        existing["source_url"] = urls(existing["source_url"] + "; " + candidate["source_url"])
        existing["source_type"] = "; ".join(dict.fromkeys([existing["source_type"], candidate["source_type"]]))
        existing["notes"] = "; ".join(dict.fromkeys(x for x in [existing["notes"], candidate["notes"]] if x))
        if candidate["rank"] > existing["rank"]:
            existing["confidence"] = candidate["confidence"]
            existing["rank"] = candidate["rank"]
    elif candidate["rank"] > existing["rank"]:
        candidate["notes"] = "; ".join(x for x in [candidate["notes"], f"Replaces conflicting lower-ranked claim: {existing['patron_of']}"] if x)
        claims[saint_id] = candidate
    else:
        existing["notes"] = "; ".join(x for x in [existing["notes"], f"Alternative source claim not selected: {value}"] if x)


def parse_first_pass_claim(row, claims):
    if row.get("decision", "").casefold() != "keep":
        return
    value = clean(row.get("current_patronage"))
    if not value:
        value = clean(row.get("research_result"))
        value = re.sub(r"^Supported patronage:\s*", "", value, flags=re.I)
    add_claim(
        claims, row.get("current_id", ""), value,
        row.get("evidence_source_url") or row.get("current_patronage_source"),
        row.get("evidence_source_type"), row.get("confidence"), row.get("notes"),
    )


def parse_addendum_claims(claims):
    for path in ADDENDA:
        for row in read_csv(path):
            if row.get("record_type") == "current_review":
                saint_id = row.get("current_id", "")
                value = row.get("patronage", "")
                if value:
                    add_claim(claims, saint_id, value, row.get("patronage_source_url"), row.get("source_type"), "high", row.get("notes"))
            elif row.get("current_research_status") == "current_patronage_supported":
                add_claim(claims, row.get("current_id", ""), row.get("confirmed_patronage"), row.get("confirmed_patronage_source_url"), row.get("evidence_source_type"), row.get("confidence"), row.get("notes"))
            elif row.get("confirmed_current_patronage"):
                add_claim(claims, row.get("current_id", ""), row.get("confirmed_current_patronage"), row.get("confirmed_current_source"), "Wikipedia or diocesan source", "high", row.get("notes"))
            elif row.get("decision", "").casefold() == "keep":
                value = clean(row.get("current_patronage"))
                value = re.sub(r"^Supported patronage:\s*", "", value, flags=re.I)
                add_claim(claims, row.get("current_id", ""), value, row.get("evidence_source_url") or row.get("current_patronage_source"), row.get("evidence_source_type"), row.get("confidence"), row.get("notes"))


def candidate_from_fields(day, name, saint_id, patronage, identity_url, patron_url,
                          source_type, confidence, notes, master_by_id, subset_by_id,
                          alias_to_key, status=""):
    name = clean(name)
    saint_id = clean(saint_id)
    patronage = clean(patronage)
    if not day or not name or not patronage:
        return None
    # A calendar slot names one individual. Joint feasts stay in the research
    # record, but are not accepted as a two-person replacement.
    if re.search(r"\b(?:and|with|companions)\b|&", name, flags=re.I):
        return None
    if status and status.casefold().startswith("blocked"):
        return None
    if "not established" in patronage.casefold() or "not independently supported" in patronage.casefold():
        return None

    lookup_key = fold(name)
    if saint_id not in master_by_id and lookup_key in EXTERNAL_ID_MAP:
        saint_id = EXTERNAL_ID_MAP[lookup_key]
    record = master_by_id.get(saint_id, {})
    if record:
        reviewed = REVIEWED_CANDIDATE_DATA.get(saint_id, {})
        given = reviewed.get("canonical_name") or clean(record.get("given_name")) or canonical_name(name)
        display = reviewed.get("display_name") or clean(record.get("name")) or name
        # A local Catholic record is eligible only when it is in the audited male pre-1500 subset.
        # Existing W/BIB records may use separately reviewed male/date evidence in their addendum.
        trusted_review = bool(status and not status.casefold().startswith("blocked"))
        if (saint_id.startswith("C") and saint_id not in subset_by_id
                and saint_id not in REVIEWED_MALE_PRE1500_EXCEPTIONS and not trusted_review):
            return None
        if saint_id.startswith("W") and saint_id not in subset_by_id:
            if clean(record.get("birth_before_1500_evidence")) == "" and not trusted_review:
                return None
        if saint_id.startswith("BIB_"):
            given = canonical_name(name)
        catalog_url = clean(record.get("catholic_url"))
        if not patron_url and clean(record.get("patron_raw")) and clean(record.get("patron_raw")).casefold() != "n/a":
            patron_url = catalog_url
    else:
        given = canonical_name(name)
        display = name if name.casefold().startswith(("st.", "saint", "bl.")) else f"St. {name}"
        if not saint_id:
            slug = re.sub(r"[^A-Z0-9]+", "_", fold(name).upper()).strip("_")
            saint_id = "R_" + (slug or "SUPPLEMENTAL")
    key = family_key(given, alias_to_key)
    identity_url = urls(identity_url) or clean(record.get("catholic_url"))
    patron_url = urls(patron_url) or identity_url
    if not key or not patron_url or not identity_url:
        return None
    source_urls = urls(patron_url + "; " + identity_url)
    candidate = {
        "calendar_day": day,
        "canonical_name": given,
        "name_key": key,
        "saint_id": saint_id,
        "saint_name": display,
        "patronage": patronage,
        "identity_source_url": identity_url,
        "patronage_source_url": patron_url,
        "source_urls": source_urls,
        "source_type": clean(source_type) or "Wikipedia / direct source",
        "confidence": clean(confidence) or "medium",
        "notes": clean(notes),
        "record": record,
    }
    return candidate


def gather_candidates(master_by_id, subset_by_id, alias_to_key):
    candidates = []

    def add(day, name, saint_id, patron, id_url, patron_url, source_type, confidence, notes, status=""):
        candidate = candidate_from_fields(day, name, saint_id, patron, id_url, patron_url, source_type, confidence, notes, master_by_id, subset_by_id, alias_to_key, status)
        if candidate:
            candidates.append(candidate)

    for path in FIRST_PASS:
        for row in read_csv(path):
            if row.get("decision", "").casefold() not in {"replace", "swap_candidate"}:
                continue
            add(row.get("calendar_day"), row.get("replacement_name"), row.get("replacement_id"),
                row.get("replacement_patronage"), row.get("replacement_source_url"),
                row.get("replacement_source_url"), row.get("evidence_source_type"),
                row.get("confidence"), row.get("notes"))

    # Enumerate every remaining exact-date male pre-1500 record with an explicit
    # source-catalog patronage field, rather than relying only on the first-pass
    # candidate shortlist.
    for record in subset_by_id.values():
        patron = clean(record.get("patron_raw"))
        if not patron or patron.casefold() == "n/a":
            continue
        patron = re.sub(r"^of\s+", "", patron, flags=re.I)
        for day in {row["calendar_day"] for row in read_csv(CALENDAR) if feast_matches(record.get("catholic_feast_raw"), row["calendar_day"])}:
            add(day, record.get("name"), record.get("saint_id"), patron,
                record.get("catholic_url"), record.get("catholic_url"),
                "Source catalog patronage and feast fields", "medium",
                "The audited male pre-1500 record has a non-empty patronage field and this exact feast date.")

    for path in ADDENDA:
        for row in read_csv(path):
            if row.get("record_type") == "same_day_candidate":
                add(row.get("calendar_day"), row.get("saint_or_candidate_name"), row.get("saint_or_candidate_id"),
                    row.get("patronage"), row.get("identity_or_feast_source_url"), row.get("patronage_source_url"),
                    row.get("source_type"), "high", row.get("notes"), row.get("candidate_status"))
            elif row.get("replacement_name") and row.get("replacement_patronage"):
                add(row.get("calendar_day"), row.get("replacement_name"), row.get("replacement_id"),
                    row.get("replacement_patronage"), row.get("replacement_source_url") or row.get("replacement_identity_feast_source_url") or row.get("replacement_evidence_source_url"),
                    row.get("replacement_source_url") or row.get("replacement_patronage_source_url") or row.get("replacement_patronage_source") or row.get("replacement_evidence_source_url"),
                    row.get("evidence_source_type") or row.get("replacement_evidence_source_type"),
                    row.get("confidence"), row.get("notes"),
                    row.get("candidate_status") or row.get("second_pass_status") or row.get("current_research_status") or row.get("first_name_collision_check", ""))
            elif row.get("replacement_name") and row.get("confirmed_patronage"):
                add(row.get("calendar_day"), row.get("replacement_name"), row.get("replacement_id"),
                    row.get("replacement_patronage"), row.get("replacement_source_url") or row.get("replacement_identity_feast_source_url"),
                    row.get("replacement_evidence_source_url") or row.get("replacement_patronage_source_url"),
                    row.get("replacement_evidence_source_type"), "high", row.get("notes"), row.get("current_research_status", ""))
            elif row.get("replacement_name") and row.get("confirmed_current_patronage"):
                add(row.get("calendar_day"), row.get("replacement_name"), row.get("replacement_id"),
                    row.get("replacement_patronage"), row.get("replacement_identity_feast_source_url"),
                    row.get("replacement_patronage_source"), "Wikipedia / diocesan source", "high", row.get("notes"), row.get("first_name_collision_check", ""))

    for path in EXTERNAL_CANDIDATE_FILES:
        for row in read_csv(path):
            if not row.get("candidate_name"):
                continue
            source_type = row.get("source_type", "")
            add(row.get("calendar_day"), row.get("candidate_name"), row.get("candidate_id"),
                row.get("patron_of"), row.get("identity_feast_source_url"),
                row.get("patronage_source_url"), source_type, row.get("confidence"),
                row.get("notes"))

    # Keep one best source record per day/name/person, while retaining alternative source links.
    best = {}
    for candidate in candidates:
        key = (candidate["calendar_day"], candidate["name_key"], candidate["saint_id"])
        old = best.get(key)
        if not old or candidate_preference_rank(candidate) > candidate_preference_rank(old):
            best[key] = candidate
        elif old:
            old["source_urls"] = urls(old["source_urls"] + "; " + candidate["source_urls"])
            old["notes"] = "; ".join(dict.fromkeys(x for x in [old["notes"], candidate["notes"]] if x))
    return list(best.values())


def match_candidates(rows, candidates):
    row_by_day = {row["calendar_day"]: row for row in rows}
    fixed_names = {family_key(row["canonical_name"], {}) for row in rows if clean(row.get("patron_of"))}
    all_names = {family_key(row["canonical_name"], {}) for row in rows}
    all_ids_by_day = {row["calendar_day"]: row["primary_saint_id"] for row in rows}
    choices = defaultdict(dict)
    blocked = defaultdict(list)
    for candidate in candidates:
        day = candidate["calendar_day"]
        row = row_by_day.get(day)
        if not row or clean(row.get("patron_of")):
            continue
        current_key = family_key(row["canonical_name"], {})
        current_id = row["primary_saint_id"]
        if candidate["name_key"] in fixed_names:
            # Same-day identity replacement is allowed only if it preserves that same unique name.
            if candidate["name_key"] != current_key or candidate["saint_id"] == current_id:
                blocked[day].append(f"blocked: candidate name already has sourced patronage elsewhere ({candidate['canonical_name']})")
                continue
        if candidate["name_key"] in all_names and candidate["name_key"] != current_key:
            blocked[day].append(f"blocked: candidate would duplicate a roster name ({candidate['canonical_name']})")
            continue
        other_id_days = [other_day for other_day, saint_id in all_ids_by_day.items() if saint_id == candidate["saint_id"] and other_day != day]
        if other_id_days:
            blocked[day].append(f"blocked: saint record already used on {', '.join(other_id_days)}")
            continue
        old = choices[day].get(candidate["name_key"])
        if not old or candidate_preference_rank(candidate) > candidate_preference_rank(old):
            choices[day][candidate["name_key"]] = candidate

    # Maximum-cardinality matching across unsupported dates and candidate name families.
    name_to_day = {}

    def assign(day, seen):
        options = sorted(choices[day].items(), key=lambda item: (-candidate_preference_rank(item[1]), item[0]))
        for name_key, candidate in options:
            if name_key in seen:
                continue
            seen.add(name_key)
            if name_key not in name_to_day or assign(name_to_day[name_key][0], seen):
                name_to_day[name_key] = (day, candidate)
                return True
        return False

    days = sorted(choices, key=lambda day: (len(choices[day]), day))
    for day in days:
        assign(day, set())
    selected = {day: candidate for day, candidate in name_to_day.values()}
    return selected, blocked, choices


def apply_candidate(row, candidate):
    record = candidate["record"]
    previous_id = row["primary_saint_id"]
    previous_name = row["primary_saint_name"]
    if candidate["saint_id"] == previous_id:
        row["patron_of"] = candidate["patronage"]
        row["patronage_source_url"] = candidate["patronage_source_url"]
        row["patronage_source_type"] = candidate["source_type"]
        row["patronage_confidence"] = candidate["confidence"]
        row["patronage_research_status"] = "supported_current_saint"
        row["patronage_research_notes"] = candidate["notes"] or "Identity-specific patronage verified in a cited source."
        row["feast_assignment_source_url"] = candidate["identity_source_url"]
        row["feast_assignment_source_type"] = candidate["source_type"]
        row["selection_method"] = "Current saint with source-backed patronage"
        return
    row["replaced_original_saint_id"] = previous_id
    row["replaced_original_name"] = previous_name
    row["primary_saint_id"] = candidate["saint_id"]
    row["canonical_name"] = candidate["canonical_name"]
    row["normalized_name_key"] = candidate["name_key"]
    row["primary_saint_name"] = candidate["saint_name"]
    # Variants belong to the previous identity; retaining them would falsely
    # attach aliases (e.g. Santiago/Tiago) to an unrelated replacement.
    reviewed = REVIEWED_CANDIDATE_DATA.get(candidate["saint_id"], {})
    row["source_name_variants"] = reviewed.get("source_name_variants", "")
    row["record_status"] = clean(record.get("status")) or "saint"
    row["gender"] = reviewed.get("gender") or clean(record.get("gender")) or "male"
    row["gender_evidence"] = reviewed.get("gender_evidence") or clean(record.get("gender_evidence")) or "Wikipedia / Catholic identity source"
    row["pre_1500_evidence"] = reviewed.get("pre_1500_evidence") or clean(record.get("birth_before_1500_evidence")) or "Sourced historical dates before 1500"
    row["birth"] = reviewed.get("birth", clean(record.get("birth_raw")))
    row["death"] = reviewed.get("death", clean(record.get("death_raw")))
    row["description"] = reviewed.get("description") or clean(record.get("description")) or f"Supplemental same-day replacement. Patronage and feast sources: {candidate['source_urls']}"
    row["catalog_feast_day"] = clean(record.get("catholic_feast_raw"))
    row["catalog_record_url"] = clean(record.get("catholic_url"))
    row["feast_day_assignment"] = candidate["calendar_day"]
    row["feast_assignment_source_type"] = candidate["source_type"]
    row["feast_assignment_source_url"] = candidate["identity_source_url"]
    row["patron_of"] = candidate["patronage"]
    row["patronage_source_url"] = candidate["patronage_source_url"]
    row["patronage_source_type"] = candidate["source_type"]
    row["patronage_confidence"] = candidate["confidence"]
    row["patronage_research_status"] = "replaced_with_same_day_supported_saint"
    row["patronage_research_notes"] = candidate["notes"]
    note = f"Replaced {previous_name} after no sourced patronage was established; the replacement has a source-backed patronage on this calendar day."
    row["assignment_notes"] = "; ".join(dict.fromkeys(x for x in [clean(row.get("assignment_notes")), note, candidate["notes"]] if x))
    row["selection_method"] = "Patronage-supported same-day replacement"


def build(args):
    rows = read_csv(CALENDAR)
    master_rows = read_csv(MASTER)
    subset_rows = read_csv(SUBSET)
    if len(rows) != 366:
        raise ValueError(f"Expected 366 calendar rows, found {len(rows)}")
    master_by_id = {row["saint_id"]: row for row in master_rows}
    subset_by_id = {row["saint_id"]: row for row in subset_rows}
    alias_to_key = load_name_aliases(master_by_id, rows)

    # Use one canonical source claim per selected person, retaining corroborating source links.
    claims = {}
    for row in rows:
        if clean(row.get("patron_of")):
            add_claim(
                claims, row["primary_saint_id"], row["patron_of"], row.get("patronage_source_url"),
                row.get("patronage_source_type") or "Source catalog patronage field",
                row.get("patronage_confidence") or "medium",
                row.get("patronage_research_notes") or "Existing source-catalog patronage retained.",
            )
        # A selected replacement already has reviewed identity/date/patronage
        # evidence in the calendar row. Re-importing its raw catalog text can
        # overwrite the curated claim or make reruns change the assignment.
        if clean(row.get("replaced_original_saint_id")):
            continue
        master = master_by_id.get(row["primary_saint_id"], {})
        raw_patronage = clean(master.get("patron_raw"))
        if raw_patronage and raw_patronage.casefold() != "n/a" and clean(master.get("catholic_url")):
            raw_patronage = re.sub(r"^of\s+", "", raw_patronage, flags=re.I)
            add_claim(claims, row["primary_saint_id"], raw_patronage, master.get("catholic_url"), "Source catalog patronage field", "medium", "Patronage taken directly from this saint's own catalog record.")
    for path in FIRST_PASS:
        for review in read_csv(path):
            parse_first_pass_claim(review, claims)
    parse_addendum_claims(claims)

    # Ensure all exact name-family comparisons use accepted aliases as well.
    for row in rows:
        for field in FIELDS:
            row.setdefault(field, "")
        claim = claims.get(row["primary_saint_id"])
        if claim:
            row["patron_of"] = claim["patron_of"]
            row["patronage_source_url"] = claim["source_url"]
            row["patronage_source_type"] = claim["source_type"]
            row["patronage_confidence"] = claim["confidence"]
            replaced = bool(clean(row.get("replaced_original_saint_id")))
            row["patronage_research_status"] = (
                "replaced_with_same_day_supported_saint" if replaced else "supported_current_saint"
            )
            if not replaced or not clean(row.get("patronage_research_notes")):
                row["patronage_research_notes"] = claim["notes"]
        else:
            row["patron_of"] = ""
            row["patronage_source_url"] = ""
            row["patronage_source_type"] = ""
            row["patronage_confidence"] = ""
            row["patronage_research_status"] = "unresolved_after_source_review"
            row["patronage_research_notes"] = EXCLUDED_PATRONAGE_RECORDS.get(
                row["primary_saint_id"],
                "No identity-specific patronage or no-collision same-day replacement was verified in the reviewed sources.",
            )

    candidates = gather_candidates(master_by_id, subset_by_id, alias_to_key)
    selected, blocked, choices = match_candidates(rows, candidates)
    for row in rows:
        candidate = selected.get(row["calendar_day"])
        if candidate:
            apply_candidate(row, candidate)
        elif not clean(row.get("patron_of")):
            row["patronage_research_notes"] += (" " + "; ".join(dict.fromkeys(blocked.get(row["calendar_day"], []))) if blocked.get(row["calendar_day"]) else "")

    # Preserve exact one-person/name/day constraints and the requested pinned names.
    assert len(rows) == 366
    assert len({row["calendar_day"] for row in rows}) == 366
    assert len({row["normalized_name_key"] for row in rows}) == 366
    assert len({row["primary_saint_id"] for row in rows}) == 366
    john_key = family_key("John", alias_to_key)
    thomas_key = family_key("Thomas", alias_to_key)
    jesus_key = family_key("Jesus", alias_to_key)
    assert [row["primary_saint_id"] for row in rows if family_key(row["canonical_name"], alias_to_key) == john_key] == ["C67"]
    assert [row["primary_saint_id"] for row in rows if family_key(row["canonical_name"], alias_to_key) == thomas_key] == ["C2530"]
    assert not any(family_key(row["canonical_name"], alias_to_key) == jesus_key for row in rows)

    audit = []
    evidence = []
    external = []
    for row in rows:
        audit.append({
            "calendar_day": row["calendar_day"],
            "action": row["patronage_research_status"],
            "saint_id": row["primary_saint_id"],
            "canonical_name": row["canonical_name"],
            "patron_of": row["patron_of"],
            "source_url": row["patronage_source_url"],
            "source_type": row["patronage_source_type"],
            "confidence": row["patronage_confidence"],
            "replaced_saint_id": row["replaced_original_saint_id"],
            "replaced_saint_name": row["replaced_original_name"],
            "notes": row["patronage_research_notes"],
        })
        if clean(row.get("patron_of")):
            evidence.append({
                "calendar_day": row["calendar_day"],
                "primary_saint_id": row["primary_saint_id"],
                "canonical_name": row["canonical_name"],
                "primary_saint_name": row["primary_saint_name"],
                "patron_of": row["patron_of"],
                "source_url": row["patronage_source_url"],
                "source_type": row["patronage_source_type"],
                "confidence": row["patronage_confidence"],
                "research_status": row["patronage_research_status"],
                "feast_source_url": row["feast_assignment_source_url"],
                "source_notes": row["patronage_research_notes"],
            })
        if row["primary_saint_id"].startswith(("R_", "EXT-")):
            external.append({
                "saint_id": row["primary_saint_id"],
                "canonical_name": row["canonical_name"],
                "display_name": row["primary_saint_name"],
                "calendar_day": row["calendar_day"],
                "birth": row["birth"],
                "death": row["death"],
                "description": row["description"],
                "patron_of": row["patron_of"],
                "identity_source_url": row["feast_assignment_source_url"],
                "patronage_source_url": row["patronage_source_url"],
                "notes": row["patronage_research_notes"],
            })

    counts = defaultdict(int)
    for row in rows:
        counts[row["patronage_research_status"]] += 1
    print(f"Calendar rows: {len(rows)}; patronages: {len(evidence)}; replacements: {counts['replaced_with_same_day_supported_saint']}; unresolved: {counts['unresolved_after_source_review']}")
    print(f"Review candidates: {len(candidates)}; selected no-collision replacements: {len(selected)}")
    if args.list_unresolved:
        unresolved = [row for row in rows if not clean(row.get("patron_of"))]
        print("Unresolved days by current name:")
        for row in unresolved:
            print(f"{row['calendar_day']}: {row['canonical_name']}")
    if args.apply:
        fields = list(rows[0])
        for field in FIELDS:
            if field not in fields:
                fields.append(field)
        write_csv(CALENDAR, rows, fields)
        write_csv(RESEARCH_CALENDAR, rows, fields)
        write_csv(OUTPUT_EVIDENCE, evidence, list(evidence[0]) if evidence else ["calendar_day", "primary_saint_id", "canonical_name", "primary_saint_name", "patron_of", "source_url", "source_type", "confidence", "research_status", "feast_source_url", "source_notes"])
        write_csv(OUTPUT_AUDIT, audit, list(audit[0]))
        write_csv(OUTPUT_EXTERNAL, external, list(external[0]) if external else ["saint_id", "canonical_name", "display_name", "calendar_day", "birth", "death", "description", "patron_of", "identity_source_url", "patronage_source_url", "notes"])
        print(f"Wrote {CALENDAR}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--apply", action="store_true", help="write final datasets; without this flag only print counts")
    parser.add_argument("--list-unresolved", action="store_true", help="print unresolved calendar days grouped by month")
    build(parser.parse_args())


if __name__ == "__main__":
    main()
