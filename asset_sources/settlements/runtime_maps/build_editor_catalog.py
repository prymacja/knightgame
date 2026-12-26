"""Compile the native in-game Town/Village level editor asset catalogue.

All images are original authored directional frames: exact deployed runtime
crops where available, else native atlas crops, never rotated/mirrored bitmap
derivatives. Physical solar masks come from the same existing source mesh
projector/combat-catalogue adapters used by the production settlement builder.
The output is entirely additive under abbey4/art/settlements/editor/.
"""
from pathlib import Path
from functools import lru_cache
import argparse, hashlib, json, math, re, subprocess, sys, tempfile
import numpy as np
from PIL import Image
HERE=Path(__file__).resolve().parent
ROOT=HERE.parent;REPO=ROOT.parents[1];SETTLEMENTS=REPO/'abbey4/art/settlements'
OUT=SETTLEMENTS/'editor'
sys.path.insert(0,str(ROOT/'pixel_town_preview'))
from compose import Atlas, local_footprint
from vermis import style
from combat_scenery import CombatScenery, CATALOG as COMBAT_CATALOG
from village_foliage import CATALOG as FOLIAGE
from drainage import DrainageArt
import churchyard
CASTLE='Castle_North_Facade'
CLOISTER='Cloister_Hospital_Orphanage'
CHURCH='Village_Stone_Parish_Church'
SPECIAL={CASTLE:'castle',CLOISTER:'cloister',CHURCH:'village_church'}
DRAINAGE=('Drain_Gutter_2m','Drain_Stone_Footbridge')
ROTATIONS=tuple(range(0,360,45))
X_PITCH=24;Y_PITCH=12
GATES={'Civic_Town_Gatehouse':1.30,'Stone_Postern_Gate':1.10}

