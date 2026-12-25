"""Portable, linked Blender town assembly, generated from Town Layout.json.

Blender 4.3+: blender -b -t 2 --python .../build_town_layout.py -- --render
--render also produces study images in the system temporary directory;
--render-market only renders the exact native-pitch gameplay camera study.
"""
import bpy,math,json,sys,tempfile
from pathlib import Path
from mathutils import Vector
HERE=Path(__file__).resolve().parent
ROOT=HERE.parent
OUT=HERE/'Medieval Town.blend'
PLAN=json.loads((HERE/'Town Layout.json').read_text())
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT),compress=True)
scene=bpy.context.scene
scene.name='Medieval walled town — metric study'
scene.unit_settings.system='METRIC';scene.unit_settings.scale_length=1
scene['purpose']='Human-scale assembled source scene. No runtime game state or downscaling.'
scene['native_pitch']='24 native pixels per metre; 30 degree orthographic elevation; north = +Y'
scene['reference_height_m']=1.75
scene['map_extent_m']=PLAN['extent_m']
links={}
def collection(name,path):
    if name in links:return links[name]
    with bpy.data.libraries.load(str(ROOT/path),link=True,relative=True,assets_only=True) as (source,dest):
        if name not in source.collections:raise RuntimeError('No '+name+' in '+path)
        dest.collections=[name]
    c=dest.collections[0]
    if c is None:raise RuntimeError('Could not link '+name)
    if c.instance_offset.length>1e-4:raise RuntimeError('Bad offset '+name)
    links[name]=c;return c
groups={}
def group(name):
    if name not in groups:
        c=bpy.data.collections.new(name);scene.collection.children.link(c);groups[name]=c
    return groups[name]
for i in PLAN['instances']:
    col=collection(i['collection'],i['library'])
    o=bpy.data.objects.new(i['id'],None)
    o.instance_type='COLLECTION';o.instance_collection=col;o.location=(i['x'],i['y'],i['z'])
    o.rotation_euler.z=math.radians(i['rotation_deg']);o.empty_display_size=.45
    o['source_asset']=i['collection'];o['source_library']=i['library'];o['kind']=i['kind']
    if 'frontage_m' in i:o['frontage_x_y_m']=i['frontage_m']
    group(i['group']).objects.link(o)
# Continuous world-space UV retains real stone size across road junctions while
# using the original packed tile maps. Gentle low-frequency pigment variation
# disrupts a tiled-grid look, without moving or scaling manufactured cobbles.
SURFACE_LIB='surfaces/Settlement Surfaces.blend'
MATREF={'cobbles':('Surface_Swatch_Cobbles','Rounded cobbles'),
        'setts':('Surface_Swatch_Setts','Quarried setts'),
        'market':('Surface_Swatch_Setts','Quarried setts'),
        'earth':('Surface_Swatch_Earth','Packed earth'),
        'grass':('Surface_Swatch_Grass','Village grass')}
MATS={}
for kind,(name,query) in MATREF.items():
    c=collection(name,SURFACE_LIB)
    source=next(m for o in c.all_objects if o.type=='MESH' for m in o.data.materials if m and query in m.name)
    m=source.copy(); m.name='Town surface — '+kind
    nt=m.node_tree; shader=nt.nodes.get('Principled BSDF')
    # Preserve the source bitmap and bump. Multiply a low frequency, restrained
    # dirt/wear tint scale into the color only. No high-frequency white noise.
    color_link=shader.inputs['Base Color'].links[0];image_output=color_link.from_socket
    tex=nt.nodes.new('ShaderNodeTexCoord');noise=nt.nodes.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value=.22 if kind in ('cobbles','setts','market') else .31
    noise.inputs['Detail'].default_value=2.0;noise.inputs['Roughness'].default_value=.64;nt.links.new(tex.outputs['Object'],noise.inputs['Vector'])
    ramp=nt.nodes.new('ShaderNodeValToRGB');ramp.color_ramp.elements[0].position=.15
    ramp.color_ramp.elements[0].color=(.68,.64,.56,1) if kind=='market' else (.7,.69,.65,1)
    ramp.color_ramp.elements[1].position=.84;ramp.color_ramp.elements[1].color=(1.03,1.02,1.0,1)
    nt.links.new(noise.outputs['Fac'],ramp.inputs['Fac'])
    mix=nt.nodes.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=.8
    nt.links.new(image_output,mix.inputs[1]);nt.links.new(ramp.outputs['Color'],mix.inputs[2])
    nt.links.new(mix.outputs[0],shader.inputs['Base Color']);MATS[kind]=m
