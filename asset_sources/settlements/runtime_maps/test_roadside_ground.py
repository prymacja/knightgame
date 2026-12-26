"""Independent exact production arena witness + village ground invariants."""
from pathlib import Path
import argparse
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt
from roadside_ground import (roadside_ground,arena_reference,arena_noise,
    _road_mask,_road_wear,_masked_ground,_coordinates,_source_pixels,_variation,_byte_image,TERRAIN)


def standin_plan():
    """Diagnostic-only rough west/east lane and irregular loose central market.
    Production village placement is authored separately in the main compiler.
    """
    return {'seed':1449,'road_polygons':[
        {'surface':'earth','polygon':[[-44,-4.7],[-34,-3.3],[-25,-5.0],[-18,-4.4],[-13,-5.1],[-5,-3.9],[6,-4.2],[15,-4.3],[23,-2.8],[34,-3.2],[44,-4.5],[44,3.8],[34,4.4],[24,3.6],[15,5.7],[6,4.9],[-5,4.7],[-15,5.9],[-24,4.8],[-34,5.1],[-44,3.2]]},
        {'surface':'earth','polygon':[[-13,-4.9],[-10,-6.8],[-5,-7.2],[1,-5.8],[6,-7.7],[12,-5.8],[14,-.4],[12.6,4.8],[8.2,8.5],[1,9.3],[-4.7,7.5],[-10.6,8.8],[-13.6,3.2]]},
        {'surface':'earth','polygon':[[-26,4],[-24.5,4.2],[-24.5,7.5],[-22.1,10.8],[-23.2,12.2],[-26,8.6]]},
        {'surface':'earth','polygon':[[20,-3],[22.6,-2.9],[23.6,-7.2],[27,-10.4],[25.8,-11.8],[21,-8.6]]}]}

