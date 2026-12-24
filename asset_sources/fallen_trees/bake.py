#!/usr/bin/env python3
"""Native eight-heading fallen-tree mesh raster. No sampled or rotated sprite pixels."""
import argparse, json, math, random, hashlib
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw

ROOT=Path(__file__).resolve().parents[2]
ART=ROOT/'abbey4/art/wilderness_props'
# Length, radius, crookedness, bark ramp base, exposed sapwood, rot,
# circumferential groove weight, horizontal lenticels, moss, brackets.
SPECIES=[
 ('Birch',49,3.8,2.4,(150,139,112),(185,158,105),(64,53,40),0.25,1.0,False,False),
 ('Dead ash',52,5.1,4.2,(98,83,65),(143,113,74),(51,42,33),1.0,0.0,False,False),
 ('Fir',66,4.7,1.5,(96,73,53),(154,119,76),(54,42,32),1.3,0.0,False,False),
 ('Oak I',62,7.3,4.2,(109,88,60),(156,122,75),(54,43,32),1.6,0.0,True,True),
 ('Willow',54,5.5,5.0,(107,94,58),(170,140,91),(57,49,26),1.3,0.0,True,False),
 ('Beech',53,5.0,1.8,(123,113,92),(166,129,88),(59,52,40),0.35,0.0,False,True),
 ('Chestnut',60,6.1,3.7,(95,82,63),(169,131,82),(59,45,33),1.5,0.0,False,False),
 ('Hornbeam',46,4.6,2.0,(121,110,85),(163,140,94),(62,51,36),0.9,0.0,False,False),
 ('Linden',52,5.6,2.4,(120,102,64),(168,137,89),(70,53,32),1.1,0.0,True,False),
 ('Oak II',64,7.0,3.6,(100,84,66),(153,118,78),(53,44,32),1.5,0.0,False,True),
]
W,H,AX,AY=112,112,56,66
TAU=math.tau
BARK,WOOD,HOLLOW,MOSS,FUNGUS=range(5)
LIGHT=np.array([-.44,-.38,.82]); LIGHT/=np.linalg.norm(LIGHT)
PALETTE=[
 [(94,104,54),(113,113,58),(71,84,45)], # moss
 [(149,108,66),(117,76,45),(92,58,37)], # bracket
]
def norm(a):
 return np.asarray(a,dtype=float)/max(1e-10,np.linalg.norm(a))
