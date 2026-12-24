# Blender 5.2 background asset generation, local axes +Z up, -Y faces camera.
import bpy as b, bmesh, random, sys
from pathlib import Path
from math import sin,cos,pi,tau,sqrt
from mathutils import Vector, Matrix
folder = Path(__file__).parent
out = folder.parent / 'assets'
source = Path(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv else None
BLEND_ONLY='--blend-only' in sys.argv
BLEND_PATH=Path(sys.argv[sys.argv.index('--blend-only')+1]).resolve() if BLEND_ONLY else folder/'Drake.blend'
b.ops.wm.read_factory_settings(use_empty=True)
random.seed(510)
rand = random.uniform

def tint(c,k):
    return tuple(min(1,v*k) for v in c)
def hexcol(s):
    return tuple((v/255.)**2.2 for v in bytes.fromhex(s))
def color(s):
    return hexcol(s) if isinstance(s,str) else s

class Part:
    def __init__(self,name,piv=(0,0,0)):
        self.name=name
        self.piv=Vector(piv)
        self.v=[]; self.f=[]; self.c=[]
    def add(self,v,f,c):
        n=len(self.v)
        self.v.extend(Vector(x)-self.piv for x in v)
        self.f.extend(tuple(i+n for i in face) for face in f)
        self.c.extend([color(c)]*len(f))
    def lathe(self,rings,c,n=8,off=0,rough=0):
        v=[]; f=[]
        for i,(x,y,z,rx,ry) in enumerate(rings):
            for j in range(n):
                t=tau*j/n+off
                rr=rand(1-rough,1+rough) if rough else 1
                v.append((x+cos(t)*rx*rr,y+sin(t)*ry*rr,z))
                if i:
                    a=(i-1)*n+j; k=(i-1)*n+(j+1)%n
                    f.append((a,k,k+n,a+n))
        self.add(v,f+[tuple(reversed(range(n))),tuple(range(len(v)-n,len(v)))],c)
    def disc(self,x,y,z,r,h,c,n=8,off=0):
        self.lathe([(x,y,z,r,r),(x,y,z+h,r,r)],c,n,off)
    def orb(self,p,d,c,n=8,rough=0):
        x,y,z=p; w,h,t=d
        self.lathe([(x,y,z+t*sin(a),w*cos(a),h*cos(a)) for a in [-1.25,-.6,.02,.65,1.3]],c,n,0,rough)
    def box(self,p,size,c,rot=0):
        w,d,h=[q*.5 for q in size]; v=[]
        for z in [-h,h]:
            for x,y in [(-w,-d),(w,-d),(w,d),(-w,d)]:
                v.append(Vector(p)+Vector((x*cos(rot)-y*sin(rot),y*cos(rot)+x*sin(rot),z)))
        self.add(v,[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],c)
    def rod(self,a,b,r,c,q=None,n=6):
        a,b=Vector(a),Vector(b)
        mat=(b-a).to_track_quat('Z','Y').to_matrix()
        v=[]; f=[]
        for p,w in [(a,r),(b,q if q!=None else r)]:
            v.extend(p+mat@Vector((w*cos(i*tau/n),w*sin(i*tau/n),0)) for i in range(n))
        for i in range(n):
            k=(i+1)%n; f.append((i,k,k+n,i+n))
        self.add(v,f+[tuple(reversed(range(n))),tuple(range(n,2*n))],c)
    def make(self):
        me=b.data.meshes.new(self.name); me.from_pydata(self.v,[],self.f)
        me.update()
        attr=me.color_attributes.new(name="Patina",type="FLOAT_COLOR",domain="CORNER")
        for poly,c in zip(me.polygons,self.c):
            for j in poly.loop_indices:
                attr.data[j].color=(*c,1)
        ob=b.data.objects.new(self.name,me)
        b.context.collection.objects.link(ob)
        ob.location=self.piv
        ob.select_set(True)
        return ob

def emit(name,parts):
    b.ops.object.select_all(action='DESELECT')
    obs=[p.make() for p in parts]
    print('MODEL',name,'triangles',sum(len(f)-2 for p in parts for f in p.f))
    if not BLEND_ONLY:
        b.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',use_selection=True,
            export_yup=True,export_vertex_color='ACTIVE',export_materials='NONE',export_animations=False,
            export_cameras=False,export_lights=False,export_all_vertex_colors=True)
    return obs

steel='a19e92'; shine='dfd2ad'; brass='c2954f'; shadow='4c5152'; ink='161515'
cape='82251f'; leather='452b1d'; mail='393d3a'


hide='65735c'
bone='e6d39a'
body=Part('Drake')
body.orb((0,0,1.05),(.48,.78,.54),hide)
body.rod((0,-.35,1.05),(0,-.68,1.79),.39,hide,.24)
body.rod((0,-.64,1.1),(0,-.91,1.7),.19,'b69560',.12)
head=Part('Mask',(0,-.66,1.7))
head.orb((0,-.8,1.83),(.34,.38,.31),hide)
head.rod((0,-.85,1.83),(0,-1.47,1.67),.29,hide,.16)
head.rod((0,-.85,1.61),(0,-1.43,1.42),.2,'863526',.12)
tail=Part('Tail',(0,.52,1))
chain=[(0,.45,1),(.1,1.1,.6),(.6,1.58,.29),(1.2,1.65,.18),(1.7,1.32,.37)]
for i in range(4):tail.rod(chain[i],chain[i+1],.32-.075*i,hide,.245-.075*i)
for i in range(6):body.rod((0,i*.16-.42,1.44),(0,i*.16-.24,1.93-.07*i),.125,bone,.005)
parts=[body,head,tail]
for s,label in [(-1,'R'),(1,'L')]:
    head.rod((s*.19,-.75,2),(s*.42,-.22,2.52),.14,bone,.008)
    head.orb((s*.26,-1.02,1.91),(.081,.091,.065),'ff6419')
    for j in range(4):
        head.rod((s*(.19-j*.015),-1.08-j*.105,1.69),(s*.15,-1.1-j*.105,1.48),.048,bone,.004)
    wing=Part('Claw'+label,(s*.32,.02,1.34))
    root=(s*.31,0,1.31)
    wrist=(s*1.05,-.21,2.47)
    wing.rod(root,wrist,.14,hide,.08)
    wing.rod(wrist,(s*1.08,-.32,2.77),.08,bone,.003)
    last=root
    for j,pt in enumerate([(.53,1.03,1.02),(1.22,1.48,1.15),(1.8,1.29,1.49),(2.21,.86,1.86),(2.35,.21,2.12)]):
        p=(s*pt[0],pt[1],pt[2])
        wing.rod(wrist,p,.07,hide,.012)
        wing.add([last,wrist,p],[(0,1,2),(2,1,0)],'913128' if j%2 else '632329')
        last=p
    leg=Part('Paw'+label,(s*.34,.24,.89))
    for y in [-.53,.39]:
        leg.rod((s*.3,y,1.07),(s*.6,y+.15,.5),.2,hide,.115)
        leg.rod((s*.6,y+.15,.5),(s*.54,y,.09),.12,hide,.081)
        for k in [-1,0,1]:leg.rod((s*.54,y,.09),(s*.54+k*.105,y-.26,.035),.063,bone,.006)
    parts.extend([leg,wing])
emit('dragon',parts)
b.ops.wm.save_as_mainfile(filepath=str(BLEND_PATH))
