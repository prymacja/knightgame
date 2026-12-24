#!/usr/bin/env python3
"""Native harvested botanical inventory illustrations for Lord's Will.
32x32 hard-alpha pigment, no resampling, copying photographs, or source-image
pixels. Names/use flags from alchemy/herb_powers_roguelike_V2.xlsx. Excluded real
botanical entries have art available but no live inventory registration.
"""
from pathlib import Path
import hashlib, json, math, sys
from PIL import Image, ImageDraw, ImageFont
from bake import Icon, ramp, keep_margin

ROOT = Path(__file__).resolve().parents[2]
SIZE, COLS = 32, 8
# Muted dried-leaf ramps: shadow mass, broad olive/bark planes, worn highlight.
OLIVE = ramp('11170d 222c1c 3c4a31 626c4b 858c65 aeb187')
SILVER_LEAF = ramp('141a14 2b3328 4c5844 738169 939a81 b8b99a')
DRY = ramp('181a0d 30331e 4e5536 727548 959665 bbad85')
DARK_LEAF = ramp('0f140e 202e20 344737 526649 76885d a0a779')
STEM = ramp('16160b 2d321c 4d5531 756f4a 9f8c60 bca780')
TWIG = ramp('18110a 2b2016 563f27 806541 a88a5c c6aa7c')
ROOT_RAMP = ramp('18110b 2d2117 563e2c 80634a a88761 c7ad84')
PALE_ROOT = ramp('1c140b 412f1d 6e5733 997c4b b79a66 cab88b')
CORD = ramp('231b10 41321e 695437 8a724a a8946b c9b98e')
PINK = ramp('21131c 492735 754653 a26d7d c48e96 e1b9b4')
WINE = ramp('211014 411d2b 703447 99576a b87b83 d8a6a0')
VIOLET = ramp('1b1624 3d3049 635371 8a7997 afa0b3 d0c1ca')
BLUE = ramp('131e22 293844 465a71 687f98 95a4b9 bbc2ce')
GOLDEN = ramp('231b0b 422f15 765623 a5853c c2a35f d9c08f')
AMBER = ramp('24160c 482d13 784b21 a56f34 c08e4d cfaf7c')
CREAM = ramp('2a291c 504c34 7b7752 aaa47c cec69f e6d9bb')
BERRY = ramp('11171a 222733 404255 646276 898391 b4a6ae')
BRACKET = ramp('141611 303125 515240 73735e 94917c b4ae98')
BROWN_CAP = ramp('16120a 362a1b 5b4733 886c4c aa906e cdb68e')
# (u,n): relative position along leaf and its transverse half-width.
PROFILES={
 'lance':[(0,0),(.20,.64),(.42,1),(.67,.65),(1,0),(.64,-.77),(.35,-.92),(.12,-.42)],
 'oval':[(0,0),(.16,.76),(.43,1),(.72,.83),(.97,.24),(1,0),(.91,-.44),(.65,-.95),(.33,-.94),(.12,-.55)],
 'tongue':[(0,0),(.18,.56),(.38,.93),(.68,1),(.86,.61),(1,0),(.84,-.63),(.56,-.92),(.31,-.72),(.10,-.33)],
 'heart':[(0,0),(.05,.69),(.18,1),(.37,1),(.63,.61),(1,0),(.65,-.60),(.35,-.99),(.15,-.88),(.04,-.55)],
 'serrate':[(0,0),(.17,.61),(.27,.44),(.35,1),(.46,.69),(.56,.98),(.64,.51),(.77,.53),(1,0),(.73,-.60),(.61,-.51),(.50,-.97),(.39,-.69),(.30,-.91),(.23,-.52)],
 'lobed':[(0,0),(.19,.62),(.23,.30),(.38,1),(.43,.32),(.62,.85),(.65,.23),(1,0),(.67,-.23),(.57,-.78),(.48,-.30),(.35,-1),(.26,-.38),(.14,-.58)],
 'scalloped':[(0,0),(.10,.71),(.18,.78),(.26,.65),(.37,1),(.45,.82),(.53,.98),(.66,.65),(.75,.72),(.87,.41),(1,0),(.81,-.40),(.67,-.70),(.57,-.62),(.47,-.96),(.35,-.81),(.27,-.92),(.11,-.62)],
 'long':[(0,0),(.24,.56),(.5,.8),(.74,.53),(1,0),(.75,-.53),(.47,-.77),(.23,-.50)],
}

def pt(a,b): return round(a),round(b)
def safe_pt(a,b): return max(2,min(29,round(a))),max(2,min(29,round(b)))

def rline(g,path,pal=STEM,width=1):
    if width>1:g.line(path,pal[1],width)
    g.line(path,pal[3] if width>1 else pal[2])
    if len(path)>1 and width>1:
        a,b=path[-2],path[-1]
        if abs(a[0]-b[0])+abs(a[1]-b[1])>=2:g.line([pt((a[0]+b[0])/2,(a[1]+b[1])/2),b],pal[4])

def stems(g,paths,pal=STEM):
    for path in paths:rline(g,path,pal,2)

def leaf(g,base,tip,width,pal=OLIVE,shape='lance',vein=True):
    dx,dy=tip[0]-base[0],tip[1]-base[1]; d=max(1.,math.hypot(dx,dy));nx,ny=-dy/d,dx/d
    pts=[pt(base[0]+dx*u+nx*width*n,base[1]+dy*u+ny*width*n) for u,n in PROFILES[shape]]
    if width<1.5 or d<5:g.poly(pts,pal[3]);g.point(base,pal[2]);g.point(tip,pal[4] if dx+dy<0 else pal[2]);return
    g.texture(pts,pal,1,4,axis=(.68,.7),grain=.045)
    if vein:
        t1=pt(base[0]+dx*.22,base[1]+dy*.22);t2=pt(base[0]+dx*.77,base[1]+dy*.77)
        g.line([base,t1],pal[2]);g.line([t1,t2],pal[3]);g.point(tip,pal[3])
        if width>=3.0 and shape in ('heart','scalloped','serrate','tongue','oval'):
            for k,side in ((.40,1),(.61,-1)):
                a=pt(base[0]+dx*k,base[1]+dy*k);b=pt(base[0]+dx*(k+.12)+nx*width*.60*side,base[1]+dy*(k+.12)+ny*width*.60*side);g.line([a,b],pal[2])

def leaves(g,rows,pal=OLIVE,shape='lance'):
    for a,b,w in rows:leaf(g,a,b,w,pal,shape)

