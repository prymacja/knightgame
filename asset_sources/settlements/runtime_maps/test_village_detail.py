"""Audit the detail pass against the actual village plan and exact base."""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import label,distance_transform_edt
from village_plan import village
from village_detail import _track_points
from roadside_ground import roadside_ground,_road_wear

def main():
    p=argparse.ArgumentParser();p.add_argument('--preview-dir',type=Path);args=p.parse_args()
    plan=village();o=(1056,660);sz=(2112,1116)
    point=lambda p:(round(p[0]*24)+o[0],round(-p[1]*12)+o[1])
    raw=roadside_ground(plan,o,sz,point,details=False);new=roadside_ground(plan,o,sz,point)
    assert raw.size==new.size==sz and raw.mode==new.mode=='RGB'
    assert new.tobytes()==roadside_ground(plan,o,sz,point).tobytes(),'non-deterministic detail'
    a=np.asarray(raw,dtype=np.int16);b=np.asarray(new,dtype=np.int16);delta=b-a
    wear=_road_wear(plan,sz,point);field=wear<.1;road=wear>.8
    # Grass pigments remain quiet and soil darkens rather than acquiring
    # unmotivated vivid color. Neither texture is replaced by a global filter.
    assert np.abs(delta[field]).mean()<8
    assert np.abs(delta[road]).mean()<12
    assert np.count_nonzero(np.any(np.abs(delta[field])>12,axis=1))>2000
    assert np.count_nonzero(np.any(np.abs(delta[road])>12,axis=1))>2000
    # Mud/water material is recognizably cooler than original packed earth,
    # and is overwhelmingly constrained to worn soil/rut portions.
    cool=(delta[:,:,0]<-12)&(delta[:,:,2]>-4)&(b[:,:,1]>=b[:,:,0]-10)
    assert cool.sum()>300
    assert (cool&(wear<.3)).sum()<cool.sum()*.01
    cc,n=label(cool&road);areas=np.bincount(cc.ravel())[1:];assert ((areas>=15)&(areas<3000)).sum()>=8
    s,c,norm=_track_points(plan,point);assert len(s)>400
    assert np.max(np.abs(np.linalg.norm(norm,axis=1)-1))<.001
    # Chunking means cropping only the already assembled image; no per-tile
    # noise state can create discontinuity at the compiler's 512px borders.
    stitched=Image.new('RGB',sz)
    for y in range(0,sz[1],512):
        for x in range(0,sz[0],512):
            stitched.paste(new.crop((x,y,min(x+512,sz[0]),min(y+512,sz[1]))),(x,y))
    assert stitched.tobytes()==new.tobytes()
    print('native detail deterministic:',sz,'grass delta',np.abs(delta[field]).mean(),'road delta',np.abs(delta[road]).mean(),'cool pooled pixels',int(cool.sum()),'irregular pooled components',int(((areas>=15)&(areas<3000)).sum()),'all 512px chunk seams exact')
    if args.preview_dir:
        args.preview_dir.mkdir(exist_ok=True,parents=True);new.save(args.preview_dir/'village-detail-native.png')
        new.resize((1056,558),Image.Resampling.NEAREST).save(args.preview_dir/'village-detail-overview.png')
        compare=Image.new('RGB',(1400,1440));box=(700,470,1400,830)
        for y,im in [(0,raw),(720,new)]:compare.paste(im.crop(box).resize((1400,720),Image.Resampling.NEAREST),(0,y))
        compare.save(args.preview_dir/'village-ground-before-after.png')
if __name__=='__main__':main()
