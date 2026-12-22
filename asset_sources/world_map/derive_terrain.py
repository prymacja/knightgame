"""Convert the attributed source geography to independent, editable material and water masks."""
from PIL import Image
from scipy import ndimage as ndi
import numpy as np
from pathlib import Path
import sys
BASE=Path(__file__).resolve().parent
ROOT=BASE.parents[1]/"abbey4"/"art"/"world_map"
SRC=Path(sys.argv[1]) if len(sys.argv)>1 else BASE/'reference'/'lodzkie-original.png'
ref=np.array(Image.open(SRC).convert('RGBA'));H,W=ref.shape[:2]
rgb=ref[:,:,:3].astype(np.float32);inside=ref[:,:,3]>127
palette=np.array([[130,167,122],[180,201,124],[218,233,122],[255,249,116]],dtype=np.float32)
# 1 dense forest, 2 regular forest, 3 grass, 4 wheat; exclude anti-aliased rivers.
best=np.full((H,W),1e9,dtype=np.float32);labels=np.zeros((H,W),dtype='uint8')
for i,c in enumerate(palette,1):
 d=((rgb-c)**2).sum(axis=2);sel=d<best;best[sel]=d[sel];labels[sel]=i
# Classify water strokes by closeness to the antialiased mixtures of
# each original land tone and the main channel ink. Preserve pale streams
# while rejecting antialiased land-region borders.
ink=np.array([0,81,152],dtype=np.float32);lakeink=np.array([0,147,221],dtype=np.float32)
tbest=np.zeros((H,W),dtype=np.float32);errbest=np.full((H,W),1e9,dtype=np.float32)
for c in palette:
 v=ink-c;t=np.clip(((rgb-c)*v).sum(axis=2)/(v*v).sum(),0,1)
 err=((rgb-(c+t[...,None]*v))**2).sum(axis=2)
 sel=err<errbest;errbest[sel]=err[sel];tbest[sel]=t[sel]
streams=inside&(tbest>.14)&(errbest<22)&(best>40)
main=streams&(tbest>.53)
lake=inside&(((rgb-lakeink)**2).sum(axis=2)<2300)&(rgb[:,:,2]>170)&(rgb[:,:,0]<65)
# Fill terrain underneath streams and lakes from nearest confident land,
# so the water is independent from the classified ground map.
reliable=inside&(best<150)&~streams&~lake
_,idx=ndi.distance_transform_edt(~reliable,return_indices=True)
labels=labels[tuple(idx)]
# A regular native-coordinate canvas with a transparent outline margin.
nw=1152;nh=round(H*nw/W);pad=24;cw=1200;ch=((nh+2*pad+23)//24)*24
def resize(a,method=Image.Resampling.NEAREST):
 return np.array(Image.fromarray(a).resize((nw,nh),method))
def canvas(a,val=0):
 out=np.full((ch,cw),val,dtype=a.dtype);out[pad:pad+nh,pad:pad+nw]=a;return out
territory=canvas(resize(inside.astype('uint8')*255))>127
land=canvas(resize(labels),3)
# Maximum filter prevents subpixel streams disappearing in native downsampling.
# Close one-pixel discontinuities, but remove tiny isolated components.
def resample_lines(a):
 b=ndi.maximum_filter(a,size=3)
 c=canvas(resize(b.astype('uint8')*255))>0
 c=ndi.binary_closing(c,iterations=1)|c
 k,num=ndi.label(c,structure=np.ones((3,3)));count=np.bincount(k.ravel());count[0]=0
 return count[k]>=7
s=resample_lines(streams);m=resample_lines(main);l=canvas(resize(lake.astype('uint8')*255))>127
# Water channel width is a gameplay/cartographic interpretation, not a literal width.
s &= territory;m &= territory;l &= territory
for name,a in [('territory',territory*255),('terrain_ids',land),('minor_river',s*255),('major_river',m*255),('lake',l*255)]:
 Image.fromarray(a.astype('uint8')).save(ROOT/'data'/f'{name}.png')
palimg=Image.fromarray(land.astype('uint8'),'P')
# An indexed PNG stores the unchanged 0–4 material IDs, but opens in a
# normal pixel editor with easily distinguished colors.
palette_view=[24,26,21,70,92,55,117,141,74,174,179,93,220,183,77]+[0]*((256-5)*3)
palimg.putpalette(palette_view);palimg.save(ROOT/'data'/'terrain_ids.png');Image.fromarray(land.astype('uint8')).save(ROOT/'data'/'terrain_ids_raw.png')
print('native canvas',cw,ch,'source extent',nw,nh,'land',np.bincount(land[territory].ravel()),'stream',s.sum(),'major',m.sum(),'lake',l.sum())
# Diagnostic: compare the independent indexed layers, not a rendered landscape.
col=np.array([[24,26,21],[70,92,55],[117,141,74],[174,179,93],[220,183,77]],dtype=np.uint8)
img=col[np.where(territory,land,0)]
img[s]=[59,109,130];img[m]=[32,82,132];img[l]=[24,137,182]
(BASE/'previews').mkdir(exist_ok=True)
Image.fromarray(img).save(BASE/'previews'/'lodzkie-classification.png')
