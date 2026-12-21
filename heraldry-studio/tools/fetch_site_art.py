"""Rebuild additional charges named on International Heraldry.

Run with requirements-raster.txt installed. The site supplies the motif list.
Artwork is independently sourced and credited in charges-site.json.
"""
import argparse
import hashlib
import io
import json
import re
import time
import urllib.parse
import urllib.request
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageOps

from fetch_art import clean_svg, download
from rasterize_art import rasterize_svg

ROOT = Path(__file__).resolve().parents[1]
VIKING = "Viking Answer Lady SVG Images For Heralds"
GUIDE = "A Complete Guide to Heraldry"
BOOK = "Book of Traceable Heraldic Art"

# ID, source entry, variation, category, expected original source.
SELECTION = [
    ("sea-lion", "Sea-Lion", 3, "Animal", VIKING),
    ("sea-horse", "Sea-Horse", 4, "Animal", VIKING),
    ("sea-dog", "Sea-Dog", 1, "Animal", "The Art of Heraldry"),
    ("sea-wolf", "Sea-Wolf", 4, "Animal", BOOK),
    ("maunch", "Maunch", 3, "Object", "Dering Roll"),
    ("portcullis", "Portcullis", 1, "Object", GUIDE),
    ("spur", "Spur", 1, "Object", GUIDE),
    ("orb", "Orb", 1, "Symbol", BOOK),
    ("bell", "Bell", 1, "Object", GUIDE),
    ("trumpet", "Trumpet", 1, "Object", BOOK),
    ("drum", "Drum", 1, "Object", "Guillim’s Display of Heraldry"),
    ("apple", "Apple", 2, "Plant", VIKING),
    ("bunch-of-grapes", "Bunch of Grapes", 1, "Plant", "Guillim’s Display of Heraldry"),
    ("oak-tree", "Oak Tree", 1, "Plant", VIKING),
    ("trefoil", "Trefoil", 1, "Plant", GUIDE),
    ("quatrefoil", "Quatrefoil", 1, "Plant", GUIDE),
    ("angel", "Angel", 1, "Symbol", "Guillim’s Display of Heraldry"),
    ("church", "Church", 1, "Object", "Opus Insignium Armorumque"),
    ("serpent-erect", "Serpent Erect", 2, "Animal", BOOK),
    ("serpent-glissant", "Serpent Glissant", 4, "Animal", BOOK),
    ("cockatrice", "Cockatrice", 1, "Animal", VIKING),
    ("double-headed-eagle", "Double-Headed Eagle", 2, "Animal", "Workes of Armorie"),
    ("ragged-staff", "Ragged Staff", 1, "Object", VIKING),
    ("cloud", "Cloud", 1, "Symbol", VIKING),
    ("lizard", "Lizard Passant", 1, "Animal", VIKING),
    ("moon-in-plenitude", "Moon In Her Plenitude", 2, "Symbol", "Le Blason Des Armoiries"),
    ("mount", "Mount Couped", 1, "Symbol", "Libro de Armas y Blasones de Diversos Linajes y Retratos"),
    ("heraldic-tyger", "Tyger Rampant", 1, "Animal", GUIDE),
    ("ceremonial-mace", "Flanged Mace", 1, "Object", VIKING),
    ("demi-eagle", "Eagle", 2, "Animal", VIKING),
    ("eagle-wing", "Wing", 4, "Animal", VIKING),
    ("stag-antlers", "Stag's Attire", 2, "Animal", "Guillim’s Display of Heraldry"),
    ("lions-gamb", "Lion's Jambe Couped", 2, "Animal", VIKING),
]

DISPLAY_NAMES = {
    "demi-eagle": "Demi-eagle",
    "eagle-wing": "Eagle wing",
    "stag-antlers": "Stag antlers",
    "lions-gamb": "Lion's gamb",
}

