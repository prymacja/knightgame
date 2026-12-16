"""Apply the approved character-creator cognomen categories and roll rules."""

import csv
from pathlib import Path


PATH = Path(__file__).with_name("cognomens_categorized.csv")

# Only portrait controls represented in the current creator can unlock a feature cognomen.
APPEARANCE_TRIGGERS = {
    "The African": "Dark skin tone",
    "The Ethiopian": "Dark skin tone",
    "The Moor": "Dark skin tone",
    "The Pale": "Light skin tone",
    "The Arab": "Medium skin tone (user-requested game mapping)",
    "The Mede": "Medium skin tone (user-requested game mapping)",
    "The Swarthy": "Medium skin tone",
    "The Dark": "Medium skin tone or dark hair",
    "The Black": "Dark skin tone",
    "of Ham": "Dark skin tone (user-requested game mapping)",
    "The Bald": "Bald hairstyle",
    "The Fair": "Blonde hair",
    "The Gray-Haired": "Gray hair",
    "The Gray": "Gray or white hair",
    "The White": "Gray or white hair",
    "The Old": "Gray or white hair",
    "The Wise": "Gray or white hair",
    "The Elder": "Gray or white hair",
    "The Storied": "Gray or white hair",
    "The Weathered": "Gray or white hair",
    "Red-Haired": "Red hair",
    "The Red-Haired": "Red hair",
    "Redbeard": "Red beard with red hair selected",
    "Blackbeard": "Dark beard with dark hair selected",
    "Greybeard": "Gray beard with gray hair selected",
    "Graybeard": "Gray beard with gray hair selected",
    "The Graybeard": "Gray beard with gray hair selected",
    "Whitebeard": "White beard with white hair selected",
}
APPEARANCE_SOURCES = {
    "The African": "Speculum study of Trecento Venetian art",
    "The Ethiopian": "Palladius, Lausiac History, ch. 19; Speculum study of Trecento Venetian art",
    "The Moor": "Church History study of medieval Iberian chronicles; Speculum study of Trecento Venetian art",
    "The Arab": "Character-creator design mapping; early medieval byname scholarship",
    "The Mede": "Character-creator design mapping; early medieval byname scholarship",
    "The Swarthy": "Character-creator complexion mapping; early medieval byname scholarship",
    "The Black": "Character-creator design mapping; medieval complexion scholarship",
    "of Ham": "Character-creator design mapping; scholarship on Ham traditions and skin color",
    "The Gray": "Character-creator gray/white hair design mapping",
    "The White": "Character-creator gray/white hair design mapping",
    "The Old": "Character-creator gray/white hair design mapping",
    "The Elder": "Character-creator gray/white hair design mapping",
    "The Storied": "Character-creator gray/white hair design mapping",
    "The Weathered": "Character-creator gray/white hair design mapping",
    "Redbeard": "Character-creator beard design mapping",
    "Blackbeard": "Character-creator beard design mapping",
    "Greybeard": "Character-creator beard design mapping",
    "Graybeard": "Character-creator beard design mapping",
    "The Graybeard": "Character-creator beard design mapping",
    "Whitebeard": "Character-creator beard design mapping",
    "The Dark": "Character-creator skin-tone and hair-color design mapping",
    "The Fair": "Character-creator hair-color design mapping",
    "The Gray-Haired": "Character-creator hair-color design mapping",
}

TONSURE_UNLOCKS = {
    "The Pious": "Tonsure unlocks this conditional starting cognomen in the preview; later game reputation can still change.",
    "The Just": "Tonsure unlocks this conditional starting cognomen in the preview; later game reputation can still change.",
    "The Monk": "Tonsure unlocks this conditional monastic-status cognomen in the preview.",
    "The Orant": "Tonsure unlocks this conditional prayer-associated cognomen in the preview.",
}

