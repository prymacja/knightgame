# Blender 5.2 background asset generation, local axes +Z up, -Y faces camera.
import bpy as b, bmesh, random, sys
from pathlib import Path
from math import sin,cos,pi,tau,sqrt
from mathutils import Vector, Matrix
folder = Path(__file__).parent
out = folder.parent / 'assets'
source = Path(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv else None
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
    b.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',use_selection=True,
        export_yup=True,export_vertex_color='ACTIVE',export_materials='NONE',export_animations=False,
        export_cameras=False,export_lights=False,export_all_vertex_colors=True)
    return obs

steel='a19e92'; shine='dfd2ad'; brass='c2954f'; shadow='4c5152'; ink='161515'
cape='82251f'; leather='452b1d'; mail='393d3a'
def knight():
    body=Part('Harness')
    body.lathe([(0,0,.68,.32,.21),(0,0,.95,.25,.18),(0,0,1.15,.25,.2),(0,0,1.36,.355,.21),(0,0,1.48,.29,.145)],mail,10)
    body.lathe([(0,0,.97,.265,.20),(0,0,1.22,.325,.251),(0,0,1.38,.36,.225),(0,0,1.51,.19,.15)],steel,10,-pi/2)
    body.lathe([(0,0,.91,.3,.22),(0,0,1.02,.28,.208)],leather,10,-pi/2)
    body.box((0,-.224,.971),(.128,.043,.1),brass)
    body.rod((0,-.21,1.022),(0,-.26,1.24),.029,shine)
    body.rod((0,-.26,1.24),(0,-.16,1.482),.028,shine)
    body.lathe([(0,0,1.413,.35,.226),(0,0,1.49,.405,.238),(0,0,1.57,.24,.21)],cape,10)
    body.orb((-.17,-.21,1.49),(.06,.046,.067),brass)
    helm=Part('Visor',(0,0,1.55))
    helm.lathe([(0,0,1.515,.206,.229),(0,-.02,1.71,.221,.245),(0,-.015,1.757,.236,.245),(0,0,1.924,.203,.212),(0,0,1.978,.068,.071)],steel,10,-pi/2)
    for z,rx,ry in [(1.53,.217,.238),(1.77,.239,.253),(1.91,.222,.229)]:
        helm.lathe([(0,-.012,z-.014,rx,ry),(0,-.012,z+.014,rx,ry)],brass,10,-pi/2)
    for s in (-1,1):
        helm.rod((0,-.276,1.728),(s*.197,-.148,1.73),.032,ink,.024,4)
        for k in range(3):
            helm.rod((.05*s+.042*k*s,-.257+.023*k,1.58),(.05*s+.042*k*s,-.257+.023*k,1.652),.011,ink)
    helm.rod((0,-.243,1.514),(0,-.285,1.761),.024,brass,.036)
    helm.rod((0,-.28,1.767),(0,-.216,1.912),.034,brass,.022)
    cloak=Part('Mantle',(0,.15,1.47))
    for j in range(7):
        a=j/7-.5; d=(j+1)/7-.5
        v=[(a*.71,.158,1.49),(d*.71,.158,1.49),(d*.78,.347,.97),(a*.78,.347,.97),
           (d*.98,.52+.1*(j%2),.34+.1*cos(j)),(a*.98,.52+.1*((j+1)%2),.34+.1*cos(j-1))]
        cloak.add(v,[(0,1,2,3),(3,2,4,5)],tint(hexcol(cape),.6+.5*(j%2)))
    parts=[body,helm,cloak]
    for s,tag in [(-1,'R'),(1,'L')]:
        x=.17*s
        leg=Part('Boot'+tag,(x,0,.86))
        leg.rod((x,0,.87),(x*1.12,-.06,.49),.145,mail,.11)
        leg.lathe([(x,.014,.106,.1,.111),(x,-.01,.383,.119,.118),(x*1.12,-.045,.512,.129,.143)],steel,7)
        leg.orb((x*1.1,-.114,.502),(.127,.109,.137),steel,6)
        leg.orb((x,-.084,.093),(.123,.231,.101),shadow,7)
        for h in [.69,.808]:
            leg.lathe([(x,0,h,.154,.181),(x,0,h+.128,.146,.15)],steel,7)
        arm=Part('Arm'+tag,(s*.34,0,1.391))
        arm.rod((s*.34,0,1.39),(s*.43,-.058,1.05),.13,mail,.107)
        arm.lathe([(s*.367,0,1.26,.189,.206),(s*.352,0,1.434,.209,.211),(s*.336,0,1.519,.107,.144)],steel,7)
        arm.disc(s*.367,0,1.274,.208,.035,brass,7)
        arm.rod((s*.434,-.048,1.08),(s*.44,-.37,1.013),.124,steel,.086)
        arm.orb((s*.439,-.395,1.028),(.105,.118,.116),shadow)
        parts.extend([arm,leg])
        if s<0:
            arm.rod((-.44,-.235,.909),(-.44,-.632,1.18),.043,leather)
            arm.orb((-.44,-.218,.9),(.072,.065,.063),brass)
            arm.rod((-.718,-.584,1.154),(-.162,-.584,1.154),.038,brass,.04,4)
            arm.rod((-.44,-.585,1.153),(-.44,-1.546,1.80),.089,shine,.044,4)
            arm.rod((-.44,-1.546,1.80),(-.44,-1.747,1.935),.044,shine,.001,4)
        else:
            ring=[(-.337,.423),(0,.48),(.337,.423),(.313,-.092),(0,-.588),(-.313,-.092)]
            def shield(x,z,y=-.497):return (.431+x,y+abs(x)*.27,1.014+z)
            arm.add([shield(x,z) for x,z in ring]+[shield(0,0,-.575)],[(6,j,(j+1)%6) for j in range(6)],'303e44')
            for j,(x,z) in enumerate(ring):
                arm.rod(shield(x,z),shield(*ring[(j+1)%6]),.031,brass)
            arm.rod(shield(0,.39,-.572),shield(0,-.479,-.567),.042,shine)
            for i in [-1,1]:
                arm.rod(shield(0,.14,-.58),shield(i*.265,.14,-.543),.052,shine)
    emit('warden',parts)
