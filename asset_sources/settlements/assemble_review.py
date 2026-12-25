"""Build two metric settlement review dioramas from the editable kit.
Run in Blender 4.3+: blender -b --python asset_sources/settlements/assemble_review.py
Optional --render after -- to render both example views into the system temp directory.
The .blend uses relative linked asset collections; originals remain independently editable.
This is source review art, not a game level or a 2D asset bake.
"""
import bpy, math, sys, json, os, tempfile
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parent
OUT=ROOT/'Settlement Review.blend'
SOURCES={
 'Town_':'town/Town Buildings.blend', 'Village_':'village/Village_Architecture.blend',
 'Civic_':'civic/Civic Buildings.blend','Surface_':'surfaces/Settlement Surfaces.blend',
 'Prop_':'props/Settlement Props.blend','Garden_':'gardens/Gardens and Scale.blend','Reference_':'gardens/Gardens and Scale.blend',
}
# Explicit placements use metres; no rescaling of any collection.
TOWN=[
 ('Town_Artisan_Workshop',(-12.2,6.6,0),0),('Town_Jettied_Burgage',(-5.9,7.3,0),0),
 ('Town_Brick_Merchant',(.05,7.5,0),0),('Town_Tavern',(7.6,7.0,0),0),
 ('Civic_Parish_Church',(15.7,10.2,0),0),('Civic_Guild_Market_Hall',(16.6,-3.0,0),-90),
 ('Prop_08_MarketAwning',(-10,-5.4,0),0),('Prop_09_MarketProduceTable',(-7.3,-5.45,0),0),
 ('Prop_02_MasonryWell_Windlass',(1.4,-5.1,0),0),('Prop_04_HewnStone_Trough',(4,-5.5,0),0),
 ('Prop_06_WaterBarrel',(4.2,-4.65,0),0),('Prop_16_HorseHitchRail',(8.0,2.4,0),0),
 ('Prop_07_ClosedBarrel',(-11.0,2.55,0),0),('Prop_18_PlainOakBench',(12.4,2.8,0),0),
 ('Reference_Human_175m',(-11,-1.7,0),-12),('Reference_Human_175m',(-4.3,-2.5,0),35),
 ('Reference_Human_175m',(4.9,1.0,0),-75),('Reference_Human_175m',(10.5,-4.3,0),75),
 ('Reference_Human_175m',(13.1,3.8,0),165),
]
for x in range(-14,15,4):
 for y in [-6,-2,2]:
  TOWN.append(('Surface_WornMarketPaving' if y==-6 and (x+14)//4%2==0 else 'Surface_StoneSettsDrain' if y==-2 else 'Surface_CobbledStreet',(x,y,0.0),90 if y==-2 else (180 if y==-6 and x%8==2 else 0)))
VILLAGE=[
 ('Village_Cot_Daub',(-11.9,5.9,0),0),('Village_Log_Cottage',(-4.5,6.5,0),0),
 ('Village_Stone_Longhouse',(5.2,7.7,0),0),('Village_Raised_Granary',(14.0,6.1,0),0),
 ('Civic_Wayside_Chapel',(-16.5,7.8,0),0),('Village_Threshing_Barn',(16.7,-4.5,0),90),
 ('Prop_03_DrawWell_Sweep',(-3.7,-3.0,0),0),('Prop_04_HewnStone_Trough',(-.9,-4.3,0),0),
 ('Garden_Kitchen_Croft',(-10,-5.5,0),0),('Garden_Grain_Strip',(6.0,-6.2,0),0),('Garden_Fallow_Furrows',(10.0,-6.2,0),0),
 ('Garden_Apple_Orchard_Tree',(-7.7,-8.5,0),0),('Garden_Apple_Orchard_Tree',(-14.1,-4.5,0),0),
 ('Garden_Wicker_Skep_Apiary',(-13.5,-7.2,0),0),('Prop_15_StackedFirewood',(-9.0,3.1,0),0),
 ('Prop_17_WaysideStoneCross',(-16.4,3.6,0),0),('Reference_Human_175m',(-10.2,1.4,0),-12),
 ('Reference_Human_175m',(-2.2,-1.6,0),100),('Reference_Human_175m',(5.0,.2,0),-40),
 ('Reference_Human_175m',(12.8,-1.4,0),135),('Reference_Human_175m',(-8.1,-4.0,0),20),
]
for x in range(-18,21,4):VILLAGE.append(('Surface_EarthLane',(x,.0,0.0),90 if ((x+18)//4)%2==0 else -90))
# Low wattle frontage around small garden but preserve the open gates.
for x in [-11,-9.0]:VILLAGE.append(('Prop_11_WattleFence_2m',(x,-3.3,0),0))
VILLAGE.append(('Prop_12_WattleGate',(-12.7,-3.3,0),0))
for x in [4.1,6.1,8.1,10.1]:VILLAGE.append(('Prop_11_WattleFence_2m',(x,-3.8,0),0))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT),compress=True)
loaded={}
def collection(name):
 if name in loaded:return loaded[name]
 prefix=next(k for k in SOURCES if name.startswith(k));path=ROOT/SOURCES[prefix]
 with bpy.data.libraries.load(str(path),link=True,relative=True,assets_only=True) as (source,dest):
  if name not in source.collections:raise RuntimeError(f'{name} missing from {path}')
  dest.collections=[name]
 c=dest.collections[0]
 if not c:raise RuntimeError(name)
 if c.instance_offset.length>1e-4:raise RuntimeError(f'Unexpected non-zero asset offset: {name} {c.instance_offset}')
 loaded[name]=c;return c

def material(name,color):
 m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True;nt=m.node_tree;bs=nt.nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=.92
 coord=nt.nodes.new('ShaderNodeTexCoord');noise=nt.nodes.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=2.2;noise.inputs['Detail'].default_value=3.;nt.links.new(coord.outputs['Object'],noise.inputs['Vector']);r=nt.nodes.new('ShaderNodeValToRGB');r.color_ramp.elements[0].color=(*[x*.72 for x in color],1);r.color_ramp.elements[1].color=(*[x*1.18 for x in color],1);nt.links.new(noise.outputs['Fac'],r.inputs['Fac']);nt.links.new(r.outputs['Color'],bs.inputs['Base Color']);return m

def cube_ground(s,cx,cy,w,d,mat,top=-.06):
 mesh=bpy.data.meshes.new(s.name+' GroundMesh');x0=cx-w*.5;x1=cx+w*.5;y0=cy-d*.5;y1=cy+d*.5
 mesh.from_pydata([(x0,y0,-.22),(x1,y0,-.22),(x1,y1,-.22),(x0,y1,-.22),(x0,y0,top),(x1,y0,top),(x1,y1,top),(x0,y1,top)],[],[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]);mesh.update();ob=bpy.data.objects.new('Review terrain underlay',mesh);s.collection.objects.link(ob);mesh.materials.append(mat)
 uv=mesh.uv_layers.new(name='Metre-based review UV')
 for li,loop in enumerate(mesh.loops):
  p=mesh.vertices[loop.vertex_index].co;uv.data[li].uv=(p.x/1.5,p.y/1.5)


def aim(ob,at):ob.rotation_euler=(Vector(at)-ob.location).to_track_quat('-Z','Y').to_euler()
def build(s,name,data,camera_at,focal,scale,ground):
 s.name=name;s.unit_settings.system='METRIC';s.unit_settings.scale_length=1.0;s.render.engine='CYCLES';s.cycles.samples=24;s.cycles.use_denoising=False;s.render.resolution_x=1664;s.render.resolution_y=1152;s.render.resolution_percentage=100;s.render.image_settings.file_format='PNG';s.view_settings.view_transform='AgX';world=bpy.data.worlds.new(name+' ambient');world.use_nodes=True;world.node_tree.nodes['Background'].inputs[0].default_value=(.24,.25,.21,1);world.node_tree.nodes['Background'].inputs[1].default_value=.62;s.world=world
 if name.startswith('Village'):
  # Recess the terrain precisely under the road to expose its real rut
  # depths and water, rather than accidentally clipping them with grass.
  swatch=collection('Surface_Swatch_Grass')
  grass=next(m for o in swatch.objects for m in o.data.materials if 'Village grass' in m.name)
  cube_ground(s,0,0,40.5,27.0,grass,-.18)
  cube_ground(s,0,7.75,40.5,11.5,grass,-.02)
  cube_ground(s,0,-7.75,40.5,11.5,grass,-.02)
  cube_ground(s,-20.125,0,.25,4.0,grass,-.02)
  cube_ground(s,20.125,0,.25,4.0,grass,-.02)
 else:cube_ground(s,*ground)
 g=bpy.data.collections.new(name+' — metric collection instances');s.collection.children.link(g)
 for i,(label,at,heading) in enumerate(data):
  obj=bpy.data.objects.new(f'{label} [{i+1}]',None);obj.instance_type='COLLECTION';obj.instance_collection=collection(label);obj.location=at;obj.rotation_euler.z=math.radians(heading);g.objects.link(obj)
  obj['source_asset']=label
 cam_data=bpy.data.cameras.new(name+' orthographic');cam_data.type='ORTHO';cam_data.ortho_scale=scale;camera=bpy.data.objects.new(name+' orthographic',cam_data);s.collection.objects.link(camera);camera.location=camera_at;aim(camera,focal);s.camera=camera
 ld=bpy.data.lights.new(name+' sun','SUN');ld.energy=2.7;ld.angle=.16;sun=bpy.data.objects.new(name+' sun',ld);s.collection.objects.link(sun);sun.location=(-18,-20,27);aim(sun,(0,0,0))
 # Unobtrusive broad diffuse fill; no cinematic vignette/CRT baked yet.
 ld=bpy.data.lights.new(name+' sky fill','AREA');ld.energy=450;ld.shape='DISK';ld.size=18.;fill=bpy.data.objects.new(name+' sky fill',ld);s.collection.objects.link(fill);fill.location=(12,-8,16);aim(fill,(2,4,1))
 s['purpose']='Metric human-scale review scene only, not a runtime map or sprite bake.'
 s['model_units']='1 Blender unit = 1 metre';s['native_bake_start']='24 native pixels per metre, 30 degree orthographic elevation; calibrate against real Wardrobe and terrain before producing pixel assets.'

s=bpy.context.scene
# Medium perspective 3/4 above the street, with the fronts of the houses and church in view.
build(s,'Town — market frontage',TOWN,(15,-42,30),(1.6,3.2,2.8),44.8,(1.8,3.7,41.0,25.0,material('Town subdued earthen court',(.18,.15,.105))))
v=bpy.data.scenes.new('Village — croft and lane')
build(v,'Village — croft and lane',VILLAGE,(16,-43,28),(0,0,1.05),44.8,(0,0,40.5,27.0,material('Village olive meadow',(.13,.16,.075))))
# Libraries must remain relative to this review file, so a checkout can be moved.
for lib in bpy.data.libraries:
 if not lib.filepath.startswith('//'):raise RuntimeError('Nonportable linked path: '+lib.filepath)
bpy.context.window.scene=s
bpy.ops.wm.save_as_mainfile(filepath=str(OUT),compress=True)
print('Review source:',len(loaded),' distinct asset links,',len(TOWN),'+',len(VILLAGE),'instances; all metric/unit scale')
if '--render' in sys.argv or '--render-village' in sys.argv:
 for sc,tag in ([(v,'village')] if '--render-village' in sys.argv else [(s,'town'),(v,'village')]):
  bpy.context.window.scene=sc;sc.render.filepath=str(Path(tempfile.gettempdir())/f'kg-settlement-{tag}-study.png');bpy.ops.render.render(write_still=True,scene=sc.name)
