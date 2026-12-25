"""Castle frontage: original metric architecture, grounded at Z=0, front -Y.

Usage: blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/castle/build.py
Masonry primitive vocabulary shared with the existing stone architecture kit.
"""
from pathlib import Path
import math, json, sys
import bpy
from mathutils import Vector
from math import pi,cos,sin
HERE=Path(__file__).resolve().parent
# Reuse the stone palette, coursed stone geometry, true arch and roof helpers,
# without running its independent library builder or changing that library.
helper=HERE.parent/'stone_architecture'/'build.py'
scope={'__file__':str(helper),'__name__':'castle_geometry_helpers'}
argv=sys.argv;sys.argv=argv[:1]
exec(compile(helper.read_text().split('\nbuilders=')[0],str(helper),'exec'),scope)
sys.argv=argv
globals().update({k:v for k,v in scope.items() if not k.startswith('_') and k not in ('ROOT','P','args')})

# Palette and architecture foundation shared with city walls, but the
# composition and individual masonry shapes are new.
m=MeshParts('Castle_North_Facade',95423)

def closed_deep_gate():
    # Deeply recessed oak doors below genuine segmental stone arch.
    # The oak gate is deliberately shut: no unseen castle interior gameplay.
    y=-3.48; H=9.60; clear=4.05; arch=5.0
    facade(m,(0,y,0),X,-Y,6.6,H,openings=[(0,0,clear,arch,'round','open',.29),(-1.32,6.1,.38,1.52,'pointed','window',.13),(1.32,6.1,.38,1.52,'pointed','window',.13)],depth=.88,course=.36)
    # Returned wing walls and ceiling into the darker gate recess. The
    # foliage-free base and portcullis make the entrance readable at 24px/m.
    for s in (-1,1):
        m.box('Deep gate passage returns',(s*2.35,-2.36,2.50),(.64,2.25,5.0),m.mat('stone',0))
    prof=arch_profile(clear,arch,False)
    m.prism('Dark gate backing',[(x,-2.62,z) for x,z in prof],Y,.24,m.mat('dark',0))
    spring=prof[2][1]; rise=arch-spring
    for j in range(16):
        lo=-clear/2+j*clear/16+.014;hi=-clear/2+(j+1)*clear/16-.014
        def top(x):return spring+rise*math.sqrt(max(0,1-(x/(clear/2))**2))-.02
        m.prism('Closed gate oak boards',[(lo,-2.74,.01),(hi,-2.74,.01),(hi,-2.74,top(hi)),(lo,-2.74,top(lo))],Y,.18,m.mat('timber',j%4))
    for z in (.62,1.9,3.05):
        for s in (-1,1):
            m.box('Forged gate straps',(s*1.03,-2.855,z),(1.86,.075,.15),m.mat('iron',0))
            for x in (.25,.72,1.27,1.76):
                m.round('Gate strap studs',(s*x,-2.895,z),(s*x,-2.94,z),.045,.04,m.mat('iron',1),8)
    m.box('Closed gate meeting stile',(0,-2.92,1.80),(.11,.11,3.60),m.mat('woodend',1))
    # Raised iron grille just under arch, not hanging across the full door.
    for j in range(11):
        x=-1.87+j*.374
        zmax=spring+rise*math.sqrt(max(0,1-(x/(clear/2))**2))
        m.box('Raised portcullis bars',(x,-3.22,(zmax+3.45)/2),(.065,.065,zmax-3.45),m.mat('iron',0))
    for z in (3.53,3.92):
        half=clear/2*math.sqrt(max(0,1-((z-spring)/rise)**2))
        m.box('Raised portcullis rails',(0,-3.22,z),(2*half,.09,.075),m.mat('iron',0))
    m.box('Threshold stones',(0,-3.55,.055),(4.25,.84,.11),m.mat('dress',0))
    for s in (-1,1):
        # Paired narrow bands, machicolated central guard room.
        m.box('Gate leaf outer jambs',(s*2.28,-3.61,1.23),(.23,.36,2.46),m.mat('dress',1))
    for x in (-2.82,-2.13,-1.44,-.75,0,.75,1.44,2.13,2.82):
        for k in range(3):
            m.box('Guard room machicolation corbels',(x,y-.08-.11*k,8.48+k*.20),(.29,.25+k*.18,.22),m.mat('dress',k%3))
    m.box('Gatehouse ledge',(0,y-.06,9.12),(6.75,.95,.20),m.mat('dress',0))
    m.box('Gatehouse roof walk',(0,-.8,9.5),(6.68,5.36,.24),m.mat('stone',0))
    m.box('Gatehouse solid parapet base',(0,y-.14,9.78),(6.7,.45,.44),m.mat('stone',1))
    for i in range(7):
        x=(i-3)*.97
        m.box('Gatehouse crenellation',(x,y-.14,10.43),(.65,.46,.88),m.mat('stone',2))
        m.box('Gatehouse coping',(x,y-.14,10.94),(.75,.56,.14),m.mat('dress',1))
    # A small recessed empty armorial panel, not a fictional crest.
    m.box('Stone framed gate plaque',(0,y-.10,7.44),(1.03,.22,1.34),m.mat('dress',1))
    m.prism('Recessed gate shield relief',[(-.36,y-.25,7.96),(.36,y-.25,7.96),(.30,y-.25,7.27),(0,y-.25,7.02),(-.30,y-.25,7.27)],Y,.09,m.mat('stone',2))

