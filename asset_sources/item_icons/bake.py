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
        self.id=id; self.im=Image.new('RGBA',(SIZE,SIZE)); self.d=ImageDraw.Draw(self.im); self.s=int.from_bytes(hashlib.sha256(id.encode()).digest()[:4],'little'); self.edge_exempt={}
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
        if self.id in ["sealed_scroll","incense"]: return # vellum has its own selective material shading
        old=self.im.copy()
        for y in range(SIZE):
            for x in range(SIZE):
                c=old.getpixel((x,y))
                if not c[3] or self.edge_exempt.get((x,y))==c: continue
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
    # Same exact 45-degree projected axis and total length as battle-axe.
    # Extend the haft by two diagonal native steps, preserving the head.
    g.poly([(3,26),(15,14),(17,16),(5,28)],WOOD[0])
    g.line([(4,27),(16,15)],WOOD[4]);g.line([(5,27),(16,16)],WOOD[2])
    g.line([(4,27),(8,23)],LEATHER[3],2)
    for x,y in [(4,27),(6,25),(8,23)]:g.line([(x-1,y),(x+1,y+1)],LEATHER[0])
    g.line([(4,27),(5,28)],BRONZE[3]);g.line([(8,23),(9,24)],IRON[2]);g.point((8,23),BRONZE[4])
    # The long metal edges lie on x+y=27 and x+y=35, parallel to
    # the wooden axis x+y=31. Longitudinal flanges, not a tilted cube.
    pts=[(13,15),(13,14),(18,9),(20,9),(21,9),(23,11),(23,12),(18,17),(16,18),(14,17)]
    g.poly(pts,IRON[0])
    g.poly([(13,14),(18,9),(20,10),(15,15)],STEEL[4])
    g.poly([(15,15),(20,10),(21,11),(16,16)],IRON[2])
    g.poly([(16,16),(21,11),(23,12),(18,17)],STEEL[2])
    g.poly([(18,9),(20,9),(21,9),(23,11),(21,11),(20,10)],STEEL[3])
    g.poly([(13,15),(15,15),(16,16),(18,17),(16,18),(14,17)],IRON[1])
    g.line([(13,14),(18,9)],STEEL[5]);g.line([(15,15),(20,10)],IRON[1])
    g.line([(16,15),(20,11)],STEEL[4]);g.line([(17,16),(21,12)],IRON[1])
    g.point((20,9),STEEL[5]);g.point((17,15),STEEL[4])


def torch(g):
    g.poly([(5,29),(2,26),(17,11),(20,14)],WOOD[1]);g.line([(3,28),(18,13)],WOOD[4],2);g.line([(5,28),(19,14)],WOOD[2]);g.line([(2,27),(5,29)],WOOD[0]);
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

def garment(g,kind):
    if kind in ('chestplate','reinforced_cuirass'):
        pts=[(4,9),(10,5),(13,4),(19,4),(24,6),(28,10),(26,15),(23,19),(24,25),(20,28),(12,28),(8,25),(9,19),(6,15)]
        g.texture(pts,STEEL,1,4);g.texture([(5,9),(10,6),(13,8),(12,14),(7,16),(4,12)],IRON,1,4);g.texture([(21,7),(25,7),(28,10),(27,14),(24,16),(20,12)],IRON,1,3);g.line([(5,10),(10,7),(12,9)],STEEL[5]);g.line([(22,8),(26,9)],STEEL[4]);
        g.poly([(13,5),(19,5),(19,8),(16,10),(13,8)],IRON[0]);g.line([(12,8),(16,10),(20,8)],STEEL[4]);g.texture([(10,11),(16,10),(22,11),(22,17),(20,22),(12,22),(10,17)],STEEL,2,5,axis=(.9,.45));g.texture([(16,11),(22,11),(22,17),(20,21),(16,22)],STEEL,1,3);g.line([(16,11),(16,21)],STEEL[4]);g.line([(11,20),(15,23),(20,22)],IRON[2]);g.texture([(10,22),(21,22),(23,25),(20,28),(12,28),(9,25)],STEEL,1,4);g.line([(11,24),(20,24)],IRON[1]);g.line([(11,26),(20,26)],IRON[1]);g.point((11,13),STEEL[5]);g.chip(19,15,IRON)
        return
    if kind=='tunic':
        pts=[(11,4),(15,3),(19,4),(27,8),(30,15),(25,19),(22,14),(23,25),(20,28),(12,28),(8,25),(10,14),(6,20),(1,15),(4,9)]
        # Broad cloth-lit planes and narrow creases, not a contiguous near-black
        # underarm slab. Keep the original tailored silhouette, belt and collar.
        g.texture(pts,GREEN,2,5,axis=(.10,.75),grain=.06)
        g.poly([(11,5),(15,4),(19,5),(18,8),(15,9),(12,8)],GREEN[0])
        g.line([(4,10),(6,17)],GREEN[4])
        g.line([(7,10),(8,13),(6,18)],GREEN[2])
        g.line([(26,9),(24,16)],GREEN[2])
        g.line([(25,10),(23,14)],GREEN[4])
        g.line([(10,11),(12,14),(11,16)],GREEN[2])
        g.line([(12,10),(13,14),(13,15)],GREEN[4])
        g.line([(18,11),(20,14),(20,16)],GREEN[2])
        g.line([(19,10),(19,13)],GREEN[3])
        g.line([(11,20),(10,24),(10,25)],GREEN[2])
        g.line([(13,20),(12,26)],GREEN[4])
        g.line([(19,20),(20,24),(21,26)],GREEN[2])
        g.line([(17,20),(18,24),(18,26)],GREEN[3])
        g.line([(9,17),(22,17)],LEATHER[1],3)
        g.line([(10,16),(22,16)],LEATHER[3])
        g.rect((14,16,17,18),BRONZE[4]);g.point((15,17),LEATHER[0]);return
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

def drumstick_bone(g,x,y):
    # A battered exposed bone shaft. Uneven row spans, nicks and an
    # oblique dull cut end feel like an old butchered joint, not a polished
    # tooth or a pristine rounded cartoon knob. No loose single texels.
    aged=ramp('332d24 4c4638 786f60 998f7d b4aa98 cbbfa8')
    rows=[(6,8),(5,8),(4,7),(4,7),(3,6),(2,6),(1,5),(1,5),(2,5),(2,4)]
    for b,(left,right) in enumerate(rows):
        for a in range(left,right+1):
            # Coarse worn planes and very small, muted mineral flecks.
            # The right side and uneven cut face retain brown-gray shadow.
            tone=3 if a<=left+1 else 2
            if (a,b) in [(5,3),(4,4),(3,5),(1,6),(2,7),(3,8)]: tone=4
            if (a,b) in [(6,4),(4,6),(3,7),(5,8),(2,9)]: tone=1
            if b==9 and a>2: tone=2
            q=(x+a,y+b)
            g.point(q,aged[tone])
            # Keep these authored worn facets from a second outline pass;
            # meat painted on top will still receive its normal ink finish.
            g.edge_exempt[q]=g.im.getpixel(q)

