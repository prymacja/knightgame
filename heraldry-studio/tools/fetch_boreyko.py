"""Extract the Boreyko shield charge from a CC BY-SA 2.5 Commons image.

Run with the dependencies in requirements-raster.txt. Only the shield charge
is retained. The source orientation is unchanged. The silver field and external
mantling are excluded so the game can recolor and place the charge.
"""
import copy
import hashlib
import json
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

from rasterize_art import rasterize_svg

ROOT = Path(__file__).resolve().parents[1]
SOURCE = "https://upload.wikimedia.org/wikipedia/commons/e/ea/POL_COA_Boreyko.svg"
PAGE = "https://commons.wikimedia.org/wiki/File:POL_COA_Boreyko.svg"
SHA256 = "9f5f8935ef18a0695dc3f5bf3744430eb4ee1f49f4f079bf36332e6f0607e282"
SVG_NS = "http://www.w3.org/2000/svg"


def main():
    request = urllib.request.Request(SOURCE, headers={"User-Agent": "HeraldryStudioLocal/1.0"})
    with urllib.request.urlopen(request, timeout=40) as response:
        data = response.read()
    if hashlib.sha256(data).hexdigest() != SHA256:
        raise ValueError("Commons artwork changed. Review the source and attribution first.")
    original = ET.fromstring(data)
    charge = next(e for e in original if e.get("id") == "rect30679")
    charge = copy.deepcopy(charge)
    charge.set("style", "fill:#bebebe;fill-rule:evenodd;stroke:#000000;stroke-width:2.5;stroke-linecap:round;stroke-linejoin:round")
    # Preserve the source path and its orientation while excluding the rest of the achievement.
    ET.register_namespace("", SVG_NS)
    svg = ET.Element(f"{{{SVG_NS}}}svg", {"width": "320", "height": "320", "viewBox": "210 333 310 310"})
    svg.append(charge)
    png = rasterize_svg(ET.tostring(svg, encoding="unicode"), "boreyko")
    (ROOT / "assets/art/boreyko.png").write_bytes(png)
    record = {
        "id": "boreyko",
        "name": "Boreyko (Polish arms)",
        "category": "Symbol",
        "source": SOURCE,
        "page": PAGE,
        "attribution": "Shield interior by WarX in POL COA Boreyko.svg, with the surrounding achievement by Bastianow based on Tadeusz Gajl. Extracted, converted to grayscale and rasterized for Heraldry Studio.",
        "license": "CC BY-SA 2.5",
        "licenseUrl": "https://creativecommons.org/licenses/by-sa/2.5/",
        "historicalEvidence": "Polska Encyklopedia Szlachecka describes a red figure on silver. Zygmunt Gloger records blue forms on silver. The charge preserves the Commons illustration's orientation.",
        "historicalUrl": "https://bc.radom.pl/Content/44420/49-2244-1.pdf#page=50",
        "variantUrl": "https://pl.wikisource.org/wiki/Encyklopedia_staropolska/Borejko",
    }
    (ROOT / "assets/charges-boreyko.json").write_text(
        json.dumps([record], indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )


if __name__ == "__main__":
    main()
