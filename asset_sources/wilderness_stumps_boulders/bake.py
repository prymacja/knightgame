"""Reproducible native orthographic wilderness meshes and raster bake.
Run: python asset_sources/wilderness_stumps_boulders/bake.py
Optional: blender -b --python asset_sources/wilderness_stumps_boulders/bake.py -- --blend
"""
from pathlib import Path
import math, json, random, sys
import numpy as np
if "--blend" not in sys.argv:
 from PIL import Image, ImageDraw

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'abbey4/art/wilderness_props'
SRC=Path(__file__).resolve().parent
TAU=math.tau
LIGHT=np.array([-.44,-.32,.84]); LIGHT/=np.linalg.norm(LIGHT)
PALETTES={
 'oak':(91,74,52),'birch':(115,108,87),'ash':(99,83,60),'willow':(91,83,52),'pine':(88,65,47),
 'cut':(145,119,78),'sap':(128,104,72),'heart':(108,83,53),'split':(94,71,45),'hollow':(61,49,34),
 'moss':(75,88,49),'fungus':(136,103,63),'fungus_dark':(95,72,49),
 'granite':(103,105,90),'slate':(79,86,80),'limestone':(121,117,95),'ironstone':(97,84,66),
 'vein':(128,121,99),'lichen':(97,108,61)
}
class Mesh:
 def __init__(self,name,seed): self.name=name; self.r=random.Random(seed); self.faces=[]; self.caps=[]
 def tri(self,a,b,c,mat,tone=0):
  a,b,c=map(lambda p:np.asarray(p,float),(a,b,c))
  if np.linalg.norm(np.cross(b-a,c-a))>.0001:self.faces.append((a,b,c,mat,tone))
 def quad(self,a,b,c,d,mat,tone=0):
  self.tri(a,b,c,mat,tone); self.tri(a,c,d,mat,tone)
 def strip(self,l,u,mats,tones=None):
  for i in range(len(l)):
   j=(i+1)%len(l); m=mats[i] if isinstance(mats,list) else mats; t=tones[i] if tones else 0
   self.quad(l[i],l[j],u[j],u[i],m,t)
 def ring(self,n,rad,z,profile,phase=0,aspect=1,center=(0,0),heights=None):
  return [(center[0]+math.cos(phase+i*TAU/n)*rad*profile[i],center[1]+math.sin(phase+i*TAU/n)*rad*profile[i]*aspect,z+(heights[i] if heights else 0)) for i in range(n)]
 def root(self,a,length,width,height,base,material):
  # Irregular tapered buttress, low flattened contact wedge.
  u=np.array([math.cos(a),math.sin(a)]); v=np.array([-u[1],u[0]])
  rings=[]
  for dist,w,h in [(base*.58,width,height),(base*.99,width*.86,height*.62),(length*.83,width*.53,height*.25),(length,width*.12,.25)]:
   c=u*dist
   rings.append([(*tuple(c-v*w),0),(*tuple(c-v*w*.55),h*.6),(*tuple(c),h),(*tuple(c+v*w*.55),h*.55),(*tuple(c+v*w),0)])
  for i in range(len(rings)-1):
   for j in range(4):self.quad(rings[i][j],rings[i+1][j],rings[i+1][j+1],rings[i][j+1],material,(-.02 if j in (0,3) else .035))
   self.quad(rings[i][0],rings[i][4],rings[i+1][4],rings[i+1][0],material,-.12)
  for j in range(4): self.tri(rings[-1][j],(*tuple(u*(length+.3)),0),rings[-1][j+1],material,-.04)
  self.caps.append([round(u[0]*base*.72,2),round(u[1]*base*.72,2),round(u[0]*length*.89,2),round(u[1]*length*.89,2),round(width*.54,2)])
 def bark(self,pts,base,mat):
  # Modelled bark grooves: alternating ridges on a ragged circumferential strip.
  for j in range(len(pts)-1):
   n=len(pts[j])
   for i in range(n):
    k=(i+1)%n; tone=[-.11,.07,.00,.11,-.06,.02][i%6]+self.r.uniform(-.045,.045)
    self.quad(pts[j][i],pts[j][k],pts[j+1][k],pts[j+1][i],mat,tone)
 def fungus(self,a,r,z,sz,material='fungus'):
  u=np.array([math.cos(a),math.sin(a)]);v=np.array([-u[1],u[0]])
  # Shelf grows into trunk, outward rounded fan and thin underside.
  center=u*(r-.65); top=[]; bottom=[]
  for i in range(7):
   t=-math.pi/2+i*math.pi/6; p=center+u*(math.cos(t)*sz)+v*(math.sin(t)*sz*.85)
   top.append((*p,z+(.3*math.cos(t))));bottom.append((*p,z-.8))
  for i in range(6):
   self.tri((*center,z+.2),top[i],top[i+1],material,.025)
   self.quad(top[i],bottom[i],bottom[i+1],top[i+1],'fungus_dark',0)