def drumstick(g,x=0,y=0):
    def p(a,b):return (x+a,y+b)
    drumstick_bone(g,x+2,y+12)
    pts=[p(a,b) for a,b in [(4,12),(3,7),(6,3),(11,1),(15,3),(17,7),(16,12),(12,15),(8,15),(6,14)]]
    g.texture(pts,COOKED,1,4,grain=.1)
    g.texture([p(a,b) for a,b in [(5,7),(7,4),(11,3),(14,5),(15,8),(13,11),(9,13),(6,11)]],BREAD,1,4)
    for a,b in [(8,6),(12,5),(14,8),(9,10),(6,12),(12,13)]:g.point(p(a,b),COOKED[1]);g.point(p(a+1,b),COOKED[3]);

def rations(g):
    # Travel provisions, not a prepared meal: three stacked, perforated
    # hardtack cakes seen three-quarter from above; a whole leathery dried
    # fish across the front; a small red apple beside it. All paths land
    # directly on the native grid. The lower-right remains open for counts.
    biscuit=ramp('2b2017 503923 805a35 a17c4d c9a870 dfc18a')
    fish=ramp('1b201a 343a31 55594a 7c7b5b a49b76 c8b991')
    apple=ramp('371a18 672a23 944134 b9563e d47d56 e7b276')
    # Three independently turned thin biscuits. Each plane has its own
    # projected quadrilateral and one-texel rim, including exposed corners.
    # Paint the lowest first, with slightly different front-edge slopes.
    layers=[
        ([(3,11),(15,8),(20,13),(9,17),(3,15)],[(3,15),(9,17),(20,13)],[(3,11),(15,8)],[(5,14),(9,16),(15,15)]),
        ([(3,8),(13,5),(21,10),(10,14),(4,12)],[(4,12),(10,14),(21,10)],[(3,8),(13,5)],[(5,11),(9,13),(15,12)]),
        ([(4,5),(14,3),(20,7),(9,11),(4,9)],[(4,9),(9,11),(20,7)],[(4,5),(14,3)],[(6,7),(10,9),(16,7)]),
    ]
    for plane,edge,highlight,shade in layers:
        g.poly([(x,y+1) for x,y in plane],biscuit[1])
        g.poly(plane,biscuit[4])
        g.line([(x,y+1) for x,y in edge],biscuit[1])
        g.line(edge,biscuit[3])
        g.line(highlight,biscuit[5])
        for x,y in shade:g.point((x,y),biscuit[3])
    # Pinholes in the upper face, with baked edges and faint pits.
    for x,y in [(7,6),(11,5),(14,5),(9,8),(13,7),(16,7)]:
        g.point((x,y),biscuit[1]);g.point((x+1,y),biscuit[3])
    for x,y in [(5,7),(6,7),(13,9),(14,8),(18,7)]:g.point((x,y),biscuit[3])
    # Dried fish, with an unmistakable narrow peduncle and forked tail.
    # Paint the tail first, then the thick tapered body and blunt head.
    g.poly([(19,13),(21,10),(23,6),(25,6),(24,10),(27,9),(29,9),(28,12),(25,14),(22,15),(20,17)],fish[1])
    g.poly([(21,12),(23,7),(24,7),(23,12),(25,11),(28,10),(27,12),(24,14)],fish[3])
    g.line([(21,12),(23,8)],fish[4]);g.line([(25,12),(27,10)],fish[4])
    g.line([(20,15),(24,13)],fish[2]);g.point((24,11),fish[2])
    body=[(3,23),(5,20),(9,17),(14,15),(18,14),(21,12),(23,13),(23,15),(19,18),(16,21),(11,26),(8,28),(5,28),(2,26)]
    g.poly(body,fish[1])
    # Broad sunken upper skin and leathery lower belly; a crisp dark
    # spinal stripe and sparse diagonal drying folds follow the body.
    g.poly([(3,23),(5,21),(9,18),(14,16),(18,15),(21,13),(22,14),(17,18),(14,20),(9,24),(5,26),(3,25)],fish[3])
    g.poly([(4,24),(7,21),(11,19),(15,17),(19,16),(17,18),(12,21),(8,25),(5,26)],fish[4])
    g.poly([(8,26),(13,22),(17,19),(20,16),(22,15),(18,20),(11,26),(8,27)],fish[2])
    # Desiccated dorsal and ventral fins remain attached; no floating flecks.
    g.poly([(10,18),(11,15),(15,14),(15,16)],fish[2]);g.line([(11,16),(14,15)],fish[3])
    g.poly([(12,24),(16,21),(15,25),(13,25)],fish[2]);g.point((14,24),fish[3])
    g.line([(6,26),(8,25),(10,22),(14,19),(18,17),(21,15)],fish[2]);
    for a,b in [((10,20),(11,21)),((13,18),(14,19)),((16,17),(17,18))]:g.line([a,b],fish[2])
    g.line([(4,22),(6,21),(8,21)],fish[4]);g.line([(8,21),(9,23),(8,25)],fish[1])
    g.point((5,23),fish[0]);g.point((5,22),fish[5]);g.line([(3,25),(5,25)],fish[0])
    # Round red fruit; two raised shoulders frame a recessed stalk,
    # narrowing towards the base. Place its stem AFTER the fruit so that
    # it remains distinct from both the red skin and the fish behind it.
    g.poly([(20,15),(21,14),(23,14),(24,15),(26,14),(27,14),(29,16),(29,18),(28,20),(26,21),(22,21),(20,20),(19,18),(19,16)],apple[1])
    g.poly([(20,16),(21,15),(23,15),(24,16),(26,15),(27,15),(28,17),(27,20),(25,21),(22,20),(20,19)],apple[3])
    g.poly([(20,16),(21,15),(23,16),(22,18),(21,19),(20,18)],apple[4])
    g.point((21,16),apple[5]);g.point((22,17),apple[4])
    g.poly([(27,16),(28,17),(28,19),(26,21),(23,21),(25,19)],apple[2])
    g.point((26,18),apple[3]);g.point((24,20),apple[3])
    g.line([(23,15),(24,16),(26,15)],apple[0])
    # Tiny dry stem and a separate muted sage-green leaf, on top of
    # the fish silhouette, not extra garnish below the fruit.
    leaf=ramp('394936 617657 849372')
    g.poly([(26,13),(27,12),(29,12),(30,13),(28,14),(26,14)],leaf[0])
    g.line([(27,13),(28,12),(29,13)],leaf[2])
    g.point((28,13),leaf[1]);g.point((27,14),leaf[1])
    g.line([(24,15),(25,13),(26,12)],WOOD[1])
    g.point((26,12),WOOD[4]);g.point((25,13),WOOD[3]);g.point((24,14),WOOD[2])
    # Dried-fish surface patches stay unchanged.
    for pt,col in [((13,20),fish[3]),((16,18),fish[3])]:g.point(pt,col)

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
    # Unburned resin in a small low heap, not a burner or sticks. Every
    # irregular tear is painted at the final 32x32 pitch: warmed contact
    # ink, carved planes, small orange translucent fractures and just
    # three pale pinprick reflections. Eleven pigments + one alpha shadow.
    p=ramp('2b1c16 54301e 794126 a65a2d d18340 e9a95c 80602b a88a3e c8a553 e2c17a f9e3b2')
    g.ellipse((6,19,29,28),(32,22,17,104))
    g.poly([(3,18),(5,14),(8,12),(9,10),(12,8),(14,6),(18,6),(20,8),(23,9),(25,12),(28,15),(29,19),(28,22),(25,24),(22,26),(18,26),(15,27),(11,25),(8,25),(5,22)],p[0])
    # Each granule is a distinct lopsided volume. Top-left face catches
    # the light, lower/right fracture is darker, natural resin is not a
    # polished gem. Draw back-to-front to establish the heap perspective.
    def tear(out,face,shade,lit,base,light=None,highlight=None):
        g.poly(out,p[1]);g.poly(face,p[base]);g.poly(shade,p[lit[0]])
        if light:g.poly(light,p[lit[1]])
        if highlight:g.point(highlight,p[10])
    tear([(9,10),(11,8),(14,8),(16,11),(13,15),(9,14)],[(10,10),(12,9),(14,9),(15,11),(13,14),(10,13)],[(13,11),(15,11),(13,14),(11,14)],(6,9),7,[(10,10),(12,9),(13,10),(11,11)])
    tear([(13,7),(15,5),(18,6),(20,9),(18,12),(14,12),(12,9)],[(14,7),(15,6),(18,7),(19,9),(17,11),(14,11),(13,9)],[(17,8),(19,9),(17,11),(14,11)],(3,5),4,[(14,7),(15,6),(17,7),(15,9)],(15,7))
    tear([(18,9),(20,7),(23,8),(25,11),(24,14),(20,15),(17,12)],[(19,9),(21,8),(23,9),(24,11),(23,13),(20,14),(18,12)],[(22,10),(24,11),(23,13),(20,14),(20,12)],(1,4),2,[(19,9),(21,8),(22,9),(20,11)])
    tear([(5,14),(7,12),(10,12),(12,15),(10,18),(6,19),(3,17)],[(6,14),(8,13),(10,13),(11,15),(9,17),(6,18),(4,17)],[(9,15),(11,15),(9,17),(7,18)],(6,9),8,[(6,14),(8,13),(9,14),(7,16)])
    tear([(10,13),(13,11),(16,12),(18,15),(16,18),(12,19),(9,16)],[(11,13),(13,12),(16,13),(17,15),(15,17),(12,18),(10,16)],[(14,15),(17,15),(15,17),(12,18),(12,16)],(3,5),4,[(11,13),(13,12),(14,13),(12,15)],(12,13))
    tear([(17,13),(20,11),(23,13),(24,16),(22,19),(18,19),(15,16)],[(18,13),(20,12),(22,13),(23,16),(21,18),(18,18),(16,16)],[(20,15),(23,16),(21,18),(18,18)],(6,9),7,[(18,13),(20,12),(21,13),(19,15)])
    tear([(23,13),(25,12),(27,14),(29,17),(27,20),(24,20),(21,17)],[(24,14),(25,13),(27,15),(28,17),(26,19),(24,19),(22,17)],[(26,16),(28,17),(26,19),(24,19)],(1,4),3,[(24,14),(25,14),(26,15),(24,16)])
    tear([(3,19),(5,17),(9,18),(11,21),(9,24),(5,23),(3,22)],[(4,19),(5,18),(8,19),(10,21),(8,23),(5,22),(4,21)],[(8,20),(10,21),(8,23),(5,22)],(2,4),3,[(5,19),(6,19),(7,20),(5,21)])
    tear([(9,18),(12,16),(15,17),(16,20),(14,23),(11,24),(8,21)],[(10,18),(12,17),(14,18),(15,20),(13,22),(11,23),(9,21)],[(13,19),(15,20),(13,22),(11,23)],(2,5),4,[(10,18),(12,17),(13,18),(11,20)],(11,18))
    tear([(16,18),(19,17),(21,19),(20,22),(17,24),(14,23),(13,20)],[(16,19),(19,18),(20,19),(19,21),(17,23),(15,22),(14,20)],[(18,20),(20,19),(19,21),(17,23),(15,22)],(3,5),4,[(16,19),(18,18),(18,19),(16,21)])
    tear([(22,18),(24,17),(27,18),(28,21),(26,24),(22,24),(20,21)],[(23,18),(24,18),(26,19),(27,21),(25,23),(22,23),(21,21)],[(25,20),(27,21),(25,23),(22,23)],(6,8),7,[(23,18),(24,18),(25,19),(23,20)])
    tear([(8,22),(11,21),(13,23),(12,26),(9,25),(6,24)],[(8,23),(10,22),(12,23),(11,25),(9,25),(7,24)],[(11,23),(12,24),(11,25),(9,25)],(6,9),8,[(8,23),(10,22),(10,23)])
    tear([(13,23),(15,21),(18,22),(19,25),(16,27),(13,26),(12,24)],[(14,23),(15,22),(17,23),(18,25),(16,26),(13,25)],[(16,24),(18,25),(16,26),(13,25)],(2,5),3,[(14,23),(15,22),(16,23),(15,24)])
    tear([(20,22),(22,20),(25,21),(26,24),(23,26),(19,25),(18,24)],[(21,22),(22,21),(24,22),(25,24),(23,25),(20,24)],[(24,23),(25,24),(23,25),(20,24)],(1,4),2,[(21,22),(22,21),(23,22)])
    # Tiny elongated seed fragments embedded in the pile, without stray
    # alpha pixels on the transparent perimeter.
    for a,b in [((8,16),(9,17)),((16,10),(17,11)),((21,16),(22,15)),((18,24),(19,24))]:
        g.line([a,b],p[1]);g.point(a,p[9])
    # Only the actual outer silhouette receives the deepest ink; internal
    # contact crevices stay reddish brown. Lit shoulders retain warm edge
    # colour where the outline would otherwise swallow the little tear.
    raw=g.im.copy()
    for y in range(1,31):
        for x in range(1,31):
            c=raw.getpixel((x,y))
            if c[3]!=255:continue
            if raw.getpixel((x+1,y))[3]<255 or raw.getpixel((x,y+1))[3]<255:
                g.point((x,y),p[0])
            elif (raw.getpixel((x-1,y))[3]<255 or raw.getpixel((x,y-1))[3]<255) and c[0]<160:
                g.point((x,y),p[0])

