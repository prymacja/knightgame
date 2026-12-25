"""Generate metric, deterministic street/plot/instance plan from source-kit manifests.

No third-party dependencies. Run with normal Python or Blender Python.
Only optional --allow-placeholder permits temporary dimensions while other model
libraries are under construction; final output must never contain placeholders.
"""
from pathlib import Path
import math,json,sys,random
HERE=Path(__file__).resolve().parent
ROOT=HERE.parent
RANDOM=random.Random(1449)
SOURCES={
 'Town_':'town/Town Buildings.blend','Village_':'village/Village_Architecture.blend',
 'Civic_':'civic/Civic Buildings.blend','Surface_':'surfaces/Settlement Surfaces.blend',
 'Prop_':'props/Settlement Props.blend','Garden_':'gardens/Gardens and Scale.blend',
 'Reference_':'gardens/Gardens and Scale.blend','Urban_':'urban_houses/Urban Houses.blend',
 'Stone_':'stone_architecture/Stone Architecture.blend','Cathedral_':'cathedral/Gothic Cathedral.blend',
 'Castle_':'castle/North Castle.blend','Cloister_':'cloister/Cloister.blend','Drain_':'drainage/Drainage Kit.blend',
}
PLACEHOLDER={
 'Cathedral_Gothic':(24,46,29), 'Cloister_Hospital_Orphanage':(18.5,11.6,8.0),
 'Urban_Paris_Narrow_Shop':(3.5,7,9),'Urban_Paris_Twin_Gables':(7,6.6,10),
 'Urban_London_Corner_Jetty':(5.3,6.6,9),'Urban_London_Close_Studded':(5.5,6.9,8.5),
 'Urban_Galleried_Inn':(7.6,8,9),'Urban_Stone_Underframe':(5,7.2,9),
 'Urban_Flint_Rubble_House':(4.6,6.4,8),'Urban_Row_Annex':(3.5,6,6),
 'Urban_Drapers_Arcade':(7.2,6.7,9),
 'Stone_Round_Wall_Tower':(5.2,5.2,10),'Stone_Square_Watch_Tower':(4.8,4.8,12),
 'Stone_Curtain_Straight':(8,1.4,5),'Stone_Curtain_Short':(4,1.4,5),'Stone_Curtain_Corner':(5,5,5),
 'Stone_Postern_Gate':(6.3,3.4,7.5),'Stone_Merchant_House':(6,8,10),
 'Stone_Granary_Storehouse':(6,9,6.8),'Stone_Romanesque_Church':(8.5,14,10),
 'Stone_Bell_Tower':(4.2,4.2,12),
}
def load_assets(allow_placeholder=False):
    data={}
    for prefix,file in SOURCES.items():
        path=ROOT/file; manifest=path.parent/'manifest.json'
        if not manifest.exists():continue
        d=json.loads(manifest.read_text())
        # Support source libraries declaring their precise filename in a sibling file.
        if not path.exists():
            matches=list(path.parent.glob('*.blend'))
            if len(matches)==1:path=matches[0]
            else:raise RuntimeError('Source file missing: '+str(path))
        entries=d.get('models',d.get('assets',d.get('collections',[])))
        if isinstance(entries,dict):entries=list(entries.values())
        for a in entries:
            c=a.get('collection',a.get('collection_name',a.get('asset_collection',a.get('name'))))
            if not isinstance(c,str) or not c.startswith(prefix):continue
            dims=a.get('dimensions_m',a.get('dimensions'))
            lo=a.get('local_bounds_min',a.get('local_min_m',a.get('bounds_min')))
            hi=a.get('local_bounds_max',a.get('local_max_m',a.get('bounds_max')))
            for k in ('bounds_m','local_bounds_m'):
                b=a.get(k)
                if isinstance(b,dict):lo,hi=b.get('min'),b.get('max')
                elif isinstance(b,list) and len(b)==2:lo,hi=b
            if lo is None or hi is None:
                if not dims:raise RuntimeError('Missing dimension: '+c)
                # The civic kit has centred footprint bounds with ground Z=0.
                lo=[-dims[0]/2,-dims[1]/2,0];hi=[dims[0]/2,dims[1]/2,dims[2]]
            data[c]={'library':str(path.relative_to(ROOT)), 'lo':lo,'hi':hi, 'placeholder':False}
    if allow_placeholder:
        for c,(w,d,h) in PLACEHOLDER.items():
            if c in data:continue
            pre=next(p for p in SOURCES if c.startswith(p))
            data[c]={'library':SOURCES[pre],'lo':[-w/2,-d/2,0],'hi':[w/2,d/2,h],'placeholder':True}
    return data

def add(a,b):return a[0]+b[0],a[1]+b[1]
def sub(a,b):return a[0]-b[0],a[1]-b[1]
def scale(v,s):return v[0]*s,v[1]*s
def dot(a,b):return a[0]*b[0]+a[1]*b[1]
def length(a):return math.hypot(*a)
def unit(a):return scale(a,1/length(a))
def rotate(v,deg):
    a=math.radians(deg);c,s=math.cos(a),math.sin(a)
    return (v[0]*c-v[1]*s,v[0]*s+v[1]*c)
def rounded(p):return [round(float(x),4) for x in p]
def point_seg(p,a,b):
    v=sub(b,a);t=max(0,min(1,dot(sub(p,a),v)/dot(v,v)))
    return length(sub(p,add(a,scale(v,t))))
def inside(p,poly):
    # Convex winding test, polygons are consistently CCW (or CW).
    cross=[]
    for a,b in zip(poly,poly[1:]+poly[:1]):
        u,v=sub(b,a),sub(p,a);cross.append(u[0]*v[1]-u[1]*v[0])
    return min(cross)>=-1e-8 or max(cross)<=1e-8
def point_poly(p,poly):
    return 0 if inside(p,poly) else min(point_seg(p,a,b) for a,b in zip(poly,poly[1:]+poly[:1]))
def overlaps(a,b,clearance=0.0):
    # Separating-axis test; all tested shapes are convex.
    for p in (a,b):
        for x,y in zip(p,p[1:]+p[:1]):
            e=sub(y,x);n=unit((-e[1],e[0]));aa=[dot(q,n) for q in a];bb=[dot(q,n) for q in b]
            if max(aa)+clearance<=min(bb)+1e-6 or max(bb)+clearance<=min(aa)+1e-6:return False
    return True

A=load_assets('--allow-placeholder' in sys.argv)
ROADS=[]; PATHS=[]; ZONES=[]; INST=[]; STRUCT=[]; RESERVED=[]; PLOTS=[]
def poly(name,coords,surface,kind='road'):
    ROADS.append({'id':name,'polygon':[rounded(p) for p in coords],'surface':surface,'kind':kind})
