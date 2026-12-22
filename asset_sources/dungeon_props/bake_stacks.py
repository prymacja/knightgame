#!/usr/bin/env python3
"""Original native-pixel stacked crates and cradle-supported barrel atlases.

Reuse the existing crate/barrel geometry and pigment palettes. A real rigid
rotation turns each cask on its side; unlike a bitmap rotation, its face
normals, height, z-buffer and original wood-grain coordinates remain coherent.
The fixed camera and 2-world-unit native texel match bake.py.

Run from any directory: python asset_sources/dungeon_props/bake_stacks.py
Requires numpy and Pillow. Existing props.png/props_material.png are untouched.
"""
import argparse
import math
import tempfile
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import bake as base

CELL = 96
ANCHOR = (48, 72)
GROUND = base.GROUND
KINDS = ("crate_stack_small", "crate_stack_medium", "crate_stack_large", "barrel_side", "barrel_stack", "crate_stack_four", "barrel_stack_three")
CRATES = (
    ((0,0,0),(1,-2,30)),
    ((0,-13.4,0),(0,13.4,0),(1,0,30)),
    ((0,-26.8,0),(0,0,0),(0,26.8,0),(1,-13.4,30),(-1,13.4,30)),
    ((13,-13,0),(13,13,0),(-13,0,0),(2,-2,30)),
)
CASKS = (
    ((0,0,16),),
    ((0,-25,16),(0,0,16),(0,25,16),
     (0,-12.5,37.5),(0,12.5,37.5),(0,0,59)),
    ((0,-12.5,16),(0,12.5,16),(0,0,37.5)),
)
# Rotation around the local y axis; model +z (the cask's lid) -> local +x.
CASK_ROT = np.array(((0.,0.,1.),(0.,1.,0.),(-1.,0.,0.)))
IDENTITY = np.eye(3)

class Assembly:
    """Triangle list retaining per-part pre-transform texture coordinates."""
    def __init__(self):
        self.triangles=[]
    def add(self,mesh,offset=(0,0,0),rotation=IDENTITY,tag=0,kind=0,preserve_grain=True):
        offset=np.asarray(offset,float)
        for vertices,normal,material,seed in mesh.triangles:
            posed=vertices@rotation.T+offset
            posed_normal=normal@rotation.T
            uv=vertices.copy() if preserve_grain else posed.copy()
            uv_normal=normal.copy() if preserve_grain else posed_normal.copy()
            self.triangles.append((posed,posed_normal,material,seed+tag,uv,uv_normal,kind))
    def box(self,lo,hi,material,top=None,tag=0):
        m=base.Mesh()
        m.box(lo,hi,material,top,tag)
        self.add(m,kind=0,preserve_grain=False)
    def prism_x(self,x0,x1,yz,material,top=None,tag=0):
        # Create a CCW y-z profile, then cyclically extrude its thickness
        # along physical x rather than use disconnected 2D legs.
        m=base.Mesh()
        m.prism(yz,x0,x1,material,top,tag)
        transform=np.array(((0.,0.,1.),(1.,0.,0.),(0.,1.,0.)))
        self.add(m,rotation=transform,kind=0,preserve_grain=False)

def make_crates(index):
    a=Assembly()
    for i,center in enumerate(CRATES[index]):
        rotation=IDENTITY
        if index==3 and i==3:
            theta=math.radians(15)
            c,s=math.cos(theta),math.sin(theta)
            rotation=np.array(((c,-s,0),(s,c,0),(0,0,1)))
        a.add(base.crate(),center,rotation,tag=700*(i+1),kind=0)
    return a