def grimoire(g):
    # Closed, tall medieval codex seen obliquely: the overhanging oak
    # boards are thin and unmistakably separated by many parchment leaves.
    # Raised sewing bands on the rounded spine and two clasps follow
    # surviving late-medieval calf-over-board bindings.
    PAGE=ramp('30271a 665b42 998b6c bfb59a d9cdb0 efe5c8')
    # Back board and broad, unambiguously cream exposed fore-edge.
    g.poly([(6,4),(24,3),(29,27),(12,30),(6,26)],LEATHER[0])
    g.poly([(20,4),(25,5),(29,26),(24,28),(11,30),(7,26)],LEATHER[2])
    g.poly([(20,4),(24,5),(28,25),(24,27),(10,28),(8,25)],PAGE[3])
    g.texture([(21,5),(24,6),(27,25),(24,26)],PAGE,3,5,axis=(.5,.4),grain=.08)
    # Parallel page edges, not wood grain: multiple thin light/dark leaves
    # curl around the fore-edge and continue across the tail of the block.
    g.line([(21,6),(25,25),(24,26),(12,28)],PAGE[2])
    g.line([(22,6),(26,25),(24,27),(13,28)],PAGE[5])
    g.line([(23,7),(27,24),(26,25)],PAGE[2])
    g.line([(24,8),(28,25)],PAGE[4])
    g.line([(24,13),(25,18)],PAGE[1]);g.point((25,22),PAGE[5])
    # Thin front leather board, tall portrait aspect with a proper spine.
    board=[(5,3),(19,2),(20,4),(24,25),(8,28),(5,26),(2,6)]
    g.poly(board,LEATHER[0])
    g.texture([(5,4),(19,3),(23,24),(8,27),(5,25),(3,6)],LEATHER,2,4,axis=(.5,.65),grain=.14)
    g.line([(5,4),(18,3),(19,4)],LEATHER[5])
    g.line([(23,24),(8,27)],LEATHER[1])
    # Blind tooling stamped into old calf: small worn border + medallion.
    g.line([(8,6),(17,5),(20,21),(11,23),(8,6)],LEATHER[1])
    g.line([(9,7),(17,6),(19,21),(11,22)],LEATHER[3])
    g.line([(13,10),(17,14),(14,19),(10,14),(13,10)],BRONZE[2])
    g.line([(13,12),(15,14),(14,17)],BRONZE[3])
    g.point((14,14),BRONZE[4])
    for pt in [(10,8),(17,7),(11,21),(19,20),(11,12),(16,18)]:
        g.point(pt,LEATHER[4])
    g.line([(10,5),(13,5)],LEATHER[5]);g.point((20,23),LEATHER[5])
    # Rounded spine follows the left side, with raised transversal bands.
    g.poly([(5,3),(7,4),(10,27),(8,28),(5,26),(2,7),(3,4)],LEATHER[1])
    g.line([(4,5),(5,13),(7,25)],LEATHER[4])
    g.line([(6,6),(9,25)],LEATHER[2])
    for y,x in [(8,4),(15,5),(22,6)]:
        g.line([(x-1,y),(x+3,y-1)],LEATHER[0],2)
        g.line([(x-1,y),(x+2,y-1)],LEATHER[4])
        g.point((x,y+1),LEATHER[3])
    # Clasps cross the cream page block and strap to the front cover.
    for x,y in [(22,10),(24,20)]:
        g.line([(x-5,y),(x+2,y)],LEATHER[0],2)
        g.line([(x-5,y),(x,y)],LEATHER[3])
        g.rect((x,y-1,x+2,y+1),BRONZE[2])
        g.line([(x,y-1),(x+1,y-1)],BRONZE[5])
        g.point((x+1,y),BRONZE[4]);g.point((x+2,y+1),BRONZE[1])

