"""Reproject existing enemy fall/idle cells onto the ground, at native pixel pitch.

No new enemy artwork is introduced; source atlas texels are nearest sampled
into a prone, obliquely viewed silhouette. Output is an 8x3 sheet.
"""
from pathlib import Path
import math
import re
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "abbey4" / "art"
CELL = (96, 64)
atlas = Image.new("RGBA", (CELL[0] * 8, CELL[1] * 3))

for row, name in enumerate(("penitent_turn", "cantor_turn", "amphisbaena")):
    meta = (ART / (name + ".tres")).read_text()
    stride = int(re.search(r"metadata/directions = (\d+)", meta).group(1)) if "metadata/directions =" in meta else (16 if name == "amphisbaena" else 8)
    clip = re.search(r'"Fall": Vector2i\((\d+), (\d+)\)', meta)
    frame = int(clip.group(1)) + int(clip.group(2)) - 1 if clip else 0
    cells = [tuple(map(int, m)) for m in re.findall(r"Rect2i\((\d+), (\d+), (\d+), (\d+)\)", meta)]
    sheet = Image.open(ART / (name + ".png")).convert("RGBA")
    for heading in range(8):
        x, y, w, h = cells[frame * stride + heading * stride // 8]
        base = sheet.crop((x, y, x + w, y + h))
        # Head points along the falling axis. Flatten world depth with the
        # same oblique perspective, not texture filtering. Quantized native
        # cells preserve hard pixel edges even for diagonal fallen bodies.
        prone = base.rotate(-90 - heading * 45, resample=Image.Resampling.NEAREST, expand=True)
        prone = prone.resize((prone.width, max(1, round(prone.height * .61))), Image.Resampling.NEAREST)
        # A dead body has no active highlights. Keep the existing pigment
        # pattern intact while lowering bright values and saturation.
        pix = prone.load()
        for py in range(prone.height):
            for px in range(prone.width):
                r, g, b, a = pix[px, py]
                if a:
                    q = 0.21*r + .72*g + .07*b
                    pix[px, py] = tuple(round(v*.69 + q*.13) for v in (r,g,b)) + (255 if a >= 128 else 0,)
        box = prone.getbbox()
        if not box:
            raise ValueError(f"Empty corpse {name} {heading}")
        prone = prone.crop(box)
        assert prone.width <= CELL[0] and prone.height <= CELL[1]
        atlas.paste(prone, (heading*CELL[0]+(CELL[0]-prone.width)//2,row*CELL[1]+(CELL[1]-prone.height)//2))

atlas.save(ART / "enemy_corpses.png")