def add_stand(a,cy):
    """Two solid wooden V trestles, each with separated legs and chocks."""
    for x in (-10.5,10.5):
        for side in (-1,1):
            # Two feet. Empty space under the central barrel is deliberate.
            y0=cy+side*7
            y1=cy+side*13
            a.box((x-2.35,min(y0,y1),0),(x+2.35,max(y0,y1),7),
                  "oldwood","brace",tag=220+int(cy)+int(x))
            # The upper surface slopes into a notch. The lower collar of
            # the cask rests on these cheeks, not a floating solid board.
            poly=[(cy-13.25,4),(cy-5,4),(cy-5,5.5),(cy-13.25,12)]
            if side==1:
                poly=[(2*cy-y,z) for y,z in poly[::-1]]
            a.prism_x(x-2.35,x+2.35,poly,"woodend","brace",tag=940+side)
            # Tiny iron nails at the outer cheeks catch light.
            a.box((x-2.6,cy+side*10-.75,7.8),(x+2.6,cy+side*10+.75,9.2),
                  "iron",tag=299)
        # A long braced foot runner helps prevent the trestle sliding.
        # It stays local to the end and is genuinely at ground level.
        a.box((x-2.65,cy-14,0),(x+2.65,cy-7,1.2),"brace",tag=330)
        a.box((x-2.65,cy+7,0),(x+2.65,cy+14,1.2),"brace",tag=331)

def add_wedges(a,cy,cz):
    """Stack chocks between two circular lower casks and an upper cask."""
    for x in (-10.5,10.5):
        bottom=cz-16.7
        top=cz-10.1
        for side in (-1,1):
            poly=[(cy-7,bottom),(cy,bottom),(cy,cz-12.15),(cy-7,top)]
            if side==1: poly=[(2*cy-y,z) for y,z in poly[::-1]]
            a.prism_x(x-2.35,x+2.35,poly,"woodend","brace",tag=188+side)

def make_barrels(index):
    a=Assembly()
    casks=CASKS[index]
    for x,y,z in casks:
        if z==16: add_stand(a,y)
        else: add_wedges(a,y,z)
    for i,(x,y,z) in enumerate(casks):
        a.add(base.barrel(),(x-17.8,y,z),CASK_ROT,tag=1300*(i+1),kind=1)
    return a

def rasterize(mesh,heading):
    theta=heading*math.pi/4
    c,s=math.cos(theta),math.sin(theta)
    rot=np.array(((c,-s,0),(s,c,0),(0,0,1)))
    rgba=np.zeros((CELL,CELL,4),dtype=np.uint8)
    material_data=np.zeros_like(rgba)
    zbuf=np.full((CELL,CELL),-1e9,dtype=float)
    for vertices,normal,material,tag,texcoord,tex_normal,kind in mesh.triangles:
        world=vertices@rot.T
        n=normal@rot.T
        if n[1]+GROUND*n[2]<-1e-5: continue
        wn=base.unit((n[0],n[1]/GROUND,n[2]))
        screen=np.column_stack((ANCHOR[0]+world[:,0]/2,
               ANCHOR[1]+(GROUND*world[:,1]-world[:,2])/2))
        depth=world[:,1]+GROUND*world[:,2]
        p,q,r=screen
        v0=q-p; v1=r-p
        det=v0[0]*v1[1]-v0[1]*v1[0]
        if abs(det)<1e-8: continue
        xmin=max(0,int(np.floor(screen[:,0].min())))
        xmax=min(CELL-1,int(np.floor(screen[:,0].max())))
        ymin=max(0,int(np.floor(screen[:,1].min())))
        ymax=min(CELL-1,int(np.floor(screen[:,1].max())))
        for py in range(ymin,ymax+1):
            for px in range(xmin,xmax+1):
                q=np.array((px+.5,py+.5))-p
                u=(q[0]*v1[1]-q[1]*v1[0])/det
                v=(v0[0]*q[1]-v0[1]*q[0])/det
                if u<-.00001 or v<-.00001 or u+v>1.00001: continue
                bary=np.array((1-u-v,u,v))
                z=float(bary@depth)
                if z<zbuf[py,px]-1e-5: continue
                tex=bary@texcoord
                h=float((bary@vertices)[2])
                rgba[py,px,:3]=base.shade(material,tex,tex_normal,tag,kind)
                rgba[py,px,3]=255
                material_data[py,px]=(round((wn[0]*.5+.5)*255),round((wn[1]*.5+.5)*255),
                                     round(np.clip(h/128,0,1)*255),255)
                zbuf[py,px]=z
    return Image.fromarray(rgba),Image.fromarray(material_data)

