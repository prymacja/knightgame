#!/usr/bin/env python3
"""Bake native 2D dungeon prop sprites and co-registered normal/height maps.

One sample is one native texel (two world units); no supersampling or rescaling
in the asset pipeline. The static oblique camera projects ground y by .70 and
vertical height by 1. Models use world-unit coordinates; headings rotate geometry
about z, not the finished bitmap. Normals stored in projected ground space:
RGB are nx, ny mapped [-1,1] -> [0,255], and z_world / 128 -> [0,255].
"""
import argparse, math, tempfile
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

CELL=64
ANCHOR=(32,48)
GROUND=.70
KINDS=("crate","barrel","chest","furniture","urn","sarcophagus","upright_sarcophagus","brazier")
HEADINGS=("E","SE","S","SW","W","NW","N","NE")
PALETTE={
    "wood": ((39,33,25),(59,48,33),(80,65,43),(106,86,54),(133,106,65)),
    "wood_lid": ((43,35,25),(63,48,31),(88,67,41),(117,88,52),(143,110,67)),
    "brace": ((44,36,25),(65,50,33),(95,75,47),(127,99,61),(153,122,75)),
    "oldwood": ((39,37,29),(58,53,40),(75,65,46),(91,78,54),(110,94,64)),
    "woodend": ((52,43,31),(69,54,35),(88,68,45),(104,81,54),(120,97,62)),
    "iron": ((28,32,28),(40,47,37),(60,66,51),(88,92,68),(120,118,86)),
    "rust": ((43,35,27),(62,47,33),(81,59,39),(105,77,47),(123,93,56)),
    "brass": ((54,44,29),(80,63,36),(108,87,46),(143,115,61),(164,136,82)),
    "ceramic": ((53,40,28),(75,53,37),(95,65,44),(121,84,54),(140,101,64)),
    "potrim": ((45,35,27),(66,48,35),(85,58,40),(108,74,47),(124,91,58)),
    "potband": ((49,42,33),(68,57,44),(87,75,56),(105,89,62),(122,104,72)),
    "dark": ((22,24,20),(28,29,25),(35,34,27),(43,38,28),(55,44,30)),
    "stone": ((38,43,37),(57,63,51),(78,83,66),(108,109,84),(137,134,103)),
    "stone_edge": ((43,48,39),(67,73,55),(94,98,72),(121,121,90),(147,143,108)),
    "engrave": ((24,29,25),(36,43,34),(50,56,42),(61,67,49),(77,81,58)),
    "relief": ((59,64,47),(85,88,64),(116,117,85),(142,138,99),(159,151,108)),
    "moss": ((36,43,28),(52,59,33),(69,73,44),(87,89,52),(105,105,60)),
    "coal": ((20,22,18),(33,33,26),(47,46,35),(63,57,43),(83,75,55)),
}

def unit(v):
    v=np.asarray(v,dtype=float); d=float(np.linalg.norm(v))
    return v/d if d>1e-8 else np.array((0.,0.,1.))

def rnd(x,y,z,seed=0):
    # Stable integer hash in model texture space.
    h=(int(x)*73856093 ^ int(y)*19349663 ^ int(z)*83492791 ^ int(seed)*2654435761)&0xffffffff
    h^=h>>16; h=(h*0x7feb352d)&0xffffffff; h^=h>>15; h=(h*0x846ca68b)&0xffffffff; h^=h>>16
    return (h&65535)/65535.

