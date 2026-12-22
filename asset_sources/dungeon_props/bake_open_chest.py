#!/usr/bin/env python3
"""Bake eight genuinely rotated open chests at the original 64px anchor and native pitch."""
from pathlib import Path
import math, json, re
import numpy as np
from PIL import Image, ImageDraw
import bake

# Hinge at the rear seam. Keep the existing chest body and the same pigment
# palette/engraving, but split it into walls with a real, recessed empty cavity.
HINGE=(-10.8,20.)
ANGLE=math.radians(70)
ARCH=[(-11.,20.),(-10.,25.),(-7.,29.),(0.,32.),(7.,29.),(10.,25.),(11.,20.)]

def lift_point(v):
    x,y,z=v
    x-=HINGE[0];z-=HINGE[1]
    c,s=math.cos(ANGLE),math.sin(ANGLE)
    return (HINGE[0]+x*c-z*s,y,HINGE[1]+x*s+z*c)

def opened_chest():
    m=bake.Mesh()
    m.box((-10.5,-17,0),(10.5,17,3),"wood_lid","dark",tag=100)
    for x in [-10.5,8.5]:
        m.box((x,-17,3),(x+2,17,20),"wood_lid","woodend",tag=100)
    for y in [-17,15]:
        m.box((-8.5,y,3),(8.5,y+2,20),"wood_lid","woodend",tag=100)
    m.box((-8.5,-15,3.01),(8.5,15,3.24),"dark","oldwood",tag=100)
    for y in [-13,13]:
        for x in [-10.8,10.8]:
            m.box((x-.35,y-1.55,0),(x+.35,y+1.55,20),"iron",tag=199)
    for x in [-11,11]:
        m.box((x-.3,-17,18),(x+.3,17,20.8),"iron",tag=71)
        m.box((x-.3,-17,0),(x+.3,17,2),"oldwood",tag=79)
    m.box((10.5,-4,14),(12,4,19.5),"iron",tag=72)
    m.box((12,-2.8,15.2),(12.6,2.8,19.8),"brass",tag=82)
    m.box((12.6,-.95,16.4),(12.8,.95,19.5),"dark",tag=83)
    for y in [-8.5,8.5]:
        m.box((-11.4,y-2,15),(-10.8,y+2,21),"rust",tag=99)
    lid=bake.Mesh()
    # True hollow curved lid: outer curved wood and inner underside,
    # narrow side rims, and iron straps that hinge with the lid.
    for i,((x,z),(X,Z)) in enumerate(zip(ARCH,ARCH[1:])):
        lid.polygon([(x,-17,z),(X,-17,Z),(X,17,Z),(x,17,z)],"wood_lid",tag=84+i)
        lid.polygon([(x*.92,15.8,z-1.6),(X*.92,15.8,Z-1.6),(X*.92,-15.8,Z-1.6),(x*.92,-15.8,z-1.6)],"oldwood",tag=88+i)
        for y,sgn in [(-17,-1),(17,1)]:
            v=[(x,y,z),(X,y,Z),(X*.92,y,Z-1.6),(x*.92,y,z-1.6)]
            lid.polygon(v if sgn==-1 else v[::-1],"woodend",normal=(0,sgn,0),tag=90+i)
        for y in [-13,13]:
            lid.polygon([(x*1.015,y-1.55,z+.35),(X*1.015,y-1.55,Z+.35),(X*1.015,y+1.55,Z+.35),(x*1.015,y+1.55,z+.35)],"iron",tag=200+i)
    for x in [-11,11]:
        lid.box((x-.3,-17,18.75),(x+.3,17,20.8),"iron",tag=71)
    # Latch upper half moves with the raised lid.
    lid.box((11,-3,20),(12.5,3,23),"iron",tag=72)
    lid.box((12.5,-1.7,20.25),(13.1,1.7,22.4),"brass",tag=82)
    for tri,n,mat,tag in lid.triangles:
        # Preserve normal directions including the inside surface.
        c,s=math.cos(ANGLE),math.sin(ANGLE)
        m.polygon([lift_point(v) for v in tri],mat,normal=(n[0]*c-n[2]*s,n[1],n[0]*s+n[2]*c),tag=tag)
    return m

def shadow_row():
    # Five texels/primitive: header, offset, low and high bounds, unused.
    # header.w=1 rotates in the hinge's X-Z plane, rather than ground X-Y.
    parts=[]
    def box(lo,hi,offset=(0.,0.,0.),angle=0.,vertical=False):
        parts.extend([1.,round(math.cos(angle),9),round(math.sin(angle),9),int(vertical),
                      *offset,0.,*lo,0.,*hi,0.,0.,0.,0.,0.])
    box((-10.5,-17,0),(10.5,17,3))
    for x in [-10.5,8.5]:box((x,-17,3),(x+2,17,20))
    for y in [-17,15]:box((-8.5,y,3),(8.5,y+2,20))
    for (x,z),(X,Z) in zip(ARCH,ARCH[1:]):
        a=np.array(lift_point((x,0,z))); b=np.array(lift_point((X,0,Z)))
        center=tuple(np.round((a+b)*.5,7)); span=float(np.linalg.norm(b-a))*.5
        angle=math.atan2(b[2]-a[2],b[0]-a[0])
        box((-round(span+.15,7),-1.,-17.),(round(span+.15,7),1.,17.),center,angle,True)
    return [len(parts)//20,0,0,0,*parts]

def main():
    root=Path(__file__).resolve().parents[2]
    out=root/"abbey4/art/dungeon_props"
    atlas=Image.new("RGBA",(512,64)); normals=Image.new("RGBA",atlas.size)
    mesh=opened_chest()
    for i in range(8):
        art,spec=bake.rasterize(mesh,i,2)
        assert art.getbbox() and art.getbbox()[1]>0 and art.getbbox()[3]<64
        atlas.paste(art,(64*i,0)); normals.paste(spec,(64*i,0))
    assert np.array_equal(np.asarray(atlas)[:,:,3],np.asarray(normals)[:,:,3])
    assert len({atlas.crop((64*i,0,64*(i+1),64)).tobytes() for i in range(8)})==8
    atlas.save(out/"chest_open.png",optimize=True)
    normals.save(out/"chest_open_material.png",optimize=True)
    preview=Image.new("RGB",(512*3,64*3*2),(33,29,25))
    closed=Image.open(out/"props.png").crop((0,128,512,192))
    for j,image in enumerate([closed,atlas]):
        large=image.resize((512*3,64*3),Image.Resampling.NEAREST);preview.paste(large,(0,j*64*3),large)
    preview.save("/tmp/open-chest-preview.png")
    print("open chest maximum height",max(v[2] for tri,_,_,_ in mesh.triangles for v in tri))
    # Keep the authored shadow primitive row reproducible with the artwork.
    data=root/"abbey4/prop_shadow_data.gd"
    row="\t# 23: opened chest (visual state, not a spawnable kind)\n\t"+json.dumps(shadow_row(),separators=(",",":"))+",\n"
    old=data.read_text()
    old=re.sub(r"\t# 23: opened chest[^\n]*\n\t\[[^\n]+\n","",old)
    data.write_text(old.replace("\n]\nstatic var cached", "\n"+row+"]\nstatic var cached",1))
if __name__=="__main__":main()
