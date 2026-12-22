#!/usr/bin/env python3
"""Paint Lord's Will inventory objects directly on a 32 x 32 RGBA texel grid.
No supersampling, interpolation, external sprites, or anti-aliasing. The
brushes below use hard native-pixel polygons, limited material ramps,
small ordered-dither boundaries and hand-placed chipped/surface details.
Regenerate from the repository root with Python 3 and Pillow.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import hashlib, json, math, sys
ROOT = Path(__file__).resolve().parents[2]
SIZE = 32
COLS = 8
# Ink-heavy, torchlit material ramps. Black is material-tinted, not a
# universal RGB outline; strong separations between each shade behave like
# gouache over a dark woodcut. Bright pigments occur on a small lit facet.
def ramp(s): return tuple('#'+v for v in s.split())
IRON=ramp('101311 232b27 414d40 687363 9b9f84 d2c9a0')
STEEL=ramp('101619 202c2e 404e4e 6f7d75 a3b1a1 e2d9be')
BRONZE=ramp('170e09 342218 62412c 986c40 c6a167 e5c994')
WOOD=ramp('160f0a 352218 67462d 986c42 c09a64 e1bf88')
BARK=ramp('11160f 292d1b 474b2d 746f45 9e8e5e c9b77d')
LEATHER=ramp('170d0b 371c16 623726 936045 bf8d64 e1b78b')
PADDING=ramp('19160d 3e3421 6a5434 988053 c0a36e e8c995')
LINEN=ramp('17170d 36311e 655b3b 9e9066 cec09a f1debc')
RUST=ramp('170b09 381814 672c22 9d4731 c9744c e7ad76')
BLOOD=ramp('170a0b 390e14 6b2026 a13b39 cd6656 e6a17e')
GREEN=ramp('0d160f 202d1f 394d32 667b4c 95a373 c3ca99')
HERB=ramp('14170c 2f3420 515535 848355 b1a478 d9cba1')
GOLD=ramp('1a1107 422c13 78501e b38438 d5b268 f4d18e')
BREAD=ramp('170e09 412819 79472a ac733d d1a45a edcc8a')
CHEESE=ramp('211707 503718 88652b b9994c e1c172 f2dfa8')
BONE=ramp('17180f 3c3a23 6d6c48 a19d74 d1cca5 f6e5bb')
CLAY=ramp('190f0c 3e281e 6d4735 9c6c4c c19569 e5bc8d')
GLASS=ramp('0e1714 243d32 436453 719381 9fbaa4 e0e0b9')
WATER=ramp('0b1417 16343a 325c63 609099 99bcbe e2e4c9')
OIL=ramp('1a1207 382914 745328 ab8440 d0ae65 f2d28d')
PURPLE=ramp('140f1a 32203b 603e67 956c91 bd96b6 e9d1da')
AMBER=ramp('190c06 472611 7d461d b67c36 e1b65e f5d58b')
FLESH=ramp('190b0b 421b19 743d32 ac6a54 d39677 efbe96')
COOKED=ramp('180e08 41271a 6e452b a06b3d c89b5b e7c28c')
PARCHMENT=ramp('1b1509 3d301b 735d36 a58b51 d1b679 f0dbaa')
FLAME=ramp('39150c 773218 a9501d d28a38 f0bc62 fff0b2')
BAYER=((0,8,2,10),(12,4,14,6),(3,11,1,9),(15,7,13,5))

class Icon:
    def __init__(self,id):
        self.id=id; self.im=Image.new('RGBA',(SIZE,SIZE)); self.d=ImageDraw.Draw(self.im); self.s=int.from_bytes(hashlib.sha256(id.encode()).digest()[:4],'little')
    def poly(self,pts,col): self.d.polygon(pts,fill=col)
    def line(self,pts,col,w=1): self.d.line(pts,fill=col,width=w)
    def point(self,pt,col): self.d.point(pt,fill=col)
    def rect(self,b,col): self.d.rectangle(b,fill=col)
    def ellipse(self,b,col): self.d.ellipse(b,fill=col)
    def texture(self,pts,pal,lo=1,hi=4,axis=(.5,.7),grain=.08):
        """Draw a hard plane with an abrupt shadow terminator and engraved rim.

        The shade bands are native, not resampled. One clustered dither
        band separates the lit side from its large near-black shadow.
        Stepped highlights and occasional directional hatches describe the
        material; a dark return edge separates adjacent planes.
        """
        mask=Image.new('1',(SIZE,SIZE)); ImageDraw.Draw(mask).polygon(pts,fill=1)
        corners=[x*axis[0]+y*axis[1] for x,y in pts]; a,b=min(corners),max(corners); b=max(b,a+1)
        span=b-a
        for y in range(SIZE):
            for x in range(SIZE):
                if not mask.getpixel((x,y)): continue
                q=(x*axis[0]+y*axis[1]-a)/span
                # Intentionally plateaulike light ramps instead of smooth
                # gradients: small narrow highlight, broad lit face, deep
                # relief shadow. Dither clustered only at the terminators.
                bands=(.98,.78,.60,.27,.10,0.)
                boundaries=(.14,.36,.53,.73,.89)
                shade=sum(q>=edge for edge in boundaries)
                z=round(lo+(hi-lo)*bands[shade])
                # Dots occupy only the steps between solid planes. On a
                # narrow stroke a dither boundary makes no sense.
                if span>=7:
                    for idx,edge in enumerate(boundaries):
                        distance=(q-edge)*span
                        if abs(distance)<.72:
                            near=round(lo+(hi-lo)*bands[idx])
                            far=round(lo+(hi-lo)*bands[idx+1])
                            z=near if (distance+.72)/1.44<=BAYER[y%4][x%4]/16 else far
                            break
                # Select dark material contact edges on the away side. A
                # bright lit return is retained, instead of a uniform halo.
                missing=[(x+dx,y+dy) for dx,dy in [(1,0),(0,1),(-1,0),(0,-1)] if not (0<=x+dx<SIZE and 0<=y+dy<SIZE and mask.getpixel((x+dx,y+dy)))]
                if span>=5 and missing and q>.42:
                    z=min(z,max(0,lo))
                h=(x*73856093 ^ y*19349663 ^ self.s)&0xffffffff
                # Sparse bias toward the shadow direction; streaks are
                # clustered in the face rather than floating over edges.
                if q>.36 and (x+2*y+(self.s%5))%9==0 and h%17<6 and span>=9: z-=1
                elif h%113 < int(grain*113): z-=1
                self.point((x,y),pal[max(0,min(5,z))])

    def ink_finish(self):
        """Re-engrave the silhouette on its *own* pixel grid. Preserve
        one-pixel stems, steel edges, sparks and other slender forms.
        The contour is 1 px, materially colored, and discontinuous
        across a torch-facing upper rim. No extra alpha or scaling.
        """
        old=self.im.copy()
        for y in range(SIZE):
            for x in range(SIZE):
                c=old.getpixel((x,y))
                if not c[3]: continue
                ns=[old.getpixel((x+dx,y+dy))[3] if 0<=x+dx<SIZE and 0<=y+dy<SIZE else 0 for dx,dy in [(-1,0),(1,0),(0,-1),(0,1)]]
                # Fine stems, hafts and sparks shouldn't vanish.
                if sum(n>0 for n in ns)<=1 or (not ns[0] and not ns[1]) or (not ns[2] and not ns[3]): continue
                # Lower and right-facing boundary is the strongest line;
                # protect a bright top/left face and antique metal glints.
                if all(ns): continue
                r,g,b,_=c
                lum=(3*r+6*g+b)/10
                factor=.40 if not ns[1] or not ns[3] else (.67 if lum>110 else .55)
                if self.id=='torch' and r>180 and r>b*1.6 and g>100 and y<12: continue
                if not ns[2] and ns[1] and lum>=165: continue
                self.point((x,y),(max(8,int(r*factor)),max(7,int(g*factor)),max(6,int(b*factor)),255))
    def faceted(self,pts,pal,faces,edge=None):
        self.texture(pts,pal,1,4,grain=.05)
        for sub,lo,hi in faces: self.texture(sub,pal,lo,hi,grain=.04)
        if edge: self.line(edge,pal[4])
    def chip(self,x,y,pal):
        self.point((x,y),pal[1]); self.point((x+1,y+1),pal[3])

def sword(g,great=False):
    # The rig has a slim straight double-edged blade, a modest crossguard
    # and a compact pommel. Do not invent a broad fantasy cleaver.
    if great:
        blade=[(12,17),(25,4),(30,1),(28,7),(15,21)]
        bright=[(12,17),(25,4),(30,1),(14,19)]
        dark=[(14,19),(30,1),(28,7),(15,21)]
        grip=[(2,27),(10,18),(14,20),(5,30)]
        guard=[(8,13),(10,12),(21,23),(19,25)]
    else:
        blade=[(9,20),(24,5),(30,1),(26,8),(13,23)]
        bright=[(9,20),(24,5),(30,1),(11,21)]
        dark=[(11,21),(30,1),(26,8),(13,23)]
        grip=[(2,27),(8,21),(11,22),(5,29)]
        guard=[(6,17),(7,16),(16,25),(15,26)]
    g.poly(blade,STEEL[0]);g.texture(bright,STEEL,2,5,axis=(-.5,.5),grain=.02);g.texture(dark,STEEL,1,3,axis=(.7,.3),grain=.02)
    g.line([bright[0],bright[1],bright[2]],STEEL[5])
    g.line([dark[0],(26,5)],STEEL[3])
    g.point((22,8),STEEL[1]);g.point((17,13),STEEL[2]);g.point((18,12),STEEL[4])
    g.poly(grip,LEATHER[0]);g.line([(4,27),(10,20 if great else 22)],LEATHER[4])
    for i in range(0,8 if great else 5,2):g.line([(4+i,26-i),(6+i,28-i)],LEATHER[1])
    g.poly(guard,BRONZE[1]);g.line([guard[0],guard[2]],BRONZE[5]);g.point(guard[1],BRONZE[4])
    g.poly([(1,27),(3,25),(6,28),(4,30),(2,29)],STEEL[1]);g.line([(1,27),(3,26),(5,28)],STEEL[5])

def spear(g):
    # One native thin wooden shaft running almost the entire diagonal.
    # Small, symmetrical socket and leaf head, matching Wardrobe's leaf.
    g.line([(2,29),(24,7)],WOOD[0],3);g.line([(2,28),(24,6)],WOOD[4])
    g.line([(4,28),(22,10)],WOOD[2]);g.point((6,25),WOOD[5]);g.point((15,16),WOOD[3])
    g.poly([(21,11),(20,9),(23,5),(30,1),(27,8),(24,10),(22,10)],STEEL[0])
    g.poly([(21,9),(23,5),(30,1),(23,9)],STEEL[4]);g.poly([(23,9),(30,1),(27,8),(24,10)],STEEL[2])
    g.line([(21,9),(24,5),(30,1)],STEEL[5]);g.line([(21,12),(24,9)],IRON[4],2)
    g.point((21,11),STEEL[5]);g.point((18,13),BRONZE[3])

def mace(g):
    # The real held mace is a long, narrow haft with a compact four-row
    # flanged iron head (not the oversized spiked ball of the first pass).
    g.poly([(1,28),(23,6),(26,9),(4,30)],WOOD[0])
    g.line([(2,28),(24,6)],WOOD[4]);g.line([(3,29),(23,9)],WOOD[2])
    g.line([(2,28),(8,22)],LEATHER[3],2)
    for x,y in [(3,28),(5,26),(7,24)]:g.line([(x-1,y),(x+1,y+1)],LEATHER[0])
    g.line([(2,29),(4,30)],BRONZE[3]);g.line([(8,22),(10,24)],IRON[2]);g.point((8,22),BRONZE[4])
    # Small iron head sits orthogonal to the haft, not a decorative crown.
    pts=[(21,5),(24,2),(27,2),(30,5),(30,8),(27,11),(24,11),(21,8)]
    g.poly(pts,IRON[0])
    g.poly([(21,5),(24,2),(27,3),(24,6)],STEEL[4])
    g.poly([(24,6),(27,3),(30,5),(27,8)],IRON[2])
    g.poly([(21,5),(24,6),(24,10),(21,8)],STEEL[2])
    g.poly([(24,6),(27,8),(30,8),(27,11),(24,11)],IRON[1])
    g.line([(22,5),(24,3),(26,3)],STEEL[5]);g.line([(24,4),(25,7),(28,9)],IRON[0])
    g.line([(27,4),(29,5),(28,6)],STEEL[3]);g.point((24,9),STEEL[5]);g.point((27,8),STEEL[4])

def torch(g):
    g.poly([(7,29),(4,26),(16,9),(20,12)],WOOD[1]);g.line([(6,27),(17,12)],WOOD[4],2);g.line([(8,26),(17,14)],WOOD[2]);g.line([(5,27),(8,28)],WOOD[0]);
    g.poly([(14,13),(15,8),(19,5),(24,9),(22,14),(18,16)],LEATHER[1]);
    for a,b in [((14,11),(22,14)),((16,8),(23,12)),((17,7),(21,8))]: g.line([a,b],LINEN[2])
    g.poly([(15,9),(14,6),(17,2),(18,5),(23,1),(23,5),(27,3),(26,9),(23,12),(19,12)],FLAME[1]);g.poly([(17,9),(18,5),(20,7),(23,3),(23,8),(25,6),(24,10),(20,12)],FLAME[3]);g.poly([(20,11),(20,9),(22,7),(23,10)],FLAME[5]);g.point((17,3),FLAME[4]);g.point((27,1),FLAME[3])

def lantern(g):
    # Tall caged lantern stamped in the live rig: narrow arch handle,
    # brass roof and foot, dark fine ribs framing one glowing wick.
    g.line([(11,9),(11,5),(14,2),(18,2),(21,5),(21,9)],IRON[0],3)
    g.line([(12,5),(15,3),(18,3),(20,5)],BRONZE[5]);g.line([(20,5),(20,9)],BRONZE[2])
    g.poly([(8,11),(11,7),(21,7),(24,10),(24,12),(8,12)],IRON[0])
    g.poly([(8,10),(11,8),(21,8),(23,10)],BRONZE[4]);g.line([(10,11),(22,11)],BRONZE[1])
    g.poly([(9,12),(22,12),(22,24),(24,26),(22,29),(8,29),(7,26),(9,24)],IRON[0])
    g.poly([(11,13),(20,13),(21,24),(10,24)],OIL[1])
    g.texture([(11,14),(15,13),(15,24),(11,23)],OIL,1,3)
    g.texture([(17,13),(20,13),(20,23),(17,24)],OIL,0,3)
    g.poly([(12,23),(12,20),(14,16),(15,19),(17,20),(18,23)],FLAME[3]);g.point((14,20),FLAME[5]);g.point((15,22),FLAME[5])
    for x in (9,16,22):g.line([(x,12),(x,24)],IRON[0],2);g.line([(x,12),(x,22)],BRONZE[3 if x!=22 else 1])
    g.line([(8,25),(10,24),(22,24),(24,26)],BRONZE[3]);g.poly([(7,26),(24,26),(22,29),(9,29)],BRONZE[1]);g.line([(8,26),(22,26)],BRONZE[4]);g.point((9,13),BRONZE[5])
    g.point((16,13),IRON[4]);g.point((9,22),BRONZE[4])

def shield(g,kind):
    if kind=='buckler':
        # The real buckler is notably smaller than a heater shield, a
        # hand-sized iron disc with one dominant raised central boss.
        g.poly([(9,8),(13,5),(20,5),(25,9),(27,14),(25,21),(21,25),(14,27),(8,23),(5,18),(5,13)],IRON[0])
        g.texture([(9,9),(13,6),(20,6),(25,10),(26,14),(24,21),(20,24),(14,26),(9,22),(6,18),(6,13)],STEEL,1,4,axis=(.7,.5))
        g.line([(7,13),(9,9),(13,6),(20,6)],STEEL[5]);g.line([(26,14),(24,21),(20,25),(14,26)],IRON[1])
        g.poly([(12,11),(16,9),(20,11),(22,15),(21,19),(17,22),(12,20),(10,16)],IRON[0])
        g.texture([(11,15),(13,11),(17,10),(20,12),(21,16),(19,19),(15,21),(12,18)],STEEL,1,5,axis=(.6,.6))
        g.line([(12,14),(13,12),(16,10),(18,11)],STEEL[5]);g.line([(20,18),(17,21),(13,19)],IRON[1])
        for x,y in [(9,11),(22,10),(24,18),(12,23),(7,18)]:g.point((x,y),IRON[4]);g.point((x,y+1),IRON[0])
        return
    pts=[(5,4),(13,3),(27,5),(27,14),(24,20),(19,26),(15,30),(10,25),(6,18),(4,12)]
    g.texture(pts,IRON if kind=='shield' else BARK,1,5,grain=.05)
    inner=[(7,6),(13,5),(25,7),(25,14),(22,19),(18,24),(15,27),(11,23),(8,17),(6,12)]
    if kind=='wooden_shield':
        g.texture(inner,WOOD,1,4,grain=.1);g.poly([(7,7),(9,7),(10,18),(10,22),(8,17)],WOOD[1]);g.line([(13,6),(14,17),(14,26)],WOOD[1]);g.line([(15,6),(16,16),(16,25)],WOOD[3]);g.line([(21,7),(21,19),(18,24)],WOOD[1]);g.line([(8,11),(10,10),(10,17)],WOOD[4]);g.point((18,20),WOOD[0])
    else:
        g.texture(inner,STEEL,1,4,axis=(.8,.5));g.poly([(15,5),(25,7),(25,14),(22,19),(18,24),(15,27),(15,17)],STEEL[2]);g.line([(15,6),(15,17),(15,25)],STEEL[4]);g.line([(16,9),(16,22)],STEEL[0]);g.line([(8,7),(12,6)],STEEL[5]);g.line([(8,15),(11,17)],IRON[1]);g.line([(18,9),(20,10)],STEEL[3]);g.chip(18,17,IRON)
    g.line([(5,5),(13,3),(24,5)],BRONZE[4]);g.line([(4,8),(5,16),(8,22)],BRONZE[3]);g.line([(26,7),(26,15),(23,21),(19,26),(15,29)],IRON[1]);
    for x,y in [(7,6),(13,5),(23,7),(7,13),(24,15),(11,23),(19,23)]:g.point((x,y),BRONZE[4]);g.point((x,y+1),IRON[0])

def helmet(g,kind):
    if kind=='cap':
        pts=[(5,17),(5,12),(8,6),(14,4),(20,5),(25,9),(27,15),(25,22),(21,23),(18,18),(10,19),(8,24),(5,23)]
        g.texture(pts,LEATHER,1,4);g.texture([(5,17),(8,8),(14,5),(14,16),(10,19),(8,24),(5,23)],WOOD,1,3);g.line([(14,5),(14,9),(13,16)],LEATHER[5]);g.line([(7,17),(11,15),(18,16),(25,18)],LEATHER[1],2);g.line([(9,17),(18,16),(25,18)],LEATHER[3]);g.line([(7,21),(7,26)],LEATHER[1]);g.point((8,23),BRONZE[4]);return
    if kind=='coif':
        pts=[(5,16),(5,11),(8,5),(13,3),(19,3),(24,7),(27,13),(27,23),(21,27),(15,29),(8,27),(4,23)]
        g.texture(pts,IRON,1,4)
        for y in range(5,28,2):
            for x in range(5+(y%4==1),27,3):
                if g.im.getpixel((x,y))[3]:g.point((x,y),IRON[4 if x<16 else 3]);g.point((x,y+1),IRON[1]) if g.im.getpixel((x,y+1))[3] else None
        g.poly([(11,11),(15,8),(21,10),(22,15),(20,21),(13,21),(10,18)],IRON[0]);g.line([(11,12),(15,9),(20,10)],STEEL[4]);g.line([(11,18),(13,22),(20,22)],IRON[2]);return
    if kind=='nasal':
        pts=[(4,17),(8,8),(15,3),(21,6),(27,13),(28,18),(24,21),(20,20),(19,26),(16,27),(15,20),(8,20)]
        g.faceted(pts,STEEL,[([(4,17),(8,8),(15,3),(15,17),(8,19)],2,5), ([(15,3),(21,6),(27,13),(28,18),(15,17)],1,3)])
        g.poly([(8,17),(15,16),(24,17),(24,20),(18,20),(18,26),(16,28),(14,26),(14,20),(7,20)],IRON[1]);g.line([(7,17),(13,17),(18,17),(24,18)],BRONZE[4]);g.line([(16,18),(16,26)],STEEL[5]);g.line([(9,10),(14,5)],STEEL[5]);g.point((20,13),IRON[1]);return
    pts=[(6,7),(12,4),(21,4),(26,8),(27,24),(22,28),(10,28),(5,24)]
    g.texture(pts,STEEL,1,4,axis=(.8,.3));g.texture([(6,7),(12,4),(21,4),(26,8),(21,10),(10,10)],STEEL,2,5);g.poly([(20,10),(26,8),(27,24),(22,28),(20,23)],IRON[2]);g.line([(7,7),(12,5),(20,5)],STEEL[5]);g.line([(8,11),(8,24),(12,26)],STEEL[4]);
    g.poly([(7,13),(13,13),(15,14),(16,13),(23,13),(25,14),(25,16),(7,16)],IRON[0]);g.line([(8,16),(13,16),(16,17),(23,16)],STEEL[3]);
    for x,y in [(12,19),(16,19),(20,19),(14,22),(18,22),(22,22)]:g.rect((x,y,x+1,y+1),IRON[1]);g.point((x,y+1),STEEL[3])
    g.line([(9,26),(16,27),(21,27)],IRON[1]);g.chip(9,19,STEEL)
    if kind=='reinforced_helm':
        g.poly([(6,9),(12,6),(22,6),(26,9),(23,11),(10,11)],BRONZE[2]);g.line([(8,9),(12,7),(22,7)],BRONZE[4]);g.line([(15,8),(15,23)],BRONZE[3],2);g.line([(15,9),(15,12)],BRONZE[5]);g.line([(10,25),(21,25)],BRONZE[3],2);g.point((12,25),BRONZE[5]);g.point((20,25),BRONZE[5])

def garment(g,kind):
    if kind in ('chestplate','reinforced_cuirass'):
        pts=[(4,9),(10,5),(13,4),(19,4),(24,6),(28,10),(26,15),(23,19),(24,25),(20,28),(12,28),(8,25),(9,19),(6,15)]
        g.texture(pts,STEEL,1,4);g.texture([(5,9),(10,6),(13,8),(12,14),(7,16),(4,12)],IRON,1,4);g.texture([(21,7),(25,7),(28,10),(27,14),(24,16),(20,12)],IRON,1,3);g.line([(5,10),(10,7),(12,9)],STEEL[5]);g.line([(22,8),(26,9)],STEEL[4]);
        g.poly([(13,5),(19,5),(19,8),(16,10),(13,8)],IRON[0]);g.line([(12,8),(16,10),(20,8)],STEEL[4]);g.texture([(10,11),(16,10),(22,11),(22,17),(20,22),(12,22),(10,17)],STEEL,2,5,axis=(.9,.45));g.texture([(16,11),(22,11),(22,17),(20,21),(16,22)],STEEL,1,3);g.line([(16,11),(16,21)],STEEL[4]);g.line([(11,20),(15,23),(20,22)],IRON[2]);g.texture([(10,22),(21,22),(23,25),(20,28),(12,28),(9,25)],STEEL,1,4);g.line([(11,24),(20,24)],IRON[1]);g.line([(11,26),(20,26)],IRON[1]);g.point((11,13),STEEL[5]);g.chip(19,15,IRON)
        if kind=='reinforced_cuirass':
            g.line([(10,11),(16,14),(22,11)],BRONZE[2],2);g.line([(10,10),(16,13),(22,10)],BRONZE[4]);g.line([(10,15),(16,18),(22,15)],BRONZE[2],2);g.line([(10,14),(16,17),(22,14)],BRONZE[4]);g.line([(11,22),(16,20),(21,22)],BRONZE[3]);g.point((16,17),BRONZE[5]);g.point((13,25),BRONZE[4])
        return
    if kind=='tunic':
        pts=[(11,4),(15,3),(19,4),(27,8),(30,15),(25,19),(22,14),(23,25),(20,28),(12,28),(8,25),(10,14),(6,20),(1,15),(4,9)]
        g.texture(pts,GREEN,1,4);g.poly([(11,5),(15,4),(19,5),(18,8),(15,9),(12,8)],GREEN[0]);g.line([(4,10),(6,17)],GREEN[4]);g.line([(26,9),(24,16)],GREEN[2]);g.poly([(11,10),(13,13),(12,18),(10,24),(9,25),(10,14)],GREEN[0]);g.poly([(18,14),(20,16),(20,24),(22,26),(19,27)],GREEN[1]);g.line([(13,20),(12,26)],GREEN[4]);g.line([(9,17),(22,17)],LEATHER[1],3);g.line([(10,16),(22,16)],LEATHER[3]);g.rect((14,16,17,18),BRONZE[4]);g.point((15,17),LEATHER[0]);return
    pts=[(10,4),(14,3),(18,3),(23,5),(24,11),(22,16),(25,27),(19,29),(15,28),(9,29),(6,26),(9,16),(7,11),(7,6)]
    if kind=='surcoat':
        g.texture(pts,LINEN,1,4);g.texture([(16,5),(23,5),(24,11),(22,16),(25,27),(19,29),(16,28)],RUST,1,4)
        g.poly([(12,4),(16,4),(20,4),(20,7),(16,9),(12,7)],IRON[0]);g.line([(10,6),(8,10),(10,14)],LINEN[4]);g.line([(23,7),(24,11),(22,15)],RUST[1]);g.line([(15,9),(15,28)],LINEN[2]);g.poly([(12,18),(13,22),(11,28),(9,27)],LINEN[1]);g.poly([(20,17),(22,21),(24,27),(21,28)],RUST[1]);g.line([(7,27),(12,28)],LINEN[4]);
        # Reserved central seam, no literal coat of arms baked in.
        return
    if kind=='gambeson':
        g.texture(pts,PADDING,1,4);g.poly([(12,4),(16,4),(20,4),(20,7),(16,9),(12,7)],LEATHER[0]);
        for x in [9,13,17,21]:
            for y in range(9,27):
                if g.im.getpixel((x,y))[3] and g.im.getpixel((x+1,y))[3]:g.point((x,y),PADDING[1]);g.point((x+1,y),PADDING[4 if y%3!=0 else 3])
        for y in (8,13,19,25):
            for x in range(8,25):
                if g.im.getpixel((x,y))[3] and x%4!=3:g.point((x,y),PADDING[2])
        g.line([(9,7),(8,11),(10,15)],PADDING[5]);g.line([(10,18),(22,18)],LEATHER[1],2);g.rect((15,18,17,19),BRONZE[3]);return
    if kind=='mail':
        pts=[(11,4),(15,3),(19,4),(26,8),(30,14),(26,18),(23,16),(24,26),(20,29),(11,28),(7,26),(9,16),(5,19),(2,15),(5,8)]
        g.texture(pts,IRON,1,4)
        for y in range(6,28,2):
            for x in range(4+(y%4==0),29,3):
                if g.im.getpixel((x,y))[3]:g.point((x,y),STEEL[4 if x<17 else 3])
                if g.im.getpixel((x+1,y+1))[3]:g.point((x+1,y+1),IRON[1])
        g.poly([(12,4),(16,4),(20,4),(20,7),(16,9),(12,7)],IRON[0]);g.line([(10,17),(23,17)],LEATHER[1],2);g.line([(13,16),(19,16)],BRONZE[3]);g.rect((15,16,17,18),BRONZE[4]);return

def ring(g):
    g.texture([(8,5),(12,2),(20,2),(25,5),(27,11),(26,18),(22,25),(16,29),(9,27),(5,22),(4,14),(5,8)],BRONZE,1,5)
    g.poly([(9,12),(12,10),(19,10),(23,13),(22,19),(19,23),(14,25),(10,22),(8,17)],(0,0,0,0))
    g.poly([(9,6),(12,3),(20,3),(24,5),(23,11),(17,14),(10,11)],BRONZE[1]);g.texture([(10,6),(13,4),(20,4),(22,6),(21,10),(17,12),(11,10)],BRONZE,2,5);g.poly([(14,6),(19,5),(20,8),(17,10),(13,9)],BARK[2]);g.point((15,6),BRONZE[5]);g.line([(6,13),(6,19),(9,24)],BRONZE[4]);g.point((19,25),BRONZE[3])

def bottle(g,liquid,kind):
    # Shared glass anatomy, with the same rim and highlights for water, blood,
    # and lamp-oil. Colors occupy the liquid volume, not the cork or glass.
    if kind=='potion':
        pts=[(11,3),(20,3),(20,9),(23,11),(27,17),(27,23),(24,27),(18,29),(10,28),(5,23),(5,17),(9,11),(11,9)]
        g.texture(pts,GLASS,1,4,axis=(.8,.4));g.texture([(8,17),(12,14),(20,14),(24,17),(25,22),(22,26),(17,27),(11,26),(7,22)],liquid,1,5,axis=(.8,.3));g.line([(8,17),(12,15),(20,16),(24,17)],liquid[5]);g.line([(7,19),(8,23),(11,25)],GLASS[4]);g.line([(9,14),(12,12)],GLASS[5]);g.line([(24,18),(25,22),(22,25)],GLASS[2]);g.poly([(10,3),(21,3),(20,7),(11,7)],WOOD[1]);g.line([(11,3),(20,3)],WOOD[4]);g.line([(11,8),(20,8)],GLASS[3],2);g.point((13,20),liquid[4]);g.point((18,23),liquid[3]);return
    pts=[(11,3),(20,3),(20,5),(18,7),(18,10),(24,14),(26,19),(25,26),(22,29),(9,29),(6,26),(5,19),(7,14),(13,10),(13,7),(11,5)]
    g.texture(pts,GLASS,1,4,axis=(.85,.35));g.texture([(9,16),(13,14),(18,14),(23,17),(24,21),(23,26),(20,27),(11,27),(8,25),(7,20)],liquid,1,5,axis=(.8,.35));
    g.line([(9,16),(13,15),(18,15),(22,17)],liquid[4]);g.poly([(8,15),(9,13),(14,10),(14,7),(16,7),(16,10),(12,14),(10,18),(9,23),(8,23)],GLASS[4]);g.line([(8,16),(10,13),(14,11)],GLASS[5]);g.line([(8,18),(7,21),(8,25),(11,27)],GLASS[3]);g.line([(24,18),(24,25),(21,28)],GLASS[1]);g.line([(10,28),(20,28)],GLASS[3]);g.poly([(12,1),(19,1),(19,4),(12,4)],WOOD[2]);g.line([(12,1),(18,1)],WOOD[4]);g.line([(11,5),(20,5)],GLASS[5]);g.line([(12,6),(19,6)],GLASS[2]);g.point((13,17),liquid[5]);g.point((12,18),GLASS[5]);g.point((21,23),liquid[2]);
    if kind=='fuel':
        # Drops and residue on the amber liquid distinguish it from water.
        g.point((18,18),OIL[5]);g.line([(19,17),(20,20),(18,21)],OIL[3]);g.point((17,25),OIL[2])
    elif kind=='blood_bottle':
        g.line([(19,19),(22,23)],BLOOD[1]);g.point((16,21),BLOOD[4]);g.point((12,24),BLOOD[2])
    elif kind=='water_bottle':
        g.line([(11,21),(14,22),(18,22)],WATER[3]);g.point((18,18),WATER[5]);g.point((19,26),WATER[3])

def bread(g,x,y,w=13,h=10):
    # An irregular cut/worn loaf and scored crust (not a bun).
    pts=[(x,y+3),(x+3,y),(x+w-5,y),(x+w-1,y+2),(x+w,y+7),(x+w-3,y+h-1),(x+3,y+h),(x,y+h-3)]
    g.texture(pts,BREAD,1,5,grain=.09);g.poly([(x+w-4,y+2),(x+w-1,y+3),(x+w,y+7),(x+w-2,y+h-1),(x+w-4,y+h-2),(x+w-5,y+5)],LINEN[3]);g.line([(x+w-4,y+3),(x+w-2,y+5),(x+w-2,y+8)],LINEN[4]);
    for i in (0,1):g.line([(x+3+i*3,y+1),(x+2+i*3,y+4)],BREAD[2]);g.point((x+3+i*3,y+4),BREAD[4])
    g.point((x+3,y+h-2),BREAD[1]);g.point((x+w-3,y+6),LINEN[2])

def drumstick(g,x=0,y=0):
    def p(a,b):return (x+a,y+b)
    pts=[p(a,b) for a,b in [(4,12),(3,7),(6,3),(11,1),(15,3),(17,7),(16,12),(12,15),(8,15),(6,19),(7,21),(5,23),(2,23),(1,20),(2,18),(4,18),(6,14)]]
    g.texture(pts,COOKED,1,4,grain=.1);g.texture([p(a,b) for a,b in [(6,14),(8,15),(6,19),(7,21),(5,23),(2,23),(1,20),(2,18),(4,18)]],BONE,1,5)
    g.texture([p(a,b) for a,b in [(5,7),(7,4),(11,3),(14,5),(15,8),(13,11),(9,13),(6,11)]],BREAD,1,4)
    for a,b in [(8,6),(12,5),(14,8),(9,10),(6,12),(12,13)]:g.point(p(a,b),COOKED[1]);g.point(p(a+1,b),COOKED[3]);
    g.line([p(4,19),p(5,16),p(7,14)],BONE[4]);g.point(p(3,20),BONE[5]);g.point(p(5,22),BONE[2])

def rations(g):
    # One composite ration: cheese wedge in front, rough cut bread behind,
    # and a dark roasted drumstick taking the left silhouette.
    bread(g,16,2,13,10);drumstick(g,1,6)
    g.texture([(18,19),(25,13),(30,17),(30,23),(24,28),(15,25)],CHEESE,1,4,grain=.03)
    g.texture([(18,19),(25,13),(30,17),(20,21)],CHEESE,3,5,grain=.01);g.texture([(20,21),(30,17),(30,23),(24,28),(20,26)],CHEESE,2,4,axis=(.8,.4),grain=.02);g.line([(18,19),(20,21),(30,17)],CHEESE[5]);g.line([(16,24),(20,26),(24,28),(30,23)],CHEESE[2]);
    for x,y in [(23,23),(27,20),(25,25)]:g.rect((x,y,x+1,y+1),CHEESE[1]);g.point((x+1,y+1),CHEESE[4])
    g.point((25,16),CHEESE[2]);g.point((26,17),CHEESE[4])

def mushroom(g,x,y,kind,sz):
    # Individual harvested caps deliberately vary shape/stem lean, but a
    # three-cap arrangement is drawn as a bunch rather than one specimen.
    def p(a,b):return (x+a,y+b)
    if sz=='big':
        w=15; h=9; st=12
    elif sz=='medium':w=12;h=8;st=11
    else:w=10;h=7;st=8
    mid=w//2; bot=h-1
    stem=[p(mid-2,bot-1),p(mid+2,bot-1),p(mid+1,bot+st-2),p(mid+3,bot+st),p(mid-1,bot+st+1),p(mid-4,bot+st-1),p(mid-2,bot+st-4)]
    g.texture(stem,LINEN,1,4,axis=(.8,.45));g.line([p(mid-2,bot+2),p(mid-2,bot+st-2)],LINEN[3]);
    if kind=='chanterelle':
        # Trumpet cap with scalloped edge; taper into stem and shade gill folds.
        pts=[p(0,2),p(3,2),p(4,0),p(mid,2),p(mid+2,0),p(w-2,2),p(w-1,4),p(w-3,6),p(mid+1,bot+1),p(mid-1,bot+1),p(2,5)]
        g.texture(pts,GOLD,1,4,axis=(.7,.8)); g.line([p(1,2),p(4,1),p(mid,3),p(mid+3,1),p(w-2,3)],GOLD[5]);
        for q in (2,mid-2,mid+2,w-3):g.line([p(q,4),p(mid,bot+2)],GOLD[2])
        if sz=='big':g.line([p(mid-2,bot+2),p(mid-2,bot+st-1)],GOLD[3])
        return
    pts=[p(0,bot-2),p(1,bot-5),p(3,1),p(mid,0),p(w-3,1),p(w-1,4),p(w,bot-2),p(w-1,bot),p(mid+2,bot+1),p(2,bot),p(0,bot-1)]
    cap=BLOOD if kind=='toadstool' else WOOD
    g.texture(pts,cap,1,5,axis=(.5,.9),grain=.07)
    g.line([p(2,bot-1),p(mid,bot),p(w-2,bot-1)],LINEN[2] if kind=='toadstool' else LEATHER[1]);g.point(p(3,bot-1),LINEN[3]);
    if kind=='toadstool':
        for a,b in [(3,3),(mid,2),(w-3,4),(mid+2,bot-3)]:
            if b<bot-1:g.point(p(a,b),BONE[4]);g.point(p(a+1,b),BONE[3])
        if sz=='big':g.line([p(mid-3,bot+3),p(mid+2,bot+4)],LINEN[4])
    else:
        g.line([p(2,bot-4),p(4,2),p(mid,1)],WOOD[5]);g.point(p(mid+2,3),WOOD[2]);g.point(p(w-4,bot-3),WOOD[3])

def mushrooms(g,kind):
    mushroom(g,2,7,kind,'medium');mushroom(g,15,10,kind,'small');mushroom(g,9,2,kind,'big')
    # A couple of dried dirt/root flecks register a freshly gathered bundle.
    g.point((11,27),BARK[2]);g.point((13,26),WOOD[2]);g.point((23,24),WOOD[2])

def leaf(g,base,tip,width,pal):
    vx,vy=tip[0]-base[0],tip[1]-base[1];l=max(1,math.hypot(vx,vy));nx,ny=-vy/l*width,vx/l*width
    def r(a,b):return (round(a),round(b))
    a=r(base[0]+vx*.43+nx,base[1]+vy*.43+ny);b=r(base[0]+vx*.69-nx*.7,base[1]+vy*.69-ny*.7);pts=[base,a,tip,b]
    g.texture(pts,pal,1,4,axis=(.5,.6),grain=.05);g.line([base,r(base[0]+vx*.79,base[1]+vy*.79)],pal[2]);g.point(tip,pal[3])

def herbs(g,kind):
    # Dried stems fan out of one tied bundle: yarrow has clustered umbels,
    # chamomile recognizable daisy heads, sage long paired oval leaves.
    stems=[[(16,28),(13,18),(7,7)],[(17,28),(18,17),(17,5)],[(18,28),(22,17),(27,8)],[(14,27),(10,15),(3,10)]]
    for s in stems:g.line(s,HERB[1],2);g.line(s,HERB[3]);
    if kind=='sage':
        for a,b,w in [((12,16),(2,8),2.6),((13,19),(5,16),2),((16,15),(10,3),2.7),((18,15),(19,2),2.8),((21,19),(29,10),2.6),((20,22),(28,19),2),((17,19),(24,7),2.7)]:leaf(g,a,b,w,GREEN)
        for a,b in [((4,9),(8,11)),((11,5),(14,12)),((20,5),(19,12)),((24,12),(22,16))]:g.line([a,b],HERB[3])
    elif kind=='yarrow':
        for a,b in [((7,13),(2,12)),((10,17),(3,16)),((12,18),(5,22)),((18,14),(12,11)),((18,17),(23,12)),((24,16),(29,12)),((22,20),(27,18))]:
            g.line([a,b],GREEN[2]);g.point(b,HERB[3]);g.point(((a[0]+b[0])//2-1,(a[1]+b[1])//2-1),HERB[3])
        for x,y in [(7,6),(17,4),(26,7),(3,10)]:
            g.line([(x,y+3),(x-3,y+1)],HERB[3]);g.line([(x,y+3),(x+3,y+1)],HERB[2]);
            for i,j in [(-3,0),(-2,-2),(0,-1),(2,-2),(3,0),(0,1)]:
                g.point((x+i,y+j),LINEN[4]);g.point((x+i,y+j+1),LINEN[2])
            g.point((x,y-2),LINEN[5]);g.point((x+2,y),GOLD[3])
    else:
        for a,b in [((11,17),(5,13)),((17,15),(13,12)),((20,19),(27,15)),((18,21),(24,24))]:leaf(g,a,b,1.3,HERB)
        for x,y in [(6,6),(17,4),(26,9),(3,11)]:
            for i,j in [(0,-3),(2,-2),(3,0),(2,2),(0,3),(-2,2),(-3,0),(-2,-2)]:g.point((x+i,y+j),LINEN[3 if j>0 else 5]);g.point((x+(i//2),y+(j//2)),LINEN[4])
            g.rect((x-1,y-1,x+1,y+1),GOLD[3]);g.point((x-1,y-1),GOLD[5]);g.point((x+1,y+1),GOLD[1])
    g.line([(11,23),(21,25)],WOOD[1],2);g.line([(12,23),(21,24)],LINEN[3]);g.line([(14,26),(20,23)],WOOD[3]);g.line([(17,24),(22,28),(26,27)],LINEN[2]);g.point((14,29),HERB[3]);g.point((18,30),HERB[2])

def incense(g):
    # Resin, charred sticks and a dish. Three angled sticks emerge above a
    # shallow bronze thurible; wisps stay subdued, preserving the silhouette.
    for a,b in [((13,21),(6,3)),((17,20),(15,2)),((21,20),(26,5))]:g.line([a,b],WOOD[1],2);g.line([a,b],LEATHER[3]);g.point(b,RUST[4])
    for a,b in [((6,2),(8,1)),((15,1),(15,0)),((26,4),(28,3))]:g.line([a,b],LINEN[3]);
    g.texture([(4,19),(11,15),(24,15),(28,19),(26,24),(21,27),(12,27),(6,24)],BRONZE,1,4)
    g.texture([(5,18),(11,16),(23,16),(27,19),(23,22),(11,22)],BRONZE,2,5);g.poly([(8,18),(12,17),(22,17),(25,19),(21,21),(12,21)],WOOD[0]);
    for x,y in [(11,18),(14,19),(17,18),(20,19),(22,18)]:g.point((x,y),BREAD[3]);g.point((x,y+1),WOOD[1]);
    g.line([(7,23),(14,25),(22,25),(26,23)],BRONZE[4]);g.point((6,20),BRONZE[5]);g.point((26,20),BRONZE[4])

def grimoire(g):
    pts=[(4,8),(18,3),(28,9),(28,23),(13,29),(4,23)]
    g.texture(pts,LEATHER,1,4,axis=(.6,.6));g.texture([(4,8),(12,12),(13,29),(4,23)],LEATHER,1,3);g.texture([(12,25),(26,19),(28,23),(13,29)],PARCHMENT,2,4);g.line([(13,27),(27,22)],PARCHMENT[2]);g.line([(14,28),(26,23)],PARCHMENT[4]);
    g.texture([(4,8),(18,3),(27,9),(26,21),(13,27),(12,12)],LEATHER,1,4);g.line([(5,8),(17,4),(25,9)],BRONZE[3]);g.line([(7,8),(18,5),(24,9),(23,18),(14,23),(13,12)],BRONZE[2]);g.line([(14,13),(18,9),(21,11),(20,16),(16,19),(14,17)],BRONZE[3]);g.point((18,13),BRONZE[4]);g.point((15,18),LEATHER[1]);g.line([(5,13),(11,16)],BRONZE[3],2);g.line([(5,20),(11,23)],BRONZE[3],2);g.poly([(23,15),(27,14),(28,17),(23,18)],BRONZE[2]);g.point((25,16),BRONZE[5]);g.chip(7,10,LEATHER)

def scroll(g):
    pts=[(4,9),(7,5),(24,11),(28,15),(28,20),(24,25),(8,18),(4,16)]
    g.texture(pts,PARCHMENT,1,5,axis=(.45,.8));g.texture([(4,9),(7,5),(11,8),(11,14),(8,18),(4,16)],PARCHMENT,1,4);g.poly([(5,9),(7,7),(9,9),(9,13),(7,15),(5,14)],PARCHMENT[2]);g.line([(6,9),(8,9),(8,12),(7,13)],PARCHMENT[5]);g.line([(10,10),(23,15),(26,18)],PARCHMENT[5]);g.line([(12,16),(25,22)],PARCHMENT[1]);
    g.line([(15,9),(13,12),(13,19),(18,21),(21,19),(21,13)],BLOOD[2],2);g.line([(16,10),(14,14),(14,19)],BLOOD[4]);g.poly([(16,18),(20,17),(23,20),(22,24),(18,26),(15,23)],BLOOD[1]);g.texture([(16,19),(20,18),(22,21),(21,24),(18,25),(16,22)],BLOOD,1,4);g.point((18,20),BLOOD[5]);g.point((20,22),BLOOD[2]);g.line([(18,25),(17,28)],BLOOD[2]);g.line([(21,24),(24,27)],BLOOD[3])

def bandage(g):
    # Rough linen roll and trailing end with creases, no blood mark.
    g.texture([(5,14),(12,9),(23,9),(27,13),(28,19),(24,24),(17,24),(13,20),(5,24),(2,21)],LINEN,1,4)
    g.texture([(12,10),(20,7),(26,10),(28,14),(27,19),(23,22),(16,22),(12,18)],LINEN,2,5);g.texture([(18,8),(24,9),(27,12),(27,17),(24,20),(20,19),(17,15)],PARCHMENT,1,4);g.line([(18,10),(23,9),(26,12),(26,16),(23,18),(20,17),(19,14),(21,12),(24,13)],LINEN[5]);g.line([(12,13),(15,12),(17,15)],LINEN[3]);g.line([(4,16),(12,16),(15,18)],LINEN[2]);g.line([(5,19),(10,19),(13,18)],LINEN[4]);g.line([(3,22),(7,23),(12,21)],LINEN[1]);g.point((5,21),PARCHMENT[2]);g.point((8,22),PARCHMENT[3])

def bowl(g,ointment=False):
    pts=[(3,13),(5,10),(10,8),(21,8),(28,11),(29,15),(27,21),(22,26),(12,27),(6,23),(4,19)]
    g.texture(pts,CLAY,1,4,axis=(.8,.75));g.texture([(3,13),(7,10),(11,9),(22,9),(28,12),(28,15),(23,18),(11,18),(5,16)],CLAY,2,5);g.poly([(6,13),(10,11),(22,11),(26,13),(24,15),(20,16),(11,16),(7,15)],CLAY[1]);
    if ointment:
        g.texture([(7,13),(11,12),(20,12),(25,13),(23,16),(11,16)],HERB,1,5,axis=(.5,.5));g.poly([(10,13),(14,10),(19,11),(18,13),(22,14),(20,15),(12,15)],HERB[4]);g.line([(11,13),(14,11),(18,11)],HERB[5]);g.point((20,13),HERB[5])
    else:g.texture([(6,14),(10,12),(22,12),(25,13),(23,16),(11,16)],CLAY,0,2,axis=(.3,.8));g.line([(9,15),(14,16),(21,16)],CLAY[3])
    g.line([(5,12),(10,10),(22,10),(27,12)],CLAY[5]);g.line([(5,17),(11,20),(21,20),(27,17)],CLAY[4]);g.line([(6,21),(12,24),(20,24),(26,21)],CLAY[1]);g.line([(11,25),(20,25)],CLAY[3]);g.chip(7,20,CLAY);g.point((23,22),CLAY[2])

def gem(g,kind):
    pal={'diamond':STEEL,'amethyst':PURPLE,'ruby':BLOOD,'emerald':GREEN,'amber':AMBER}[kind]
    # Distinct lapidary cuts rather than a recolored common diamond.
    if kind=='diamond':
        pts=[(3,13),(8,6),(23,6),(29,13),(16,29)];g.faceted(pts,pal,[([(3,13),(8,6),(12,12)],3,5), ([(8,6),(23,6),(20,12),(12,12)],3,5), ([(3,13),(12,12),(16,29)],2,4), ([(12,12),(20,12),(16,29)],1,4), ([(20,12),(29,13),(16,29)],1,2)]);g.line([(3,13),(12,12),(20,12),(28,13)],pal[5]);g.line([(8,6),(12,12),(16,29)],pal[4]);g.point((13,15),pal[5]);return
    if kind=='amethyst':
        pts=[(5,9),(14,2),(22,5),(28,12),(24,23),(15,29),(6,23),(3,15)];g.faceted(pts,pal,[([(5,9),(14,2),(14,11),(8,15)],3,5), ([(14,2),(22,5),(21,12),(14,11)],2,4), ([(21,12),(28,12),(24,23),(20,19)],1,3), ([(8,15),(14,11),(21,12),(20,19),(14,22)],2,4), ([(6,23),(14,22),(15,29)],1,2)]);g.line([(5,9),(14,2),(22,5)],pal[5]);g.line([(14,3),(14,11),(8,15)],pal[4]);g.point((18,16),pal[1]);return
    if kind=='ruby':
        pts=[(6,7),(12,3),(21,4),(27,10),(29,19),(22,26),(13,29),(5,23),(3,14)];g.faceted(pts,pal,[([(6,7),(12,3),(12,11),(8,14),(3,14)],2,5), ([(12,3),(21,4),(22,11),(12,11)],3,5), ([(12,11),(22,11),(24,17),(18,22),(11,21),(8,14)],2,4), ([(24,17),(29,19),(22,26),(18,22)],1,2), ([(3,14),(8,14),(11,21),(5,23)],1,3), ([(13,29),(11,21),(18,22),(22,26)],1,3)]);g.line([(6,7),(12,3),(21,4)],pal[5]);g.line([(11,11),(21,11),(24,17)],pal[4]);g.point((14,14),pal[5]);return
    if kind=='emerald':
        pts=[(8,3),(20,3),(26,9),(25,23),(20,28),(9,28),(4,22),(4,8)];g.faceted(pts,pal,[([(8,3),(20,3),(18,8),(10,8)],3,5), ([(4,8),(8,3),(10,8),(9,23),(4,22)],2,4), ([(4,22),(9,23),(11,27),(9,28)],1,3), ([(18,8),(20,3),(26,9),(25,23),(20,28),(18,23)],1,2), ([(10,8),(18,8),(21,11),(20,22),(17,24),(10,23),(8,20)],2,4)]);g.line([(8,3),(20,3)],pal[5]);g.line([(10,8),(18,8),(21,11)],pal[4]);g.line([(9,9),(8,19)],pal[4]);g.line([(14,14),(12,18)],pal[1]);g.point((15,18),pal[5]);return
    pts=[(7,6),(14,3),(22,5),(27,10),(27,17),(23,24),(17,28),(9,27),(4,22),(3,15)]
    g.texture(pts,pal,1,5,axis=(.6,.7),grain=.13);g.texture([(7,7),(14,5),(21,7),(23,11),(21,16),(16,19),(8,17),(6,13)],pal,2,5,axis=(.4,.8),grain=.06);g.line([(7,8),(12,5),(16,5)],pal[5]);g.line([(4,15),(5,20),(8,24)],pal[3]);g.poly([(14,13),(17,11),(18,14),(17,16),(13,17)],AMBER[1]);g.point((16,13),AMBER[3]);g.point((17,18),AMBER[2]);g.line([(20,22),(22,20)],AMBER[4]);g.point((10,22),AMBER[4])

def meat(g,cooked):
    if cooked:
        # Roast joint with carved exposed bone, dark seared edge and flecks.
        g.texture([(5,23),(4,16),(8,10),(15,8),(21,5),(28,9),(30,16),(27,22),(22,25),(13,27)],COOKED,1,4,axis=(.55,.65),grain=.10);g.texture([(7,17),(10,11),(16,10),(22,7),(27,11),(28,15),(23,19),(17,22),(9,22)],COOKED,2,5,grain=.12);g.poly([(4,21),(6,23),(3,25),(4,28),(2,30),(1,28),(2,26),(1,24),(2,22)],BONE[3]);g.line([(1,23),(3,24),(1,27)],BONE[5]);
        for a,b in [((9,13),(14,15)),((12,10),(17,12)),((14,16),(21,18)),((18,10),(24,12)),((21,16),(27,15))]:g.line([a,b],COOKED[1]);g.point((b[0],b[1]+1),COOKED[3]);
        g.line([(8,25),(15,26),(22,24)],COOKED[2]);return
    # Asymmetric bone-in cut: dark red muscle beneath a broken pink fat edge.
    # The upper plane recedes from the front edge along an oblique axis.
    g.texture([(5,13),(4,9),(10,4),(17,4),(24,7),(28,11),(30,16),(26,22),(19,26),(12,26),(7,23),(4,19)],FLESH,1,4,axis=(.6,.8),grain=.08)
    g.texture([(4,9),(10,4),(17,4),(23,7),(28,11),(29,15),(24,19),(18,21),(13,20),(7,17),(4,13)],FLESH,2,5,grain=.07)
    g.poly([(6,9),(9,6),(15,5),(21,7),(23,8),(20,9),(14,7),(10,9),(8,12),(5,13)],LINEN[3]);g.line([(8,8),(11,6),(15,6),(20,7)],BONE[4]);
    g.texture([(9,10),(14,9),(15,13),(19,15),(18,18),(14,19),(11,16),(11,13),(8,13)],BONE,1,5,grain=.03);g.poly([(12,11),(14,11),(14,13),(17,15),(16,17),(14,16),(13,13)],FLESH[3]);g.point((12,12),BONE[5]);
    g.line([(18,11),(23,11),(27,14),(25,16)],FLESH[2]);g.line([(7,15),(10,17),(12,19)],BLOOD[2]);g.line([(13,21),(18,23),(23,21),(27,19)],FLESH[1]);g.line([(6,20),(12,23),(17,24)],FLESH[2]);g.point((20,13),FLESH[5]);g.point((23,17),FLESH[4]);g.point((16,25),LINEN[2]);g.point((12,24),FLESH[3]);

# Supplement the new brush with hand-engraved anatomical creases and
# highlights, unique to every item. The entries describe recognizable
# surfaces: weapon socket, visor, shoulder seam, folded cloth, bottle
# meniscus, mushroom gills, botanical vein, cut facets and roasted fibres.
# These lines are painted only inside the existing authored silhouette.
ENGRAVING={
    'sword':[(STEEL[1],[(15,17),(20,12),(23,9)]),(STEEL[5],[(20,10),(22,8)])],
    'greatsword':[(STEEL[1],[(16,17),(23,10)]),(BRONZE[4],[(12,17),(14,19)])],
    'spear':[(IRON[0],[(22,10),(24,12)]),(STEEL[5],[(25,6),(26,5)])],
    'mace':[(IRON[0],[(24,6),(25,8)]),(WOOD[5],[(12,18),(14,16)])],
    'shield':[(IRON[0],[(8,18),(10,22),(14,26)]),(STEEL[3],[(18,13),(19,14)])],
    'wooden_shield':[(WOOD[0],[(10,8),(10,14),(12,19)]),(WOOD[4],[(17,9),(18,15)])],
    'buckler':[(IRON[0],[(12,19),(15,22),(18,22)]),(STEEL[4],[(15,12),(17,11)])],
    'torch':[(WOOD[0],[(9,23),(11,19),(15,15)]),(FLAME[5],[(20,10),(22,8)])],
    'lantern':[(IRON[0],[(10,23),(14,24),(20,24)]),(BRONZE[5],[(11,9),(15,9)])],
    'helmet':[(IRON[0],[(7,14),(12,14),(15,15),(24,14)]),(STEEL[4],[(8,19),(8,21)])],
    'reinforced_helm':[(IRON[0],[(8,15),(13,15)]),(BRONZE[5],[(15,10),(15,11)]),(STEEL[3],[(21,23),(23,24)])],
    'nasal':[(IRON[0],[(17,10),(17,15)]),(STEEL[5],[(16,20),(16,24)])],
    'cap':[(LEATHER[0],[(8,13),(11,16),(14,17)]),(WOOD[4],[(8,10),(9,9)])],
    'coif':[(IRON[0],[(10,22),(14,25),(19,24),(21,22)]),(STEEL[4],[(7,18),(7,19)])],
    'chestplate':[(IRON[0],[(9,15),(12,19),(15,21)]),(STEEL[5],[(11,12),(12,13)])],
    'reinforced_cuirass':[(IRON[0],[(20,18),(20,21),(18,22)]),(BRONZE[5],[(11,11),(13,12)])],
    'tunic':[(GREEN[0],[(10,10),(11,13),(10,15)]),(GREEN[3],[(13,21),(12,24)]),(LEATHER[0],[(11,18),(13,18)])],
    'gambeson':[(PADDING[0],[(11,10),(11,15)]),(PADDING[4],[(18,12),(18,14)])],
    'mail':[(IRON[0],[(8,11),(10,15),(10,17)]),(STEEL[4],[(11,12),(12,13)])],
    'surcoat':[(LINEN[0],[(14,15),(13,21),(14,25)]),(RUST[4],[(18,17),(19,21)])],
    'copper_ring':[(BRONZE[0],[(10,11),(13,13),(17,14),(21,12)]),(BRONZE[5],[(8,9),(10,6)])],
    'food':[(BREAD[0],[(21,4),(20,7)]),(COOKED[1],[(10,11),(13,14)]),(CHEESE[0],[(22,25),(25,27)])],
    'fuel':[(OIL[1],[(18,22),(19,25)]),(GLASS[5],[(12,14),(10,16)])],
    'potion':[(PURPLE[1],[(21,21),(23,22),(21,24)]),(GLASS[5],[(10,15),(12,13)])],
    'toadstool':[(BLOOD[0],[(10,9),(13,9),(16,8)]),(BONE[5],[(17,5),(18,5)])],
    'chanterelle':[(GOLD[1],[(11,7),(15,11),(16,12)]),(GOLD[5],[(13,6),(14,7)])],
    'brown_mushroom':[(WOOD[0],[(11,9),(15,10),(18,9)]),(WOOD[4],[(12,4),(14,3)])],
    'yarrow':[(HERB[1],[(14,20),(16,22),(17,23)]),(LINEN[5],[(18,3),(18,4)])],
    'chamomile':[(HERB[0],[(16,21),(15,24)]),(LINEN[5],[(16,2),(18,3)])],
    'sage':[(GREEN[0],[(10,8),(12,11),(13,15)]),(HERB[4],[(20,11),(19,14)])],
    'incense':[(BRONZE[0],[(8,20),(13,22),(21,22),(25,20)]),(GOLD[4],[(15,18),(17,19)])],
    'grimoire':[(LEATHER[0],[(12,10),(13,18),(13,24)]),(BRONZE[4],[(18,7),(21,9)])],
    'sealed_scroll':[(PARCHMENT[0],[(10,14),(13,16)]),(BLOOD[0],[(19,20),(21,22)]),(PARCHMENT[5],[(11,11),(13,12)])],
    'bandage':[(PARCHMENT[1],[(14,13),(18,15),(20,18)]),(LINEN[5],[(20,10),(23,10)])],
    'water_bottle':[(WATER[2],[(11,22),(14,23),(17,23)]),(GLASS[5],[(10,15),(12,13)])],
    'blood_bottle':[(BLOOD[0],[(17,21),(20,24)]),(GLASS[5],[(10,15),(12,13)])],
    'ointment':[(HERB[2],[(14,13),(18,14),(21,13)]),(CLAY[1],[(9,21),(12,23)])],
    'ceramic_bowl':[(CLAY[0],[(10,15),(14,16),(21,15)]),(CLAY[4],[(8,19),(12,21)])],
    'diamond':[(STEEL[1],[(20,13),(17,24)]),(STEEL[5],[(10,8),(12,11)])],
    'amethyst':[(PURPLE[0],[(22,12),(20,19),(15,26)]),(PURPLE[5],[(14,4),(14,7)])],
    'ruby':[(BLOOD[0],[(23,17),(20,22),(14,27)]),(BLOOD[4],[(13,7),(17,7)])],
    'emerald':[(GREEN[0],[(18,8),(21,11),(20,21),(17,24)]),(GREEN[5],[(9,5),(9,7)])],
    'amber':[(AMBER[0],[(15,13),(17,14),(17,16)]),(AMBER[5],[(9,8),(11,7)])],
    'raw_meat':[(FLESH[1],[(21,14),(24,17),(24,19)]),(BONE[4],[(10,8),(13,7)])],
    'cooked_meat':[(COOKED[0],[(14,12),(18,14)]),(COOKED[1],[(9,19),(13,21),(17,20)]),(BREAD[4],[(21,10),(23,11)])],
}

def engrave(g):
    mask=g.im.getchannel('A')
    ink=Image.new('RGBA',(SIZE,SIZE));d=ImageDraw.Draw(ink)
    for shade,points in ENGRAVING[g.id]: d.line(points,fill=shade,width=1)
    for y in range(SIZE):
        for x in range(SIZE):
            c=ink.getpixel((x,y))
            if c[3] and mask.getpixel((x,y)):
                g.point((x,y),c)

def keep_margin(g):
    # Shift edge-adjacent herbs and smoke in by one native texel if needed;
    # all other artwork remains at its authored pixel positions. No resize.
    x0,y0,x1,y1=g.im.getchannel('A').getbbox()
    dx=int(x0==0)-int(x1==32)
    dy=int(y0==0)-int(y1==32)
    if dx or dy:
        shifted=Image.new('RGBA',(SIZE,SIZE))
        shifted.paste(g.im,(dx,dy));g.im=shifted
    x0,y0,x1,y1=g.im.getchannel('A').getbbox()
    assert 1<=x0<x1<=31 and 1<=y0<y1<=31,g.id

# Stable atlas order, shared with the Godot ItemIcons reader. New entries
# append here, never reorder an existing item ID.
PAINTERS={
    'sword':sword,'greatsword':lambda g:sword(g,True),'spear':spear,'mace':mace,
    'shield':lambda g:shield(g,'shield'),'wooden_shield':lambda g:shield(g,'wooden_shield'),'buckler':lambda g:shield(g,'buckler'),'torch':torch,
    'lantern':lantern,'helmet':lambda g:helmet(g,'helmet'),'reinforced_helm':lambda g:helmet(g,'reinforced_helm'),'nasal':lambda g:helmet(g,'nasal'),
    'cap':lambda g:helmet(g,'cap'),'coif':lambda g:helmet(g,'coif'),'chestplate':lambda g:garment(g,'chestplate'),'reinforced_cuirass':lambda g:garment(g,'reinforced_cuirass'),
    'tunic':lambda g:garment(g,'tunic'),'gambeson':lambda g:garment(g,'gambeson'),'mail':lambda g:garment(g,'mail'),'surcoat':lambda g:garment(g,'surcoat'),
    'copper_ring':ring,'food':rations,'fuel':lambda g:bottle(g,OIL,'fuel'),'potion':lambda g:bottle(g,PURPLE,'potion'),
    'toadstool':lambda g:mushrooms(g,'toadstool'),'chanterelle':lambda g:mushrooms(g,'chanterelle'),'brown_mushroom':lambda g:mushrooms(g,'brown_mushroom'),
    'yarrow':lambda g:herbs(g,'yarrow'),'chamomile':lambda g:herbs(g,'chamomile'),'sage':lambda g:herbs(g,'sage'),'incense':incense,'grimoire':grimoire,
    'sealed_scroll':scroll,'bandage':bandage,'water_bottle':lambda g:bottle(g,WATER,'water_bottle'),'blood_bottle':lambda g:bottle(g,BLOOD,'blood_bottle'),
    'ointment':lambda g:bowl(g,True),'ceramic_bowl':bowl,'diamond':lambda g:gem(g,'diamond'),'amethyst':lambda g:gem(g,'amethyst'),
    'ruby':lambda g:gem(g,'ruby'),'emerald':lambda g:gem(g,'emerald'),'amber':lambda g:gem(g,'amber'),
    'raw_meat':lambda g:meat(g,False),'cooked_meat':lambda g:meat(g,True),
}
ALIASES={'oil':'fuel','rations':'food'}

def build(dest):
    dest.mkdir(parents=True,exist_ok=True)
    rows=math.ceil(len(PAINTERS)/COLS); atlas=Image.new('RGBA',(COLS*SIZE,rows*SIZE)); records=[]; used_hash=set()
    for i,(id,paint) in enumerate(PAINTERS.items()):
        g=Icon(id);paint(g);engrave(g);g.ink_finish();keep_margin(g)
        alpha=g.im.getchannel('A');alpha_bytes=alpha.tobytes();values=set(alpha_bytes);assert values=={0,255},(id,values)
        bounds=alpha.getbbox();assert bounds and sum(p>0 for p in alpha_bytes)>=100,(id,bounds)
        digest=hashlib.sha256(g.im.tobytes()).hexdigest();assert digest not in used_hash,id;used_hash.add(digest)
        opaque=[pixel for pixel in (g.im.getpixel((x,y)) for y in range(SIZE) for x in range(SIZE)) if pixel[3]]
        luma=[(3*r+6*g+b)//10 for r,g,b,_ in opaque]
        x,y=(i%COLS*SIZE,i//COLS*SIZE);atlas.paste(g.im,(x,y));records.append({'id':id,'rect':[x,y,SIZE,SIZE],'opaque_pixels':len(opaque),'ink_texels':sum(l<48 for l in luma),'highlight_texels':sum(l>=140 for l in luma),'sha256_rgba':digest})
    atlas.save(dest/'items.png',optimize=True)
    (dest/'manifest.json').write_text(json.dumps({'native_size':SIZE,'columns':COLS,'palette':'engraved chiaroscuro: deep material ink, crisp lit planes, hard-alpha native raster','aliases':ALIASES,'items':records},indent=2)+'\n')
    return atlas,records

def preview(atlas,records,path):
    # Contact sheet at exact 4x nearest scale. Dark equipment panel background,
    # each label outside the native pixels so the sprite fidelity is visible.
    s=4;cw=158;ch=162;rows=math.ceil(len(records)/COLS)
    im=Image.new('RGB',(cw*COLS,ch*rows),'#171b18');d=ImageDraw.Draw(im)
    try: font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',14)
    except OSError:font=ImageFont.load_default()
    for i,r in enumerate(records):
        x=(i%COLS)*cw;y=(i//COLS)*ch
        d.rectangle((x+6,y+5,x+cw-7,y+138),fill='#0b0c0b',outline='#68573c',width=1)
        u,v,w,h=r['rect']; cell=atlas.crop((u,v,u+w,v+h)).resize((w*s,h*s),Image.Resampling.NEAREST)
        im.paste(cell,(x+(cw-w*s)//2,y+7),cell.getchannel('A'));label=r['id'].replace('_',' ').replace('fuel','oil').replace('food','rations')
        d.text((x+cw//2,y+150),label,fill='#d4cbae',font=font,anchor='mm')
    im.save(path,optimize=True)

if __name__=='__main__':
    dest=ROOT/'abbey4'/'art'/'item_icons'
    atlas,records=build(dest)
    if len(sys.argv)>1:preview(atlas,records,Path(sys.argv[1]))
    print(f'{len(records)} individually painted icons; {atlas.size}; binary alpha and distinct hashes OK')