def road(name,width,points,surface='cobbles'):
    PATHS.append({'id':name,'width_m':width,'points':[rounded(p) for p in points],'surface':surface})
    for i,(a,b) in enumerate(zip(points,points[1:])):
        d=unit(sub(b,a));n=(-d[1],d[0]);w=width/2
        poly(name+':'+str(i),[add(a,scale(n,w)),add(b,scale(n,w)),add(b,scale(n,-w)),add(a,scale(n,-w))],surface)
    # Rounded angular joints at the same global material coordinates.
    for i,p in enumerate(points[1:-1],1):
        poly(name+':joint:'+str(i),[add(p,(width/2*math.cos(j*math.tau/16),width/2*math.sin(j*math.tau/16))) for j in range(16)],surface)
    return points

# Market funnel and lanes: trade spine crossing a narrow west-east street and
# cathedral hill approach, branching alleys following local plot frontages.
MARKET=[(-17,-12),(6,-13),(10,-7),(8,8),(-9,11),(-17,5)]
poly('Market square',MARKET,'market','square')
road('South gate / high street',6,[(0,-55),(0,-34),(-4,-18),(-4,-12)])
road('West gate street',5.7,[(-55,-4),(-36,-4),(-17,-4)])
road('North gate street',5.2,[(-15,8),(-20,19),(-22,29),(-22,42),(-28,52),(-28,55)])
road('East gate street',5.8,[(7,-10),(17,-17),(34,-20),(52,-26),(55,-26)])
road('Copper Lane',3.6,[(-35,-48),(-35,-29),(-36,-4),(-36,17),(-36,30),(-40,37),(-40,47),(-25,47)])
road('Bakers Lane',3.7,[(-35,-29),(-15,-29),(-1,-30),(13,-34),(33,-34),(45,-31),(49,-28)])
road('Stonemasons Lane',3.5,[(34,-20),(33,-34),(33,-48)])
road('North burgage lane',3.5,[(-48,17),(-36,17),(-20,17),(-15,24),(3,24)])
road('Church service lane',2.8,[(-24.4,46),(-5,46),(3,46),(3,24)])
road('Chapel link lane',3.3,[(8,8),(6,16),(3,24)])
road('Cathedral approach',5.0,[(6,1),(9,-5),(24,-5),(37,-5),(45,-9),(45,-23)])
road('Cathedral close lane',3.2,[(45,-9),(45,23),(45,49),(6,49),(3,46)])
# Forecourt with processional access and clear open space; not full pavement over close.
poly('Cathedral forecourt',[(10,-8),(39,-8),(39,-2.2),(10,-2.2)],'setts','square')
poly('Market north extension',[(-17,5),(4,9),(3,12),(-11,14),(-17,11)],'market','square')
poly('Well court', [(-35,-18),(-29,-18),(-29,-12),(-35,-12)],'market','square')
# Small court behind the smithy and inn, used for deliveries/turning.
road('South wall yard lane',3.0,[(-35,-40.5),(-25,-40.5),(-12,-40.5),(0,-40.5)],'earth')
road('Store court access',2.6,[(33,-34),(39,-40),(47,-40)],'earth')

def foot(name,x,y,h):
    a=A[name];lo,hi=a['lo'],a['hi']
    return [rounded(add((x,y),rotate(p,h))) for p in [(lo[0],lo[1]),(hi[0],lo[1]),(hi[0],hi[1]),(lo[0],hi[1])]]
def near_road(p):return min(point_poly(p,r['polygon']) for r in ROADS)
def ok_build(name,x,y,h,clearance=.25):
    f=foot(name,x,y,h)
    if any(max(abs(q[0]),abs(q[1]))>49 for q in f):return False
    if any(overlaps(f,r['polygon'],.13) for r in ROADS):return False
    if any(overlaps(f,o['footprint_m'],clearance) for o in STRUCT):return False
    if any(overlaps(f,p,.3) for p in RESERVED):return False
    front=add((x,y),rotate((0,A[name]['lo'][1]),h))
    if near_road(front)>3.6:return False
    return True
def instance(name,x,y,h,group,kind='building',z=0,strict=True):
    if name not in A:raise RuntimeError('Unknown asset '+name)
    if kind=='building' and strict and not ok_build(name,x,y,h):
        raise RuntimeError(f'Cannot place {name} at {(x,y,h)}, footprint={foot(name,x,y,h)}')
    a=A[name];f=foot(name,x,y,h)
    v={'id':f'{name}_{len(INST)+1:03d}','collection':name,'library':a['library'],
       'x':round(x,4),'y':round(y,4),'z':z,'rotation_deg':h%360,'group':group,'kind':kind,
       'footprint_m':f,'bounds_min_m':rounded(a['lo']),'bounds_max_m':rounded(a['hi']),
       'placeholder':a['placeholder']}
    if kind=='building':
        front=rounded(add((x,y),rotate((0,a['lo'][1]),h)));v['frontage_m']=front
        v['frontage_road_gap_m']=round(near_road(front),3);STRUCT.append(v)
    INST.append(v);return v

# Place architectural anchors before frontage rows. Cathedral ground centre is
# near city wall; frontage access faces forecourt and main market.
cat=A['Cathedral_Gothic'];cx=24;cy=-2.2-cat['lo'][1]+.35
instance('Cathedral_Gothic',cx,cy,0,'Cathedral close')
# Church close remains free and spacious behind/toward the wall: the cathedral
# transepts may extend sideways but the reserve excludes detached town houses.
RESERVED.append([(9,-2.0),(40,-2.0),(40,47.0),(9,47.0)])
# A small parish church north of the residential market.
instance('Civic_Parish_Church',-9,33.6,0,'North parish')

instance('Civic_Almshouse_and_Infirmary',-4,18.05,0,'Cathedral charity')
# Market hall occupies distinct frontage along northwest market lip.
# individual landmark placement helper searches nearby while preserving heading.
def landmark(name,x,y,h,group,limit=4):
    shifts=[(0,0)]
    for d in [0.5,1,1.5,2,2.5,3,3.5,4,4.5,5,6]:
        if d>limit:break
        shifts.extend([(dx,dy) for dx,dy in [(d,0),(-d,0),(0,d),(0,-d),(d,d),(-d,d),(d,-d),(-d,-d)]])
    for dx,dy in shifts:
        if ok_build(name,x+dx,y+dy,h):return instance(name,x+dx,y+dy,h,group)
    print('WARN landmark unavailable',name,x,y,h, file=sys.stderr);return None

