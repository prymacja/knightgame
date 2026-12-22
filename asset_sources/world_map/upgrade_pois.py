"""Upgrade the editable Łódzkie-inspired prototype to a fortified town and ruined monastery."""
from pathlib import Path
import math, json, random
import numpy as np
from scipy import ndimage as ndi
from PIL import Image,ImageDraw
from material_tools import spline
BASE=Path(__file__).resolve().parent
ROOT=BASE.parents[1]/"abbey4"/"art"/"world_map"
src=BASE/'baseline_map.json'
if not src.exists():src.write_text((ROOT/'map.json').read_text())
m=json.loads(src.read_text());W,H=m['native_size'];rng=random.Random(58275)
def read(n):return np.array(Image.open(ROOT/'data'/f'{n}.png'))>127
minor=read('minor_river');major=read('major_river');lake=read('lake');domain=read('territory')
water=minor|ndi.binary_dilation(major,iterations=1)|lake
dwater=ndi.distance_transform_edt(~water)
# All entrances connect to a small ring around the central castle;
# no road runs straight through the keep.
by={p['name']:p for p in m['paths']}
by['northwest-central']['points']=by['northwest-central']['points'][:-2]+[[566,493]]
by['northeast-central']['points']=by['northeast-central']['points'][:-2]+[[595,499]]
by['west-central']['points']=by['west-central']['points'][:-2]+[[543,540]]
by['central-east']['points']=[[594,522],[609,515]]+by['central-east']['points'][2:]
by['central-south']['points']=[[568,550]]+by['central-south']['points'][1:]
ring=[[566,493],[590,500],[596,521],[589,541],[568,550],[546,542],[538,521],[545,501]]
m['paths'].append({'name':'central-town-ring','material':'cobble_road','width':6,'points':ring,'closed':True})
# Town enclosure: irregular fortified polygon with actual road entrances.
walls=np.array([[511,471],[550,456],[604,455],[637,479],[650,526],[632,567],[590,594],[537,590],[501,560],[490,513]],float)
wm=Image.new('L',(W,H));ImageDraw.Draw(wm).polygon([tuple(p) for p in walls],fill=255);town=np.array(wm)>127;insidewall=ndi.distance_transform_edt(town)
def curve(p):return spline(p['points'],p.get('closed',False),steps=14)
def det(a,b):return float(a[0]*b[1]-a[1]*b[0])
def intersection(a,b,c,d):
 u=b-a;v=d-c;z=det(u,v)
 if abs(z)<1e-8:return None
 ab=det(c-a,v)/z;cd=det(c-a,u)/z
 if -1e-8<=ab<=1+1e-8 and -1e-8<=cd<=1+1e-8:return a+u*ab,cd
 return None
def angle(v):return math.degrees(math.atan2(float(v[1]),float(v[0])))
def canonical_angle(a):return (a+90)%180-90
gates=[]
for route in [p for p in m['paths'] if 'central' in p['name'] and 'ring' not in p['name']]:
 pts=curve(route)
 for i,(c,d) in enumerate(zip(walls,np.roll(walls,-1,axis=0))):
  for a,b in zip(pts[:-1],pts[1:]):
   z=intersection(a,b,c,d)
   if z is None:continue
   p,t=z
   if any(np.linalg.norm(p-np.array(g['position']))<11 for g in gates):continue
   gates.append({'position':[round(float(p[0]),2),round(float(p[1]),2)],'edge':i,'edge_fraction':float(t),'angle':canonical_angle(angle(d-c)),'route':route['name']})
print('Gates',len(gates),gates)
assert len(gates)==5, 'Expected one gate per central arterial road'
# Remove houses, village props, and trees in town footprint or monastery site.
props=[]
for p in m['props']:
 x,y=p['position'];k=p['kind']
 if p.get('settlement') in ('central','southeast') or k=='knight':continue
 if insidewall[y,x]>0:continue
 if math.hypot(x-940,y-830)<57:continue
 props.append(p)
# Render footprint constraints at native scale using editable paths.
roadim=Image.new('L',(W,H));rd=ImageDraw.Draw(roadim)
for p in m['paths']:rd.line([tuple(a) for a in curve(p)],fill=255,width=1)
roads=np.array(roadim)>127;droad=ndi.distance_transform_edt(~roads)
m['town']={'name':'central','center':[568,521],'wall_polygon':walls.astype(int).tolist(),'gates':gates,'castle':[568,533],'road_ring':'central-town-ring'}
# Fortified boundary uses overlapping 16-native-pixel-modular walls, corner towers and gates.
def addprop(k,pos,**kw):
 props.append({'kind':k,'position':[round(float(pos[0]),2),round(float(pos[1]),2)],**kw})
