"""Independent exact production frame/anchor, capsule and shadow audit.
Optional --oracle compares against capture_combat_scenery.gd's real engine
output, including every authored frame and registered shadow texel.
"""
import argparse
import json
from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageDraw
from combat_scenery import CombatScenery, CATALOG, TREES, WILDERNESS, SUPPLIES, PITCH_X, PITCH_Y, _root_footprint, _capsule_strips


def native_box(poly):
    p=[(round(x*PITCH_X),round(-y*PITCH_Y)) for x,y in poly]
    return min(x for x,y in p),min(y for x,y in p),max(x for x,y in p),max(y for x,y in p)


def registered_mask(mask,anchor):
    yy,xx=np.where(np.asarray(mask)>0)
    return set(zip((xx-int(anchor[0])).tolist(),(yy-int(anchor[1])).tolist()))


def preview(art,out):
    cell=(168,150);cols=6;rows=math.ceil(len(CATALOG)/cols)
    canvas=Image.new('RGBA',(cell[0]*cols,cell[1]*rows),(69,68,51,255))
    ground=Image.open(art.art/'settlements'/'town'/'ground_2_2.png').convert('RGBA')
    grass=Image.open(art.art/'settlements'/'village'/'ground_0_1.png').convert('RGBA')
    draw=ImageDraw.Draw(canvas)
    for i,key in enumerate(CATALOG):
        x,y=i%cols*cell[0],i//cols*cell[1]
        # Actual shipped settlement ground, sampled at native pitch.
        tile=(grass if key in TREES or key.startswith(('Combat_Boulder','Combat_Stump','Combat_Fallen')) else ground).crop((0,0,cell[0],cell[1]))
        canvas.alpha_composite(tile,(x,y))
        rot=45 if key in WILDERNESS and art._wild_meta(key)['directions']==8 else 0
        im,a,_=art.pose(key,rot);mask,sa=art.shadow(key,rot)
        origin=(x+cell[0]//2,y+109)
        shade=Image.new('RGBA',mask.size,(0,0,0,0));shade.putalpha(mask.point(lambda p:round(p*.29)))
        canvas.alpha_composite(shade,(origin[0]-sa[0],origin[1]-sa[1]))
        canvas.alpha_composite(im,(origin[0]-a[0],origin[1]-a[1]))
        # Preview-only labels never enter game art.
        draw.rectangle((x,y+cell[1]-18,x+cell[0]-1,y+cell[1]-1),fill=(34,33,27,255))
        draw.text((x+4,y+cell[1]-15),key.removeprefix('Combat_').replace('_',' '),fill=(213,204,182,255))
    canvas.resize((canvas.width*2,canvas.height*2),Image.Resampling.NEAREST).save(out)


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--oracle',type=Path);parser.add_argument('--preview',type=Path);args=parser.parse_args()
    art=CombatScenery();checks=0;poses=0;old_rects=0;new_rects=0
    oracle=json.loads((args.oracle/'oracle.json').read_text()) if args.oracle else {}
    def check(value,label):
        nonlocal checks;checks+=1
        if not value:raise AssertionError(label)
    for key in CATALOG:
        directions=art.pose(key,0)[2]['directions']
        for h in range(directions):
            rot=h*45;name=f'{key}_{rot}';poses+=1
            image,anchor,meta=art.pose(key,rot)
            sx,sy,sw,sh=meta['source_rect']
            raw=Image.open(art.repo/meta['source']).convert('RGBA').crop((sx,sy,sx+sw,sy+sh))
            check(np.array_equal(np.asarray(raw),np.asarray(image)),name+' exact unmodified source crop')
            check(raw.size==image.size and image.getbbox()==(0,0,image.width,image.height),name+' lossless tight crop')
            check(all(isinstance(v,int) for v in anchor),name+' integer authored anchor')
            bounds=art._bounds(key,rot);strips=art._strips(key,rot)
            before=[bounds] if key in SUPPLIES else [b for a,c,r in art._capsules(key,rot) for b in _capsule_strips(a,c,r)]
            def cells(rects):
                return {(x,y) for a,b,c,d in rects for y in range(b,d) for x in range(a,c)}
            check(cells(before)==cells(strips),name+' exact collision-strip native union, no lost or extra cells')
            check(len(strips)<=len(before),name+' collision count never increased')
            old_rects+=len(before);new_rects+=len(strips)
            check(all(bounds[0]<=r[0]<r[2]<=bounds[2] and bounds[1]<=r[1]<r[3]<=bounds[3] for r in strips),name+' conservative strips inside registered physical AABB')
            # Test arbitrary fractional placement, including half-native
            # ties in both axes; exact same snapped origin for art/shadow/rects.
            for x,y in ((0.,0.),(.123,-.371),(2.5/24,-9.5/12),(-7.5/24,4.5/12)):
                x0,y0=round(x*PITCH_X),round(-y*PITCH_Y)
                check(native_box(art.footprint(key,x,y,rot))==(x0+bounds[0],y0+bounds[1],x0+bounds[2],y0+bounds[3]),name+' off-grid physical footprint anchor')
                check([native_box(p) for p in art.collisions(key,x,y,rot)]==[(x0+a,y0+b,x0+c,y0+d) for a,b,c,d in strips],name+' off-grid collision anchor')
            # Verify actual physical capsule support (including circular
            # perimeter and diagonal ends), not merely its outer rectangle.
            if key not in SUPPLIES:
                for a,b,r in art._capsules(key,rot):
                    ring=np.stack((np.cos(np.arange(64)*math.tau/64),np.sin(np.arange(64)*math.tau/64)),axis=1)*r
                    points=np.concatenate([a+(b-a)*t+ring for t in np.linspace(0,1,9)])
                    box=np.asarray(strips)
                    hit=(points[:,0,None]>=box[None,:,0]-1e-8)&(points[:,1,None]>=box[None,:,1]-1e-8)&(points[:,0,None]<=box[None,:,2]+1e-8)&(points[:,1,None]<=box[None,:,3]+1e-8)
                    check(np.any(hit,axis=1).all(),name+' all exact capsule witness points covered')
            mask,sa=art.shadow(key,rot,feather=False);soft,fa=art.shadow(key,rot)
            check(fa==sa and soft.size==mask.size and np.any(np.asarray(mask)>0),name+' integral projected shadow/feather anchor')
            if key in TREES:
                raw,root,_,_,_,_=art._raw_frame(key,rot)
                basal=_root_footprint(np.asarray(raw)[:,:,3],root,TREES[key][2]).astype(int)
                occupied=registered_mask(mask,sa)
                check(all(tuple(p) in occupied for p in basal),name+' every real basal root pixel connects to cast mask')
            if oracle:
                witness=oracle[name]
                source=Image.open(args.oracle/(name+'.png')).convert('RGBA');actual=np.asarray(image);expected=np.asarray(source)
                # Godot may normalize hidden RGB when saving an imported PNG;
                # no visible pigment or alpha differs and the adapter retains
                # all original source bytes, including hidden RGB.
                check(np.array_equal(actual[:,:,3],expected[:,:,3]) and np.array_equal(actual[actual[:,:,3]>0],expected[expected[:,:,3]>0]),name+' exact production visible RGBA')
                check(anchor==witness['anchor'] and witness['foot']==[104.,208.],name+' exact production ground snap/anchor')
                ref=Image.open(args.oracle/(name+'_shadow.png')).convert('RGBA').getchannel('A')
                check(registered_mask(mask,sa)==registered_mask(ref,witness['shadow_anchor']),name+' exact production shadow coverage at the same ground origin')
                lo,ly,hi,hy=witness['bounds_native']
                check(bounds[0]<=lo+1e-4 and bounds[1]<=ly+1e-4 and bounds[2]>=hi-1e-4 and bounds[3]>=hy-1e-4,name+' exact production physical footprint encompassed')
        if directions==1:
            # The production registry does not fabricate unseen angles.
            im0,a0,_=art.pose(key,0);im1,a1,_=art.pose(key,135)
            check(a0==a1 and np.array_equal(np.asarray(im0),np.asarray(im1)),key+' single view retains authored native orientation')
    if oracle:check(len(oracle)==poses,'complete engine pose inventory')
    if args.preview:preview(art,args.preview)
    print(f'Collision rectangle audit: {old_rects} → {new_rects} records (exact native cell union)')
    print(f'Combat scenery audit: {len(CATALOG)} assets, {poses} native poses, {checks} checks, 0 failures')
if __name__=='__main__':main()
