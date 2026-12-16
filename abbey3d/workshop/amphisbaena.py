"""Export just the original two-headed rig and its three in-place clips."""
import bpy as b
from pathlib import Path
src = Path(__file__).parent
b.ops.wm.open_mainfile(filepath=str(src/'Amphisbaena Animated.blend'),load_ui=False)
rig = next(o for o in b.context.scene.objects if o.type=='ARMATURE')
body = next(o for o in rig.children if o.type=='MESH')
b.ops.object.select_all(action='DESELECT')
for ob in [body,rig]:
    ob.select_set(True)
b.context.view_layer.objects.active=rig
mesh=body.data
# Retain the source material colours on each corner. No procedural studio lighting.
for attr in list(mesh.color_attributes):
    mesh.color_attributes.remove(attr)
colors = mesh.color_attributes.new(name='Manuscript',type='FLOAT_COLOR',domain='CORNER')
for face in mesh.polygons:
    c=mesh.materials[face.material_index].diffuse_color
    for i in face.loop_indices:
        colors.data[i].color=c
rig.animation_data.action=None
for action in list(b.data.actions):
    if action.name not in ('Idle','Walk','Bite'):
        b.data.actions.remove(action)
        continue
    print(action.name,action.frame_range[:])
    track=rig.animation_data.nla_tracks.new()
    track.name=action.name
    strip=track.strips.new(action.name,1,action)
    strip.action_slot=action.slots[0]
    strip.extrapolation='NOTHING'
    track.mute=True
rig.location.x=0.
b.context.scene.frame_set(1)
b.ops.export_scene.gltf(filepath=str(src.parent/'assets/amphisbaena.glb'),
    export_format='GLB',use_selection=True,export_yup=True,export_vertex_color='ACTIVE',
    export_materials='NONE',export_animations=True,export_animation_mode='NLA_TRACKS',
    export_frame_range=False,export_force_sampling=True,export_cameras=False,export_lights=False)