# Short, unambiguous user-facing catalogue labels, preserving source identity
# in the stable key. Category sorting keeps hundreds of poses grouped by asset.
LABELS={
 CASTLE:'Northern castle frontage',CLOISTER:'Cloister',CHURCH:'Village stone church',
 'Cathedral_Gothic':'Gothic cathedral','Civic_Almshouse_and_Infirmary':'Stone infirmary',
 'Civic_Guild_Market_Hall':'Guild market hall','Civic_Open_Front_Smithy':'Open-front smithy',
 'Civic_Parish_Church':'Gothic parish church','Civic_Town_Gatehouse':'Twin-tower town gate',
 'Civic_Wayside_Chapel':'Wayside chapel','Stone_Romanesque_Church':'Romanesque church',
 'Stone_Postern_Gate':'Stone postern gate','Stone_Bell_Tower':'Stone civic bell tower',
 'Stone_Curtain_Corner':'Stone curtain corner','Stone_Curtain_Short':'Short stone curtain',
 'Stone_Curtain_Straight':'Long stone curtain','Stone_Round_Wall_Tower':'Round wall tower',
 'Stone_Square_Watch_Tower':'Square watch tower','Stone_Granary_Storehouse':'Stone granary',
 'Stone_Merchant_House':'Stone merchant house',
 'Garden_Apple_Orchard_Tree':'Orchard apple tree','Garden_Fallow_Furrows':'Fallow furrows',
 'Garden_Grain_Strip':'Grain strip','Garden_Kitchen_Croft':'Kitchen croft',
 'Garden_Wicker_Skep_Apiary':'Wicker skep apiary',
 'Prop_01_MasonryWell_Open':'Open masonry well','Prop_02_MasonryWell_Windlass':'Windlass well',
 'Prop_03_DrawWell_Sweep':'Sweep draw well','Prop_04_HewnStone_Trough':'Stone water trough',
 'Prop_05_OakBucket':'Oak bucket','Prop_06_WaterBarrel':'Open water barrel',
 'Prop_07_ClosedBarrel':'Closed barrel','Prop_08_MarketAwning':'Market stall',
 'Prop_09_MarketProduceTable':'Produce table','Prop_10_CrossroadsSign':'Crossroads sign',
 'Prop_11_WattleFence_2m':'Wattle fence (2 m)','Prop_12_WattleGate':'Wattle gate',
 'Prop_13_StoneBoundary_2m':'Stone boundary (2 m)','Prop_14_StoneBoundary_Corner':'Stone boundary corner',
 'Prop_15_StackedFirewood':'Stacked firewood','Prop_16_HorseHitchRail':'Horse hitching rail',
 'Prop_17_WaysideStoneCross':'Wayside stone cross','Prop_18_PlainOakBench':'Oak bench',
 'Town_Artisan_Workshop':'Artisan workshop','Town_Brick_Merchant':'Brick merchant house',
 'Town_Hall_House':'Town hall house','Town_Jettied_Burgage':'Jettied burgage house',
 'Town_Stone_Storehouse':'Town stone storehouse','Town_Tavern':'Tavern',
 'Town_Weaver_Shop':'Weaver shop',
 'Urban_Drapers_Arcade':'Draper arcade','Urban_Flint_Rubble_House':'Flint rubble house',
 'Urban_Galleried_Inn':'Galleried inn','Urban_London_Close_Studded':'London close-studded house',
 'Urban_London_Corner_Jetty':'London corner jetty','Urban_Paris_Narrow_Shop':'Paris narrow shop',
 'Urban_Paris_Twin_Gables':'Paris twin gables','Urban_Row_Annex':'Terraced annex',
 'Urban_Stone_Underframe':'Stone underframe house',
 'Village_Cot_Daub':'Daub cottage','Village_Hall_Farmhouse':'Hall farmhouse',
 'Village_Log_Cottage':'Log cottage','Village_Raised_Granary':'Raised granary',
 'Village_Sheepcote':'Sheepcote','Village_Stone_Longhouse':'Stone longhouse',
 'Village_Threshing_Barn':'Threshing barn','Drain_Gutter_2m':'Stone gutter (2 m)',
 'Drain_Stone_Footbridge':'Stone footbridge',
 churchyard.FENCE:'Low wicker fence',
 'Town_Grave_Marker_Slab':'Weathered gravestone',
 'Town_Grave_Marker_Cross':'Weathered stone-cross marker',
 'Combat_Wagon':'Wooden wagon','Combat_Wagon_Hay':'Wagon with hay','Combat_Wagon_Grain':'Wagon with grain',
 'Combat_Wagon_Ruined':'Ruined wooden wagon','Combat_Grain_Sacks':'Grain sacks',
 'Combat_Tree_Oak_1':'Oak (1)','Combat_Tree_Oak_2':'Oak (2)',
}
CATEGORIES=('Town buildings','Village buildings','Civic and churches','Fortifications',
            'Market and furniture','Fences and walls','Wells and water','Farm and garden',
            'Wagons and cargo','Trees and vegetation','Rocks and deadwood','Drainage')
def category(key):
    if key==CASTLE or key in GATES or key.startswith(('Stone_Curtain','Stone_Round_Wall','Stone_Square_Watch')):return 'Fortifications'
    if key==churchyard.FENCE:return "Fences and walls"
    if key in churchyard.KEYS and key.startswith("Town_Grave"):return "Civic and churches"
    if key in churchyard.KEYS:return "Market and furniture"
    if key in (CHURCH,CLOISTER) or key.startswith(('Cathedral_','Civic_','Stone_Romanesque','Stone_Bell_')):return 'Civic and churches'
    if key.startswith(('Town_','Urban_','Stone_')):return 'Town buildings'
    if key in FOLIAGE or key.startswith('Combat_Tree') or key=='Garden_Apple_Orchard_Tree':return 'Trees and vegetation'
    if key.startswith('Village_'):return 'Village buildings'
    if key.startswith(('Prop_11','Prop_12','Prop_13','Prop_14')):return 'Fences and walls'
    if key.startswith(('Prop_01','Prop_02','Prop_03','Prop_04','Prop_05','Prop_06')):return 'Wells and water'
    if key.startswith(('Combat_Wagon','Combat_Grain','Combat_Crate','Combat_Barrel')) or key.startswith(('Prop_07','Prop_15','Prop_16')):return 'Wagons and cargo'
    if key.startswith(('Combat_Boulder','Combat_Stump','Combat_Fallen')):return 'Rocks and deadwood'
    if key.startswith('Garden_'):return 'Farm and garden'
    if key.startswith('Drain_'):return 'Drainage'
    return 'Market and furniture'