def stump(i,mat,radius,height,aspect,broken=False,growth=None):
 m=Mesh('stump_'+str(i),140+i); n=20
 pr=[m.r.uniform(.89,1.10)*(1.04 if k%2 else .96) for k in range(n)]
 phase=.13+i*.31
 topheight=[m.r.uniform(-.6,.6) for _ in range(n)]
 if broken:
  topheight=[m.r.uniform(-2,1.2) + (height*.32 if k in ((3,4,12,13,14) if i==2 else (1,2,9,10)) else 0) for k in range(n)]
 flare=[x*m.r.uniform(1.11,1.26) for x in pr]
 bottom=m.ring(n,radius,0,flare,phase,aspect)
 mid=m.ring(n,radius,.35*height,pr,phase,aspect)
 top=m.ring(n,radius,height,pr,phase,aspect,heights=topheight)
 upper=m.ring(n,radius*.98,height*.76,pr,phase,aspect,heights=[h*.22 for h in topheight])
 m.bark([bottom,mid,upper,top],radius,mat)
 for k in range(n): m.tri(bottom[k],(0,0,0),bottom[(k+1)%n],mat,-.1)
 # Exposed rough lip, nested irregular growth rings. No dark outline.
 inner=m.ring(n,radius*.88,height-.06,pr,phase,aspect,heights=topheight)
 m.strip(top,inner,mat)
 if broken:
  edge=m.ring(n,radius*.73,height-1,pr,phase,aspect,heights=[x*.75 for x in topheight])
  m.strip(inner,edge,['cut' if k%5 else 'split' for k in range(n)])
  floor=m.ring(n,radius*.47,height*.49,pr,phase,aspect,heights=[m.r.uniform(-.4,.4) for _ in range(n)])
  m.strip(edge,floor,['split' if k%3 else 'heart' for k in range(n)])
  for k in range(n):m.tri(floor[k],floor[(k+1)%n],(0,0,height*.44),'hollow',m.r.uniform(-.06,.06))
 else:
  old=inner
  for rr,j in [(.77,0),(.66,1),(.48,2),(.36,3),(.22,4),(.08,5)]:
   new=m.ring(n,radius*rr,height-.03,pr,phase,aspect,heights=[h*rr for h in topheight])
   mats=['split' if k==(3+i)%n and j<4 or k==13 and j<2 else ('sap' if j in (1,3) else 'cut' if j!=5 else 'heart') for k in range(n)]
   m.strip(old,new,mats,[m.r.uniform(-.045,.045) for k in range(n)]);old=new
  for k in range(n):m.tri(old[k],old[(k+1)%n],(0,0,height-.03),'heart')
 m.caps=[[0,0,0,0,round(radius*min(aspect,1)*1.02,2)]]
 for k in range(5+i%3):
  a=phase+k*TAU/(5+i%3)+m.r.uniform(-.22,.22)
  m.root(a,radius*m.r.uniform(1.38,1.8),radius*m.r.uniform(.24,.37),height*m.r.uniform(.30,.48),radius,mat)
 if growth=='moss':
  # Moss patches hug actual bark sectors. Tiny vertical shifts, no disconnected speckles.
  for j,k in enumerate([1,2,8,9,12,16,17]):
   p=np.array(bottom[k]);q=np.array(bottom[(k+1)%n]);s=np.array(mid[k]);t=np.array(mid[(k+1)%n])
   # low subtending moss strips on bark face
   f=m.r.uniform(.35,.8); a=p*1.005; b=q*1.005; c=(q*(1-f)+t*f)*1.005;d=(p*(1-f)+s*f)*1.005
   m.quad(a,b,c,d,'moss',m.r.uniform(-.06,.07))
 if growth=='fungus':
  m.fungus(1.5,radius*.95,height*.58,2.1);m.fungus(2.0,radius*.92,height*.34,1.6);m.fungus(.92,radius*.94,height*.26,1.35)
 return m