class Mesh:
    def __init__(self): self.triangles=[]
    def polygon(self,vertices,material,normal=None,tag=0):
        v=np.asarray(vertices,float)
        if normal is None: normal=unit(np.cross(v[1]-v[0],v[2]-v[0]))
        for i in range(1,len(v)-1): self.triangles.append((np.array([v[0],v[i],v[i+1]]),np.asarray(normal,float),material,tag))
    def box(self,lo,hi,material,top=None,tag=0):
        x,y,z=lo; X,Y,Z=hi
        v=[(x,y,z),(X,y,z),(X,Y,z),(x,Y,z),(x,y,Z),(X,y,Z),(X,Y,Z),(x,Y,Z)]
        for idx,face in enumerate(((0,3,2,1),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7))):
            self.polygon([v[i] for i in face],top if idx==5 and top else material,tag=tag)
    def prism(self,poly,z0,z1,material,top=None,tag=0):
        # CCW looking down.
        for i,(x,y) in enumerate(poly):
            X,Y=poly[(i+1)%len(poly)]
            self.polygon([(x,y,z0),(X,Y,z0),(X,Y,z1),(x,y,z1)],material,tag=tag+i)
        self.polygon([(x,y,z1) for x,y in poly],top or material,normal=(0,0,1),tag=tag)
        self.polygon([(x,y,z0) for x,y in poly[::-1]],material,normal=(0,0,-1),tag=tag)
    def lathe(self,rings,n=16,material="wood",materials=None,angle=0.0,cap_bottom=True,cap_top=False,tag=0):
        # Rings are (height,radius); profiles can be concave (open urn interior).
        angles=[angle+2*math.pi*i/n for i in range(n)]
        vertices=[[(r*math.cos(a),r*math.sin(a),z) for a in angles] for z,r in rings]
        for j in range(len(rings)-1):
            mat=materials[j] if materials else material
            for i in range(n):
                ni=(i+1)%n
                self.polygon([vertices[j][i],vertices[j][ni],vertices[j+1][ni],vertices[j+1][i]],mat,tag=tag+i+100*j)
        if cap_bottom: self.polygon(vertices[0][::-1],material,normal=(0,0,-1),tag=tag)
        if cap_top: self.polygon(vertices[-1],material,normal=(0,0,1),tag=tag)
    def beam(self,a,b,width,depth,material,tag=0):
        # Rectangular wood splinter / support along arbitrary vector, width
        # and depth aligned to a stable side basis.
        a=np.array(a,float); b=np.array(b,float); d=unit(b-a)
        n=unit(np.cross(d,(0,0,1)))
        if np.linalg.norm(np.cross(d,(0,0,1)))<1e-6: n=np.array((1.,0.,0.))
        m=unit(np.cross(d,n)); n*=width/2; m*=depth/2
        v=[a-n-m,a+n-m,a+n+m,a-n+m,b-n-m,b+n-m,b+n+m,b-n+m]
        for i in range(4):
            j=(i+1)%4
            self.polygon([v[i],v[j],v[j+4],v[i+4]],material,tag=tag+i)
        self.polygon(v[:4][::-1],"woodend" if "wood" in material else material,tag=tag)
        self.polygon(v[4:],"woodend" if "wood" in material else material,tag=tag)
    def plate_x(self,x,yz,material,tag=0):
        # Front-facing applied graphic at physical face plane.
        self.polygon([(x,y,z) for y,z in yz],material,normal=(1,0,0),tag=tag)

def crate():
    m=Mesh(); m.box((-12,-12,1),(12,12,30),"wood","wood_lid",tag=11)
    # Parallel lid slats and heavy edge frame; two vertical supports along
    # each side occlude worn wood grain.
    for z in [2,25]:
        m.box((-13,-13,z),(13,-10,z+4),"brace",tag=25+z)
        m.box((-13,10,z),(13,13,z+4),"brace",tag=35+z)
        m.box((-13,-10,z),(-10,10,z+4),"brace",tag=45+z)
        m.box((10,-10,z),(13,10,z+4),"brace",tag=55+z)
    for x in [-12.7,12.7]:
        for y in [-10.5,10.5]:
            m.box((x-.3,y-1.6,3),(x+.3,y+1.6,27),"brace",tag=63)
    # Side diagonal brace on front, rear and one side. Pale nail heads
    # hammered in at ends, rather than high-contrast arbitrary outlines.
    for x,flip in [(12.5,1),(-12.5,-1)]:
        m.beam((x,-8,6),(x,8,24),1.2,4.0,"brace",tag=77)
        for y in [-8,8]:
            z=6 if y<0 else 24
            m.box((x-.7,y-.75,z-.7),(x+.7,y+.75,z+.7),"iron",tag=91)
    return m

