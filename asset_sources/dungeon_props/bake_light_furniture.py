#!/usr/bin/env python3
"""Seven native light fixture models and co-registered physical ray shapes.
The emitter positions are generated from the same world geometry as the
standing wax, iron rims and tripod; do not enlarge the native pixel grid.
"""
from pathlib import Path
import math,json
import numpy as np
from PIL import Image,ImageDraw
import bake_progression as P
import bake as B

ROOT=Path(__file__).resolve().parents[2]
B.CELL=64
B.ANCHOR=(32,48)
B.PALETTE["iron"]=((27,27,24),(41,43,39),(62,62,54),(82,84,72),(120,118,99))
B.PALETTE["wax"]=((51,47,33),(82,74,45),(121,110,66),(169,149,91),(199,183,124))
B.PALETTE["wax_drip"]=((64,58,39),(98,87,54),(135,119,75),(180,158,104),(218,196,139))
B.PALETTE["wick"]=((22,20,18),(33,29,25),(48,41,33),(65,54,39),(85,70,49))
NAMES=[f"candelabrum_{n}" for n in range(1,6)]+["broken_chandelier","fire_basket"]

def cylinder(mesh,rows,offset,rings,material,tag=0,n=12):
    rows.extend(P.lathe(mesh,offset,rings,material,n=n,tag=tag))

def beam(mesh,rows,a,b,r,material,tag):
    rows.append(P.beam(mesh,a,b,r,material,tag))
def wax(mesh,rows,x,y,z,height,tag):
    cylinder(mesh,rows,(x,y,0),[(z,2.4),(z+height-1.,2.2),(z+height,1.8)],"wax",tag,n=8)
    # Wax has an asymmetrical spent dribble, not a featureless cylinder.
    mesh.beam((x-1.6,y,z+height-1),(x-2.5,y+.5,z+height-4),1.04,1.04,"wax_drip",tag+8)
    beam(mesh,rows,(x,y,z+height),(x+.35,y,z+height+2),.48,"wick",tag+9)
    return [x+.35,y,z+height+2]
def cup(mesh,rows,x,y,z,tag):
    cylinder(mesh,rows,(x,y,0),[(z-3,1.4),(z-1,4.4),(z+.6,3.8)],"brass",tag,n=10)
def cand(n):
    m=B.Mesh(); rows=[]; wicks=[]
    # Tripod with lobed shaft, spread soot-dark feet, two brass neck bands.
    for i in range(3):
        a=i*math.tau/3+.21
        x,y=math.cos(a),math.sin(a)
        beam(m,rows,(x*1.6,y*1.6,13),(x*11.5,y*11.5,2.),1.4,"iron",30+i)
        beam(m,rows,(x*11.5,y*11.5,2.),(x*13.,y*13.,1.4),1.2,"rust",34+i)
    cylinder(m,rows,(0,0,0),[(3,2.4),(12,3.3),(25,1.5),(40,1.8),(46,3.2),(53,1.6),(59,2.)],"iron",8)
    for z in [24,43,58]:cylinder(m,rows,(0,0,0),[(z,2.7),(z+2.,2.7)],"brass",44+z,n=8)
    # A lit central candle plus the requisite number of curved arms on
    # lower tiers. Unequal candle lengths avoid a machine-made silhouette.
    cup(m,rows,0,0,59,80);wicks.append(wax(m,rows,0,0,59,12,100))
    arms=n-1
    for i in range(arms):
        a=i*math.tau/max(1,arms)+.31
        x,y=math.cos(a),math.sin(a)
        z=48+(i%2)*2
        beam(m,rows,(0,0,44),(x*9,y*9,39),1.25,"iron",130+6*i)
        beam(m,rows,(x*9,y*9,39),(x*15,y*15,42),1.1,"iron",132+6*i)
        beam(m,rows,(x*15,y*15,42),(x*17,y*17,z),1.05,"iron",134+6*i)
        cup(m,rows,x*17,y*17,z,170+i)
        wicks.append(wax(m,rows,x*17,y*17,z,8+i%3,200+10*i))
    return m,rows,wicks
