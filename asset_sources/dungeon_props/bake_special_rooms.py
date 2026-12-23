#!/usr/bin/env python3
"""Native room furnishings, baked from explicit world-space geometry.
Run from any directory with Python+Pillow+numpy. Each collision shadow
primitive uses the dimensions of its corresponding mesh box; no billboard
or opaque slab behind the grate. 0 degrees = long axis E/W.
"""
from pathlib import Path
import json
from PIL import Image
import bake as B

ROOT=Path(__file__).resolve().parents[2]
B.CELL=96
B.ANCHOR=(48,72)
# Wrought iron has a charcoal-to-gray ramp rather than the older greenish
# brazier/wood fittings. Corrosion survives as localized burnt-orange patches.
B.PALETTE["iron"]=((25,28,29),(41,43,43),(65,66,63),(92,91,85),(131,128,116))
B.PALETTE["rust"]=((44,30,22),(65,41,27),(87,55,33),(113,70,42),(141,88,54))
_original_shade=B.shade
def room_shade(material,pos,normal,tag,kind):
    if material in ("iron","rust"):
        x,y,z=pos
        # Connected blotches in model space; narrow true steel edges and
        # low-contrast corrosion, not green speckling over the whole grate.
        patch=B.rnd(int(x//9),int(y//4),int(z//12),tag//4)
        material="rust" if patch>(.67 if material=="rust" else .86) else "iron"
    return _original_shade(material,pos,normal,tag,kind)
B.shade=room_shade

class RoomMesh(B.Mesh):
    def __init__(self):
        super().__init__(); self.parts=[]
    def box(self,lo,hi,material,top=None,tag=0):
        super().box(lo,hi,material,top,tag)
        self.parts.extend([1,1,0,0,0,0,0,0,*lo,0,*hi,0,0,0,0,0])
    def row(self):
        assert len(self.parts)%20==0
        return [len(self.parts)//20,0,0,0]+self.parts

def bars():
    m=RoomMesh()
    for x in (-42,42):
        m.box((x-3,-3.5,0),(x+3,3.5,82),'rust',tag=30+x)
    # Broad straps at knee and chest, old riveted iron top and bottom rails.
    for i,z in enumerate((3,37,77)):
        m.box((-42,-2.8,z),(42,2.8,z+5),'iron',tag=61+i)
    for i,x in enumerate(range(-35,36,10)):
        m.box((x-2,-1.9,0),(x+2,1.9,80),'rust' if i%3!=1 else 'iron',tag=82+i)
    for i,x in enumerate((-42,42)):
        for z in (36,72):
            m.box((x-2,-3.5,z),(x+2,3.5,z+8),'iron',tag=99+i)
    m.box((11,-3.5,34),(21,3.5,46),'rust','iron',tag=141)
    return m

def pew():
    m=RoomMesh()
    for i,x in enumerate((-30,0,30)):
        m.box((x-3,-10,0),(x+3,10,5),'oldwood',tag=12+i)
        m.box((x-3,-9,5),(x+3,-5,30),'brace',tag=18+i)
        m.box((x-3,5,5),(x+3,9,16),'brace',tag=22+i)
    m.box((-34,-10,14),(34,11,18),'wood_lid','oldwood',tag=33)
    m.box((-34,-12,18),(34,-7,29),'oldwood',tag=41)
    m.box((-34,-12,29),(34,-6,32),'brace',tag=51)
    for i,x in enumerate((-34,28)):
        m.box((x,-11,17),(x+6,10,22),'brace',tag=68+i)
    return m

def altar():
    m=RoomMesh()
    m.box((-37,-18,0),(37,18,4),'stone_edge',tag=4)
    m.box((-31,-15,4),(31,15,37),'stone',tag=14)
    m.box((-35,-17,35),(35,17,40),'stone_edge',tag=22)
    m.box((-37,-18,40),(37,18,44),'stone_edge','stone',tag=28)
    # Recessed front panels, highlights in the shallow carved relief.
    for i,x in enumerate((-27,18)):
        m.box((x,15,9),(x+9,16,30),'engrave',tag=40+i)
        m.box((x+1,16,10),(x+2,17,29),'relief',tag=44+i)
    m.box((-10,15,8),(10,16,32),'engrave',tag=50)
    m.box((-2,16,11),(2,17.4,29),'relief',tag=60)
    m.box((-7,16,21),(7,17.4,25),'relief',tag=61)
    return m

def main():
    names=('cell bars','chapel pew','chapel altar')
    art=Image.new('RGBA',(768,288)); mat=Image.new('RGBA',art.size)
    rows=[]
    for i,make in enumerate((bars,pew,altar)):
        model=make(); rows.append(model.row())
        for h in range(8):
            a,b=B.rasterize(model,h,70+i)
            assert a.getbbox() and a.getchannel('A').tobytes()==b.getchannel('A').tobytes()
            assert min(a.getbbox())>0 and max(a.getbbox())<96
            art.paste(a,(96*h,96*i)); mat.paste(b,(96*h,96*i))
    out=ROOT/'abbey4/art/dungeon_props'
    art.save(out/'special_rooms.png'); mat.save(out/'special_rooms_material.png')
    (Path(__file__).parent/'special_room_shape_rows.json').write_text(json.dumps(rows,indent=2)+'\n')
    sv=ROOT/'abbey4/prop_shadow_data.gd'; s=sv.read_text(encoding='utf-8')
    marker='\n\t# 28: cell bars'
    tail='\n]\nstatic var cached:'
    if marker in s:
        s=s[:s.index(marker)]+s[s.index(tail,s.index(marker)):]
    # Append only this family's rows, leaving legacy IDs intact.
    s=s.replace(tail,''.join('\n\t# %d: %s\n\t%s,'%(28+i,n,json.dumps(r,separators=(',',':'))) for i,(n,r) in enumerate(zip(names,rows)))+tail)
    sv.write_text(s,encoding='utf-8')

if __name__=='__main__': main()