def tie(g,x,y,w=6,tilt=1,kind=None):
    # Individual hand-tied wraps, looped slipknots, irregular double wraps
    # and crossed knots; no identical bright horizontal ribbon on every stem.
    if kind is None:kind=('knot','double','twist','loop')[g.s%4]
    l=x-w//2;r=x+(w-1)//2
    if kind=='knot':
        g.line([(l,y),(x,y+1),(r,y+tilt)],CORD[2],2)
        g.line([(l,y-1),(x,y),(r-1,y+tilt-1)],CORD[3]);g.point((l,y-1),CORD[4])
        k=(x+1,y+1);g.line([k,(x+3,y+3),(x+3,y+4)],CORD[2]);g.line([k,(x,y+4),(x-2,y+5)],CORD[3]);g.point(k,CORD[4])
    elif kind=='double':
        g.line([(l,y-1),(x,y),(r,y+tilt-1)],CORD[1],2);g.line([(l,y-1),(x,y),(r,y+tilt-1)],CORD[3]);g.point((l,y-1),CORD[4])
        g.line([(l+1,y+1),(x,y+2),(r,y+tilt+1)],CORD[2]);g.line([(x,y+2),(x+2,y+3),(r+2,y+tilt+3)],CORD[3]);g.point((r,y+tilt+1),CORD[4])
    elif kind=='twist':
        g.line([(l,y),(x+1,y+1),(r,y+tilt)],CORD[2],2);g.line([(l,y-1),(x,y),(r,y+tilt-1)],CORD[3])
        g.line([(l+1,y+2),(x,y+1),(r-1,y-1)],CORD[3]);g.point((x,y+1),CORD[4]);g.line([(x,y+1),(x+1,y+3),(r+2,y+3)],CORD[2])
    else:
        g.line([(l,y),(x,y+1),(r,y+tilt)],CORD[2]);g.line([(l+1,y-1),(x,y),(r-1,y+tilt-1)],CORD[3]);g.point((l+1,y-1),CORD[4])
        k=(r-1,y+tilt);g.line([k,(r+1,y+tilt),(r+2,y+tilt+2),(r,y+tilt+3),k],CORD[2]);g.point(k,CORD[4]);g.line([k,(r-1,y+tilt+3)],CORD[3])

def flower(g,x,y,pal=PINK,center=GOLDEN,kind='star'):
    if kind=='tiny':
        g.line([(x-1,y),(x+1,y)],pal[3]);g.line([(x,y-1),(x,y+1)],pal[4]);g.point((x,y),center[3]);return
    if kind=='cupped':
        g.poly([(x-3,y-1),(x-2,y-3),(x+1,y-3),(x+3,y-1),(x+2,y+2),(x,y+3),(x-2,y+2)],pal[2]);g.line([(x-2,y-1),(x-2,y-2),(x,y-2),(x+1,y-1)],pal[5]);g.line([(x-2,y),(x,y+2),(x+2,y)],pal[3]);g.point((x,y),center[2]);g.point((x+1,y),center[4]);return
    g.poly([(x-1,y-3),(x+1,y-3),(x+1,y-1),(x+3,y-1),(x+3,y+1),(x+1,y+1),(x+1,y+3),(x-1,y+2),(x-2,y+1),(x-3,y+1),(x-3,y-1),(x-1,y-1)],pal[3])
    for px,py in [(x-1,y-2),(x,y-3),(x-2,y-1),(x-3,y),(x,y-1)]:g.point((px,py),pal[4])
    g.line([(x+2,y+1),(x+1,y+2)],pal[2]);g.point((x,y+2),pal[2]);g.point((x,y),center[3]);g.point((x-1,y),center[4])

def bud(g,x,y,pal=GOLDEN):g.rect((x,y,x+1,y+1),pal[2]);g.point((x,y),pal[4])

def dry_spike(g,top,bottom,pal=VIOLET,dense=False):
    x,y=top; bx,by=bottom;rline(g,[bottom,top],STEM,1)
    if dense:
        g.poly([(x,y),(x+2,y+1),(x+2,y+3),(x+3,y+4),(x+2,y+7),(x-1,y+8),(x-2,y+6),(x-2,y+3)],pal[2])
        for p in [(x,y+1),(x-1,y+3),(x+1,y+3),(x-1,y+5),(x+1,y+6)]:g.line([p,(p[0]+1,p[1])],pal[4]);g.point(p,pal[3 if p[1]>y+4 else 5])
        g.point((x+2,y+5),pal[1]);g.point((x-1,y+7),pal[3])
    else:
        for yy,side in [(y,0),(y+2,1),(y+4,-1),(y+6,1)]:
            q=pt(x+(bx-x)*(yy-y)/max(1,by-y),yy);g.point(q,pal[4]);g.point((q[0]+side,q[1]),pal[3])

def berry(g,x,y,pal=BERRY):
    g.poly([(x-1,y),(x,y-1),(x+1,y-1),(x+2,y),(x+1,y+2),(x,y+2),(x-1,y+1)],pal[2]);g.point((x,y),pal[5]);g.point((x+1,y+1),pal[1]);g.point((x,y+1),pal[3])

def bell(g,x,y,pal=VIOLET):
    g.poly([(x-1,y),(x+1,y),(x+1,y+2),(x+2,y+4),(x-2,y+4),(x-1,y+2)],pal[2]);g.line([(x-1,y+1),(x-1,y+3),(x-2,y+4)],pal[4]);g.line([(x-1,y+4),(x+1,y+4)],pal[1]);g.point((x,y+3),pal[3])

def pinnate(g,a,b,pal=OLIVE,shape='serrate',width=1.6):
    rline(g,[a,b],STEM);dx,dy=b[0]-a[0],b[1]-a[1]
    for t,side in [(.22,-1),(.43,1),(.61,-1),(.78,1)]:
        base=pt(a[0]+dx*t,a[1]+dy*t);tip=safe_pt(base[0]+dx*.29+dy*.32*side,base[1]+dy*.29-dx*.32*side);leaf(g,base,tip,width,pal,shape)
    leaf(g,pt(a[0]+dx*.76,a[1]+dy*.76),b,width,pal,'lance')

def mugwort(g):
    # Silvery divided foliage with old reddish-brown flower panicles.
    stems(g,[[(14,29),(12,20),(9,12),(5,5)],[(16,29),(16,19),(17,11),(16,3)],[(20,28),(22,18),(25,10),(27,6)]],TWIG)
    leaves(g,[((12,20),(3,11),3),((11,16),(2,17),2.3),((14,17),(18,9),2.2),((16,21),(9,9),3.2),((17,15),(12,5),2.2),((20,23),(29,15),3.1),((22,17),(29,10),2.4),((21,16),(19,7),2.1)],SILVER_LEAF,'lobed')
    for x,y in [(5,5),(16,3),(27,6)]:
        for dx,dy in [(-2,3),(2,2),(0,0)]:rline(g,[(x,y+5),(x+dx,y+dy)],STEM);bud(g,x+dx,y+dy-1,AMBER)
    tie(g,17,25,7,-1,'knot')


def betony(g):
    # Purple wood-betony whorls on tall stems, lower wrinkled heart leaves.
    stems(g,[[(12,29),(10,22),(8,13),(7,4)],[(16,29),(16,20),(17,13),(16,2)],[(21,28),(23,19),(26,6)]])
    leaves(g,[((11,22),(3,15),3.3),((13,20),(5,11),3.1),((16,23),(21,15),2.5),((18,20),(21,10),2.2),((23,22),(29,16),3.0)],DRY,'heart')
    for t,b in [((7,4),(8,14)),((16,2),(17,12)),((26,6),(23,18))]:dry_spike(g,t,b,PINK,True)
    tie(g,17,25,8,1,'double')


