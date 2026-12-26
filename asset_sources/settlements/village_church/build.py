"""Small original rural medieval stone parish church, metric Blender source.

blender -b -t 2 --python-exit-code 1 --python asset_sources/settlements/village_church/build.py
Derives the real architectural vocabulary of the existing wayside chapel,
parish church and Romanesque church helpers without rescaling those models.
The new dimensions, rubble stones, squat belfry and little chancel are authored
at real human scale and have their own editable geometry.
"""
from pathlib import Path
import math,json,sys
import bpy
from mathutils import Vector
from math import pi,cos,sin
HERE=Path(__file__).resolve().parent
helper=HERE.parent/'stone_architecture'/'build.py'
scope={'__file__':str(helper),'__name__':'village_church_geometry'}
argv=sys.argv;sys.argv=argv[:1]
exec(compile(helper.read_text().split('\nbuilders=')[0],str(helper),'exec'),scope)
sys.argv=argv
globals().update({k:v for k,v in scope.items() if not k.startswith('_') and k not in ('ROOT','P','args')})

m=MeshParts('Village_Stone_Parish_Church',72835)

def rubble_wall(base,u,n,L,z0,h,ops=(),depth=.35,course=.30):
    """True open apertures cut into structural walls; polygonal fieldstone
    facings, not a clean rectangular brick grid. Larger split stone faces
    and a continuous darker lime/mortar core remain legible at native pitch.
    """
    rows=max(2,round(h/course));row_h=h/rows
    for j in range(rows):
        low=z0+j*row_h;high=low+row_h
        holes=[x for op in ops if (x:=opening_extent(op[:5],low,high)) is not None]
        for a,b in split_intervals(-L/2,L/2,holes):
            if b-a<.025:continue
            m.box('Structural mortared rubble core',at(base,u,n,(a+b)/2,(low+high)/2,-depth/2),(b-a,depth,row_h),m.mat('mortar'),(u,n,Z))
            t=a
            while t<b-.025:
                ww=m.r.uniform(.24,.69)*(0.65 if j%2==0 and t==a else 1)
                end=min(b,t+ww);g=.018;wid=end-t
                if wid>.073:
                    # Slightly battered hand-split fieldstone edge profile.
                    x0=t+g*.6;x1=end-g*.6;z1=high-g*.54;zlo=low+g*.54
                    q=min(wid*.22,.068);v=min(row_h*.22,.047)
                    def jitter(a):return m.r.uniform(.3,1.0)*a
                    pts=[(x0+jitter(q),zlo),(x1-jitter(q),zlo+m.r.uniform(-.005,.009)),
                         (x1,zlo+jitter(v)),(x1-m.r.uniform(-.004,.012),z1-jitter(v)),
                         (x1-jitter(q),z1),(x0+jitter(q),z1+m.r.uniform(-.005,.005)),
                         (x0,z1-jitter(v)),(x0+m.r.uniform(-.004,.008),zlo+jitter(v))]
                    # The whole stone is irregularly proud of the coarse
                    # mortar, with a tiny real surface depth variation.
                    proud=m.r.uniform(.014,.047);th=m.r.uniform(.039,.071)
                    m.prism('Hand-split irregular fieldstone facings',[at(base,u,n,x,z,proud) for x,z in pts],n,th,m.mat('stone'))
                t=end

def rubble_face(base,u,n,L,h,z0=0,opens=(),course=.30,depth=.35):
    rubble_wall(base,u,n,L,z0,h,opens,depth,course)
    for o in opens:
        frame_shape(m,base,u,n,*o[:4],o[4],o[5],trim=o[6] if len(o)>6 else .12)

def rubble_rect(x,y,w,d,h,z0=0,opens=None,course=.30):
    opens=opens or {}
    for f,base,u,n,L in [('front',(x,y-d/2,0),X,-Y,w),('rear',(x,y+d/2,0),X,Y,w),('left',(x-w/2,y,0),Y,-X,d),('right',(x+w/2,y,0),Y,X,d)]:
        rubble_face(base,u,n,L,h,z0,opens.get(f,()),course)

def little_sill(x,y,w,d,z=.085):
    m.box('Worn low stone entrance step',(x,y,z),(w,d,.17),m.mat('dress',1))
    # A thin, uneven upper lip, firmly joined into the threshold.
    for j in range(4):
        xx=x-w/2+(j+.5)*w/4
        m.box('Split entrance tread flags',(xx,y-.027,z+.072),(w/4-.013,d-.055,.035),m.mat('stone',(j+2)%7))