def label(key):
    if key in LABELS:return LABELS[key]
    if key.startswith('Combat_'):
        name=key.removeprefix('Combat_').replace('Tree_','').replace('Fallen_','Fallen tree ').replace('_',' ')
        if key.startswith(('Combat_Boulder_','Combat_Stump_','Combat_Fallen_')):
            stem,n=name.rsplit(' ',1);return stem+' ('+str(int(n)+1)+')'
        return name.capitalize()
    return key.removeprefix('Village_').replace('_',' ').capitalize()
def world_box(poly):
    xs,ys=zip(*poly);x0,x1=min(xs),max(xs);y0,y1=min(ys),max(ys)
    x=2*round(x0*X_PITCH);y=2*round(-y1*Y_PITCH)
    return [x,y,max(2,2*round(x1*X_PITCH)-x),max(2,2*round(-y0*Y_PITCH)-y)]
def rect_poly(x0,y0,x1,y1):return [[x0,y0],[x1,y0],[x1,y1],[x0,y1]]
def rotated(poly,angle):
    a=math.radians(angle);c,s=math.cos(a),math.sin(a)
    return [[c*x-s*y,s*x+c*y] for x,y in poly]
def convex_strips(poly,step=.5):
    """Same conservative native strip collision as diagonal production homes;
    extend it to gates and walls now that the editor permits their rotations.
    Avoid phantom collision in empty diagonal corners."""
    y0=min(p[1] for p in poly);y1=max(p[1] for p in poly)
    out=[];bottom=y0
    while bottom<y1-1e-8:
        top=min(y1,bottom+step);xs=[]
        for a,b in zip(poly,poly[1:]+poly[:1]):
            if bottom<=a[1]<=top:xs.append(a[0])
            for yy in (bottom,top):
                if min(a[1],b[1])-1e-8<=yy<=max(a[1],b[1])+1e-8 and abs(a[1]-b[1])>1e-8:
                    xs.append(a[0]+(b[0]-a[0])*(yy-a[1])/(b[1]-a[1]))
        if xs:out.append(world_box(rect_poly(min(xs),bottom,max(xs),top)))
        bottom=top
    return out
def architectural_geometry(key,md,rot):
    poly=local_footprint(md,[0.,0.,0.],rot);bounds=world_box(poly);collision=[]
    if key.startswith(('Garden_Grain','Garden_Kitchen','Garden_Fallow','Drain_')):pass
    elif 'Orchard' in key:collision=[world_box(rect_poly(-.28,-.28,.28,.28))]
    elif key in GATES:
        lo,hi=md['metric_bounds'];gap=GATES[key]
        for x0,x1 in ((lo[0],-gap),(gap,hi[0])):
            p=rotated(rect_poly(x0,lo[1],x1,hi[1]),rot)
            collision.extend(convex_strips(p) if rot%90 else [world_box(p)])
    elif rot%90 and category(key) in ('Town buildings','Village buildings','Civic and churches','Fortifications','Fences and walls'):
        collision=convex_strips(poly)
    else:collision=[bounds]
    return bounds,collision,bounds[1]+bounds[3],float(md['metric_bounds'][1][2])>=2.6
def combat_geometry(combat,key,md,rot):
    p=combat.footprint(key,0.,0.,rot);bounds=world_box(p)
    return bounds,[world_box(q) for q in combat.collisions(key,0.,0.,rot)],2*int(md['sort_y_offset_native']),float(md['metric_bounds'][1][2])>=2.6
def res(path):return 'res://'+Path(path).relative_to(REPO/'abbey4').as_posix()
def normalized_object_path(layout,tex):
    if tex.startswith('res://'):return tex
    return res((layout.parent/tex).resolve())