def st_johns_wort(g):
    # Opposite little oval leaves and terminal clusters of distinct five petals.
    stems(g,[[(14,29),(11,19),(7,10)],[(16,29),(17,18),(15,5)],[(19,29),(21,19),(25,10)]])
    leaves(g,[((12,22),(6,20),1.6),((12,22),(15,16),1.2),((10,16),(3,15),1.5),((10,16),(12,10),1.3),((17,19),(11,14),1.3),((17,19),(24,15),1.4),((21,20),(28,21),1.4),((22,15),(29,14),1.3),((22,15),(20,9),1.3)],OLIVE,'oval')
    for a,b in [((7,10),(5,6)),((7,10),(10,8)),((15,5),(14,4)),((17,12),(20,8)),((25,10),(27,6)),((25,10),(25,11))]:rline(g,[a,b],STEM)
    for x,y in [(5,6),(14,4),(20,8),(27,6)]:flower(g,x,y,GOLDEN,AMBER)
    flower(g,10,8,GOLDEN,AMBER,'tiny');bud(g,25,11,GOLDEN)
    tie(g,17,25,6,2,'twist')


def mandrake(g):
    # Excavated knotted taproot. Forked branches are vegetal, not a humanoid face.
    root=[(14,10),(18,9),(22,12),(22,16),(19,20),(21,25),(23,28),(22,30),(19,29),(17,25),(16,22),(15,26),(12,29),(8,30),(9,27),(11,24),(12,20),(9,18),(8,15),(12,12)]
    g.texture(root,ROOT_RAMP,1,5,axis=(.6,.64),grain=.07)
    g.poly([(14,11),(18,10),(20,13),(19,17),(16,21),(15,17),(12,15)],ROOT_RAMP[4])
    g.line([(12,13),(11,16),(13,19),(12,22),(11,25)],ROOT_RAMP[3]);g.line([(20,14),(18,18),(17,21),(18,24),(20,28)],ROOT_RAMP[2])
    g.line([(11,20),(7,22),(6,25)],ROOT_RAMP[2]);g.line([(20,20),(24,22),(27,25)],ROOT_RAMP[2]);g.line([(14,25),(15,28),(14,30)],ROOT_RAMP[2])
    g.line([(9,17),(12,17)],ROOT_RAMP[1]);g.line([(17,13),(21,14)],ROOT_RAMP[2]);g.line([(13,19),(16,20)],ROOT_RAMP[2])
    leaves(g,[((15,12),(4,5),3.6),((16,11),(10,2),3.1),((18,11),(20,2),3.6),((19,12),(29,7),3.8)],DARK_LEAF,'tongue')
    rline(g,[(15,13),(16,9),(18,6)],STEM,2)


def dwarf_elder(g):
    # Dried pinnate greenery beneath a flat compound bunch of dusky berries.
    stems(g,[[(10,28),(14,19),(15,7)],[(17,29),(19,18),(23,6)]],TWIG)
    for a,b in [((14,21),(4,11)),((15,20),(24,12)),((18,22),(28,19))]:pinnate(g,a,b,DARK_LEAF,'serrate',1.8)
    for p,b in [((15,10),(6,6)),((15,10),(9,4)),((15,10),(13,3)),((15,10),(17,4)),((23,9),(20,4)),((23,9),(25,3)),((23,9),(28,6)),((23,9),(25,8))]:rline(g,[p,b],STEM);berry(g,*b,BERRY)
    tie(g,15,25,5,1,'loop')


def vervain(g):
    # Slender, forked wiry spikes bearing tiny pale mauve flowers.
    stems(g,[[(15,29),(13,20),(11,13),(5,5)],[(15,29),(17,16),(16,3)],[(16,29),(21,19),(27,7)]])
    rline(g,[(17,16),(22,8),(22,4)],STEM)
    leaves(g,[((13,22),(4,16),2.6),((12,19),(4,10),2),((16,23),(20,17),2),((18,19),(26,12),2.4),((20,22),(28,19),2)],OLIVE,'lobed')
    dry_spike(g,(5,5),(11,14),VIOLET,False);dry_spike(g,(16,3),(17,13),VIOLET,False);dry_spike(g,(22,3),(21,12),VIOLET,False);dry_spike(g,(27,7),(23,17),VIOLET,False)
    # Cut stalks meet in a rougher narrow unbound bunch; no wrapping.
    rline(g,[(15,29),(16,25)],TWIG,2)


def valerian(g):
    # Dry rootstock with abundant hanging fibrous roots and one flowering sprig.
    stems(g,[[(15,18),(12,11),(10,4)],[(17,18),(19,10),(21,4)]])
    for a,b in [((13,14),(5,9)),((14,16),(5,15)),((19,14),(28,9)),((19,16),(27,15))]:pinnate(g,a,b,DRY,'lance',1.25)
    for p,b in [((11,7),(6,4)),((11,7),(10,2)),((11,7),(13,4)),((20,7),(17,4)),((20,7),(21,2)),((20,7),(25,5))]:rline(g,[p,b],STEM);flower(g,*b,CREAM,PINK,'tiny')
    g.texture([(12,16),(19,16),(22,19),(21,22),(16,24),(11,21)],ROOT_RAMP,1,4,grain=.05)
    stems(g,[[(12,21),(7,24),(5,29)],[(13,21),(10,25),(10,30)],[(14,21),(15,26),(13,30)],[(16,21),(18,24),(16,29)],[(19,21),(21,25),(22,30)],[(20,21),(25,24),(27,28)],[(18,22),(19,27),(20,29)]],ROOT_RAMP)
    # Unbound, uprooted rootstock; natural junction instead of twine.
    g.line([(14,17),(17,18),(20,18)],ROOT_RAMP[2])


def hounds_tongue(g):
    # One wine-brown cyme and broad, gray/hairy tongue-shaped leaves.
    stems(g,[[(14,29),(13,19),(12,12),(8,5)],[(18,29),(20,19),(22,10),(25,5)]])
    leaves(g,[((14,26),(3,18),4.4),((13,21),(4,10),3.9),((13,19),(12,6),3.1),((19,24),(29,16),3.7),((21,18),(26,9),3.1)],SILVER_LEAF,'tongue')
    for p,b in [((12,12),(9,8)),((12,11),(5,6)),((8,5),(8,3)),((22,10),(19,6)),((22,10),(26,7)),((25,5),(27,3))]:rline(g,[p,b],STEM);flower(g,*b,WINE,CREAM,'tiny')
    tie(g,17,26,6,-1,'loop')


def henbane(g):
    # Pale, greenish black-henbane cups with dull purple throat veins.
    stems(g,[[(13,28),(11,20),(9,12),(8,7)],[(17,29),(17,17),(18,5)],[(20,28),(23,17),(25,8)]])
    leaves(g,[((12,22),(2,17),3.9),((10,17),(3,9),2.8),((16,24),(25,23),3.5),((18,19),(28,14),3.4),((17,16),(14,9),2.6)],DRY,'serrate')
    for src,(x,y) in [((9,12),(8,7)),((18,9),(18,5)),((24,13),(25,8))]:
        rline(g,[src,(x,y+2)],STEM);flower(g,x,y,CREAM,WINE,'cupped');g.line([(x-2,y-1),(x,y+1),(x+2,y-1)],WINE[2]);g.point((x,y),WINE[1]);g.point((x-2,y-2),CREAM[5])
    tie(g,16,25,7,1,'double')


