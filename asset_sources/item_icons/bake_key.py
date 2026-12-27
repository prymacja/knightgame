#!/usr/bin/env python3
"""Paint one native ornate brass warded key without rewriting the approved atlas."""
from pathlib import Path
from PIL import Image,ImageDraw
out=Path(__file__).resolve().parents[2]/"abbey4/art/item_icons/key.png"
im=Image.new("RGBA",(32,32))
d=ImageDraw.Draw(im)
# Warm tarnished brass, with cooler recesses and a few bright edge glints.
dark="#463b26"; shadow="#65502d"; mid="#91723b"; lit="#c09a53"; high="#e0b972"; worn="#a28349"; green="#756d47"; spec="#e9ce8a"
# Three-dimensional diagonal stem and the separate casting collar.
d.polygon([(17,11),(20,14),(7,28),(4,25)],fill=shadow)
d.line([(17,12),(5,24)],fill=lit,width=2)
d.line([(19,14),(7,27)],fill=dark)
d.line([(16,14),(6,24)],fill=worn)
# Warded bit: broad shoulder reaches across the shaft. Distinct notched
# teeth, cut from an oblique plane and backed by darker sidewall pixels.
d.polygon([(10,18),(15,23),(14,24),(12,23),(11,24),(13,26),(10,29),(6,25)],fill=dark)
d.polygon([(10,19),(14,23),(13,24),(12,22),(10,24),(12,26),(10,28),(7,25)],fill=mid)
d.line([(10,19),(13,22),(13,23)],fill=lit)
d.line([(10,24),(11,25),(10,27)],fill=lit)
d.point((9,25),fill=green);d.point((11,26),fill=shadow)
# Turned ring and swell at the neck of the key.
d.polygon([(15,13),(17,11),(20,14),(18,16)],fill=shadow)
d.line([(15,13),(17,11),(18,12)],fill=high)
d.line([(15,14),(17,16)],fill=lit)
d.line([(18,15),(19,14)],fill=dark)
# Bow: medieval quatrefoil of four joined rounded lobes, one open central
# aperture with three clover-like subsidiary openings carved in the casting.
d.polygon([(20,3),(23,3),(25,5),(27,5),(29,7),(29,10),(27,12),(25,12),(24,15),(21,15),(19,13),(17,13),(16,11),(16,8),(18,6),(19,6)],fill=shadow)
d.polygon([(20,3),(23,3),(25,5),(27,5),(28,7),(28,9),(26,11),(24,11),(23,14),(21,14),(19,12),(17,12),(16,10),(17,8),(19,6)],fill=mid)
d.line([(17,9),(18,7),(20,6),(20,4),(22,3),(23,4)],fill=lit)
d.line([(24,5),(26,5),(27,6),(28,7)],fill=lit)
d.line([(17,10),(18,12),(20,12),(21,14)],fill=lit)
d.line([(23,14),(24,12),(26,11),(28,9)],fill=dark)
# Distinct quatrefoil negative space. Hard transparent native cells with
# a brighter inner bevel, rather than a black painted hole.
void=(0,0,0,0)
d.polygon([(21,5),(22,5),(23,6),(23,7),(24,8),(25,7),(26,7),(27,8),(26,9),(24,9),(23,10),(23,11),(22,12),(21,11),(21,10),(20,9),(19,10),(18,9),(19,8),(20,8),(21,7)],fill=void)
d.point((20,5),fill=high);d.point((18,8),fill=high)
d.point((24,6),fill=high);d.point((25,10),fill=lit)
d.point((22,13),fill=high)
# Small wear speckles in cast edge; no detached glints, no quantity clash.
for p,c in [((21,4),spec),((17,11),high),((20,10),shadow),((15,16),high),((11,19),lit),((6,24),high),((8,24),worn),((28,8),green),((23,13),green)]:
    if im.getpixel(p)[3]:d.point(p,fill=c)
# Preserve fully transparent quantity corner and exact native binary alpha.
assert im.getbbox() and im.getbbox()[0]>=2 and im.getbbox()[1]>=2 and im.getbbox()[2]<=30 and im.getbbox()[3]<=30
im.save(out,optimize=True)