landmark('Civic_Guild_Market_Hall',-22.3,4,90,'Market',2) # moved by front-oriented search if possible
landmark('Stone_Romanesque_Church',-44.2,25.9,0,'West parish',3)
landmark('Town_Tavern',-11,-18,180,'Market',5)
landmark('Urban_Galleried_Inn',8,-27,0,'South inns',5)
landmark('Civic_Open_Front_Smithy',-40,-19,90,'South artisans',5)
landmark('Stone_Granary_Storehouse',27,-42,180,'Store quarter',5)
landmark('Stone_Bell_Tower',-.5,36,90,'North parish',2.5)
landmark('Urban_Drapers_Arcade',-43.9,-11.8,180,'West merchants',1.8)
landmark('Urban_Paris_Twin_Gables',-43.9,3.8,0,'West merchants',2)
landmark('Urban_London_Corner_Jetty',-25.5,-11.75,180,'South artisans',2)
landmark('Urban_London_Close_Studded',25,-27.45,0,'East merchants',2)
landmark('Urban_Row_Annex',38.6,-13.0,90,'East merchants',2.2)
landmark('Urban_Flint_Rubble_House',-29.1,33,90,'North burgages',2.2)
landmark('Urban_Paris_Narrow_Shop',-29.1,39,90,'North burgages',1.8)
landmark('Village_Cot_Daub',-44.3,-32,90,'South artisans',2.2)
# Additional buildings arranged closely in frontage rows, preserving front
# approach, overhang clearance and narrow independent burgage plots.
SHOP=['Urban_Paris_Narrow_Shop','Town_Jettied_Burgage','Urban_Drapers_Arcade','Urban_Paris_Twin_Gables',
      'Town_Brick_Merchant','Town_Weaver_Shop','Stone_Merchant_House','Urban_London_Close_Studded']
RICH=['Urban_Paris_Twin_Gables','Urban_London_Close_Studded','Town_Brick_Merchant','Urban_Stone_Underframe',
      'Stone_Merchant_House','Urban_London_Corner_Jetty','Town_Jettied_Burgage']
COMMON=['Urban_Row_Annex','Urban_Flint_Rubble_House','Town_Hall_House','Urban_Paris_Narrow_Shop',
        'Urban_Stone_Underframe','Urban_London_Close_Studded','Town_Jettied_Burgage']
WORK=['Town_Artisan_Workshop','Town_Weaver_Shop','Urban_Row_Annex','Urban_Flint_Rubble_House',
      'Urban_Stone_Underframe','Town_Stone_Storehouse','Stone_Granary_Storehouse']
def row(label,a,b,side,group,choices,street_half,back_depth=100,max_n=30):
    d=unit(sub(b,a));n=scale((-d[1],d[0]),side);L=length(sub(b,a));h=round(math.degrees(math.atan2(n[1],n[0]))/45)*45-90
    # local front -Y rotated to face *towards* the road, i.e. -n.
    if dot(rotate((0,-1),h),scale(n,-1))<.7:raise RuntimeError('Invalid frontage orientation')
    t=.25;placed=0;attempt=0
    while t<L-.2 and attempt<300 and placed<max_n:
        attempt+=1
        found=False
        for ntry in range(len(choices)):
            name=choices[(placed+ntry+sum(map(ord,label)))%len(choices)]
            if name not in A:continue
            corners=foot(name,0,0,h)
            tv=[dot(p,d) for p in corners];nv=[dot(p,n) for p in corners]
            width=max(tv)-min(tv);depth=max(nv)-min(nv)
            if t+width>L+.1 or depth>back_depth:continue
            s=t-min(tv);base=add(a,scale(d,s))
            # Small varied frontage offsets, never random independent placement.
            offset=street_half+.52+(placed%3)*.14-min(nv)
            pos=add(base,scale(n,offset))
            if not ok_build(name,*pos,h):continue
            instance(name,*pos,h,group)
            t+=width+(.65 if placed%4!=3 else 1.65)
            placed+=1;found=True;break
        if not found:t+=.5
    print('row',label,placed,file=sys.stderr)

# West road tightly enclosed by workshops and shops.
row('west gate northern frontage',(-48,-4),(-18,-4),1,'West merchants',SHOP,2.85)
row('west gate southern frontage',(-48,-4),(-18,-4),-1,'South artisans',WORK,2.85)
row('market west edge',(-17,-11),(-17,5),1,'Market',SHOP,0.0)
row('market south edge',(-16,-12),(4,-12),-1,'Market',SHOP,1.0)
row('market north edge',(-10,14),(2,12),1,'Market',RICH,.2)
# High street facing both sides, inside gate and before the market funnel.
row('south high street west',(0,-44),(0,-34),1,'South merchants',RICH,3)
row('south high street east',(0,-44),(0,-34),-1,'South merchants',RICH,3)
row('high street NW bend',(0,-34),(-4,-18),1,'South merchants',SHOP,3)
row('high street SE bend',(0,-34),(-4,-18),-1,'South merchants',SHOP,3)
# South workshops set back for rear yard access.
row('Bakers Lane south',(-32,-29),(-15,-29),-1,'South artisans',WORK,1.85)
row('Bakers Lane north',(-32,-29),(-15,-29),1,'South artisans',WORK,1.85)
row('East Bakers Lane south',(13,-34),(33,-34),-1,'Store quarter',WORK,1.85)
row('East Bakers Lane north',(13,-34),(33,-34),1,'East merchants',RICH,1.85)
row('East gate close frontage',(17,-17),(34,-20),1,'East merchants',COMMON,2.9)
row('South east gate lane',(17,-17),(34,-20),-1,'East merchants',SHOP,2.9)
row('East route outer frontage',(34,-20),(49,-25),-1,'East merchants',WORK,2.9)
# Residential quarters north and west of market, lane-connected and increasingly
# modest near the wall rather than randomly scattered around the core.
row('Copper Lane west lower',(-35,-27),(-36,-6),1,'West artisans',WORK,1.8)
row('Copper Lane east lower',(-35,-27),(-36,-6),-1,'West artisans',WORK,1.8)
row('Copper Lane west upper',(-36,-2),(-36,15),1,'West burgages',COMMON,1.8)
row('Copper Lane east upper',(-36,-2),(-36,15),-1,'West burgages',COMMON,1.8)
row('North west frontage',(-35,17),(-21,17),1,'North burgages',COMMON,1.75)
row('North west rear',(-35,17),(-21,17),-1,'North burgages',COMMON,1.75)
row('North central frontage',(-16,14),(4,12),1,'Market',RICH,.25)
row('North close lane', (3,25),(3,43),1,'North parish',COMMON,1.4)
row('North gate street west',(-22,30),(-22,41),1,'North burgages',COMMON,2.6)
row('North gate street east',(-22,30),(-22,41),-1,'North burgages',COMMON,2.6)
row('North gate bend west',(-20,19),(-22,29),1,'North burgages',COMMON,2.6)
row('North gate bend east',(-20,19),(-22,29),-1,'North burgages',COMMON,2.6)
row('Church Lane south',(-15,24),(1,24),-1,'North parish',COMMON,1.75)
row('Church Lane north east',(-5,24),(2,24),1,'North parish',COMMON,1.75)
row('Church service upper',(-24,46),(-5,46),-1,'North parish',COMMON,1.4)
row('West upper lane outside',(-40,32),(-40,46),1,'North burgages',COMMON,1.8)
row('West upper lane inside',(-40,32),(-40,46),-1,'North burgages',COMMON,1.8)
# The cathedral close east wall has an access lane but no building in its sacral reserve.
row('East quarter near close',(45,-21),(45,-11),1,'East merchants',COMMON,2.0)
row('Copper Lane south extension',(-35,-47),(-35,-30),1,'South artisans',COMMON,1.8)
row('South wall yard north',(-33,-40.5),(-14,-40.5),1,'South artisans',WORK,1.5)
row('East store court south',(39,-40),(47,-40),-1,'Store quarter',COMMON,1.3)
SMALL=['Village_Cot_Daub','Urban_Row_Annex','Urban_Flint_Rubble_House','Village_Log_Cottage','Urban_Paris_Narrow_Shop']
row('West wall lower block',(-35,-43),(-35,-31),-1,'South artisans',SMALL,1.8)
row('West upper church side',(-40,31),(-40,46),-1,'North burgages',SMALL,1.8)
row('North gate back court',(-22,30),(-22,41),1,'North burgages',SMALL,2.6)
row('East wall south workshop frontage',(45,-31),(34,-34),-1,'Store quarter',SMALL,1.6)
row('South yard lane lower frontage',(-33,-40.5),(-2,-40.5),-1,'South artisans',SMALL,1.5)
row('South yard lane upper frontage',(-33,-40.5),(-2,-40.5),1,'South artisans',SMALL,1.5)
row('West street near square frontage',(-36,-4),(-18,-4),-1,'South artisans',SMALL,2.85)
row('West side along Copper Lane',(-36,2),(-36,16),1,'West burgages',SMALL,1.8)
row('West upper far side',(-36,18),(-40,33),1,'North burgages',SMALL,1.8)
row('Bakers lane inner block',(-34,-29),(-15,-29),1,'South artisans',SMALL,1.85)
row('East lower market frontage',(17,-17),(34,-20),1,'East merchants',SMALL,2.9)
row('East market south frontage',(7,-10),(17,-17),-1,'Market',SMALL,2.9)
row('South high street open west',(0,-44),(0,-34),1,'South merchants',SMALL,3)
row('South high street open east',(0,-44),(0,-34),-1,'South merchants',SMALL,3)
row('Eastern store yard lane',(33,-47),(33,-35),-1,'Store quarter',SMALL,1.75)
row('North market approach',(3,24),(3,43),1,'North parish',SMALL,1.4)
row('North church west frontage',(-24.4,46),(-16,46),-1,'North parish',SMALL,1.4)
row('Store rear frontage',(33,-47),(33,-35),-1,'Store quarter',WORK,1.75)

