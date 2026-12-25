"""Generate editable late-medieval street and country Blender props.
Run: blender -b --python build.py -- --output-dir <dir> [--preview-dir <dir>]
All asset collections have identity local coordinates: +Z up, -Y frontage,
origin (0,0,0) at footprint centre, 1 Blender unit = 1 metre.
"""
import argparse, json, math, random, sys
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

ARGS = argparse.ArgumentParser()
ARGS.add_argument('--output-dir', type=Path, default=Path(__file__).parent)
ARGS.add_argument('--preview-dir', type=Path)
ARGS.add_argument('--preview-engine', choices=['BLENDER_EEVEE_NEXT','CYCLES','BLENDER_WORKBENCH'], default='CYCLES')
ARGS.add_argument('--preview-size', type=int, default=1780)
args = ARGS.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
args.output_dir.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(54321)
rng = random.Random(54321)
TAU = math.tau
MATS = {}

def srgb(hexstr):
    rgb = [int(hexstr[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4 for c in rgb)

def material(name, dark, light, rough=.88, metal=0, scale=7, stretch=(1,1,1), bump=.12):
    m=bpy.data.materials.new(name); m.diffuse_color=(*srgb(light),1); m.use_nodes=True
    m.roughness=rough; m.metallic=metal
    n=m.node_tree.nodes; l=m.node_tree.links; bs=n.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=m.diffuse_color; bs.inputs['Roughness'].default_value=rough; bs.inputs['Metallic'].default_value=metal
    tc=n.new('ShaderNodeTexCoord'); tc.label='Local procedural surface / no external map'; tc.location=(-670,0)
    mapping=n.new('ShaderNodeVectorMath'); mapping.operation='MULTIPLY'; mapping.inputs[1].default_value=stretch; mapping.location=(-475,0)
    noise=n.new('ShaderNodeTexNoise'); noise.inputs['Scale'].default_value=scale; noise.inputs['Detail'].default_value=2.; noise.inputs['Roughness'].default_value=.73; noise.location=(-260,0)
    ramp=n.new('ShaderNodeValToRGB'); ramp.color_ramp.elements[0].position=.2; ramp.color_ramp.elements[0].color=(*srgb(dark),1); ramp.color_ramp.elements[1].position=.82; ramp.color_ramp.elements[1].color=(*srgb(light),1); ramp.location=(-10,60)
    b=n.new('ShaderNodeBump'); b.inputs['Strength'].default_value=bump; b.inputs['Distance'].default_value=.025; b.location=(-10,-160)
    l.new(tc.outputs['Generated'],mapping.inputs[0]);l.new(mapping.outputs[0],noise.inputs['Vector']);l.new(noise.outputs['Fac'],ramp.inputs['Fac']);l.new(ramp.outputs['Color'],bs.inputs['Base Color']);l.new(noise.outputs['Fac'],b.inputs['Height']);l.new(b.outputs['Normal'],bs.inputs['Normal'])
    MATS[name]=m; return m

# Broad related material families, closely related values; thresholding and
# dithering are deferred to the same later native sprite bake as other props.
stone=[material('Limestone · weathered '+str(i+1),d,l,scale=5,bump=.18) for i,(d,l) in enumerate([('595649','a19a82'),('514e45','89816d'),('625b47','a59879'),('514e3f','96896c'),('485041','858870'),('5e5853','978c7a')])]
mortar=material('Deep lime mortar','4a463d','696254',scale=8)
wood=[material('Oak · split timber '+str(i+1),d,l,scale=5,stretch=(5,5,.45),bump=.12) for i,(d,l) in enumerate([('392a20','78614a'),('3b3024','82664c'),('47372a','90745a'),('30271e','695542')])]
wood_h=[material('Oak · horizontal grain '+str(i+1),d,l,scale=5,stretch=(.45,5,5),bump=.12) for i,(d,l) in enumerate([('392a20','78614a'),('3b3024','82664c'),('47372a','90745a'),('30271e','695542')])]
endgrain=material('Oak · pale worn endgrain','72604a','ac936c',scale=6,bump=.12)
bark=material('Bark · grey brown','403a2c','776852',scale=12,stretch=(5,5,.5),bump=.25)
wicker=[material('Hazel rods '+str(i+1),d,l,scale=4) for i,(d,l) in enumerate([('67543a','a58c61'),('59462e','8f7650'),('514430','937e58')])]
iron=material('Iron · dulled wrought','353a37','69706a',.67,.6,12,bump=.1)
rope=material('Hemp rope','685a3b','b3a078',.95,scale=12,bump=.23)
water=material('Water · dark well / trough','202e24','485c4c',.48,.15,scale=3,bump=.03)
shingle=[material('Shingle · mossed oak '+str(i+1),d,l,scale=6,stretch=(3,.5,4)) for i,(d,l) in enumerate([('494535','777359'),('554939','887458'),('413d30','6f6b51'),('4b4c37','83836a')])]
cloth=material('Linen · old ochre','73674b','b8a989',.96,scale=8,bump=.05)
cloth_rust=material('Linen · madder faded','704a39','9b7156',.96,scale=8,bump=.05)
cloth_olive=material('Linen · moss faded','55573d','8b8961',.96,scale=8,bump=.05)
produce=[material('Cabbage','46513a','778262',scale=4),material('Turnip','8a8064','c2b9a2'),material('Apple','6e4932','a16a48'),material('Onion','8b7655','c3aa76')]

C=None
MODEL_META=[]

def mesh(name,verts,faces,mat,bevel=0,material_indices=None):
    me=bpy.data.meshes.new(name+'.mesh');me.from_pydata(verts,[],faces);me.update()
    if me.polygons:
        bm=bmesh.new();bm.from_mesh(me);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(me);bm.free()
    ob=bpy.data.objects.new(name,me);C.objects.link(ob)
    if isinstance(mat,list):
        for m in mat:me.materials.append(m)
        if material_indices is not None:
            for f,idx in zip(me.polygons,material_indices):f.material_index=idx
    elif mat:me.materials.append(mat)
    if bevel:
        mod=ob.modifiers.new('Worn edges','BEVEL');mod.width=bevel;mod.segments=1;mod.affect='EDGES';mod.limit_method='ANGLE'
        mod=ob.modifiers.new('Weighted planes','WEIGHTED_NORMAL');mod.keep_sharp=True
    return ob

def box(name,loc,dimensions,mat,bevel=.012,rot=None):
    x,y,z=[d/2 for d in dimensions]
    ob=mesh(name,[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)],[(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],mat,bevel)
    ob.location=loc
    if rot:ob.rotation_euler=rot
    return ob

def beam(name,a,b,width,depth=None,mat=None,bevel=.008):
    a,b=Vector(a),Vector(b);delta=b-a
    ob=box(name,(a+b)*.5,(width,depth or width,delta.length),mat or rng.choice(wood),bevel)
    ob.rotation_euler=delta.to_track_quat('Z','Y').to_euler();return ob

def ringmesh(name,r1,r2,z0,z1,mat,n=24,offset=(0,0),bevel=.003):
    # actual annular cross section, not a solid cylinder with painted hole
    verts=[]
    for r,z in [(r1,z0),(r2,z0),(r1,z1),(r2,z1)]:
        verts.extend((offset[0]+r*math.cos(TAU*i/n),offset[1]+r*math.sin(TAU*i/n),z) for i in range(n))
    faces=[]
    for i in range(n):
        j=(i+1)%n
        faces += [(i,j,n+j,n+i),(2*n+i,3*n+i,3*n+j,2*n+j),(i,2*n+i,2*n+j,j),(n+i,n+j,3*n+j,3*n+i)]
    return mesh(name,verts,faces,mat,bevel)

def cylinder(name,a,b,r1,r2=None,mat=None,n=12,caps=True):
    a,b=Vector(a),Vector(b);length=(b-a).length; r2=r1 if r2 is None else r2
    verts=[(r*math.cos(i*TAU/n),r*math.sin(i*TAU/n),z) for r,z in [(r1,-length/2),(r2,length/2)] for i in range(n)]
    faces=[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    if caps:faces += [tuple(reversed(range(n))),tuple(range(n,2*n))]
    ob=mesh(name,verts,faces,mat or rng.choice(wood));ob.location=(a+b)*.5;ob.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler();return ob

def stroke(name,points,r,mat,res=1):
    cu=bpy.data.curves.new(name+'.curve','CURVE');cu.dimensions='3D';cu.resolution_u=1;cu.bevel_depth=r;cu.bevel_resolution=res;cu.use_fill_caps=True
    sp=cu.splines.new('POLY');sp.points.add(len(points)-1)
    for p,v in zip(sp.points,points):p.co=(*v,1)
    ob=bpy.data.objects.new(name,cu);C.objects.link(ob);cu.materials.append(mat);return ob

def torus_xy(name,x,y,z,r,minor,mat,n=32):
    return stroke(name,[(x+r*math.cos(i*TAU/n),y+r*math.sin(i*TAU/n),z) for i in range(n+1)],minor,mat)

def peg(name,loc,mat=iron,r=.014):
    return cylinder(name,loc,(loc[0],loc[1]-.02,loc[2]),r,mat=mat,n=8)

def start(name,category,summary,refs):
    global C
    C=bpy.data.collections.new(name); C.use_fake_user=True; C.asset_mark(); C.asset_data.description=summary
    for tag in [category,'settlement','medieval','1m', 'Vermis source']:
        C.asset_data.tags.new(tag)
    C['asset_front']='-Y'; C['asset_up']='+Z'; C['units']='1 Blender unit = 1 m'; C['ground_pivot']=(0.,0.,0.)
    MODEL_META.append(dict(name=name,collection_name=name,category=category,summary=summary,references=refs,collection=C,origin_m=[0.,0.,0.],instance_offset_m=[0.,0.,0.]));return C

def wedge(name,ri,ro,a,b,z0,z1,mat,offset=(0,0),variation=.009):
    # Slightly irregular faceted masonry, with an actual radial inner wall.
    angles=[a,(a+b)*.5,b];verts=[]
    for z in [z0,z1]:
        for r in [ri,ro]:
            for th in angles:
                rr=r+rng.uniform(-variation,variation)
                verts.append((offset[0]+rr*math.cos(th),offset[1]+rr*math.sin(th),z+rng.uniform(-variation*.5,variation*.5)))
    faces=[]
    for i in range(2):
        j=i+1
        faces += [(i,i+3,j+3,j),(i+6,j+6,j+9,i+9),(i,j,j+6,i+6),(i+3,i+9,j+9,j+3)]
    faces += [(0,6,9,3),(2,5,11,8)]
    return mesh(name,verts,faces,mat,.006)

def masonry_well(x=0,y=0,r=.68,h=.75):
    # Dark watertight inner shaft, 0.63 m visible recession to water.
    # Ground pivot remains at grade; later bake may use true below-ground extension.
    ri=r-.215
    ringmesh('Deep shaft lining',ri+.018,r-.075,0,h-.065,mortar,n=32,offset=(x,y))
    for k in range(4):
        n=9 if k<3 else 11
        t=k*(.5*TAU/n)
        z=.018+k*(h-.10)/4
        for i in range(n):
            a=t+i*TAU/n+.019;b=t+(i+1)*TAU/n-.019
            wedge('Rounded ashlar course %d'%k,ri,r+rng.uniform(-.015,.028),a,b,z,z+(h-.10)/4-.014,rng.choice(stone),offset=(x,y),variation=.011)
    # Thick separate coping blocks, visibly rounded rim and real opening.
    n=11
    for i in range(n):
        a=i*TAU/n+.012;b=(i+1)*TAU/n-.012
        wedge('Worn coping',ri-.023,r+.055,a,b,h-.11,h,rng.choice(stone),offset=(x,y),variation=.007)
    cylinder('Recessed water surface',(x,y,.045),(x,y,.065),ri+.005,mat=water,n=32)
    return (ri,r,h)

def bucket(x,y,z=0,r=.17,h=.30,handle=True,label='Bucket'):
    n=13;rs=[r*.77,r]; zs=[z,z+h]; thick=.025
    # Tapered separate staves, with small gaps and banding, true inner cavity.
    for i in range(n):
        a=i*TAU/n+.012;b=(i+1)*TAU/n-.012;v=[]
        for rr,zz in zip(rs,zs):
            for r0 in [rr,rr-thick]:
                v += [(x+r0*math.cos(a),y+r0*math.sin(a),zz),(x+r0*math.cos(b),y+r0*math.sin(b),zz)]
        mesh(label+' · oak stave',v,[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)],rng.choice(wood),.002)
    cylinder(label+' base',(x,y,z+.016),(x,y,z+.04),r*.77-thick*.3,mat=endgrain,n=n)
    for tz in [.055,.76,.93]:
        z0=z+h*tz; rr=r*(.77+.23*tz)
        ringmesh(label+' forged hoop',rr-.005,rr+.009,z0-.010,z0+.010,iron,26,(x,y),.001)
    if handle:
        pts=[]
        for j in range(19):
            a=math.pi*j/18;pts.append((x+r*math.cos(a),y,z+h-.035+r*.95*math.sin(a)))
        stroke(label+' articulated bail',pts,.010,iron)
    return h

def barrel(x,y,z=0,r=.32,h=.86,lid=False,label='Barrel'):
    n=16;profile=[(0,.82),(.10,.94),(.50,1),(.90,.94),(1,.82)];th=.033
    for i in range(n):
        a=i*TAU/n+.009;b=(i+1)*TAU/n-.009;v=[]
        for p,rad in profile:
            for rr in [r*rad,r*rad-th]:v.extend([(x+rr*math.cos(a),y+rr*math.sin(a),z+h*p),(x+rr*math.cos(b),y+rr*math.sin(b),z+h*p)])
        f=[(0,1,3,2),(16,18,19,17)]
        for k in range(4):
            j=4*k;l=j+4
            f += [(j,l,l+1,j+1),(j+2,j+3,l+3,l+2),(j,j+2,l+2,l),(j+1,l+1,l+3,j+3)]
        mesh(label+' split stave',v,f,rng.choice(wood),.003)
    cylinder(label+' wooden base',(x,y,z+.015),(x,y,z+.055),r*.82-.005,mat=endgrain,n=n)
    for q,p in [(0.064,.90),(.225,.96),(.775,.96),(.936,.90)]:
        ringmesh(label+' iron band',r*p-.006,r*p+.012,z+h*q-.013,z+h*q+.013,iron,n*2,(x,y),.002)
    if lid:
        cylinder(label+' fitted lid',(x,y,z+h-.045),(x,y,z+h-.018),r*.82-.022,mat=endgrain,n=n)
        for j in range(-2,3):
            xx=j*r*.23; half=math.sqrt(max(0,(r*.82-.026)**2-xx*xx))
            box(label+' lid seam',(x+xx,y,z+h-.016),(.006,half*2,.002),wood[3],0)
    else:
        cylinder(label+' water',(x,y,z+h*.60),(x,y,z+h*.61),r-th-.01,mat=water,n=n*2)

def roof(w,d,z,peak,matset=shingle):
    # Gable runs along X; staggered hand-split shingles overlap each other.
    span=d/2; cols=max(5,int(w/.19));rows=max(4,int(math.hypot(span,peak)/.23))
    pitch=math.atan2(peak,span)
    for s in [-1,1]:
        # coherent planking below individual overlapping shingle geometry
        a=s*span;r=(pitch if s==-1 else -pitch)
        box('Roof plane',(0,a*.50,z+peak*.5),(w,math.hypot(span,peak),.055),wood[3],.005,(r,0,0))
        for iy in range(rows):
            t=(iy+.5)/rows
            yy=s*span*(1-t);zz=z+peak*t+.038
            for ix in range(cols):
                xx=-w/2+(ix+.5)*w/cols+(.028 if iy%2 else -.028)
                box('Overlapped oak shingle',(xx,yy,zz),(w/cols*.98,math.hypot(span,peak)/rows*1.18,.047),rng.choice(matset),.004,(r,0,0))
    cylinder('Rounded ridge roll',(-w/2-.04,0,z+peak+.045),(w/2+.04,0,z+peak+.045),.065,mat=wood[2],n=8)
    for sx in [-1,1]:
        for sy in [-1,1]:beam('Gable verge',(sx*w/2,sy*span,z-.02),(sx*w/2,0,z+peak+.02),.085,.06,wood[3])

WELL='baltic-wells';BUCKET='london-bucket';FARM='bayleaf';CROSS='binham-cross';MARKET='sundkoebing';LEVER='water-urbanism';YORK='york-finds'

start('Prop_01_MasonryWell_Open','water','Open circular stone-lined well with separate worn coping and deeply recessed water.',[WELL,YORK]);masonry_well()
start('Prop_02_MasonryWell_Windlass','water','Circular masonry well with shingled timber canopy and hand-cranked windlass, hanging stave bucket.',[WELL,LEVER,YORK]);masonry_well(r=.67,h=.79)
for x in [-.81,.81]:
    box('Oak upright',(x,0,1.31),(.16,.18,2.62),rng.choice(wood))
    box('Stone post shoe',(x,0,.09),(.30,.29,.18),rng.choice(stone),.015)
    for y in [-.44,.44]:beam('Roof knee brace',(x,0,2.03),(x,y,2.52),.105,.10,rng.choice(wood))
beam('Canopy cross beam',(-.98,0,2.57),(.98,0,2.57),.15,.18,wood[1])
for x in [-.83,.83]:beam('Rafter tie',(x,-.65,2.54),(x,.65,2.54),.10,.10,wood[0])
roof(2.16,1.56,2.54,.56)
cylinder('Wooden windlass axle',(-.95,0,1.65),(.95,0,1.65),.084,mat=endgrain,n=12)
for x in [-.76,.76]:cylinder('Axle bearing',(x-.045,0,1.65),(x+.045,0,1.65),.12,mat=iron,n=12)
# Actual spiral wraps around axle, then a short suspended hemp line.
pts=[(-.18+i*.003,.114*math.cos(i*.32),1.65+.114*math.sin(i*.32)) for i in range(108)]
stroke('Coiled hemp on drum',pts,.020,rope)
beam('Hand crank',(.95,0,1.65),(.95,-.22,1.85),.055,.055,iron,.004)
cylinder('Turned crank handle',(.95,-.22,1.85),(1.19,-.22,1.85),.04,mat=wood[2],n=10)
stroke('Bucket rope',[(.13,-.09,1.64),(.13,-.11,1.24),(.08,-.09,1.12)],.018,rope)
bucket(.08,-.09,.66,.17,.30,True,'Suspended bucket')

start('Prop_03_DrawWell_Sweep','water','Rural counterweighted lever well: timber fork, long pole, counterweight and hanging bucket.',[WELL,LEVER,YORK]);masonry_well(.60,0,.57,.67)
# Tall fork with inclined lever; heavy weighted short end opposite bucket.
for xx in [-1.17,-.99]:
    beam('Fork upright', (xx,.06,0),(xx,.06,2.18),.13,.14,rng.choice(wood))
    box('Stone footing',(xx,.06,.085),(.23,.25,.17),rng.choice(stone),.014)
beam('Fork brace',(-1.36,.06,.12),(-1.08,.06,1.25),.095,.10,wood[0]); beam('Fork brace',(-.80,.06,.10),(-1.08,.06,1.20),.095,.10,wood[0])
beam('Counterbalanced beam',(-2.01,.06,1.95),(.68,.06,2.76),.10,.10,wood[1])
cylinder('Pivot pin',(-1.08,-.12,2.24),(-1.08,.25,2.24),.036,mat=iron,n=10)
# Rope lash connects a rough stone counterweight, not floating.
box('Rough counterweight',(-1.82,.06,1.73),(.32,.33,.31),rng.choice(stone),.035)
stroke('Counterweight lash',[(-1.96,.06,2.00),(-1.97,-.16,1.70),(-1.64,-.16,1.70),(-1.61,.06,2.06),(-1.64,.25,1.70),(-1.96,.25,1.70),(-1.96,.06,2.00)],.018,rope)
stroke('Draw rope',[(.67,.06,2.74),(.63,.03,2.1),(.61,0,1.19)],.017,rope)
bucket(.61,0,.76,.15,.28,True,'Draw bucket')

start('Prop_04_HewnStone_Trough','water','Low rectangular hewn-stone livestock trough, actual recessed and dark water.',[FARM,WELL]);
# Open masonry basin with taper and battered exterior.
box('Stone basin bottom',(0,0,.12),(1.72,.60,.24),stone[1],.035)
for s in [-1,1]:
    box('Long hewn basin side',(0,s*.27,.34),(1.74,.17,.42),stone[2 if s==-1 else 0],.028)
    box('Short end wall',(s*.79,0,.34),(.18,.47,.42),stone[3],.028)
box('Recessed drinking water',(0,0,.36),(1.40,.39,.035),water,.008)
for s in [-1,1]:box('Short masonry sleeper',(s*.60,0,.075),(.33,.72,.15),stone[0],.018)

start('Prop_05_OakBucket','water','Hand-carried thirteen-stave oak bucket with iron rings and curved bail.',[BUCKET,YORK]);bucket(0,0,0,.17,.32,True)
start('Prop_06_WaterBarrel','water','Bulging stave water barrel with a genuine open interior and water surface.',[BUCKET,YORK,FARM]);barrel(0,0,r=.35,h=.90,lid=False)
start('Prop_07_ClosedBarrel','market','Lidded oak merchant barrel with separate iron bands and lid joints.',[BUCKET,YORK,MARKET]);barrel(0,0,r=.33,h=.84,lid=True)

start('Prop_08_MarketAwning','market','Late-medieval open shop stall with faded linen awning, pegged timber, rear rack and a counter.',[MARKET]);
for x in [-.99,.99]:
    for y,h in [(-.60,2.13),(.65,2.44)]:
        box('Pegged upright',(x,y,h/2),(.105,.105,h),wood[1],.009)
    beam('Roof side rafter',(x,-.82,2.13),(x,.84,2.49),.07,.075,wood[0]);
    beam('Counter knee brace',(x,-.5,.87),(x,.10,.46),.055,.065,wood[2]);
    beam('Roof knee brace',(x,.65,1.93),(x,.22,2.36),.065,.07,wood[2])
for y,z in [(-.72,2.16),(.72,2.46),(.12,2.29)]:beam('Awning support rail',(-1.11,y,z),(1.11,y,z),.075,.075,wood[1]);
for i in range(7):
    # strip with sag between supports, not an implausibly solid slab
    xl=-1.12+i*2.24/7;xr=xl+2.24/7+.004
    mat=cloth_rust if i in (1,5) else cloth
    verts=[]
    for j in range(9):
        t=j/8;y=-.83+1.66*t;z=2.19+.30*t-.040*math.sin(math.pi*t)
        verts.extend([(xl,y,z),(xr,y,z)])
    ob=mesh('Stitched linen panel',verts,[(j*2,j*2+1,j*2+3,j*2+2) for j in range(8)],mat)
    so=ob.modifiers.new('Linen thickness','SOLIDIFY');so.thickness=.008
    # Simple scalloped edge, not bright festival stripes.
    verts=[]
    for j in range(5):
        x=xl+(xr-xl)*j/4;verts.extend([(x,-.834,2.19),(x,-.852,2.035+.035*abs(j-2)/2)])
    mesh('Weathered hanging valance',verts,[(j*2,j*2+1,j*2+3,j*2+2) for j in range(4)],mat)
# counter and shelf planks with separate apron and braces
for i in range(6):box('Counter plank',(0,-.55+i*.142,.99),(2.02,.136,.065),rng.choice(wood_h),.009)
for y in [-.53,.17]:beam('Counter supporting rail',(-.96,y,.91),(.96,y,.91),.082,.08,wood[3]);
for i in range(4):box('Rear shelf',(0,.30+i*.085,.99),(1.91,.083,.05),rng.choice(wood_h),.008)
for i in range(9):box('Rear upright weatherboard',(-.9+i*.225,.62,.49),(.212,.04,.78),rng.choice(wood),.005)
# little open-backed lower storage, occupied by a closed barrel and basket
barrel(.60,.17,.02,.22,.59,True,label='Stock barrel')


def basket(x,y,z,r=.22,h=.15):
    for i in range(11):
        angle=i*TAU/11; a=(x+r*.69*math.cos(angle),y+r*.69*math.sin(angle),z);b=(x+r*math.cos(angle),y+r*math.sin(angle),z+h)
        beam('Basket stake',a,b,.015,.015,wicker[i%3],.002)
    for j in range(7):
        t=j/6;rr=r*(.69+.31*t)
        pts=[]
        for i in range(45):
            a=TAU*i/44;dr=.006*math.cos(a*11+math.pi*j);pts.append((x+(rr+dr)*math.cos(a),y+(rr+dr)*math.sin(a),z+h*t))
        stroke('Woven basket course',pts,.014,wicker[j%3],1)
    cylinder('Basket base',(x,y,z),(x,y,z+.02),r*.68,mat=wicker[1],n=16)

def produce_mesh(name,loc,r,mat):
    # simple faceted leaf/apple volumes (real geometry, no texture image)
    verts=[(0,0,r*.85),(0,0,-r*.70)]
    for row,z in [(0,r*.30),(1,-r*.27)]:
        for i in range(8):
            th=TAU*i/8+(0 if row==0 else .19);rad=r*rng.uniform(.85,1.05);verts.append((rad*math.cos(th),rad*math.sin(th),z))
    faces=[]
    for i in range(8):
        j=(i+1)%8;faces.extend([(0,i+2,j+2),(2+i,10+i,10+j,2+j),(1,10+j,10+i)])
    ob=mesh(name,verts,faces,mat);ob.location=loc
    return ob

start('Prop_09_MarketProduceTable','market','Low merchant produce table with woven baskets of cabbage, apples and turnips.',[MARKET]);
for x in [-.66,.66]:
    for y in [-.30,.30]:box('Table leg',(x,y,.42),(.105,.105,.84),rng.choice(wood),.009)
for y in [-.31,.31]:beam('Apron rail',(-.73,y,.75),(.73,y,.75),.085,.09,wood[0]);
for i in range(5):box('Split counter plank',(0,-.36+i*.18,.83),(1.56,.171,.075),rng.choice(wood_h),.009)
for x,y,typ in [(-.47,-.08,0),(0,.03,2),(.47,-.05,1)]:
    basket(x,y,.88,.205,.135)
    for j in range(7):
        th=j*TAU/6;rad=0 if j==6 else .106; rr=.066 if typ!=0 else .084
        produce_mesh('Market vegetable', (x+rad*math.cos(th),y+rad*math.sin(th),1.03+(.024 if j==6 else 0)),rr,produce[typ])

start('Prop_10_CrossroadsSign','street','Timber post with worn, unlettered sign boards and forged fastenings.',[MARKET,FARM]);
box('Square worn upright',(0,0,1.13),(.17,.17,2.26),wood[1],.018)
box('Stone footing',(0,0,.085),(.37,.37,.17),stone[0],.021)
for z,s in [(1.89,1),(1.52,-1)]:
    shape=[(0,z-.12),(s*.64,z-.12),(s*.84,z),(s*.64,z+.12),(0,z+.12)]
    verts=[(x,y,zz) for y in [-.13,-.065] for x,zz in shape]
    faces=[tuple(range(5)),tuple(reversed(range(5,10)))]+[(i,(i+1)%5,(i+1)%5+5,i+5) for i in range(5)]
    mesh('Tapered direction board',verts,faces,wood_h[2],.008)
    # actual nail heads in front; no modern lettering
    peg('Forged nail',(.025*s,-.145,z+.06),r=.012);peg('Forged nail',(.025*s,-.145,z-.06),r=.012)


def wattle_panel(xcenter=0,length=2.0,height=1.02,y=0,gate=False):
    n=11 if length>1.5 else 8
    for i in range(n):
        x=xcenter-length/2+i*length/(n-1)
        r=.040 if i in (0,n-1) else .027
        z1=height+rng.uniform(-.045,.055)
        cylinder('Round hazel stake',(x,y,0.015 if not gate else .095),(x,y,z1),r,r*.75,mat=wicker[i%3],n=7)
    for row in range(13):
        points=[];z=.11+row*(height-.17)/13
        # continuous oscillating interlace, phases alternate every course
        for j in range((n-1)*6+1):
            t=j/6;xx=xcenter-length/2+t*length/(n-1);yy=y+.046*math.cos(math.pi*t+math.pi*row)
            points.append((xx,yy,z+.009*math.sin(t*1.7+row)))
        stroke('Hand-woven hazel course',points,.021,wicker[row%3],1)
    # Bound outer rods hold woven ends.
    for x in [xcenter-length/2,xcenter+length/2]:
        for z in [.17,height-.17]:torus_xy('Withy binding',x,y,z,.05,.011,rope,12)

start('Prop_11_WattleFence_2m','boundary','Two-metre woven hazel fence, alternating interlace on upright stakes.',[FARM]);wattle_panel()
start('Prop_12_WattleGate','boundary','Pegged cleft-timber framed hurdle gate with wattle infill and latch.',[FARM]);
wattle_panel(0,1.22,.96,gate=True)
for x in [-.76,.76]:
    box('Heavy gate post',(x,0,.65),(.145,.145,1.30),wood[0],.015)
    box('Stone shoe',(x,0,.06),(.22,.22,.12),stone[1],.014)
for x in [-.63,.63]:beam('Gate outer vertical',(x,-.015,.07),(x,-.015,1.03),.078,.075,wood[2]);
for z in [.12,.99]:beam('Gate rails',(-.63,-.015,z),(.63,-.015,z),.075,.075,wood_h[1])
beam('Diagonal sag brace',(-.59,-.085,.14),(.59,-.085,.97),.065,.055,wood_h[0])
for z in [.20,.90]:box('Pivot band',(-.69,-.10,z),(.22,.045,.055),iron,.005)
box('Forged latch',(.67,-.115,.74),(.16,.04,.06),iron,.004)


def stonewall(x0,x1,y0,height=.89):
    length=x1-x0;depth=.39
    box('Mortared low wall core',((x0+x1)/2,y0,.40),(length-.08,depth-.08,height-.10),mortar,.013)
    z=.025
    for row in range(4):
        zz=z+row*.188;start=x0; ii=0
        while start<x1-.04:
            target=.29+rng.uniform(-.08,.08)
            if ii==0 and row%2:target=.16
            b=min(x1,start+target); cx=(start+b)/2
            box('Uneven coursed rubble',(cx,y0,zz+.087),(b-start-.014,depth+rng.uniform(-.03,.024),.173+rng.uniform(-.009,.013)),rng.choice(stone),.016,(0,rng.uniform(-.025,.025),rng.uniform(-.024,.024)))
            start=b;ii+=1
    start=x0
    while start<x1-.04:
        b=min(x1,start+rng.uniform(.32,.49));box('Flat coping',((start+b)/2,y0,height-.063),(b-start-.014,depth+.075,.126),rng.choice(stone),.022,(0,rng.uniform(-.015,.015),0));start=b

start('Prop_13_StoneBoundary_2m','boundary','Short weathered rubble boundary wall, irregular courses and flat coping.',[FARM,WELL]);stonewall(-1,1,0)
start('Prop_14_StoneBoundary_Corner','boundary','Right-angle mortared stone boundary corner with masonry interlock.',[FARM,WELL]);
stonewall(-1,.82,-.63)
# Rotate local Y-running section, preserve seam at corner joint.
old=set(C.objects);stonewall(-.43,1.0,0);new=set(C.objects)-old
for ob in new:
    if ob.type=='MESH':
        # generated boxes are centered at local transform; 90° turn their base
        loc=ob.location.copy();ob.location=(.63-loc.y,-.63+loc.x+.43,loc.z);ob.rotation_euler.z+=math.pi/2

start('Prop_15_StackedFirewood','farm','Split firewood stacked against a short pegged timber rack, cut ends and bark.',[FARM]);
for sx in [-.72,.72]:
    box('Low rack foot',(sx,0,.075),(.16,.65,.15),wood[1],.011)
    beam('Rack upright',(sx,0,.10),(sx,0,.94),.12,.12,wood[0])
for k in range(4):
    n=6-k
    for i in range(n):
        x=(i-(n-1)/2)*.215+rng.uniform(-.018,.018);z=.23+k*.178+rng.uniform(-.012,.012)
        length=rng.uniform(.50,.67);r=rng.uniform(.087,.117)
        ob=cylinder('Rough cut log',(x,-length*.5,z),(x,length*.5,z),r,r*.90,bark,8,caps=True)
        ob.data.materials.append(endgrain)
        for poly in ob.data.polygons:
            if len(poly.vertices)>4:poly.material_index=1
        # add restrained radial cracks on front end for legibility
        for a in range(2):
            th=rng.uniform(0,TAU);rad=r*.70
            stroke('End grain split',[(x,-length*.5-.005,z),(x+rad*math.cos(th),-length*.5-.005,z+rad*math.sin(th))],.003,wood[3],0)

start('Prop_16_HorseHitchRail','street','Timber hitching rail of pegged oak on stone shoes, iron tie rings.',[FARM,MARKET]);
for x in [-.94,.94]:
    box('Oak post',(x,0,.69),(.18,.17,1.38),wood[0],.018)
    box('Stone post foot',(x,0,.075),(.32,.32,.15),stone[2],.02)
beam('Heavy horizontal hitch rail',(-1.10,0,1.06),(1.10,0,1.06),.13,.15,wood_h[2])
for x in [-.55,0,.55]:
    peg('Tie ring staple',(x,-.091,1.06),r=.022)
    stroke('Forged hanging tie ring',[(x+.068*math.cos(i*TAU/22),-.107,1.00+.068*math.sin(i*TAU/22)) for i in range(23)],.011,iron,1)

start('Prop_17_WaysideStoneCross','street','Modest local stone cross with weathered shaft, socket plinth and simple widened cross-head.',[CROSS]);
box('Lower step',(0,0,.08),(.81,.81,.16),stone[3],.032)
box('Socket stone',(0,0,.20),(.58,.58,.24),stone[0],.023)
box('Base collar',(0,0,.38),(.37,.37,.16),stone[2],.018)
# Tapered octagonal stone shaft, integral cross not a modern crucifix.
cylinder('Tapered polygonal shaft',(0,0,.45),(0,0,1.61),.138,.102,mat=stone[0],n=8)
box('Carved shaft collar',(0,0,1.60),(.24,.23,.14),stone[2],.015)
# Mesh cross extrudes single connected silhouette.
shape=[(-.105,1.64),(.105,1.64),(.105,1.92),(.42,1.92),(.42,2.14),(.105,2.14),(.105,2.45),(-.105,2.45),(-.105,2.14),(-.42,2.14),(-.42,1.92),(-.105,1.92)]
verts=[(x,y,z) for y in [-.10,.10] for x,z in shape];n=len(shape);faces=[tuple(reversed(range(n))),tuple(range(n,n*2))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
mesh('Integral stone Latin cross',verts,faces,stone[1],.017)

start('Prop_18_PlainOakBench','street','Low simple outdoor plank bench, split oak seat, paired legs and peg joints.',[FARM,MARKET]);
for x in [-.62,.62]:
    for y in [-.18,.18]:beam('Splayed bench leg',(x,y,0),(x*.95,y*.60,.45),.10,.105,wood[1],.011)
    beam('Bench transverse brace',(x,-.19,.25),(x,.19,.25),.07,.075,wood[2])
for i in range(3):box('Split oak seat',(0,-.145+i*.145,.465),(1.52,.14,.075),rng.choice(wood_h),.013)
for x in [-.62,.62]:
    for y in [-.145,.145]:cylinder('Wooden dowel',(x,y,.497),(x,y,.504),.02,mat=endgrain,n=8)

# Collect all model bounds, and explicitly center irregular footprints.
# Asset coordinates point to footprint center at grade, never gallery offset.
def bbox(c):
    corners=[]
    for ob in c.objects:
        for pt in ob.bound_box:corners.append(ob.matrix_world@Vector(pt))
    return [min(p[i] for p in corners) for i in range(3)],[max(p[i] for p in corners) for i in range(3)]
# Objects in unlinked collections still need matrix_world evaluated. Link all
# temporarily to a construction scene for accurate curve and modifier bounds.
scene=bpy.context.scene;scene.name='Asset source · not a runtime map';scene.unit_settings.system='METRIC';scene.unit_settings.scale_length=1.0
for meta in MODEL_META:scene.collection.children.link(meta['collection'])
bpy.context.view_layer.update()
for meta in MODEL_META:
    c=meta['collection'];lo,hi=bbox(c); shift=Vector(((lo[0]+hi[0])/2,(lo[1]+hi[1])/2,lo[2]))
    if shift.length>.000001:
        for ob in c.objects:ob.location-=shift
bpy.context.view_layer.update()
for meta in MODEL_META:
    c=meta['collection'];lo,hi=bbox(c)
    meta['bounds_m']={'min':[round(v,4) for v in lo],'max':[round(v,4) for v in hi]};meta['dimensions_m']=[round(h-l,4) for l,h in zip(lo,hi)];meta['objects']=len(c.objects)
    scene.collection.children.unlink(c)

# Readable asset browser overview - collection instances are merely a staging
# arrangement, not the asset-local origin. The reference is intentionally simple.
C=bpy.data.collections.new('REFERENCE_1_75m_Human');C.use_fake_user=True
refmat=material('Scale reference · subdued linen','625e45','9b9274',scale=5)
refdark=material('Scale reference · limbs','534b39','80705a',scale=4)
# true 1.75m from ground to head cap; low-poly neutral silhouette.
for x in [-.088,.088]:
    beam('Reference leg',(x,.0,.10),(x,.0,.81),.115,.13,refdark,.006)
    box('Reference foot',(x,-.05,.053),(.135,.235,.106),refdark,.008)
box('Reference torso',(0,0,1.15),(.39,.21,.65),refmat,.027)
for x in [-.235,.235]:beam('Reference arm',(x,0,1.40),(x,-.012,.91),.11,.12,refdark,.015)
cylinder('Reference neck',(0,0,1.45),(0,0,1.56),.075,mat=refdark,n=10)
cylinder('Reference head',(0,0,1.48),(0,0,1.72),.116,.104,mat=refdark,n=10)
cylinder('Reference cap',(0,0,1.71),(0,0,1.75),.104,.078,mat=refdark,n=10)

# Each asset displayed on a separate low neutral plinth. The stage and lights
# are not members of any source asset collection and can be discarded on append.
C=bpy.data.collections.new('QA · orthographic gallery');scene.collection.children.link(C)
cols=4;rows=5;stepx=4.8;stepy=4.2
stage_mat=material('Preview ground','4b4940','625e51',scale=9,bump=.03)
for i,meta in enumerate(MODEL_META):
    x=(i%cols-(cols-1)/2)*stepx;y=((rows-1)/2-i//cols)*stepy
    ins=bpy.data.objects.new(meta['name']+' · QA instance',None);ins.instance_type='COLLECTION';ins.instance_collection=meta['collection'];C.objects.link(ins);ins.location=(x,y,0)
    meta['preview_position_m']=[x,y,0]
    hum=bpy.data.objects.new('Scale · 175cm %02d'%(i+1),None);hum.instance_type='COLLECTION';hum.instance_collection=bpy.data.collections['REFERENCE_1_75m_Human'];C.objects.link(hum)
    half=meta['dimensions_m'][0]/2
    hum.location=(x+min(2.0,max(.52,half+.30)),y-.55,0)
    # slightly tapered plinth with material and no competing decorative border
    box('Gallery ground %02d'%(i+1),(x,y,-.085),(stepx-.18,stepy-.18,.16),stage_mat,.016)
    # text label only in preview scene, not source collection. Text lies on ground.
    cu=bpy.data.curves.new('Caption %02d'%(i+1),'FONT');cu.body='%02d  %s'%(i+1,meta['name'].split('_',2)[2].replace('_',' '));cu.size=.19;cu.align_x='CENTER';cu.extrude=0
    ob=bpy.data.objects.new('Asset caption',cu);C.objects.link(ob);ob.location=(x,y-stepy/2+.22,.014);cu.materials.append(endgrain)

# Camera facing -Y front, at shallow 3/4 elevation; all scene distances meters.
def camera(name,location,target,scale):
    d=bpy.data.cameras.new(name);ob=bpy.data.objects.new(name,d);scene.collection.objects.link(ob);ob.location=location;ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler();d.type='ORTHO';d.ortho_scale=scale;return ob

def area(name,loc,target,energy,size,color):
    d=bpy.data.lights.new(name,'AREA');d.energy=energy;d.shape='DISK';d.size=size;d.color=color;ob=bpy.data.objects.new(name,d);scene.collection.objects.link(ob);ob.location=loc;ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler();return ob
# save two cameras; forward angle 3/4 slightly offset from front for readable depth.
front=camera('QA front three-quarter',(5,-20,29),(0,0,.5),25.5)
rear=camera('QA rear three-quarter',(-5,20,29),(0,0,.5),25.5)
scene.camera=front
area('Warm broad daylight',(-8,-10,17),(0,0,0),5200,13,(1,.94,.84))
area('Cool broad fill',(7,10,12),(0,0,0),2800,12,(.86,.92,.98))
world=bpy.data.worlds.new('Muted clouded world');scene.world=world;world.use_nodes=True;world.node_tree.nodes['Background'].inputs[0].default_value=(.24,.25,.23,1);world.node_tree.nodes['Background'].inputs[1].default_value=.85
scene.render.engine=args.preview_engine
scene.render.resolution_x=args.preview_size;scene.render.resolution_y=args.preview_size;scene.render.resolution_percentage=100
scene.render.film_transparent=False
scene.render.image_settings.file_format='PNG';scene.render.image_settings.color_mode='RGB'
scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast';scene.view_settings.exposure=.35
if args.preview_engine=='CYCLES':scene.cycles.samples=24;scene.cycles.use_denoising=False;scene.cycles.device='CPU'
elif args.preview_engine=='BLENDER_EEVEE_NEXT':scene.eevee.taa_render_samples=16
else:
    scene.display.shading.light='STUDIO';scene.display.shading.color_type='MATERIAL';scene.display.shading.show_shadows=True;scene.display.shading.show_cavity=True;scene.display.shading.cavity_type='BOTH';scene.display.shading.background_type='WORLD'
# Reference mannequin stays outside asset collections.
manifest={'schema':1,'unit_m':1.0,'human_reference_height_m':1.75,'axes':{'up':'+Z','front':'-Y'},'origin':'ground pivot centred on plan bounds; model collections original coordinates at origin, gallery contains displaced collection instances only','runtime':'Blender source only; no sprites or runtime integration in this pass','materials':'Procedural local Blender materials; no external image dependencies','models':[{k:v for k,v in m.items() if k!='collection'} for m in MODEL_META], 'references':{
WELL:'University of Wrocław, Water supply and waste disposal in cities of the Baltic and Sudeten-Carpathian zones in the 13th–16th centuries, https://wratislavia.antiqua.uwr.edu.pl/wp-content/uploads/sites/573/2025/02/Water-supply-and-waste-disposal-in-cities-of-the-Baltic-and-Sudeten-Carpathians-zones-in-the-13th%E2%80%9316th-centuries.-Summary.pdf',
BUCKET:'London Museum, medieval wooden bucket from a Billingsgate well, https://www.londonmuseum.org.uk/collections/v/object-408284/bucket/',
YORK:'York Archaeological Trust, Craft, Industry and Everyday Life: Medieval Finds from York (AY17/15), wooden buckets and iron fittings, https://www.collections.yorkarchaeologicaltrust.co.uk/files/original/74504/GB2837-PUB-AY-17-15-Medieval-Finds-from-York_P-Ottaway-N-Rogers.pdf',
FARM:'Weald & Downland Living Museum, Bayleaf Medieval Farmstead booklet, yard, hurdle fences, woven hazel and wood storage, https://www.wealddown.co.uk/wp-content/uploads/2020/12/The-Bayleaf-Medieval-Farmstead-booklet.pdf',
CROSS:'English Heritage, History of Binham Market Cross, https://www.english-heritage.org.uk/visit/places/binham-market-cross/history/',
MARKET:'Middelaldercentret, Sundkøbing reconstructed fifteenth-century Danish market town, https://www.middelaldercentret.dk/sundkoebing?lang=en',
LEVER:'Chiarenza, Haug and Müller (eds), The Power of Urban Water, Medieval and Post-Medieval Urban Water Supply and Sanitation, pp. 219–220, https://kh.aquaenergyexpo.com/wp-content/uploads/2023/01/The-Power-of-Urban-Water-1.pdf'}}
for record in manifest['models']: record['collection'] = record['collection_name']
manifest['by_collection'] = {record['name']: record for record in manifest['models']}
(args.output_dir/'manifest.json').write_text(json.dumps(manifest,indent=2,ensure_ascii=False)+'\n')
# Actual source project saves compressed; preview stage is separately removable.
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(args.output_dir/'Settlement Props.blend'),compress=True)
print('SOURCE_MODELS',len(MODEL_META),'OBJECTS',sum(m['objects'] for m in MODEL_META))
if args.preview_dir:
    args.preview_dir.mkdir(parents=True,exist_ok=True)
    for cam,label in [(front,'props_front'),(rear,'props_rear')]:
        scene.camera=cam;scene.render.filepath=str(args.preview_dir/(label+'.png'));bpy.ops.render.render(write_still=True)