def source_epochs(atlas):
    index=json.loads((ROOT/'bake/packs/index.json').read_text())
    # Construction panels, ground swatches and human scale references are
    # source studies, not actual independently placeable scenery.
    # The discarded earlier ornamental orchard/crop plots and replaced
    # infirmary are still in their original source libraries, but need not
    # inflate the editor/download or revive obsolete placeholders.
    exclude={'Garden_Apple_Orchard_Tree','Garden_Fallow_Furrows','Garden_Grain_Strip',
             'Garden_Kitchen_Croft','Civic_Almshouse_and_Infirmary'}
    return sorted(a['collection'] for a in index['assets'] if not a['collection'].startswith(('Surface_','Reference_')) and a['collection'] not in exclude)
def production_aliases(settlement=SETTLEMENTS):
    result={};objects=[]
    known=set(COMBAT_CATALOG)|set(FOLIAGE)|set(SPECIAL)|set(churchyard.KEYS)
    index=json.loads((ROOT/'bake/packs/index.json').read_text())
    known.update(a['collection'] for a in index['assets'])
    for name in ('town','village'):
        path=settlement/name/'layout.json';data=json.loads(path.read_text())
        for o in data['objects']:
            tex=normalized_object_path(path,o['texture']);stem=Path(tex).stem
            if stem in SPECIAL:key,rot=stem,0
            else:
                key,suffix=stem.rsplit('_',1);rot=int(suffix)%360
                if key not in known:raise ValueError('Unrecognized original object texture '+tex)
            result.setdefault((key,rot),set()).add(tex)
            objects.append((name,o,tex,key,rot))
    # Other valid previously generated standalone runtime images may not be
    # present in the current layouts. Check exact bytes before reuse.
    for path in (settlement/'sprites').glob('*.png'):
        try:key,angle=path.stem.rsplit('_',1);rot=int(angle)%360
        except ValueError:continue
        if key in known and rot in ROTATIONS:result.setdefault((key,rot),set()).add(res(path))
    return result,objects

class EditorSources:
    def __init__(self,special_dir=None):
        self.atlas=Atlas(ROOT/'bake/packs');self.special_dir=special_dir
        self.combat=CombatScenery(REPO);self.drainage=DrainageArt(SETTLEMENTS/'drainage')
        self.original_aliases,self.original_objects=production_aliases()
        self.keys=source_epochs(self.atlas)+sorted(SPECIAL)+list(COMBAT_CATALOG)+list(FOLIAGE)+list(DRAINAGE)+list(churchyard.KEYS)
        if len(set(self.keys))!=len(self.keys):raise ValueError('Duplicate editor asset key')
    @lru_cache(maxsize=256)
    def single(self,key):
        folder=SETTLEMENTS/SPECIAL[key]
        return json.loads((folder/(key+'.json')).read_text())
    def rotations(self,key):
        if key==CASTLE:return (0,)
        if self.combat.owns(key):
            directions=int(self.combat.pose(key,0)[2]['directions'])
            if directions==1:return (0,)
            if directions!=8:raise ValueError('Unexpected production direction count '+key)
        return ROTATIONS
    def pose(self,key,rot):
        """Return exact native pigment, anchor, source metadata, optionally
        an existing full native atlas region to avoid copying at runtime."""
        if self.combat.owns(key):
            im,a,md=self.combat.pose(key,rot)
            source=REPO/md['source']
            direct=(res(source),md['source_rect']) if source.suffix=='.png' else None
            return im,a,md,direct
        if key in churchyard.KEYS:
            im,a,md=churchyard.pose(key,rot);f=next(f for f in md["frames"] if f["rotation_deg"]%360==rot)
            return im,a,md,(res(churchyard.folder(key)/md["pigment"]),f["rect"])
        if key in SPECIAL:
            if rot==0:
                md=self.single(key);folder=SETTLEMENTS/SPECIAL[key]
                return Image.open(folder/md['pigment']).convert('RGBA'),md['frames'][0]['anchor'],md,(res(folder/md['pigment']),None)
            if self.special_dir is None:raise ValueError('Missing actual special directional editor bakes')
            md=json.loads((self.special_dir/(key+'.json')).read_text());frm=next(f for f in md['frames'] if f['rotation_deg']%360==rot)
            x,y,w,h=frm['rect'];im=Image.open(self.special_dir/md['pigment']).convert('RGBA').crop((x,y,x+w,y+h))
            return im,frm['anchor'],md,None
        if key in DRAINAGE:
            folder=SETTLEMENTS/'drainage';md=json.loads((folder/(key+'.json')).read_text());frm=next(f for f in md['frames'] if f['rotation_deg']%360==rot)
            x,y,w,h=frm['rect'];im=Image.open(folder/md['pigment']).convert('RGBA').crop((x,y,x+w,y+h))
            return im,frm['anchor'],md,(res(folder/md['pigment']),frm['rect'])
        im,a=self.atlas.image(key,rot);md=self.atlas.metadata(key)
        return style(im,origin=(-a[0],-a[1])),a,md,None
    def geometry(self,key,md,rot):
        return combat_geometry(self.combat,key,md,rot) if self.combat.owns(key) else architectural_geometry(key,md,rot)
    def aliases(self,key,rot):
        if self.rotations(key)==(0,):
            return sorted({v for r in ROTATIONS for v in self.original_aliases.get((key,r),set())})
        return sorted(self.original_aliases.get((key,rot),set()))
    def shadow_requests(self):
        requests=[]
        for key in self.keys:
            if self.combat.owns(key) or key in DRAINAGE or key in churchyard.KEYS:continue
            for rot in self.rotations(key):
                if key in SPECIAL and rot==0:continue
                # Geometry projector only needs the authored frame's
                # native rectangle/anchor; do not stylize or decode hundreds
                # of pigment crops twice during request preparation.
                md=json.loads((self.special_dir/(key+'.json')).read_text()) if key in SPECIAL else self.atlas.metadata(key)
                f=next(f for f in md['frames'] if f['rotation_deg']%360==rot)
                requests.append({'collection':key,'library':md['source'],'rotation_deg':rot,
                                 'size':list(f['rect'][2:]),'anchor':f['anchor']})
        return requests

