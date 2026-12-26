"""Independent native editor asset catalogue checks (no game state changes).

Run --source-only before expensive geometry projection, and run normally on
the final committed catalogue. Pass --work /tmp/... to also compare every
mesh-derived physical shadow byte-for-byte against its fresh projector output.
"""
import argparse,json,math,tempfile
from functools import lru_cache
from pathlib import Path
import churchyard
from PIL import Image
import numpy as np
from build_editor_catalog import (EditorSources,AtlasPages,ROOT,REPO,SETTLEMENTS,OUT,save_exact_atlas,
    ROTATIONS,CASTLE,CLOISTER,CHURCH,DRAINAGE,CATEGORIES,GATES,architectural_geometry,
    rotated,rect_poly,category,label,world_box,image_path,exact_texture,same_pixels)
checks=0
def check(ok,*why):
    global checks;checks+=1
    if not ok:raise AssertionError(why)
def inside(p,r):
    x,y,w,h=r
    return x<=p[0]<x+w and y<=p[1]<y+h
def test_sources(src):
    check(len(src.keys)==len(set(src.keys)) and len(src.keys)>=110,'broad true editor asset inventory')
    check(set(category(k) for k in src.keys)==set(CATEGORIES),'all useful editor categories')
    for key in src.keys:
        check(label(key) and category(key) in CATEGORIES,'clear source identity',key)
        rots=src.rotations(key);check(rots in (ROTATIONS,(0,)),'authored pose rotations only',key,rots)
    check(src.rotations(CASTLE)==(0,) and src.rotations(CLOISTER)==ROTATIONS and src.rotations(CHURCH)==ROTATIONS,'castle fixed; real source models rotate')
    # Gate openings retain genuine passability and side pier collisions for
    # every native rotation, even where an old map only had a fixed gate.
    for key,gap in GATES.items():
        md=src.atlas.metadata(key);lo,hi=md['metric_bounds']
        for rot in ROTATIONS:
            bounds,col,sort,occlude=architectural_geometry(key,md,rot)
            def proj(p):return (2*p[0]*24,-2*p[1]*12)
            for y in (lo[1]*.70,0,hi[1]*.70):
                q=proj(rotated([(0,y)],rot)[0])
                check(not any(inside(q,r) for r in col),'center of actual gate blocked',key,rot,q)
            for x in ((lo[0]-gap)/2,(hi[0]+gap)/2):
                q=proj(rotated([(x,0)],rot)[0])
                check(any(inside(q,r) for r in col),'missing gate pier',key,rot,q)
            check(bounds[2]>0 and bounds[3]>0,'gate bounds',key,rot)
    # Exact camera-ground axis and native pitch, no independent scaling.
    check(world_box(rect_poly(-1,-1,1,1))==[-48,-24,96,48],'native settlement metric pitch')
    # Atlas pages must preserve source bytes, exact crop and guard gutter.
    with tempfile.TemporaryDirectory() as td:
        out=Path(td)
        for mode in ('RGBA','L'):
            pages=AtlasPages(mode,max_size=32);rows=[];ims=[]
            for i,(w,h) in enumerate(((17,7),(8,18),(22,12),(9,9),(3,3),(12,4))):
                seed=np.random.default_rng(i);shape=(h,w,4) if mode=='RGBA' else (h,w)
                im=Image.fromarray(seed.integers(0,256,shape,dtype=np.uint8),mode)
                rec={};pages.add(('test',i),im,rec,'path','region');rows.append(rec);ims.append(im)
            files=pages.write(out,mode)
            check(len(files)>1,'bounded multi-page atlases',mode)
            occupied={}
            for rec,im in zip(rows,ims):
                path=out/Path(rec['path']).name;x,y,w,h=rec['region']
                page=Image.open(path)
                check(page.width<=32 and page.height<=32,'bounded atlas dimensions',mode,path)
                check(np.array_equal(np.asarray(im),np.asarray(page.crop((x,y,x+w,y+h)))),'atlas pixel preservation',mode,rec)
                a=np.asarray(page)
                check(not a[y-1:y+h+1,x-1].any() and not a[y-1:y+h+1,x+w].any() and not a[y-1,x-1:x+w+1].any() and not a[y+h,x-1:x+w+1].any(),'explicit zero guard gutter',rec)
                for other in occupied.setdefault(path,[]):
                    bx,by,bw,bh=other
                    check(x+w<=bx or bx+bw<=x or y+h<=by or by+bh<=y,'atlas regions overlap',rec,other)
                occupied[path].append(rec['region'])
        # Lossless indexed RGBA including exact partially transparent colors.
        pal=np.asarray([[[0,0,0,0],[90,83,60,255],[18,26,24,128]],[[101,97,72,255],[90,83,60,255],[0,0,0,0]]],dtype=np.uint8)
        f=out/'palette_test.png';save_exact_atlas(Image.fromarray(pal),f)
        check(Image.open(f).mode=='P' and np.array_equal(np.asarray(Image.open(f).convert('RGBA')),pal),'exact indexed RGBA palette encoding')
        dedup=AtlasPages('L',32);first={};second={};im=Image.new('L',(7,5),124)
        dedup.add(('first',0),im,first,'path','region');dedup.add(('second',0),im,second,'path','region')
        dedup.write(out,'dedup');check(first==second,'identical actual source masks share exact region')
