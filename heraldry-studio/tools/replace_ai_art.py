"""Replace legacy AI-labelled artwork with reviewed, downloadable illustrations.

Run with the raster requirements installed. Existing artwork IDs stay stable.
Commons previews use the listed 1280/1920 pixel sizes when the SVG is unavailable.
The source files are fetched only while updating the bundle.
"""
import hashlib
import io
import json
import tempfile
import time
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageOps
from fetch_art import clean_svg, download
from rasterize_art import rasterize_svg

ROOT = Path(__file__).resolve().parents[1]
CACHE = Path(tempfile.gettempdir()) / "knight-heraldry-audit-current" / "downloads"
PD = "https://creativecommons.org/publicdomain/mark/1.0/"

# The Book and Viking Answer Lady collections permit reuse under the stated
# Creative Commons licenses. Historical sources are retained in the credits.
TRACEABLE = {
    "roundel": ("Roundel", 1), "lozenge": ("Lozenge", 1),
    "billet": ("Billet", 1), "annulet": ("Annulet", 1),
    "label": ("Label", 1), "mullet": ("Mullet (of 5 Points, 1)", 1),
    "chevron": ("Chevron", 1, "Badge"), "gout": ("Goutte", 1),
    "escutcheon": ("Escutcheon", 1), "cross-crosslet": ("Cross Crosslet", 1),
    "cross-crosslet-fitchy": ("Cross Crosslet Fitchy", 1),
    "cross-formee": ("Cross Formy", 1), "cross-patonce": ("Cross Patonce", 1),
    "cross-bottony": ("Cross Bottony", 1), "flaunches": ("Flaunches", 1, "Badge"),
    "crescent": ("Crescent", 1), "pike": ("Lucy", 4),
    "acorn-slipped-and-leaved": ("Acorn Slipped & Leaved", 1),
    "cross-of-toulouse": ("Cross of Toulouse", 1), "chess-rook": ("Chess Rook", 1),
    "crancelin": ("Crancelin", 1, "Badge"), "tun": ("Barrel", 3),
    "shinbone": ("Bone", 1), "heart": ("Heart", 1), "cross": ("Cross Couped", 2),
    "george-cross": ("Greek Cross", 1), "estoile": ("Estoile", 1),
    "patriarchal-cross": ("Patriarchal Cross", 1), "frog": ("Frog Sejant", 2),
    "covered-cup": ("Covered Cup", 2),
    "coverage-moors-head-couped-1": ("Moor's Head Couped", 2),
}
COMMONS = {
    "leopards-head": ("Heraldic leopard's head.svg", "Hogweard", "Public domain", PD),
    "herring": ("Herring COA Element.svg", "MaxxL", "CC BY-SA 4.0", "https://creativecommons.org/licenses/by-sa/4.0/"),
    "arrow": ("Héraldique meuble Flèche.svg", "Orror / Zigeuner", "CC BY-SA 3.0", "https://creativecommons.org/licenses/by-sa/3.0/"),
    "pentagram-interlaced": ("Interlaced Pentagram.svg", "AlQaun", "CC BY-SA 4.0", "https://creativecommons.org/licenses/by-sa/4.0/"),
    "trinity-diagram": ("Scutum fidei LAT.svg", "AnonMoos", "Public domain", PD),
    "cross-voided": ("Cross-Voided.svg", "Erin Silversmith, based on AnonMoos", "Public domain", PD),
}


def commons_urls(filename, width=1920):
    name = filename.replace(" ", "_")
    digest = hashlib.md5(name.encode("utf-8")).hexdigest()
    encoded = urllib.parse.quote(name)
    base = "https://upload.wikimedia.org/wikipedia/commons/"
    path = digest[0] + "/" + digest[:2] + "/" + encoded
    return base + "thumb/" + path + f"/{width}px-" + encoded + ".png"