def save_exact_atlas(canvas,path):
    # Shared Vermis palette has far fewer than 256 actual visible colors.
    # Palette-indexed PNG is a lossless representation of those same RGBA
    # texels, not a second quantization. It materially reduces repo payload.
    if canvas.mode=='RGBA':
        rgba=np.asarray(canvas,dtype=np.uint8)
        code=rgba.astype(np.uint32)
        key=(code[:,:,0]<<24)|(code[:,:,1]<<16)|(code[:,:,2]<<8)|code[:,:,3]
        colors,indices=np.unique(key,return_inverse=True)
        if len(colors)<=256:
            pal=np.stack(((colors>>24)&255,(colors>>16)&255,(colors>>8)&255),axis=1).astype(np.uint8)
            alpha=(colors&255).astype(np.uint8)
            im=Image.fromarray(indices.reshape(key.shape).astype(np.uint8),'P')
            im.putpalette(pal.ravel().tolist()+[0]*(768-pal.size))
            im.save(path,optimize=True,transparency=alpha.tobytes())
            if not np.array_equal(np.asarray(Image.open(path).convert('RGBA')),rgba):
                raise ValueError('Lossless palette encoding failed: '+str(path))
            return
    canvas.save(path,optimize=True)

class AtlasPages:
    """Deterministic shelf pack, no texture resampling; one transparent- or
    zero-texel guard gutter on every side of each atlas frame. Page dimensions
    are cropped to actual used width/height to bound decompress/upload cost.
    Identical actual source masks/frames may share a crop byte-for-byte."""
    def __init__(self,mode,max_size=1536):
        self.mode=mode;self.max_size=max_size;self.items=[]
    def add(self,key,im,record,path_field,region_field):
        self.items.append((key,im.convert(self.mode),record,path_field,region_field))
    def write(self,out,prefix):
        pages=[];p=self.max_size;P=2;duplicates={}
        # FFD by native height/width, stable key; lower gutters never touch.
        for key,im,row,pf,rf in sorted(self.items,key=lambda x:(-x[1].height,-x[1].width,x[0])):
            w,h=im.size;ww=w+P;hh=h+P
            identity=(w,h,hashlib.sha256(im.tobytes()).digest())
            if identity in duplicates:
                path,region=duplicates[identity];row[pf]=path;row[rf]=region.copy()
                continue
            if ww>p or hh>p:raise ValueError(('Native editor frame exceeds atlas page',key,w,h,p))
            placed=None
            for i,page in enumerate(pages):
                for shelf in page['shelves']:
                    if hh<=shelf['h'] and shelf['x']+ww<=p:
                        placed=(i,page,shelf);break
                if placed:break
                if page['next_y']+hh<=p:
                    shelf={'y':page['next_y'],'h':hh,'x':0};page['shelves'].append(shelf);page['next_y']+=hh
                    placed=(i,page,shelf);break
            if not placed:
                shelf={'y':0,'h':hh,'x':0}
                page={'shelves':[shelf],'next_y':hh,'used_w':0,'items':[]}
                pages.append(page);placed=(len(pages)-1,page,shelf)
            i,page,shelf=placed;x=shelf['x']+1;y=shelf['y']+1
            shelf['x']+=ww;page['used_w']=max(page['used_w'],shelf['x'])
            page['items'].append((x,y,im))
            fn=f'{prefix}_{i:02d}.png'
            row[pf]='res://art/settlements/editor/'+fn;row[rf]=[x,y,w,h]
            duplicates[identity]=(row[pf],row[rf])
        generated=[]
        for i,page in enumerate(pages):
            canvas=Image.new(self.mode,(page['used_w'],page['next_y']))
            for x,y,im in page['items']:canvas.paste(im,(x,y))
            fn=f'{prefix}_{i:02d}.png';save_exact_atlas(canvas,out/fn)
            generated.append(fn)
        return generated

