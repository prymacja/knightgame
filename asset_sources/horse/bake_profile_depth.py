"""Additive native west/east head ownership masks for far-side mounted polearms.
Blender: blender -b --python asset_sources/horse/bake_profile_depth.py
Never rewrites existing horse pigment, material, shadow, or tack assets.
"""
import pathlib,sys
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
import bake as B
import bake_gear as G
import bake_coats as C
import numpy as np

def main():
    W,H=B.W,B.H
    naked=C.read_native(B.ART/'horse_turn.png')
    mats=C.read_native(B.ART/'horse_turn_spec.png')
    atlas=np.zeros((16*H,8*W,4),dtype=np.uint8)
    row=0
    for clip,count in B.CLIPS.items():
        for frame in range(count):
            base,fore,rider=B.pose(clip,frame)
            cloth=G.cloth(base,rider,clip,frame)
            armor=G.armor(base,rider,clip,frame)
            for col,h in enumerate((0,4)):
                pigment,material,head,_,_,_=B.raster(base,fore,rider,h,(0,4))
                assert np.array_equal(pigment,naked[row*H:(row+1)*H,h*W:(h+1)*W])
                assert np.array_equal(material,mats[row*H:(row+1)*H,h*W:(h+1)*W])
                z,_,_,_=G.raster(base,h)
                zc,cl,_,_=G.raster(cloth,h,z.copy(),'cloth')
                _,ar,_,arf=G.raster(armor,h,z.copy(),'armor',(0,4))
                _,bo,_,bof=G.raster(armor,h,zc.copy(),'armor',(0,4))
                bare=head[:,:,3]>0
                masks=[bare,bare & (cl[:,:,3]==0),
                       (bare & (ar[:,:,3]==0)) | (arf>0),
                       (bare & (cl[:,:,3]==0) & (bo[:,:,3]==0)) | (bof>0)]
                for variant,mask in enumerate(masks):
                    x=(variant*2+col)*W
                    atlas[row*H:(row+1)*H,x:x+W][mask]=255
            row+=1
    B.png(B.ART/'horse_profile_depth.png',atlas)
    print('Exact native profile head ownership: 128 registered mask cells.')
if __name__=='__main__':main()