def barrel():
    m=Mesh()
    rings=[(0,8.5),(2,9.5),(7,10.7),(15,12),(21,11.9),(29,10.5),(33,9.4),(34,9.2)]
    m.lathe(rings,n=14,material="wood_lid",angle=.1,cap_top=True,tag=220)
    for z,r in [(4,10.5),(12,12),(25,11.6),(31,10.4)]:
        m.lathe([(z-1.3,r),(z+1.3,r)],n=14,material="iron" if z in (4,31) else "rust",angle=.1,cap_bottom=False,tag=33+z)
    # lid inset, a few dark grooves and pegged square bung
    m.lathe([(34.1,8.6),(34.6,8.6)],n=14,material="woodend",angle=.1,cap_bottom=False,cap_top=True,tag=61)
    m.box((-1.4,-1.2,34.65),(1.4,1.2,35.6),"rust",tag=54)
    return m

def chest():
    m=Mesh()
    m.box((-10.5,-17,0),(10.5,17,20),"wood_lid","oldwood",tag=100)
    # barrel vault lid extending along Y, curved in X–Z
    arch=[(-11,20),(-10,25),(-7,29),(0,32),(7,29),(10,25),(11,20)]
    for i in range(len(arch)-1):
        (x,z),(X,Z)=arch[i],arch[i+1]
        m.polygon([(x,-17,z),(X,-17,Z),(X,17,Z),(x,17,z)],"wood_lid",tag=84+i)
    for y,sgn in [(-17,-1),(17,1)]:
        verts=[(x,y,z) for x,z in arch]+[(11,y,20),(-11,y,20)]
        m.polygon(verts[::-1] if sgn==-1 else verts,"woodend",normal=(0,sgn,0),tag=90)
    # Dark iron bands wrapping the lid and side walls.
    for y in [-13,13]:
        for i in range(len(arch)-1):
            (x,z),(X,Z)=arch[i],arch[i+1]
            m.polygon([(x*1.015,y-1.55,z+.35),(X*1.015,y-1.55,Z+.35),(X*1.015,y+1.55,Z+.35),(x*1.015,y+1.55,z+.35)],"iron",tag=200+i)
        for x in [-10.8,10.8]:
            m.box((x-.35,y-1.55,0),(x+.35,y+1.55,20),"iron",tag=199)
    for x in [-11,11]:
        m.box((x-.3,-17,18),(x+.3,17,21),"iron",tag=71)
        m.box((x-.3,-17,0),(x+.3,17,2),"oldwood",tag=79)
    # Front lockplate + brass latch with distinct keyhole; rear hinges.
    m.box((11,-4.0,14),(12,4.0,23),"iron",tag=72)
    m.box((12,-2.8,15.2),(12.6,2.8,21.8),"brass",tag=82)
    m.box((12.6,-.95,16.4),(12.8,.95,19.5),"dark",tag=83)
    for y in [-8.5,8.5]:
        m.box((-11.4,y-2,15),(-10.8,y+2,23),"rust",tag=99)
    return m

