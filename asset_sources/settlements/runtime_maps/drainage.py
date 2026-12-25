"""Compose actual eight-heading drainage-kit art into walkable native ground.
No runtime collision or sprite-node copies. Closely registered source gutter
segments run on the physical grade, with a continuous dark channel beneath
and matching individually placed bridge slabs over pedestrian crossings.
"""
from pathlib import Path
from functools import lru_cache
import json,math
import numpy as np
from PIL import Image,ImageDraw

class DrainageArt:
    def __init__(self,folder):self.folder=Path(folder)
    @lru_cache(maxsize=24)
    def frame(self,key,heading):
        data=json.loads((self.folder/(key+'.json')).read_text());img=Image.open(self.folder/(key+'.png')).convert('RGBA')
        f=next(r for r in data['frames'] if r['rotation_deg']%360==heading%360);x,y,w,h=f['rect']
        im=img.crop((x,y,x+w,y+h))
        if key=='Drain_Gutter_2m':
            # The physical depression is shallow, not a black pit. Lift
            # its darkest source pigment gently toward damp ochre/olive,
            # preserving native opacity, coping silhouette and directional light.
            raw=np.asarray(im).copy();rgb=raw[:,:,:3].astype(np.float32);lum=rgb@np.array([.2126,.7152,.0722]);lift=np.clip((64-lum)*.55,0,14)*(raw[:,:,3]>0)
            raw[:,:,:3]=np.rint(rgb+lift[:,:,None]*np.array([1.10,1.0,.76])).clip(0,255).astype(np.uint8);im=Image.fromarray(raw,'RGBA')
        return im,f['anchor']
    def compose(self,ground,plan,point):
        if not plan.get('drainage_paths'):return ground
        target=ground.convert('RGBA');d=ImageDraw.Draw(target)
        for path in plan['drainage_paths']:
            a=point(path['a']);b=point(path['b']);heading=path['heading_deg'];width=round(path['inner_width_m']*(12 if heading%180==0 else 24))
            # This narrow recessed dark base joins source segments without
            # any pinhole at exact nominal 2m end-to-end anchors.
            d.line([tuple(a),tuple(b)],fill=(55,51,39,255),width=max(2,width-1))
        # Alternate the two physically illuminated source orientations on
        # neighboring modules. No mirrored texture/relief or repositioned cells.
        counter={}
        for r in plan['instances']:
            if r['kind']!='drainage' or r['collection']!='Drain_Gutter_2m':continue
            k=r['drainage_path'];i=counter.get(k,0);counter[k]=i+1
            h=r['rotation_deg']+(180 if i%2 else 0);im,anchor=self.frame(r['collection'],h);x,y=point([r['x'],r['y']]);target.alpha_composite(im,(x-anchor[0],y-anchor[1]))
        # Restrained muddy/wet ripples inside the real channel, never on
        # the road verge. Small aligned native streaks recur irregularly;
        # low-contrast olive highlights communicate shallow standing water.
        px=target.load()
        for path in plan['drainage_paths']:
            a=point(path['a']);b=point(path['b']);dx=b[0]-a[0];dy=b[1]-a[1];L=math.hypot(dx,dy);ux,uy=dx/L,dy/L
            k=0;t=11
            while t<L-5:
                count=2+(k%2);off=1+(k%3==0)
                for q in range(count):
                    x=round(a[0]+ux*(t+q));y=round(a[1]+uy*(t+q)+off);r,g,b0,alpha=px[x,y]
                    lum=.2126*r+.7152*g+.0722*b0
                    if lum<69: px[x,y]=(round(r*.68+81*.32),round(g*.68+77*.32),round(b0*.68+60*.32),alpha)
                k+=1;t+=17+(k*13%23)
        # Real stone bridge frames always over the gutter, never under it.
        for r in plan['instances']:
            if r['kind']!='drainage' or r['collection']!='Drain_Stone_Footbridge':continue
            im,anchor=self.frame(r['collection'],r['rotation_deg']);x,y=point([r['x'],r['y']]);target.alpha_composite(im,(x-anchor[0],y-anchor[1]))
        return target.convert('RGB')