def centaury(g):
    # Small pink funnel-stars in branching terminal clusters, smooth little leaves.
    stems(g,[[(13,29),(12,20),(8,12),(5,7)],[(16,29),(17,18),(15,8),(16,4)],[(20,29),(21,20),(25,12),(26,8)]])
    leaves(g,[((12,22),(5,17),1.9),((12,22),(15,16),1.6),((15,17),(10,12),1.4),((17,20),(25,17),1.6),((21,22),(28,20),1.7),((21,20),(19,13),1.3)],DARK_LEAF,'oval')
    for p,b in [((8,12),(3,8)),((8,12),(8,5)),((15,8),(12,5)),((16,7),(19,5)),((25,12),(24,7)),((25,12),(29,10))]:rline(g,[p,b],STEM)
    for x,y in [(5,7),(16,4),(26,8)]:flower(g,x,y,PINK,CREAM)
    for x,y in [(8,5),(12,5),(19,5),(24,7),(29,10)]:flower(g,x,y,PINK,CREAM,'tiny')
    tie(g,16,25,7,-2,'twist')


def pore_plane(g,pts,pal=CREAM):
    # Underside is a separate flat, matte plane with pores IN its silhouette.
    # A local mask keeps the native stipple from becoming detached edge pixels.
    g.texture(pts,pal,2,4,axis=(.34,.88),grain=.045)
    mask=Image.new('1',(SIZE,SIZE));ImageDraw.Draw(mask).polygon(pts,fill=1)
    for y in range(2,30):
        for x in range(2,30):
            if not all(mask.getpixel((x+dx,y+dy)) for dx,dy in ((0,0),(-1,0),(1,0),(0,1),(0,-1))):continue
            v=(x*37+y*13+x*y*7+g.s)%19
            if v in (0,1,6,9,13):g.point((x,y),pal[2 if v in (1,9) else 3])


def tinder_fungus(g):
    # A sideways detached hoof conk, not a round pebble: the broadly clipped
    # tree attachment is at upper right; a tapering convex crust slopes into
    # the long curved lip at lower left, with a planar porous lower face.
    crust=[(3,18),(4,14),(7,10),(10,8),(15,5),(21,3),(27,3),(29,5),(29,13),(27,17),(24,20),(20,21),(15,23),(9,23),(5,22),(2,20)]
    g.texture(crust,BRACKET,1,4,axis=(.6,.7),grain=.055)
    g.texture([(4,15),(8,10),(15,6),(21,4),(27,4),(27,7),(23,8),(17,9),(12,11),(8,14),(5,17)],BRACKET,2,5,grain=.055)
    # Three weathered growth shelves follow the same curved conk surface.
    for path in [[(4,15),(7,12),(12,9),(17,8),(22,7),(26,8),(28,9)],[(3,18),(7,16),(12,13),(18,12),(23,11),(27,12),(29,13)],[(5,20),(10,19),(15,17),(21,15),(25,15),(27,16)]]:
        g.line(path,BRACKET[1]);g.line([(x,y-1) for x,y in path[1:-1]],BRACKET[3])
    g.line([(4,13),(7,10),(10,8),(15,5)],BRACKET[4]);g.line([(21,4),(26,4)],BRACKET[4])
    # Flat, pale ochre-gray underside, slightly foreshortened. The shape
    # is contiguous; the muted tan fibrous cut occupies the attachment end.
    pores=[(2,20),(7,21),(11,20),(15,20),(20,18),(24,17),(28,15),(28,18),(26,21),(23,24),(18,26),(12,27),(8,27),(4,25),(2,23)]
    pore_plane(g,pores,PALE_ROOT)
    g.line([(3,20),(7,21),(11,20),(15,20),(20,18),(24,17),(28,15)],BRACKET[1]);g.line([(3,22),(7,22),(11,21),(15,21),(20,19),(24,18),(27,16)],CREAM[4])
    # Broken clipped attachment, not a separate fragment or floating garnish.
    g.texture([(25,4),(27,3),(29,5),(29,12),(27,14),(25,11)],ROOT_RAMP,1,4,axis=(.45,.65),grain=.04)
    g.line([(26,5),(26,8),(27,11)],ROOT_RAMP[4]);g.line([(28,6),(28,9),(27,12)],ROOT_RAMP[2]);g.point((25,11),BRACKET[2])


