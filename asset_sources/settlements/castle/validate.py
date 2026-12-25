"""Audit exact native S sprite/source registration without Blender."""
import hashlib,json,math
from pathlib import Path
from PIL import Image
import numpy as np
from itertools import product
HERE=Path(__file__).resolve().parent
OUT=HERE.parents[2]/'abbey4'/'art'/'settlements'/'castle'
NAME='Castle_North_Facade'
meta=json.loads((OUT/(NAME+'.json')).read_text());source=json.loads((HERE/'manifest.json').read_text())['models'][0]
c=np.array(Image.open(OUT/meta['pigment']).convert('RGBA'));m=np.array(Image.open(OUT/meta['material']).convert('RGBA'))
checks=0
def check(v,reason):
 global checks;checks+=1
 if not v:raise AssertionError(reason)
check(hashlib.sha256((HERE/'North Castle.blend').read_bytes()).hexdigest()==meta['source_sha256'],'source hash')
check(c.shape==m.shape==(437,1014,4),'pigment/material size')
check(meta['heading_order']==['S'] and meta['angles_deg']==[0],'single fixed front')
check(meta['px_per_m']==24 and meta['elevation_deg']==30,'native pitch')
mask=c[:,:,3]!=0
check(np.array_equal(c[:,:,3],m[:,:,3]),'material registration')
check(np.all((c[:,:,3]==0)|(c[:,:,3]==255)),'binary pigment alpha')
check(np.all(c[~mask]==0) and np.all(m[~mask]==0),'transparent exterior')
check(not(mask[0].any() or mask[-1].any() or mask[:,0].any() or mask[:,-1].any()),'transparent trim gutters')
frame=meta['frames'][0];ax,ay=frame['anchor']
check(frame['rect']==[0,0,1014,437] and [ax,ay]==[507,385],'native crop and anchor')
check(mask.sum()==frame['opaque_pixels']>300000,'native coverage')
lo,hi=meta['metric_bounds'];check(np.max(abs(np.asarray([lo,hi])-np.asarray([source['local_min_m'],source['local_max_m']])))<.00002,'bounds match manifest')
pts=list(product(*zip(lo,hi)));xs=[24*p[0] for p in pts];ys=[-12*p[1]-24*math.cos(math.pi/6)*p[2] for p in pts]
yy,xx=np.where(mask)
check(xx.min()-ax>=math.floor(min(xs))-1 and xx.max()-ax<=math.ceil(max(xs))+1,'projected horizontal bounds')
check(yy.min()-ay>=math.floor(min(ys))-1 and yy.max()-ay<=math.ceil(max(ys))+1,'projected vertical bounds')
palette={tuple(row) for row in meta['source_responses']}
check(set(map(tuple,np.unique(m[mask,:3],axis=0)))<=palette,'material codes from source')
check(len(palette)>=5 and all(v[2]<16 for v in palette),'multiple valid response families')
# Each visible texel has a connected neighbor; no accidental 1px/2px debris.
pad=np.pad(mask,1);degree=np.zeros(mask.shape,dtype=np.uint8)
for dy,dx in product(range(3),repeat=2):
 if (dy,dx)!=(1,1):degree+=pad[dy:dy+437,dx:dx+1014]
check(not (mask&(degree==0)).any(),'detached pixel')
pair=mask&(degree==1);pp=np.pad(pair,1);neighbor=np.zeros(mask.shape,dtype=np.uint8)
for dy,dx in product(range(3),repeat=2):
 if (dy,dx)!=(1,1):neighbor+=pp[dy:dy+437,dx:dx+1014]
check(not(pair&(neighbor!=0)).any(),'detached two-pixel island')
s=meta['shadow'];shadow=np.array(Image.open(OUT/s['file']).convert('L'))
check(list(shadow.shape[::-1])==s['size']==[1179,264],'shadow size')
check(s['anchor']==[504,210],'shadow anchor')
check(shadow.min()==0 and shadow.max()==255 and np.any((shadow>0)&(shadow<255)),'shadow feather')
check(shadow[s['anchor'][1],s['anchor'][0]]==255,'shadow connected to actual ground anchor')
check(meta['gate_closed'] and source['gate_closed'],'closed castle gate')
# The requested art-only refinement retains the original geometry, complete
# visible silhouette and physical material/shadow buffers byte-for-byte.
check(hashlib.sha256(c[:,:,3].tobytes()).hexdigest()=='18992f48347005cbc702d9ce88aa1978aaf72e7b541d5d537795670f9c9c8881','original native alpha hash')
check(hashlib.sha256((OUT/meta['material']).read_bytes()).hexdigest()=='2bcd71d8f85984e2583ed17d0fba941e7a2dfcc7d5c881ff17c84aa4336bffaa','original material PNG exact')
check(hashlib.sha256((OUT/s['file']).read_bytes()).hexdigest()=='e1792a174a7ff01d8048ddd18cd01576ecd2019364907168a7970623c5de49a7','original physical shadow PNG exact')
check(18<=len(np.unique(c[mask,:3],axis=0))<=40,'limited shared pigment palette')
check(meta['pigment_finish'].startswith('castle material-constrained coarse patina'),'authored Vermis finish')

print(checks,'castle source/native sprite checks, 0 failures.')