knight()
def penitent():
    # Keep the original .blend intact. Bake its material swatches and collapse
    # small facets while retaining the forked tongue, horns, and outstretched hands.
    if not source: return
    with b.data.libraries.load(str(source),link=False) as (src,dst):
        dst.collections=[n for n in src.collections if n.startswith('I  ')]
    original=dst.collections[0]
    b.context.scene.collection.children.link(original)
    size=.419
    parts={name:Part(name,Vector(piv)*size) for name,piv in {
        'Ribs':(0,0,1.4),'Mask':(0,0,3.21),
        'ClawL':(.55,0,2.88),'ClawR':(-.55,0,2.88),
        'PawL':(.33,0,1.38),'PawR':(-.33,0,1.38)}.items()}
    deps=b.context.evaluated_depsgraph_get()
    for ob in original.objects:
        if ob.type!='MESH': continue
        def verts(me): return [ob.matrix_world@v.co for v in me.vertices]
        points=verts(ob.data)
        center=sum(points,Vector())/max(1,len(points))
        name=ob.name
        side='L' if center.x>0 else 'R'
        group='Mask' if center.z>3.1 or 'tongue' in name else 'Ribs'
        if any(s in name for s in ['Haunch','Calf','Hock','toe','hock']):group='Paw'+side
        if any(s in name for s in ['Deltoid','Flexor','Palm','finger','thumb','Thumb']):group='Claw'+side
        if len(points)>20:
            mod=ob.modifiers.new('Game reduction','DECIMATE');mod.ratio=.38
            deps.update()
        tmp=ob.evaluated_get(deps)
        me=tmp.data
        col=tuple(me.materials[0].diffuse_color[:3]) if me.materials else (.2,.16,.12)
        if 'horn' in name or 'tongue' in name or 'finger' in name:col=tint(col,1.8)
        parts[group].add([v*size for v in verts(me)],[tuple(poly.vertices) for poly in me.polygons],col)
    b.context.scene.collection.children.unlink(original)
    emit('penitent',parts.values())