def preview(atlas,path):
    scale=3
    label=164
    title=84
    # Crop empty border exactly, with a fixed horizontal pivot in all views.
    boxes=[]
    for k in range(len(KINDS)):
        b=[atlas.crop((h*CELL,k*CELL,(h+1)*CELL,(k+1)*CELL)).getbbox() for h in range(8)]
        boxes.append((min(v[1] for v in b)-3,max(v[3] for v in b)+3))
    stride=52*scale
    heights=[(b-a)*scale+12 for a,b in boxes]
    image=Image.new("RGB",(label+stride*8,title+sum(heights)),(29,28,23))
    d=ImageDraw.Draw(image)
    try: font=ImageFont.truetype("DejaVuSans.ttf",15); bold=ImageFont.truetype("DejaVuSans-Bold.ttf",24)
    except OSError: font=bold=ImageFont.load_default()
    d.text((20,16),"Dungeon props • native crate and cask stacks",fill=(219,208,175),font=bold)
    for h,label_text in enumerate(base.HEADINGS):
        d.text((label+h*stride+stride//2,54),label_text,anchor="ma",fill=(178,169,141),font=font)
    y=title
    texts=("Two crates","Three crates","Five crates","Cask / trestle","Six casks / pyramid","Four crates","Three casks / pyramid")
    for k,text in enumerate(texts):
        top,bottom=boxes[k]
        d.line((10,y,image.width-10,y),fill=(59,54,42))
        d.text((14,y+heights[k]//2-8),text,fill=(195,181,146),font=font)
        for h in range(8):
            box=(h*CELL+ANCHOR[0]-26,k*CELL+top,h*CELL+ANCHOR[0]+26,k*CELL+bottom)
            tile=atlas.crop(box).resize((stride,(bottom-top)*scale),Image.Resampling.NEAREST)
            image.paste(tile,(label+h*stride,y),tile)
        y+=heights[k]
    image.save(path)

def bake(root,preview_path):
    out=root/"abbey4/art/dungeon_props"; out.mkdir(parents=True,exist_ok=True)
    atlas=Image.new("RGBA",(CELL*8,CELL*len(KINDS))); materials=Image.new("RGBA",atlas.size)
    for k in range(len(KINDS)):
        mesh=make_crates(k) if k<3 else make_barrels(k-3) if k<5 else make_crates(3) if k==5 else make_barrels(2)
        for h in range(8):
            art,spec=rasterize(mesh,h)
            bounds=art.getbbox()
            assert bounds and all(0<a<CELL for a in bounds), (k,h,bounds)
            assert np.array_equal(np.asarray(art)[:,:,3],np.asarray(spec)[:,:,3]), (k,h)
            atlas.paste(art,(h*CELL,k*CELL)); materials.paste(spec,(h*CELL,k*CELL))
        tiles=[atlas.crop((h*CELL,k*CELL,(h+1)*CELL,(k+1)*CELL)) for h in range(8)]
        assert len({tile.tobytes() for tile in tiles})==8, (k,"identical headings")
    assert set(np.unique(np.asarray(atlas)[:,:,3]))=={0,255}
    atlas.save(out/"stacks.png",optimize=True)
    materials.save(out/"stacks_material.png",optimize=True)
    preview(atlas,preview_path)
    return atlas,materials

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--root",type=Path,default=Path(__file__).resolve().parents[2])
    parser.add_argument("--preview",type=Path,default=Path(tempfile.gettempdir())/"dungeon-props-stacks-preview.png")
    args=parser.parse_args()
    bake(args.root,args.preview)
if __name__=="__main__": main()