def thin_fan(g,cap,underside,bands,pal=BRACKET):
    # A thin half-fan shelf, not an oval bun. Dark irregular occlusion and
    # concentric growth arcs share the clipped attachment point at the rear.
    pore_plane(g,underside,CREAM)
    g.texture(cap,pal,1,4,axis=(.65,.7),grain=.055)
    for i,arc in enumerate(bands):
        g.line(arc,pal[1 if i%2==0 else 2]);g.line([(x,y-1) for x,y in arc[1:-1]],pal[4 if i==1 else 3])
    # The exposed scalloped lower margin stays a fine broken cream lip.
    edge=underside[:len(underside)//2]
    for i in range(len(edge)-1):
        a,b=edge[i:i+2]
        if i%3!=2:g.line([(a[0],a[1]+1),(b[0],b[1]+1)],CREAM[4 if i<3 else 3])


def tree_fungus(g):
    # Two wide overlapping shelf fans and a smaller clipped cap at the rear;
    # thin scalloped free edges, tapering to narrow attachment surfaces.
    # Back fan: cool, subdued brown-green crust.
    a=[(19,3),(23,3),(26,4),(28,6),(28,8),(26,9),(25,11),(21,11),(19,12),(15,12),(13,11),(10,11),(8,9),(10,7),(13,6),(16,4)]
    a_under=[(8,9),(10,11),(13,11),(15,12),(19,12),(21,11),(25,11),(28,8),(27,11),(25,13),(20,14),(15,14),(11,13),(8,11)]
    thin_fan(g,a,a_under,[[(11,8),(14,7),(18,5),(22,5),(25,6)],[(10,9),(14,10),(19,9),(23,8),(27,7)]],BRACKET)
    # Middle/right fan sits flush with (and occludes) the back shelf. A
    # separate weathered cinnamon-gray banding makes both readable.
    b=[(23,10),(27,9),(29,11),(30,14),(29,15),(29,17),(25,19),(22,18),(19,19),(16,17),(14,16),(15,14),(18,12),(21,12)]
    b_under=[(14,16),(16,17),(19,19),(22,18),(25,19),(29,17),(30,14),(30,17),(27,20),(25,21),(22,21),(19,21),(16,19),(14,18)]
    thin_fan(g,b,b_under,[[(17,14),(20,13),(24,12),(27,12),(29,14)],[(15,16),(19,17),(23,16),(26,16),(29,14)]],BROWN_CAP)
    # Front/lower fan: broad half-disc free edge, pointed attachment clipped
    # flush behind both shelves, dark seam immediately beneath the mid fan.
    c=[(13,15),(18,15),(21,17),(23,20),(22,22),(23,23),(20,25),(17,25),(16,26),(12,26),(10,25),(7,26),(4,24),(2,23),(3,21),(5,19),(8,17),(11,16)]
    c_under=[(2,23),(4,24),(7,26),(10,25),(12,26),(16,26),(17,25),(20,25),(23,23),(22,26),(20,27),(16,28),(12,28),(9,27),(6,28),(3,26),(2,25)]
    thin_fan(g,c,c_under,[[(5,20),(8,18),(12,17),(16,17),(19,18),(21,20)],[(3,22),(7,22),(10,21),(14,21),(17,20),(20,21),(22,22)],[(5,24),(8,24),(12,23),(15,23),(19,23),(21,23)]],BRACKET)
    g.line([(14,15),(18,15),(21,17)],BRACKET[1]);g.line([(9,17),(13,16),(16,16)],BRACKET[4])

# Art-only botanical references. Do not register these cells when the source
# workbook's Keep in Game? flag is No. Uncertain historical names portray a
# representative form rather than asserting a modern identification.

def periwinkle(g):
    # Cut creeping stems, leathery paired leaves and oblique blue pinwheels.
    stems(g,[[(4,26),(11,23),(17,18),(21,10),(24,5)],[(11,28),(17,25),(23,19),(27,14)]])
    leaves(g,[((11,23),(4,16),3),((13,22),(10,13),3),((17,18),(10,9),3),((19,15),(27,17),2.7),((21,11),(28,9),2.1),((22,22),(28,26),2.1)],DARK_LEAF,'oval')
    for a,b in [((16,19),(15,12)),((21,10),(24,5)),((23,19),(27,14))]:rline(g,[a,b],STEM);flower(g,*b,BLUE,CREAM)
    tie(g,11,25,6,-1)


def nettle(g):
    stems(g,[[(14,29),(12,19),(10,6)],[(18,29),(21,17),(23,4)]])
    leaves(g,[((13,24),(3,18),4),((13,22),(21,13),3.6),((12,17),(3,8),3.5),((12,17),(15,8),3),((21,23),(29,17),3.1),((21,17),(19,7),2.8),((22,15),(29,7),3.2),((10,10),(8,3),2.2)],DARK_LEAF,'serrate')
    for p,b in [((11,13),(6,12)),((22,12),(27,12)),((11,10),(4,13))]:rline(g,[p,b,(b[0],b[1]+3)],STEM);g.point((b[0],b[1]+2),DRY[4])
    tie(g,16,25,8,0)


def plantain(g):
    # Cut broad ribbed leaves and unmistakable long seed spikes.
    stems(g,[[(15,29),(10,15),(7,3)],[(17,29),(20,18),(23,2)]])
    for x,y,bx,by in [(7,3,10,13),(23,2,21,14)]:g.texture([(x-1,y),(x+1,y),(bx+1,by),(bx-1,by)],DRY,1,4,grain=.06);g.line([(x,y+1),(bx,by-1)],DRY[4])
    for a,b,w in [((14,27),(3,14),4.1),((15,25),(9,7),3.5),((17,25),(17,8),3.8),((18,27),(29,14),4),((19,25),(25,9),3.2)]:
        leaf(g,a,b,w,OLIVE,'tongue');dx,dy=b[0]-a[0],b[1]-a[1];d=math.hypot(dx,dy);nx,ny=-dy/d,dx/d
        for side in (-1,1):g.line([pt(a[0]+dx*.25,a[1]+dy*.25),pt(a[0]+dx*.58+nx*w*.55*side,a[1]+dy*.58+ny*w*.55*side),pt(a[0]+dx*.86,a[1]+dy*.86)],DRY[3])
    tie(g,16,26,8,0)


def helenium(g):
    # Dried elecampane-like flower/root reference (historical identity uncertain).
    rline(g,[(16,18),(17,11),(22,7)],STEM,2)
    leaves(g,[((15,17),(3,8),3.9),((17,14),(12,4),2.7),((18,13),(27,10),2.9)],OLIVE,'tongue')
    g.ellipse((17,2,28,12),AMBER[2]);g.ellipse((19,4,26,10),GOLDEN[3]);g.ellipse((21,6,24,9),AMBER[1])
    for a,b in [((21,5),(18,3)),((24,5),(26,3)),((25,7),(28,7)),((24,9),(26,11)),((20,9),(18,11)),((20,7),(17,7))]:g.line([a,b],GOLDEN[4])
    g.texture([(10,17),(18,16),(22,19),(20,24),(16,25),(14,28),(10,27),(8,23)],PALE_ROOT,1,4,grain=.08)
    g.line([(11,23),(8,26),(6,29)],ROOT_RAMP[2]);g.line([(19,22),(25,25),(26,29)],ROOT_RAMP[2]);g.line([(17,25),(19,29)],ROOT_RAMP[3]);g.line([(11,19),(15,20),(18,18)],PALE_ROOT[4])


def peony(g):
    # One heavy, fading rose-red bloom and two cut foliage sprigs.
    rline(g,[(13,29),(16,20),(19,12)],TWIG,2)
    leaves(g,[((14,24),(4,17),3.6),((14,22),(6,12),3.2),((17,21),(26,22),2.6),((17,18),(28,14),3.4)],OLIVE,'lobed')
    g.texture([(12,6),(14,3),(21,2),(27,5),(29,10),(27,15),(22,18),(15,15),(11,11)],WINE,1,4,grain=.08)
    for pts,pal in [([(12,6),(17,4),(20,6),(17,11),(12,10)],PINK), ([(18,3),(24,4),(27,8),(23,11),(19,7)],WINE), ([(16,10),(19,8),(24,9),(25,13),(21,15),(16,14)],PINK)]:g.texture(pts,pal,2,5,grain=.04)
    g.line([(17,9),(20,11),(23,10)],WINE[2]);g.line([(14,5),(16,4),(18,5)],PINK[5]);g.point((21,12),GOLDEN[3]);tie(g,14,25,5,0)


def celandine(g):
    # Scalloped divided leaves and simple four-petalled gold flowers.
    stems(g,[[(13,29),(11,20),(7,12),(5,5)],[(18,29),(20,18),(23,8)]])
    leaves(g,[((12,22),(3,17),3.1),((12,19),(3,9),3),((15,24),(18,14),2.4),((20,22),(28,16),3.2),((20,17),(26,12),2.5)],OLIVE,'scalloped')
    for x,y in [(5,5),(23,8),(14,7)]:
        rline(g,[(13,17),(x,y)],STEM);g.line([(x-2,y),(x+2,y)],GOLDEN[4],2);g.line([(x,y-2),(x,y+2)],GOLDEN[4],2);g.point((x,y),AMBER[2]);g.point((x-1,y-1),GOLDEN[5])
    tie(g,15,25,8,1)


def marigold_heliotrope(g):
    # Pot-marigold representative; alternative historical name uncertain.
    stems(g,[[(13,29),(11,20),(9,10)],[(19,29),(21,20),(23,10)]])
    leaves(g,[((12,24),(4,19),3),((13,19),(4,13),2.2),((19,23),(28,21),2.4),((22,19),(29,14),2.8)],DRY,'tongue')
    for x,y,s in [(8,8,5),(23,9,6)]:
        g.ellipse((x-s,y-s,x+s,y+s),AMBER[2]);g.ellipse((x-s+1,y-s+1,x+s-1,y+s-1),AMBER[4]);g.ellipse((x-2,y-2,x+2,y+2),AMBER[1])
        for dx,dy in [(0,-s+1),(3,-3),(s-1,0),(3,3),(0,s-1),(-3,3),(-s+1,0),(-3,-3)]:g.line([(x+dx,y+dy),(x+int(dx*.45),y+int(dy*.45))],GOLDEN[5 if dx+dy<0 else 3])
        g.point((x-1,y-2),GOLDEN[3]);g.point((x,y),ROOT_RAMP[0])
    tie(g,16,25,8,1)


def wild_teasel(g):
    # Cut dry seed heads with recurved bracts and short spines.
    stems(g,[[(12,29),(11,20),(8,8)],[(18,28),(21,20),(24,8)]],TWIG)
    for x,y,w,h in [(8,3,3,12),(24,3,3,12)]:
        g.texture([(x,y),(x+w,y+3),(x+w,y+8),(x+1,y+h),(x-2,y+h-1),(x-w,y+7),(x-w,y+3)],TWIG,1,4,grain=.08)
        for yy in range(y+3,y+h-1,2):g.point((x-1+(yy%3),yy),TWIG[4]);g.point((x+w-1,yy+1),TWIG[1]);g.line([(x-w+1,yy),(x-w-1,yy-1)],DRY[2]);g.point((x+w,yy),DRY[3])
        g.line([(x-1,y+h),(x-5,y+h-3),(x-6,y+h-7)],DRY[3]);g.line([(x+1,y+h),(x+5,y+h-2),(x+6,y+h-6)],TWIG[3])
    leaves(g,[((12,22),(2,17),2.5),((20,22),(29,16),2.4)],DRY,'serrate');tie(g,16,25,8,0)


def calamint_pennyroyal(g):
    # Representative axillary mint-whorls (the sheet records uncertain species).
    stems(g,[[(13,29),(11,19),(10,4)],[(19,29),(21,17),(23,5)]])
    for x,y in [(10,6),(11,11),(12,17),(23,7),(22,13),(21,19)]:g.ellipse((x-3,y-1,x+3,y+2),VIOLET[2]);g.line([(x-2,y),(x,y-1),(x+2,y)],VIOLET[4]);g.point((x+1,y+1),PINK[3])
    leaves(g,[((12,22),(5,18),2.3),((12,18),(3,15),2),((11,12),(5,9),1.7),((22,22),(29,20),2.5),((22,18),(27,14),1.9),((23,11),(28,9),2.1)],OLIVE,'scalloped');tie(g,16,25,7,0)


def balm_smallage(g):
    # Balm-like cut bunch, broad rugose scalloped leaves and minute flowers.
    stems(g,[[(15,29),(10,16),(7,7)],[(18,29),(21,16),(24,7)]])
    leaves(g,[((13,24),(2,20),3.8),((12,20),(3,9),4),((10,14),(9,3),3.2),((14,20),(16,8),3.4),((19,24),(29,21),3.8),((20,20),(29,11),4),((21,15),(22,3),3.2)],OLIVE,'scalloped')
    for p,b in [((13,17),(14,11)),((21,17),(26,10))]:rline(g,[p,b],STEM);flower(g,*b,CREAM,GOLDEN,'tiny')
    tie(g,16,25,8,-1)


def lily(g):
    # Cut, wilted ivory trumpet, six uneven petals and a few rust-colored stamens.
    rline(g,[(14,29),(16,20),(19,14),(20,8)],STEM,2)
    leaves(g,[((15,24),(5,16),1.8),((16,22),(10,10),2.1),((17,20),(27,17),1.9),((20,15),(29,12),1.8)],DARK_LEAF,'long')
    g.texture([(19,12),(17,12),(15,9),(9,6),(12,3),(17,5),(18,2),(21,3),(22,6),(29,4),(29,8),(24,12),(25,16),(21,18),(19,15)],CREAM,2,5,grain=.04)
    for p in [[(20,12),(17,7),(12,4)],[(20,11),(21,6),(20,3)],[(22,11),(25,7),(28,6)],[(21,13),(23,16)]]:g.line(p,CREAM[3])
    for a,b in [((20,11),(17,8)),((20,11),(22,7)),((20,11),(25,10))]:g.line([a,b],GOLDEN[2]);g.point(b,AMBER[3])
    tie(g,15,26,4,0)

def rose(g):
    # Cut dried thorned twig with a drooping rose and one hip near the branch.
    stems(g,[[(7,28),(14,20),(19,13),(23,6)],[(13,25),(22,18),(27,13)]],TWIG)
    leaves(g,[((13,22),(5,14),2.8),((14,20),(10,10),2.7),((18,17),(26,16),2.1),((22,18),(29,21),2.0)],DARK_LEAF,'serrate')
    for p in [[(12,23),(12,20)],[(17,18),(20,19)],[(19,14),(16,13)]]:g.line(p,TWIG[3])
    g.texture([(17,5),(20,2),(25,2),(29,5),(28,10),(24,13),(19,11),(16,8)],WINE,1,4,grain=.07)
    g.texture([(19,5),(22,3),(26,4),(27,7),(24,10),(20,8)],WINE,2,5,grain=.05);g.line([(18,6),(21,8),(24,7),(25,5)],PINK[3]);g.line([(20,3),(23,3),(25,4)],PINK[4])
    berry(g,27,13,AMBER);g.line([(26,12),(28,12)],DRY[3]);tie(g,10,25,5,1)


def comfrey(g):
    # Rough broad leaves and curved pedicels with pendulous mauve bells.
    stems(g,[[(13,29),(13,20),(9,13),(7,6)],[(18,29),(21,19),(23,9),(24,4)]])
    leaves(g,[((13,24),(3,15),4.4),((11,19),(3,6),3.3),((15,23),(19,11),3.2),((20,24),(28,16),3.9),((21,19),(29,10),3.2)],SILVER_LEAF,'tongue')
    for p,b in [((9,13),(6,5)),((9,13),(13,5)),((23,9),(20,3)),((24,5),(28,5))]:rline(g,[p,(b[0],b[1]-1),b],STEM);bell(g,*b,VIOLET)
    tie(g,16,25,8,0)


def wolfsbane(g):
    # Hooded, tiered monkshood corollas and palmately divided leaves.
    stems(g,[[(14,29),(14,19),(13,7),(13,2)],[(19,29),(21,21),(23,10),(25,4)]])
    for a in [(13,22),(20,22)]:
        for tip in [(a[0]-7,a[1]-3),(a[0]-5,a[1]-7),(a[0],a[1]-10),(a[0]+5,a[1]-7),(a[0]+7,a[1]-3)]:leaf(g,a,tip,1.6,DARK_LEAF,'lance')
    for x,y in [(13,4),(13,10),(14,16),(25,6),(23,12),(22,17)]:
        g.poly([(x-2,y),(x,y-2),(x+2,y-1),(x+3,y+1),(x+1,y+3),(x-2,y+2)],BLUE[2]);g.line([(x-2,y),(x,y-1),(x+1,y)],VIOLET[4]);g.line([(x-1,y+2),(x+1,y+2)],VIOLET[1]);g.point((x,y+1),BLUE[4])
    tie(g,17,26,8,-1)


def hellebore(g):
    # Five aged green-white sepals over a fork of narrow, divided foliage.
    stems(g,[[(13,29),(15,20),(12,11),(8,7)],[(17,29),(21,17),(23,7)]])
    for a in [(13,22),(20,23)]:
        for dx,dy in [(-9,-5),(-6,-9),(-2,-12),(3,-10),(7,-6)]:leaf(g,a,(a[0]+dx,a[1]+dy),1.6,DARK_LEAF,'long')
    for x,y in [(8,7),(23,7)]:
        g.ellipse((x-4,y-4,x+4,y+4),DRY[3]);
        for dx,dy in [(-2,-2),(2,-2),(3,1),(0,3),(-3,1)]:g.line([(x+dx,y+dy),(x,y)],CREAM[4],2)
        g.rect((x-1,y-1,x+1,y+1),DRY[2]);g.point((x-1,y-1),GOLDEN[4]);g.point((x+1,y),CREAM[5])
    tie(g,15,25,5,1,'loop')


def rue(g):
    # Blue-gray rounded lobes, divided in pairs; tiny ochre flowers.
    stems(g,[[(13,29),(10,20),(7,8)],[(17,29),(19,18),(22,5)],[(18,27),(25,19),(27,10)]])
    for a,b in [((11,22),(3,14)),((12,18),(13,8)),((19,23),(28,18)),((20,17),(27,11)),((18,19),(11,9))]:
        rline(g,[a,b],STEM);dx,dy=b[0]-a[0],b[1]-a[1]
        for t in (.23,.61):
            q=pt(a[0]+dx*t,a[1]+dy*t)
            for side in (-1,1):leaf(g,q,safe_pt(q[0]+dx*.25+dy*.20*side,q[1]+dy*.25-dx*.20*side),1,SILVER_LEAF,'oval')
        leaf(g,pt(a[0]+dx*.78,a[1]+dy*.78),b,1.2,SILVER_LEAF,'oval')
    for x,y in [(7,8),(22,5),(27,10)]:flower(g,x,y,GOLDEN,DRY,'tiny')
    tie(g,16,25,8,1)


def cyclamen(g):
    # Cut tuber, silver-marbled heart leaves and swept-back rose petals.
    g.texture([(11,25),(13,22),(19,22),(22,25),(21,29),(15,30),(10,28)],ROOT_RAMP,1,5,grain=.08)
    stems(g,[[(14,24),(10,18),(7,11),(10,8)],[(17,23),(19,16),(23,11),(22,7)]])
    for a,b,w in [((14,24),(3,16),4.5),((17,24),(29,17),4.5)]:
        leaf(g,a,b,w,DARK_LEAF,'heart');dx,dy=b[0]-a[0],b[1]-a[1];d=math.hypot(dx,dy);nx,ny=-dy/d,dx/d
        for side in (-1,1):g.line([pt(a[0]+dx*.33,a[1]+dy*.33),pt(a[0]+dx*.55+nx*w*.50*side,a[1]+dy*.55+ny*w*.50*side),pt(a[0]+dx*.84,a[1]+dy*.84)],SILVER_LEAF[3])
    for x,y in [(10,8),(22,7)]:g.texture([(x-1,y+2),(x-4,y-2),(x-4,y-5),(x-1,y-4),(x+1,y),(x+2,y-5),(x+5,y-6),(x+4,y-1),(x+2,y+2)],PINK,2,5,grain=.04);g.line([(x-2,y),(x,y+2),(x+2,y+1)],WINE[2])
    g.line([(12,28),(9,30)],ROOT_RAMP[2]);g.line([(20,28),(23,30)],ROOT_RAMP[2])


def mistletoe(g):
    # Cut Y-shaped twig bearing white waxy berries and paired blunt leaves.
    stems(g,[[(15,29),(15,19),(8,12),(5,5)],[(15,19),(22,12),(26,5)],[(15,19),(15,10),(16,4)]],TWIG)
    leaves(g,[((8,12),(2,7),2.5),((8,12),(10,4),2.3),((15,10),(11,2),2.1),((15,10),(20,3),2.6),((22,12),(21,4),2.5),((22,12),(29,8),2.5),((15,19),(5,18),2.4),((16,19),(26,19),2.6)],OLIVE,'oval')
    for a,b in [((8,12),(5,10)),((8,12),(11,10)),((15,10),(17,8)),((22,12),(24,9)),((22,12),(22,15))]:rline(g,[a,b],STEM);berry(g,*b,CREAM)
    tie(g,15,25,4,0)


def radish(g):
    # Gathered historical small roots with wilted broad tops, no recipe.
    for x,y,pal in [(9,13,WINE),(21,15,ROOT_RAMP)]:
        g.texture([(x-3,y),(x+2,y-1),(x+5,y+2),(x+4,y+9),(x+1,y+13),(x-2,y+10),(x-5,y+5)],pal,1,5,grain=.05)
        g.line([(x-3,y+2),(x-3,y+5),(x-1,y+9)],pal[4]);g.line([(x+1,y+13),(x,y+15)],PALE_ROOT[3])
        for tip in [(x-7,y-6),(x-2,y-10),(x+5,y-9)]:leaf(g,(x,y),tip,2.4,OLIVE,'serrate')
    g.line([(10,13),(20,15)],CORD[3],2)


def ricinus(g):
    # Castor's palmately divided cut leaves and dry spiny pods, art only.
    stems(g,[[(15,29),(13,19),(10,14)],[(19,29),(22,17),(25,8)]],TWIG)
    for a,scale in [((10,14),1),((22,17),.82)]:
        for dx,dy in [(-8,-3),(-6,-9),(-1,-12),(5,-9),(9,-5),(8,1)]:leaf(g,a,pt(a[0]+dx*scale,a[1]+dy*scale),2.1,DARK_LEAF,'serrate')
    for p,b in [((24,11),(26,4)),((24,11),(28,7)),((24,11),(22,5))]:rline(g,[p,b],TWIG);berry(g,*b,AMBER);g.point((b[0]-1,b[1]-1),AMBER[4]);g.point((b[0]+2,b[1]),AMBER[3])
    tie(g,16,25,6,0)


def rowan(g):
    # Snapped rowan twig with a small cluster of browned red-orange fruit.
    stems(g,[[(10,28),(15,20),(19,12),(20,5)],[(16,25),(23,19),(28,15)]],TWIG)
    for a,b in [((15,20),(3,11)),((18,15),(14,3)),((23,19),(28,9))]:pinnate(g,a,b,OLIVE,'serrate',1.55)
    for a,b in [((20,8),(20,4)),((20,8),(23,4)),((20,8),(25,6)),((20,8),(19,7)),((20,8),(23,9)),((20,8),(27,9))]:rline(g,[a,b],STEM);berry(g,*b,AMBER)
    tie(g,12,25,5,0)


def ash(g):
    # Cut twigs and several dry hanging samaras (winged seeds).
    stems(g,[[(7,28),(13,19),(18,11),(21,4)],[(12,29),(20,23),(28,15)]],TWIG)
    for a,b in [((13,19),(4,10)),((17,13),(12,3)),((20,17),(27,7))]:pinnate(g,a,b,OLIVE,'lance',1.4)
    for a,b in [((20,7),(17,14)),((20,7),(21,14)),((23,13),(25,21)),((23,13),(29,19))]:leaf(g,a,b,1.6,GOLDEN,'long');g.point(b,TWIG[3])
    tie(g,11,25,5,0)


def hazel(g):
    # Small heap of nuts still in split papery husks against a cut twig.
    rline(g,[(5,26),(11,20),(17,10),(24,4)],TWIG,2)
    leaves(g,[((13,17),(4,7),4),((17,11),(17,2),3.2),((17,11),(29,7),3.8)],OLIVE,'heart')
    for x,y in [(11,22),(20,19),(24,25)]:
        g.poly([(x-5,y),(x-4,y-4),(x,y-5),(x+4,y-3),(x+5,y+1),(x+2,y+4),(x-3,y+4)],DRY[2]);g.ellipse((x-3,y-3,x+3,y+3),ROOT_RAMP[3]);g.ellipse((x-2,y-2,x+2,y+1),ROOT_RAMP[4]);g.line([(x-2,y+2),(x+1,y+3),(x+3,y+1)],ROOT_RAMP[1]);g.line([(x-3,y-3),(x-1,y-4)],CREAM[3])
    tie(g,7,24,4,0)


def yew(g):
    # Cut short evergreen needles and battered red arils, not a berry snack.
    stems(g,[[(6,28),(12,21),(18,14),(26,5)],[(14,22),(22,21),(29,16)]],TWIG)
    for a,b in [((8,25),(26,5)),((15,22),(29,16))]:
        dx,dy=b[0]-a[0],b[1]-a[1]
        for i,t in enumerate((.17,.34,.5,.67,.84,.96)):
            q=pt(a[0]+dx*t,a[1]+dy*t)
            for side in (-1,1):
                span=.18+(.025 if i%2 else 0)
                tip=safe_pt(q[0]+dx*.09+dy*span*side,q[1]+dy*.09-dx*span*side)
                g.line([q,tip],DARK_LEAF[3 if side==1 else 2]);g.point(tip,DARK_LEAF[2])
                if side==1:g.point(pt(q[0]+(tip[0]-q[0])*.68,q[1]+(tip[1]-q[1])*.68),DARK_LEAF[4])
    for x,y in [(17,12),(22,10),(25,18)]:berry(g,x,y,WINE);g.point((x+1,y),WINE[0])
    tie(g,8,25,4,0)

# Stable independent atlas: twelve retained entries first; art-only cells
# follow in workbook order. Existing yarrow/sage and fly-agaric/mushrooms stay
# exactly in their original icons. The legendary items and rejected mixes/set
# are not literal botanical ingredients and deliberately have no new cell.
PAINTERS = [
    ('mugwort','Mugwort',True,mugwort),('betony','Betony',True,betony),
    ('st_johns_wort',"St John's wort",True,st_johns_wort),('mandrake','Mandrake root',True,mandrake),
    ('dwarf_elder','Dwarf elder',True,dwarf_elder),('vervain','Vervain',True,vervain),
    ('valerian','Valerian',True,valerian),('hounds_tongue',"Hound's-tongue",True,hounds_tongue),
    ('henbane','Henbane',True,henbane),('centaury','Centaury',True,centaury),
    ('tinder_fungus','Tinder fungus',True,tinder_fungus),('tree_fungus','Tree fungus',True,tree_fungus),
    ('periwinkle','Periwinkle',False,periwinkle),('nettle','Nettle',False,nettle),
    ('plantain','Plantain',False,plantain),('helenium','Helenium',False,helenium),
    ('peony','Peony',False,peony),('celandine','Celandine',False,celandine),
    ('marigold_heliotrope','Marigold / heliotrope',False,marigold_heliotrope),('wild_teasel','Wild teasel',False,wild_teasel),
    ('mistletoe','Mistletoe',False,mistletoe),('calamint_pennyroyal','Calamint / pennyroyal',False,calamint_pennyroyal),
    ('balm_smallage','Balm / smallage',False,balm_smallage),('lily','Lily',False,lily),('rose','Rose',False,rose),
    ('comfrey','Comfrey',False,comfrey),('radish','Radish',False,radish),('ricinus','Ricinus / castor',False,ricinus),
    ('wolfsbane','Wolfsbane',False,wolfsbane),('hellebore','Hellebore',False,hellebore),('rue','Rue',False,rue),
    ('cyclamen','Cyclamen',False,cyclamen),('rowan','Rowan',False,rowan),('ash','Ash',False,ash),('hazel','Hazel',False,hazel),('yew','Yew',False,yew)
]


def connected_components(im):
    pts={(x,y) for y in range(SIZE) for x in range(SIZE) if im.getpixel((x,y))[3]};comps=[]
    while pts:
        first=pts.pop();seen={first};stack=[first]
        while stack:
            x,y=stack.pop()
            for dx in (-1,0,1):
                for dy in (-1,0,1):
                    q=(x+dx,y+dy)
                    if q in pts:pts.remove(q);seen.add(q);stack.append(q)
        comps.append(seen)
    return sorted(comps,key=len,reverse=True)


def build(dest):
    dest.mkdir(parents=True,exist_ok=True)
    atlas=Image.new('RGBA',(COLS*SIZE,math.ceil(len(PAINTERS)/COLS)*SIZE));records=[];hashes=set()
    for i,(ident,label,live,paint) in enumerate(PAINTERS):
        g=Icon(ident);paint(g)
        # Leaf/root planes have selective dark rims. Do not impose an extra
        # all-sprite outline on thin dried stems. Shift only a necessary
        # single native texel away from the border, never resize.
        keep_margin(g)
        # Remove detached one-/two-texel flecks; legitimate plant elements
        # larger than this remain visible for the explicit visual audit.
        comps=connected_components(g.im)
        if not comps:raise AssertionError(ident)
        for component in comps:
            if len(component)<3:
                for p in component:g.im.putpixel(p,(0,0,0,0))
        alpha=g.im.getchannel('A');opaque=sum(p>0 for p in alpha.tobytes());bounds=alpha.getbbox()
        assert set(alpha.tobytes())=={0,255} and opaque>=100 and bounds and min(bounds[:2])>=1 and max(bounds[2:])<=31,(ident,opaque,bounds)
        comps=connected_components(g.im);assert all(len(c)>=3 for c in comps),(ident,[len(c) for c in comps])
        digest=hashlib.sha256(g.im.tobytes()).hexdigest();assert digest not in hashes;hashes.add(digest)
        x,y=(i%COLS*SIZE,i//COLS*SIZE);atlas.paste(g.im,(x,y));records.append({'id':ident,'label':label,'live':live,'rect':[x,y,SIZE,SIZE],'opaque_pixels':opaque,'sha256_rgba':digest,'components':[len(c) for c in comps]})
    atlas.save(dest/'herbs.png',optimize=True)
    (dest/'herbs_manifest.json').write_text(json.dumps({'native_size':SIZE,'columns':COLS,'source':'alchemy/herb_powers_roguelike_V2.xlsx (All researched, Keep in Game?)','items':records},indent=2)+'\n')
    return atlas,records


def preview(atlas,records,path,scale=4):
    # Native 2x/4x inspection against the Equipment slot pigment.
    w=32*scale+24;h=32*scale+36
    im=Image.new('RGB',(w*COLS,h*math.ceil(len(records)/COLS)),'#171b18');d=ImageDraw.Draw(im)
    try: font=ImageFont.truetype('C:/Windows/Fonts/arial.ttf',12)
    except OSError:font=ImageFont.load_default()
    for i,r in enumerate(records):
        x,y=(i%COLS)*w,(i//COLS)*h
        d.rectangle((x+9,y+4,x+9+32*scale+5,y+9+32*scale),fill='#1a1b1b',outline='#786646')
        u,v,t,s=r['rect'];cell=atlas.crop((u,v,u+t,v+s)).resize((t*scale,s*scale),Image.Resampling.NEAREST)
        im.paste(cell,(x+12,y+7),cell.getchannel('A'))
        label=r['id'].replace('_',' ')
        d.text((x+w//2,y+18+32*scale),label,font=font,fill='#d4cbae' if r['live'] else '#99917e',anchor='mm')
    im.save(path,optimize=True)


if __name__=='__main__':
    dest=ROOT/'abbey4'/'art'/'item_icons'
    atlas,records=build(dest)
    if len(sys.argv)>1:preview(atlas,records,Path(sys.argv[1]))
    print(f'{len(records)} independently painted botanical cells, {sum(r["live"] for r in records)} retained, {atlas.size}; binary alpha and distinct hashes OK')
