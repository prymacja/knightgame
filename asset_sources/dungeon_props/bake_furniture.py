#!/usr/bin/env python3
"""Eight damaged wooden furnishings, at the same native texel and fixed camera
as the original dungeon prop atlas. All headings are reprojected geometry.
The co-registered material atlas holds projected normal xy and world height.
"""
import argparse
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import bake as base

CELL = 96
ANCHOR = (48, 72)
ROWS = ("table_side", "chair_broken", "wardrobe_side", "loom",
        "bench_broken", "stool_overturned", "bookstand_damaged", "spindle")
BOUNDS = ((20,20,31),(10,10,39),(35,14,30),(19,13,64),
          (24,9,21),(14,9,16),(13,11,40),(19,10,40))


def table_side():
    m = base.Mesh()
    # Long table resting on its edge, undersides and mortises exposed.
    # Gaps are actual holes, not black rectangles.
    for y0,y1,z0,z1,t in [
        (-20,-15,0,31,11),(-15,-9,0,31,12),(-9,-3,0,12,13),
        (-9,-3,22,31,14),(-3,4,0,31,15),(4,10,0,9,16),
        (4,10,18,31,17),(10,15,0,29,18),(15,20,0,31,19)]:
        m.box((-16,y0,z0),(-12,y1,z1),"wood","woodend",t)
    m.box((-12,-19,2),(-9,19,6),"oldwood",tag=24)
    m.box((-12,-19,25),(-9,19,29),"oldwood",tag=25)
    for y,z,end in [(-16,4,20),(16,4,20),(-16,26,19),(16,26,1)]:
        m.box((-12,y-2,z-2),(end,y+2,z+2),"brace","woodend",tag=30+y+z)
    m.beam((1,16,26),(5,17,23),2.5,2,"wood",tag=92)
    m.beam((-8,-14,5),(12,-14,5),2,2,"oldwood",tag=36)
    return m


def chair_broken():
    m=base.Mesh()
    # Small seat, crooked uprights and one snapped back rail.
    for x0,x1,y0,y1,t in [(-10,-4,-10,10,1),(-4,3,-10,10,2),
                            (3,10,-10,-1,3),(3,7,-1,10,4)]:
        m.box((x0,y0,15),(x1,y1,19),"wood_lid","brace",tag=t)
    for x,y,z in [(-8,-8,39),(8,-8,26),(-8,8,16),(8,8,9)]:
        m.box((x-1.6,y-1.6,0 if z!=9 else 7),(x+1.6,y+1.6,z),
              "brace","woodend",tag=int(z))
    m.box((-10,-10,33),(-3,-7,38),"wood","brace",tag=51)
    m.beam((-3,-8.5,34),(3,-8,31),2.4,2.4,"oldwood",tag=52)
    m.box((-9,-9,24),(7,-7,28),"oldwood","brace",tag=53)
    m.beam((-8,8,13),(-8,-8,7),2.1,2.2,"oldwood",tag=65)
    m.beam((8,-8,7),(8,2,7),2.5,2.2,"oldwood",tag=66)
    return m


def wardrobe_side():
    m=base.Mesh()
    # A full-height cupboard on its back, long x axis now horizontal.
    # Open cavity and split raised door read clearly from every direction.
    m.box((-35,-14,0),(35,14,4),"oldwood","wood_lid",tag=10)
    m.box((-35,-14,4),(-31,14,30),"wood","brace",tag=12)
    m.box((31,-14,4),(35,14,24),"wood","brace",tag=13)
    for y in (-14,10):
        m.box((-31,y,4),(31,y+4,24),"wood","brace",tag=14+y)
    m.box((-29,-10,4),(-26,10,24),"wood","brace",tag=40)
    m.box((0,-10,4),(4,10,24),"wood","brace",tag=41)
    # One intact but weathered door, raised rim and iron hardware.
    m.box((-30,-10,22),(0,10,25),"wood_lid","oldwood",tag=50)
    for x in (-30,-3):
        m.box((x,-10,25),(x+3,10,27),"brace",tag=54+x)
    for y in (-10,7):
        m.box((-27,y,25),(-3,y+3,27),"brace",tag=60+y)
    for x in (-25,-11):
        m.box((x,-11,25),(x+4,-8,27),"rust",tag=88+x)
    m.box((-5,-2,25),(-3,3,28),"iron","brass",tag=91)
    # Remaining door is splintered, only part bridges the cavity.
    m.box((4,-10,22),(30,-4,25),"wood","woodend",tag=51)
    m.box((24,-4,22),(30,10,25),"wood","woodend",tag=52)
    m.beam((26,8,24),(14,7,22),3,3,"oldwood",tag=73)
    return m


