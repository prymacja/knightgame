"""Dense paved town and native eight-heading bridge variants.
Apply after upgrade_pois.py, without changing outside settlements or route geography.
"""
from pathlib import Path
import math,json,random
import numpy as np
from scipy import ndimage as ndi
from PIL import Image,ImageDraw
from material_tools import spline
BASE=Path(__file__).resolve().parent
ROOT=BASE.parents[1]/'abbey4'/'art'/'world_map'
m=json.loads((ROOT/'map.json').read_text());W,H=m['native_size'];rng=random.Random(11282)
def mask(n):return np.array(Image.open(ROOT/'data'/f'{n}.png'))>127
water=mask('minor_river')|ndi.binary_dilation(mask('major_river'),iterations=1)|mask('lake')
wi=np.array(m['town']['wall_polygon'])
town=Image.new('L',(W,H));ImageDraw.Draw(town).polygon([tuple(x) for x in wi],fill=255);town=np.array(town)>127
inside=ndi.distance_transform_edt(town)
road=Image.new('L',(W,H));d=ImageDraw.Draw(road)
for r in m['paths']:
    pts=spline(r['points'],r.get('closed',False),steps=14)
    d.line([tuple(a) for a in pts],fill=255,width=max(1,r['width']))
road=np.array(road)>127;droad=ndi.distance_transform_edt(~road)
# Restrict packing to the actual town bounds to keep repeated search quick.
xmin,ymin=np.floor(wi.min(axis=0)).astype(int);xmax,ymax=np.ceil(wi.max(axis=0)).astype(int)+1
safe=(inside>=4)&~water
# Reserve a narrow strip at every primary street, ring, and gate.
reserved=road|ndi.binary_dilation(road,iterations=1)|~safe
props=[p for p in m['props'] if not (p.get('settlement')=='central' and p['kind'] in ('house_two_story','house','cathedral','well','direction_sign'))]
def add(k,x,y,**kw):
 props.append({'kind':k,'position':[int(x),int(y)],'settlement':'central',**kw})