penitent()
def chapel():
    nave=Part('Nave')
    slab='66685d'; moss='565d49'; ash='85836c'; bone='b6af89'; dark='29281e'
    # Offset courses with chipped, uneven edges. Keep most of the floor quiet.
    nave.box((0,0,-.17),(28,15,.29),'23241e')
    for j in range(-10,11):
        x=-13.1-rand(0,1.3); y=j*.66
        while x<13.1:
            w=rand(.72,1.49)
            nave.box((x+w/2,y,-.066+rand(-.008,.008)),(w-.026,.63,.124),tint(hexcol(random.choice([slab,moss,slab,slab])),rand(.72,1.19)),rand(-.011,.011))
            x+=w
    def arc(x,y,z,r,w,c,n=48):
        for j in range(n):
            a=tau*j/n; k=tau*(j+1)/n
            nave.add([(x+cos(t)*d,y+sin(t)*d,z) for t,d in [(a,r),(a,r+w),(k,r+w),(k,r)]],[(0,1,2,3)],c)
    for r,w in [(.51,.037),(.68,.052),(2.14,.079),(2.32,.031)]:arc(0,0,.009,r,w,'a4834b')
    for i in range(16):
        t=tau*i/16
        points=[(r*cos(t+a),r*sin(t+a),.013) for r,a in [(.78,0),(.95,-.145),(2.05 if i%2 else 1.41,.03),(.996,.096)]]
        nave.add(points,[(0,1,2),(0,2,3)],'8e7748')
        nave.disc(2.43*cos(t),2.43*sin(t),.012,.08,.008,brass,4,t)
    # Far cloister, iron gate behind the central arch.
    for j in range(13):
        for k in range(-13,13):
            x=k*1.03+.51*(j%2)
            if abs(x)<1.56 and j<6:continue
            nave.box((x,4.96,j*.47+.23),(1.004,rand(.46,.59),.445),tint(hexcol(moss),rand(.71,1.12)))
    for s in [-1,1]:
        for i in range(23):
            for j in range(4):
                nave.box((s*12,6.1-i*.61,j*.5+.25),(.68,.59,.483),tint(hexcol(slab),rand(.65,1.08)))
        for x in [1.71,5.13,8.55,11.97]:
            x*=s
            for z,r,h in [(0,.46,.24),(.22,.388,.16),(.38,.288,1.92),(2.28,.346,.13),(2.41,.425,.21)]:
                nave.disc(x,4.42,z,r,h,ash,8,pi/8)
            for dx in [-.215,.215]:
                nave.disc(x+dx,4.26,.375,.104,1.936,ash,6)
    for x in [0,-3.42,3.42,-6.84,6.84,-10.26,10.26]:
        for s in [-1,1]:
            for i in range(9):
                def rib(t,r,y): return (x+s*(cos(t*1.285)*r-.65),4.39+y,2.573+r*sin(t*1.285))
                v=[rib(t,r,y) for y in [-.325,.284] for t,r in [(i/9,2.13),(i/9,2.59),((i+.968)/9,2.59),((i+.968)/9,2.13)]]
                nave.add(v,[(0,1,2,3),(4,7,6,5),(0,3,7,4),(1,5,6,2),(3,2,6,7),(0,4,5,1)],tint(hexcol(ash),rand(.79,1.21)))
        if x:
            for j in [-1,1]:
                nave.rod((x,4.495,.97),(x+j*.58,4.495,1.87),.086,'454a38')
            nave.box((x,4.495,1.9),(.14,.2,2.63),'454a38')
    for i in range(-6,7):
        x=i*.233
        nave.disc(x,4.71,.008,.046,3.21,shadow,5)
        nave.rod((x,4.71,.02),(x,4.71,.27),.005,steel,.091)
    for z in [.41,1.93,2.42]: nave.box((0,4.71,z),(3.25,.148,.115),shadow)
    for s in [-1,1]:
        x=s*2.445
        nave.box((x,4.06,2.88),(.927,.058,2.72),cape)
        nave.add([(x-.46,4.04,1.53),(x+.46,4.04,1.53),(x,4.04,.952)],[(0,1,2)],cape)
        nave.rod((x,4,1.67),(x,4,3.18),.054,brass)
        nave.rod((x-.394,4,2.63),(x+.394,4,2.63),.055,brass)
    # Piers share their world-space centers with the 2D collision solver.
    for x,y,h in [(-5.5,68/30,2.25),(5.5,68/30,1.575),(-5.8,-71/30,.81),(5.8,-71/30,.72)]:
        nave.disc(x,y,0,.689,.208,slab,8,.39)
        nave.disc(x,y,.21,.58,.14,ash,8,.39)
        nave.lathe([(x,y,.35,.486,.486),(x,y,h,.45,.45)],slab,8,.39,.066)
        nave.disc(x,y,h,.501,.13,ash,8,.39)
        for k in range(7):
            a=rand(0,tau);r=rand(.073,.25)
            nave.orb((x+cos(a)*.37,y+sin(a)*.37,h+.182),(r,r,rand(.08,.38)),slab,5,.24)
    for i in range(156):
        x=rand(-11.5,11.5); y=rand(-4.4,4.3)
        if abs(x)<4.4 and abs(y)<2.57:continue
        r=rand(.035,.166)
        nave.orb((x,y,.008),(r,r*.62,r*rand(.47,1.0)),tint(hexcol(slab),rand(.46,1.31)),5,.24)
    # Fallen giant. Deep-black eye sockets, weathered fangs, fractured rib arc.
    skull=Part('Sepulchre')
    skull.orb((-8.46,-.264,1.07),(1.28,1.218,1.36),bone,10,.065)
    skull.orb((-8.46,-1.23,.568),(.786,.493,.446),bone)
    for s in [-1,1]:
        x=-8.46+s*.48
        skull.orb((x,-1.307,1.39),(.387,.274,.362),ink)
        skull.orb((x+s*.246,-1.185,1.01),(.261,.225,.21),bone)
        skull.rod((x-s*.385,-1.421,1.648),(x+s*.371,-1.305,1.705),.121,bone,.145,6)
        for i in range(4):
            skull.box((-8.46+s*(.098+.165*i),-1.742+.02*i,.393),(.156,.173,rand(.22,.436)),ash)
    skull.rod((-8.46,-1.688,.83),(-8.46,-1.64,1.21),.167,ink,.028,5)
    for i in range(5):
        y=.72+i*.58; r=1.4-i*.106
        for s in [-1,1]:
            for j in range(6-i%3):
                def p(k):
                    a=k*.368
                    return (-8.46+s*r*sin(a),y+.08*k,.09+r*(1-cos(a)))
                skull.rod(p(j),p(j+1),.115-j*.013,bone,.107-j*.013)
    # Wax tapers at the threshold. Only the wicks are animated in engine.
    for x in [-1.6,1.6]:
        for j in range(4):
            h=[.45,.275,.654,.23][j]; y=3.675+.194*(j%2)
            nave.disc(x+.135*j-.2,y,.01,.054,h,bone)
    emit('basilica',[nave,skull])
chapel()

# Keep an editable copy of all game meshes, with the three assets arranged separately.
for obj in b.context.scene.objects:
    if obj.name in ['Mask','ClawL','ClawR','PawL','PawR','Ribs']:obj.location.x+=2.6
    m=b.data.materials.get("Paint") or b.data.materials.new("Paint")
    if len(obj.data.materials)==0:obj.data.materials.append(m)
m.use_nodes=True
n=m.node_tree.nodes.new('ShaderNodeVertexColor');n.layer_name='Patina'
m.node_tree.links.new(n.outputs['Color'],m.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(folder/'Vigil.blend'))


