"""Independent runtime-readback audit of the rebuilt village and city cargo.

All tests use final shipped positions and physical blockers, not only the
authored art previews. Native terrain uses the actual arena pigment with the new deterministic
village detail stage and pre-existing single static-shadow multiplier.
"""
import argparse,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
from build import Builder,OUT,village,town,SINGLE
from compose import align_mask
from validate import flood
from roadside_ground import roadside_ground,_road_mask

parser=argparse.ArgumentParser();parser.add_argument('--shadow-dir',type=Path);args=parser.parse_args()
builder=Builder(OUT/'castle',OUT/'cloister',OUT/'drainage')
checks=0
def check(ok,label):
    global checks
    checks+=1
    assert ok,label

def overlaps(a,b):
    # Positive interior intersection; touching grounded objects are allowed.
    return a[0]<b[0]+b[2] and b[0]<a[0]+a[2] and a[1]<b[1]+b[3] and b[1]<a[1]+a[3]

counts={}
for name,plan in [('town',town()),('village',village())]:
    folder=OUT/name;layout=json.loads((folder/'layout.json').read_text())
    origin,size,point,world,_=builder.plan(plan)
    exact={o['id']:o for o in layout['objects']}
    is_combat=lambda o:'/Combat_' in o['texture']
    counts[name]=sum(is_combat(o) for o in layout['objects'])
    for i,a in enumerate(layout['objects']):
        if '/Combat_Tree_' in a['texture']:
            check(a['sort_y']==a['at'][1],a['id']+' sorts by actual combat root')
            check(a['occlude'],a['id']+' foreground tree can fade')
        for b in layout['objects'][i+1:]:
            if name=='town' and not (is_combat(a) or is_combat(b)):continue
            check(not any(overlaps(x,y) for x in a['collision'] for y in b['collision']),f'{name}: {a["id"]} interpenetrates {b["id"]}')
    reach,_=flood(layout,32)
    check(all(reach[round(y/4),round(x/4)] for x,y in (q['position'] for q in layout['landmarks'])),name+' all services mounted-clear')
    if name!='village':continue
    roadmask=_road_mask(plan,size,point);dist=distance_transform_edt(~roadmask,sampling=(1/12,1/24))
    for house in [r for r in plan['instances'] if r['kind']=='building']:
        lo,_=builder.pose(house['collection'],house['rotation_deg'])[2]['metric_bounds']
        h=math.radians(house['rotation_deg']);f=(math.sin(h),-math.cos(h));s=(math.cos(h),math.sin(h))
        x,y=house['x']+f[0]*abs(lo[1]),house['y']+f[1]*abs(lo[1])
        px,py=point((x+f[0]*.2,y+f[1]*.2))
        check(dist[py,px]<1.,house['id']+' worn earth track reaches the actual entrance')
        coords=[world((x+f[0]*i*.125+s[0]*off,y+f[1]*i*.125+s[1]*off)) for i in range(1,49) for off in (0,-.25,.25,-.5,.5,-.7,.7)]
        check(any(reach[round(py/4),round(px/4)] for px,py in coords),house['id']+' mounted-clear frontage')
    ground=Image.new('RGB',tuple(size))
    for tile in layout['ground_tiles']:
        x,y,w,h=[v//2 for v in tile['rect']]
        ground.paste(Image.open(folder/tile['file']),(x,y))
    source=np.asarray(roadside_ground(plan,origin,size,point)).astype(np.int16)
    actual=np.asarray(ground).astype(np.int16)
    check(np.all(actual<=source),'no extra palette/lighting pass brightens arena pigment')
    check(np.all(actual>=np.rint(source*.71)),'single maximum-union shade, never multiplied twice')
    check(np.mean(np.all(actual==source,axis=2)) >.70,'most detailed ground texels remain outside physical shade')
    if args.shadow_dir:
        masks=json.loads((args.shadow_dir/'shadows.json').read_text())
        shadow=Image.new('L',tuple(size))
        for r in plan['instances']:
            k=r['collection'];heading=r['rotation_deg']%360;px,py=point((r['x'],r['y']))
            if builder.combat.owns(k):
                mask,anchor=builder.combat.shadow(k,heading)
            elif k in SINGLE:
                md=builder.pose(k,heading)[2]['shadow'];mask=Image.open(builder.single_path(k)/md['file']).convert('L');anchor=md['anchor']
            else:
                md=masks[f'{k}:{heading}'];mask=Image.open(args.shadow_dir/md['file']).convert('L');anchor=md['anchor']
            align_mask(shadow,mask,(px-anchor[0],py-anchor[1]))
        expected=np.rint(source.astype(np.float32)*(1-.29*(np.asarray(shadow,dtype=np.float32)/255))[:,:,None]).astype(np.uint8)
        check(np.array_equal(expected,actual),'every native ground pixel exactly matches detailed terrain × max-union shade')
    check(sum(r['kind']=='building' for r in plan['instances'])==19,'nineteen varied village buildings including new church')
    check(exact['village_church']['texture'].endswith('/Village_Stone_Parish_Church.png'),'real native church asset')
    check(exact['village_market_well']['at']==world((-1.6,2.6)),'well near market center')
    check(len(set(r['rotation_deg'] for r in plan['instances'] if r['kind']=='building'))>=7,'non-grid orientation variety')
    check(not any('Garden_' in o['texture'] for o in layout['objects']),'no mini-gardens')
    trees=[r for r in plan['instances'] if r['collection'].startswith('Combat_Tree_')]
    check(len(trees)==18 and sum('Oak_' in r['collection'] for r in trees)>=.8*len(trees),'one dominant tree species with only a few outliers')
    check(sum('Combat_Crate_Stack_' in r['collection'] for r in plan['instances'])>=10,'multiple working crate stacks in village')
    check(sum('Combat_Grain_Sacks'==r['collection'] for r in plan['instances'])>=10,'multiple sack clusters')
    check(sum('HewnStone_Trough' in r['collection'] for r in plan['instances'])==4,'four existing stone troughs')
    from village_foliage import CATALOG
    foliage=[r for r in plan['instances'] if r['collection'] in CATALOG]
    check(len(foliage)>=70 and {r['collection'] for r in foliage}==set(CATALOG),'varied low foliage at walls and roots')
    for r in foliage:
        o=exact[r['id']]
        check(not o['collision'] and not o['occlude'],'low plants do not block mounts, players or lepers')
        px,py=point((r['x'],r['y']))
        check(not roadmask[py,px],r['id']+' vegetation stays out of the worn road')
    church=builder.pose('Village_Stone_Parish_Church',0)[2]
    check(church['metric_bounds'][1][2]>=10.,'taller original physical stone tower')
check(counts['village']>counts['town']*3,'rural cargo and trees much more numerous than city')
print(checks,'rural layout checks, 0 failures;',counts)