# Cut the actual shallow geometry channels through planar paving and earth;
# source gutter bottoms remain visible instead of sitting below an opaque deck.
# Runtime uses the same metric paths with continuous native pigment.
DRAIN_CUTS=[]
for path in PLAN.get('drainage_paths',[]):
    a,b=path['a'],path['b'];w=path['inner_width_m']*.5
    if abs(a[1]-b[1])<1e-5:DRAIN_CUTS.append((min(a[0],b[0]),a[1]-w,max(a[0],b[0]),a[1]+w))
    elif abs(a[0]-b[0])<1e-5:DRAIN_CUTS.append((a[0]-w,min(a[1],b[1]),a[0]+w,max(a[1],b[1])))
    else:raise ValueError('Non-orthogonal source drain requires rotated polygon cut')
def _clip(poly,axis,limit,less):
    def keep(p):return p[axis]<=limit+1e-8 if less else p[axis]>=limit-1e-8
    out=[]
    for a,b in zip(poly,poly[1:]+poly[:1]):
        if keep(a):out.append(a)
        if keep(a)!=keep(b):
            t=(limit-a[axis])/(b[axis]-a[axis]);out.append([a[i]+t*(b[i]-a[i]) for i in range(2)])
    v=[]
    for q in out:
        if not v or math.dist(q,v[-1])>1e-7:v.append(q)
    if len(v)>1 and math.dist(v[0],v[-1])<1e-7:v.pop()
    area=abs(sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(v,v[1:]+v[:1])))*.5
    return v if len(v)>=3 and area>1e-7 else []
def _cut(poly,rect):
    x0,y0,x1,y1=rect
    if max(p[0] for p in poly)<=x0 or min(p[0] for p in poly)>=x1 or max(p[1] for p in poly)<=y0 or min(p[1] for p in poly)>=y1:return [poly]
    mid=_clip(_clip(poly,0,x0,False),0,x1,True)
    return [p for p in (_clip(poly,0,x0,True),_clip(poly,0,x1,False),_clip(mid,1,y0,True),_clip(mid,1,y1,False)) if p]
def ground_surface(name,entries,level_start,step,container):
    mats=[];verts=[];faces=[];indices=[]
    for i,r in enumerate(entries):
        mat=r['surface'];p=r['polygon'];z=level_start+i*step
        if mat not in mats:mats.append(mat)
        pieces=[p]
        for cut in DRAIN_CUTS:pieces=[q for p0 in pieces for q in _cut(p0,cut)]
        for p in pieces:
            j=len(verts);verts.extend((x,y,z) for x,y in p)
            # CCW upward normal for every polygon.
            area=sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(p,p[1:]+p[:1]))
            faces.append(tuple(range(j,j+len(p))) if area>0 else tuple(reversed(range(j,j+len(p)))))
            indices.append(mats.index(mat))
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    o=bpy.data.objects.new(name,mesh);container.objects.link(o)
    for k in mats:mesh.materials.append(MATS[k])
    for p,idx in zip(mesh.polygons,indices):p.material_index=idx
    uv=mesh.uv_layers.new(name='Metre-based continuous paving UV')
    for face in mesh.polygons:
        # 2.6m gives fist-sized 0.16-0.2m stones (~4 native px),
        # 6m soil/grass repeat avoids a miniature mottled-grid effect.
        stride=2.6 if mats[face.material_index] in ('cobbles','setts','market') else 6.0
        for li in face.loop_indices:
            p=mesh.vertices[mesh.loops[li].vertex_index].co
            uv.data[li].uv=(p.x/stride,p.y/stride)
    return o