def scroll(g):
    # A rolled piece of parchment, like the supplied cylindrical reference:
    # full, gently flared ends, a visible foreground roll and the far end
    # turned away. The scarlet sealing ribbon wraps the central waist.
    shape=[(1,23),(2,20),(5,18),(18,5),(18,3),(21,1),(23,1),(24,2),(27,2),(29,4),(29,7),(29,9),(28,10),(27,12),(12,27),(10,29),(8,30),(6,30),(5,29),(3,29),(1,26)]
    g.poly(shape,PARCHMENT[4]) # lit leading edge, never dark-brown diagonal ink
    g.texture([(4,20),(19,5),(22,3),(25,3),(27,5),(28,8),(26,10),
               (11,26),(9,28),(5,27),(3,25)],PARCHMENT,2,5,axis=(.45,.78),grain=.12)
    # The cylinder is lit across its length; mottled warm vellum, with
    # broad shadow on the return side rather than a hard black contour.
    g.texture([(6,24),(10,27),(26,10),(28,7),(27,5),(24,8),(9,23)],
              PARCHMENT,2,4,axis=(.64,.77),grain=.10)
    g.line([(4,20),(19,5),(22,3)],PARCHMENT[5])
    g.line([(7,20),(22,5),(24,4)],PARCHMENT[4])
    g.line([(9,25),(24,10),(26,8)],PARCHMENT[2])
    # Continue the shaded cylindrical face right through the SE silhouette,
    # rather than leaving a contrasting one-pixel band of the light base.
    # Along each native diagonal, copy the actual nearby interior pigment.
    interior=g.im.copy()
    warm_shades=[tuple(bytes.fromhex(c[1:]))+(255,) for c in PARCHMENT[2:4]]
    for y in range(8,28):
        for x in range(11,30):
            if x+y<37 or not interior.getpixel((x,y))[3]:continue
            inward=x+y-35
            sx=x-(inward+1)//2
            sy=y-inward//2
            color=interior.getpixel((sx,sy))
            g.point((x,y),color if color in warm_shades else PARCHMENT[3])
    # Round near-facing rolled end. The inner spiral is paper, not a
    # carved hole: a lit curved lip wraps around a narrow dark crevice.
    g.poly([(2,20),(4,18),(6,18),(8,19),(11,22),(12,24),(12,26),(10,28),(8,30),(6,30),(5,29),(3,29),(1,26),(1,23)],PARCHMENT[3])
    g.poly([(3,20),(6,20),(9,21),(11,24),(10,27),(8,29),(5,28),(2,26),(2,23)],PARCHMENT[4])
    g.line([(3,23),(3,21),(5,20),(7,21),(9,23),(9,25),(7,27),(5,26),(5,23),(6,22),(7,23),(7,25),(6,25)],PARCHMENT[2])
    g.line([(4,22),(4,24),(5,26)],PARCHMENT[5])
    g.line([(5,28),(7,28),(8,27)],PARCHMENT[3])
    g.line([(18,4),(21,2),(23,2)],PARCHMENT[5])
    g.line([(27,3),(28,4),(28,6)],PARCHMENT[3])
    g.line([(2,25),(3,28),(5,29)],PARCHMENT[3])
    # A narrow sealing ribbon physically wraps the barrel, its shadow
    # continuing on the lower face; wax seal sits on the central fulcrum.
    g.poly([(12,11),(14,9),(19,15),(21,17),(18,20),(15,18),(11,14),(11,12)],BLOOD[1])
    g.poly([(12,12),(14,10),(18,14),(20,17),(18,19),(16,17),(12,14)],BLOOD[3])
    g.line([(12,12),(15,14),(18,18)],BLOOD[4])
    g.poly([(13,14),(16,12),(19,13),(21,16),(19,19),(16,20),(13,18),(12,16)],BLOOD[1])
    g.texture([(14,14),(16,13),(19,14),(20,16),(18,18),(15,19),(13,17)],BLOOD,2,4,axis=(.4,.8),grain=.07)
    g.line([(14,15),(16,14),(18,15)],BLOOD[5]);g.point((16,16),BLOOD[1]);g.line([(17,15),(18,17),(16,18)],BLOOD[2])
    # No disconnected speckling on the exposed roll or its bottom-left edge.