def rect(k,x,y):
    z=Image.open(ROOT/'props'/f'{k}.png');b=z.getbbox();ox=int(x-z.width//2);oy=int(y-z.height+1)
    return ox+b[0],oy+b[1],ox+b[2],oy+b[3]
def reserve(k,x,y,gap=1):
    a,b,c,d=rect(k,x,y);reserved[b-gap:d+gap,a-gap:c+gap]=True
# Keep the central keep at its existing ground anchor, now at 36 native px.
castle=next(p for p in props if p['kind']=='castle')
reserve('castle',*castle['position'],gap=2)
# A prominent secondary landmark adjacent to an arm of the ring, behind
# the gateway. Exact visible bbox must stay inside the walls and off streets.
candidates=[]
for y in range(ymin+10,ymax-5):
 for x in range(xmin+8,xmax-8):
    a,b,c,d=rect('cathedral',x,y)
    if a<0 or b<0 or c>W or d>H:continue
    if reserved[b:d,a:c].any():continue
    r=math.hypot(x-568,y-14-521)
    if r<24:continue
    # Prefer the north-eastern quarter but choose a truly unoccupied site.
    score=math.hypot(x-603,y-493)*.8+abs(droad[y,x]-6)*.5
    candidates.append((score,x,y))
if not candidates:raise RuntimeError('No valid cathedral placement')
_,cx,cy=min(candidates)
add('cathedral',cx,cy,role='cathedral')
reserve('cathedral',cx,cy,gap=2)
# Compact medieval blocks, with a one-texel minimum shared space instead
# of a loose village-style radius around each structure. Active streets
# stay visible; adjacent houses can abut but never overlap opaque bounds.
# Allow roof overhang in the depth-sorted map drawing, but never stack
# physical lot footprints. Buildings lean closely together as in a town.
Hh=10;Hw=13
landmark=np.zeros_like(town)
for k,x,y in [('castle',*castle['position']),('cathedral',cx,cy)]:
    a,b,c,d=rect(k,x,y);landmark[b-1:d+1,a-1:c+1]=True
visual_block=~(inside>=2)|landmark|water
valid=np.zeros((ymax-ymin,xmax-xmin),bool)
for yy in range(ymin+18,ymax-1):
 for xx in range(xmin+8,xmax-8):
    a,b,c,d=rect('house_two_story',xx,yy)
    # A roof may edge over a lane, but not swallow a major street.
    if visual_block[b:d,a:c].any() or road[b:d,a:c].sum()>36:continue
    top=yy-(Hh+1);left=xx-Hw//2
    if ymin<=top<ymax and xmin<=left<xmax:valid[top-ymin,left-xmin]=True
def place_run(order_y,order_x,stagger):
    blocked=reserved[ymin:ymax,xmin:xmax].copy();positions=[]
    h,w=blocked.shape
    while True:
      a=np.pad(blocked.astype(np.int32),((1,0),(1,0))).cumsum(0).cumsum(1)
      hh=Hh+1;ww=Hw+1
      count=a[hh:,ww:]-a[:-hh,ww:]-a[hh:,:-ww]+a[:-hh,:-ww]
      ys,xs=np.where((count==0)&valid[:h-hh+1,:w-ww+1])
      if len(xs)==0:break
      candidates=[]
      for y,x in zip(ys,xs):
        y1=max(0,y-3);x1=max(0,x-3);y2=min(h,y+hh+3);x2=min(w,x+ww+3)
        contact=int(blocked[y1:y2,x1:x2].sum())
        key=contact+0.12*(order_y*y+order_x*x)+0.4*math.cos((y+stagger)*math.pi/6)
        candidates.append(key)
      i=int(np.argmax(candidates));y,x=int(ys[i]),int(xs[i]);blocked[y:y+hh,x:x+ww]=True
      positions.append((x+xmin+Hw//2,y+ymin+hh))
    return positions
trials=[place_run(oy,ox,s) for oy,ox,s in [(1,1,0),(-1,1,3),(1,-1,6),(-1,-1,9)]]
houses=max(trials,key=lambda p:(len(p),-sum(droad[y,x] for x,y in p)))
print('cathedral',cx,cy,'packed t/h',[(len(x)) for x in trials],'selected',len(houses))
assert len(houses)>=26
for x,y in houses:
 add('house_two_story',x,y);reserve('house_two_story',x,y,0)
m['town']['house_ground_footprint_native']=[13,10]
# A well immediately outside the castle front where space allows;
# do not sacrifice one of the compact residential plots.
for kind in ['well','direction_sign']:
 c=[]
 for y in range(500,554):
  for x in range(542,593):
   a,b,z,d=rect(kind,x,y)
   if inside[y,x]>5 and not reserved[b:d,a:z].any():
    c.append((math.hypot(x-568,y-540),x,y))
 if c:
  _,x,y=min(c);add(kind,x,y,role='civic');reserve(kind,x,y,1)
m['town']['cathedral']=[cx,cy];m['town']['ground_material']='cobblestone';m['town']['house_count']=len(houses)
for v in m['villages']:
 if v['name']=='central':v['houses']=len(houses);v['cathedral']=[cx,cy];v['ground_material']='cobblestone'
m['props']=props
# Direction mapping: eight actual source drawings, choose nearest full
# road tangent heading. The original angle remains geometric metadata.
HEADING=['e','se','s','sw','w','nw','n','ne']
paths={r['name']:r for r in m['paths']}
def sample_curve(r):
 return spline(r['points'],r.get('closed',False),steps=20)
usage={'stone_bridge':[0]*8,'wooden_bridge':[0]*8}
for b in m['bridges']:
 preferred=next((paths[n] for n in b['routes'] if paths[n]['material']=='cobble_road'),paths[b['routes'][0]])
 pts=sample_curve(preferred);p=np.array(b['position'],dtype=float)
 # nearest segment projection finds travel vector at crossing rather
 # than relying on undirected canonical angle.
 a=pts[:-1];v=pts[1:]-a;den=(v*v).sum(axis=1);ok=den>1e-8
 t=np.clip(((p-a)*v).sum(axis=1)/np.maximum(den,1e-8),0,1)
 dist=((a+t[:,None]*v-p)**2).sum(axis=1);dist[~ok]=np.inf;j=int(np.argmin(dist))
 tang=v[j];ang=math.degrees(math.atan2(tang[1],tang[0]));hi=round(ang/45)%8
 # A bridge is bidirectional: opposite drawn views share the same
 # optimal deck axis. Alternate equivalent views to avoid visual repetition.
 opposite=(hi+4)%8
 counts=usage[b['kind']]
 if counts[hi]>counts[opposite]:hi=opposite
 counts[hi]+=1;heading=HEADING[hi]
 b['heading']=heading;b['heading_angle']=hi*45;b['sprite']=b['kind']+'_'+heading
 # Align multi-span modules with the selected drawn deck axis. A single
 # module remains centered over the detected water run.
 count=len(b['parts']);phi=math.radians(hi*45);u=np.array([math.cos(phi),math.sin(phi)])
 if count>1:
  step=(b['span']-(18 if b['kind']=='stone_bridge' else 14))/(count-1)
  b['parts']=[[round(float(q),2) for q in p+u*((i-(count-1)/2)*step)] for i in range(count)]
 else:b['parts']=[b['position']]
(ROOT/'map.json').write_text(json.dumps(m,indent=2)+'\n')
print('Headings',[(h,sum(b['heading']==h for b in m['bridges'])) for h in HEADING])
