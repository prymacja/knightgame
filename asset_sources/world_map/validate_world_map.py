"""Verify native-scale geometry, bridges, walls, and map data without running Godot."""
from pathlib import Path
import math,json
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as ndi
from material_tools import spline
ROOT=Path(__file__).resolve().parent.parents[1]/'abbey4'/'art'/'world_map'
m=json.loads((ROOT/'map.json').read_text());W,H=m['native_size'];paths={r['name']:r for r in m['paths']}
def mask(n):return np.array(Image.open(ROOT/'data'/f'{n}.png'))>127
minor=mask('minor_river');major=mask('major_river');lake=mask('lake');domain=mask('territory')
water=(minor|ndi.binary_dilation(major,iterations=1))&~lake
assert np.array_equal(np.array(Image.open(ROOT/'data'/'terrain_ids.png')),np.array(Image.open(ROOT/'data'/'terrain_ids_raw.png')))
assert len(m['town']['gates'])==5 and len([p for p in m['props'] if p.get('settlement')=='central' and p['kind']=='house_two_story'])==18
assert not any(p.get('settlement')=='southeast' and p['kind'] in ('house','house_two_story') for p in m['props'])
checks=0
for r in m['paths']:
 im=Image.new('L',(W,H));ImageDraw.Draw(im).line([tuple(k) for k in spline(r['points'],r.get('closed',False),steps=14)],fill=255,width=1)
 on=np.array(im)>127; assert not (on&lake).any() and not (on&~domain).any(),r['name']
 yy,xx=np.where(on&water);bs=[b for b in m['bridges'] if r['name'] in b['routes']]
 for x,y in zip(xx,yy):
  covered=False
  for b in bs:
   a=math.radians(b['angle']);d=np.array([math.cos(a),math.sin(a)]);perp=np.array([-d[1],d[0]])
   l,w=(18,10) if b['kind']=='stone_bridge' else (14,8)
   for px,py in b['parts']:
    q=np.array([x-px,y-py]);covered |= abs(q@d)<=l/2+1 and abs(q@perp)<=w/2+1
  assert covered,(r['name'],x,y)
  checks+=1
for b in m['bridges']:
 expect='stone_bridge' if any(paths[r]['material']=='cobble_road' for r in b['routes']) else 'wooden_bridge'
 assert expect==b['kind'],b
wall=np.asarray(m['town']['wall_polygon']);p=[p for p in m['props'] if p.get('role') in ('fortification','gate')]
sizes={'wall_horizontal':(16,6),'wall_vertical':(4,16),'tower_round':(8,13),'tower_square':(8,13),'gatehouse':(17,14)}
for a,b in zip(wall,np.roll(wall,-1,axis=0)):
 for w in np.linspace(a,b,int(np.linalg.norm(b-a))+1):
  ok=False
  for z in p:
   theta=math.radians(z.get('angle',0));diff=w-np.array(z['position']);u=[math.cos(theta),math.sin(theta)];v=[-math.sin(theta),math.cos(theta)];dims=sizes[z['kind']]
   ok|=abs(diff@u)<=dims[0]/2+1 and abs(diff@v)<=dims[1]/2+1
  assert ok,w
print(f'PASS: {len(m["bridges"])} native bridge structures, every {checks} wet road centerline pixel covered; wall perimeter/gates continuous; terrain IDs synchronized; town/monastery replacements valid.')