def furniture():
    m=Mesh()
    # Broken writing-table. Three surviving legs, a sloping snapped fourth
    # leg and broken boards with uneven ends. Deliberate negative space.
    for x,y,z in [(-14,-11,25),(-14,11,25),(14,-11,22)]:
        m.beam((x,y,0),(x*.95,y*.93,z),4,4,"oldwood",tag=30)
    m.beam((12,12,1),(6,9,16),4,4,"oldwood",tag=33)
    m.beam((-14,-10,19),(14,-10,18),4,4,"oldwood",tag=34)
    m.beam((-14,-10,19),(-14,10,19),4,4,"oldwood",tag=35)
    m.beam((-14,11,17),(5,11,14),4,3,"oldwood",tag=36)
    # Split, discontinuous tabletop, chipped tongue ends. Top boards are
    # horizontal; their jagged split is sculptural, not transparent noise.
    for y0,y1,xend,chip in [(-15,-8,17,3),(-7.3,-1,12,-2),(-.3,6,7,-4),(6.7,13,-1,3)]:
        poly=[(-17,y0),(xend,y0),(xend-2,y0+(y1-y0)*.35),(xend+chip,y1),( -17,y1)]
        m.prism(poly,24,27,"wood","oldwood",tag=44+int(y0))
    # fallen slat, jagged ends reach no further than the hit footprint.
    m.beam((5,10,2),(16,2,5),4,2.4,"woodend",tag=42)
    return m

def urn():
    m=Mesh()
    # Narrow foot, shoulder, neck with a true open mouth and interior.
    rings=[(0,5),(1.3,6),(5,7.3),(11,10),(19,11),(25,9.8),(29,6.6),
           (32,4.2),(33.5,4.5),(35,6.5),(37.4,6.5),(37.6,4.6),
           (35.2,4.0),(31,3.5),(27,3),(25,0.6)]
    mats=["potrim","ceramic","ceramic","ceramic","ceramic","ceramic","potband","potrim","potrim","potrim","potrim","dark","dark","dark","dark"]
    m.lathe(rings,n=16,materials=mats,angle=.08,cap_top=True,tag=334)
    for z,r in [(8,8.8),(23,10.7)]:
        m.lathe([(z-.6,r),(z+.7,r)],n=16,material="potband",angle=.08,cap_bottom=False,tag=77+z)
    # An asymmetrical pair of small clay lugs on shoulder.
    for y in [-9.4,9.4]:
        m.box((-1.8,y-1,24),(1.8,y+1,26),"ceramic",tag=88)
    return m

def coffin_poly(hx,hy):
    return [(-hx,-hy*.62),(-hx*.72,-hy*.93),(hx*.48,-hy),(hx,-hy*.60),
            (hx,hy*.60),(hx*.48,hy),(-hx*.72,hy*.93),(-hx,hy*.62)]
def sarcophagus():
    m=Mesh()
    m.prism(coffin_poly(28,15),0,3,"stone_edge",tag=300)
    m.prism(coffin_poly(26.5,13.3),3,25,"stone","stone_edge",tag=201)
    m.prism(coffin_poly(28,15),25,28,"stone_edge",tag=205)
    # Stepped, chamfered lid.
    lower=coffin_poly(27.5,14.4); upper=coffin_poly(24.8,11.8)
    for i in range(len(lower)):
        j=(i+1)%len(lower); a,b=lower[i],lower[j]; c,d=upper[j],upper[i]
        m.polygon([(*a,28),(*b,28),(*c,35),(*d,35)],"stone_edge",tag=90+i)
    m.polygon([(*p,35) for p in upper],"stone",normal=(0,0,1),tag=111)
    # Carved recess and relief cross. Use raised 1-world-unit outlines,
    # large values survive the two-world-unit pixel grid.
    m.box((-20,-4.0,35.05),(16,4.0,35.2),"engrave",tag=12)
    m.box((5.5,-10.0,35.08),(13,10.0,35.25),"engrave",tag=13)
    m.box((-18.5,-2.0,35.28),(15,2.0,35.8),"relief",tag=14)
    m.box((7.5,-8,35.3),(11.5,8,35.8),"relief",tag=15)
    for x in [-18,18]:
        for y in [-10.3,10.3]:
            m.box((x-.8,y-.8,35.01),(x+.8,y+.8,35.3),"engrave",tag=55)
    return m