def bandage(g):
    # Chalk/ivory linen, not pristine white plastic: folded rolls have
    # woven fibers, dappled shadow around the core and frayed endpoints.
    CLOTH=ramp('24231c 454338 746c56 a59c81 c7bca0 e5dbbc')
    def roll(x,y,w,h):
        def p(a,b):return (x+a,y+b)
        shell=[p(0,2),p(4,0),p(w-3,0),p(w-1,2),p(w-1,h-2),p(w-4,h),p(3,h),p(0,h-2)]
        g.poly(shell,CLOTH[1])
        g.texture([p(1,2),p(4,1),p(w-5,1),p(w-5,h-1),p(3,h-1),p(1,h-3)],
                  CLOTH,2,5,axis=(.16,.85),grain=.23)
        g.line([p(1,2),p(4,1),p(w-5,1)],CLOTH[5])
        g.line([p(2,h-3),p(w-5,h-3)],CLOTH[2])
        g.line([p(2,h-5),p(w-6,h-4)],CLOTH[3])
        # Plain weave/scuffs, a broken subdued fiber line.
        for j in range(3,w-6,3):
            g.point(p(j,h-4),CLOTH[2])
            g.point(p(j+1,3),CLOTH[4])
        # Recessed roll end and concentric spiral fabric.
        g.poly([p(w-6,1),p(w-2,2),p(w-1,4),p(w-1,h-2),p(w-4,h),
                p(w-6,h-2),p(w-7,4)],CLOTH[2])
        g.line([p(w-6,2),p(w-3,2),p(w-2,4),p(w-2,h-3),p(w-4,h-1),p(w-5,h-3)],CLOTH[5])
        g.line([p(w-5,3),p(w-3,4),p(w-3,h-4),p(w-4,h-3)],CLOTH[1])
        g.point(p(w-4,4),CLOTH[4])
    roll(10,4,13,9)
    roll(3,10,14,9)
    # An unspooled wrinkled strip catches light only on the high folds.
    g.poly([(11,19),(18,17),(24,20),(22,24),(27,25),(30,28),(26,30),
            (19,27),(17,23),(14,22),(10,25),(6,23)],CLOTH[1])
    g.texture([(11,19),(18,18),(23,20),(21,24),(26,26),(29,28),
               (26,29),(20,26),(18,22),(14,21),(10,24),(7,23)],
              CLOTH,2,5,axis=(.4,.6),grain=.25)
    g.poly([(18,18),(23,20),(21,24),(26,26),(28,28),(25,27),(20,25),(19,22)],CLOTH[2])
    g.line([(11,19),(18,18),(22,20)],CLOTH[5])
    g.line([(22,25),(26,27),(28,28)],CLOTH[4])
    g.line([(8,23),(10,22),(14,20)],CLOTH[3])
    for pt in [(22,24),(23,25),(25,27),(26,29),(28,28),(20,25),(13,21)]:
        g.point(pt,CLOTH[3])
    roll(11,12,16,10)

def bowl(g,ointment=False):
    pts=[(3,13),(5,10),(10,8),(21,8),(28,11),(29,15),(27,21),(22,26),(12,27),(6,23),(4,19)]
    g.texture(pts,CLAY,1,4,axis=(.8,.75));g.texture([(3,13),(7,10),(11,9),(22,9),(28,12),(28,15),(23,18),(11,18),(5,16)],CLAY,2,5);g.poly([(6,13),(10,11),(22,11),(26,13),(24,15),(20,16),(11,16),(7,15)],CLAY[1]);
    if ointment:
        g.texture([(7,13),(11,12),(20,12),(25,13),(23,16),(11,16)],HERB,1,5,axis=(.5,.5));g.poly([(10,13),(14,10),(19,11),(18,13),(22,14),(20,15),(12,15)],HERB[4]);g.line([(11,13),(14,11),(18,11)],HERB[5]);g.point((20,13),HERB[5])
    else:g.texture([(6,14),(10,12),(22,12),(25,13),(23,16),(11,16)],CLAY,0,2,axis=(.3,.8));g.line([(9,15),(14,16),(21,16)],CLAY[3])
    g.line([(5,12),(10,10),(22,10),(27,12)],CLAY[5]);g.line([(5,17),(11,20),(21,20),(27,17)],CLAY[4]);g.line([(6,21),(12,24),(20,24),(26,21)],CLAY[1]);g.line([(11,25),(20,25)],CLAY[3]);g.chip(7,20,CLAY);g.point((23,22),CLAY[2])

