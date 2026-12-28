"""Rebuild only the native Fall cells on the original mythical hare sheets.
Existing non-Fall cells, physical voxel IDs, atlas geometry, previews and
stable save IDs are preserved. Run this with Blender background Python.
"""
from pathlib import Path
import sys, importlib.util, json, numpy as np
SRC=Path(__file__).resolve().parent
sys.path.insert(0,str(SRC))

def load(name,path):
    s=importlib.util.spec_from_file_location(name,SRC/path);m=importlib.util.module_from_spec(s);s.loader.exec_module(m);return m

def bake(kind):
    model=load('source_'+kind,'bake_killer_hare.py' if kind=='killer_hare' else 'bake_tranes.py')
    native=model.native; S,AX,AY=(56,28,40) if kind=='killer_hare' else (64,32,46)
    native.S,native.AX,native.AY=S,AX,AY
    start,N=36,10
    stem=native.ART/f'{kind}_turn'
    suffixes=('','_spec','_palette');pages=[native.authored_png(Path(str(stem)+s+'.png')).copy() for s in suffixes]
    auditpath=SRC/f'{kind}-audit.json';audit=json.loads(auditpath.read_text());audit['bounds']=audit['bounds'][:start*8]
    boundpath=SRC/f'{kind}-shadow.json';bounds=json.loads(boundpath.read_text());bounds['bounds']=bounds['bounds'][:start]
    tilepath=SRC/f'{kind}-shadow.bin';tiles=tilepath.read_bytes()[:start*48*48*4]
    preview=np.zeros(((start+N)*S,8*S,3),np.uint8);preview[:]=[65,60,47]
    # Original idle frames have same physical standing pose. Initial Fall
    # uses byte-exact approved Idle art in all three registered layers.
    for i in range(N):
        parts=model.rig('Fall',i);tile,bb=native.voxel(native.geo(parts));bounds['bounds'].append(bb);tiles+=tile.tobytes()
        for h in range(8):
            c,m,p=native.raster(parts,h,model.HELM if kind=='tranes' else None);j=(start+i)*8+h;x,y=j%16*S,j//16*S
            if i==0:c,m,p=[a[:S,h*S:(h+1)*S].copy() for a in pages]
            for page,img in zip(pages,(c,m,p)):page[y:y+S,x:x+S]=img
            yy,xx=np.where(c[:,:,3]>0);bm=[int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())];assert min(bm[:2])>0 and max(bm[2:])<S-1,(kind,i,h,bm)
            assert np.array_equal(c[:,:,3],m[:,:,3]) and np.array_equal(c[:,:,3],p[:,:,3]);audit['bounds'].append(['Fall',i,h,*bm])
            if kind=='tranes':assert np.count_nonzero(p[:,:,0]==4)>=8,(i,h)
        print(kind,i,bb,flush=True)
    for j in range((start+N)*8):
        x,y=j%16*S,j//16*S; c=pages[0][y:y+S,x:x+S];x2,y2=j%8*S,j//8*S;mask=c[:,:,3]!=0;preview[y2:y2+S,x2:x2+S][mask]=c[:,:,:3][mask]
    for p,s in zip(pages,suffixes):native.png(Path(str(stem)+s+'.png'),p)
    native.png(SRC/f'{kind}-all-poses.png',preview)
    tilepath.write_bytes(tiles);boundpath.write_text(json.dumps(bounds,indent=2));auditpath.write_text(json.dumps(audit,indent=2))

if __name__=='__main__':
    for kind in ('killer_hare','tranes'):bake(kind)