# These Commons file pages explicitly state the licenses below.
COMMONS = [
    ("lion-coward", "Lion Coward", "Lion Coward.svg", "Sodacan", "3.0"),
    ("lion-dormant", "Lion Dormant", "Lion Dormant.svg", "Sodacan", "3.0"),
    ("lion-tail-saltire", "Lion Queue Saltire", "Lion rampant (forked tail in saltire).svg", "Inductiveload", "PD"),
    ("lion-statant-regardant", "Lion Statant Regardant", "Lion Statant Regardant.svg", "Jpgibert", "BY4.0"),
    ("pine-tree", "Pine Tree", "Héraldique meuble pin 1.svg", "Glesker", "3.0"),
]


def commons_url(filename):
    name = filename.replace(" ", "_")
    digest = hashlib.md5(name.encode("utf-8")).hexdigest()
    return ("https://upload.wikimedia.org/wikipedia/commons/" + digest[0] + "/" +
            digest[:2] + "/" + urllib.parse.quote(name))


def normalize_png(png):
    """Make source colors neutral so the studio can recolor them."""
    with Image.open(io.BytesIO(png)) as source:
        image = source.convert("RGBA")
    r, g, b, alpha = image.split()
    gray = ImageChops.lighter(ImageChops.lighter(r, g), b)
    image = Image.merge("RGBA", (gray, gray, gray, alpha))
    result = image.quantize(colors=256, method=Image.Quantize.FASTOCTREE,
                            dither=Image.Dither.NONE)
    output = io.BytesIO()
    result.save(output, format="PNG", optimize=True)
    return output.getvalue()


def prepare_commons_svg(svg, slug):
    """Give the pine canopy a recolorable fill in the studio."""
    if slug == "pine-tree":
        # The source draws the crown as an unfilled outline. Its transparent
        # interior would show the shield tincture instead of the charge color.
        svg, count = re.subn(
            r'<path\b[^>]*\bid="path1884"[^>]*>',
            lambda match: match.group().replace("fill:none", "fill:white"),
            svg, count=1,
        )
        if count != 1:
            raise ValueError("Pine canopy path changed; review its fill")
    return clean_svg(svg)


