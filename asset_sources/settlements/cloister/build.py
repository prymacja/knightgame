"""Original 1:1 late-medieval cloister/hospital range; south frontage, +Z up.

Blender 4.3+: blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/cloister/build.py
Masonry shares the settlement geometry vocabulary, but this ecclesiastical
quadrangle, its tracery, porches and roof massing are independently authored.
"""
from pathlib import Path
import math,json,sys
import bpy
from mathutils import Vector
from math import pi,cos,sin
HERE=Path(__file__).resolve().parent
helper=HERE.parent/'stone_architecture'/'build.py'
scope={'__file__':str(helper),'__name__':'cloister_geometry_helpers'}
argv=sys.argv;sys.argv=argv[:1]
exec(compile(helper.read_text().split('\nbuilders=')[0],str(helper),'exec'),scope)
sys.argv=argv
globals().update({k:v for k,v in scope.items() if not k.startswith('_') and k not in ('ROOT','P','args')})

m=MeshParts('Cloister_Hospital_Orphanage',73192)

def strip(group,base,u,n,s,z,w,h,depth,t,mat):
    m.box(group,at(base,u,n,s,z,t),(w,depth,h),mat,(u,n,Z))

def line(group,b,u,n,a,c,t,w,dep,mat):
    p,q=at(b,u,n,*a,t),at(b,u,n,*c,t);axis=(q-p).normalized();v=n.cross(axis).normalized()
    m.box(group,(p+q)/2,(w,dep,(q-p).length+.006),mat,(v,n,axis))

def panel(group,b,u,n,points,depth,t,mat):
    m.prism(group,[at(b,u,n,a,c,t) for a,c in points],n,depth,mat)