def main():
    ap=argparse.ArgumentParser();ap.add_argument('--arena-dir',type=Path,required=True,help='Actual Godot export from export_roadside_ground.gd');ap.add_argument('--preview-dir',type=Path);a=ap.parse_args()
    for i,name in [(1,'grass'),(2,'dirt_path')]:
        game=np.asarray(Image.open(a.arena_dir/f'native-arena-source-{i}.png').convert('RGB'));source=np.asarray(Image.open(TERRAIN/(name+'.png')).convert('RGB'))
        assert np.array_equal(game,source),name+' imported game source differs'
    for name in ('road','plains'):
        raw=np.asarray(Image.open(a.arena_dir/f'native-arena-{name}.png').convert('RGB'));wit=np.asarray(arena_reference((640,360),terrain=name));assert np.array_equal(raw,wit),name+' actual engine reference mismatch'
        for x,y,w,h in [(0,0,96,96),(17,13,137,231),(511,305,129,55)]:
            sub=np.asarray(arena_reference((w,h),offset=(x,y),full_extent=(640,360),terrain=name));assert np.array_equal(sub,wit[y:y+h,x:x+w]),name+' native crop seam'
        print(name,'230,400 RGB pixels exactly equal to production Godot arena terrain; crop seams exact')
    # Independent engine hash witnesses including negative coordinates.
    for x,y,z,n in [(0,0,1449,11),(1,0,1449,35),(-1,5,1449,98),(123,456,321,66),(3,2,0,49),(0,0,0,92)]:assert round(float(arena_noise(x,y,z))*255)==n
    plan=standin_plan();o=(44*24,55*12);sz=(2112,1116);point=lambda p:(round(p[0]*24)+o[0],round(-p[1]*12)+o[1]);mask=_road_mask(plan,sz,point)
    im=roadside_ground(plan,o,sz,point,details=False);out=np.asarray(im);assert im.mode=='RGB' and im.size==sz
    again=np.asarray(_masked_ground(mask,sz,seed=1449,strip_height=133));assert np.array_equal(out,again),'ground compiler strip boundaries change pigment'
    signed=distance_transform_edt(mask)-distance_transform_edt(~mask)
    # Outside the finite threshold fringe, ground is EXACT old plains, not a
    # vaguely similar new palette or arbitrary round color patches.
    exact_grass=np.asarray(arena_reference(sz,terrain='plains'));field=signed<-13
    assert np.array_equal(out[field],exact_grass[field]),'unrelated village grass changed'
    x,y=_coordinates(sz,(0,0));noise=arena_noise(x,y,1449);exact_dirt=np.asarray(_byte_image(_variation(_source_pixels('dirt_path',x,y)*.95,x,y,noise)));core=signed>7
    assert np.array_equal(out[core],exact_dirt[core]),'road/market center changed from native arena dirt'
    fringe=(signed>=-13)&(signed<=7);assert np.any(np.any(out[fringe]!=exact_grass[fringe],axis=1));assert np.any(np.any(out[fringe]!=exact_dirt[fringe],axis=1))
    blank=roadside_ground({},o,sz,point,details=False);assert np.array_equal(np.asarray(blank),exact_grass),'empty road plan no longer plain arena ground'
    print(int(field.sum()),'untouched exact arena grass texels;',int(core.sum()),'exact dirt core texels;',int(fringe.sum()),'bounded weathered fringe;',out.shape[0]*out.shape[1],'total native texels, strip reassembly exact')
    # Optional minority tracks lose color to the same arena grass; no abrupt
    # overlay at shared intersections, and the main lane still matches arena dirt.
    low=standin_plan();high=standin_plan();low['road_polygons'][2]['wear']=.60;low['road_polygons'][3]['wear']=.60;high['road_polygons'][2]['wear']=.85;high['road_polygons'][3]['wear']=.85
    grades=_road_wear(low,sz,point);lo=np.asarray(roadside_ground(low,o,sz,point,details=False));hi=np.asarray(roadside_ground(high,o,sz,point,details=False))
    minor=(grades>.5)&(grades<.9)&(signed>3)
    assert minor.sum()>100,'stand-in tracks missing'
    grass64=exact_grass.astype(np.int16)
    assert np.abs(lo.astype(np.int16)-grass64)[minor].mean()<np.abs(hi.astype(np.int16)-grass64)[minor].mean(),'lower wear should expose more grass'
    main=(grades==1)&(signed>13)&(distance_transform_edt(~((grades>.0)&(grades<.999)))>18)
    assert np.array_equal(lo[main],exact_dirt[main]) and np.array_equal(hi[main],exact_dirt[main]),'minor tracks altered deep main road/market'
    assert np.array_equal(lo[signed<-18],exact_grass[signed<-18]),'minor wear leaked beyond finite verge'
    # Reversed polygon order preserves the same max-union and color at junctions.
    rev=dict(low,road_polygons=list(reversed(low['road_polygons'])));assert np.array_equal(np.asarray(roadside_ground(rev,o,sz,point,details=False)),lo)
    alt=np.asarray(_masked_ground(grades>0,sz,seed=1449,strip_height=117,wear=grades));assert np.array_equal(lo,alt),'minor-track strip seam'
    print(int(minor.sum()),'graded minor track texels; wear monotonic, exact main road, exact exterior, order-independent and strip invariant')
    if a.preview_dir:
        a.preview_dir.mkdir(parents=True,exist_ok=True);im.save(a.preview_dir/'village-roadside-ground-proof.png');overview=im.copy();overview.thumbnail((1300,800));overview.save(a.preview_dir/'village-roadside-ground-overview.png')
        cx,cy=point([0,2]);crop=im.crop((cx-320,cy-180,cx+320,cy+180));crop.resize((1280,720),Image.Resampling.NEAREST).save(a.preview_dir/'village-roadside-market-2x.png')
        Image.fromarray(lo).save(a.preview_dir/'village-roadside-worn-proof.png')
        ref=Image.open(a.arena_dir/'native-arena-road.png').convert('RGB');cmp=Image.new('RGB',(1280,380),'#25241f');cmp.paste(ref,(0,20));cmp.paste(crop,(640,20));d=ImageDraw.Draw(cmp);d.text((8,5),'Actual roadside arena native terrain',fill='#dbceaa');d.text((648,5),'Village irregular market terrain (native)',fill='#dbceaa');cmp.save(a.preview_dir/'village-roadside-comparison.png')
if __name__=='__main__':main()
