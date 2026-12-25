#!/usr/bin/env python3
"""Authored 20-native-texel condition medallions. No interpolation or resampling."""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[2] / 'abbey4/art/status_icons'
PITCH = 20

def base(seed):
    im = Image.new('RGBA', (PITCH, PITCH), '#201d17')
    d = ImageDraw.Draw(im)
    # Worn inset gilt, against the same charcoal field as the vitals.
    d.line([(0, 0), (19, 0)], fill='#9a8358')
    d.line([(0, 1), (0, 19)], fill='#92774e')
    d.line([(1, 19), (19, 19)], fill='#69523b')
    d.line([(19, 1), (19, 18)], fill='#70593c')
    for i in [3, 10, 15]:
        d.point((i, 0), fill='#b49a65')
        d.point((0, (i+seed)%18+1), fill='#b49a65')
        d.point((19, (i+seed*3)%18+1), fill='#4e4130')
    d.point((0,0),fill='#69523b'); d.point((19,19),fill='#514231')
    d.rectangle((1,1,18,18), fill='#2a251e')
    return im

def pixels(im, rows, ink, at=(2,2)):
    assert len(rows)==16, len(rows)
    for y,row in enumerate(rows):
        assert len(row)==16, (y,row,len(row))
        for x,key in enumerate(row):
            if key!='.': im.putpixel((x+at[0],y+at[1]), tuple(bytes.fromhex(ink[key]))+(255,))
    return im

# A kneeling person in a full field of flame, face raised and both
# elbows bent upwards. The only near-black pixels belong to the figure.
# Broad forked flames and staggered brighter cores reach the inner rim.
fire = base(1)
d = ImageDraw.Draw(fire)
d.rectangle((1,1,18,18), fill='#c26a31')
for points in [
    [(1,18),(1,4),(3,7),(4,2),(5,5),(5,10),(7,6),(8,1),(10,4),(10,9),(12,5),(13,1),(15,6),(16,4),(18,1),(18,18)],
    [(1,18),(1,10),(3,12),(4,6),(6,9),(8,4),(9,9),(11,11),(13,6),(14,10),(17,5),(16,12),(18,10),(18,18)],
]:
    d.polygon(points, fill=('#e29445' if points[1][1]==4 else '#ebae55'))
d.polygon([(1,18),(1,15),(3,16),(5,10),(6,14),(7,12),(8,7),(10,13),(12,9),(13,13),(15,8),(16,13),(18,12),(18,18)],fill='#f0c16f')
d.polygon([(2,18),(4,16),(7,17),(9,14),(11,17),(13,15),(16,17),(18,15),(18,18)],fill='#f8d994')
# Raised hands, visible bent elbows, bowed knees, and feet behind them.
# The warm shaded edge is painted only on the figure itself.
rows = [
    '................',
    '....H.......H...',
    '....HH.....HH...',
    '....HS.HH..HS...',
    '....HS.HHH.HS...',
    '....HS.HHHHHS...',
    '.....HHHHHHH....',
    '......HHHHS.....',
    '......HHHHS.....',
    '......HHHHS.....',
    '......HHHHHS....',
    '......HHHHHHS...',
    '....HHHHHHHHHS..',
    '...HHHHHSSHHHS..',
    '..HHHSSSSHHHS...',
    '..SSSSSSSSSS....',
]
fire=pixels(fire,rows,{'H':'33241e','S':'59382a'})

# Full-bleed living tissue; restrained clustered surface irregularities
# instead of randomly isolated dots. The eye is an uncovered circular globe.
def field(kind):
    im = base(2 if kind == 'disease' else 3)
    draw = ImageDraw.Draw(im)
    if kind == 'disease':
        colors = ['#71453f','#8b554a','#a46d5b','#b7806a','#975749']
    else:
        colors = ['#77604b','#95765e','#af8d73','#c49f80','#a17b65']
    draw.rectangle((1,1,18,18), fill=colors[2])
    # Broad upper-left highlight and shadowed lower/right folds.
    draw.polygon([(1,1),(14,1),(11,4),(7,5),(5,9),(1,12)], fill=colors[3])
    draw.polygon([(1,14),(6,12),(11,15),(15,12),(18,9),(18,18),(1,18)], fill=colors[1])
    draw.polygon([(10,18),(14,15),(18,14),(18,18)], fill=colors[0])
    for pts in [[(3,3),(4,2),(5,2)],[(1,7),(2,6)],[(12,2),(14,3),(15,3)],
                [(15,6),(16,7),(18,7)],[(3,15),(4,16),(5,16)],[(8,17),(10,17)]]:
        draw.line(pts, fill=colors[4])
    return im

# Poison: connected subcutaneous vascular branches, not a potion or fungus.
poison=field('poison')
d=ImageDraw.Draw(poison)
for pts in [[(0,0),(1,2),(4,5),(5,9),(9,12),(10,16),(13,19)],
            [(4,5),(8,5),(11,3),(14,0)],[(9,12),(13,9),(17,9),(19,7)],
            [(5,9),(3,12),(2,16),(1,19)],[(13,9),(13,6),(15,4),(19,3)],
            [(10,16),(15,16),(19,14)],[(8,5),(9,8),(11,9)]]:
    # A muted olive soft edge wherever space permits, plus a raised narrow vein.
    d.line(pts,fill='#768052',width=2)
    d.line(pts,fill='#425934',width=1)
for pts in [[(2,3),(4,5),(5,8)],[(5,9),(8,11),(9,12)],[(9,12),(10,15)],
            [(6,5),(8,5),(11,3)],[(13,9),(16,9)],[(3,12),(2,15)],[(13,8),(14,6)],[(12,16),(15,16)]]:
    d.line(pts,fill='#94a05b',width=1)
# Preserve the established narrow rim; skin meets its inner edge everywhere.
frame=base(3)
for i in range(20):
    for edge in [(i,0),(i,19),(0,i),(19,i)]:poison.putpixel(edge,frame.getpixel(edge))

# Diseased: inflamed, bloodshot eye, the sclera unmistakably circular
# without eyelids. A tiny pupil and conspicuous white ring read as panic.
disease=field('disease')
d=ImageDraw.Draw(disease)
for pts in [[(2,5),(5,6),(7,9)],[(15,2),(12,5),(11,7)],[(18,12),(15,11),(13,10)],
            [(3,17),(5,14),(7,13)],[(13,18),(12,15),(11,13)]]:
    d.line(pts,fill='#794139',width=2)
    d.line(pts,fill='#af6555')
d.ellipse((3,3,16,16),fill='#74453e')
d.ellipse((4,4,15,15),fill='#b5a080')
d.ellipse((5,5,14,14),fill='#d4c3a0')
d.ellipse((5,5,12,12),fill='#e4cfaa')
# Local vermilion vessels on the sclera, not eyelid outlines.
for pts in [[(7,5),(7,7),(8,8)],[(14,8),(12,9)],[(6,12),(8,11)],[(12,14),(11,12)]]:
    d.line(pts,fill='#ad7666')
d.ellipse((8,7,12,11),fill='#6b7350')
d.ellipse((9,8,11,10),fill='#423e29')
d.point((10,9),fill='#211e19')
d.point((9,8),fill='#e6d5b3')

OUT.mkdir(parents=True, exist_ok=True)
for name, image in [('burning',fire),('diseased',disease),('poisoned',poison)]:
    image.save(OUT / f'{name}.png', optimize=False)