def tri_normal(a,b,c): return norm(np.cross(np.asarray(b)-a,np.asarray(c)-a))
class Mesh:
 def __init__(self): self.tris=[]
 def tri(self,a,b,c,material,variant=0):
  if np.linalg.norm(np.cross(np.asarray(b)-a,np.asarray(c)-a))>.005:
   self.tris.append((np.array([a,b,c],float),material,variant))
 def quad(self,a,b,c,d,material,variant=0):
  self.tri(a,b,c,material,variant);self.tri(a,c,d,material,variant)
 def tube(self,centers,rs,N,rng,*,hollow=True,ragged=1.0,species=0):
  """Asymmetric bark ridges, taper and ragged annular broken ends.
     ring basis ordered around axis; caps are facing out of tube."""
  centers=np.asarray(centers,float); rs=np.asarray(rs,float)
  axes=[norm(centers[min(k+1,len(centers)-1)]-centers[max(0,k-1)]) for k in range(len(centers))]
  phase=rng.random()*TAU
  grooves=np.array([rng.uniform(.88,1.12) for _ in range(N)])
  outer=[]; inner=[]
  for k,(center,r,axis) in enumerate(zip(centers,rs,axes)):
   side=norm(np.cross([0,0,1],axis)) if abs(axis[2])<.95 else norm(np.cross([0,1,0],axis))
   up=norm(np.cross(axis,side))
   ring=[]; ir=[]
   for j in range(N):
    angle=j*TAU/N+phase
    vec=side*math.cos(angle)+up*math.sin(angle)
    rr=r*grooves[j]*rng.uniform(.93,1.07)
    jitter=0.
    if k in (0,len(centers)-1):
     # irregular break grain projects along the axis, preserving open hole
     jitter=(rng.uniform(-1.1,1.8)+(1.65 if j%7==2 else 0))*ragged
     if k==0:jitter=-jitter
    p=center+vec*rr+axis*jitter;p[2]=max(.03,p[2])
    q=center+vec*rr*((.70 if rs[0]>5 else .63)+(.055 if (j+k)%3 else -.025))+axis*(jitter*.72);q[2]=max(.12,q[2])
    ring.append(p);ir.append(q)
   outer.append(ring);inner.append(ir)
  # Rot also splits the upper bark at one or both broken ends. Vary
  # length of the split per sector, so the opening is splintered, not a cut
  # rectangular hatch. The annular inner wall remains genuinely 3D.
  gaps=set()
  if hollow and species in (1,3,4,6,9):
   for j in range(N):
    angle=(j+.5)*TAU/N+phase
    if math.sin(angle)>.52:
     steps=1+(1 if math.sin(angle)>.86 else 0)+(1 if (j+species)%4==0 else 0)
     for k in range(steps):gaps.add((k,j))
    if species in (4,9) and math.sin(angle)>.82:
     gaps.add((len(outer)-2,j))
  for k in range(len(outer)-1):
   for j in range(N):
    n=(j+1)%N
    if (k,j) in gaps:continue
    self.quad(outer[k][j],outer[k][n],outer[k+1][n],outer[k+1][j],BARK,j)
    if hollow:
     self.quad(inner[k][n],inner[k][j],inner[k+1][j],inner[k+1][n],HOLLOW,j)
     # Exposed wood fills the thickness along all four cut borders.
     if (k,(j-1)%N) in gaps:
      self.quad(outer[k][j],outer[k+1][j],inner[k+1][j],inner[k][j],WOOD,j)
     if (k,n) in gaps:
      self.quad(outer[k][n],inner[k][n],inner[k+1][n],outer[k+1][n],WOOD,j)
     if (k-1,j) in gaps:
      self.quad(outer[k][j],inner[k][j],inner[k][n],outer[k][n],WOOD,j)
     if (k+1,j) in gaps:
      self.quad(outer[k+1][n],inner[k+1][n],inner[k+1][j],outer[k+1][j],WOOD,j)
  for end,k in ((-1,0),(1,len(outer)-1)):
   for j in range(N):
    n=(j+1)%N
    if (0 if end<0 else len(outer)-2,j) in gaps:continue
    a,b,c,d=outer[k][j],inner[k][j],inner[k][n],outer[k][n]
    if hollow:
     if end<0:self.quad(a,b,c,d,WOOD,j)
     else:self.quad(d,c,b,a,WOOD,j)
    else:
     a,b=outer[k][j],outer[k][n];cc=centers[k].copy()
     # irregular notch darkness on some branch tips, never black outlines
     if end<0:self.tri(b,a,cc,WOOD,j)
     else:self.tri(a,b,cc,WOOD,j)
  return outer
 def patch(self,center,rx,ry,rz,rng,material,variant=0,N=8):
  """Low irregular mound or shelf, with closed triangulated surfaces."""
  c=np.array(center,float)
  ring=[]
  for j in range(N):
   a=j*TAU/N
   r=rng.uniform(.78,1.18)
   ring.append(c+np.array([rx*math.cos(a)*r,ry*math.sin(a)*r,0.0]))
  top=c+np.array([0,0,rz]); bottom=c+np.array([0,0,-rz*.35])
  for j in range(N):
   n=(j+1)%N;self.tri(ring[j],ring[n],top,material,variant+j%3)
   self.tri(ring[n],ring[j],bottom,material,variant)