# These describe disposition or temperament without making a moral verdict.
# In a medieval setting, “gay” is used in its historical English sense:
# cheerful/merry, and sometimes bright or showy.
GENERIC_TEMPERAMENT = {
    "The Quiet": "A descriptive temperament byname, without a moral judgment; suitable for the generic random pool.",
    "The Restless": "A descriptive temperament byname, without a moral judgment; suitable for the generic random pool.",
    "The Wild": "A descriptive temperament byname, without a moral judgment; suitable for the generic random pool.",
}
MEDIEVAL_GENERIC_SENSES = {
    "The Gay": (
        "Medieval English sense: merry or cheerful, sometimes bright or showy. "
        "A generic descriptive epithet."
    ),
}

# Body shape, facial traits, mobility, and grooming details have no matching
# portrait controls. Keep the names in the catalog but require manual choice.
MANUAL_GENERIC = {
    "Broad-Back": "Depends on body build, which the portrait does not currently select.",
    "Graybeard": "Depends on facial hair or age styling, which the portrait does not currently select.",
    "Long-Nose": "Depends on a facial feature that the portrait does not currently select.",
    "One-Eyed": "Depends on an eye or facial feature that the portrait does not currently select.",
    "The Broad": "Depends on body build, which the portrait does not currently select.",
    "The Braced": "The intended meaning is unclear, and the portrait has no matching stance control.",
    "The Cross-Eyed": "Depends on an eye or facial feature that the portrait does not currently select.",
    "The Fat": "Depends on body build, which the portrait does not currently select.",
    "The Graybeard": "Depends on facial hair or age styling, which the portrait does not currently select.",
    "The Lame": "Depends on mobility or a visible injury, which the portrait does not currently select.",
    "The One-Eyed": "Depends on an eye or facial feature that the portrait does not currently select.",
    "The Short": "Depends on height, which the portrait does not currently select.",
}

# These names describe demonstrated prowess or a reputation. They can be
# assigned through story events, never by the starting random roll.
EARNED_REPUTATION = {
    "Eagle-Eyed": "A claim of exceptional sight or marksmanship, best earned through play.",
    "Iron-Armed": "A claim of strength or prowess, best earned through play.",
    "Iron-Grip": "A claim of strength or prowess, best earned through play.",
    "Iron-Hand": "A claim of strength or prowess, best earned through play.",
    "Strong-Arm": "A claim of strength or prowess, best earned through play.",
    "Swift-Foot": "A claim of speed or athletic skill, best earned through play.",
    "The Eagle-Eyed": "A claim of exceptional sight or marksmanship, best earned through play.",
}

FIELDS = ["Cognomen", "Category", "Comment", "Randomization", "Source / basis"]