def fetch_preview(filename, width=1920):
    path = CACHE / (filename + ".thumb")
    if path.exists():
        return Image.open(path).convert("RGBA")
    original = CACHE / filename
    if original.exists() and filename.endswith(".svg"):
        import resvg_py
        data = resvg_py.svg_to_bytes(svg_string=clean_svg(original.read_text(encoding="utf-8")), zoom=3)
        return Image.open(io.BytesIO(data)).convert("RGBA")
    url = commons_urls(filename, width)
    request = urllib.request.Request(url, headers={"User-Agent": "HeraldryStudioLocal/1.0"})
    with urllib.request.urlopen(request, timeout=40) as response:
        data = response.read()
    CACHE.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    time.sleep(2)
    return Image.open(io.BytesIO(data)).convert("RGBA")


def rasterize_image(image):
    """Normalize source colors to the studio's recolorable indexed palette."""
    alpha = image.getchannel("A")
    gray = ImageOps.grayscale(image)
    image = Image.merge("RGBA", (gray, gray, gray, alpha))
    bounds = alpha.point(lambda a: 255 if a >= 12 else 0).getbbox()
    if not bounds:
        raise ValueError("Empty artwork")
    image = image.crop(bounds)
    padding = 15
    scale = (1536 - 2 * padding) / max(image.size)
    image = image.resize(tuple(max(1, round(n * scale)) for n in image.size), Image.Resampling.LANCZOS)
    image = ImageOps.expand(image, padding, fill=(0, 0, 0, 0))
    image = image.quantize(colors=256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)
    output = io.BytesIO()
    image.save(output, format="PNG", optimize=True)
    return output.getvalue()


def isolate_graphic(svg):
    """Remove the surrounding template and retain the illustration group."""
    root = ET.fromstring(svg)
    graphics = [node for parent in root.iter()
                if "_Layer_3" in parent.get("id", "")
                for node in parent if node.get("id", "").startswith("Graphic_")]
    if not graphics:
        raise ValueError("The source illustration group was not found")
    result = ET.Element(root.tag, root.attrib)
    for node in root:
        if node.tag.endswith("defs"):
            result.append(node)
    group = ET.SubElement(result, "{http://www.w3.org/2000/svg}g", {"fill": "none"})
    for graphic in graphics:
        group.append(graphic)
    return ET.tostring(result, encoding="unicode")


def historical_calf():
    """Extract one passant calf from Fox-Davies's public-domain figure 378."""
    filename = "Complete Guide to Heraldry Fig378.png"
    path = CACHE / (filename + ".thumb")
    if not path.exists():
        name = filename.replace(" ", "_")
        digest = hashlib.md5(name.encode("utf-8")).hexdigest()
        encoded = urllib.parse.quote(name)
        url = ("https://upload.wikimedia.org/wikipedia/commons/thumb/" + digest[0] + "/"
               + digest[:2] + "/" + encoded + "/960px-" + encoded)
        request = urllib.request.Request(url, headers={"User-Agent": "HeraldryStudioLocal/1.0"})
        with urllib.request.urlopen(request, timeout=40) as response:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(response.read())
    with Image.open(path) as original:
        if original.size != (960, 1048):
            raise ValueError("Check the crop for the changed source figure")
        gray = original.convert("L").crop((480, 43, 925, 473))
    silhouette = largest_component(gray.point(lambda v: 255 if v < 155 else 0))
    silhouette = silhouette.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
    edge = silhouette.filter(ImageFilter.MaxFilter(7))
    image = Image.new("RGBA", gray.size, (16, 16, 16, 0))
    image.putalpha(edge)
    fill = Image.new("RGBA", gray.size, (243, 243, 243, 0))
    fill.putalpha(silhouette)
    return rasterize_image(Image.alpha_composite(image, fill))