for i,(a,b) in enumerate(zip(walls,np.roll(walls,-1,axis=0))):
 v=b-a;length=np.linalg.norm(v);d=v/length;theta=canonical_angle(angle(v))
 exclude=[(max(0,g['edge_fraction']*length-8.5),min(length,g['edge_fraction']*length+8.5)) for g in gates if g['edge']==i]
 intervals=[];low=0.
 for l,r in sorted(exclude):
  if l>low:intervals.append((low,l))
  low=max(low,r)
 if low<length:intervals.append((low,length))
 for lo,hi in intervals:
  if hi-lo<4:continue
  # Center samples leave no more than 14 px between adjacent 16px strips.
  n=max(1,math.ceil((hi-lo)/13.8))
  for j in range(n):
   center=lo+(j+.5)*(hi-lo)/n;z=a+d*center
   if abs(theta)>50:
    kind='wall_vertical';rot=theta-90 if theta>=0 else theta+90
   else:kind='wall_horizontal';rot=theta
   addprop(kind,z,anchor='center',angle=round(rot,2),settlement='central',role='fortification')
 addprop('tower_round' if i%2==0 else 'tower_square',a,anchor='center',angle=0,settlement='central',role='fortification')
for g in gates:
 addprop('gatehouse',g['position'],anchor='center',angle=round(g['angle'],2),settlement='central',role='gate',route=g['route'])
addprop('castle',[568,533],settlement='central',role='castle')
# Two-storey houses in the ring outside the central fortress, inside the wall.
candidates=[]
for k in range(6000):
 ang=rng.random()*math.tau;r=rng.uniform(29,60);x=round(568+math.cos(ang)*r);y=round(521+math.sin(ang)*r+7)
 if not(insidewall[y,x]>10 and insidewall[y-8,x]>9 and insidewall[y-15,x]>5):continue
 if min(dwater[y,x],dwater[y-8,x],dwater[y-14,x])<5:continue
 if min(droad[y,x],droad[y-8,x])<6:continue
 if math.hypot(x-568,y-526)<28:continue
 if any(math.hypot(x-g['position'][0],y-7-g['position'][1])<16 for g in gates):continue
 candidates.append((abs(r-42)+rng.random()*9,x,y))
candidates.sort();houses=[]
for _,x,y in candidates:
 if any(abs(x-a)<15 and abs(y-b)<17 for a,b in houses):continue
 houses.append((x,y));addprop('house_two_story',[x,y],settlement='central')
 if len(houses)>=18:break
print('Town houses',len(houses));assert len(houses)>=11
# A few town square/small civic props, within bounds.
for kind in ['well','direction_sign']:
 for _ in range(3000):
  a=rng.random()*math.tau;r=rng.uniform(24,46);x=round(568+math.cos(a)*r);y=round(521+math.sin(a)*r)
  if insidewall[y,x]>9 and dwater[y,x]>6 and droad[y,x] in range(4,12) and not any(abs(x-a)<11 and abs(y-b)<12 for a,b in houses):
   addprop(kind,[x,y],settlement='central');break
# Rare townhouses in every remaining village (one upgrade, same footprint order).
for v in m['villages']:
 if v['name'] in ('central','southeast'):continue
 h=[p for p in props if p.get('settlement')==v['name'] and p['kind']=='house']
 if h:
  c=np.array(v['center']);sel=min(h,key=lambda p:np.linalg.norm(np.array(p['position'])-c));sel['kind']='house_two_story'
# Southeast village is now a monastery site, roads lead to its entrance
# area and crossroad; original houses/well/sign were removed.
cx,cy=940,830
# Shift the monastery to a dry clearing just off the road junction.
possible=[]
for y in range(cy-24,cy+35):
 for x in range(cx-31,cx+32):
  if not domain[y,x] or y<25:continue
  # footprint rectangle of 28x25 pixels: avoid routes and water.
  rect=(slice(y-24,y+1),slice(x-14,x+15))
  wet=water[rect].sum();road=roads[rect].sum()
  if wet or road>4:continue
  score=math.hypot(x-cx,y-12-cy)*.8+abs(droad[y,x]-10)*.45
  possible.append((score,x,y))
_,mx,my=min(possible)
addprop('ruined_monastery',[mx,my],settlement='southeast',role='monastery')
m['monastery']={'name':'southeast','center':[cx,cy],'ruin':[mx,my],'entrance_crossroads':[cx,cy]}
used=[(mx,my,16)]
for kind,count,radius in [('broken_wall',4,8),('broken_pillar',4,5),('rubble',8,5),('dead_tree',6,7),('oak',3,8),('fir',3,7)]:
 for j in range(count):
  for trial in range(1500):
   ang=rng.random()*math.tau;r=rng.uniform(15,48 if kind in ('dead_tree','oak','fir') else 40)
   x=round(mx+math.cos(ang)*r);y=round(my-9+math.sin(ang)*r)
   if not domain[y,x] or dwater[y,x]<4 or droad[y,x]<6:continue
   if any(math.hypot(x-a,y-b)<radius+rr-3 for a,b,rr in used):continue
   used.append((x,y,radius));addprop(kind,[x,y],settlement='southeast');break
