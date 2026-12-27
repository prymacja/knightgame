"""Placeholder stone effigy for the Boss-2 developer stage, native pixel pitch."""
from pathlib import Path
from PIL import Image, ImageDraw
import random

ROOT = Path(__file__).resolve().parents[2] / "abbey4" / "art"
image = Image.new("RGBA", (56, 76))
d = ImageDraw.Draw(image)
# Low altar-footing, stone idol with steep shoulders and recessed mask.
# The shared ground pivot is (28, 63), at the centre of its plinth.
def poly(points, ink):
    d.polygon(points, fill=ink)

poly([(7,59),(13,54),(43,54),(49,59),(49,67),(42,71),(13,71),(7,67)], "#4b4945")
poly([(7,59),(14,54),(42,54),(49,59),(42,62),(14,62)], "#716d62")
poly([(7,60),(14,63),(14,71),(7,67)], "#57544c")
poly([(42,63),(49,60),(49,67),(42,71)], "#373735")
poly([(16,31),(40,31),(43,53),(39,59),(17,59),(13,53)], "#68645b")
poly([(18,31),(26,35),(24,53),(17,58),(14,53)], "#807a6b")
poly([(32,35),(40,31),(43,53),(39,58),(34,54)], "#494743")
poly([(14,26),(21,20),(35,20),(42,26),(39,39),(33,46),(23,46),(17,39)], "#665e52")
poly([(14,26),(21,20),(25,23),(24,36),(17,39)], "#8a8170")
poly([(35,20),(42,26),(39,39),(33,46),(32,34)], "#4b4540")
poly([(19,7),(27,3),(36,7),(40,15),(37,26),(28,31),(19,26),(16,15)], "#726a5c")
poly([(19,7),(27,3),(28,14),(23,23),(19,26),(16,15)], "#8c8370")
poly([(36,7),(40,15),(37,26),(28,31),(32,22),(32,13)], "#514940")
poly([(20,15),(24,14),(26,17),(24,18),(20,17)], "#302d29")
poly([(30,17),(33,14),(36,15),(36,17),(32,18)], "#302d29")
poly([(27,15),(29,15),(30,22),(26,23)], "#9a907a")
d.line([(24,25),(28,26),(33,24)], fill="#3c372e", width=1)
d.line([(18,37),(25,42),(31,42),(38,36)], fill="#9a8b72", width=1)
d.line([(26,8),(25,13),(27,15)], fill="#50483f")
d.line([(34,45),(31,49),(33,53),(30,59)], fill="#44413b")
d.line([(10,64),(15,66),(18,66)], fill="#3e3a34")
# Restrained native stipple, only inside existing opaque clusters.
rng = random.Random(1602)
material = Image.new("RGBA", image.size)
for y in range(image.height):
    for x in range(image.width):
        r,g,b,a = image.getpixel((x,y))
        if not a:
            continue
        jitter = rng.choice((-8,-4,0,0,0,4,8)) if (x+y)%2==0 else 0
        image.putpixel((x,y), (max(0,r+jitter),max(0,g+jitter),max(0,b+jitter),255))
        # Matte stone with simple directional material, same alpha mask.
        nx = 110 if x < 23 else 145 if x > 33 else 128
        ny = 142 if y > 55 else 128
        material.putpixel((x,y),(nx,ny,24,255))
image.save(ROOT / "idol_developer.png")
material.save(ROOT / "idol_developer_spec.png")