def model(i):
 name,L,R,crook,bark,wood,rot,groove,lenticel,moss,fung=SPECIES[i]
 rng=random.Random(63120+i*117)
 m=Mesh(); n=12
 xs=np.linspace(-L*.5,L*.5,n)
 ys=[]; zs=[]; rs=[]
 for k,x in enumerate(xs):
  t=k/(n-1)
  r=R*(1.12-.49*t)*(1+.045*math.sin(t*9.1+i))
  y=crook*(math.sin(t*3.4+i*.7)-math.sin(1.7+i*.7))
  z=r*(.91+.1*math.sin(t*8.3+i))+(.65*math.sin(t*math.pi) if i in (0,3,4,9) else 0.)
  ys.append(y);zs.append(z);rs.append(r)
 cs=np.column_stack([xs,ys,zs]); rs=np.array(rs)
 m.tube(cs,rs,16,rng,hollow=True,ragged=1.3 if i in (1,3,6,9) else 1.0,species=i)
 caps=[]
 # Only trunk and thick branches block motion; capsule centerline covers jagged trunk naturally.
 for a,b in [(0,3),(3,7),(7,11)]:
  caps.append([*cs[a,:2],*cs[b,:2],float(min(rs[a:b+1])*.86)])
 # Large fallen branches with naturally grounded or angled snapped ends.
 branchspec={
 0:[(4,1,-1,9,.48),(7,-1,1,11,.52)],
 1:[(3,1,-1,12,.64),(7,-1,1,13,.58),(9,1,1,9,.43)],
 2:[(2,-1,-1,8,.35),(4,1,-1,11,.44),(6,-1,-1,11,.39),(8,1,1,10,.4),(10,-1,1,6,.35)],
 3:[(3,1,-1,13,.62),(6,-1,1,17,.6),(9,1,1,11,.5)],
 4:[(2,-1,-1,10,.55),(7,1,1,16,.55),(9,-1,1,11,.48)],
 5:[(4,-1,1,11,.59),(8,1,1,12,.49)],
 6:[(3,1,-1,12,.55),(5,-1,1,14,.62),(9,-1,1,10,.42)],
 7:[(3,-1,-1,8,.48),(7,1,1,10,.52)],
 8:[(3,1,1,10,.56),(7,-1,-1,14,.49)],
 9:[(3,-1,1,16,.58),(6,1,1,15,.61),(9,-1,1,10,.43)]
 }[i]
 for bi,(k,side,along,length,ratio) in enumerate(branchspec):
  rr=rs[k]*ratio
  base=cs[k]+np.array([0.,side*rs[k]*.32,rs[k]*.0])
  mid=base+np.array([along*length*.4,side*length*.52,rr*.6])
  # Some branches rest in the dirt; a few snapped limbs point up.
  tip=base+np.array([along*length*.62,side*length*.82,0.])
  tip[2]=rr*.85 if bi%2==0 else rs[k]*1.5+rr*.45
  end2=mid*.44+tip*.56;end2[2]=max(rr*.65,end2[2])
  m.tube([base,mid,end2,tip],[rr,rr*.84,rr*.62,rr*.46],10,rng,hollow=False,ragged=.75)
  if rr>=2.4 and tip[2]<3.2:
   caps.append([*base[:2],*tip[:2],max(1.1,rr*.65)])
  # Bark shards and branches with snapped smaller forks attached to substantial limb.
  if rr>2.65 and (i+bi)%2==0:
   p=end2.copy(); p[2]+=rr*.18
   q=p+np.array([along*4.5,-side*1.6,rr*1.65])
   m.tube([p,q],[rr*.48,rr*.30],7,rng,hollow=False,ragged=.5)
 # Short jagged peeled root spikes join the main rim, not floating debris.
 for j in range(3 if R>5.5 else 2):
  side=(-1)**j;rr=R*(.31+j*.035)
  p=cs[0]+np.array([2,side*R*.55,-R*.13])
  q=p+np.array([-R*rng.uniform(.7,1.12),side*R*.82,0]);q[2]=rr*.8
  m.tube([p,(p+q)*.5,q],[rr,rr*.78,rr*.38],8,rng,hollow=False,ragged=.7)
 if moss:
  for k in (2,3,5,7,8,10):
   if (k+i)%3==0: continue
   cx,cy,cz=cs[k];r=rs[k]
   side=rng.choice([-1,1])
   for _ in range(3):
    off=rng.uniform(-.72,.72)*r
    p=[cx+rng.uniform(-2.2,2.2),cy+off,cz+math.sqrt(max(.05,r*r-off*off))*.95]
    m.patch(p,rng.uniform(2.0,3.7),rng.uniform(1.1,2.2),rng.uniform(.35,.8),rng,MOSS,rng.randrange(3),7)
 if fung:
  for k in (3,6,7):
   cx,cy,cz=cs[k];r=rs[k]
   side=-1 if k==6 else 1
   for n in range(2 if k==7 else 1):
    p=[cx+n*1.4,cy+side*r*.78,cz+r*(.50+n*.18)]
    m.patch(p,2.1-n*.3,1.65-n*.25,.62,rng,FUNGUS,n,9)
 # Adjust whole mesh to actual ground, ensuring contact samples at z=.03
 return m,caps