def boulder(i,mat,rx,ry,h,center_shift, moss=False):
 m=Mesh('boulder_'+str(i),330+i);n=12; phase=.12+i*.49
 profile=[m.r.uniform(.8,1.14) for _ in range(n)]
 # Differing coarse bedrock geometry. Chamfered foot, fracture facets.
 rings=[]
 for j,(scale,z,shift) in enumerate([(0.78,0,0),(1,.19*h,0),(.91,.53*h,.48),(.60,.88*h,.83),(.25,h,1)]):
  p=[profile[k]*m.r.uniform(.88,1.12) for k in range(n)]
  dz=[m.r.uniform(-.09*h,.08*h) if j not in (0,4) else 0 for k in range(n)]
  rings.append(m.ring(n,rx*scale,z,p,phase,ry/rx,(center_shift[0]*shift,center_shift[1]*shift),dz))
 for k in range(n):m.tri(rings[0][k],(0,0,0),rings[0][(k+1)%n],mat,-.12)
 for j in range(len(rings)-1):
  for k in range(n):
   kn=(k+1)%n; tone=m.r.uniform(-.105,.075)
   material='lichen' if moss and j<=1 and k in (0,1,2,3,7,8) else mat
   a,b,c,d=rings[j][k],rings[j][kn],rings[j+1][kn],rings[j+1][k]
   m.tri(a,b,c,material,tone);m.tri(a,c,d,material,tone+m.r.uniform(-.04,.04))
   # surface fracture seam: recess stripe across selected faces, on the mesh.
   if i in (0,2,3) and k in (2,3,4,5,6) and j==2:
    a,b,c,d=map(np.array,(a,b,c,d))
    def interp(t,w):return (a*(1-t)+d*t)*(1-w)+(b*(1-t)+c*t)*w
    p=interp(.40,0);q=interp(.49,1);s=interp(.57,1);t=interp(.48,0)
    # stripe coordinates lifted by a sliver on outward face
    offset=np.array([math.cos(phase+(k+.5)*TAU/n),math.sin(phase+(k+.5)*TAU/n),.2])*.06
    m.quad(p+offset,q+offset,s+offset,t+offset,mat,-.19)
 top=rings[-1]
 for k in range(n):m.tri(top[k],top[(k+1)%n],(*center_shift,h*.98),mat,m.r.uniform(-.04,.025))
 if rx>=ry:
  m.caps=[[-round(max(0,rx*.83-ry*.68),2),0,round(max(0,rx*.83-ry*.68),2),0,round(ry*.68,2)]]
 else:m.caps=[[0,-round(max(0,ry*.83-rx*.68),2),0,round(max(0,ry*.83-rx*.68),2),round(rx*.68,2)]]
 return m