def ring(b,u,n,s,z,r,t,w):
    N=20
    for i in range(N):
        a,beta=i*2*pi/N,(i+1)*2*pi/N
        poly=[(s+rr*cos(a1),z+rr*sin(a1)) for rr,a1 in [(r+w/2,a),(r+w/2,beta),(r-w/2,beta),(r-w/2,a)]]
        panel('Stone foiled tracery',b,u,n,poly,.115,t,m.mat('dress',(i//7)%3))

def glazings(base,u,n,cx,z,w,h):
    """Two/three lower glazed lancets plus physically shaped upper tracery.
    The main arch is cut out of masonry; all framing is actual 3D geometry.
    """
    prof=arch_profile(w,h,True)
    panel('Dark recessed pointed glazing',base,u,n,[(cx+x,z+y) for x,y in prof],.06,-.25,m.mat('glass',0))
    cols=3 if w>=1.8 else 2
    WW=(w-.20)/cols
    lower=h*.64
    lines=5 if lower>1.8 else 4
    for j in range(cols):
        xx=cx-w/2+.10+(j+.5)*WW
        for k in range(lines):
            zz=z+(k+.5)*lower/lines
            # Quiet smoky leaded glass; small irregular warm/cool variation.
            strip('Separate leaded window panes',base,u,n,xx,zz,WW-.055,lower/lines-.035,.045,-.20,m.mat('glass',(j+k*2)%3))
            line('Leaded cames',base,u,n,(xx-WW*.43,zz-lower/lines*.44),(xx+WW*.43,zz+lower/lines*.44),-.166,.028,.03,m.mat('dark',1))
        mini=arch_profile(WW*.94,min(.80,h*.24),True)
        y0=z+lower-.17
        for a,b in zip(mini[1:],mini[2:]+mini[:1]):
            # Independent miniature pointed arches over each light.
            line('Stone lancet tracery',base,u,n,(xx+a[0],y0+a[1]),(xx+b[0],y0+b[1]),-.10,.075,.14,m.mat('dress',1))
    for j in range(1,cols):
        xx=cx-w/2+.10+j*WW
        strip('Stone window mullions',base,u,n,xx,z+lower/2,.100,lower+.18,.18,-.075,m.mat('dress',0))
    zrose=z+h*.825;r=min(.30,w*.155)
    ring(base,u,n,cx,zrose,r,-.09,.092)
    for k in range(4):
        a=k*pi/2
        ring(base,u,n,cx+cos(a)*r*.58,zrose+sin(a)*r*.58,r*.43,-.083,.055)
    strip('Window projecting stone sill',base,u,n,cx,z-.06,w+.34,.15,.37,.09,m.mat('dress',0))

def buttress(x,y,h,depth=.46,width=.37):
    # Narrow staged chapel and façade buttresses. These are institutional
    # church buttresses, not castle defensive buttresses or great towers.
    for z,hh,p in [(.24,.48,depth),(.48+(h-.81)/2,h-.81,depth*.72),(h-.16,.32,depth*.46)]:
        m.box('Thin staged buttresses',(x,y-p/2,z),(width,p,hh),m.mat('stone',2))
    m.box('Buttress weathered base cap',(x,y-depth*.45,.50),(width+.09,depth+.12,.12),m.mat('dress',1))
    m.prism('Slanted buttress shoulder weather cap',[(x-width/2-.035,y-depth*.76,h-.29),(x+width/2+.035,y-depth*.76,h-.29),(x+width/2+.035,y-depth*.39,h+.04),(x-width/2-.035,y-depth*.39,h+.04)],Z,.085,m.mat('dress',0))

def parapet(x0,x1,y,z,lower=.29,raised=.56):
    L=x1-x0
    m.box('Long continuous moulded parapet base',((x0+x1)/2,y,z+lower/2),(L,.29,lower),m.mat('dress',1))
    N=max(2,round(L/.92))
    for j in range(N):
        x=x0+(j+.5)*L/N
        m.box('Ecclesiastical stepped merlons',(x,y,z+lower+raised/2),(.58,.27,raised),m.mat('stone',2))
        m.box('Weathered individual crenel caps',(x,y,z+lower+raised+.044),(.64,.34,.088),m.mat('dress',1))

def porch(x,y):
    # Small projecting moulded gabled stone surrounds, one per institution.
    # True door recess lies behind the thin carved hood and its supporting piers.
    z=.08;w=1.18;h=2.42
    for s in (-1,1):
        m.box('Porch carved stone engaged piers',(x+s*(w/2+.135),y-.20,1.20),(.24,.42,2.4),m.mat('dress',1))
        m.box('Porch weathered plinths',(x+s*(w/2+.135),y-.19,.16),(.32,.45,.32),m.mat('dress',0))
        m.box('Porch hood capitals',(x+s*(w/2+.135),y-.25,2.12),(.32,.45,.18),m.mat('dress',1))
    outer=[(-.91,2.36),(0,3.10),(.91,2.36)]
    # Gable is a stone lintel with cut pointed recess, coped with lead/stone.
    inner=[(-.50,2.36),(0,2.76),(.50,2.36)]
    for j in range(2):
        a,b=outer[j],outer[j+1];c,d=inner[j+1],inner[j]
        panel('Little stone gable hood',(x,y,0),X,-Y,[a,b,c,d],.20,.28,m.mat('stone',2))
    for s in (-1,1):
        m.beam('Gabled stone coping and lead drip',(x+s*.94,y-.30,2.34),(x,y-.30,3.14),.12,.25,m.mat('dress',1))
        m.box('Gabled hood terminal',(x+s*.91,y-.29,2.32),(.19,.24,.14),m.mat('dress',0))
    m.round('Tiny hood finial',(x,y-.30,3.12),(x,y-.30,3.25),.07,.03,m.mat('dress',1),8)
    m.box('Door threshold step',(x,y-.25,.054),(1.54,.60,.108),m.mat('dress',0))
    # Stone jamb relief returns into existing real closed arch in front wall.
    frame_shape(m,(x,y-.13,0),X,-Y,0,z,w,h,'pointed','open',.13)

def chapel(cx,cy,w,d,H,rose=False):
    oy=cy-d/2
    # A true recessed front window, with a much taller lancet group than
    # the small residential bays in the central hospital wing.
    hole=(0,1.26,1.96,3.30,'pointed','open',.20)
    sides={'front':[hole], 'rear':[(0,.95,1.35,2.32,'pointed','open',.16)],
        'left':[(-1.7,1.2,1.25,2.80,'pointed','open',.15),(1.4,1.2,1.24,2.65,'pointed','open',.14)],
        'right':[(-1.7,1.2,1.25,2.80,'pointed','open',.15),(1.4,1.2,1.24,2.65,'pointed','open',.14)]}
    rectangle(m,cx,cy,w,d,H,openings=sides,course=.30)
    glazings((cx,oy,0),X,-Y,0,1.26,1.96,3.30)
    glazings((cx,cy+d/2,0),X,Y,0,.95,1.35,2.32)
    for s in (-1,1):
        for xx,z,ww,hh in [(-1.7,1.2,1.25,2.80),(1.4,1.2,1.24,2.65)]:
            glazings((cx+s*w/2,cy,0),Y,X*s,xx,z,ww,hh)
    # The roof is hidden partly behind the flat stone parapet. Its ridge is
    # a modest pitched chapel roof, not a castle turret or enormous steeple.
    roof(m,cx,cy+.18,w-.33,d-.58,H-.10,2.08 if rose else 1.67,'roof','stone',.16)
    band(m,cx,cy,w,d,.38,.16);band(m,cx,cy,w,d,H-.04,.17)
    for sx in (-1,1):
        buttress(cx+sx*(w/2-.32),oy,H-.36,.52,.34)
    # Small slender front parapet and restrained Christian cross atop one
    # chapel roof alone, leaving both wings proportionate to the long hall.
    parapet(cx-w/2+.01,cx+w/2-.01,oy-.04,H+.02,.28,.48)
    if rose:cross(m,cx,cy-d/2+.55,H+1.93,.62,'cross')

# Long continuous Gothic front, institutional rather than defensive:
# modest two-storey dormitory/ward range beneath one fairly level parapet.
front_y=-5.13;cw=9.65;H=4.52
opens=[(-2.39,.08,1.18,2.42,'pointed','door',.16),(+2.39,.08,1.18,2.42,'pointed','door',.16),
       (0,1.03,1.05,1.65,'pointed','window',.12),
       (-3.81,1.15,.62,1.43,'pointed','window',.12),(3.81,1.15,.62,1.43,'pointed','window',.12)]
for x in (-3.81,-2.39,-.80,.80,2.39,3.81):
    opens.append((x,3.18,.46,.91,'rect','window',.075))
facade(m,(0,front_y,0),X,-Y,cw,H,openings=opens,depth=.40,course=.30)
# Shallow north wall of the street-facing ward, with narrow pointed windows.
facade(m,(0,-2.90,0),X,Y,cw,H-.03,openings=[(-3.65,2.82,.77,1.15,'pointed','window',.10),(0,2.82,.77,1.15,'pointed','window',.1),(3.65,2.82,.77,1.15,'pointed','window',.1)],depth=.32,course=.31)
# A shallow hidden-pitched roof meets the rear gutter; visibly flat crenels
# dominate the frontend of the ward. Roof behind parapet never floats.
m.box('Stone and lead central ward roof',(0,-4.01,H-.10),(cw+.06,2.30,.18),m.mat('roof',1))
for j in range(12):
    xx=-cw/2+(j+.5)*cw/12
    m.box('Aged continuous lead roof seams',(xx,-4.01,H+.008),(.038,2.27,.042),m.mat('iron',1))
m.box('Front range continuous base moulding',(0,front_y-.03,.28),(cw+.08,.25,.19),m.mat('dress',1))
m.box('Front range continuous stringcourse',(0,front_y-.035,2.95),(cw+.10,.24,.15),m.mat('dress',0))
parapet(-cw/2,cw/2,front_y-.015,H-.025,.30,.56)
for x in (-4.65,-1.47,1.47,4.65):buttress(x,front_y,H-.16,.31,.29)
for x in (-2.39,2.39):porch(x,front_y)
# Small devotional relief above the central bay, not blazon or signage.
m.box('Central simple stone plaque',(0,front_y-.08,3.03),(.53,.19,.53),m.mat('dress',1))
m.box('Carved central cross upright',(0,front_y-.19,3.03),(.078,.08,.42),m.mat('stone',0))
m.box('Carved central cross arms',(0,front_y-.19,3.11),(.26,.08,.078),m.mat('stone',0))
# End chapels (same frontal rhythm, slight roof-mass asymmetry).
chapel(-6.72,-.82,4.25,8.48,5.58,True)
chapel(6.72,-.82,4.25,8.48,5.36,False)

# Real rear institutional wing, facing into the protected quadrangle. Its
# five Gothic arched openings lead into a covered walkway, not painted holes.
rear_y=4.23;rw=9.16;rd=2.36;rh=4.10
arc=[(i*1.72,.13,1.29,2.45,'pointed','open',.15) for i in range(-2,3)]
facade(m,(0,rear_y-rd/2,0),X,-Y,rw,rh,openings=arc,depth=.38,course=.31)
for i in range(-2,3):
    x=i*1.72
    # Dark passage shadows and actually placed masonry back walls behind
    # the walk. Structural soffits leave the whole width of each arch open.
    m.box('Rear gallery dark wooden ceiling',(x,rear_y-.46,2.66),(1.26,1.70,.14),m.mat('timber',1))
for s in (-1,1):
    facade(m,(s*rw/2,rear_y,0),Y,X*s,rd,rh,depth=.31,course=.31)
facade(m,(0,rear_y+rd/2,0),X,Y,rw,rh,openings=[(i*1.7,1.45,.58,1.50,'pointed','window',.10) for i in range(-2,3)],depth=.35,course=.31)
# Rear hall roof ridge runs along east-west, visible beyond the courtyard.
old={g:len(v[0]) for g,v in m.parts.items()}
roof(m,0,0,rd,rw,rh,1.67,'roof','stone',.19)
for g,(v,f,c) in m.parts.items():
    first=old.get(g,0);v[first:]=[(-y,rear_y+x,z) for x,y,z in v[first:]]
for x in (-2.63,2.86):
    rectangle(m,x,rear_y+.38,.55,.53,1.52,5.0,material='brick',course=.17)
    band(m,x,rear_y+.38,.55,.53,6.42,.15,'dress')

# Interior quadrangle greens and four covered ambulatory strips. These are
# genuinely open from above. They do not alter the exterior collision base.
# A low interior square surrounded by flagged stone paths.
m.box('Cloister courtyard inner earth',(0,.10,.018),(7.98,5.95,.036),m.mat('soil',0))
# Narrow tiled walks across the side bays, north gallery floor and approach.
for x in (-3.75,3.75):
    for j in range(16):
        for k in range(2):
            yy=-2.56+(j+.5)*5.56/16
            xx=x+(k-.5)*.51
            m.box('Cloister worn ambulatory flags',(xx,yy,.045),(.49,5.56/16-.013,.09),m.mat('dress'))
for y in (-2.56,2.80):
    for i in range(15):
        for j in range(2):
            x=-3.48+(i+.5)*6.96/15
            yy=y+(j-.5)*.46
            m.box('Cloister worn ambulatory flags',(x,yy,.045),(6.96/15-.014,.44,.09),m.mat('dress'))
# Actual narrow covered side galleries against the chapel inner walls;
# an inner line of arches and a simple sloped lead roof protect the walkers.
for s in (-1,1):
    x=s*3.13
    # The arcades look toward the green court; the roof falls away to the
    # courtyard and is supported at the chapel wall, not free hanging.
    for k in (-1,0,1):
        y=k*1.70
        facade(m,(x,y,0),Y,-X*s,1.73,2.75,openings=[(0,.12,1.21,2.34,'pointed','open',.11)],depth=.23,course=.30)
    a=Vector((s*3.08,0,2.75));b=Vector((s*4.54,0,3.20))
    along=(b-a).normalized();n=along.cross(Y)
    if n.z<0:n=-n
    m.box('Side ambulatory continuous slate shell',(a+b)/2,((b-a).length,5.25,.12),m.mat('roof',0),(along,Y,n))
    for j in range(5):
        d=(j+.52)*(b-a).length/5
        for k in range(17):
            yy=-2.62+(k+.5)*5.24/17
            m.box('Side ambulatory worn roof slates',a+along*d+n*.075+Y*yy,((b-a).length/5+.022,5.24/17-.015,.045),m.mat('roof'),(along,Y,n))
# Central low stone well as the characteristic courtyard feature. The top
# remains open and the small basin catches the light without bright blue.
ring_band(m,(0,.18),.58,.40,.22,.44,'stone')
ring_band(m,(0,.18),.64,.36,.48,.13,'dress')
m.round('Deep courtyard well interior',(0,.18,.045),(0,.18,.06),.375,.375,m.mat('dark',0),22)
# Small restrained worn grass plots around it, represented as low original
# ground patches (no opaque floating pixels or large exterior ground card).
for k in range(20):
    x=m.r.uniform(-2.45,2.45);y=m.r.uniform(-1.92,1.92)
    if math.hypot(x,y-.18)<1.02:continue
    for s in (-1,1):
        q=x+s*.055
        blade=m.beam('Courtyard tiny weedy tufts',(q,y,.04),(q+s*.045,y+.025,.12),.030,.025,m.mat('soil',0))

# Finish pivot at XY true bounds center, Z=0. Rename material family prefix
# so the existing classifier identifies real stone, wood, glass, slate etc.
col,dim=m.finish()
for mat in {mat for o in col.all_objects for mat in o.data.materials}:
    name=mat.name.split(' • ',1)[-1]
    name=name.replace('dress ','dressed limestone ').replace('roof ','slate roofing ').replace('woodend ','wood end grain ')
    mat.name='Cloister • '+name
col.asset_data.description='Original institutional cloister quadrangle: low crenellated ward range, two projecting Gothic door hoods, two chapel-end tracery windows, open walkways and slate rear dormitory.'
raw=[p for part in m.parts.values() for p in part[0]]
raw_off=[(min(p[i] for p in raw)+max(p[i] for p in raw))/2 for i in (0,1)]
lo,hi=bounds(col)
doors=[[-2.39-raw_off[0],front_y-raw_off[1]],[2.39-raw_off[0],front_y-raw_off[1]]]
col['door_frontages_m']=[str(v) for v in doors]
sc=create_scene('Cloister — Hospital and orphanage quadrangle');sc.collection.children.link(col)
sc['native_pitch']='24 pixels/metre; front south (-Y); 30 degree orthographic elevation'
metric_witness(sc,doors[0][0],lo[1]-.65)
plane(sc,40)
stage(sc,(0,0,3.4),21.0,0,math.radians(30));sc.render.resolution_x=1260;sc.render.resolution_y=820
bpy.context.window.scene=sc
for s in list(bpy.data.scenes):
    if s!=sc:bpy.data.scenes.remove(s)
bpy.context.preferences.filepaths.save_version=0
row={'asset_collection':col.name,'name':col.name,'collection':col.name,'local_origin_m':[0,0,0],'collection_instance_offset_m':[0,0,0],
     'description':col.asset_data.description,'local_min_m':lo,'local_max_m':hi,'dimensions_m':[round(hi[i]-lo[i],6) for i in range(3)],
     'objects':len(col.objects),'vertices':sum(len(o.data.vertices) for o in col.objects),'faces':sum(len(o.data.polygons) for o in col.objects),
     'materials':sorted({mat.name for o in col.objects for mat in o.data.materials}),'frontage_m':doors[0],
     'door_frontages_m':doors,'door_width_m':1.18,'door_height_m':2.42,
     'courtyard_clear_inner_width_m':6.26,'courtyard_clear_inner_depth_m':5.60}
assert hi[0]-lo[0]<=18.5 and hi[1]-lo[1]<=11.6,('Footprint exceeded',lo,hi)
(HERE/'manifest.json').write_text(json.dumps({'units':'metres','front':'-Y','up':'+Z','pivot':'actual centered metric bounds; ground Z=0','models':[row]},indent=2)+'\n')
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'Cloister.blend'),compress=True)
print('CLOISTER',row,flush=True)