def same_pixels(a,b):
    if a.size!=b.size:return False
    return np.array_equal(np.asarray(a.convert('RGBA')),np.asarray(b.convert('RGBA')))
def image_path(path):
    if path.startswith('res://'):return REPO/'abbey4'/path.removeprefix('res://')
    raise ValueError(path)
def exact_texture(source,key,rot,im,direct):
    aliases=source.aliases(key,rot)
    # A generated standalone crop should never silently substitute altered
    # pixels for the source frame, particularly for deployed layout objects.
    verified=[]
    for path in aliases:
        actual=image_path(path)
        if actual.is_file() and same_pixels(im,Image.open(actual)):verified.append(path)
    required={tex for _,_,tex,k,r in source.original_objects if k==key and r in (ROTATIONS if source.rotations(key)==(0,) else (rot,))}
    if not required<=set(verified):raise ValueError(('Production alias pixels differ',key,rot,sorted(required-set(verified))))
    if verified:
        preferred='res://art/settlements/sprites/'+key+'_'+str(rot)+'.png'
        return (preferred if preferred in verified else verified[0]),None,verified
    if direct:
        path,region=direct
        return path,region,verified
    return None,None,verified

def compile_catalog(source,shadow_dir,out):
    out.mkdir(parents=True,exist_ok=True)
    raw_idx=json.loads((shadow_dir/'shadows.json').read_text())
    pigments=AtlasPages('RGBA');shadows=AtlasPages('L');assets=[]
    for key in source.keys:
        item={'key':key,'label':label(key),'category':category(key),'poses':[]}
        for rot in source.rotations(key):
            im,a,md,direct=source.pose(key,rot);bounds,collision,sort,occlude=source.geometry(key,md,rot)
            tex,region,aliases=exact_texture(source,key,rot,im,direct)
            pose={'rotation':rot,'texture':tex,'anchor':a,'rect':[-2*a[0],-2*a[1],2*im.width,2*im.height],
                  'bounds':bounds,'collision':collision,'sort_offset':sort,'occlude':occlude,
                  'shadow':'','shadow_anchor':[0,0]}
            if region is not None:pose['texture_region']=region
            if aliases:pose['aliases']=aliases
            if tex is None:pigments.add((key,rot),im,pose,'texture','texture_region')
            if key in churchyard.KEYS:
                q=next(f["shadow"] for f in md["frames"] if f["rotation_deg"]%360==rot);pose["shadow"]=res(churchyard.folder(key)/q["file"]);pose["shadow_anchor"]=q["anchor"];pose["shadow_region"]=q["rect"]
            elif source.combat.owns(key):
                mask,anchor=source.combat.shadow(key,rot);pose['shadow_anchor']=anchor
                shadows.add((key,rot),mask,pose,'shadow','shadow_region')
            elif key in SPECIAL and rot==0:
                q=md['shadow'];pose['shadow']=res(SETTLEMENTS/SPECIAL[key]/q['file']);pose['shadow_anchor']=q['anchor']
            elif key not in DRAINAGE:
                q=raw_idx[f'{key}:{rot}'];mask=Image.open(shadow_dir/q['file']).convert('L')
                if q.get('source_sha256')!=md.get('source_sha256'):
                    raise ValueError(('Projected source hash mismatch',key,rot,q.get('source_sha256'),md.get('source_sha256')))
                pose['shadow_anchor']=q['anchor'];shadows.add((key,rot),mask,pose,'shadow','shadow_region')
            item['poses'].append(pose)
        assets.append(item)
    files=pigments.write(out,'pigment')+shadows.write(out,'shadow')
    # Avoid stale page artifacts if a pack was made after models changed.
    for p in [*out.glob('pigment_*.png'),*out.glob('shadow_*.png')]:
        if p.name not in files:p.unlink();p.with_suffix('.png.import').unlink(missing_ok=True)
    assets.sort(key=lambda i:(CATEGORIES.index(i['category']),i['label'].lower(),i['key']))
    data={'schema':1,'assets':assets}
    # Compact records avoid megabytes of indentation from tight diagonal
    # collision strips; keep one logical asset per readable JSON line.
    body=',\n'.join('  '+json.dumps(x,ensure_ascii=False,separators=(',',':')) for x in assets)
    (out/'catalog.json').write_text('{"schema":1,"assets":[\n'+body+'\n]}\n')
    print('Editor catalogue:',len(assets),'assets,',sum(len(a['poses']) for a in assets),'poses,',len(files),'new bounded atlas pages',flush=True)
    return data

