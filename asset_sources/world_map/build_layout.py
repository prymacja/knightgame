"""Generate editable medieval road network and placements from the classified geography."""
from pathlib import Path
import math, heapq, random, json
from PIL import Image,ImageDraw
from scipy import ndimage as ndi
import numpy as np
from material_tools import spline, noise
BASE=Path(__file__).resolve().parent
ROOT=BASE.parents[1]/"abbey4"/"art"/"world_map"
def read(n):return np.array(Image.open(ROOT/'data'/f'{n}.png'))
land=read('terrain_ids');domain=read('territory')>127
minor=read('minor_river')>0;major=read('major_river')>0;lake=read('lake')>0
water=minor|major|lake
H,W=land.shape;Y,X=np.indices((H,W),dtype='int64')
dwater=ndi.distance_transform_edt(~water);dedge=ndi.distance_transform_edt(domain)
dlake=ndi.distance_transform_edt(~lake)
rng=random.Random(92187)
def sourcepoint(x,y):return round(24+1.152*x),round(24+1.152*y)
targets={
 'northwest':(354,244),'northeast':(701,268),'west':(224,545),
 'central':(477,426),'east':(816,426),'south':(480,725),'southeast':(793,700)
}
villages={}
for name,(a,b) in targets.items():
 x,y=sourcepoint(a,b);r=40
 yy,xx=np.mgrid[max(0,y-r):min(H,y+r+1),max(0,x-r):min(W,x+r+1)]
 shift=np.hypot(xx-x,yy-y)
 terrain=land[yy,xx]
 # Settlement at grass/field or an opening in regular forest; not in a lake.
 score=np.minimum(dwater[yy,xx],28)*.65+np.minimum(dedge[yy,xx],35)*.12-shift*.45
 score+=np.where(terrain==3,5,np.where(terrain==4,3,np.where(terrain==2,0,-12)))
 score=np.where(domain[yy,xx]&(dwater[yy,xx]>=9)&(dedge[yy,xx]>=25),score,-1e9)
 k=np.argmax(score);villages[name]=[int(xx.ravel()[k]),int(yy.ravel()[k])]
print('Villages',villages)
# Coarse route graph; biased toward grass/soil and away from dense forest,
# lake interiors and river-following arcs. The final curve is independently
# smoothed/warped and rasterized at native pitch.
STEP=6;gy,gx=np.mgrid[0:H:STEP,0:W:STEP];gh,gw=gx.shape
base=np.choose(land,[10.,1.95,1.30,1.,1.18])
nearwater=np.where(dwater<3,2.4,np.where(dwater<6,.65,0))
cost=base+nearwater+np.where(major,8.,0)+np.where(minor,3.,0)
cost+=.25*noise(X,Y,50,873)
cost+=np.where(dedge<7,3,0)
cost=np.where(domain&(dlake>=5),cost,10000000.)
grid=cost[gy,gx]
neighbors=[(1,0,1),(-1,0,1),(0,1,1),(0,-1,1),(1,1,math.sqrt(2)),(1,-1,math.sqrt(2)),(-1,1,math.sqrt(2)),(-1,-1,math.sqrt(2))]
def node(pos):
 x,y=pos;nx,ny=round(x/STEP),round(y/STEP)
 # snap only to an actual in-domain node near the prescribed junction
 opts=[(math.hypot(dx,dy),nx+dx,ny+dy) for dy in range(-2,3) for dx in range(-2,3) if 0<=nx+dx<gw and 0<=ny+dy<gh and grid[ny+dy,nx+dx]<1000]
 if not opts:raise ValueError(pos)
 _,nx,ny=min(opts);return nx,ny
def astar(start,end):
 a=node(start);b=node(end);q=[(0.,0.,a)];dist={a:0.};prev={}
 while q:
  _,g,p=heapq.heappop(q)
  if g!=dist.get(p):continue
  if p==b:break
  x,y=p
  for dx,dy,k in neighbors:
   nx,ny=x+dx,y+dy
   if not(0<=nx<gw and 0<=ny<gh) or grid[ny,nx]>=1000:continue
   n=(nx,ny);ng=g+k*(grid[y,x]+grid[ny,nx])/2
   if ng<dist.get(n,1e20):
    dist[n]=ng;prev[n]=p;heapq.heappush(q,(ng+math.hypot(nx-b[0],ny-b[1]),ng,n))
 if b not in dist:raise RuntimeError('No route')
 result=[b]
 while result[-1]!=a:result.append(prev[result[-1]])
 result.reverse()
 return np.asarray([start]+[[x*STEP,y*STEP] for x,y in result]+[end],dtype=float)