def raster(m):
 verts=np.array([v for face in m.faces for v in face[:3]]); projection=verts[:,[0,1]].copy();projection[:,1]-=verts[:,2]
 lo=np.floor(projection.min(0)).astype(int)-3;hi=np.ceil(projection.max(0)).astype(int)+4
 ax,ay=-lo;w,h=hi-lo
 art=np.zeros((h,w,4),np.uint8);spec=art.copy();depth=np.full((h,w),-1e9)
 for a,b,c,mat,tone in m.faces:
  xyz=np.array([a,b,c]);pts=xyz[:,[0,1]].copy();pts[:,1]-=xyz[:,2];pts-=lo
  xmin,ymin=np.maximum(0,np.floor(pts.min(0)).astype(int));xmax,ymax=np.minimum([w,h],np.ceil(pts.max(0)).astype(int)+1)
  if xmin>=xmax or ymin>=ymax:continue
  X,Y=np.meshgrid(np.arange(xmin,xmax)+.5,np.arange(ymin,ymax)+.5)
  den=(pts[1,1]-pts[2,1])*(pts[0,0]-pts[2,0])+(pts[2,0]-pts[1,0])*(pts[0,1]-pts[2,1])
  if abs(den)<1e-8:continue
  t=((pts[1,1]-pts[2,1])*(X-pts[2,0])+(pts[2,0]-pts[1,0])*(Y-pts[2,1]))/den
  u=((pts[2,1]-pts[0,1])*(X-pts[2,0])+(pts[0,0]-pts[2,0])*(Y-pts[2,1]))/den;v=1-t-u
  zz=t*a[2]+u*b[2]+v*c[2];yy=t*a[1]+u*b[1]+v*c[1]
  d=zz+yy;db=depth[ymin:ymax,xmin:xmax];mask=(t>=-1e-6)&(u>=-1e-6)&(v>=-1e-6)&(d>db)
  if not mask.any():continue
  db[mask]=d[mask]
  normal=np.cross(b-a,c-a);normal/=np.linalg.norm(normal)
  if np.dot(normal,[0,1,1])<0:normal=-normal
  lum=.72+.46*np.dot(normal,LIGHT)+tone
  # Native coarse tonal steps and grain attached to world/geometry.
  xx=t*a[0]+u*b[0]+v*c[0]
  seed=np.sin(np.floor(xx*1.7)*12.9898+np.floor(yy*1.3)*78.233+np.floor(zz*1.6)*31.11)*43758.5453
  noise=seed-np.floor(seed)
  if mat in ('oak','ash','willow','pine','birch'):
   grain=np.sin(xx*3.1+yy*1.6+zz*.26)
   lum2=lum+(noise-.5)*.18+grain*.035
   if mat=='birch':lum2-=.16*(np.sin(zz*2.7+xx*.3)>.91)
  else:lum2=lum+(noise-.5)*.14
  lum2=np.rint(np.clip(lum2,.34,1.24)*17)/17
  col=np.clip(lum2[...,None]*np.array(PALETTES[mat]),0,255).astype(np.uint8)
  aview=art[ymin:ymax,xmin:xmax];aview[mask,:3]=col[mask];aview[mask,3]=255
  sv=spec[ymin:ymax,xmin:xmax];sv[mask]=np.column_stack([np.full(mask.sum(),round((.5+.35*normal[0])*255)),np.full(mask.sum(),round((.5+.35*normal[1])*255)),np.clip(np.rint(zz[mask]*2/128*255),0,255),np.full(mask.sum(),255)]).astype(np.uint8)
 # Surface sample physically at most .7 texel between neighboring barycentric samples; quantize half units.
 shadow=set()
 for a,b,c,_,_ in m.faces:
  steps=max(1,math.ceil(max(np.linalg.norm(a-b),np.linalg.norm(b-c),np.linalg.norm(a-c))/.67))
  for j in range(steps+1):
   for k in range(steps-j+1):
    p=a+(b-a)*j/steps+(c-a)*k/steps
    shadow.add(tuple(np.rint(p*2).astype(int)))
 # Closed footprints: samples from bottom triangles are physical underside.
 points=[[x/2,y/2,max(0,z/2)] for x,y,z in sorted(shadow)]
 Image.fromarray(art).save(OUT/(m.name+'.png'));Image.fromarray(spec).save(OUT/(m.name+'_spec.png'))
 meta=dict(cell=[int(w),int(h)],anchor=[int(ax),int(ay)],directions=1,capsules=m.caps,shadow_points=points,height=round(float(verts[:,2].max()),2))
 (OUT/(m.name+'.json')).write_text(json.dumps(meta,separators=(',',':'))+'\n')
 return art,spec,meta

