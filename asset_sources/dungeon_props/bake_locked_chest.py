#!/usr/bin/env python3
"""Native eight-heading iron-braced chest variants. Same cell/anchor as chest."""
from pathlib import Path
import argparse, tempfile
import numpy as np
from PIL import Image, ImageDraw
import bake

# Cool, neutral iron is deliberately distinct from the wood pigment so the
# runtime can select its high-IOR specular response at unchanged pixel pitch.
bake.PALETTE["locked_steel"]=((35,40,44),(58,65,68),(81,89,91),(111,121,122),(152,159,156))
bake.PALETTE["locked_rivet"]=((38,43,46),(69,76,80),(100,109,113),(139,147,150),(172,178,180))

def locked_chest():
    m=bake.chest()
    metal="locked_steel"
    arch=[(-11.,20.),(-10.,25.),(-7.,29.),(0.,32.),(7.,29.),(10.,25.),(11.,20.)]
    # Three broad wrought straps span the curved lid and descend to floor.
    for y in [-12.5,0.,12.5]:
        w=2.3 if y else 2.8
        for i,((x,z),(X,Z)) in enumerate(zip(arch,arch[1:])):
            m.polygon([(x*1.03,y-w,z+.55),(X*1.03,y-w,Z+.55),
                       (X*1.03,y+w,Z+.55),(x*1.03,y+w,z+.55)],metal,tag=920+i)
        for x in [-10.9,10.9]:
            m.box((x-.65,y-w,0),(x+.65,y+w,20.2),metal,tag=940)
            for z in [3.5,10.5,17.]:
                m.box((x-.8,y-.9,z-.9),(x+.8,y+.9,z+.9),"locked_rivet",tag=944)
    # Continuous lower and upper iron rails; heavy corner protection.
    for x in [-11.,11.]:
        m.box((x-.55,-17,0),(x+.55,17,3.),metal,tag=950)
        m.box((x-.55,-17,17),(x+.55,17,21.),metal,tag=951)
    for y in [-17.,17.]:
        m.box((-10.5,y-.45,0),(10.5,y+.45,3.),metal,tag=952)
        m.box((-10.5,y-.45,17.),(10.5,y+.45,20.5),metal,tag=953)
        m.box((-3,y-.55,3),(3,y+.55,17),metal,tag=954)
    # Large central hasp and separate square locking block, protruding over
    # the wooden seam, with inset dark keyhole and riveted edge.
    m.box((11.1,-3.3,17.6),(12.8,3.3,25.1),metal,tag=970)
    m.box((12.1,-4.5,13.2),(14.2,4.5,21.1),"locked_rivet",tag=971)
    m.box((14.2,-1.3,16.3),(14.5,1.3,19.1),"dark",tag=972)
    m.box((14.2,-.55,14.7),(14.5,.55,16.4),"dark",tag=973)
    return m

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--out",type=Path, default=Path(__file__).resolve().parents[2]/"abbey4/art/dungeon_props")
    parser.add_argument("--preview",type=Path, default=Path(tempfile.gettempdir())/"locked-chests-preview.png")
    args=parser.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    atlas=Image.new("RGBA",(512,64)); normals=Image.new("RGBA",(512,64))
    closed=Image.new("RGBA",(512,64))
    mesh=locked_chest()
    for i in range(8):
        art,spec=bake.rasterize(mesh,i,2)
        assert art.getbbox() and art.getbbox()[1]>0 and art.getbbox()[3]<64
        atlas.paste(art,(64*i,0)); normals.paste(spec,(64*i,0))
        closed.paste(bake.rasterize(bake.chest(),i,2)[0],(64*i,0))
    assert np.array_equal(np.asarray(atlas)[:,:,3],np.asarray(normals)[:,:,3])
    assert len({atlas.crop((64*i,0,64*(i+1),64)).tobytes() for i in range(8)})==8
    atlas.save(args.out/"chest_locked.png",optimize=True)
    normals.save(args.out/"chest_locked_material.png",optimize=True)
    # Show each variant at integer nearest magnification, close-up only.
    scale=5; panel_w=8*34*scale
    preview=Image.new("RGB",(panel_w+100,2*38*scale+35),(35,31,26))
    draw=ImageDraw.Draw(preview)
    draw.text((10,20),"Ordinary",fill=(209,196,165)); draw.text((10,38*scale+20),"Iron-bound",fill=(209,196,165))
    for k,data in enumerate((closed,atlas)):
        for i in range(8):
            tile=data.crop((64*i+15,18,64*i+49,56))
            tile=tile.resize((34*scale,38*scale),Image.Resampling.NEAREST)
            preview.paste(tile,(100+i*34*scale,k*38*scale+10),tile)
    preview.save(args.preview)
if __name__=="__main__":main()
