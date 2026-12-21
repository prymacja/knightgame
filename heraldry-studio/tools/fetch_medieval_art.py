"""Refresh additional heraldic artwork used in the medieval studio.

Run with the raster dependencies installed. Source choices are deliberately
 restricted to the same reviewed collections as fetch_art.py.
"""
import json
import re
from pathlib import Path

from fetch_art import ALLOWED_SOURCES, clean_svg, download
from rasterize_art import rasterize_svg

ROOT = Path(__file__).resolve().parents[1]
SELECTION = [
    ("Lion Guardant", 1), ("Lion Regardant", 1),
    ("Lion Sejant Guardant", 1), ("Lion Sejant Regardant", 1),
    ("Lion Statant Guardant", 1), ("Lion Couchant Head Lowered", 1),
    ("Lion Queue Nowed", 2), ("Lion Couchant", 1), ("Axe", 2),
    ("Mitre", 1), ("Dolphin", 6), ("Ermine Spot", 4),
    ("Latin Cross or Passion Cross", 1),
]
REVIEWED_SOURCES = {
    ("Mitre", 1): {"Insignia Anglica"},
    ("Dolphin", 6): {"The Deidis of Armorie"},
    ("Ermine Spot", 4): {"Viking Answer Lady SVG Images For Heralds", "Armorial de Gilles Le Bouvier"},
}


def main():
    entries = json.loads(download("https://heraldicart.org/entries.json"))
    records = []
    for name, variation in SELECTION:
        sources = REVIEWED_SOURCES.get((name, variation), ALLOWED_SOURCES)
        entry = next(e for e in entries if e.get("name", "").casefold() == name.casefold()
                     and str(e.get("variation")) == str(variation)
                     and e.get("svgs", {}).get("Charge")
                     and e.get("sources") and set(e["sources"]).issubset(sources))
        ident = "medieval-" + re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")
        if name == "Latin Cross or Passion Cross":
            ident = "latin-cross"
        url = entry["svgs"]["Charge"]
        svg = clean_svg(download(url))
        (ROOT / "assets" / "art" / (ident + ".png")).write_bytes(rasterize_svg(svg, ident))
        version = "3.0" if "Viking Answer Lady SVG Images For Heralds" in entry["sources"] else "4.0"
        records.append({
            "id": ident, "name": "Latin cross (Christian cross)" if ident == "latin-cross" else name, "category": (
                "Object" if name in ["Axe", "Mitre"] else "Symbol" if name in ["Ermine Spot", "Latin Cross or Passion Cross"] else "Animal"),
            "source": url,
            "page": entry["href"], "attribution": (entry.get("attribution") or entry["sources"][0])
            + " Rasterized and recolored for Heraldry Studio.",
            "license": "CC BY-SA " + version,
            "licenseUrl": "https://creativecommons.org/licenses/by-sa/" + version + "/",
        })
    (ROOT / "assets" / "charges-medieval.json").write_text(
        json.dumps(records, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