def models():
 return [stump(0,'birch',5.7,6.8,.89),stump(1,'oak',10.5,8.5,.87),stump(2,'ash',7.6,14.4,.86,True),stump(3,'willow',10.7,11.3,.77,False,'moss'),stump(4,'pine',6.9,10.5,.92,True,'fungus'),
 boulder(0,'granite',13.2,10.8,12.9,(1,-1)),boulder(1,'slate',16.6,10.5,9.8,(-2,0)),boulder(2,'limestone',13.0,12.6,20.0,(2,-2),True),boulder(3,'ironstone',19.7,12.4,16.3,(-2,1),True)]

def make_blend(meshes):
 import bpy
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 mats={}
 for name,p in PALETTES.items():
  ma=bpy.data.materials.new(name);ma.diffuse_color=tuple(c/255 for c in p)+(1,);mats[name]=ma
 for j,m in enumerate(meshes):
  vs=[];fs=[];ms=[];index={}
  for a,b,c,mat,_ in m.faces:
   face=[]
   for v in (a,b,c):
    key=tuple(round(float(x),6) for x in v)
    if key not in index:index[key]=len(vs);vs.append(key)
    face.append(index[key])
   fs.append(tuple(face));ms.append(mat)
  me=bpy.data.meshes.new(m.name);me.from_pydata(vs,[],fs);me.materials.clear()
  names=list(dict.fromkeys(ms))
  for name in names:me.materials.append(mats[name])
  for f,name in zip(me.polygons,ms):f.material_index=names.index(name)
  ob=bpy.data.objects.new(m.name,me);bpy.context.collection.objects.link(ob);ob.location=(j%3*65,j//3*65,0)
  ob['native_units']='1 native texel = 2 world units';ob['capsules']=str(m.caps)
 bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'Stumps and Boulders.blend'))

def main():
 OUT.mkdir(exist_ok=True,parents=True); meshes=models()
 if '--blend' in sys.argv:make_blend(meshes);return
 sheet=Image.new('RGB',(765,570),(46,48,39));draw=ImageDraw.Draw(sheet); audits=[]
 for j,m in enumerate(meshes):
  art,spec,meta=raster(m)
  alpha=art[...,3];assert np.array_equal(alpha,spec[...,3]);assert not(alpha[0].any() or alpha[-1].any() or alpha[:,0].any() or alpha[:,-1].any())
  seen=set();cells=set(zip(*np.nonzero(alpha)));todo=[next(iter(cells))]
  while todo:
   p=todo.pop()
   if p not in cells or p in seen:continue
   seen.add(p);y,x=p
   todo.extend([(y+i,x+k) for i in (-1,0,1) for k in (-1,0,1) if i or k])
  assert len(cells)==len(seen),(m.name,len(cells)-len(seen))
  assert len(meta['shadow_points'])==len({tuple(p) for p in meta['shadow_points']})
  assert any(z==0 for x,y,z in meta['shadow_points'])
  assert max(z for x,y,z in meta['shadow_points'])<=meta['height']+.26
  im=Image.fromarray(art).resize((art.shape[1]*3,art.shape[0]*3),Image.Resampling.NEAREST)
  x=255*(j%3)+(255-im.width)//2;y=190*(j//3)+23+(155-im.height)//2
  sheet.paste(im,(x,y),im);draw.text((255*(j%3)+10,190*(j//3)+7),m.name+'   '+str(meta['cell'])+' native',(195,183,138))
  audits.append(dict(asset=m.name,cell=meta['cell'],anchor=meta['anchor'],height=meta['height'],visible_pixels=int((alpha>0).sum()),surface_points=len(meta['shadow_points']),connected=True,alpha_exact=True))
 sheet.save(SRC/'contact.png');(SRC/'audit.json').write_text(json.dumps(audits,indent=2)+'\n');print(json.dumps(audits,indent=2))
if __name__=='__main__':main()