def gem(g,kind):
    # Jeweller's hard cut planes, kept distinct but not perfectly flat.
    # Weathered inclusions and clustered native-pixel shading describe
    # each mineral without obscuring its polished facet boundaries.
    p={
        'diamond':ramp('10191d 20333d 405d65 728e90 b1c3ba e6eee0'),
        'amethyst':ramp('1a1221 36243e 60446c 876789 b998b7 e6d1de'),
        'ruby':ramp('260f15 531f27 8b3038 b94c51 d78072 f9dfc2'),
        'emerald':ramp('13241b 234333 3b7052 65a07c 9dc5a3 dce9ce'),
        'amber':ramp('2b1b10 5d3b20 94682d c29448 debd72 f4dfa7')
    }[kind]
    if kind=='diamond':
        g.poly([(3,12),(10,5),(23,5),(29,12),(16,30)],p[0])
        g.poly([(4,12),(10,6),(13,12)],p[4])
        g.poly([(10,6),(23,6),(20,12),(13,12)],p[5])
        g.poly([(23,6),(28,12),(20,12)],p[3])
        g.poly([(4,13),(12,13),(16,28)],p[3])
        g.poly([(13,13),(19,13),(16,28)],p[2])
        g.poly([(20,13),(28,13),(16,28)],p[1])
        g.poly([(5,13),(12,13),(13,20)],p[4]);g.poly([(14,14),(19,13),(16,23)],p[3])
        g.line([(10,6),(12,12),(4,12)],p[5]);g.line([(13,13),(16,27)],p[4])
        g.line([(20,13),(16,27)],p[0]);g.line([(15,7),(21,7)],'#ffffff')
        g.point((7,13),'#ffffff');g.point((10,10),'#ffffff')
    elif kind=='amethyst':
        g.poly([(4,9),(12,2),(23,5),(29,13),(24,25),(15,30),(5,23),(2,15)],p[0])
        g.poly([(4,9),(12,3),(13,10),(8,14)],p[4]);g.poly([(12,3),(23,6),(21,11),(13,10)],p[5])
        g.poly([(23,6),(28,13),(21,11)],p[2]);g.poly([(8,14),(13,10),(21,11),(20,20),(13,23)],p[3])
        g.poly([(3,15),(8,14),(13,23),(5,23)],p[2]);g.poly([(21,11),(28,13),(24,24),(20,20)],p[1])
        g.poly([(5,23),(13,23),(15,29)],p[1]);g.poly([(13,23),(20,20),(24,24),(15,29)],p[2])
        g.line([(4,9),(12,3),(13,10),(8,14)],p[5]);g.line([(14,11),(20,12),(19,19)],p[4])
        g.line([(21,11),(20,20),(13,23)],p[1]);g.line([(14,4),(19,5)],'#fff0fb');g.point((10,9),p[5])
    elif kind=='ruby':
        g.poly([(5,7),(12,3),(23,4),(29,11),(29,20),(22,27),(13,30),(5,24),(2,15)],p[0])
        g.poly([(5,8),(12,4),(12,11),(7,15),(3,15)],p[4]);g.poly([(12,4),(22,5),(22,11),(12,11)],p[5])
        g.poly([(23,5),(28,11),(22,11)],p[3]);g.poly([(12,11),(22,11),(24,17),(18,23),(11,22),(7,15)],p[3])
        g.poly([(2,15),(7,15),(11,22),(5,23)],p[2]);g.poly([(24,17),(28,11),(28,20),(22,26),(18,23)],p[1])
        g.poly([(5,24),(11,22),(13,29)],p[1]);g.poly([(11,22),(18,23),(22,26),(13,29)],p[2])
        g.poly([(12,12),(19,12),(10,18),(8,15)],p[4]);g.line([(5,8),(12,4),(12,10)],p[5]);g.line([(12,12),(22,12),(24,17)],p[4])
        g.line([(24,17),(18,23),(11,22)],p[1]);g.line([(13,5),(19,5)],'#fff2d6');g.point((8,13),p[5])
    elif kind=='emerald':
        g.poly([(7,2),(23,2),(28,7),(28,24),(23,29),(8,29),(3,24),(3,7)],p[0])
        g.poly([(7,3),(22,3),(19,8),(11,8)],p[5])
        g.poly([(4,8),(7,3),(11,8),(11,23),(7,27),(4,23)],p[3])
        g.poly([(22,3),(27,8),(27,23),(23,28),(19,23),(19,8)],p[1])
        g.poly([(11,8),(19,8),(21,11),(21,21),(19,23),(11,23),(9,21),(9,11)],p[3])
        g.poly([(7,27),(11,23),(19,23),(23,28),(8,28)],p[2])
        g.poly([(11,9),(19,9),(9,19),(9,12)],p[4])
        g.poly([(19,10),(21,12),(21,21),(19,23),(13,23)],p[2])
        g.line([(7,3),(11,8),(19,8)],p[5]);g.line([(11,8),(9,11),(9,21),(11,23)],p[4]);g.line([(21,11),(21,21),(19,23),(11,23)],p[0])
        g.line([(9,4),(20,4)],'#f5ffe7');g.line([(5,9),(5,15)],p[4])
    else:
        # Transparent golden resin in a crisp carved octagonal cabochon
        # with an asymmetrical internal inclusion and radiant amber crown.
        g.poly([(6,7),(14,3),(24,5),(29,12),(28,21),(21,28),(10,29),(4,24),(2,15)],p[0])
        g.poly([(6,8),(14,4),(24,6),(18,12),(9,13)],p[5])
        g.poly([(3,15),(6,8),(9,13),(6,22)],p[3])
        g.poly([(9,13),(18,12),(24,6),(28,12),(21,19),(12,22),(6,22)],p[4])
        g.poly([(28,12),(27,21),(21,27),(21,19)],p[1])
        g.poly([(6,22),(12,22),(21,19),(21,27),(10,28),(4,24)],p[2])
        g.poly([(9,14),(14,13),(15,17),(12,19)],p[3])
        g.poly([(17,13),(19,14),(19,16),(16,19),(14,18),(16,16)],p[1]);g.point((16,18),p[2]);g.point((19,13),p[3])
        g.line([(6,8),(14,4),(22,6)],p[5]);g.line([(9,13),(18,12),(24,6)],p[4]);g.line([(21,19),(21,27)],p[0]);g.line([(12,6),(16,5),(20,6)],'#fff6ba');g.point((6,13),p[5])

    # Break the large uniform faces with directional dither and a few
    # dark inclusions. Restrict changes to interior pixels so no facet
    # boundary or tiny metal-like specular edge is erased.
    raw=g.im.copy()
    rgb=[tuple(bytes.fromhex(c[1:]))+(255,) for c in p]
    for y in range(2,30):
        for x in range(2,30):
            c=raw.getpixel((x,y))
            if c not in rgb[2:]: continue
            z=rgb.index(c)
            if sum(raw.getpixel((x+dx,y+dy))==c for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)))<3: continue
            h=(x*73856093 ^ y*19349663 ^ g.s)&0xffffffff
            if (x+y>=25 and BAYER[y%4][x%4] < 3) or h%41<3:
                g.point((x,y),p[max(1,z-1)])
            elif z==5 and (x+y)>20 and h%17<5:
                g.point((x,y),p[4])
    # Tiny naturally asymmetric internal inclusions beneath the surface.
    inclusions={
        'diamond':[(15,17),(17,14),(14,20)],
        'amethyst':[(12,17),(13,18),(16,16)],
        'ruby':[(14,15),(17,18),(18,19)],
        'emerald':[(13,13),(14,15),(15,16)],
        'amber':[(10,17),(12,18),(20,16)]
    }
    for x,y in inclusions[kind]:
        if raw.getpixel((x,y)) in rgb[2:5]:
            g.point((x,y),p[2]);g.point((x+1,y),p[3])


