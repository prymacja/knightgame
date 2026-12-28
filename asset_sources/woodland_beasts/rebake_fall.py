"""Replace only original bear and boar Fall cells, preserving other art and slots.
Run Blender: blender -b --python asset_sources/woodland_beasts/rebake_fall.py.
"""
import sys,json
from pathlib import Path
import numpy as np
from PIL import Image
SRC=Path(__file__).resolve().parent
sys.path.insert(0,str(SRC))
import bake as B
for kind in ('bear','boar'):
    S,AX,AY=(96,48,70) if kind=='bear' else (80,40,55)
    B.S,B.AX,B.AY=S,AX,AY
    pages=[np.array(Image.open(B.ART/f'{kind}_turn{s}.png').convert('RGBA')) for s in ('','_spec','_palette')]
    original=SRC/f'{kind}-shadow.bin';data=original.read_bytes();tiles=[data[i*9216:(i+1)*9216] for i in range(len(data)//9216)]
    bounds_path=SRC/f'{kind}-shadow.json';meta=json.loads(bounds_path.read_text())
    audit_path=SRC/f'{kind}-audit.json';audit=json.loads(audit_path.read_text())
    rows={(int(v[1]),int(v[2])):idx for idx,v in enumerate(audit['bounds']) if v[0]=='Fall'}
    for i in range(10):
        parts=B.rig(kind,'Fall',i);tile,bounds=B.voxel(B.geo(parts));tiles[38+i]=tile.tobytes();meta['bounds'][38+i]=bounds
        for h in range(8):
            c,m,p=B.raster(parts,h);j=(38+i)*8+h;x,y=j%16*S,j//16*S
            if i==0:
                for img,page in zip((c,m,p),pages):img[:]=page[:S,h*S:(h+1)*S]
            yy,xx=np.where(c[:,:,3]>0);assert min(xx.min(),yy.min())>0 and max(xx.max(),yy.max())<S-1,(kind,i,h)
            assert np.array_equal(c[:,:,3],m[:,:,3]) and np.array_equal(c[:,:,3],p[:,:,3])
            audit['bounds'][rows[(i,h)]]=['Fall',i,h,int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())]
            for page,img in zip(pages,(c,m,p)):page[y:y+S,x:x+S]=img
    for s,page in zip(('','_spec','_palette'),pages):B.png(B.ART/f'{kind}_turn{s}.png',page)
    original.write_bytes(b''.join(tiles));bounds_path.write_text(json.dumps(meta,indent=2))
    audit_path.write_text(json.dumps(audit,indent=2))
    print(kind,'80 paired directional Fall cells only',meta['bounds'][38],meta['bounds'][47],flush=True)
