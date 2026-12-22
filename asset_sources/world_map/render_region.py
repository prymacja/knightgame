"""Render the fantasy map from independent indexed geography, route curves and props.
Material synthesis and the hard native grid are reused from World Map V2.
"""
from pathlib import Path
import json,argparse
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as ndi
from material_tools import field,noise,smooth,blend,spline,BAYER
BASE=Path(__file__).resolve().parent
ROOT=BASE.parents[1]/"abbey4"/"art"/"world_map"
def read(n):return np.array(Image.open(ROOT/'data'/f'{n}.png'))
def signed(a):
 return ndi.distance_transform_edt(a)-ndi.distance_transform_edt(~a)
def weight(d,r,X,Y):
 a=smooth((d+r)/(2*r));v=a*4;f=np.floor(v)
 return np.clip((f+((v-f)>BAYER[Y%4,X%4]))/4,0,1).astype(np.float32)
def load_material(n,X,Y,seed):
 src=np.array(Image.open(ROOT/'materials'/f'{n}.png').convert('RGB'))
 return field(src,X,Y,seed)
def path_distance(route,W,H):
 mask=Image.new('L',(W,H));d=ImageDraw.Draw(mask)
 pts=spline(route['points'],route.get('closed',False),steps=12)
 d.line([tuple(a) for a in pts],fill=255,width=1)
 return ndi.distance_transform_edt(~(np.asarray(mask)>127)).astype(np.float32)