def meat(g,cooked):
    # A single identical authored silhouette and bone geometry for raw
    # and cooked joints. Roast scoring remains, red muscle replaces
    # browned cooked planes and raw fat catches pale rose highlights.
    shell=COOKED if cooked else BLOOD
    face=COOKED if cooked else FLESH
    drumstick_bone(g,3,19)
    g.texture([(7,22),(4,16),(8,10),(15,8),(21,5),(26,9),(28,16),(25,22),(21,25),(13,26)],shell,1,4,axis=(.55,.65),grain=.10)
    g.texture([(7,17),(10,11),(16,10),(21,7),(25,11),(26,15),(22,19),(17,22),(9,22)],face,2,5,grain=.12)
    for a,b in [((9,13),(14,15)),((12,10),(17,12)),((14,16),(21,18)),((18,10),(24,12)),((21,16),(25,15))]:
        g.line([a,b],shell[1] if cooked else FLESH[4]);g.point((b[0],b[1]+1),shell[3] if cooked else BLOOD[2])
    g.line([(9,23),(15,25),(21,24)],shell[2])
    if not cooked:
        g.line([(9,12),(12,11),(15,11)],FLESH[5]);g.line([(22,9),(25,10)],FLESH[5])

def coin_pile(g):
    # Five independent hammered medieval coin stacks, with ellipses
    # overlapping in depth and irregular metallic rims. No purse.
    P=ramp('34200d 684417 96651d c39640 e1b95c f6dfa0')
    def stack(x,y,w,n):
        # y denotes top face, with n separate thicknesses below it.
        for i in reversed(range(n)):
            z=y+2*i
            g.ellipse((x,z,x+w,z+5),P[0])
            g.ellipse((x+1,z,x+w-1,z+4),P[2])
            g.line([(x+1,z+3),(x+2,z+4),(x+w-2,z+4)],P[4])
            g.point((x+1,z+2),P[5])
            g.point((x+w-2,z+4),P[1])
            g.point((x+3,z+4),P[3])
        # Raised rounded face: lit upper lip, darker die-stamped center,
        # a subtle cross and intentionally discontinuous highlights.
        g.ellipse((x,y,x+w,y+5),P[1])
        g.ellipse((x+1,y,x+w-1,y+4),P[3])
        g.line([(x+1,y+1),(x+2,y),(x+w-2,y)],P[5])
        g.line([(x+2,y+4),(x+w-2,y+4)],P[2])
        g.line([(x+w//2,y+1),(x+w//2,y+3)],P[4])
        g.point((x+w//2-1,y+2),P[4]);g.point((x+w//2+1,y+2),P[2])
        g.point((x+2,y+1),P[5])
    # Deep stack first, with two differently tall stacks flanking it.
    stack(11,3,10,7)
    stack(20,9,10,6)
    stack(3,10,10,5)
    stack(13,17,10,4)
    stack(2,22,10,2)
    stack(23,25,7,1)
    g.point((19,28),P[4]);g.point((20,28),P[3])

# Supplement the new brush with hand-engraved anatomical creases and
# highlights, unique to every item. The entries describe recognizable
# surfaces: weapon socket, visor, shoulder seam, folded cloth, bottle
# meniscus, mushroom gills, botanical vein, cut facets and roasted fibres.
# These lines are painted only inside the existing authored silhouette.
ENGRAVING={
    'sword':[(STEEL[1],[(15,17),(20,12),(23,9)]),(STEEL[5],[(20,10),(22,8)])],
    'greatsword':[(STEEL[1],[(16,17),(23,10)]),(BRONZE[4],[(12,17),(14,19)])],
    'spear':[(IRON[0],[(22,10),(24,12)]),(STEEL[5],[(25,6),(26,5)])],
    'mace':[(IRON[1],[(15,15),(16,14)]),(WOOD[5],[(11,20),(13,18)])],
    'shield':[(IRON[0],[(8,18),(10,22),(14,26)]),(STEEL[3],[(18,13),(19,14)])],
    'wooden_shield':[(WOOD[0],[(10,8),(10,14),(12,19)]),(WOOD[4],[(17,9),(18,15)])],
    'buckler':[(IRON[0],[(12,19),(15,22),(18,22)]),(STEEL[4],[(15,12),(17,11)])],
    'torch':[(WOOD[0],[(8,24),(11,21),(15,17)]),(FLAME[5],[(20,10),(22,8)])],
    'lantern':[(IRON[0],[(10,23),(14,24),(20,24)]),(BRONZE[5],[(11,9),(15,9)])],
    'helmet':[(IRON[0],[(7,14),(12,14),(15,15),(24,14)]),(STEEL[4],[(8,19),(8,21)])],
    'nasal':[(IRON[0],[(17,10),(17,15)]),(STEEL[5],[(16,20),(16,24)])],
    'cap':[(LEATHER[0],[(8,13),(11,16),(14,17)]),(WOOD[4],[(8,10),(9,9)])],
    'coif':[(IRON[0],[(10,22),(14,25),(19,24),(21,22)]),(STEEL[4],[(7,18),(7,19)])],
    'chestplate':[(IRON[0],[(9,15),(12,19),(15,21)]),(STEEL[5],[(11,12),(12,13)])],
    'tunic':[(GREEN[2],[(10,10),(11,13),(10,15)]),(GREEN[3],[(13,21),(12,24)]),(LEATHER[0],[(11,18),(13,18)])],
    'gambeson':[(PADDING[0],[(11,10),(11,15)]),(PADDING[4],[(18,12),(18,14)])],
    'mail':[(IRON[0],[(8,11),(10,15),(10,17)]),(STEEL[4],[(11,12),(12,13)])],
    'surcoat':[(LINEN[0],[(14,15),(13,21),(14,25)]),(RUST[4],[(18,17),(19,21)])],
    'copper_ring':[(BRONZE[0],[(10,11),(13,13),(17,14),(21,12)]),(BRONZE[5],[(8,9),(10,6)])],
    'food':[], # Authored hardtack perforations, dried skin and apple facets.
    'fuel':[(OIL[1],[(18,22),(19,25)]),(GLASS[5],[(12,14),(10,16)])],
    'potion':[(PURPLE[1],[(21,21),(23,22),(21,24)]),(GLASS[5],[(10,15),(12,13)])],
    'toadstool':[(BLOOD[0],[(10,9),(13,9),(16,8)]),(BONE[5],[(17,5),(18,5)])],
    'chanterelle':[(GOLD[1],[(11,7),(15,11),(16,12)]),(GOLD[5],[(13,6),(14,7)])],
    'brown_mushroom':[(WOOD[0],[(11,9),(15,10),(18,9)]),(WOOD[4],[(12,4),(14,3)])],
    'yarrow':[(HERB[1],[(14,20),(16,22),(17,23)]),(LINEN[5],[(18,3),(18,4)])],
    'chamomile':[(HERB[0],[(16,21),(15,24)]),(LINEN[5],[(16,2),(18,3)])],
    'sage':[(GREEN[0],[(10,8),(12,11),(13,15)]),(HERB[4],[(20,11),(19,14)])],
    'incense':[(BRONZE[0],[(8,20),(13,22),(21,22),(25,20)]),(GOLD[4],[(15,18),(17,19)])],
    'grimoire':[],
    'sealed_scroll':[],
    'bandage':[],
    'water_bottle':[(WATER[2],[(11,22),(14,23),(17,23)]),(GLASS[5],[(10,15),(12,13)])],
    'blood_bottle':[(BLOOD[0],[(17,21),(20,24)]),(GLASS[5],[(10,15),(12,13)])],
    'ointment':[(HERB[2],[(14,13),(18,14),(21,13)]),(CLAY[1],[(9,21),(12,23)])],
    'ceramic_bowl':[(CLAY[0],[(10,15),(14,16),(21,15)]),(CLAY[4],[(8,19),(12,21)])],
    'diamond':[],
    'amethyst':[],
    'ruby':[],
    'emerald':[],
    'amber':[],
    'raw_meat':[],
    'cooked_meat':[],
    'gold':[],
}

def engrave(g):
    mask=g.im.getchannel('A')
    ink=Image.new('RGBA',(SIZE,SIZE));d=ImageDraw.Draw(ink)
    for shade,points in ENGRAVING.get(g.id,[]): d.line(points,fill=shade,width=1)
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
    'lantern':lantern,'helmet':lambda g:helmet(g,'helmet'),'reinforced_helm':lambda g:helmet(g,'helmet'),'nasal':lambda g:helmet(g,'nasal'),
    'cap':lambda g:helmet(g,'cap'),'coif':lambda g:helmet(g,'coif'),'chestplate':lambda g:garment(g,'chestplate'),'reinforced_cuirass':lambda g:garment(g,'chestplate'),
    'tunic':lambda g:garment(g,'tunic'),'gambeson':lambda g:garment(g,'gambeson'),'mail':lambda g:garment(g,'mail'),'surcoat':lambda g:garment(g,'surcoat'),
    'copper_ring':ring,'food':rations,'fuel':lambda g:bottle(g,OIL,'fuel'),'potion':lambda g:bottle(g,PURPLE,'potion'),
    'toadstool':lambda g:mushrooms(g,'toadstool'),'chanterelle':lambda g:mushrooms(g,'chanterelle'),'brown_mushroom':lambda g:mushrooms(g,'brown_mushroom'),
    'yarrow':lambda g:herbs(g,'yarrow'),'chamomile':lambda g:herbs(g,'chamomile'),'sage':lambda g:herbs(g,'sage'),'incense':incense,'grimoire':grimoire,
    'sealed_scroll':scroll,'bandage':bandage,'water_bottle':lambda g:bottle(g,WATER,'water_bottle'),'blood_bottle':lambda g:bottle(g,BLOOD,'blood_bottle'),
    'ointment':lambda g:bowl(g,True),'ceramic_bowl':bowl,'diamond':lambda g:gem(g,'diamond'),'amethyst':lambda g:gem(g,'amethyst'),
    'ruby':lambda g:gem(g,'ruby'),'emerald':lambda g:gem(g,'emerald'),'amber':lambda g:gem(g,'amber'),
    'raw_meat':lambda g:meat(g,False),'cooked_meat':lambda g:meat(g,True),'gold':coin_pile,
}
from gem_art import GEM_PAINTERS
PAINTERS.update(GEM_PAINTERS)
ALIASES={'oil':'fuel','rations':'food'}

# Fine gear retains its legacy inventory ID and real ordinary finished
# silhouette. Native inlays echo res://fine_armor_art.gd: upper-left
# light, thin rim, central engraving and isolated golden rivets.
FINE_RAMP=ramp('5c492f 8b6a3d ba9254 d9b677')
FINE_BASE={'reinforced_helm':'helmet','reinforced_cuirass':'chestplate'}
def fine_icon(base,kind):
    im=base.copy()
    def point(p,level=2):
        x,y=p
        if not (0<=x<32 and 0<=y<32) or not im.getpixel(p)[3]:return
        ImageDraw.Draw(im).point(p,fill=FINE_RAMP[max(0,min(3,level-int(x>17)))])
    def line(pts,level=2):
        for a,b in zip(pts,pts[1:]):
            n=max(1,math.ceil(math.dist(a,b)*1.5))
            for i in range(n+1):
                p=tuple(math.floor(a[k]+(b[k]-a[k])*i/n+.5) for k in range(2))
                point(p,level)
    if kind=='reinforced_helm':
        line([(7,9),(11,7),(20,7),(24,9)],3)
        line([(8,10),(12,9),(20,9),(24,10)],1)
        line([(10,25),(16,26),(22,25)],2)
        line([(15,10),(15,12)],2)
        for p in [(12,21),(18,21)]:point(p,2)
    elif kind=='reinforced_cuirass':
        line([(10,7),(13,9),(16,10),(19,9),(22,7)],3)
        line([(5,11),(7,13),(10,14)],2)
        line([(22,14),(25,12),(26,10)],2)
        line([(15,12),(15,17)],2)
        line([(12,14),(15,15),(18,14)],2)
        point((15,14),3)
        line([(10,23),(13,24),(15,23),(20,24),(22,23)],2)
        line([(11,26),(16,27),(20,26)],1)
        for p in [(12,25),(18,25)]:point(p,3)
    return im

def build(dest):
    dest.mkdir(parents=True,exist_ok=True)
    rows=math.ceil(len(PAINTERS)/COLS); atlas=Image.new('RGBA',(COLS*SIZE,rows*SIZE)); records=[]; used_hash=set()
    for i,(id,paint) in enumerate(PAINTERS.items()):
        g=Icon(id)
        if id in FINE_BASE:
            base=next(r for r in records if r['id']==FINE_BASE[id])['rect']
            u,v,w,h=base
            g.im=fine_icon(atlas.crop((u,v,u+w,v+h)),id)
        else:
            paint(g)
            if id!='incense':engrave(g);g.ink_finish()
            keep_margin(g)
        alpha=g.im.getchannel('A');alpha_bytes=alpha.tobytes();values=set(alpha_bytes);assert values==({0,104,255} if id=='incense' else {0,255}),(id,values)
        bounds=alpha.getbbox();assert bounds and sum(p>0 for p in alpha_bytes)>=100,(id,bounds)
        digest=hashlib.sha256(g.im.tobytes()).hexdigest();assert digest not in used_hash,id;used_hash.add(digest)
        opaque=[pixel for pixel in (g.im.getpixel((x,y)) for y in range(SIZE) for x in range(SIZE)) if pixel[3]==255]
        luma=[(3*r+6*g+b)//10 for r,g,b,_ in opaque]
        x,y=(i%COLS*SIZE,i//COLS*SIZE);atlas.paste(g.im,(x,y));records.append({'id':id,'rect':[x,y,SIZE,SIZE],'opaque_pixels':len(opaque),'ink_texels':sum(l<48 for l in luma),'highlight_texels':sum(l>=140 for l in luma),'sha256_rgba':digest})
        if id=='incense':records[-1]['shadow_texels']=alpha_bytes.count(104)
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
    print(f'{len(records)} individually painted icons; {atlas.size}; native alpha and distinct hashes OK')
