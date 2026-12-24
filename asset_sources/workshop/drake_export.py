"""Export the animated Drake's five timeline clips as named GLB animations.
The source blend has editable transform keys; extracting each action from
its own timeline interval preserves every baked pose.
Usage: blender -b --python asset_sources/workshop/drake_export.py
"""
import bpy as b
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'asset_sources/workshop'
b.ops.wm.open_mainfile(filepath=str(WORK/'Drake Animated.blend'))
scene=b.context.scene
objects=[o for o in b.data.objects if o.type=='MESH']
CLIPS={'Idle':12,'Walk':16,'Strike':30,'Recoil':8,'Fall':12}
poses={}; folds={}
for f in range(1,1+sum(CLIPS.values())):
    scene.frame_set(f)
    poses[f]={o.name:o.matrix_world.copy() for o in objects}
    folds[f]={o.name:o.data.shape_keys.key_blocks['Gathered wing'].value for o in objects if o.data.shape_keys}
for o in objects:
    o.animation_data_clear()
    o.rotation_mode='QUATERNION'
    if o.data.shape_keys:o.data.shape_keys.animation_data_clear()
start=1
for clip,count in CLIPS.items():
    for o in objects:
        # Construct independent per-part motions on a local clip timeline.
        data=o.animation_data_create()
        data.action=None
        for i in range(count):
            o.matrix_world=poses[start+i][o.name]
            for k in ('location','rotation_quaternion','scale'):
                o.keyframe_insert(data_path=k,frame=i+1,group=clip)
        action=data.action
        action.name=clip+' / '+o.name
        data.action=None
        track=data.nla_tracks.new()
        track.name=clip
        strip=track.strips.new(clip,start,action)
        strip.name=clip
        track.mute=False
        if o.data.shape_keys:
            keys=o.data.shape_keys; data=keys.animation_data_create();data.action=None
            for i in range(count):
                k=keys.key_blocks['Gathered wing'];k.value=folds[start+i][o.name]
                k.keyframe_insert(data_path='value',frame=i+1,group=clip)
            action=data.action;action.name=clip+' / '+o.name+' fold';data.action=None
            track=data.nla_tracks.new();track.name=clip;strip=track.strips.new(clip,start,action);strip.name=clip;track.mute=False
    start+=count
scene.frame_set(1)
b.ops.export_scene.gltf(filepath=str(ROOT/'asset_sources/assets/drake_animated.glb'),
    export_format='GLB',export_vertex_color='ACTIVE',export_all_vertex_colors=True,
    export_animations=True,export_animation_mode='NLA_TRACKS',export_anim_slide_to_zero=True,
    export_cameras=False,export_lights=False,export_bake_animation=True)
print('Exported named Drake animation tracks')
