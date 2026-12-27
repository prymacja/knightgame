"""Read-only reproducible mesh contact fixtures for enemy guard audit.
Run Blender background: blender -b --python asset_sources/guard_contact_points.py -- /tmp/guard-points.json.
No atlas, model, or gameplay resource is rewritten. Legacy dragon pixel sample is
independently registered in the test fixture because this archived rig needs a newer Blender.
"""
import sys, pathlib, importlib.util, numpy as np, json, ast, tempfile, bpy
root=pathlib.Path(__file__).resolve().parent
output=pathlib.Path(sys.argv[sys.argv.index('--')+1]) if '--' in sys.argv else pathlib.Path(tempfile.gettempdir())/'guard-contact-points.json'
def module(path,name,strip=False):
 p=root/path
 if strip:
  a=ast.parse(p.read_text());a.body=[n for n in a.body if not (isinstance(n,ast.Expr) and isinstance(n.value,ast.Call) and isinstance(n.value.func,ast.Name) and n.value.func.id=='main')];ns={'__file__':str(p),'__name__':name};exec(compile(a,str(p),'exec'),ns);return type('M',(),ns)
 spec=importlib.util.spec_from_file_location(name,p);m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m
sys.argv=['blender','--',str(pathlib.Path(tempfile.gettempdir())/'kg-guard-models')]
snake=module('snakes/bake.py','snake');wood=module('woodland_beasts/bake.py','wood');beast=module('beasts/bake.py','beast');canid=module('canine/bake.py','canid');demon=module('small_demon/bake.py','demon',True);hare=module('passive_wildlife/bake_killer_hare.py','hare')
result={}
def build(key,frames,fn,part,projection=(1,1)):
 points=[]
 for i in range(frames):
  p=fn(i); v=p[part][0]; c=v[-10:].mean(axis=0) if part=='Crown and muzzle' else v.mean(axis=0)
  points.append([round(float(x)*2,3) for x in c])
 result[key]={'points':points,'projection':projection}
for kind in ['giant_snake','two_legged_snake','winged_snake','king_cobra']:build(kind,16,lambda i,k=kind:snake.pose(k,'Strike',i),'Crown and muzzle')
for key,dog in [('wolf',False),('dog',True)]:
 for clip in ['Strike','Leap']:build(key+'_'+clip.lower(),12,lambda i,clip=clip,dog=dog:canid.pose(clip,i,dog),'nose',(.5,.8660254))
beast.KIND='giant_rat';build('giant_rat',10,lambda i:beast.pose('Strike',i),'Nose')
build('boar',12,lambda i:wood.rig('boar','Strike',i),'Nasal disc')
build('bear',12,lambda i:wood.rig('bear','Strike',i),'Fore1 wide paw')
build('bear_second',12,lambda i:wood.rig('bear','Strike',i),'Fore-1 wide paw')
build('small_demon',10,lambda i:demon.pose('Strike',i),'Palm 1',(.5,.8660254))
build('killer_hare',12,lambda i:hare.rig('Strike',i),'Nose')
tranes=module('passive_wildlife/bake_tranes.py','tranes');build('tranes',12,lambda i:tranes.rig('Strike',i),'Nose')
build('stag',18,lambda i:hare.base.rig('stag','Charge',i),'Nose')
# The Drake uses its original evaluated keyed mesh, not a rescaled fixture.
bpy.ops.wm.open_mainfile(filepath=str(root/'workshop'/'Drake Animated.blend'),load_ui=False)
scene=bpy.context.scene
jaw=bpy.data.objects['Jaw'];points=[]
for i in range(30):
    scene.frame_set(29+i);bpy.context.view_layer.update()
    v=np.array([tuple(jaw.matrix_world@x.co) for x in jaw.data.vertices]);c=v.mean(axis=0)
    points.append([round(float(c[0])*32,3),round(float(-c[1])*32,3),round(float(c[2])*32,3)])
result['drake']={'points':points,'projection':[1,1]}
output.write_text(json.dumps(result,indent=2)+'\n')
print('DONE', list(result))