def rdp(a,e):
 if len(a)<=2:return a
 u=a[-1]-a[0];den=np.dot(u,u)
 if den<1e-8:return np.array([a[0],a[-1]])
 c=np.clip((a-a[0])@u/den,0,1);d=np.linalg.norm(a-(a[0]+c[:,None]*u),axis=1);i=np.argmax(d)
 if d[i]<=e:return np.array([a[0],a[-1]])
 return np.vstack([rdp(a[:i+1],e)[:-1],rdp(a[i:],e)])
def organic(points,seed):
 # Reduce grid staircase vertices, then provide gentle off-axis controls for
 # longer stretches rather than a rectangular navigation look.
 rr=random.Random(seed);p=rdp(points,4.5);out=[p[0]]
 for a,b in zip(p[:-1],p[1:]):
  d=b-a;l=np.linalg.norm(d)
  if l<.5:continue
  k=max(1,math.ceil(l/43));norm=np.array([-d[1],d[0]])/l
  for i in range(1,k):
   t=i/k;v=a+d*t+norm*rr.uniform(-13,13)
   x,y=np.round(v).astype(int)
   if 0<=x<W and 0<=y<H and domain[y,x] and dlake[y,x]>5:out.append(v)
   else:out.append(a+d*t)
  out.append(b)
 return np.round(np.array(out),1).tolist()
# Explicit road graph: central hub + second ring; local forest paths.
connections=[
 ('northwest','central','cobble_road'),('northeast','central','cobble_road'),
 ('west','central','cobble_road'),('central','east','cobble_road'),
 ('central','south','cobble_road'),('south','southeast','cobble_road'),
 ('east','southeast','cobble_road'),('west','northwest','dirt_path'),
 ('northwest','northeast','dirt_path'),('northeast','east','dirt_path'),
 ('west','south','dirt_path')]
# Add short dead-end tracks to the edges of regional settlements (no
# straight artificial borders/exits). All settlements have >=3 branches.
satellite={'west_track':sourcepoint(148,710),'south_track':sourcepoint(440,850),'southeast_track':sourcepoint(855,609),'north_track':sourcepoint(500,109),'forest_track':sourcepoint(692,117)}
for k,v in satellite.items():
 if not domain[v[1],v[0]]:raise ValueError((k,v))
connections += [('west','west_track','dirt_path'),('south','south_track','dirt_path'),('southeast','southeast_track','dirt_path'),('northwest','north_track','dirt_path'),('north_track','forest_track','dirt_path'),('forest_track','northeast','dirt_path')]
coords={**villages,**satellite};paths=[]
for i,(a,b,m) in enumerate(connections):
 points=organic(astar(coords[a],coords[b]),333+i*19)
 paths.append({'name':f'{a}-{b}','material':m,'width':9 if m=='cobble_road' else 6,'points':points})
 print(i,a,b,len(points))
# Centerlines for clearance and crossing audit; no baked road image needed
# by the final renderer, which rasterizes the editable splines itself.
def centerline(paths):
 im=Image.new('L',(W,H));d=ImageDraw.Draw(im)
 for p in paths:
  pts=spline(p['points'],False,steps=12);d.line([tuple(a) for a in pts],fill=255,width=1)
 return np.array(im)>127
roads=centerline(paths);droad=ndi.distance_transform_edt(~roads)
# Find actual water-crossings so the renderer can use a shallow ford
# where a road crosses a stream, and not pretend it is a bridge asset.
cross=roads&water&~lake
cross=ndi.binary_dilation(cross,iterations=3)&water
cl,num=ndi.label(cross,structure=np.ones((3,3)));crossings=[]
for i in range(1,num+1):
 ys,xs=np.where(cl==i)
 if len(xs)==0:continue
 crossings.append([round(float(xs.mean()),1),round(float(ys.mean()),1)])
