"""Preserve strong reference waterways/lakes, thin secondary tributaries."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
BASE=Path(__file__).resolve().parent
ROOT=BASE.parents[1]/"abbey4"/"art"/"world_map"
src=BASE/'reference'/'lodzkie-original.png'
a=np.array(Image.open(src).convert('RGBA'));rgb=a[:,:,:3].astype('float32');inside=a[:,:,3]>127
# Strong ink rather than pale antialiased tributary ink.
strong=inside & (rgb[:,:,0]<48) & (rgb[:,:,1]<125) & (rgb[:,:,2]>125) & (rgb[:,:,2]<175)
strong=ndi.maximum_filter(strong,size=3)
domain=np.array(Image.open(ROOT/'data'/'territory.png'))>127
minor_path=ROOT/'data'/'minor_river.png';major_path=ROOT/'data'/'major_river.png'
lake=np.array(Image.open(ROOT/'data'/'lake.png'))>127
H,W=domain.shape;pad=24;nw=1152;nh=round(a.shape[0]*nw/a.shape[1])
m=np.zeros(domain.shape,bool);m[pad:pad+nh,pad:pad+nw]=np.array(Image.fromarray(strong.astype('uint8')*255).resize((nw,nh),Image.Resampling.NEAREST))>0
m&=domain
m=ndi.binary_closing(m,iterations=1)|m
# Store the original classified river mask so reruns are idempotent.
archive=BASE/'reference_minor_river.png'
if not archive.exists():Image.open(minor_path).save(archive)
original=np.array(Image.open(archive))>127
# Remove fragmented pale ink remnants from the strong layer. Connect
# components only within the original traced network; keep substantial
# channel systems (and lake outlets), never arbitrary dotted specks.
groups,ng=ndi.label(ndi.binary_dilation(m,iterations=2),structure=np.ones((3,3)))
sizes=np.bincount(groups[m].ravel(),minlength=ng+1);sizes[0]=0
lake_near=set(np.unique(groups[ndi.binary_dilation(lake,iterations=3)]));lake_near.discard(0)
chosen=[i for i in range(1,ng+1) if sizes[i]>=105 or (i in lake_near and sizes[i]>=12)]
core_mark=m&np.isin(groups,chosen)
m=(core_mark|(original&ndi.binary_dilation(core_mark,iterations=3)))&domain
m=ndi.binary_closing(m,iterations=2)|m
g,n=ndi.label(m,structure=np.ones((3,3)));sz=np.bincount(g.ravel());sz[0]=0
m=sz[g]>=24
# Split the smaller network into individual tributary systems by subtracting
# a small buffer of the main rivers/lakes, then keep selected long branches.
core=m|lake;cut=ndi.binary_dilation(core,iterations=4)
branches=original&~cut&domain
lab,n=ndi.label(branches,structure=np.ones((3,3)));areas=np.bincount(lab.ravel());areas[0]=0
distance=ndi.distance_transform_edt(~core)
candidates=[]
for k in np.flatnonzero(areas>=45):
 ys,xs=np.where(lab==k)
 if len(ys)<45:continue
 near=float(distance[ys,xs].min())
 # Keep only meaningful branches, favoring connection to the larger waterways.
 if near<=8 and len(ys)>=70 and not np.any((xs-568)**2+(ys-521)**2<72**2):
  candidates.append((len(ys),int(k),float(xs.mean()),float(ys.mean())))
# Keep longest tributaries spaced across the map instead of every branch.
candidates.sort(reverse=True);selected=[];centers=[]
for area,k,x,y in candidates:
 if len(selected)>=10:break
 if any((x-a)**2+(y-b)**2<45**2 for a,b in centers):continue
 selected.append(k);centers.append((x,y))
kept=np.isin(lab,selected)
# Recover the original short attachment sections near the surviving heads;
# do not paint arbitrary straight connections.
kept |= original&ndi.binary_dilation(kept,iterations=6)&cut
reduced=(kept|m)&domain
Image.fromarray((m*255).astype('uint8')).save(major_path)
Image.fromarray((reduced*255).astype('uint8')).save(minor_path)
print('pruned river pixels',int(original.sum()),'->',int(reduced.sum()),'strong core',int(m.sum()),'preserved subsidiary systems',len(selected))
# diagnostic image using classification colors
land=np.array(Image.open(ROOT/'data'/'terrain_ids.png'))
col=np.array([[24,26,21],[70,92,55],[117,141,74],[174,179,93],[220,183,77]],dtype=np.uint8)
img=col[np.where(domain,land,0)];img[reduced]=[59,109,130];img[m]=[32,82,132];img[lake]=[24,137,182]
Image.fromarray(img).save(BASE/'previews'/'waterways-pruned.png')