def render(spec):
 terrain=read('terrain_ids');domain=read('territory')>127
 minor=read('minor_river')>0;major=read('major_river')>0;lake=read('lake')>0
 H,W=terrain.shape;Y,X=np.indices((H,W),dtype='int64');seed=spec['seed']
 mats={}
 for index,n in enumerate(['grass','forest_floor','wheatfield','dirt_path','cobble_road','river','lake','cobblestone']):
  mats[n]=load_material(n,X,Y,seed+index*41)
 # World-anchored, irregularly softened categorical regions. The palette
 # itself is data and remains editable. Distances are independent of texture.
 warp=(noise(X,Y,23,seed+110)-.5)*5+(noise(X,Y,8,seed+111)-.5)*2.0
 alpha=[]
 for cls in range(1,5):
  d=signed(terrain==cls).astype(np.float32)+warp
  alpha.append(weight(d,5.0,X,Y))
 weights=np.stack(alpha,axis=-1);weights/=np.maximum(weights.sum(axis=-1,keepdims=True),1e-6)
 dense=np.maximum(mats['forest_floor'].astype('int16')-9,0).astype('uint8')
 land=np.zeros((H,W,3),dtype=np.float32)
 for i,mat in enumerate([dense,mats['forest_floor'],mats['grass'],mats['wheatfield']]):
  land+=mat*weights[:,:,i,None]
 land=np.clip(np.round(land),0,255).astype('uint8')
 # Planned settlement clearing: soften ground near a forest village into
 # a grass/dirt opening, not remove the classification data.
 for v in spec['villages']:
  x,y=v['center'];d=39-np.hypot(X-x,Y-y)+warp
  settlement=blend(mats['grass'],mats['dirt_path'],np.full(X.shape,.18,dtype=np.float32))
  if terrain[y,x] in (1,2):land=blend(land,settlement,weight(d,7,X,Y))
 # The walled town uses a restrained compacted-earth court ground,
 # still blended into surrounding grass inside its actual editable perimeter.
 if spec.get('town'):
  townmask=Image.new('L',(W,H));ImageDraw.Draw(townmask).polygon([tuple(p) for p in spec['town']['wall_polygon']],fill=255)
  td=signed(np.asarray(townmask)>127).astype(np.float32)
  paving=np.array(Image.open(ROOT/'repeat_tiles'/'cobblestone.png').convert('RGB'))
  townfloor=paving[Y%paving.shape[0],X%paving.shape[1]]
  land=blend(land,townfloor,weight(td-1,2,X,Y))
  cx,cy=spec['town']['center'];plaza=20-np.hypot(X-cx,Y-cy)+warp*.45
  court=blend(townfloor,mats['cobble_road'],np.full(X.shape,.32,dtype=np.float32))
  land=blend(land,court,weight(plaza,2,X,Y))
 # Two route fields union all continuous spline strokes of the same kind.
 roadfields={}
 for mat in ('dirt_path','cobble_road'):
  d=np.full(X.shape,-1e5,dtype=np.float32)
  for route in [p for p in spec['paths'] if p['material']==mat]:
   dist=path_distance(route,W,H)
   np.maximum(d,route['width']/2-dist,out=d)
  d+=(noise(X,Y,25,seed+50)-.5)*2.5
  roadfields[mat]=d
  verge_material=np.where((td>0)[...,None],townfloor,mats['dirt_path']) if spec.get('town') else mats['dirt_path']
  verge=blend(land,verge_material,np.full(X.shape,.5,dtype=np.float32))
  land=blend(land,verge,weight(d+2.0,2.1,X,Y))
  land=blend(land,mats[mat],weight(d,1.4,X,Y))
 # All rivers and lakes share one water field, keeping confluences continuous.
 # A small widening of major ink strokes makes the reference visible at gameplay scale.
 wa=signed(minor).astype(np.float32)-.05
 wb=signed(major).astype(np.float32)+.75
 wl=signed(lake).astype(np.float32)
 channel=np.maximum(wa,wb);water=np.maximum(channel,wl)
 water+=(noise(X,Y,13,seed+83)-.5)*.8
 # Damped, narrow silt buffers and shallow shore. No rectangular water tiles.
 silt=blend(land,mats['dirt_path'],np.full(X.shape,.43,dtype=np.float32))
 silt=np.maximum(silt.astype(np.int16)-6,0).astype(np.uint8)
 land=blend(land,silt,weight(water+1.6,1.5,X,Y))
 wat=blend(mats['river'],mats['lake'],weight(wl+1,2.0,X,Y))
 shallow=blend(wat,np.broadcast_to(np.array([81,92,70],dtype=np.uint8),wat.shape),np.full(X.shape,.34,dtype=np.float32))
 wat=blend(shallow,wat,weight(water-.5,1.5,X,Y))
 land=blend(land,wat,weight(water,.7,X,Y))
 # Explicit bridge landmarks replace the previous painted ford candidates.
 # They are a separate layer above water and below structures/actors.
 image=Image.fromarray(land).convert('RGBA')
 smooth_domain=ndi.gaussian_filter(domain.astype('float32'),1.0)>.5
 image.putalpha(Image.fromarray((smooth_domain*255).astype('uint8')))
 def draw_sprite(kind,position,anchor='ground',angle=0):
  x,y=position
  f=BASE/'reference'/'knight-ref.png' if kind=='knight' else ROOT/'props'/f'{kind}.png'
  sprite=Image.open(f).convert('RGBA')
  if abs(angle)>.01:sprite=sprite.rotate(-angle,resample=Image.Resampling.NEAREST,expand=True)
  if anchor=='center':offset=(round(x-sprite.width/2),round(y-sprite.height/2))
  else:offset=(round(x-sprite.width//2),round(y-sprite.height+1))
  image.alpha_composite(sprite,offset)
 for bridge in spec.get('bridges',[]):
  for part in bridge['parts']:draw_sprite(bridge['sprite'],part,'center',0)
 for obj in sorted(spec['props'],key=lambda x:x['position'][1]):
  draw_sprite(obj['kind'],obj['position'],obj.get('anchor','ground'),obj.get('angle',0))
 # Preserve the source outline so props do not extend into uncharted space.
 image.putalpha(Image.fromarray((smooth_domain*255).astype('uint8')))
 return image
def main():
 parser=argparse.ArgumentParser();parser.add_argument('--map',default=str(ROOT/'map.json'));parser.add_argument('--out',default=str(BASE/'region.png'));a=parser.parse_args()
 spec=json.load(open(a.map));image=render(spec);image.save(a.out);print('Rendered',image.size,'from',len(spec['paths']),'editable paths and',len(spec['props']),'props.')
if __name__=='__main__':main()