# Populate village houses near road sides; put each building on a clearing
# and not on a road core, a lake/stream or another house.
props=[];occupied=[];settlements=[]
for name,(cx,cy) in villages.items():
 target=12 if name=='central' else (10 if name in ('west','east','south') else 8)
 can=[]
 for k in range(1800):
  angle=rng.random()*math.tau;r=rng.uniform(10,48)
  x=round(cx+math.cos(angle)*r);y=round(cy+math.sin(angle)*r)
  if not(10<x<W-10 and 10<y<H-10 and domain[y,x] and dedge[y,x]>9 and dwater[y,x]>10 and 9<=droad[y,x]<=25):continue
  # Sprite sits above foot; don't let its upper edge straddle a river/road.
  if dwater[y-7,x]<7 or droad[y-7,x]<5:continue
  can.append((abs(r-27)+rng.random()*12,x,y))
 can.sort();chosen=[]
 for _,x,y in can:
  if any(math.hypot(x-a,y-b)<15 for a,b in occupied):continue
  occupied.append((x,y));chosen.append([x,y]);props.append({'kind':'house','position':[x,y],'settlement':name})
  if len(chosen)>=target:break
 # Well and sign, close to the crossroad but away from house feet.
 for kind in ['well','direction_sign']:
  candidates=[]
  for k in range(350):
   ang=rng.random()*math.tau;r=rng.uniform(5,27)
   x=round(cx+math.cos(ang)*r);y=round(cy+math.sin(ang)*r)
   if not(4<x<W-4 and 4<y<H-4 and domain[y,x] and dwater[y,x]>8 and 5<=droad[y,x]<=17):continue
   if any(math.hypot(x-a,y-b)<12 for a,b in occupied):continue
   candidates.append((r,x,y))
  if candidates:
   _,x,y=min(candidates);occupied.append((x,y));props.append({'kind':kind,'position':[x,y],'settlement':name})
 settlements.append({'name':name,'center':[cx,cy],'houses':len(chosen),'branches':sum(name in (a,b) for a,b,m in connections)})
# Tree densities respond directly to the reference's two green values.
# Jittered placement; dense canopy clusters often overlap, open woods don't.
forest_occupied=[]
for cls,spacing,chance in [(1,9,.98),(2,18,.90)]:
 for y0 in range(20,H-20,spacing):
  for x0 in range(20,W-20,spacing):
   x=x0+rng.randint(-spacing//3,spacing//3);y=y0+rng.randint(-spacing//3,spacing//3)
   if land[y,x]!=cls or not domain[y,x] or dedge[y,x]<5 or dwater[y,x]<(3 if cls==1 else 4) or droad[y,x]<8 or rng.random()>chance:continue
   if any(math.hypot(x-cx,y-cy)<58 for cx,cy in villages.values()):continue
   if any(math.hypot(x-a,y-b)<(6 if cls==1 else 10) for a,b in forest_occupied):continue
   forest_occupied.append((x,y))
   kind=rng.choices(['oak','fir','dead_tree'],[.60,.36,.04])[0]
   props.append({'kind':kind,'position':[x,y],'forest':'dense' if cls==1 else 'regular'})
# A few deadwood props for the forests; rare roadside stone.
wood=[o for o in props if o.get('forest')=='regular']
for o in rng.sample(wood,min(12,len(wood))):
 x,y=o['position'];x+=12
 if 0<=x<W and domain[y,x] and dwater[y,x]>7 and droad[y,x]>9:props.append({'kind':'fallen_tree','position':[x,y]})
# The existing knight on the central road, slightly away from the village.
cx,cy=villages['central'];p=next(p for p in paths if p['name']=='west-central')
pts=spline(p['points'],False,steps=12);idx=np.argmin(np.abs(np.linalg.norm(pts-np.array([cx,cy]),axis=1)-55))
x,y=map(int,pts[idx]);props.append({'kind':'knight','position':[x,y]})
layout={'seed':9042,'native_size':[W,H],'grid_cell':24,'native_pixel_world_units':2,
        'terrain_id_legend':{'1':'dense forest','2':'regular forest','3':'grassland','4':'wheat fields'},
        'villages':settlements,'paths':paths,'road_crossings':crossings,'props':props,
        'source':'Łódzkie mapa fizyczna, Aotearoa (Wikimedia Commons, CC BY-SA 3.0); fantasy reinterpretation'}
(BASE/'baseline_map.json').write_text(json.dumps(layout,indent=2)+'\n')
print('Settlements',settlements,'trees',sum('forest' in o for o in props),'crossings',len(crossings))
# diagnostic map with road centerlines (non-final pixels)
im=Image.open(BASE/'previews'/'lodzkie-classification.png').convert('RGB');d=ImageDraw.Draw(im)
for p in paths:
 d.line([tuple(x) for x in spline(p['points'],False)],fill='#402f25' if p['material']=='cobble_road' else '#aa7749',width=4 if p['material']=='cobble_road' else 2)
for n,(x,y) in villages.items():d.ellipse((x-8,y-8,x+8,y+8),fill='#c66d43',outline='#fff4bf');d.text((x+10,y-8),n,fill='#eee5bb')
im.save(BASE/'previews'/'lodzkie-network-diagnostic.png')