# Small independent stores occupy corners too narrow for a gabled house,
# especially the southeast delivery yards and urban back-lanes.
for x,y,h,group in [(40.2,-28.0,180,'Store quarter'),(38.9,-46.0,0,'Store quarter'),
                     (-27.8,-19.0,180,'West artisans'),(-29.5,43.0,180,'North burgages'),
                     (-31,-37.4,90,'South artisans'),(-41.8,-46.4,90,'South artisans'),
                     (-19.4,37.0,-90,'North burgages'),(10.0,-39.2,0,'South merchants')]:
    for dx,dy in [(0,0),(.5,0),(-.5,0),(0,.5),(0,-.5),(1,0),(-1,0)]:
        if ok_build('Village_Raised_Granary',x+dx,y+dy,h,.2):
            instance('Village_Raised_Granary',x+dx,y+dy,h,group);break
# Reusable perimeter defensive modules. Four corners/towers and four gates
# establish a closed enceinte; intermediate towers break the long wall runs.
# Straight walls attach inside tower cores, permissible structural union only.
def fort(name,x,y,h,group='Medieval enceinte'):
    return instance(name,x,y,h,group,'fortification',strict=False)
for x,y in [(-52,-52),(52,-52),(52,52),(-52,52)]:
    fort('Stone_Round_Wall_Tower',x,y,0)
# Gate rotation aligned to the approach direction.
fort('Civic_Town_Gatehouse',0,-52,0)
fort('Stone_Postern_Gate',-52,-4,-90)
fort('Stone_Postern_Gate',52,-26,90)
fort('Stone_Postern_Gate',-28,52,180)
for x,y,h in [(-28,-52,0),(29,-52,0),(52,12,90),(-52,24,90),(12,52,180)]:
    fort('Stone_Square_Watch_Tower',x,y,h)