def drum(cx,cy,R,H,roofed=False):
    # Circular tower proper radial masonry, battered two-stage footing.
    ring_band(m,(cx,cy),R+.19,R-.53,.18,.36,'stone')
    circular_wall(m,(cx,cy),R+.07,.66,z0=.36,depth=.68,course=.32)
    circular_wall(m,(cx,cy),R,H-.92,z0=1.02,depth=.63,slits=[(-pi/2,3.7,.28,1.21),(-pi/2,H-3.0,.38,1.48),(0,5.9,.26,1.38),(pi,5.9,.26,1.38)],course=.33)
    for a,z,w,h in [(-pi/2,3.7,.28,1.21),(-pi/2,H-3.0,.38,1.48),(0,5.9,.26,1.38),(pi,5.9,.26,1.38)]:
        curved_arch(m,(cx,cy),R,a,z,w,h,'window',.10)
    ring_band(m,(cx,cy),R+.15,R-.6,1.08,.14)
    ring_band(m,(cx,cy),R+.12,R-.6,H*.50,.13)
    for j in range(22):
        a=(j+.5)*2*pi/22;n=Vector((cos(a),sin(a),0));u=Vector((-sin(a),cos(a),0))
        for k in range(3):
            m.box('Tower corbelled shoulders',Vector((cx,cy,H-.66+k*.16))+n*(R+.03+k*.075),(.24,.24+k*.13,.19),m.mat('dress'),(u,n,Z))
    ring_band(m,(cx,cy),R+.32,R-.6,H-.12,.25)
    m.round('Tower paved roof walks',(cx,cy,H-.14),(cx,cy,H+.05),R+.17,R+.17,m.mat('stone',0),52)
    # A parapet band is real stone across the embrasure sill.
    circular_wall(m,(cx,cy),R+.25,.52,z0=H+.04,depth=.43,course=.26)
    count=max(12,round(2*pi*R/.87))
    for j in range(count):
        a=(j+.17)*2*pi/count;b=(j+.80)*2*pi/count
        radial_wedge(m,'Tower battlement merlons',(cx,cy),R-.18,R+.28,a,b,H+.56,H+1.30,m.mat('stone',2),4)
        radial_wedge(m,'Tower dressed merlon coping',(cx,cy),R-.24,R+.34,a-.008,b+.008,H+1.30,H+1.42,m.mat('dress',1),4)
    if roofed:
        # A steep protected stair turret inside the circular battlement, not a
        # cap obscuring every crenellation. Its slate roof uses actual laps.
        rad=R-.83
        m.round('Roofed stair turret shaft',(cx,cy,H+.02),(cx,cy,H+1.5),rad,rad,m.mat('stone',1),32)
        h=3.10; eave=H+1.44; R0=rad+.12
        for row in range(13):
            z0=eave+h*row/13;z1=eave+h*(row+1)/13
            r0=R0*(1-row/13);r1=R0*(1-(row+1)/13)
            m.round('Slate cone substrate',(cx,cy,z0),(cx,cy,z1),r0,r1,m.mat('roof',0),48)
            nseg=max(6,math.ceil(2*pi*r0/.32))
            for j in range(nseg):
                a=(j+(row%2)*.5)*2*pi/nseg;b=a+2*pi/nseg*.94
                # Quadrilateral cut slate sloping radially toward finial.
                vs=[(cx+r0*cos(q),cy+r0*sin(q),z0+.025) for q in (a,b)]+[(cx+r1*cos(q),cy+r1*sin(q),z1+.045) for q in (b,a)]
                n=Vector((cos((a+b)/2),sin((a+b)/2),R0/h)).normalized()
                m.prism('Laid slate turret roofing',vs,n,.042,m.mat('roof'))
        m.round('Lead finial',(cx,cy,eave+h-.02),(cx,cy,eave+h+.22),.09,.035,m.mat('iron',0),12)

