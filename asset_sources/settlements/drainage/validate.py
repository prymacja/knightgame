"""Audit standard native atlas geometry, palette, materials and anchor registration."""
import importlib.util,hashlib,json
from pathlib import Path
import numpy as np
from PIL import Image
HERE=Path(__file__).resolve().parent
OUT=HERE.parents[2]/'abbey4'/'art'/'settlements'/'drainage'
spec=importlib.util.spec_from_file_location('packer',HERE.parent/'bake'/'pack.py')
pack=importlib.util.module_from_spec(spec);spec.loader.exec_module(pack)
rows=pack.verify_folder(OUT)
model=json.loads((HERE/'manifest.json').read_text())['models'];checks=0
def check(v,*msg):
 global checks;checks+=1
 if not v:raise AssertionError(msg)
check(len(rows)==2,'two assets')
for row in rows:
 name=row['collection'];m=json.loads((OUT/(name+'.json')).read_text());source=next(x for x in model if x['collection']==name)
 check(row['source_sha256']==hashlib.sha256((HERE/'Drainage Kit.blend').read_bytes()).hexdigest(),'source hash',name)
 check(np.max(abs(np.asarray(m['metric_bounds'])-np.asarray([source['local_min_m'],source['local_max_m']])))<.00002,'bounds match manifest',name)
 check(row['frames']==8 and m['px_per_m']==24 and m['elevation_deg']==30,'native 8 directions',name)
 check(row['isolated_1_2px_components']==0,'no stray native pixels',name)
 check(m['walkable'] and m['gutter_axis']=='X','ground data',name)
 check(m['pigment_finish'].startswith('shared Vermis native-grid'),'shared palette and dither',name)
 raw=np.array(Image.open(OUT/m['pigment']).convert('RGBA'));n=len(np.unique(raw[raw[:,:,3]>0,:3],axis=0))
 check(5<=n<=70,'limited palette',name,n)
 for f in m['frames']:
    x,y,w,h=f['rect'];ax,ay=f['anchor']
    check(0<=ax<=w and 0<=ay<=h,'ground pivot inside trimmed frame',name,f)
 check(len({tuple(f['rect']) for f in m['frames']})==8,'independent directional crops',name)
 check(row['opaque_pixels']>2000,'visible area',name)
bridge=next(x for x in model if 'Footbridge' in x['collection'])
gutter=next(x for x in model if 'Gutter' in x['collection'])
check(gutter['local_min_m'][0]==-1 and gutter['local_max_m'][0]==1,'exact repeat joins')
check(bridge['local_max_m'][1]>=.4 and bridge['local_min_m'][1]<=-.4,'crossing spans gutter and banks')
check(bridge['local_max_m'][2]<.12 and gutter['local_min_m'][2]>=-.2,'shallow walkable dimensions')
print(checks,'drainage native/metadata checks (plus independent standard 16-frame atlas audits), 0 failures.')