# Fill wall spans with unscaled modules. End centres are swallowed by gate/tower
# masses; choose interval lengths to avoid gaps without placing duplicate faces.
def wallspan(a,b,gate_end=None):
    d=unit(sub(b,a));L=length(sub(b,a));h=round(math.degrees(math.atan2(d[1],d[0])))
    # Both wall variants reproduce the same masonry at native scale.
    # Exact module-to-module seams; only outer ends penetrate tower and gate piers.
    n=math.ceil(L/4-1e-8);extra=n*4-L
    if gate_end=='start':start_extension=min(extra,.45)
    elif gate_end=='end':start_extension=max(0,extra-.45)
    else:start_extension=extra/2
    pos=add(a,scale(d,-start_extension))
    for k in range(n//2):
        fort('Stone_Curtain_Straight',*add(pos,scale(d,4)),h)
        pos=add(pos,scale(d,8))
    if n%2:fort('Stone_Curtain_Short',*add(pos,scale(d,2)),h)
for a,b,gate in [((-50,-52),(-30,-52),None),((-26,-52),(-6.3,-52),'end'),((6.3,-52),(27,-52),'start'),((31,-52),(50,-52),None),
            ((-52,-50),(-52,-6.8),'end'),((-52,-1.2),(-52,22),'start'),((-52,26),(-52,50),None),
            ((52,-50),(52,-28.8),'end'),((52,-23.2),(52,10),'start'),((52,14),(52,50),None),
            ((-50,52),(-30.8,52),'end'),((-25.2,52),(10,52),'start'),((14,52),(50,52),None)]:
    wallspan(a,b,gate)

# Populate open square edges. Preserve a clear continuous core cart route.
def prop(name,x,y,h,group='Market',kind='prop',clearance=.13):
    if name not in A:return None
    f=foot(name,x,y,h)
    if any(overlaps(f,b['footprint_m'],clearance) for b in INST if b['kind'] not in ('human','ground_detail')):
        return None
    return instance(name,x,y,h,group,kind,strict=False)
for x,y,h in [(-14,-8,0),(-14,-5,90),(-14,-1,90),(-13,3,90),(5,5,-90),(2,7,180),(-2,8,180)]:
    prop('Prop_08_MarketAwning',x,y,h)
    # Counter next to stall, not in its footprint.
for x,y,h in [(-11.5,-8,0),(-11.5,-5,0),(-11.5,-1,0),(2.6,4,90),(-4,8,0)]:
    prop('Prop_09_MarketProduceTable',x,y,h)
prop('Prop_02_MasonryWell_Windlass',-7,-3,45)
prop('Prop_04_HewnStone_Trough',-9,-3,90)
prop('Prop_17_WaysideStoneCross',3.5,0,0)
prop('Prop_01_MasonryWell_Open',-31.7,-14.5,0,'West artisans')
prop('Prop_04_HewnStone_Trough',-30,-15.5,90,'West artisans')
prop('Prop_17_WaysideStoneCross',24,-3,0,'Cathedral close')
prop('Prop_18_PlainOakBench',16,-3,0,'Cathedral close')
prop('Prop_18_PlainOakBench',32,-3,0,'Cathedral close')
# East gate service triangle doubles as a compact pack-animal and produce
# staging yard, not a gratuitous empty island between roads.
for name,x,y,h in [('Prop_08_MarketAwning',39.5,-28.0,45),
                   ('Prop_09_MarketProduceTable',37.3,-29.4,0),
                   ('Prop_04_HewnStone_Trough',41.3,-29.7,45),
                   ('Prop_07_ClosedBarrel',38.1,-28.3,0),
                   ('Prop_06_WaterBarrel',39.3,-30.3,0),
                   ('Prop_16_HorseHitchRail',36.5,-27.9,90)]:
    prop(name,x,y,h,'East gate service yard')
for x,y,h in [(8,-39,0),(14,-38,0),(-14,-32,0),(-38,-13,90),(20,-31,0)]:
    prop('Prop_16_HorseHitchRail',x,y,h,'Rear yards')
for x,y,h in [(-17,-25,0),(-26,-25,90),(30,-37,90),(-32,-39,0),(10,-38,0),(-38,-12,0)]:
    prop('Prop_07_ClosedBarrel',x,y,h,'Rear yards')
# Rear parcels are assigned to their own frontage, instead of indiscriminate
# grassy setbacks. Narrow yards take wood/barrel storage; broad ones take a
# planted 4m croft. Each line marks a defensible property edge without blocking
# any street. Keep one side open as an implicit doorway/side passage.
def yard(building):
    n=building['collection'];x,y,h=building['x'],building['y'],building['rotation_deg'];hi=A[n]['hi'];lo=A[n]['lo']
    if building['group'] in ('Cathedral close','North parish','West parish','Cathedral charity'):return
    width=max(2.0,hi[0]-lo[0]-.3)
    for depth in (4.7,3.8,3.0,2.1):
        behind=hi[1]+.28;xx=(hi[0]+lo[0])/2
        corners=[(xx-width/2,behind),(xx+width/2,behind),(xx+width/2,behind+depth),(xx-width/2,behind+depth)]
        f=[rounded(add((x,y),rotate(p,h))) for p in corners]
        if any(max(abs(p[0]),abs(p[1]))>48.5 for p in f) or any(overlaps(f,r['polygon'],.1) for r in ROADS):continue
        if any(overlaps(f,b['footprint_m'],.1) for b in INST):continue
        if any(overlaps(f,b['polygon'],.1) for b in PLOTS):continue
        PLOTS.append({'id':building['id']+' rear plot','building_id':building['id'],'polygon':f,'surface':'earth' if depth<3.8 else 'grass','kind':'burgage yard'})
        q=add((x,y),rotate((xx,behind+depth/2),h))
        planted=False
        if width>4.25 and depth>4.25 and building['group'] not in ('Market','South merchants','East merchants'):
            planted=bool(prop('Garden_Kitchen_Croft',*q,h,'Burgage crofts','garden'))
        if not planted:
            q1=add((x,y),rotate((xx-width*.22,behind+depth*.55),h))
            prop('Prop_15_StackedFirewood',*q1,h,'Rear yards')
            if width>4:
                q2=add((x,y),rotate((xx+width*.24,behind+depth*.55),h))
                prop('Prop_07_ClosedBarrel',*q2,h,'Rear yards')
        # Mostly timber wattle; prosperous plots may have a low masonry edge.
        fence='Prop_13_StoneBoundary_2m' if building['group'] in ('Market','West merchants','South merchants','East merchants') else 'Prop_11_WattleFence_2m'
        fw=A[fence]['hi'][0]-A[fence]['lo'][0]+.025
        count=min(4,int(width/fw))
        for i in range(count):
            px=xx-(count-1)*fw/2+i*fw
            p=add((x,y),rotate((px,behind+depth+.08),h))
            if near_road(p)>.35:prop(fence,*p,h,'Rear property boundary',clearance=.001)
        # One short side delineates the plot, opposite side left open for entry.
        if depth>3.5:
            p=add((x,y),rotate((xx-width/2,behind+depth*.56),h))
            if near_road(p)>.4:prop(fence,*p,h+90,'Rear property boundary')
        break
for b in list(STRUCT):yard(b)
# Low stone boundary along selected stretches of ecclesiastical precinct:
# intentional breaks west/east give pedestrians access around the cathedral.
for x in (9.35,40.5):
    for y in range(5,45,2):
        if y in (17,19,33,35):continue
        f=foot('Prop_13_StoneBoundary_2m',x,y,90)
        if all(not overlaps(f,r['polygon'],.15) for r in ROADS):
            prop('Prop_13_StoneBoundary_2m',x,y,90,'Cathedral close',clearance=.001)
for x,y,h in [(-48,-42,0),(48,32,0),(-46,41,0),(38,41,0),(-16,44,0),(37,5,0)]:
    q=foot('Garden_Apple_Orchard_Tree',x,y,h)
    if all(not overlaps(q,r['polygon'],.1) for r in ROADS):prop('Garden_Apple_Orchard_Tree',x,y,h,'Green close','garden')
# Human witness (discrete, noninteractive) along street sections, market and close;
# no number of people is implied by these visual scale markers.
for x,y,h in [(-27,-3,90),(-18,-4,45),(-6,-8,0),(0,-7,135),(0,2,90),(-8,5,45),
              (-.4,-35,0),(-3,-22,30),(19,-16,90),(42,-23,90),(-26,22,30),
              (-31,29,100),(-28,43,0),(-35,-24,90),(10,-3,90),(22,-2,0),
              (28,-3,180),(45,14,180),(33,-33,90),(-19,-29,90),(-36,7,0),
              (-11,17,90),(-4,29,45)]:
    prop('Reference_Human_175m',x,y,h,'Human scale references','human')

# Northern enclave closes the formerly open north gate. Keep the existing
# building/prop IDs stable; replace only the obsolete wall portions, add one
# physically joined short curtain beside the western drum, and stop the road
# before the closed castle entrance. The east, west and south gates remain open.
if 'Castle_North_Facade' in A:
    obsolete={'Stone_Postern_Gate_055','Stone_Curtain_Straight_098',
              'Stone_Curtain_Straight_099','Stone_Curtain_Short_100',
              'Stone_Curtain_Straight_101','Stone_Curtain_Straight_102'}
    old_count=len(INST)
    castle=fort('Castle_North_Facade',-28,53.55,0,'Northern castle')
    castle['id']='Castle_North_Facade_001'
    castle['gate_closed']=True
    castle['gate_approach_m']=[-28,48.5]
    connector=fort('Stone_Curtain_Short',-50.2,52,0,'Northern castle')
    connector['id']='Stone_Curtain_Short_Castle_Join'
    INST[:]=[i for i in INST if i['id'] not in obsolete]
    assert len(INST)==old_count-len(obsolete)+2
    # The geometry reserves the castle's entire conservative base. Pavement
    # extends only to its front, with an open, directly reachable forecourt.
    def clip_y(points,limit):
        out=[]
        for a,b in zip(points,points[1:]+points[:1]):
            if a[1]<=limit:out.append(a)
            if (a[1]<=limit)!=(b[1]<=limit):
                q=(limit-a[1])/(b[1]-a[1])
                out.append([round(a[0]+q*(b[0]-a[0]),4),limit])
        return out
    for r in ROADS:
        if r['id'].startswith('North gate street'):
            r['polygon']=clip_y(r['polygon'],49.05)
    ROADS[:]=[r for r in ROADS if len(r['polygon'])>=3]
    for path in PATHS:
        if path['id']=='North gate street':
            path['id']='Castle approach street'
            path['points']=path['points'][:-2]+[[-28,49.05]]
    # Provide an unobstructed processional approach visible from the actual
    # low-elevation game camera. Two houses formerly occupied this axis;
    # remove their obsolete yard and fence furnishings rather than leaving a
    # concealed doorway or losing other shop landmarks.
    remove_houses={'Urban_Flint_Rubble_House_016','Urban_Paris_Narrow_Shop_017'}
    remove_props={'Prop_15_StackedFirewood_147','Prop_11_WattleFence_2m_148',
                  'Prop_11_WattleFence_2m_149','Prop_11_WattleFence_2m_172',
                  'Prop_11_WattleFence_2m_173','Prop_11_WattleFence_2m_174'}
    INST[:]=[i for i in INST if i['id'] not in remove_houses|remove_props]
    STRUCT[:]=[i for i in STRUCT if i['id'] not in remove_houses]
    PLOTS[:]=[i for i in PLOTS if i['building_id'] not in remove_houses]
    # The taper joins the existing eastward street and broader open court.
    # This leaves 9.5 m of unblocked width directly before the 4m portal.
    poly('Castle processional avenue',[(-33.5,30.1),(-24.0,29.0),(-24.0,49.05),(-33.5,49.05)],'cobbles','square')
    poly('Castle forecourt',[(-33.5,43.5),(-24.0,43.5),(-24.0,49.05),(-33.5,49.05)],'setts','square')

# Replace the little charity house and adjacent non-service annex with a
# distinct enclosed cloister. Keep all original surviving instance IDs and
# commercial plots stable; trim only road parts covered by the new footprint.
CLOISTER_NAME='Cloister_Hospital_Orphanage'
if CLOISTER_NAME in A:
    remove={'Civic_Almshouse_and_Infirmary_003','Urban_Row_Annex_036'}
    INST[:]=[i for i in INST if i['id'] not in remove]
    STRUCT[:]=[i for i in STRUCT if i['id'] not in remove]
    PLOTS[:]=[i for i in PLOTS if i['building_id'] not in remove]
    cloister=instance(CLOISTER_NAME,-5,17.4,0,'Cathedral charity',strict=False)
    cloister['id']=CLOISTER_NAME+'_001'
    cloister['frontage_m']=[-7.39,cloister['frontage_m'][1]] # actual hospital entrance, west of orphanage
    lx=min(q[0] for q in cloister['footprint_m']);rx=max(q[0] for q in cloister['footprint_m'])
    sy=min(q[1] for q in cloister['footprint_m']);ny=max(q[1] for q in cloister['footprint_m'])
    # Four disjoint convex strips outside a conservative expanded rectangle.
    # Keeping polygon fragments rather than deleting entire older lanes avoids
    # disturbing the market, northern residential access and commercial streets.
    margin=.18;cliprect=(lx-margin,sy-margin,rx+margin,ny+margin)
    def clip_axis(poly,axis,limit,less):
        def keep(p):return p[axis]<=limit+1e-8 if less else p[axis]>=limit-1e-8
        out=[]
        for a,b in zip(poly,poly[1:]+poly[:1]):
            if keep(a):out.append(rounded(a))
            if keep(a)!=keep(b):
                t=(limit-a[axis])/(b[axis]-a[axis]);out.append(rounded([a[i]+t*(b[i]-a[i]) for i in range(2)]))
        cleaned=[]
        for p in out:
            if not cleaned or p!=cleaned[-1]:cleaned.append(p)
        if len(cleaned)>1 and cleaned[0]==cleaned[-1]:cleaned.pop()
        if len(cleaned)<3:return []
        area=abs(sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(cleaned,cleaned[1:]+cleaned[:1])))*.5
        return cleaned if area>1e-5 else []
    revised=[]
    x0,y0,x1,y1=cliprect
    exclusion=[(x0,y0),(x1,y0),(x1,y1),(x0,y1)]
    for r in ROADS:
        q=r['polygon']
        if not overlaps(q,exclusion):revised.append(r);continue
        middle=clip_axis(clip_axis(q,0,x0,False),0,x1,True)
        for label,p in [('west',clip_axis(q,0,x0,True)),('east',clip_axis(q,0,x1,False)),('south',clip_axis(middle,1,y0,True)),('north',clip_axis(middle,1,y1,False))]:
            if p:revised.append(dict(r,id=r['id']+':cloister-'+label,polygon=p))
    ROADS[:]=revised
    # Paved circuit, with a larger public forecourt south of the actual portal;
    # the north service lane stays south of existing North parish houses, and
    # the east lane retains separation from the cathedral's low boundary.
    def cloister_road(label,xa,ya,xb,yb,surface='cobbles'):
        if xa<xb and ya<yb:poly(label,[(xa,ya),(xb,ya),(xb,yb),(xa,yb)],surface,'square')
    cloister_road('Cloister front court',lx-.18,9.0,rx+.18,sy-.18,'setts')
    cloister_road('Cloister north service lane',lx-.18,ny+.18,6.65,25.9)
    cloister_road('Cloister west walkway',-16.7,9.4,lx-.18,25.9)
    cloister_road('Cloister east charity lane',rx+.18,10.5,8.25,25.9)
    for p in PATHS:
        if p['id']=='Chapel link lane':p['points']=[[8,8],[6.35,12],[6.35,24.7],[3,24.7]];p['width_m']=2.8
        elif p['id']=='North burgage lane':p['points'][-2]=[-15.0,24.7];p['points'][-1]=[3,24.7]
    cloister['frontage_road_gap_m']=round(near_road(cloister['frontage_m']),3)
    # Any historical witness inside the conservative building footprint has
    # become obsolete, but no ordinary architectural or gameplay props move.
    INST[:]=[i for i in INST if not(i['kind']=='human' and overlaps(i['footprint_m'],cloister['footprint_m']))]