def curtain(x0,x1,cy=-1.43,H=6.0):
    x=(x0+x1)/2;L=x1-x0
    # Longer and higher than ordinary town curtain walls. Deep returns
    # and guarded walkway are supported by full massing.
    openings=[(q,3.9,.28,1.16,'rect','window',.075) for q in (-L*.25,0,L*.25)]
    facade(m,(x,cy-.80,0),X,-Y,L,H,openings=openings,depth=.80,course=.34)
    facade(m,(x,cy+.80,0),X,Y,L,H,depth=.80,course=.34)
    m.box('Castle curtain upper walk',(x,cy,H-.035),(L,1.84,.18),m.mat('dress',0))
    for side in (-1,1):
        m.box('Castle curtain footing',(x,cy+side*.78,.15),(L,.29,.30),m.mat('dress',1))
        m.box('Castle curtain moulded band',(x,cy+side*.82,H-.18),(L,.25,.18),m.mat('dress',1))
    m.box('Curtain waist parapet',(x,cy-.77,H+.27),(L,.43,.55),m.mat('stone',1))
    m.box('Rear protected walk parapet',(x,cy+.76,H+.36),(L,.31,.73),m.mat('stone',1))
    m.box('Rear parapet coping',(x,cy+.76,H+.76),(L,.39,.09),m.mat('dress',1))
    count=round(L/1.26)
    for k in range(count):
        xx=x0+(k+.5)*L/count
        m.box('Castle curtain merlons',(xx,cy-.77,H+.94),(.78,.44,.78),m.mat('stone',2))
        m.box('Castle curtain coping',(xx,cy-.77,H+1.39),(.88,.52,.12),m.mat('dress',0))

def keep(x,y,w,d,H):
    o={'front':[(0,10.0,1.15,2.45,'pointed','window',.19),(-2.2,10.1,.38,1.30,'rect','window',.11),(2.2,10.1,.38,1.30,'rect','window',.11),(-1.7,5.7,.47,1.48,'round','window',.12),(1.7,5.7,.47,1.48,'round','window',.12)],
       'left':[(0,H-4,.50,1.60,'pointed','window',.12)],'right':[(0,H-4,.50,1.60,'pointed','window',.12)]}
    rectangle(m,x,y,w,d,H,openings=o,course=.38)
    quoins(m,x,y,w,d,H);foot(m,x,y,w,d)
    for z in (5.0,9.4,H-.22):band(m,x,y,w,d,z,.23)
    m.box('Keep paved roof walk',(x,y,H-.05),(w+.27,d+.25,.19),m.mat('stone',0))
    # Lower parts of the keep are concealed behind the front wall; avoid
    # visually unbelievable floating rear projections.
    for sx in (-1,1):
        for sy in (-1,1):
            xx=x+sx*(w/2-.28);yy=y+sy*(d/2-.28)
            m.box('Keep high square corner turret',(xx,yy,H+.53),(1.11,1.11,2.08),m.mat('stone',2))
            m.box('Keep corner coping',(xx,yy,H+1.63),(1.21,1.21,.17),m.mat('dress',1))
    for sy in (-1,1):
        m.box('Keep parapet base',(x,y+sy*d/2,H+.28),(w-.6,.42,.55),m.mat('stone',1))
        for j in range(1,7):
            xx=x-w/2+j*w/7
            m.box('Keep battlement',(xx,y+sy*d/2,H+.99),(.78,.45,.88),m.mat('stone',2))
            m.box('Keep coping',(xx,y+sy*d/2,H+1.51),(.88,.53,.16),m.mat('dress',0))
    for sx in (-1,1):
        m.box('Keep side parapet base',(x+sx*w/2,y,H+.28),(.42,d-1,.55),m.mat('stone',1))
        for j in range(1,4):
            yy=y-d/2+j*d/4
            m.box('Keep side battlement',(x+sx*w/2,yy,H+.99),(.45,.7,.88),m.mat('stone',2))
            m.box('Keep side coping',(x+sx*w/2,yy,H+1.51),(.53,.80,.16),m.mat('dress',0))