def prepare(work,blender):
    special=work/'special';special.mkdir(parents=True,exist_ok=True)
    # Native special views are genuine 3D source rotations; never fabricate
    # a view by flipping a previously rendered flat facade.
    args=[blender,'-b','-t','2','--python-exit-code','1','-P',str(HERE/'bake_editor_special.py'),'--','--out',str(special)]
    subprocess.run(args,check=True)
    source=EditorSources(special)
    requests=work/'requests.json';requests.write_text(json.dumps(source.shadow_requests(),indent=2)+'\n')
    return source,requests
def main():
    p=argparse.ArgumentParser();p.add_argument('--work',type=Path);p.add_argument('--blender',default='blender')
    p.add_argument('--out',type=Path,default=OUT);p.add_argument('--prepare-only',action='store_true')
    p.add_argument('--compile-only',action='store_true',help='Reuse all generated special frames and shadow requests in --work')
    cfg=p.parse_args()
    if (cfg.prepare_only or cfg.compile_only) and not cfg.work:p.error('Staged builds require --work')
    with tempfile.TemporaryDirectory(prefix='settlement-editor-catalog-') as td:
        work=(cfg.work or Path(td)).resolve();work.mkdir(parents=True,exist_ok=True)
        if cfg.compile_only:source=EditorSources(work/'special')
        else:
            source,requests=prepare(work,cfg.blender)
            print('Prepared',len(json.loads(requests.read_text())),'true geometry shadow projections at',requests,flush=True)
            if cfg.prepare_only:return
            args=[cfg.blender,'-b','-t','2','--python-exit-code','1','-P',str(ROOT/'pixel_town_preview/project_shadows.py'),'--','--request',str(requests),'--out',str(work/'shadows'),'--resume']
            subprocess.run(args,check=True)
        compile_catalog(source,work/'shadows',cfg.out)
if __name__=='__main__':main()