def largest_component(mask):
    """Discard the surrounding shield outline and small scan artifacts."""
    width, height = mask.size
    pixels = mask.load()
    seen = set()
    largest = []
    for y in range(height):
        for x in range(width):
            if (x, y) in seen or not pixels[x, y]:
                continue
            seen.add((x, y))
            stack, component = [(x, y)], []
            while stack:
                px, py = stack.pop()
                component.append((px, py))
                for nx, ny in ((px-1, py), (px+1, py), (px, py-1), (px, py+1)):
                    if 0 <= nx < width and 0 <= ny < height and (nx, ny) not in seen and pixels[nx, ny]:
                        seen.add((nx, ny))
                        stack.append((nx, ny))
            if len(component) > len(largest):
                largest = component
    result = Image.new("L", mask.size)
    output = result.load()
    for x, y in largest:
        output[x, y] = 255
    return result


def historical_veil():
    """Isolate the veil from the Hyghalmen Roll's attributed arms of Christ."""
    path = CACHE / "Jesus Coat of Arms 1.jpg.thumb"
    if not path.exists():
        request = urllib.request.Request(
            "https://upload.wikimedia.org/wikipedia/commons/a/a1/Jesus_Coat_of_Arms_1.jpg",
            headers={"User-Agent": "HeraldryStudioLocal/1.0"})
        with urllib.request.urlopen(request, timeout=40) as response:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(response.read())
    with Image.open(path) as original:
        image = original.convert("RGB")
    scale = image.width / 500
    bounds = tuple(round(n * scale) for n in (330, 280, 478, 443))
    mask = Image.new("L", image.size)
    points = [(339,286),(353,291),(373,297),(397,301),(421,300),(443,295),
              (461,285),(470,291),(468,312),(472,338),(469,368),(466,397),
              (469,419),(466,433),(444,429),(422,429),(400,434),(376,433),
              (356,429),(346,423),(344,408),(345,382),(341,349),(337,318)]
    ImageDraw.Draw(mask).polygon([(round(x*scale), round(y*scale)) for x,y in points], fill=255)
    image, mask = image.crop(bounds), mask.crop(bounds)
    pixels, alpha = image.load(), mask.load()
    for y in range(image.height):
        for x in range(image.width):
            r,g,b = pixels[x,y]
            if b > r*1.12 and b > g*1.03:
                alpha[x,y] = 0
    gray = ImageOps.autocontrast(ImageOps.grayscale(image).filter(ImageFilter.MedianFilter(3)), cutoff=2)
    return rasterize_image(Image.merge("RGBA", (gray,gray,gray,mask)))


def outline_silhouette(image):
    """Give a solid source silhouette a recolorable interior."""
    alpha = image.getchannel("A")
    inside = alpha.filter(ImageFilter.MinFilter(5))
    ink = Image.new("RGBA", image.size, (16,16,16,0))
    ink.putalpha(alpha)
    fill = Image.new("RGBA", image.size, (243,243,243,0))
    fill.putalpha(inside)
    return rasterize_image(Image.alpha_composite(ink, fill))