# Foreground stones. Primary portal is placed between paired projecting drums.
closed_deep_gate()
drum(-5.65,-1.86,2.27,10.9,False)
drum(+5.65,-1.86,2.27,10.9,False)
# Offset end towers of different heights and silhouette add a lived-in
# medieval building history; curtain joins penetrate tower cores, not faces.
curtain(-18.9,-6.8,H=6.32)
curtain(6.8,18.3,H=5.85)
drum(-18.17,-.28,2.49,10.35,True)
drum(+18.17,-.28,2.49,11.8,False)
# Older rectangular donor keep peeks above the western curtain. East domestic
# hall: understated tiled ridge, stone chimney and narrow upper lancets.
keep(-10.7,2.20,7.4,3.6,14.2)
op={'front':[(-3.2,6.07,.62,1.48,'pointed','window',.12),(0,6.07,.85,1.52,'pointed','window',.13),(3.0,6.07,.62,1.48,'pointed','window',.12)]}
rectangle(m,12.0,2.34,8.9,3.50,8.5,openings=op,course=.34)
foot(m,12.,2.34,8.9,3.50);band(m,12.,2.34,8.9,3.50,8.38,.16)
old={g:len(v[0]) for g,v in m.parts.items()}
# Rotate roof whose ridge is local Y into long X, then translate to hall.
roof(m,0,0,3.50,8.9,8.5,2.75,'roof','stone',.19)
for g,(v,f,c) in m.parts.items():
    first=old.get(g,0);v[first:]=[(12.0-y,2.34+x,z) for x,y,z in v[first:]]
rectangle(m,14.65,2.9,.70,.70,2.25,10.0,material='brick',course=.19)
band(m,14.65,2.9,.70,.70,12.18,.18)
# Interior mass behind the closed portal is implied, but nothing in this
# facade is an inaccessible fake facade plane at ground height.
for s in (-1,1):
    m.box('Foundation return',(s*19.6,1.8,.22),(1.6,4.0,.44),m.mat('stone',0))
# Exact geometry bounds. Keep the asset pivot centered for town metadata.
col,dim=m.finish()
# Preserve material identity for the common native response classifier.
# The shared stone kit labels all materials with a prefix containing "Stone";
# use a neutral library prefix here so timber/slate/rough mortar classify by
# their actual family, not the collection name.
for mat in {mat for o in col.all_objects for mat in o.data.materials}:
    name=mat.name.split(' • ',1)[-1]
    name=name.replace('dress ','dressed limestone ').replace('roof ','slate roofing ').replace('woodend ','wood end grain ')
    mat.name='Castle • '+name
col.asset_data.description='Original castle frontage with a deep closed oak portal, twin projecting drums, crenellated curtains, an old keep and a slate-roofed hall; one southward view.'
lo,hi=bounds(col)
raw=[p for part in m.parts.values() for p in part[0]]
raw_off=[(min(p[i] for p in raw)+max(p[i] for p in raw))/2 for i in (0,1)]
# Ground pivot center aligned to gate center (X=0), with true Y center.
# Source layout uses this unscaled local origin; retain symmetric twin drums.
for obj in col.all_objects:
    for vert in obj.data.vertices:vert.co.x+=raw_off[0]
    obj.data.update()
lo,hi=bounds(col)
gate_y=-3.48-raw_off[1]
col['gate_frontage_m']=[0.,gate_y]
sc=create_scene('Northern Castle — South frontage');sc.collection.children.link(col)
sc['native_pitch']='24 pixels/metre; front south (-Y); 30 degree orthographic elevation'
sc['gate']='The oak doors are closed. No explorable castle interior.'
metric_witness(sc,0,lo[1]-.65)
plane(sc,75)
stage(sc,(0,0,6.2),46.5,0,math.radians(30));sc.render.resolution_x=1440;sc.render.resolution_y=740
bpy.context.window.scene=sc
for s in list(bpy.data.scenes):
    if s!=sc:bpy.data.scenes.remove(s)
bpy.context.preferences.filepaths.save_version=0
row={'asset_collection':col.name,'name':col.name,'collection':col.name,'local_origin_m':[0,0,0],'collection_instance_offset_m':[0,0,0],
     'description':col.asset_data.description,'local_min_m':lo,'local_max_m':hi,'dimensions_m':[round(hi[i]-lo[i],6) for i in range(3)],
     'objects':len(col.objects),'vertices':sum(len(o.data.vertices) for o in col.objects),'faces':sum(len(o.data.polygons) for o in col.objects),
     'materials':sorted({mat.name for o in col.objects for mat in o.data.materials}),'frontage_m':[0,round(gate_y,6)],
     'gate_closed':True,'opening_width_m':4.05,'opening_height_m':5.0}
(HERE/'manifest.json').write_text(json.dumps({'units':'metres','front':'-Y','up':'+Z','pivot':'gate center in X; centered full bounds in Y; ground Z=0','models':[row]},indent=2)+'\n')
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'North Castle.blend'),compress=True)
print('CASTLE',row,flush=True)
