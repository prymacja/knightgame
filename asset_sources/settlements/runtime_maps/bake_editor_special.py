"""Bake the missing authentic directional church and cloister poses for editor.

The canonical production S frame is deliberately NOT rerendered, so editor
import of the deployed town/village remains byte exact. The castle frontage
is an intentional one-sided model and receives no fictional rotations.
"""
import argparse, hashlib, importlib.util, json, sys, tempfile
from pathlib import Path
from types import SimpleNamespace
import bpy
import numpy as np
from PIL import Image
HERE=Path(__file__).resolve().parent
ROOT=HERE.parent
def load(path,name):
    spec=importlib.util.spec_from_file_location(name,path);module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);return module
bake=load(ROOT/'bake'/'bake.py','settlement_native_bake')
vermis=load(HERE/'vermis.py','settlement_native_vermis')
SPECIAL={'Cloister_Hospital_Orphanage':'cloister/Cloister.blend',
         'Village_Stone_Parish_Church':'village_church/Village Church.blend'}
def run(out):
    cfg=SimpleNamespace(samples=24,threads=2,max_pixels=3500000)
    out.mkdir(parents=True,exist_ok=True)
    for name,file in SPECIAL.items():
        src=ROOT/file;scene,camera,aov,direction=bake.init_scene(cfg)
        with bpy.data.libraries.load(str(src),link=False,assets_only=True) as (available,dest):
            if name not in available.collections:raise RuntimeError('Missing source collection: '+name)
            dest.collections=[name]
        coll=dest.collections[0];points,lo,hi=bake.bounds_of(scene,coll);palette=bake.add_material_aov(coll)
        indices=[i for i in range(8) if i!=2] # production S index remains canonical
        with tempfile.TemporaryDirectory(prefix='editor-special-native-') as tmp:
            raw=bake.render_pack(scene,camera,aov,direction,coll,points,indices,cfg,Path(tmp))
            frames=[]
            for i,c,m,anchor in raw:
                color,material,anchor=bake.reduce_pixels(c,m,anchor,palette,False)
                color=np.array(vermis.style(Image.fromarray(color),origin=(-anchor[0],-anchor[1])))
                frames.append((i,color,material,anchor))
        color,material,meta=bake.pack(frames)
        Image.fromarray(color).save(out/(name+'.png'),compress_level=8)
        row={'collection':name,'source':file,'source_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),
             'px_per_m':24,'elevation_deg':30,'metric_bounds':[[round(v,5) for v in lo],[round(v,5) for v in hi]],
             'frames':meta,'atlas_size_px':[color.shape[1],color.shape[0]],'pigment':name+'.png'}
        (out/(name+'.json')).write_text(json.dumps(row,indent=2)+'\n')
        print('EDITOR SPECIAL',name,'seven real missing rotations',flush=True)
def main():
    p=argparse.ArgumentParser();p.add_argument('--out',required=True,type=Path)
    run(p.parse_args(sys.argv[sys.argv.index('--')+1:]).out)
if __name__=='__main__':main()