def loom():
    m=base.Mesh()
    # Upright warp loom: broad feet, frame, warp and heddle, cloth remnants.
    for x in (-17,17):
        m.box((x-2,-13,0),(x+2,13,4),"oldwood","brace",tag=10+x)
        m.box((x-2,-4,4),(x+2,4,64),"wood","brace",tag=20+x)
        m.beam((x,-11,4),(x,-3,25),3.2,3,"brace",tag=40+x)
        m.beam((x,11,4),(x,3,25),3.2,3,"brace",tag=50+x)
    for z in (18,53,60):
        m.box((-15,-4,z),(15,4,z+4),"wood","brace",tag=60+z)
    m.box((-15,-6,32),(15,-3,35),"brace",tag=65)
    m.box((-15,4,35),(15,7,37),"oldwood",tag=66)
    # Texture uses weathered, muted linen; slits are real open air.
    for i,x in enumerate(range(-12,13,3)):
        for za,zb in [(23,32),(35,52-(4 if i==6 else 0))]:
            m.beam((x,0,za),(x+(1 if i==6 else 0),0,zb),1.3,1.3,"woodend",tag=100+i)
    for i,x in enumerate(range(-12,8,4)):
        m.box((x,-1.5,22),(x+4,1.5,31+(3 if i%2 else 1)),"oldwood","woodend",tag=120+i)
    m.box((-15,-5,15),(15,5,18),"brace",tag=90)
    return m


def bench_broken():
    m=base.Mesh()
    m.box((-24,-9,16),(-3,9,21),"wood_lid","brace",tag=7)
    m.box((1,-9,16),(24,9,21),"wood_lid","brace",tag=8)
    m.beam((-3,-6,18),(4,-4,16),3,3,"woodend",tag=14)
    m.beam((-4,7,18),(1,5,19),3,3,"wood",tag=15)
    for x in (-17,17):
        m.box((x-2,-7,0),(x+2,7,16),"oldwood","brace",tag=20+x)
    m.beam((-16,0,8),(-2,0,8),3,3,"brace",tag=42)
    m.beam((16,0,8),(3,1,7),3,3,"brace",tag=44)
    return m


def stool_overturned():
    m=base.Mesh()
    # Octagonal seat lying on its edge, three surviving splayed legs.
    yz=[(-9,4),(-6,0),(6,0),(9,4),(9,12),(6,16),(-6,16),(-9,12)]
    local=base.Mesh()
    local.prism(yz,-11,-7,"oldwood","wood_lid",tag=13)
    transform=np.array(((0.,0.,1.),(1.,0.,0.),(0.,1.,0.)))
    m.triangles.extend((v@transform.T,transform@n,mat,t) for v,n,mat,t in local.triangles)
    for y,z,end in [(-5,3,13),(5,3,13),(-5,13,13),(5,13,-1)]:
        m.beam((-7,y,z),(end,y+(1.5 if y>0 else -1.5),max(2,z-2)),2,2,"brace",tag=20+y+z)
    m.beam((1,-6,3),(1,6,3),2,2,"oldwood",tag=41)
    return m


def bookstand_damaged():
    m=base.Mesh()
    # Church lectern: grounded cross-foot, narrow riser and two sloping
    # book-rest planks, one missing its upper edge.
    m.box((-12,-2,0),(12,2,4),"oldwood","brace",tag=7)
    m.box((-2,-10,0),(2,10,4),"oldwood","brace",tag=8)
    m.box((-3,-3,4),(3,3,32),"wood","brace",tag=10)
    m.beam((-9,0,3),(0,0,14),2,2,"oldwood",tag=13)
    # Sloped physical rest: lower edge y=10, upper edge y=-9.
    for x0,x1,ya,yb,t in [(-13,-6,-10,10,21),(-6,0,-10,10,22),
                            (0,7,-6,10,23),(7,13,-2,10,24)]:
        za=38-(ya+10)*.45; zb=38-(yb+10)*.45
        m.beam(((x0+x1)/2,ya,za),((x0+x1)/2,yb,zb),
               x1-x0,2.8,"wood_lid",tag=t)
    m.box((-13,9,28),(13,11,32),"brace","woodend",tag=45)
    m.beam((-10,0,34),(0,0,25),2.4,2.4,"oldwood",tag=51)
    return m