# Selected diagonal frontages follow actual angled streets rather than random
# rotations. Reuse exact source assets and stable instance identities.
DIAGONALS={
 'Urban_Galleried_Inn_007':(9.242,-22.382,135,'East gate street marketward diagonal'),
 'Urban_Row_Annex_015':(38.171,-13.221,135,'Cathedral approach bend'),
 'Town_Hall_House_035':(-26.410,23.410,45,'North burgage lane diagonal fork'),
 'Urban_Row_Annex_042':(34.627,-43.687,135,'Store court diagonal approach'),
}
# Keep clipping convex pieces, not an extraneous straight rectangular grid.
def clip_halfplane(poly,a,b,inside):
    def d(p):return (b[0]-a[0])*(p[1]-a[1])-(b[1]-a[1])*(p[0]-a[0])
    def keep(p):return d(p)>=-1e-8 if inside else d(p)<=1e-8
    out=[]
    for p,q in zip(poly,poly[1:]+poly[:1]):
        if keep(p):out.append(rounded(p))
        if keep(p)!=keep(q):
            v=d(p);w=d(q);t=v/(v-w);out.append(rounded([p[i]+t*(q[i]-p[i]) for i in range(2)]))
    v=[]
    for p in out:
        if not v or p!=v[-1]:v.append(p)
    if len(v)>1 and v[0]==v[-1]:v.pop()
    area=abs(sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(v,v[1:]+v[:1])))*.5
    return v if len(v)>=3 and area>1e-5 else []