def adapt_charge(png, slug):
    """Make the two composite variants from their credited source artwork."""
    if slug not in {"demi-eagle", "stag-antlers"}:
        return png
    with Image.open(io.BytesIO(png)) as source:
        image = source.convert("RGBA")
    bounds = image.getchannel("A").point(lambda a: 255 if a >= 12 else 0).getbbox()
    image = image.crop(bounds)
    if slug == "demi-eagle":
        # A demi-eagle is the upper body of a displayed eagle. Retain the
        # wing tips beside the torso while removing the legs and tail.
        w, h = image.size
        mask = Image.new("L", image.size)
        points = [(0, 0), (w, 0), (w, .69*h), (.75*w, .69*h),
                  (.70*w, .60*h), (.685*w, .55*h), (.315*w, .55*h),
                  (.30*w, .60*h), (.25*w, .69*h), (0, .69*h)]
        ImageDraw.Draw(mask).polygon(points, fill=255)
        # Close the cut across the breast with an outline matching the source.
        edge = Image.new("RGBA", image.size)
        width = max(2, round(w * .008))
        ImageDraw.Draw(edge).line(
            [(.40*w, .55*h-width//2), (.60*w, .55*h-width//2)],
            fill=(0, 0, 0, 255), width=width)
        edge.putalpha(ImageChops.multiply(edge.getchannel("A"), image.getchannel("A")))
        image = Image.alpha_composite(image, edge)
        image.putalpha(ImageChops.multiply(image.getchannel("A"), mask))
    else:
        # A paired set uses the same historical antler mirrored on both sides.
        image = image.rotate(42, resample=Image.Resampling.BICUBIC, expand=True)
        image = image.crop(image.getchannel("A").getbbox())
        left = ImageOps.mirror(image)
        w, h = image.size
        overlap = round(w * .12)
        pair = Image.new("RGBA", (2*w-overlap, h))
        pair.alpha_composite(left, (0, 0))
        pair.alpha_composite(image, (w-overlap, 0))
        image = pair
    image = image.crop(image.getchannel("A").getbbox())
    scale = 1504 / max(image.size)
    image = image.resize(tuple(max(1, round(n * scale)) for n in image.size), Image.Resampling.LANCZOS)
    image = ImageOps.expand(image, 16, fill=(0, 0, 0, 0))
    result = io.BytesIO()
    image.save(result, format="PNG")
    return normalize_png(result.getvalue())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--refresh", action="store_true", help="Download even when a PNG already exists")
    args = parser.parse_args()
    entries = json.loads(download("https://heraldicart.org/entries.json"))
    records = []
    folder = ROOT / "assets" / "art"
    folder.mkdir(parents=True, exist_ok=True)
    for slug, name, variation, category, source in SELECTION:
        entry = next((e for e in entries if e.get("name", "").casefold() == name.casefold()
                      and str(e.get("variation")) == str(variation)
                      and e.get("sources") == [source] and e.get("svgs", {}).get("Charge")), None)
        if entry is None:
            raise ValueError(f"Missing reviewed entry {name} {variation} ({source})")
        ident = "site-" + slug
        url = entry["svgs"]["Charge"]
        path = folder / (ident + ".png")
        if args.refresh or not path.exists():
            png = normalize_png(rasterize_svg(clean_svg(download(url))))
            path.write_bytes(adapt_charge(png, slug))
        version = "3.0" if source == VIKING else "4.0"
        records.append({
            "id": ident, "name": DISPLAY_NAMES.get(slug, name), "category": category, "source": url,
            "page": entry["href"], "attribution": (entry.get("attribution") or source)
            + (" Adapted to a demi-eagle by cutting the lower body."
               if slug == "demi-eagle" else " Mirrored and rotated into a pair."
               if slug == "stag-antlers" else "")
            + " Rasterized and color-normalized for Heraldry Studio.",
            "license": "CC BY-SA " + version,
            "licenseUrl": "https://creativecommons.org/licenses/by-sa/" + version + "/",
        })
        print("Downloaded", ident, flush=True)
        time.sleep(.15)
    for slug, name, filename, artist, version in COMMONS:
        url = commons_url(filename)
        ident = "site-" + slug
        path = folder / (ident + ".png")
        if args.refresh or not path.exists():
            request = urllib.request.Request(url + "?download=1", headers={
                "User-Agent": "KnightgameHeraldryStudio/1.0 (local game artwork research)",
                "Referer": "https://commons.wikimedia.org/",
            })
            with urllib.request.urlopen(request, timeout=60) as response:
                svg = response.read().decode("utf-8-sig")
            path.write_bytes(normalize_png(rasterize_svg(prepare_commons_svg(svg, slug))))
        page = "https://commons.wikimedia.org/wiki/File:" + urllib.parse.quote(filename.replace(" ", "_"))
        license_name = ("Public domain" if version == "PD" else "CC BY 4.0"
                        if version == "BY4.0" else "CC BY-SA " + version)
        license_url = ("https://creativecommons.org/publicdomain/mark/1.0/" if version == "PD"
                       else "https://creativecommons.org/licenses/by/4.0/" if version == "BY4.0"
                       else "https://creativecommons.org/licenses/by-sa/" + version + "/")
        records.append({
            "id": ident, "name": name, "category": "Plant" if slug == "pine-tree" else "Animal",
            "source": url, "page": page, "attribution": artist
            + ". Rasterized and color-normalized for Heraldry Studio.",
            "license": license_name, "licenseUrl": license_url,
        })
        print("Downloaded", ident, flush=True)
        time.sleep(1)
    (ROOT / "assets" / "charges-site.json").write_text(
        json.dumps(records, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
