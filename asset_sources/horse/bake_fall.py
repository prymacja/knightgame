"""Twelve grounded, native horse defeat frames in all eight headings.
Studio only: the travelling horse has no mortality/health subsystem.
The original jointed horse, tack, barding and dyed/heraldic caparison are
all posed together. Keep the existing action sheets completely untouched.
"""
import sys,math,json
from pathlib import Path
import numpy as np
from math import sin,cos,pi
SRC=Path(__file__).resolve().parent
sys.path.insert(0,str(SRC))
import bake as B
import bake_coats as C
import bake_gear as Gear
V=B.V
N=12
from fall_articulation import Death

def pose(i):
    body,foreground,rider=B.pose('Idle',0)
    cloth=Gear.cloth(body,rider,'Idle',0);armor=Gear.armor(body,rider,'Idle',0)
    if i==0:return body,foreground,rider,cloth,armor
    death=Death(i)
    limbs=death.limbs(dict(body))
    body={k: limbs[k] if k.startswith(('Fore ','Hind ')) else (death.bend(v,k),f,m) for k,(v,f,m) in body.items()}
    cloth={k:(death.bend(v,k,True),f,m,front,uv if uv is not None else np.stack((np.clip((v[:,1]+17.)/32.,0,1),np.clip((29.-v[:,2])/22.,0,1)),axis=1)) for k,(v,f,m,front,uv) in cloth.items()}
    armor={k:(death.bend(v,k,True),f,m,front,uv) for k,(v,f,m,front,uv) in armor.items()}
    # The body bears the weight. Loose caparison and plates cannot hold
    # the horse up above the floor; fold their ground-facing vertices.
    floor=min(p[0][:,2].min() for p in body.values())
    for v,*_ in body.values():v[:,2]-=floor
    for parts in (cloth,armor):
        for v,*_ in parts.values():v[:,2]=np.maximum(.05,v[:,2]-floor)
    rider=death.bend(np.array([rider]),'Seat')[0];rider[2]-=floor
    return body,foreground,rider,cloth,armor

def main():
    W,H=B.W,B.H
    color=np.zeros((N*H,8*W,4),np.uint8);spec=color.copy()
    gear={k:color.copy() for k in ('cloth','armor','armor_over_cloth','shadow_cloth','shadow_armor','shadow_both')}
    idle=C.read_native(B.ART/'horse_turn.png');idle_spec=C.read_native(B.ART/'horse_turn_spec.png')
    old_gear={k:C.read_native(B.ART/f'horse_gear_{k}.png') for k in ('cloth','armor','armor_over_cloth','shadow_cloth','shadow_armor','shadow_both')}
    old_crops={'cloth':Gear.CLOTH_CROP,'armor':Gear.ARMOR_CROP,'armor_over_cloth':Gear.ARMOR_CROP}
    audit=[];poses=[]
    for i in range(N):
        base,front,rider,cloth,armor=pose(i)
        poses.append(('Fall',i,base,front,rider))
        for h in range(8):
            c,m,*_=B.raster(base,front,rider,h)
            if i==0:c=idle[:H,h*W:(h+1)*W].copy();m=idle_spec[:H,h*W:(h+1)*W].copy()
            z,_,_,_=Gear.raster(base,h)
            zc,cl,cls,clf=Gear.raster(cloth,h,z.copy(),'cloth',())
            _,ar,ars,arf=Gear.raster(armor,h,z.copy(),'armor',())
            _,bo,bos,bof=Gear.raster(armor,h,zc.copy(),'armor',())
            cl_mask=cl[:,:,3]>0
            u=cl[:,:,1]/255.;v=cl[:,:,2]/255.
            folds=(.07*np.sin(u*6*pi+v*.85)+.03*np.sin(u*12*pi-v*1.1))*np.clip(v*1.4,0,1)
            cl[:,:,0][cl_mask]=np.clip(cl[:,:,0][cl_mask].astype(float)+folds[cl_mask]*255,1,255).astype(np.uint8)
            cl[:,:,3][cl_mask]=128+(cls[:,:,0][cl_mask]==5).astype(np.uint8)
            for a,a_spec in ((ar,ars),(bo,bos)):
                mask=a[:,:,3]>0;a[:,:,3][mask]=128+(a_spec[:,:,0][mask]==B.MATS['barding_edge'][1][0]).astype(np.uint8)
            layers={'cloth':cl,'armor':ar,'armor_over_cloth':bo}
            if i==0:
                for key in old_crops:
                    x,y,w,hh=old_crops[key]
                    layers[key][:]=0
                    layers[key][y:y+hh,x:x+w]=old_gear[key][:hh,h*w:(h+1)*w]
            for key,layer in [('shadow_cloth',np.maximum(c[:,:,3],layers['cloth'][:,:,3])),('shadow_armor',np.maximum(c[:,:,3],layers['armor'][:,:,3])),('shadow_both',np.maximum(np.maximum(c[:,:,3],layers['cloth'][:,:,3]),layers['armor_over_cloth'][:,:,3]))]:
                out=np.zeros_like(c);out[layer>0]=255;layers[key]=out
            yy,xx=np.where(c[:,:,3]>0)
            assert len(xx)>200 and min(xx.min(),yy.min())>0 and xx.max()<W-1 and yy.max()<H-1,(i,h)
            assert np.array_equal(c[:,:,3],m[:,:,3])
            # Exact body coverage and gear placement all fit native cell.
            for key,layer in layers.items():
                yy,xx=np.where(layer[:,:,3]>0)
                assert len(xx)>20 and min(xx.min(),yy.min())>0 and xx.max()<W-1 and yy.max()<H-1,(key,i,h)
                gear[key][i*H:(i+1)*H,h*W:(h+1)*W]=layer
            color[i*H:(i+1)*H,h*W:(h+1)*W]=c;spec[i*H:(i+1)*H,h*W:(h+1)*W]=m
            audit.append([i,h,int(np.count_nonzero(c[:,:,3]))])
    B.png(B.ART/'horse_fall.png',color);B.png(B.ART/'horse_fall_spec.png',spec)
    for key,pal in C.COATS.items():B.png(B.ART/f'horse_fall_{key}.png',C.recolor(color,spec,pal))
    for key,img in gear.items():
        filename=f'horse_gear_shadow_fall_{key.removeprefix("shadow_")}.png' if key.startswith('shadow_') else f'horse_gear_fall_{key}.png'
        B.png(B.ART/filename,img)
    (SRC/'fall-audit.json').write_text(json.dumps({'cells':len(audit),'anchor':[B.AX,B.AY],'counts':audit},indent=2))
    # A standalone editable action, separate from approved live model.
    B.make_blend(poses,'Horse-fall.blend',{'Fall':N})
    print('Horse Fall:',len(audit),'native grounded cells, five coats, caparison, barding and paired silhouettes')

if __name__=='__main__':main()
