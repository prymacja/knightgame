"""Rebake only the eight Basilisk Fall phases from the ordinary mesh.
The original live sprite/material/palette cells and caster slots stay exact.
Run in Blender: blender -b --python asset_sources/basilisk/rebake_fall.py
Then regenerate exact contact mask and Boss receiver depth.
"""
import importlib.util,sys,re,json,math
from pathlib import Path
import numpy as np
HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('basilisk_mesh',HERE/'bake.py')
model=importlib.util.module_from_spec(spec);spec.loader.exec_module(model)
b=model.b;pack=model.pack;ART=b.ART
stem=ART/'basilisk_turn'
meta=stem.with_suffix('.tres').read_text()
boxes=[tuple(map(int,m)) for m in re.findall(r'Rect2i\((\d+), (\d+), (\d+), (\d+)\)',meta)]
anchors=list(map(int,re.search(r'metadata/anchors = PackedVector2Array\(([^\n]+)\)',meta)[1].split(', ')))
assert len(boxes)==400
pages=[pack.read_png(Path(str(stem)+s+'.png')) for s in ('','_spec','_palette')]
# Put replacement art in independent compact rows; clear only old Fall
# rectangles, never any live or neighboring accepted texels.
for idx in range(336,400):
    x,y,w,h=boxes[idx]
    for page in pages:page[y:y+h,x:x+w]=0
live_h=max(y+h for x,y,w,h in boxes[:336]);width=pages[0].shape[1]
# The last 64 cells may not all occupy bottom rows in the packed art.
# Retain all original live texels with their existing rect coordinates.
base_h=live_h+2
pages=[np.pad(page[:base_h],((0,max(0,base_h-page.shape[0])+1600),(0,0),(0,0))) for page in pages]
shadow=(HERE/'basilisk_tiles.bin').read_bytes()[:42*48*48*4]
record=json.loads((HERE/'basilisk_bounds.json').read_text());bounds=record['bounds'][:42]
row_y=base_h;row_x=0;row_height=0
for i in range(8):
    parts=model.pose('basilisk','Fall',i);tri,mats=b.triangles(parts)
    tile,bound,_,_=b.shadow_tile(tri);shadow+=tile.tobytes();bounds.append(bound)
    for h in range(8):
        c,m,p,_=b.raster(tri,mats,'basilisk',h)
        yy,xx=np.where(c[:,:,3]>0);left,right,top,bottom=int(xx.min()),int(xx.max()+1),int(yy.min()),int(yy.max()+1)
        assert min(left,top)>0 and max(right,bottom)<b.S
        w,hgt=right-left+4,bottom-top+4
        if row_x+w>width:row_x=0;row_y+=row_height;row_height=0
        for page,layer in zip(pages,(c,m,p)):page[row_y+2:row_y+hgt-2,row_x+2:row_x+w-2]=layer[top:bottom,left:right]
        idx=(42+i)*8+h;boxes[idx]=(row_x,row_y,w,hgt);anchors[2*idx:2*idx+2]=[b.AX-left+2,b.AY-top+2]
        row_x+=w;row_height=max(row_height,hgt)
end_y=row_y+row_height
for page,suffix in zip(pages,('','_spec','_palette')):pack.png(Path(str(stem)+suffix+'.png'),page[:end_y])
meta=re.sub(r'metadata/cells = [^\n]+','metadata/cells = Array[Rect2i](['+', '.join('Rect2i(%d, %d, %d, %d)'%box for box in boxes)+'])',meta)
meta=re.sub(r'metadata/anchors = [^\n]+','metadata/anchors = PackedVector2Array('+', '.join(map(str,anchors))+')',meta)
stem.with_suffix('.tres').write_text(meta)
record['bounds']=bounds
(HERE/'basilisk_tiles.bin').write_bytes(shadow)
(HERE/'basilisk_bounds.json').write_text(json.dumps(record,separators=(',',':'))+'\n')
print('Basilisk Fall: 64 native paired cells and eight physical casters; all live rects unchanged')