# Low rough-stone nave, narrow windows and a simple steep local slate roof.
nw,nd,nh=5.55,6.65,3.14;ny=.05
sidewins=[(-2.01,1.23,.65,1.34,'pointed','window',.11),(0.80,1.27,.64,1.32,'round','window',.10)]
nopen={'front':[(-2.02,1.18,.53,1.42,'round','window',.105),(2.02,1.18,.55,1.41,'pointed','window',.11)],
       'left':sidewins,'right':[(-2.02,1.25,.62,1.35,'round','window',.11),(.79,1.23,.66,1.4,'pointed','window',.11)],
       'rear':[(-1.75,1.35,.49,1.19,'round','window',.09),(1.75,1.36,.51,1.19,'round','window',.09)]}
rubble_rect(0,ny,nw,nd,nh,opens=nopen,course=.28)
# Dressed corners only at vulnerable openings; most of the building is
# visibly rough fieldstone. Short staged buttresses, not grand flyers.
for s in (-1,1):
    for y in (-2.77,1.92):stepped_buttress(m,s*nw/2,y,s,2.38)
    # A single eaves course under the soft weathered slate.
    m.box('Small projecting nave eaves course',(s*(nw/2+.03),ny,nh-.09),(.22,nd-.12,.15),m.mat('stone',1))
foot(m,0,ny,nw,nd)
roof(m,0,ny,nw,nd,nh,2.02,'roof','stone',.22)

# Compact lower chancel at the east end, with its own small pitched roof.
cw,cd,ch=3.73,2.08,2.78;cy=4.32
copen={'rear':[(0,.91,.93,1.54,'pointed','window',.135)],
       'left':[(0,1.06,.53,1.22,'round','window',.09)],
       'right':[(0,1.06,.54,1.22,'round','window',.10)]}
rubble_rect(0,cy,cw,cd,ch,opens=copen,course=.27)
foot(m,0,cy,cw,cd);roof(m,0,cy,cw,cd,ch,1.48,'roof','stone',.16)
# One modest small stone cross at the east gable instead of decorative mass.
cross(m,0,cy+cd/2-.04,ch+1.54,.35,'cross',.22)

# The west bell tower remains the same modest rural footprint, but is
# visibly taller than the nave. A genuine 2.95m fieldstone shaft extension
# carries the bell chamber and roof upward rather than stretching the image.
tw,td,lower_th=2.78,2.48,5.47;ty=-3.65
tower_extra=2.95;th=lower_th+tower_extra
wall_y=ty-td/2
# Preserve the actual lower portal, lower wall dimensions and ground step.
# The additional story has narrow slit lights and carries the old belfry
# opening geometry at its new height. Rubble masonry remains metre-sized.
lower_ops={'front':[(0,.085,1.18,2.28,'round','door',.17),(0,3.03,.43,1.00,'round','window',.10)]}
rubble_rect(0,ty,tw,td,lower_th,opens=lower_ops,course=.29)
upper_ops={'front':[(0,5.65,.46,.99,'round','window',.095),(0,4.21+tower_extra,.96,1.08,'round','open',.145)],
    'rear':[],
    'left':[(-.35,4.21+tower_extra,.85,1.08,'round','open',.145)],
    'right':[(-.35,4.21+tower_extra,.85,1.08,'round','open',.145)]}
rubble_rect(0,ty,tw,td,tower_extra,z0=lower_th,opens=upper_ops,course=.29)
# Sparse dressed quoins at the tower corners (not smooth carved pilasters).
# Additional rows are actual new stonework.
quoins(m,0,ty,tw,td,lower_th)
quoins(m,0,ty,tw,td,tower_extra,z0=lower_th)
# Plain stringcourses mark structural stories and the raised belfry.
for z in (2.79,5.39,4.06+tower_extra,5.40+tower_extra):band(m,0,ty,tw,td,z,.13,'stone')
foot(m,0,ty,tw,td)
for s in (-1,1):
    for yy in (wall_y+.22,ty+.78):
        stepped_buttress(m,s*tw/2,yy,s,1.83)
# The original recessed oak leaf and modest outer arch dress stay at their
# physical original positions. So do the approach and threshold footprints.
frame_shape(m,(0,wall_y-.025,0),X,-Y,0,.085,1.18,2.28,'round','open',.225)
little_sill(0,wall_y-.16,1.52,.47)
# Actual suspended bronze bell, raised with its whole open chamber.
# Keep crown, skirt and lip on one common physical bell axis.
m.box('Bell chamber lower timber platform',(0,ty,4.17+tower_extra),(tw-.4,td-.4,.13),m.mat('timber',0))
bell_y=ty-.62
m.beam('Old oak bell axle',(-1.06,bell_y,5.14+tower_extra),(1.06,bell_y,5.14+tower_extra),.13,.14,m.mat('timber',1))
for s in (-1,1):
    m.beam('Bell frame vertical supports',(s*.82,bell_y,4.24+tower_extra),(s*.82,bell_y,5.12+tower_extra),.14,.14,m.mat('timber',0))