def upright():
    m=Mesh()
    m.box((-9.8,-12,0),(9.8,12,4),"stone_edge",tag=701)
    # Tall coffin body against wall, sculpted y-z panel with familiar
    # tapered head/foot proportions. Front points toward local +x.
    contour=[(-8,3),(8,3),(11.8,49),(10,63),(6.4,70),(-6.4,70),(-10,63),(-11.8,49)]
    # contour y-z ordering CCW in front plane; front wall is x=+8.
    back=-9.; front=8.
    m.plate_x(front,contour,"stone",tag=700)
    m.polygon([(back,y,z) for y,z in contour[::-1]],"stone",normal=(-1,0,0),tag=702)
    for i,(y,z) in enumerate(contour):
        Y,Z=contour[(i+1)%len(contour)]
        m.polygon([(back,y,z),(back,Y,Z),(front,Y,Z),(front,y,z)],"stone_edge",tag=703+i)
    inner=[(y*.83,4+(z-3)*.95) for y,z in contour]
    for i,(y,z) in enumerate(contour):
        Y,Z=contour[(i+1)%len(contour)]; a,b=inner[(i+1)%len(inner)],inner[i]
        m.polygon([(front,y,z),(front,Y,Z),(9.4,*a),(9.4,*b)],"stone_edge",tag=800+i)
    m.plate_x(9.4,inner,"stone",tag=810)
    m.box((9.4,-3.1,14),(9.6,3.1,56),"engrave",tag=111)
    m.box((9.5,-8.8,39),(9.7,8.8,45),"engrave",tag=112)
    m.box((9.7,-1.5,16),(9.9,1.5,54),"relief",tag=113)
    m.box((9.8,-7,40.5),(10,7,43.5),"relief",tag=114)
    # Small worn circular boss below the cross, and side staple.
    m.box((8.5,-3.2,7),(9.8,3.2,10),"engrave",tag=115)
    return m

def brazier():
    m=Mesh()
    # Three splayed wrought feet under a shallow, broad charcoal bowl.
    for a in [0,2*math.pi/3,4*math.pi/3]:
        cosine,sine=math.cos(a),math.sin(a)
        m.beam((12.5*cosine,12.5*sine,0),(6*cosine,6*sine,23),3,3,"iron",tag=26+int(a*5))
        m.beam((9*cosine,9*sine,7),(6*cosine,6*sine,14),2.7,2,"rust",tag=28)
    rings=[(21,5),(24,7),(27,10.5),(31,12),(32,13),(34,13),
           (34.3,11.3),(31.6,10.1),(26,4.3),(25,0.3)]
    m.lathe(rings,n=14,materials=["iron","iron","rust","iron","iron","iron","coal","dark","dark"],cap_bottom=True,cap_top=True,tag=69)
    # Inner coal clusters, below bowl lip; charcoal uses angular facets.
    for x,y,z,r in [(-5,-4,30,3.7),(2,-5,30,4),(5,2,31,3.5),(-1,4,31,4),(-4,2,29.3,3.1)]:
        poly=[(x+r*math.cos(i*math.tau/6),y+r*math.sin(i*math.tau/6)) for i in range(6)]
        m.prism(poly,26.5,z,"coal",tag=89+int(x*7+y))
    return m

MODELS=(crate,barrel,chest,furniture,urn,sarcophagus,upright,brazier)