# Move the scale-reference knight to the western road just outside the gate.
west=next(g for g in gates if g['route']=='west-central')
route=by['west-central'];pts=curve(route)
p=np.array(west['position']); ds=np.linalg.norm(pts-p,axis=1)
idx=int(np.argmin(ds));pre=pts[max(0,idx-5)];d=pre-p
if np.linalg.norm(d)>0:pre=p+d/np.linalg.norm(d)*18
addprop('knight',pre)
# Update the semantic point-of-interest records.
for v in m['villages']:
 if v['name']=='central':v.update({'kind':'walled_town','houses':len(houses),'castle':m['town']['castle'],'gates':len(gates)})
 elif v['name']=='southeast':v.update({'kind':'ruined_monastery','houses':0,'ruin':m['monastery']['ruin']})
 else:v.update({'kind':'village','two_story_houses':sum(p['kind']=='house_two_story' and p.get('settlement')==v['name'] for p in props)})
# Bridge generation: sample continuous road curves densely, then detect
# all wet runs. Bridge center is the midpoint between dry approaches.
def dense(points,step=.45):
 out=[points[0]]
 for a,b in zip(points[:-1],points[1:]):
  n=max(1,int(math.ceil(np.linalg.norm(b-a)/step)))
  out.extend(a+(b-a)*t/n for t in range(1,n+1))
 return np.array(out)
def runs(mask,gap=5):
 ids=np.flatnonzero(mask)
 if len(ids)==0:return []
 groups=np.split(ids,np.flatnonzero(np.diff(ids)>gap)+1)
 return [(int(a[0]),int(a[-1])) for a in groups]
bridges=[];cross_events=[]
for route in m['paths']:
 pts=dense(curve(route));ix=np.clip(np.rint(pts[:,0]).astype(int),0,W-1);iy=np.clip(np.rint(pts[:,1]).astype(int),0,H-1)
 wet=water[iy,ix]&~lake[iy,ix]
 # Merge brief gaps in fragmented ink lines, but retain distinct crossings.
 for lo,hi in runs(wet,7):
  # A route may touch the wet mask, but if the full core touches
  # water it gets a bridge. A one sample touch is conservatively handled.
  j0=max(0,lo-6);j1=min(len(pts)-1,hi+6)
  mid=(pts[lo]+pts[hi])/2;u=pts[j1]-pts[j0];norm=np.linalg.norm(u)
  if norm<.1:continue
  u=u/norm;theta=canonical_angle(angle(u))
  span=float(np.linalg.norm(pts[hi]-pts[lo])+5.0)
  kind='stone_bridge' if route['material']=='cobble_road' else 'wooden_bridge'
  existing=next((x for x in bridges if np.linalg.norm(np.array(x['position'])-mid)<7 and abs(((x['angle']-theta+90)%180)-90)<40),None)
  if existing:
   existing['routes'].append(route['name']);existing['span']=max(existing['span'],round(span,2))
   existing['crossing_events']+=1
   if kind=='stone_bridge':existing['kind']=kind
  else:
   bridges.append({'id':f'bridge_{len(bridges)+1:03d}','kind':kind,'position':[round(float(mid[0]),2),round(float(mid[1]),2)],'angle':round(theta,2),'span':round(span,2),'routes':[route['name']],'anchor':'center','crossing_events':1})
  cross_events.append((route['name'],mid.tolist(),span))
# Multiple co-aligned deck modules only on exceptionally long wet runs.
# No image enlargement: native bridge pixels remain 1:1, and each
# crossing retains one logical record even when it needs multiple parts.
for b in bridges:
 maxlen=18 if b['kind']=='stone_bridge' else 14
 span=b['span'];n=max(1,math.ceil(max(span-maxlen,0)/(maxlen-3))+1)
 if n>1:
  u=np.array([math.cos(math.radians(b['angle'])),math.sin(math.radians(b['angle']))])
  step=(span-maxlen)/(n-1)
  b['parts']=[[round(float(v),2) for v in np.array(b['position'])+u*((i-(n-1)/2)*step)] for i in range(n)]
 else:b['parts']=[b['position']]
m['bridges']=bridges;m['props']=props
print('Bridges',len(bridges),'events',len(cross_events),'stone',sum(b['kind']=='stone_bridge' for b in bridges),'wood',sum(b['kind']=='wooden_bridge' for b in bridges),'max span',max(b['span'] for b in bridges),'multi_span',[(b['id'],b['span'],len(b['parts']),b['routes']) for b in bridges if len(b['parts'])>1])
assert sum(b['crossing_events'] for b in bridges)==len(cross_events)
assert all(b['kind']=='stone_bridge' for b in bridges if any(next(p for p in m['paths'] if p['name']==r)['material']=='cobble_road' for r in b['routes']))
assert not (roads&lake).any(), 'Road unexpectedly overlaps a lake'
(ROOT/'map.json').write_text(json.dumps(m,indent=2)+'\n')