# Low terrain deck under surface polygons avoids any clipping of true ground
# contacts. Use a single ground object for planar top, separate side plinth.
ground_surface('Earth and precinct ground',PLAN['ground']['polygons'],-.046,.00025,group('Terrain and roads'))
ground_surface('Continuous irregular street polygons',PLAN['road_polygons'],-.022,.00008,group('Terrain and roads'))
# Four dirt edges outside the map, not a solid artificial diorama border.
deck=PLAN['extent_m'];x0,y0,x1,y1=deck
mesh=bpy.data.meshes.new('Terrain deck');mesh.from_pydata([(x0,y0,-.32),(x1,y0,-.32),(x1,y1,-.32),(x0,y1,-.32),
 (x0,y0,-.047),(x1,y0,-.047),(x1,y1,-.047),(x0,y1,-.047)],[],[(3,2,1,0),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]);mesh.update()
ob=bpy.data.objects.new('Ground thickness',mesh);group('Terrain and roads').objects.link(ob);mesh.materials.append(MATS['earth'])
uv=mesh.uv_layers.new(name='Metre-based UV')
for loop in mesh.loops:
 p=mesh.vertices[loop.vertex_index].co;uv.data[loop.index].uv=(p.x/6,p.y/6)
world=bpy.data.worlds.new('Muted cloudy ambient');world.use_nodes=True
world.node_tree.nodes['Background'].inputs[0].default_value=(.24,.25,.215,1)
world.node_tree.nodes['Background'].inputs[1].default_value=.72;scene.world=world
scene.render.engine='CYCLES';scene.cycles.samples=12;scene.cycles.use_denoising=False
scene.render.image_settings.file_format='PNG';scene.view_settings.view_transform='AgX'
scene.render.resolution_percentage=100
def aim(obj,target):obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
ld=bpy.data.lights.new('Sunlight', 'SUN');ld.energy=2.7;ld.angle=.17
light=bpy.data.objects.new('Sunlight',ld);group('Review cameras and lighting').objects.link(light);light.location=(-32,-38,55);aim(light,(0,0,0))
def camera(name,target,azimuth,elevation,ortho,w,h):
    cd=bpy.data.cameras.new(name);cd.type='ORTHO';cd.ortho_scale=ortho;cd.clip_end=650
    cam=bpy.data.objects.new(name,cd);group('Review cameras and lighting').objects.link(cam)
    az=math.radians(azimuth);el=math.radians(elevation);pos=Vector(target)+Vector((math.sin(az)*math.cos(el),-math.cos(az)*math.cos(el),math.sin(el)))*180
    cam.location=pos;aim(cam,target);cam['resolution']=[w,h];return cam
# Native gameplay camera fixed pitch 24px/m (1200 px = 50 metres horizontally),
# exactly the same projection convention as the directional asset baker. The
# aerial camera is a design study, intentionally not an in-game screenshot.
aerial=camera('Aerial — medieval street network',(0,2,4),28,52,162,1600,1300)
top=camera('Plan — orthographic north up',(0,2,0),0,90,124,1250,1250)
market=camera('Market — native 24 px per metre',(-7,-3,4),0,30,50,1200,850)
street=camera('West gate street — human scale',(-33,-4,4),0,30,31,1240,880)
cathedral=camera('Cathedral close — forecourt',(23,18,8),22,30,61,1440,1080)
def use_camera(cam):
    scene.camera=cam;scene.render.resolution_x,scene.render.resolution_y=cam['resolution']
use_camera(aerial)
# Ensure linked source paths are relative to the town file, not to temporary
# agent worktrees. The source kit can move as a single portable directory.
for lib in bpy.data.libraries:
    if not lib.filepath.startswith('//'):raise RuntimeError('Nonportable linked path: '+lib.filepath)
    abs_path=Path(bpy.path.abspath(lib.filepath))
    if not abs_path.exists():raise RuntimeError('Missing source: '+str(abs_path))
bpy.ops.wm.save_as_mainfile(filepath=str(OUT),compress=True)
print('Medieval town:',len(PLAN['instances']),'instances in',len(groups),'groups,',len(links),'unique linked assets',flush=True)
if '--render' in sys.argv or '--render-market' in sys.argv:
    cams=[(aerial,'aerial'),(market,'market'),(street,'west-street'),(cathedral,'cathedral'),(top,'plan')]
    if '--render-market' in sys.argv:cams=[(market,'market')]
    for cam,tag in cams:
        use_camera(cam);scene.render.filepath=str(Path(tempfile.gettempdir())/('kg-medieval-town-'+tag+'.png'))
        bpy.ops.render.render(write_still=True)