def shade(material,pos,normal,tag,kind):
    x,y,z=pos
    nx,ny,nz=normal
    # A very mild engraved form hint; stronger directional shading is
    # intentionally left to the game's real moving light.
    # broad, restrained value planes; independent per-pixel physical
    # normals remain untouched for the runtime lantern.
    local_light= .82*nz + .34*nx - .22*ny
    i=math.floor(x/2); j=math.floor(y/2); k=math.floor(z/2)
    grain=rnd(i,j,k,tag+13*kind)
    fleck=rnd(math.floor(x/5),math.floor(y/5),math.floor(z/5),tag+57)
    tone=1.85+local_light+.34*(fleck-.5)+.22*(grain-.5)
    if material.startswith("wood") or material in ("oldwood","brace"):
        u=y if abs(nx)>=abs(ny) else x
        v=z
        if nz>.55: u=y; v=x
        if kind==1 and nz<.55:
            u=(math.atan2(y,x)+math.pi)*11
        if material not in ("brace","woodend"):
            # Distinct longer board seams. Avoid seam noise on side
            # cleats, iron bands and the broken furniture's supporting legs.
            if kind!=1 and ((u+1.5)%7.6)<1.55: tone-=1.30
            if kind==1 and ((u+1.1)%5.2)<1.1: tone-=.95
        vein=rnd(math.floor(u/1.8),math.floor(v/10),0,kind*19+tag)
        if vein<.14: tone-=.53
        elif vein>.90: tone+=.52
        if grain<.035: tone-=.78
        if material=="brace": tone+=.24
        if material=="woodend": tone+=.3
    elif material in ("stone","stone_edge","engrave","relief"):
        if material=="stone":
            tone+=.35*(rnd(i//3,j//3,k//3,122)-.5)
            if grain<.055: tone-=.75
            if grain>.94: tone+=.73
        if material=="stone_edge": tone+=.44
        if material=="engrave": tone-=.6
        if material=="relief": tone+=.15
    elif material in ("ceramic","potrim","potband"):
        if kind==4:
            if z<6 or abs(z-29)<1.2: tone-=.43
            if .01<grain<.045: tone-=.7
            if grain>.96: tone+=.42
        tone+=.24*(rnd(i//2,j//2,k//3,188)-.5)
    elif material in ("iron","rust","brass","coal"):
        if grain>.88: tone+=.46
        if grain<.08: tone-=.71
        if nz>.7: tone+=.18
        if material=="brass": tone+=.5
    # Quantize using clustered native dither only in a narrow value band,
    # reducing checkerboard clatter on the plain planar faces.
    dither=((i&1)*2+(j+k&1))/4
    idx=int(np.clip(math.floor(tone+.24+.48*dither),0,4))
    return PALETTE[material][idx]

def rasterize(mesh,heading,kind):
    theta=heading*math.pi/4
    c,s=math.cos(theta),math.sin(theta)
    rot=np.array(((c,-s,0),(s,c,0),(0,0,1)))
    rgba=np.zeros((CELL,CELL,4),dtype=np.uint8)
    material_data=np.zeros_like(rgba)
    zbuf=np.full((CELL,CELL),-1e9,dtype=float)
    for vertices,normal,material,tag in mesh.triangles:
        world=vertices@rot.T
        wn=normal@rot.T
        # Physical world y is foreshortened for fixed camera; orient
        # normal accordingly (inverse transpose) for actual ground space.
        wn=unit((wn[0],wn[1]/GROUND,wn[2]))
        screen=np.column_stack((ANCHOR[0]+world[:,0]/2,
            ANCHOR[1]+(GROUND*world[:,1]-world[:,2])/2))
        depth=world[:,1]+GROUND*world[:,2]
        # Only front-facing triangles; invisible backs don't leak.
        if (normal@rot.T)[1]+GROUND*(normal@rot.T)[2]<-1e-5: continue
        a,b,d=screen
        v0=b-a; v1=d-a
        det=v0[0]*v1[1]-v0[1]*v1[0]
        if abs(det)<1e-8: continue
        xmin=max(0,int(math.floor(np.min(screen[:,0])))); xmax=min(CELL-1,int(math.floor(np.max(screen[:,0]))))
        ymin=max(0,int(math.floor(np.min(screen[:,1])))); ymax=min(CELL-1,int(math.floor(np.max(screen[:,1]))))
        for py in range(ymin,ymax+1):
            for px in range(xmin,xmax+1):
                q=np.array((px+.5,py+.5))-a
                u=(q[0]*v1[1]-q[1]*v1[0])/det
                v=(v0[0]*q[1]-v0[1]*q[0])/det
                if u<-.00001 or v<-.00001 or u+v>1.00001: continue
                bary=np.array((1-u-v,u,v))
                z=float(bary@depth)
                if z<zbuf[py,px]-1e-5: continue
                local=bary@vertices
                h=float(local[2])
                rgba[py,px,:3]=shade(material,local,normal,tag,kind)
                rgba[py,px,3]=255
                material_data[py,px]=(round((wn[0]*.5+.5)*255),round((wn[1]*.5+.5)*255),round(np.clip(h/128,0,1)*255),255)
                zbuf[py,px]=z
    return Image.fromarray(rgba),Image.fromarray(material_data)

def bake(root,preview_path):
    out=root/"abbey4/art/dungeon_props"; out.mkdir(parents=True,exist_ok=True)
    atlas=Image.new("RGBA",(512,512)); normals=Image.new("RGBA",(512,512))
    for k,model in enumerate(MODELS):
        mesh=model()
        for heading in range(8):
            art,spec=rasterize(mesh,heading,k)
            atlas.paste(art,(heading*CELL,k*CELL))
            normals.paste(spec,(heading*CELL,k*CELL))
    # Verify material coverage and the distinct, nonempty heading cells.
    alpha=np.asarray(atlas)[:,:,3]
    assert np.array_equal(alpha,np.asarray(normals)[:,:,3])
    assert set(np.unique(alpha))=={0,255}
    for k in range(8):
        tiles=[atlas.crop((h*64,k*64,(h+1)*64,(k+1)*64)) for h in range(8)]
        assert all(tile.getbbox() for tile in tiles)
        assert len({tile.tobytes() for tile in tiles})==8
    atlas.save(out/"props.png",optimize=True)
    normals.save(out/"props_material.png",optimize=True)
    # Presentation crop trims empty overhead and edges while retaining
    # a shared native anchor; every displayed texel is four pixels wide.
    scale=4; label=164; title=84; gutter=12
    crops=[]
    for k in range(8):
        boxes=[atlas.crop((h*64,k*64,(h+1)*64,(k+1)*64)).getbbox() for h in range(8)]
        crops.append((min(b[1] for b in boxes)-3,max(b[3] for b in boxes)+3))
    stride=40*scale
    heights=[(b-a)*scale+gutter for a,b in crops]
    preview=Image.new("RGB",(label+stride*8,title+sum(heights)),(29,28,23))
    d=ImageDraw.Draw(preview)
    def preview_font(size,bold=False):
        for name in (("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"),
                     ("arialbd.ttf" if bold else "arial.ttf")):
            try: return ImageFont.truetype(name,size)
            except OSError: pass
        try: return ImageFont.load_default(size=size)
        except TypeError: return ImageFont.load_default()
    font=preview_font(18)
    bold=preview_font(25,True)
    d.text((20,18),"Dungeon props • native pixel atlas",fill=(219,208,175),font=bold)
    for i,h in enumerate(HEADINGS): d.text((label+i*stride+70,53),h,fill=(178,169,141),font=font)
    y=title
    for k,kind in enumerate(KINDS):
        a,b=crops[k]
        d.line((10,y,preview.width-10,y),fill=(59,54,42))
        label_words=kind.replace("_"," ").title().split()
        d.multiline_text((16,y+max(8,(heights[k]-40)//2)),"\n".join(label_words),fill=(195,181,146),font=font)
        for h in range(8):
            box=(h*64+12,k*64+a,h*64+52,k*64+b)
            tile=atlas.crop(box).resize((stride,(b-a)*scale),Image.Resampling.NEAREST)
            preview.paste(tile,(label+h*stride,y),tile)
        y+=heights[k]
    preview.save(preview_path)
    return atlas,normals

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--root",type=Path,default=Path(__file__).resolve().parents[2])
    parser.add_argument("--preview",type=Path,default=Path(tempfile.gettempdir())/"dungeon-props-preview.png")
    args=parser.parse_args()
    bake(args.root,args.preview)
if __name__=="__main__": main()