def main():
    with PATH.open(encoding="utf-8-sig", newline="") as handle:
        rows = list(csv.DictReader(handle))

    seen = set()
    for row in rows:
        name = row["Cognomen"].strip()
        if name in seen:
            raise ValueError(f"Duplicate cognomen: {name}")
        seen.add(name)
        row["Cognomen"] = name

        if name in APPEARANCE_TRIGGERS:
            row["Category"] = "Feature-based"
            trigger = APPEARANCE_TRIGGERS[name]
            if name in {"The African", "The Ethiopian", "The Moor"}:
                historical = {
                    "The African": "Medieval usage could link African identity with dark complexion, while the term also covered broad geographic identities.",
                    "The Ethiopian": "Medieval sources often connected Ethiopians with dark complexion. The term also covered a broad and changing geographic identity.",
                    "The Moor": "Medieval usage varied across region and context, including complexion, geography, and religious identity.",
                }[name]
                row["Comment"] = (
                    f"{historical} The preview unlocks this label only for the dark skin-tone choice, "
                    "as a game portrait rule rather than a claim about a historical character's ancestry."
                )
            elif name in {"The Arab", "The Mede", "The Swarthy", "The Black", "of Ham"}:
                historical = {
                    "The Arab": "Arab is a historical regional and ethnonymic label. The preview assigns it to the medium skin-tone choice as a character-creator design rule.",
                    "The Mede": "Mede is a historical people and regional label. The preview assigns it to the medium skin-tone choice as a character-creator design rule.",
                    "The Swarthy": "A complexion descriptor. The preview assigns it to the medium skin-tone choice.",
                    "The Black": "A complexion descriptor. The preview assigns it to the dark skin-tone choice.",
                    "of Ham": "A biblical lineage phrase. Some later traditions linked Ham's descendants with blackness, while Genesis 9 does not specify skin color. The preview assigns this label to the dark skin-tone choice by explicit game rule.",
                }[name]
                row["Comment"] = historical
            elif name in {"The Old", "The White", "The Gray", "The Wise", "The Elder", "The Storied", "The Weathered"}:
                row["Comment"] = (
                    "Unlocks for gray or white hair as a game portrait rule. It does not establish a character's actual age, wisdom, or history."
                )
            elif name in {"Redbeard", "Blackbeard", "Greybeard", "Graybeard", "The Graybeard", "Whitebeard"}:
                row["Comment"] = f"Unlocks when the beard selector is on and hair color is {trigger.split()[0].casefold()}."
            else:
                row["Comment"] = f"Unlocks only when the portrait selects {trigger.casefold()}."
            if name in APPEARANCE_SOURCES:
                row["Source / basis"] = APPEARANCE_SOURCES[name]
            row["Randomization"] = "Matching portrait only"
        elif name in TONSURE_UNLOCKS:
            row["Category"] = "Reputation-based"
            row["Comment"] = TONSURE_UNLOCKS[name]
            row["Randomization"] = "Tonsure only"
            source = (row.get("Source / basis") or "").strip()
            source = source.replace("User-requested tonsure mapping", "Character-creator tonsure design rule")
            source_parts = []
            for part in source.split(";"):
                part = part.strip()
                if part and part.casefold() not in {x.casefold() for x in source_parts}:
                    source_parts.append(part)
            source = "; ".join(source_parts)
            if "tonsure design rule" not in source.casefold():
                row["Source / basis"] = (source + "; character-creator tonsure design rule").strip("; ")
            else:
                row["Source / basis"] = source
        elif name in GENERIC_TEMPERAMENT:
            row["Category"] = "Generic"
            row["Comment"] = GENERIC_TEMPERAMENT[name]
            row["Randomization"] = "Generic random pool"
        elif name in MEDIEVAL_GENERIC_SENSES:
            row["Category"] = "Generic"
            row["Comment"] = MEDIEVAL_GENERIC_SENSES[name]
            row["Randomization"] = "Generic random pool"
            row["Source / basis"] = (
                "User-provided cognomen list; Middle English usage documented by Oxford University Press"
            )
        elif name in EARNED_REPUTATION:
            row["Category"] = "Reputation-based"
            row["Comment"] = EARNED_REPUTATION[name]
            row["Randomization"] = "Manual or earned only"
        elif name in MANUAL_GENERIC:
            row["Category"] = "Generic"
            row["Comment"] = MANUAL_GENERIC[name]
            row["Randomization"] = "Manual only"
        elif row["Category"] == "Reputation-based":
            row["Randomization"] = "Manual or earned only"
        elif row["Category"] == "Feature-based":
            raise ValueError(f"Feature has no approved portrait trigger: {name}")
        else:
            comment = (row.get("Comment") or "").casefold()
            conditional_phrases = (
                "explicit origin", "chosen origin", "opt-in", "unless",
                "backstory includes", "avoid implying", "leave it out",
                "chosen backstory", "chosen culture",
            )
            row["Randomization"] = (
                "Manual only" if any(phrase in comment for phrase in conditional_phrases)
                else "Generic random pool"
            )

    with PATH.open("w", encoding="utf-8-sig", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=FIELDS, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)

    features = {row["Cognomen"] for row in rows if row["Category"] == "Feature-based"}
    assert features == set(APPEARANCE_TRIGGERS), sorted(features ^ set(APPEARANCE_TRIGGERS))
    assert all(row["Randomization"] == "Matching portrait only"
               for row in rows if row["Category"] == "Feature-based")
    assert not any(row["Randomization"] == "Generic random pool"
                   for row in rows if row["Category"] == "Reputation-based")
    print(f"Updated {len(rows)} cognomens. Feature-based terms: {len(features)}.")
    print("Randomization counts:", {
        value: sum(row["Randomization"] == value for row in rows)
        for value in sorted({row["Randomization"] for row in rows})
    })


if __name__ == "__main__":
    main()
