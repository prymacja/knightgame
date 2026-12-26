"""Independent checks of the low woven fence and irregular cathedral plots."""
from pathlib import Path
import hashlib, json
from PIL import Image,ImageDraw
import numpy as np
from scipy.ndimage import label
from build import Builder,town,OUT
from build_editor_catalog import EditorSources,world_box
import churchyard

checks=0
def check(ok,label):
    global checks
    checks+=1
    assert ok,label

def intersects(a,b):
    x,y,w,h=a;X,Y,W,H=b
    return max(x,X)<min(x+w,X+W) and max(y,Y)<min(y+h,Y+H)

source=EditorSources()
builder=Builder(OUT/'castle',OUT/'cloister',OUT/'drainage')
for key in (*churchyard.MARKERS,churchyard.FENCE):
    md=churchyard.metadata(key);folder=churchyard.folder(key)
    # Path is the source repository root, not an installed game resource.
    blend=Path(__file__).resolve().parents[1]/md['source']
    check(hashlib.sha256(blend.read_bytes()).hexdigest()==md['source_sha256'],key+' provenance')
    check(md['px_per_m']==24 and md['elevation_deg']==30,key+' native projection')
    pigment=np.asarray(Image.open(folder/md['pigment']).convert('RGBA'));material=np.asarray(Image.open(folder/md['material']).convert('RGBA'))
    check(np.array_equal(pigment[:,:,3],material[:,:,3]),key+' exact material coverage')
    check(set(np.unique(pigment[:,:,3]))=={0,255},key+' binary alpha')
    check({f['rotation_deg']%360 for f in md['frames']}==set(range(0,360,45)),key+' eight genuine rotations')
    for f in md['frames']:
        rot=f['rotation_deg']%360;x,y,w,h=f['rect'];alpha=pigment[y:y+h,x:x+w,3]>0
        _,n=label(alpha,structure=np.ones((3,3)))
        check(n==1,key+f' {rot}: connected authored silhouette')
        mask,a=churchyard.shadow(key,rot)
        check(mask.getextrema()==(0,255),key+f' {rot}: non-empty mapped shade')
        check(isinstance(a[0],int) and isinstance(a[1],int),key+f' {rot}: integer ground anchor')
    if key==churchyard.FENCE:
        lo,hi=md['metric_bounds'];check(2.0<hi[0]-lo[0]<2.2 and .7<hi[2]<.9 and hi[1]-lo[1]<.3,'low 2m slender hurdle')
        for rot in range(0,360,45):
            b,c,_,occlude=source.geometry(key,md,rot)
            check(not occlude and c and b[2]>0 and b[3]>0,'solid low fence, no whole-building fade')
            if rot%90:
                check(len(c)>1,'rotated fence collision follows thin silhouette')
            placement={'collection':key,'kind':'prop','x':0.,'y':0.,'rotation_deg':rot}
            check([world_box(p) for p in builder.collisions(placement)]==c,'source-map and editor fence collision agree')

j=json.loads((OUT/'town/layout.json').read_text());g=[r for r in j['objects'] if r['id'].startswith('town_grave_')]
check(len(g)==50 and sum('west' in r['id'] for r in g)==22,'22 western and 28 eastern graves')
check(len({r['at'][0] for r in g})>16,'intentionally scattered lateral positions')
check(len({Path(r['texture']).stem.rsplit('_',1)[0] for r in g})==5,'five visibly different memorial forms')
plan=town();_,size,point,_,_=builder.plan(plan)
roads=Image.new('1',size);draw=ImageDraw.Draw(roads)
for r in plan['road_polygons']:draw.polygon([point(p) for p in r['polygon']],fill=1)
roads=np.asarray(roads,dtype=bool)
for a in g:
    x,y,w,h=a['bounds'];mx=x/48-56;right=(x+w)/48-56;top=100-y/24;bottom=100-(y+h)/24
    check((9.58<=mx and right<=11.6) if 'west' in a['id'] else (36.4<=mx and right<=40.27),a['id']+' within actual close walls')
    check(not roads[y//2:(y+h)//2,x//2:(x+w)//2].any(),a['id']+' never occupies a street')
    check(4<=bottom and top<=44,a['id']+' inside cemetery green')
    gaps=((8,12),(16,20),(32,36)) if 'west' in a['id'] else ((16,20),(32,36))
    check(not any(max(bottom,u)<min(top,v) for u,v in gaps),a['id']+' leaves actual wall gaps open')
    check(not any(intersects(r,s) for b in j['objects'] if a['id']!=b['id'] for r in a['collision'] for s in b['collision']),a['id']+' collision separate from existing objects and other markers')
check(not any(churchyard.FENCE in r['texture'] for r in json.loads((OUT/'village/layout.json').read_text())['objects']),'fence editor only; unchanged default village')
print('Rural furnishings:',checks,'checks, 0 failures')