def subtract_convex(poly,obstacle):
    if not overlaps(poly,obstacle):return [poly]
    result=[];remaining=poly
    for a,b in zip(obstacle,obstacle[1:]+obstacle[:1]):
        if not remaining:break
        outside=clip_halfplane(remaining,a,b,False)
        if outside:result.append(outside)
        remaining=clip_halfplane(remaining,a,b,True)
    return result

def expanded_foot(b,margin):
    lo,hi=A[b['collection']]['lo'],A[b['collection']]['hi'];return [rounded(add((b['x'],b['y']),rotate(q,b['rotation_deg']))) for q in [(lo[0]-margin,lo[1]-margin),(hi[0]+margin,lo[1]-margin),(hi[0]+margin,hi[1]+margin),(lo[0]-margin,hi[1]+margin)]]
for b in STRUCT:
    if b['id'] not in DIAGONALS:continue
    x,y,h,reason=DIAGONALS[b['id']];oldplots=[p['polygon'] for p in PLOTS if p['building_id']==b['id']]
    # Rear yard fittings belonging to changed lots are retired; preserve all
    # other props, doors, shop identities, houses and street junctions.
    INST[:]=[r for r in INST if not(r['kind'] in ('prop','garden') and r['group'] in ('Rear yards','Rear property boundary','Burgage crofts') and any(overlaps(r['footprint_m'],p,.18) for p in oldplots))]
    PLOTS[:]=[p for p in PLOTS if p['building_id']!=b['id']]
    b.update(x=x,y=y,rotation_deg=h,footprint_m=foot(b['collection'],x,y,h),frontage_m=rounded(add((x,y),rotate((0,A[b['collection']]['lo'][1]),h))),diagonal_frontage_reason=reason)
    # Only the small road corners actually intersected by the rotated eave
    # footprint are locally trimmed. Original connected routes remain open.
    obstacle=expanded_foot(b,.16);revised=[]
    for r in ROADS:
        q=r['polygon'];pieces=subtract_convex(q,obstacle)
        if len(pieces)==1 and pieces[0]==q:revised.append(r)
        else:
            revised.extend(dict(r,id=r['id']+':angled:'+b['id']+':'+str(i),polygon=p) for i,p in enumerate(pieces))
    ROADS[:]=revised

# The former southern continuation of Stonemasons Lane is now the angled
# store court's frontage, not a fictional centerline through its footprint.
for path in PATHS:
    if path['id']=='Stonemasons Lane':path['points'][-1]=[33,-41.0]
# Small delivery lanes themselves are now cobbled: no building door opens
# onto an isolated earth/grass patch. Each building receives a measured
# frontage apron following its actual forward plane to an existing paved road.
for r in ROADS:
    if r['surface']=='earth':r['surface']='cobbles'
for p in PATHS:
    if p['surface']=='earth':p['surface']='cobbles'
FRONTAGES=[]
base_roads=list(ROADS)
for b in STRUCT:
    f=b['frontage_m'];h=math.radians(b['rotation_deg']);fwd=(math.sin(h),-math.cos(h));side=(math.cos(h),math.sin(h))
    hit=None
    for i in range(1,65):
        distance=i*.125;q=add(f,scale(fwd,distance))
        if any(inside(q,r['polygon']) for r in base_roads):hit=distance;break
    if hit is None:raise AssertionError(('no forward paved route',b['id'],f))
    # Broad threshold matching the actual façade; the central walkway is
    # protected from verge erosion, and at least a 1.4m-wide apron reaches road.
    width=min(A[b['collection']]['hi'][0]-A[b['collection']]['lo'][0]-.30,9.0)
    if b['collection']=='Cathedral_Gothic':width=23.8
    if b['collection']==CLOISTER_NAME:width=4.0
    half=max(.7,width*.5)
    corners=[add(add(f,scale(fwd,d)),scale(side,s)) for d,s in [(0.01,-half),(0.01,half),(hit+.5,half),(hit+.5,-half)]]
    # Keep every paved apron clear of other solid house footprints; clip the
    # rare neighboring corner without changing its coordinate or placement.
    pieces=[[rounded(p) for p in corners]]
    for other in STRUCT:
        if other['id']==b['id']:continue
        obs=expanded_foot(other,.03);pieces=[q for p in pieces for q in subtract_convex(p,obs)]
    for i,p in enumerate(pieces):poly('Frontage '+b['id']+':'+str(i),p,'cobbles','frontage')
    # Conservative footprint includes the projecting roof eaves. Extend the
    # actual pavement under the eave up to the real wall/step, so no thin
    # dirt gap survives between visible doorway and connected street. These
    # threshold strips intentionally overlap ONLY their own footprint.
    back=-min(.85,(A[b['collection']]['hi'][1]-A[b['collection']]['lo'][1])*.18)
    threshold=[rounded(add(add(f,scale(fwd,d)),scale(side,s))) for d,s in [(back,-half),(.05,-half),(.05,half),(back,half)]]
    poly('Door threshold '+b['id'],threshold,'cobbles','threshold');ROADS[-1]['threshold_for']=b['id']
    protect_half=min(half,.72)
    center=[rounded(add(add(f,scale(fwd,d)),scale(side,s))) for d,s in [(back,-protect_half),(back,protect_half),(hit+.4,protect_half),(hit+.4,-protect_half)]]
    FRONTAGES.append({'building_id':b['id'],'frontage_m':f,'forward_m':rounded(fwd),'road_distance_m':round(hit,3),'protected_polygon':center})
    b['frontage_road_gap_m']=.01

