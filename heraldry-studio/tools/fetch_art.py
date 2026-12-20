"""Fetch the curated Traceable Heraldic Art illustrations used by the local studio.

Run only when updating the bundled artwork. The app itself works offline.
See ARTWORK.md for attribution and licensing.
"""
import json
import re
import time
import urllib.request
from pathlib import Path
from rasterize_art import rasterize_svg

ROOT = Path(__file__).resolve().parents[1]
HEADERS = {"User-Agent": "HeraldryStudioLocal/1.0 (local heraldry editor)"}


def download(url):
    for attempt in range(3):
        try:
            request = urllib.request.Request(url, headers=HEADERS)
            with urllib.request.urlopen(request, timeout=40) as response:
                return response.read().decode("utf-8-sig")
        except OSError:
            if attempt == 2:
                raise
            time.sleep(attempt + 1)


# Named source variants. Review attribution before adding a new source.
ALLOWED_SOURCES = {
    "Book of Traceable Heraldic Art", "Viking Answer Lady SVG Images For Heralds",
    "A Complete Guide to Heraldry", "Workes of Armorie",
    "Fictitious & Symbolic Creatures in Art", "Dering Roll",
}
SELECTION = [
    ("Dragon", "Animal", 1), ("Lion", "Animal", 1),
    ("Eagle", "Animal", 1), ("Griffin", "Animal", 1),
    ("Unicorn", "Animal", 1), ("Wolf Rampant", "Animal", 1),
    ("Bear Rampant", "Animal", 8), ("Stag Courant", "Animal", 1),
    ("Boar's Head Cabossed", "Animal", 2), ("Lion Passant", "Animal", 1),
    ("Dragon", "Animal", 5), ("Dragon", "Animal", 7),
    ("Lion", "Animal", 8), ("Eagle", "Animal", 2),
    ("Castle", "Object", 3), ("Sword", "Object", 3),
    ("Key", "Object", 1), ("Anchor", "Object", 1),
    ("Harp", "Object", 4), ("Tower", "Object", 1),
    ("Rose", "Plant", 1), ("Fleur de Lys", "Plant", 3),
    ("Tree Eradicated", "Plant", 1), ("Thistle", "Plant", 1),
    ("Sun", "Symbol", 1), ("Mullet of 4 Points", "Symbol", 1),
    ("Mullet (of 5 Points, 1)", "Symbol", 1),
    ("Cross Couped", "Symbol", 2), ("Crescent", "Symbol", 1),
    ("Crown", "Symbol", 2), ("Crown Flory", "Symbol", 7),
    ("Helm and Mantling", "Top", 2), ("Helm and Mantling", "Top", 3),
    ("Helm and Mantling", "Top", 4),
]


def clean_svg(text):
    text = re.sub(r"<\?xml[^>]*\?>", "", text, flags=re.I)
    text = re.sub(r"<!DOCTYPE[^>]*>", "", text, flags=re.I)
    text = re.sub(r"<(script|foreignObject)\b[^>]*>.*?</\1>", "", text, flags=re.I | re.S)
    # Some trace files contain unused links to the source PDF.
    text = re.sub(r"<image\b[^>]*(?:/>|>.*?</image>)", "", text, flags=re.I | re.S)
    text = re.sub(r'\s+on\w+="[^"]*"', "", text, flags=re.I)
    return text.strip()


def main():
    entries = json.loads(download("https://heraldicart.org/entries.json"))
    art_dir = ROOT / "assets" / "art"
    art_dir.mkdir(parents=True, exist_ok=True)
    catalog = []
    for name, category, variation in SELECTION:
        matches = [e for e in entries if e.get("name", "").casefold() == name.casefold()
                   and e.get("svgs", {}).get("Charge")
                   and str(e.get("variation")) == str(variation)]
        if not matches:
            print(f"No match: {name} ({variation})")
            continue
        entry = matches[0]
        if not entry.get("sources") or not set(entry["sources"]).issubset(ALLOWED_SOURCES):
            raise ValueError(f"Review licensing before bundling {name}: {entry.get('sources')}")
        url = entry["svgs"]["Charge"]
        ident = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-") + f"-{variation}"
        svg = clean_svg(download(url))
        (art_dir / f"{ident}.png").write_bytes(rasterize_svg(svg, ident))
        catalog.append({"id": ident, "name": name, "category": category,
                        "attribution": entry.get("attribution"), "source": url,
                        "page": entry.get("href")})
        print(f"Downloaded {ident}")
    (ROOT / "assets" / "catalog.json").write_text(json.dumps(catalog, indent=2, ensure_ascii=False), encoding="utf-8")


if __name__ == "__main__":
    main()
