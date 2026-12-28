"""Reauthor only the serpent Fall cells, editable key shapes, and caster tiles.

Blender -b --python asset_sources/snakes/rebake_falls.py -- /tmp/serpent-fall
Basilisk invokes the shared lossless repacker with its own mesh dimensions.
Existing living cells and first 42 caster tiles are reconstructed exactly.
"""
from pathlib import Path
import sys, json, re
import bpy
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent))
import pack_atlases as packing

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
ART=ROOT/'abbey4'/'art'
SUFFIXES=('', '_spec','_palette')

def replace_fall(kind, model, voxel_dir, source_dir, pose_fn=None):
    pose_fn=pose_fn or model.pose
    stem=ART/(kind+'_turn');meta=stem.with_suffix('.tres').read_text()
    boxes=[tuple(map(int,m)) for m in re.findall(r'Rect2i\((\d+), (\d+), (\d+), (\d+)\)',meta)]
    anchors=list(map(int,re.search(r'metadata/anchors = PackedVector2Array\(([^\n]+)\)',meta)[1].split(', ')))
    assert len(boxes)==400
    old=[packing.read_png(Path(str(stem)+s+'.png')) for s in SUFFIXES]
    content=[];pivots=[]
    for i,(x,y,w,h) in enumerate(boxes[:336]):
        content.append(tuple(layer[y:y+h,x:x+w].copy() for layer in old))
        pivots.append(tuple(anchors[2*i:2*i+2]))
    tile_file=voxel_dir/((kind+'_tiles.bin') if kind=='basilisk' else kind+'.bin')
    bound_file=voxel_dir/((kind+'_bounds.json') if kind=='basilisk' else kind+'.json')
    before=tile_file.read_bytes();record=json.loads(bound_file.read_text())
    tiles=[before[:42*48*48*4]];bounds=record['bounds'][:42];raw=[];fall_parts=[]
    for i in range(8):
        p=pose_fn(kind,'Fall',i);fall_parts.append(p);tri,mats=model.triangles(p)
        tile,bound,_,_=model.shadow_tile(tri);tiles.append(tile.tobytes());bounds.append(bound)
        for h in range(8):
            c,m,p,dropped=model.raster(tri,mats,kind,h)
            yy,xx=np.where(c[:,:,3]>0);left,right,top,bottom=int(xx.min()),int(xx.max()+1),int(yy.min()),int(yy.max()+1)
            assert min(left,top)>0 and max(right,bottom)<model.S and len(xx)>20,(kind,i,h)
            assert np.array_equal(c[:,:,3],m[:,:,3]) and np.array_equal(c[:,:,3],p[:,:,3])
            content.append(tuple(np.pad(layer[top:bottom,left:right],((2,2),(2,2),(0,0))) for layer in (c,m,p)))
            pivots.append((model.AX-left+2,model.AY-top+2));raw.append(c)
    width=768;shelves=[];height=0;rects={}
    for i in sorted(range(400),key=lambda j:(-content[j][0].shape[0],-content[j][0].shape[1],j)):
        h,w=content[i][0].shape[:2]
        for shelf in shelves:
            if shelf['used']+w<=width and shelf['h']>=h:break
        else:
            shelf=dict(y=height,h=h,used=0);shelves.append(shelf);height+=h
        rects[i]=(shelf['used'],shelf['y'],w,h);shelf['used']+=w
    pages=[np.zeros((height,width,4),np.uint8) for _ in old]
    for i,(x,y,w,h) in rects.items():
        for page,cell in zip(pages,content[i]):page[y:y+h,x:x+w]=cell
        if i<336:
            ox,oy,ow,oh=boxes[i]
            for page,source in zip(pages,old):
                assert np.array_equal(page[y:y+h,x:x+w],source[oy:oy+oh,ox:ox+ow])
    assert np.array_equal(pages[0][:,:,3],pages[1][:,:,3]) and np.array_equal(pages[0][:,:,3],pages[2][:,:,3])
    for page,suffix in zip(pages,SUFFIXES):packing.png(Path(str(stem)+suffix+'.png'),page)
    meta=re.sub(r'metadata/cells = [^\n]+','metadata/cells = Array[Rect2i](['+', '.join('Rect2i(%d, %d, %d, %d)'%rects[j] for j in range(400))+'])',meta)
    meta=re.sub(r'metadata/anchors = [^\n]+','metadata/anchors = PackedVector2Array('+', '.join(str(v) for pivot in pivots for v in pivot)+')',meta)
    stem.with_suffix('.tres').write_text(meta)
    record['bounds']=bounds;tile_file.write_bytes(b''.join(tiles));bound_file.write_text(json.dumps(record,separators=(',',':'))+'\n')
    # Editable asset timeline: reauthor only the existing Fall shape keys.
    blend=source_dir/(kind+'.blend')
    try:
        bpy.ops.wm.open_mainfile(filepath=str(blend))
    except RuntimeError:
        # Newer Blender compressed source (Basilisk). Rebuild its entire
        # editable timeline from the same analytic mesh, not raster data.
        model.make_blend(kind,[(clip,i,pose_fn(kind,clip,i)) for clip,count in model.CLIPS.items() for i in range(count)])
    else:
        for i,parts in enumerate(fall_parts):
            for name,(verts,_,_) in parts.items():
                obj=bpy.data.objects[name];key=obj.data.shape_keys.key_blocks[f'Fall.{i:02d}']
                assert len(key.data)==len(verts),(kind,name,i,len(key.data),len(verts))
                key.data.foreach_set('co',(verts*.05).flatten())
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(blend),compress=True)
    # Update exact native source contact sheets so offline inspection shows
    # the actual playback rather than the previous living-model rotation.
    for filename,columns in [(kind+'_turnaround.png',8),(kind+'_motion.png',50)]:
        path=source_dir/filename
        if not path.exists():continue
        sheet=packing.read_png(path)
        if filename.endswith('_turnaround.png'):
            sheet[-model.S:]=np.concatenate(raw[-8:],axis=1)
        else:
            for h in range(3):
                for j in range(8):sheet[h*model.S:(h+1)*model.S,(42+j)*model.S:(43+j)*model.S]=raw[j*8+h]
        packing.png(path,sheet)
    ppath=source_dir/(kind+'_packing.json');summary=json.loads(ppath.read_text());summary['after']=[width,height]
    summary['texel_reduction_pct']=round(100*(1-width*height/(summary['before'][0]*summary['before'][1])),2)
    ppath.write_text(json.dumps(summary,indent=2)+'\n')
    # Eight headings, each eight Fall phases; true registered native cells.
    review=np.concatenate([np.concatenate(raw[j*8:j*8+8],axis=1) for j in range(8)],axis=0)
    packing.png(Path('/tmp')/(kind+'_fall_review.png'),review)
    print(kind,'verified 336×3 living cells exact; 64 regenerated and eight physical casters;',width,height,flush=True)

if __name__=='__main__':
    import bake_cobra,bake
    kinds=('giant_snake','two_legged_snake','winged_snake','king_cobra')
    if '--species' in sys.argv:kinds=(sys.argv[sys.argv.index('--species')+1],)
    for kind in kinds:replace_fall(kind,bake,HERE.parent/'enemy_shadows'/'creature_tiles',HERE)