def material_color(i,mat,var,point,normal,shade,px,py):
 name,L,R,crook,bark,wood,rot,groove,lenticel,moss,fung=SPECIES[i]
 x,y,z=point
 # Stable texture aligned to bark's axis. Longitudinal channeling, interrupted ridges.
 wave=math.sin(y*2.9+z*2.3+math.sin(x*.26)*1.75+math.sin(x*.85+y*.48)*.7+i*.67)
 wave2=math.sin(y*5.2-z*4.2+x*.53+1.6*i)
 hashgrain=math.sin((math.floor(x*1.1)*12.9898+math.floor(y*1.5)*78.233+math.floor(z*1.5)*37.719+i)*1.9)
 if mat==BARK:
  base=np.array(bark,float);tex=1.+(.085*wave+.045*wave2)*groove+.045*hashgrain
  if groove>.8 and wave<-.72: tex-=.14*groove
  if lenticel and (math.sin(x*2.35+math.sin(y*.34+z*.55)*1.8)>.93 or math.sin(x*.69+z*1.6+y*.72)<-.95):
   tex*=.49 if (int(abs(y+z)*1.3)%3)!=0 else .7
  if i==0 and math.sin(x*.69+z*.35)>0.88: tex*=.82
 elif mat==WOOD:
  base=np.array(wood,float);tex=1.+.11*wave2+.06*hashgrain
  if math.sin(z*1.42+y*.9+x*.48)<-.63: tex*=.77
 elif mat==HOLLOW:
  base=np.array(rot,float);tex=.83+.12*wave+.05*hashgrain;shade=.66+shade*.34
 elif mat==MOSS:
  base=np.array(PALETTE[0][var%3],float);tex=1+.13*hashgrain
 else:
  base=np.array(PALETTE[1][var%3],float);tex=1+.10*wave2
 # Ordered two-by-two gentle clustered transition, never alpha dithering.
 dither=((0,2),(3,1))[py%2][px%2]
 values=base*tex*shade
 return np.clip(np.round((values+(dither-1.5)*1.4)/6)*6,0,255).astype(np.uint8)

def render(mesh,i,h):
 theta=h*math.pi/4;c,s=math.cos(theta),math.sin(theta)
 rot=np.array([[c,-s,0],[s,c,0],[0,0,1]])
 depth=np.full((H,W),-1e10);color=np.zeros((H,W,4),dtype=np.uint8);spec=np.zeros_like(color)
 for v,mat,var in mesh.tris:
  q=v@rot.T
  xy=np.column_stack([AX+q[:,0],AY+q[:,1]-q[:,2]])
  # outward normals supplied by triangle ring winding
  n=tri_normal(*q)
  shade=.53+max(0.,np.dot(n,LIGHT))*.64
  minx=max(0,math.floor(min(xy[:,0])));maxx=min(W-1,math.ceil(max(xy[:,0])))
  miny=max(0,math.floor(min(xy[:,1])));maxy=min(H-1,math.ceil(max(xy[:,1])))
  a,b,d=xy;den=(b[1]-d[1])*(a[0]-d[0])+(d[0]-b[0])*(a[1]-d[1])
  if abs(den)<1e-8:continue
  for py in range(miny,maxy+1):
   for px in range(minx,maxx+1):
    xx,yy=px+.5,py+.5
    u=((b[1]-d[1])*(xx-d[0])+(d[0]-b[0])*(yy-d[1]))/den
    w=((d[1]-a[1])*(xx-d[0])+(a[0]-d[0])*(yy-d[1]))/den
    t=1-u-w
    if min(u,w,t)<-1e-7:continue
    pt=u*q[0]+w*q[1]+t*q[2]; dep=pt[1]+pt[2]
    if dep<=depth[py,px]:continue
    depth[py,px]=dep
    p=u*v[0]+w*v[1]+t*v[2]
    color[py,px,:3]=material_color(i,mat,var,p,n,shade,px,py)
    color[py,px,3]=255
    spec[py,px]=[round(128+max(-.35,min(.35,n[0]*.37))*255),round(128+max(-.35,min(.35,(n[1]-n[2])*.23))*255),round(min(127,max(0,pt[2]*2))/128*255),255]
 return color,spec

def shadows(mesh):
 """Native lattice, sampled surface interpolation <= native pitch."""
 pts=set()
 for v,mat,var in mesh.tris:
  n=max(1,math.ceil(max(np.linalg.norm(v[a]-v[b]) for a,b in [(0,1),(1,2),(2,0)])/.81))
  for j in range(n+1):
   for k in range(n-j+1):
    p=(v[0]*j+v[1]*k+v[2]*(n-j-k))/n
    pts.add(tuple(round(float(x)) for x in p))
 return sorted(pts)

