"""Native projected drainage, integrated into the existing cobble pigment.
The linked source meshes remain authoritative for coping and stone bridges.
The shallow, muddy run and its eight flowing phases are rasterized before the
same maximum-union solar shade as the surrounding ground; no extra lights.
"""
from pathlib import Path
from functools import lru_cache
import json
import numpy as np
from PIL import Image,ImageFilter

PHASES=8
FLOW_FPS=5

class DrainageArt:
    def __init__(self,folder):self.folder=Path(folder)
    @lru_cache(maxsize=24)
    def frame(self,key,heading):
        data=json.loads((self.folder/(key+'.json')).read_text());img=Image.open(self.folder/(key+'.png')).convert('RGBA')
        f=next(r for r in data['frames'] if r['rotation_deg']%360==heading%360);x,y,w,h=f['rect']
        return img.crop((x,y,x+w,y+h)),f['anchor']

    def compose(self,ground,plan,point):
        """Return the static ground and local unshaded animated patches."""
        target=ground.copy();patches=[]
        for index,path in enumerate(plan.get('drainage_paths',[])):
            a=np.array(point(path['a']));b=np.array(point(path['b']))
            horizontal=path['heading_deg']%180==0
            rows=[r for r in plan['instances'] if r.get('drainage_path')==path['id']]
            gutter=[];bridges=[]
            for r in rows:
                is_gutter=r['collection']=='Drain_Gutter_2m'
                heading=r['rotation_deg']+(180 if is_gutter and len(gutter)%2 else 0)
                im,anchor=self.frame(r['collection'],heading);x,y=point([r['x'],r['y']])
                (gutter if is_gutter else bridges).append((im,(x-anchor[0],y-anchor[1])))
            bounds=[(x,y,x+im.width,y+im.height) for im,(x,y) in gutter+bridges]
            x0,y0=max(0,min(r[0] for r in bounds)-3),max(0,min(r[1] for r in bounds)-3)
            x1,y1=min(target.width,max(r[2] for r in bounds)+3),min(target.height,max(r[3] for r in bounds)+3)
            box=(x0,y0,x1,y1);w,h=x1-x0,y1-y0
            bg=target.crop(box).convert('RGB');base=np.asarray(bg,dtype=np.float32)
            # Sample the actual underlying paving, not a separately colored
            # strip. A gentle neighborhood average anchors the stone hue and
            # prevents shaded gutter joints from turning into black outlines.
            local=np.asarray(bg.filter(ImageFilter.GaussianBlur(5)),dtype=np.float32)
            def layer(records):
                out=Image.new('RGBA',(w,h))
                for im,(x,y) in records:out.alpha_composite(im,(x-x0,y-y0))
                return np.asarray(out,dtype=np.float32)
            stone=layer(gutter);bridge=layer(bridges)
            yy,xx=np.mgrid[y0:y1,x0:x1]
            # Project down from the physical ground datum to the shallow
            # depression. The depth offset is vertical on screen.
            across=(yy-a[1]-1.5) if horizontal else (xx-a[0])
            along=(xx-a[0])*(1 if b[0]>a[0] else -1) if horizontal else (yy-a[1])*(1 if b[1]>a[1] else -1)
            length=abs(b[0]-a[0]) if horizontal else abs(b[1]-a[1])
            end=np.clip(np.minimum(along+1,length-along+1)/4,0,1)
            half=4.4 if horizontal else 7.3
            # Keep neighboring individual cobbles visible through the coping
            # at the outer edge, with broad native steps rather than a hard
            # parallel border. Preserve variation from the baked stone faces.
            wear=.88+.12*np.sin(along*.33+np.sin(along*.12)*2+index)
            edge=np.clip((half+.8-np.abs(across))/(half*.65),0,1)
            weight=(stone[:,:,3]/255*end*edge*wear*.64)[:,:,None]
            tone=base*.42+local*.58+(stone[:,:,:3]-65)*.52+np.array([-7,-6,-5])
            laid=base*(1-weight)+tone*weight
            # The shallow water is warmer and greener than stone, not a
            # blue stream. Irregular sediment modulates the wetness, while
            # the narrower continuous core conveys an actual connected run.
            wet_half=1.42 if horizontal else 2.85
            wet_width=wet_half+.28*np.sin(along*.19+index)
            wet=np.clip((wet_width+0.6-np.abs(across))/.95,0,1)*end
            wet*=.88+.09*np.sin(along*.083+index*2)
            sediment=3*np.sin(along*.145+index+across*.6)+2*np.sin(along*.46+across*.9)
            muddy=local+np.array([-19,-12,-23])+sediment[:,:,None]
            muddy+=((stone[:,:,:3].mean(axis=2)-57)*.12)[:,:,None]
            bridge_weight=(bridge[:,:,3]/255)[:,:,None]
            # Bridge slabs also receive a little local stone patina, but keep
            # their actual ridge, undercut and registered native silhouette.
            flagstone=bridge[:,:,:3]*.68+(local-3)*.32
            frames=[]
            for phase in range(PHASES):
                downstream=-along if path.get('flow_reverse') else along
                # One native pixel per phase, periodic in the longitudinal
                # coordinate, staggered across the channel. The slow sediment
                # field varies the ripple trains so seams are not conspicuous.
                u=(downstream-phase+np.round(across*.6)+index*3)%PHASES
                wave=np.select([u<2,u==2,u>=6],[10,3,-4],default=0)
                wave=wave*(.65+.35*np.sin(along*.072+index)**2)
                water=muddy+wave[:,:,None]*np.array([.85,1.,.75])
                rgb=laid*(1-wet[:,:,None])+water*wet[:,:,None]
                rgb=rgb*(1-bridge_weight)+flagstone*bridge_weight
                frames.append(np.rint(rgb).clip(0,255).astype(np.uint8))
            target.paste(Image.fromarray(frames[0],'RGB'),(x0,y0))
            changed=np.any(np.any(np.stack(frames)!=frames[0],axis=3),axis=0)
            if changed.any():
                ys,xs=np.where(changed);l,t,r,bt=xs.min(),ys.min(),xs.max()+1,ys.max()+1
                patches.append((index,(x0+l,y0+t,x0+r,y0+bt),[f[t:bt,l:r] for f in frames],changed[t:bt,l:r]))
        return target,patches

    @staticmethod
    def save_flow(patches,shadow,ground,folder):
        """Store only changed water pixels, shadowed exactly like base ground."""
        records=[]
        occupied=np.zeros((ground.height,ground.width),dtype=bool)
        # Later joining paths and stone crossings take precedence; preserve
        # their static pigment and never repaint a perpendicular flow twice.
        for index,box,frames,changed in reversed(patches):
            x,y,r,b=box;w,h=r-x,b-y;shade=1-.29*(np.asarray(shadow.crop(box),dtype=np.float32)/255)
            changed=changed & np.all(frames[0]==np.asarray(ground.crop(box)),axis=2) & ~occupied[y:b,x:r]
            occupied[y:b,x:r]|=changed
            atlas=Image.new('RGBA',(w,h*PHASES))
            for i,frame in enumerate(frames):
                pixels=np.rint(frame.astype(np.float32)*shade[:,:,None]).astype(np.uint8)
                # Fully opaque only where its color changes across the cycle.
                # Bridge pixels and everything outside the water are unchanged.
                rgba=np.dstack((pixels,np.where(changed,255,0).astype(np.uint8)))
                rgba[~changed]=0
                atlas.paste(Image.fromarray(rgba,'RGBA'),(0,i*h))
            fn=f'drain_flow_{index}.png';atlas.save(folder/fn,optimize=True)
            records.append({'file':fn,'rect':[int(n*2) for n in (x,y,w,h)],'frames':PHASES,'fps':FLOW_FPS})
        return list(reversed(records))
