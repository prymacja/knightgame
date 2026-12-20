"""Refresh the selected, credited heraldic illustrations used by the studio."""
import json
import re
import urllib.request
from pathlib import Path
from fetch_art import clean_svg, download
from rasterize_art import rasterize_svg

ROOT = Path(__file__).resolve().parents[1]
SELECTION = [
    ("Salamander", 1, "Animal", "A Complete Guide to Heraldry", "CC BY-SA 4.0"),
    ("Boar's Head Erased", 4, "Animal", "Book of Traceable Heraldic Art", "CC BY-SA 4.0"),
    ("Crossbow", 1, "Object", "Workes of Armorie", "CC BY-SA 4.0"),
    ("Bow", 2, "Object", "Viking Answer Lady SVG Images For Heralds", "CC BY-SA 3.0"),
    ("Chain", 1, "Object", "Book of Traceable Heraldic Art", "CC BY-SA 4.0"),
]


def main():
    entries = json.loads(download("https://heraldicart.org/entries.json"))
    manifest_path = ROOT / "assets" / "charges-coverage.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8-sig"))
    for name, variation, category, source, license_name in SELECTION:
        entry = next(e for e in entries if e.get("name", "").casefold() == name.casefold()
                     and str(e.get("variation")) == str(variation) and e.get("svgs", {}).get("Charge"))
        if entry.get("sources") != [source]:
            raise ValueError(f"Review source terms for {name}: {entry.get('sources')}")
        ident = "coverage-" + re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-") + f"-{variation}"
        url = entry["svgs"]["Charge"]
        svg = clean_svg(download(url))
        (ROOT / "assets" / "art" / f"{ident}.png").write_bytes(rasterize_svg(svg, ident))
        version = license_name.rsplit(" ", 1)[1]
        record = {"id": ident, "name": name, "category": category,
                  "attribution": (entry.get("attribution") or source) + " Color-normalized and sanitized for Heraldry Studio.",
                  "source": url, "page": entry["href"], "license": license_name,
                  "licenseUrl": f"https://creativecommons.org/licenses/by-sa/{version}/"}
        manifest = [a for a in manifest if a["id"] != ident] + [record]
        print(ident)
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