def largest_component(mask):
 seen=set(); comps=[]
 for y,x in zip(*np.where(mask)):
  p=(int(y),int(x))
  if p in seen: continue
  seen.add(p);stack=[p];component=[]
  while stack:
   a,b=stack.pop();component.append((a,b))
   for dy,dx in [(-1,-1),(-1,0),(-1,1),(0,-1),(0,1),(1,-1),(1,0),(1,1)]:
    q=a+dy,b+dx
    if 0<=q[0]<H and 0<=q[1]<W and mask[q] and q not in seen:
     seen.add(q);stack.append(q)
  comps.append(component)
 return sorted(comps,key=len,reverse=True)

def bake():
 ART.mkdir(exist_ok=True,parents=True)
 audit=[]; models=[]
 for i,sp in enumerate(SPECIES):
  mesh,caps=model(i);models.append(mesh)
  images=[];maps=[]; sizes=[]
  for h in range(8):
   color,spec=render(mesh,i,h)
   # Remove only silhouette-isolated subpixel raster artifacts; actual mesh
   # intersects at all branches and fungi. This is pixel-grid cleanup, not
   # decoration or arbitrary perimeter erosion.
   comps=largest_component(color[:,:,3]>0)
   for comp in comps[1:]:
    assert len(comp)<=5,(i,h,len(comp))
    for y,x in comp: color[y,x]=0;spec[y,x]=0
   assert np.array_equal(color[:,:,3],spec[:,:,3])
   ys,xs=np.where(color[:,:,3]);assert min(xs)>=2 and max(xs)<W-2 and min(ys)>=2 and max(ys)<H-2,(i,h)
   assert len(largest_component(color[:,:,3]>0))==1
   sizes.append([int(min(xs)),int(min(ys)),int(max(xs)),int(max(ys))])
   images.append(color);maps.append(spec)
  assert len({hashlib.sha256(a.tobytes()).digest() for a in images})==8
  image=Image.fromarray(np.concatenate(images,axis=1)); image.save(ART/f'fallen_{i}.png')
  Image.fromarray(np.concatenate(maps,axis=1)).save(ART/f'fallen_{i}_spec.png')
  shadow=shadows(mesh)
  assert min(z for x,y,z in shadow)<=.5
  meta=dict(cell=[W,H],anchor=[AX,AY],directions=8,capsules=[[round(float(x),3) for x in c] for c in caps],shadow_points=shadow,height=round(max(v[:,2].max() for v,_,_ in mesh.tris),3))
  (ART/f'fallen_{i}.json').write_text(json.dumps(meta,separators=(',',':'))+'\n')
  audit.append(dict(index=i,species=sp[0],poses=8,bounds=sizes,shadow_points=len(shadow),height=meta['height'],capsules=len(caps)))
  print(sp[0],len(shadow),meta['height'],flush=True)
 (Path(__file__).parent/'audit.json').write_text(json.dumps(audit,indent=2)+'\n')
 return models

def contact(path, scale=2):
 # Equal ground pivots and native integer pitch, no frame-size fitting.
 sheet=Image.new('RGB',(8*W*scale,10*(H+11)*scale),(92,94,64));draw=ImageDraw.Draw(sheet)
 for i,sp in enumerate(SPECIES):
  atlas=Image.open(ART/f'fallen_{i}.png')
  for h in range(8):
   cell=atlas.crop((h*W,0,(h+1)*W,H)).resize((W*scale,H*scale),Image.Resampling.NEAREST)
   x=h*W*scale;y=i*(H+11)*scale
   sheet.paste(cell,(x,y),cell)
   draw.text((x+4,y+H*scale),f'{sp[0]}  {["E","SE","S","SW","W","NW","N","NE"][h]}',fill=(223,219,192))
 sheet.save(path)

def export_blender_data(path):
 result=[]
 for i,sp in enumerate(SPECIES):
  m,caps=model(i)
  result.append(dict(name=sp[0],colors=[sp[4],sp[5],sp[6],PALETTE[0][0],PALETTE[1][0]],triangles=[[v.tolist(),mat,var] for v,mat,var in m.tris]))
 path.write_text(json.dumps(result,separators=(',',':')))

if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--contact',type=Path);p.add_argument('--mesh-json',type=Path);p.add_argument('--skip-bake',action='store_true'); a=p.parse_args()
 if not a.skip_bake:bake()
 if a.contact:contact(a.contact)
 if a.mesh_json:export_blender_data(a.mesh_json)
