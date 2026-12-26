"""Audit the shipped native flow strips against their static ground and bridge masks."""
import json
from pathlib import Path
from PIL import Image
import numpy as np
from drainage import DrainageArt,PHASES,FLOW_FPS

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT.parents[1]/'abbey4/art/settlements'
src=json.loads((ROOT/'town_layout/Town Layout.json').read_text())
d=json.loads((OUT/'town/layout.json').read_text())
ground=Image.new('RGB',tuple(n//2 for n in d['extent']))
for tile in d['ground_tiles']:
    x,y,w,h=[v//2 for v in tile['rect']]
    ground.paste(Image.open(OUT/'town'/tile['file']),(x,y))
art=DrainageArt(OUT/'drainage')
point=lambda p:(round(p[0]*24)+1344,1200-round(p[1]*12))
checks=0
def check(ok,label):
    global checks
    checks+=1
    assert ok,label
check(len(src['drainage_paths'])==len(d['drain_flow'])==5,'per-run water')
check('drain_flow' not in json.loads((OUT/'village/layout.json').read_text()),'no village changes')
for path,flow in zip(src['drainage_paths'],d['drain_flow']):
    x,y,w,h=[v//2 for v in flow['rect']]
    a=np.asarray(Image.open(OUT/'town'/flow['file']).convert('RGBA'))
    check(a.shape==(h*PHASES,w,4),'exact native stacked frames')
    check(flow['frames']==PHASES and flow['fps']==FLOW_FPS,'phase metadata')
    frames=a.reshape(PHASES,h,w,4)
    mask=frames[0,:,:,3]>0
    check(mask.sum()>25,'visible animated water')
    check(np.all(np.isin(frames[:,:,:,3],[0,255])) and np.all((frames[:,:,:,3]>0)==mask),'constant crisp water mask')
    check(np.array_equal(frames[0,:,:,:3][mask],np.asarray(ground.crop((x,y,x+w,y+h)))[mask]),'first phase exactly matches shadowed base ground')
    check(len({f.tobytes() for f in frames})==PHASES,'all eight phases visibly distinct')
    diff=np.abs(frames[:,:,:,:3].astype(int)-frames[0,:,:,:3].astype(int))
    check(diff.max()<=15,'subtle murky flow, no bright flickering')
    yy,xx=np.mgrid[y:y+h,x:x+w];px,py=point(path['a'])
    if path['heading_deg']%180==0:
        across=yy-py-1.5
    else:across=xx-px
    check(np.max(np.abs(across[mask]))<4,'flow stays inside recessed core')
    for r in src['instances']:
        if r.get('drainage_path')!=path['id'] or r['collection']!='Drain_Stone_Footbridge':continue
        bridge,anchor=art.frame(r['collection'],r['rotation_deg']);bx,by=point([r['x'],r['y']])
        visible=Image.new('RGBA',(w,h));visible.paste(bridge,(bx-anchor[0]-x,by-anchor[1]-y))
        check(not np.any(mask & (np.asarray(visible)[:,:,3]==255)),'no flow over fully opaque stone bridge')
print(checks,'native gutter flow checks, 0 failures')