def chandelier():
    m=B.Mesh();rows=[];wicks=[]
    # Fallen and bent open hoop, one broken gap and irregular bent stem.
    angles=[i*math.tau/12 for i in range(12)]
    points=[(20*math.cos(a),17*math.sin(a),3.+3.*(1+math.sin(a))) for a in angles]
    for i in range(12):
        if i in (0,1):continue
        a,b=points[i],points[(i+1)%12]
        beam(m,rows,a,b,1.5,"iron" if i%3 else "rust",310+i)
    for i in [3,5,7,9,11]:
        x,y,z=points[i]
        beam(m,rows,(x,y,z),(x*.67,y*.67,1.8),.9,"iron",343+i)
        cup(m,rows,x,y,z+2,360+i)
        wicks.append(wax(m,rows,x,y,z+2,5+(i%3)*2,380+7*i))
    # Crumpled hanging links fallen inward instead of a modern lamp cord.
    for i in range(5):
        a=(i*3.-10,0.,2.+i*.65)
        b=(i*3.-7.3,1.8,2.9+i*.65)
        beam(m,rows,a,b,.85,"rust",450+i)
    return m,rows,wicks
def basket():
    m=B.Mesh();rows=[]
    # Larger elevated open fire cage, four legs and loose split logs.
    for i in range(4):
        a=i*math.pi/2+.38;x,y=math.cos(a),math.sin(a)
        beam(m,rows,(x*13,y*13,1),(x*10,y*10,20),1.5,"iron",500+i)
        beam(m,rows,(x*13,y*13,1),(x*15,y*15,1),1.2,"rust",510+i)
    cylinder(m,rows,(0,0,0),[(18,9),(20,13),(23,13.4)],"iron",530)
    for i in range(12):
        a=i*math.tau/12
        x,y=math.cos(a),math.sin(a)
        beam(m,rows,(x*12,y*12,21),(x*16,y*16,38),1.12,"iron" if i%4 else "rust",550+i)
    # Hoop is hollow, not a closed disk that would cover glowing fuel.
    for i in range(12):
        a=i*math.tau/12;b=(i+1)*math.tau/12
        beam(m,rows,(math.cos(a)*16,math.sin(a)*16,37),(math.cos(b)*16,math.sin(b)*16,37),1.0,"iron",570+i)
    for i,(a,b) in enumerate([((-10,-4,23),(11,5,28)),((-9,9,25),(10,-7,31)),((-7,-10,28),(8,9,31)),((-10,2,31),(10,1,33))]):
        beam(m,rows,a,b,2.7,"coal" if i!=1 else "oldwood",610+i)
    return m,rows,[[0,0,35.]]

def main():
    out=ROOT/"abbey4/art/dungeon_props"
    image=Image.new("RGBA",(512,len(NAMES)*64));material=Image.new("RGBA",image.size)
    rows=[];emitters=[]
    for i,name in enumerate(NAMES):
        m,shape,wicks=cand(i+1) if i<5 else (chandelier() if i==5 else basket())
        assert len(shape)<=54,(name,len(shape))
        rows.append([len(shape),0,0,0]+[v for p in shape for v in p]);emitters.append(wicks)
        for h in range(8):
            a,b=B.rasterize(m,h,95+i)
            assert a.getbbox() and a.getchannel('A').tobytes()==b.getchannel('A').tobytes()
            image.paste(a,(64*h,64*i));material.paste(b,(64*h,64*i))
    image.save(out/"light_furniture.png",optimize=True);material.save(out/"light_furniture_material.png",optimize=True)
    sv=ROOT/"abbey4/prop_shadow_data.gd";s=sv.read_text()
    marker="\n\t# 31:"
    tail="\n]\nstatic var cached:"
    if marker in s:s=s[:s.index(marker)]+s[s.index(tail,s.index(marker)):]
    s=s.replace(tail,''.join('\n\t# %d: %s\n\t%s,'%(31+i,n,json.dumps(r,separators=(',',':'))) for i,(n,r) in enumerate(zip(NAMES,rows)))+tail);sv.write_text(s)
    (Path(__file__).parent/"light_furniture_emitters.json").write_text(json.dumps(emitters,indent=2)+"\n")
    # Compact contact sheet for native art review.
    preview=Image.new("RGB",(512*2,64*2*len(NAMES)),(39,37,29))
    preview.paste(image.resize(preview.size,Image.Resampling.NEAREST),(0,0),image.resize(preview.size,Image.Resampling.NEAREST))
    preview.save("/tmp/light-furniture-preview.png")
    print("Baked",len(NAMES)*8,"aligned native poses")
if __name__=="__main__":main()