# Wells distributed between public neighborhood/service nodes, not random
# scatter. Retain the original market and west-artisan wells; add public
# northern, eastern close and store quarter wells on dedicated aprons.
WELL_SITES=[('Prop_02_MasonryWell_Windlass',-5.8,43.8,0,'North parish public well'),('Prop_01_MasonryWell_Open',42.75,12,0,'Cathedral close public well'),('Prop_02_MasonryWell_Windlass',40.0,-37.4,90,'Store quarter public well'),('Prop_01_MasonryWell_Open',-34.4,34.4,0,'North burgage public well')]
for key,x,y,h,group in WELL_SITES:
    w=prop(key,x,y,h,group,clearance=.25)
    if not w:raise AssertionError(('well overlaps existing property',key,x,y))
    w['id']=key+'_'+group.split()[0].lower()+'_'+str(round(x))+'_'+str(round(y))
    # A small paved octagonal work apron around the well, cut clear of house
    # footprints. Existing road is near each chosen public site.
    circle=[rounded((x+1.6*math.cos(t*math.tau/8),y+1.45*math.sin(t*math.tau/8))) for t in range(8)]
    pieces=[circle]
    for b in STRUCT:pieces=[q for p in pieces for q in subtract_convex(p,expanded_foot(b,.05))]
    for i,p in enumerate(pieces):poly(group+' apron '+str(i),p,'cobbles','well court')

# Stone-lined drains along major paved street margins. Exact 2m modules in
# the linked Blender source and a continuous native pigment channel in game;
# matching low stone slabs bridge the gutter at foot routes and door approaches.
DRAINAGE=[
 {'id':'West gate south drain','a':[-48,-6.0],'b':[-18,-6.0],'bridges':[[-43.9,-6.0],[-36,-6.0],[-25,-6.0]]},
 {'id':'West gate north drain','a':[-48,-2.0],'b':[-18,-2.0],'bridges':[[-43.9,-2.0],[-36,-2.0],[-30.9,-2.0]]},
 {'id':'South high street west drain','a':[-2.2,-48],'b':[-2.2,-34],'bridges':[[-2.2,-40.5],[-2.2,-36.4]]},
 {'id':'South high street east drain','a':[2.2,-48],'b':[2.2,-34],'bridges':[[2.2,-40.8],[2.2,-36.5]]},
 {'id':'Copper Lane southern drain','a':[-36.8,-26],'b':[-36.8,-6],'bridges':[[-36.8,-24.8],[-36.8,-19],[-36.8,-10]]},
 {'id':'Copper Lane northern west drain','a':[-37,-2],'b':[-37,16],'bridges':[[-37,5],[-37,11.1],[-37,15]]},
 {'id':'Copper Lane northern east drain','a':[-35,-2],'b':[-35,16],'bridges':[[-35,4],[-35,10.9],[-35,15]]},
 {'id':'Castle avenue east drain','a':[-24.8,32],'b':[-24.8,48],'bridges':[[-24.8,35],[-24.8,44.5],[-24.8,47]]},
]
if 'Drain_Gutter_2m' in A:
    for path in DRAINAGE:
        a,b=path['a'],path['b'];d=unit(sub(b,a));L=length(sub(b,a));h=round(math.degrees(math.atan2(d[1],d[0])))%360
        path.update(width_m=.60,inner_width_m=.40,heading_deg=h,length_m=round(L,3))
        for k in range(round(L/2)):
            pos=add(a,scale(d,2*k+1));r=instance('Drain_Gutter_2m',*pos,h,'Street drainage','drainage',strict=False);r['drainage_path']=path['id']
        for pt in path['bridges']:
            r=instance('Drain_Stone_Footbridge',*pt,h,'Street drainage','drainage',strict=False);r['drainage_path']=path['id']
else:DRAINAGE=[]

# Clear path witness graph: exact junction points with gate endpoints plus
# expected cart path and precinct entries. Connectivity checked on raster mask.
ENTRIES={'south gate':[0,-49],'west gate':[-49,-4],'east gate':[49,-25],
         'castle gate':[-28,48.5],'market centre':[-4,-3],
         'cathedral forecourt':[24,-5],'parish lane':[-10,24],
         'west artisans':[-35,-29],'east store lane':[33,-34],'east close':[45,23]}
if CLOISTER_NAME in A:ENTRIES['cloister gate']=[-7.39,round(sy-.75,3)]
manifest={'schema':'knightgame-settlement-layout-v1','units':'metres','up':'+Z','asset_front':'-Y','origin_m':[0,0,0],
          'extent_m':[-56,-56,56,60],'wall_bounds_m':[-52,-52,52,52],
          'ground':{'default':'earth','polygons':[
           {'id':'Town ground','surface':'earth','polygon':[[-56,-56],[56,-56],[56,60],[-56,60]]},
           {'id':'Cathedral green close','surface':'grass','polygon':[[8,-.4],[42,-.4],[42,46.5],[8,46.5]]},
           {'id':'North croft green','surface':'grass','polygon':[[-48,32],[-31,32],[-31,48],[-48,48]]},
           {'id':'Parish green','surface':'grass','polygon':[[-26,31],[1,31],[1,48],[-26,48]]},
           {'id':'South workshops yards','surface':'earth','polygon':[[-49,-49],[49,-49],[49,-34],[-49,-34]]}
          ]+PLOTS},'burgage_plots':PLOTS,'street_paths':PATHS,'road_polygons':ROADS,'frontage_aprons':FRONTAGES,'drainage_paths':DRAINAGE,'entries_m':ENTRIES,'instances':INST}
# Footprints are explicit, not sprite extents. Structural overlaps allowed only
# in documented fortress joins (gate/tower/curtain). All source art unscaled.
manifest['statistics']={'buildings':len(STRUCT),'fortifications':sum(x['kind']=='fortification' for x in INST),
 'props':sum(x['kind']=='prop' for x in INST),'gardens':sum(x['kind']=='garden' for x in INST),
 'human_references':sum(x['kind']=='human' for x in INST),'unique_asset_types':len(set(x['collection'] for x in INST)), 'burgage_yards':len(PLOTS),
 'drainage_instances':sum(x['kind']=='drainage' for x in INST),'placeholder_instances':sum(x['placeholder'] for x in INST)}
out=HERE/'Town Layout.json';out.write_text(json.dumps(manifest,indent=2)+'\n')
print(json.dumps(manifest['statistics'],indent=2))