m.round('Weathered bronze bell crown',(0,bell_y,4.88+tower_extra),(0,bell_y,5.13+tower_extra),.245,.124,m.mat('bell',1),20)
m.round('Weathered bronze bell skirt',(0,bell_y,4.50+tower_extra),(0,bell_y,4.91+tower_extra),.37,.245,m.mat('bell',0),24)
m.round('Bell rolled lip',(0,bell_y,4.47+tower_extra),(0,bell_y,4.53+tower_extra),.40,.37,m.mat('bell',1),24)
m.round('Suspended bell clapper',(0,bell_y,4.39+tower_extra),(0,bell_y,4.56+tower_extra),.043,.056,m.mat('iron',0),10)
roof_hip(m,0,ty,tw,td,th,1.14,'tile',.19)
# The original warmer weathered cap and pale stone cross now stand above the
# slate nave in the native 30-degree camera.
cross(m,0,ty,th+1.23,.47,'dress',.28)

# Ground-level weathering is physical: darker worn strip at foot, a few
# faceted stones at the threshold and occasional low stone spalls. Nothing
# extends as a random pixel outside the true construction.
for s in (-1,1):
    for j in range(16):
        yy=-2.89+j*.38
        w=.16+m.r.uniform(.01,.08)
        m.box('Subtle darker footing stone replacements',(s*(nw/2+.046),yy,.16),(.11,w,.16),m.mat('stone',5))
# Finish with source metric ground anchor and exact conservative bounds.
raw=[p for part in m.parts.values() for p in part[0]]
raw_off=[(min(p[i] for p in raw)+max(p[i] for p in raw))/2 for i in (0,1)]
col,dim=m.finish()
for mat in {mat for o in col.all_objects for mat in o.data.materials}:
    name=mat.name.split(' • ',1)[-1]
    name=name.replace('dress ','dressed limestone ').replace('roof ','slate roofing ').replace('woodend ','wood end grain ')
    mat.name='Village Church • '+name
col.asset_data.description='Original compact rough fieldstone medieval village parish church, low slate-roofed nave and chancel, tall west belfry with true suspended bell and recessed oak door.'
lo,hi=bounds(col)
frontage=[-raw_off[0],wall_y-raw_off[1]]
col['frontage_m']=frontage
sc=create_scene('Village stone parish church — rural human scale');sc.collection.children.link(col)
sc['native_pitch']='24 pixels/metre; front south (-Y); 30 degree orthographic elevation'
metric_witness(sc,.81,lo[1]-.65)
plane(sc,30)
stage(sc,(0,0,4.0),15.8,0,math.radians(30));sc.render.resolution_x=1024;sc.render.resolution_y=900
bpy.context.window.scene=sc
for sn in list(bpy.data.scenes):
    if sn!=sc:bpy.data.scenes.remove(sn)
bpy.context.preferences.filepaths.save_version=0
row={'asset_collection':col.name,'name':col.name,'collection':col.name,'description':col.asset_data.description,'local_origin_m':[0,0,0],'collection_instance_offset_m':[0,0,0],
     'local_min_m':lo,'local_max_m':hi,'dimensions_m':[round(hi[i]-lo[i],6) for i in range(3)],'objects':len(col.objects),
     'vertices':sum(len(o.data.vertices) for o in col.objects),'faces':sum(len(o.data.polygons) for o in col.objects),
     'materials':sorted({mat.name for o in col.objects for mat in o.data.materials}),'frontage_m':frontage,
     'door_width_m':1.18,'door_height_m':2.28,'tower_masonry_extension_m':tower_extra,'belfry_masonry_height_m':th,'exterior_only':True}
assert row['dimensions_m'][:2]==[6.8,10.9] and 9.9<=row['dimensions_m'][2]<=10.3,('unexpected rural scale',row)
assert abs(frontage[0])<1e-4 and abs(frontage[1]+5.055)<.00001,('changed entrance frontage',frontage)
(HERE/'manifest.json').write_text(json.dumps({'units':'metres','front':'-Y','up':'+Z','pivot':'actual centered metric bounds; ground Z=0','models':[row]},indent=2)+'\n')
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'Village Church.blend'),compress=True)
print('VILLAGE CHURCH',row,flush=True)