@lru_cache(maxsize=32)
def load_full(path,mode):
    return Image.open(path).convert(mode)
def load_region(path,region,mode='RGBA'):
    p=image_path(path);check(p.is_file(),'catalogue texture missing',path)
    im=load_full(p,mode)
    if region is not None:
        x,y,w,h=region
        check(all(isinstance(v,int) for v in region) and min(x,y)>=0 and w>0 and h>0 and x+w<=im.width and y+h<=im.height,'valid native region',path,region)
        im=im.crop((x,y,x+w,y+h))
    return im

def validate_runtime(src,work=None):
    data=json.loads((OUT/'catalog.json').read_text())
    check(data['schema']==1,'catalogue schema')
    by_key={x['key']:x for x in data['assets']}
    check(len(by_key)==len(data['assets'])==len(src.keys) and set(by_key)==set(src.keys),'complete source key correspondence')
    aliases={};nposes=0;direct_count=0;atlas_count=0
    shadows_idx=json.loads((work/'shadows/shadows.json').read_text()) if work else {}
    for key,item in by_key.items():
        check(item['category']==category(key) and item['label']==label(key),'stable labels/categories',key)
        check(tuple(p['rotation'] for p in item['poses'])==src.rotations(key),'complete authored directions',key)
        for p in item['poses']:
            nposes+=1;rot=p['rotation'];a=p['anchor']
            check(p['rect'][:2]==[-2*a[0],-2*a[1]],'ground registration',key,rot)
            im=load_region(p['texture'],p.get('texture_region'))
            check(p['rect'][2:]==[2*im.width,2*im.height],'native pitch preserved',key,rot)
            check(np.any(np.asarray(im)[:,:,3]),'nonempty physical frame',key,rot)
            check(all(isinstance(v,int) and v%2==0 for v in p['rect']+p['bounds']+[p['sort_offset']]),'integer native world pitch',key,rot)
            for r in p['collision']:check(len(r)==4 and min(r[2:])>0 and all(isinstance(v,int) and v%2==0 for v in r),'native collision rectangles',key,rot,r)
            # Original source shapes and exact pigment whenever source is
            # already available; optional special tmp directory checks their
            # seven actual Blender renderings rather than inferred flips.
            if key not in (CLOISTER,CHURCH) or rot==0 or src.special_dir is not None:
                expected,anchor,md,direct=src.pose(key,rot)
                check(a==anchor and same_pixels(im,expected),'original native pose pixels',key,rot)
                bounds,collision,sort,occlude=src.geometry(key,md,rot)
                check((p['bounds'],p['collision'],p['sort_offset'],p['occlude'])==(bounds,collision,sort,occlude),'source metric geometry',key,rot)
            elif rot!=0:
                md=src.single(key);bounds,collision,sort,occlude=src.geometry(key,md,rot)
                check((p['bounds'],p['collision'],p['sort_offset'],p['occlude'])==(bounds,collision,sort,occlude),'rotated source physical geometry',key,rot)
            if p['texture'].startswith('res://art/settlements/editor/'):atlas_count+=1
            else:direct_count+=1
            for alias in p.get('aliases',[]):
                check(alias not in aliases,'ambiguous original map path',alias)
                aliases[alias]=(key,p)
                check(same_pixels(im,load_region(alias,None)),'lossless original alias',alias)
            if p['shadow']:
                mask=load_region(p['shadow'],p.get('shadow_region'),'L')
                check(max(mask.getextrema())==255 and min(mask.getextrema())==0,'nonempty projected solar silhouette',key,rot)
                check(all(isinstance(v,int) for v in p['shadow_anchor']),'native physical shadow anchor',key,rot)
                if src.combat.owns(key):
                    expected,anchor=src.combat.shadow(key,rot)
                    check(anchor==p['shadow_anchor'] and np.array_equal(np.asarray(mask),np.asarray(expected)),'exact production combat shadow',key,rot)
                elif key in (CASTLE,CLOISTER,CHURCH) and rot==0:
                    q=src.single(key)['shadow'];folder=Path(image_path(p['texture'])).parent
                    expected=Image.open(folder/q['file']).convert('L')
                    check(q['anchor']==p['shadow_anchor'] and np.array_equal(np.asarray(mask),np.asarray(expected)),'exact production facade mask',key)
                elif key in churchyard.KEYS:
                    expected,anchor=churchyard.shadow(key,rot)
                    check(anchor==p["shadow_anchor"] and np.array_equal(np.asarray(mask),np.asarray(expected)),"exact physical churchyard prop projection",key,rot)
                elif work:
                    q=shadows_idx[f'{key}:{rot}'];expected=Image.open(work/'shadows'/q['file']).convert('L')
                    check(q['anchor']==p['shadow_anchor'] and np.array_equal(np.asarray(mask),np.asarray(expected)),'exact source geometry projection',key,rot)
            else:check(key in DRAINAGE,'missing requested physical shadow',key,rot)
    # Every current production map record has an exact corresponding
    # authored pose, including dormant single-view aliases. Ground origin,
    # trim and displayed dimensions match the deployed record exactly.
    for mapname,o,tex,key,rot in src.original_objects:
        check(tex in aliases,'existing production object not identified',mapname,o['id'],tex)
        k,p=aliases[tex];check(k==key,'existing object source key',mapname,o['id'])
        canonical=0 if src.rotations(key)==(0,) else rot
        check(p['rotation']==canonical,'existing object source orientation',tex,canonical,p['rotation'])
        ax,ay=o['at'];x,y,w,h=o['rect']
        check(p['anchor']==o['anchor'] and p['rect']==[x-ax,y-ay,w,h],'deployed object native trim anchored exactly',mapname,o['id'])
        check(p['shadow'],'all existing static map objects have usable solar projections',mapname,o['id'])
    print('Editor runtime inventory:',len(by_key),'assets;',nposes,'true native poses;',direct_count,'directly shared original textures;',atlas_count,'packed native crops;',len(src.original_objects),'deployed object witnesses.')
def main():
    p=argparse.ArgumentParser();p.add_argument('--source-only',action='store_true');p.add_argument('--work',type=Path);cfg=p.parse_args()
    src=EditorSources(cfg.work/'special' if cfg.work else None)
    test_sources(src)
    if not cfg.source_only:validate_runtime(src,cfg.work)
    print(checks,'editor catalogue checks, 0 failures.')
if __name__=='__main__':main()
