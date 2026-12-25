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

# A forked yellow flame eating through rust-red embers, with the
# central tongue leaning into the surrounding flame instead of a glyph outline.
fire = pixels(base(1), [
    '................',
    '........r.......',
    '.......ro.......',
    '......roy...r...',
    '...r..oyy..or...',
    '...rr.oyg.ryr...',
    '...ro.oyy.oyr...',
    '..roryygyoygr...',
    '..royygWyyyyor..',
    '.royyygWWgyoor..',
    '.roygWWWWggyor..',
    '.rrygWWgWgyyorr.',
    '..roygggggyyrr..',
    '..rroyooyorr....',
    '....rrrrorr.....',
    '................',
], {'r':'753623','o':'b85530','y':'df8841','g':'e8b365','W':'f8dca0'})

# Diseased eye: the iris is still visible through jaundiced sclera,
# ragged blood-red lids and clustered blistered flesh, not a medical logo.
disease = pixels(base(2), [
    '...qqmmqqmqq....',
    '.qmmvmmrrvmq.q..',
    'qmvhmmrprmvmqq..',
    'qmvrrlmmrrvmmq..',
    'mmvrrrrrrrvmvmq.',
    'qmrdddddrrrmmmq.',
    'mrdsssiissddrvq.',
    'rdsswIbBiwwsdrmq',
    'rdswwIBbIwwsdrmq',
    'mrdssIlIwsddrvq.',
    'qmrdddddddrrmmq.',
    '.qmrprrrrvvrmq..',
    '.qmvmmrplrvmqq..',
    '..qmrvmrmmvqq...',
    '...qqmqqmqq.....',
    '................',
], {'q':'44332b','m':'765049','v':'965a4d','h':'bd806a','r':'6b302c','p':'c28676','l':'b8917c','d':'552f28','s':'ae9a77','w':'dac6a0','i':'8a7952','I':'665542','B':'26231b','b':'3d3224'})

# A pale, blotched fungus with an asymmetric cap dipped in green poison.
# The hanging single drop and drip trails share the cap's luminous poison
# ramp, while the stalk retains the same earthy cloth/bone colors as items.
poison = pixels(base(3), [
    '................',
    '......bbgbb.....',
    '....bgggggyb....',
    '...bgyywgybg....',
    '..bgwwgyggggb...',
    '.bgyggggwgoggb..',
    '.bbggoyggooogb..',
    '..bggggoooogbb..',
    '....bbtaobb.g...',
    '......tao...g...',
    '......tao..gy...',
    '......taa..ygb..',
    '......taa...b...',
    '.....ttaa.......',
    '.....bttab......',
    '................',
], {'b':'394126','o':'5c7133','g':'83974a','y':'b1b96a','w':'dad4a1','t':'8a795d','a':'a6976c'})

OUT.mkdir(parents=True, exist_ok=True)
for name, image in [('burning',fire),('diseased',disease),('poisoned',poison)]:
    image.save(OUT / f'{name}.png', optimize=False)