def bounded_voided_cross():
    # Cap the ends of the public-domain cross voided throughout for use as a charge.
    svg = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="100" height="100">
      <path d="M37 5H63V37H95V63H63V95H37V63H5V37H37Z
               M45 13V45H13V55H45V87H55V55H87V45H55V13Z"
        fill="#f3f3f3" fill-rule="evenodd" stroke="#101010" stroke-width="1.5" stroke-linejoin="round"/>
    </svg>'''
    return rasterize_svg(svg)


def main():
    entries = json.loads(download("https://heraldicart.org/entries.json"))
    manifests = {name: json.loads((ROOT / "assets" / (name + ".json")).read_text(encoding="utf-8-sig"))
                 for name in ("charges-ai", "charges-coverage")}
    records = {record["id"]: record for rows in manifests.values() for record in rows}
    for ident, selection in TRACEABLE.items():
        name, variation, *keys = selection
        key = keys[0] if keys else "Charge"
        entry = next(e for e in entries if e.get("name", "").casefold() == name.casefold()
                     and str(e.get("variation")) == str(variation) and e.get("svgs", {}).get(key))
        sources = set(entry.get("sources", []))
        if not sources or sources & {"WappenWiki", "Pennsic Traceable Art", "Pennsic Heralds’ Point Artists"}:
            raise ValueError(f"Review source terms for {ident}: {sources}")
        svg = clean_svg(download(entry["svgs"][key]))
        if key == "Badge":
            svg = isolate_graphic(svg)
        png = rasterize_svg(svg)
        version = "3.0" if "Viking Answer Lady SVG Images For Heralds" in sources else "4.0"
        record = records[ident]
        record.pop("aiGenerated", None)
        record.pop("aiAssisted", None)
        license_name = "Public domain" if ident == "pike" else "CC BY-SA " + version
        license_url = PD if ident == "pike" else "https://creativecommons.org/licenses/by-sa/" + version + "/"
        record.update(source=entry["svgs"][key], page=entry["href"],
                      attribution=(entry.get("attribution") or ", ".join(sorted(sources)))
                      + " Rasterized and recolored for Heraldry Studio.",
                      license=license_name, licenseUrl=license_url)
        if ident == "coverage-moors-head-couped-1":
            record["attribution"] += " Historical band retained from the source illustration."
        (ROOT / "assets" / "art" / (ident + ".png")).write_bytes(png)
        print("Replaced", ident, flush=True)
    for ident, (filename, artist, license_name, license_url) in COMMONS.items():
        image = fetch_preview(filename, 1280 if ident in ("trinity-diagram", "cross-voided") else 1920)
        record = records[ident]
        record.pop("aiGenerated", None)
        record.pop("aiAssisted", None)
        record.update(source=commons_urls(filename, 1280 if ident in ("trinity-diagram", "cross-voided") else 1920),
                      page="https://commons.wikimedia.org/wiki/File:" + urllib.parse.quote(filename.replace(" ", "_")),
                      attribution=artist + ". Rasterized and color-normalized for Heraldry Studio.",
                      license=license_name, licenseUrl=license_url)
        png = outline_silhouette(image) if ident == "pentagram-interlaced" else rasterize_image(image)
        if ident == "cross-voided":
            png = bounded_voided_cross()
            record["attribution"] += " Ends closed for use as a bounded charge."
        (ROOT / "assets" / "art" / (ident + ".png")).write_bytes(png)
        print("Replaced", ident, flush=True)
    record = records["coverage-calf-passant"]
    record.pop("aiGenerated", None)
    record.update(source="https://commons.wikimedia.org/wiki/File:Complete_Guide_to_Heraldry_Fig378.png",
                  page="https://commons.wikimedia.org/wiki/File:Complete_Guide_to_Heraldry_Fig378.png",
                  attribution="Arthur Charles Fox-Davies, A Complete Guide to Heraldry, figure 378 (1909). One calf cropped, cleaned and rasterized for Heraldry Studio.",
                  license="Public domain", licenseUrl=PD)
    (ROOT / "assets" / "art" / "coverage-calf-passant.png").write_bytes(historical_calf())
    record = records["argent-cloth-face"]
    record.pop("aiGenerated", None)
    record.update(name="Veronica’s veil", source="https://upload.wikimedia.org/wikipedia/commons/a/a1/Jesus_Coat_of_Arms_1.jpg",
                  page="https://commons.wikimedia.org/wiki/File:Jesus_Coat_of_Arms_1.jpg",
                  attribution="Hyghalmen Roll, c. 1450, College of Arms, artist unknown. Veil cropped and color-normalized from the attributed arms of Christ.",
                  license="Public domain", licenseUrl=PD)
    (ROOT / "assets" / "art" / "argent-cloth-face.png").write_bytes(historical_veil())
    for name, rows in manifests.items():
        (ROOT / "assets" / (name + ".json")).write_text(
            json.dumps(rows, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
