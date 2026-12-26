"""Independent palette/coverage/byte reproducibility and ground seam check."""
from pathlib import Path
import json
from io import BytesIO
import sys
import numpy as np
from PIL import Image
from vermis import style
from combat_scenery import CombatScenery
from village_foliage import CATALOG as FOLIAGE
ROOT=Path(__file__).resolve().parents[1]
REPO=ROOT.parents[1]
sys.path.insert(0,str(ROOT/'pixel_town_preview'))
from compose import Atlas,draw_texture_period

atlas=Atlas(ROOT/'bake/packs');combat=CombatScenery();combat_count=foliage_count=0;n=old_colors=new_colors=coverage=changed=0
for p in sorted((REPO/'abbey4/art/settlements/sprites').glob('*.png')):
    key,rot=p.stem.rsplit('_',1)
    if combat.owns(key):
        exact,_,_=combat.pose(key,int(rot))
        assert np.array_equal(np.asarray(exact),np.asarray(Image.open(p).convert('RGBA'))),p
        if key in FOLIAGE:foliage_count+=1
        else:combat_count+=1
        continue
    old,anchor=atlas.image(key,int(rot));target=style(old,origin=(-anchor[0],-anchor[1]));arr=np.asarray(old);result=np.asarray(target)
    assert np.array_equal(arr[:,:,3],result[:,:,3]),p
    assert np.array_equal(arr[arr[:,:,3]==0],result[arr[:,:,3]==0]),p
    out=BytesIO();target.save(out,format='PNG',optimize=True);assert p.read_bytes()==out.getvalue(),p
    mask=arr[:,:,3]>0;old_colors+=len(np.unique(arr[mask,:3],axis=0));new_colors+=len(np.unique(result[mask,:3],axis=0));coverage+=mask.sum();changed+=(np.any(arr[:,:,:3]!=result[:,:,:3],axis=2)&mask).sum();n+=1
used={Path(o['texture']).name for name in ('town','village') for o in json.loads((REPO/'abbey4/art/settlements'/name/'layout.json').read_text())['objects'] if o['texture'].startswith('../sprites/')}
assert n+combat_count+foliage_count==len(used) and new_colors<old_colors and changed/coverage>.8
# Exercise actual terrain with nontrivial negative world coordinates and
# cuts through phase-grid and typical 512px tile boundaries. The same texel
# must be exactly the same RGB regardless of where a crop's local origin is.
origin=(137,-99);source=draw_texture_period('village_grass',6.,origin,(1047,531));world=(-origin[0],-origin[1]);full=np.asarray(style(source,origin=world,ground=True))
for x,y,w,h in [(0,0,512,512),(512,0,512,512),(17,19,137,231),(997,500,50,31),(499,509,223,22),(11,5,953,500)]:
    piece=style(source.crop((x,y,x+w,y+h)),origin=(world[0]+x,world[1]+y),ground=True)
    assert np.array_equal(np.asarray(piece),full[y:y+h,x:x+w]),(x,y,w,h)
print(f'{n} bit-exact styled art crops; {coverage:,} native opaque texels unchanged in coverage; {changed/coverage:.1%} recolored; total per-crop palette counts {old_colors:,} -> {new_colors:,}; six independent terrain seam checks passed; {combat_count} original combat crops unchanged; {foliage_count} native foliage crops exact.')