def spindle():
    m=base.Mesh()
    # Freestanding hand-cranked medieval spinning wheel, smaller than loom.
    # Wooden runners and chunky short legs; actual gaps under the workbench.
    for x in (-14,14):
        m.box((x-2,-10,0),(x+2,10,3),"oldwood","brace",tag=11+x)
        for y in (-6,6):
            m.beam((x,y,3),(x*.85,y*.75,10),2.7,2.7,"brace",tag=20+x+y)
    m.box((-19,-3,1),(19,3,4),"oldwood",tag=31)
    m.box((-19,-7,10),(19,7,13),"wood_lid","brace",tag=40)
    for y in (-3,3):
        m.box((-8,y-1.6,13),(-4,y+1.6,29),"oldwood","woodend",tag=50+y)
    # Wheel has a solid octagonal-ish rim, built in three dimensions.
    center=np.array((-6.,0.,27.))
    radius=11.4
    vertices=[center+np.array((radius*math.cos(a),0,radius*math.sin(a))) for a in
              [i*math.tau/16 for i in range(16)]]
    for i,v in enumerate(vertices):
        m.beam(v,vertices[(i+1)%16],2.7,2.7,"brace",tag=100+i)
    for i in (0,2,4,6,8,10,12,14):
        # One chipped spoke leaves a partial stub between wheel and hub.
        start=center if i!=10 else center+(vertices[i]-center)*.6
        m.beam(start,vertices[i],1.8,1.8,"wood",tag=130+i)
    m.beam((-6,-6,27),(-6,6,27),3.6,3.6,"woodend",tag=150)
    # Axle crank and worn wooden handle.
    m.beam((-6,5,27),(-2,5,30),1.9,1.9,"iron",tag=151)
    m.beam((-2,5,30),(-2,8,30),2.2,2.2,"woodend",tag=152)
    for x in (10,16):
        m.box((x-1.5,-3,13),(x+1.5,3,24),"oldwood","brace",tag=170+x)
    # Small horizontal spindle and bobbin, faded flax thread.
    m.beam((8,0,24),(18,0,24),1.7,1.7,"iron",tag=180)
    m.beam((11,0,24),(15,0,24),4.8,4.0,"woodend",tag=182)
    for x in (10.3,15.7):
        m.beam((x-.6,0,24),(x+.6,0,24),6.0,5.5,"brace",tag=183+int(x))
    # Drive cord from the wheel groove to the spindle; sparse, real geometry.
    m.beam((2,0,35),(13,0,26),1.1,1.1,"woodend",tag=191)
    m.beam((2,0,19),(13,0,22),1.1,1.1,"oldwood",tag=192)
    return m


MODELS=(table_side, chair_broken, wardrobe_side, loom, bench_broken,
        stool_overturned, bookstand_damaged, spindle)


def bake(root, preview):
    base.CELL=CELL; base.ANCHOR=ANCHOR
    atlas=Image.new("RGBA",(CELL*8,CELL*len(ROWS)))
    normal=Image.new("RGBA",atlas.size)
    for k,model in enumerate(MODELS):
        mesh=model()
        v=np.vstack([tri[0] for tri in mesh.triangles]); hx,hy,hz=BOUNDS[k]
        assert np.all(np.abs(v[:,:2]) <= np.array([hx,hy])+1e-5), (ROWS[k],v.min(axis=0),v.max(axis=0))
        assert v[:,2].min() >= -1e-5 and v[:,2].max()<=hz+1e-5,(ROWS[k],v.min(axis=0),v.max(axis=0))
        unique=set()
        for heading in range(8):
            art,spec=base.rasterize(mesh,heading,8+k)
            assert art.getbbox() is not None
            unique.add(art.tobytes())
            atlas.paste(art,(heading*CELL,k*CELL))
            normal.paste(spec,(heading*CELL,k*CELL))
        assert len(unique)==8, ROWS[k]
    assert np.array_equal(np.asarray(atlas)[:,:,3],np.asarray(normal)[:,:,3])
    assert set(np.unique(np.asarray(atlas)[:,:,3]))=={0,255}
    out=root/"abbey4/art/dungeon_props"
    out.mkdir(parents=True,exist_ok=True)
    atlas.save(out/"furniture.png",optimize=True)
    normal.save(out/"furniture_material.png",optimize=True)
    # Preview at uniform nearest-neighbor magnification; crop no pixels.
    scale=3; stride=50*scale; label=182; title=72
    crops=[]
    for k in range(len(ROWS)):
        boxes=[atlas.crop((h*CELL,k*CELL,(h+1)*CELL,(k+1)*CELL)).getbbox() for h in range(8)]
        crops.append((min(b[1] for b in boxes)-3,max(b[3] for b in boxes)+3))
    heights=[(b-a)*scale+8 for a,b in crops]
    page=Image.new("RGB",(label+stride*8,title+sum(heights)),(29,28,23))
    d=ImageDraw.Draw(page)
    f=ImageFont.truetype("DejaVuSans.ttf",15)
    fb=ImageFont.truetype("DejaVuSans-Bold.ttf",22)
    d.text((14,12),"Dungeon furniture: native 2D pixel atlas",fill=(219,208,175),font=fb)
    for h,name in enumerate(base.HEADINGS):
        d.text((label+h*stride+stride//2-6,45),name,fill=(178,169,141),font=f)
    y=title
    for k,(a,b) in enumerate(crops):
        d.line((10,y,page.width-10,y),fill=(59,54,42))
        d.text((14,y+10),ROWS[k].replace("_"," ").title(),fill=(195,181,146),font=f)
        for h in range(8):
            tile=atlas.crop((h*CELL+23,k*CELL+a,h*CELL+73,k*CELL+b))
            tile=tile.resize((stride,(b-a)*scale),Image.Resampling.NEAREST)
            page.paste(tile,(label+h*stride,y),tile)
        y+=heights[k]
    page.save(preview)


if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("--root",type=Path,default=Path(__file__).resolve().parents[2])
    p.add_argument("--preview",type=Path,default=Path("/tmp/dungeon-furniture-preview.png"))
    args=p.parse_args()
    bake(args.root,args.preview)
