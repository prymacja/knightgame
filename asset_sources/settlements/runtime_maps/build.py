"""Compile metric settlement plans to native-pitch Godot textures, footprints and landmarks.
Uses original, already baked directional pigments, never scales props or houses.
See README for two-phase projection and build commands.
"""
from pathlib import Path
from functools import lru_cache
import argparse, io, json, math, sys
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
ROOT=Path(__file__).resolve().parents[1]
REPO=ROOT.parents[1]
sys.path.insert(0,str(ROOT/'pixel_town_preview'))
from compose import Atlas, local_footprint, align_mask, draw_texture_period
from paving import paving
from vermis import style
from verge import road_verge
from drainage import DrainageArt
OUT=REPO/'abbey4/art/settlements'
NATIVE_X=24; NATIVE_Y=12; CHUNK=512
CASTLE='Castle_North_Facade'
CLOISTER='Cloister_Hospital_Orphanage'
SINGLE={CASTLE:'castle',CLOISTER:'cloister'}

def rectangle(x0,y0,x1,y1):return [[x0,y0],[x1,y0],[x1,y1],[x0,y1]]
def bounds(p):return min(q[0] for q in p),min(q[1] for q in p),max(q[0] for q in p),max(q[1] for q in p)
def poly(x0,y0,x1,y1,surface):return {'polygon':rectangle(x0,y0,x1,y1),'surface':surface}
def row(name,x,y,r=0,kind='building',id=None):return {'id':id or f'{name}_{x}_{y}','collection':name,'x':x,'y':y,'rotation_deg':r,'kind':kind}
def village():
    # Broad central village green, crofts backing onto the lane, a focal well,
    # a modest chapel on elevated north bank, and working farmyards.
    buildings=[
      row('Village_Hall_Farmhouse',-23,9,id='provisioner'),
      row('Town_Tavern',9,10,id='tavern'),
      row('Village_Cot_Daub',-10,13),row('Village_Log_Cottage',20,11),
      row('Village_Stone_Longhouse',30,10),row('Village_Log_Cottage',-33,11),
      row('Village_Cot_Daub',-24,-10,180),row('Village_Stone_Longhouse',-12,-11,180),
      row('Village_Cot_Daub',1,-13,180),row('Village_Cot_Daub',15,-11,180),
      row('Village_Hall_Farmhouse',31,-13,180),
      row('Civic_Wayside_Chapel',-1,24),
      row('Village_Threshing_Barn',-29,25,90),row('Village_Raised_Granary',-19,25),
      row('Village_Sheepcote',29,25,180),row('Village_Threshing_Barn',29,-25,0),
      row('Village_Raised_Granary',18,-24,315),row('Village_Sheepcote',-28,-25,45),
      row('Village_Stone_Longhouse',-6,29),row('Village_Log_Cottage',12,25,315),
    ]
    p=[]
    def add(name,x,y,r=0,kind='prop'):p.append(row(name,x,y,r,kind))
    for name,x,y,r in [
      ('Prop_03_DrawWell_Sweep',-4,5,0),('Prop_04_HewnStone_Trough',-6.5,5,0),
      ('Prop_18_PlainOakBench',5,5,0),('Prop_16_HorseHitchRail',12.4,5.6,90),
      ('Prop_10_CrossroadsSign',-37.7,-3.5,0),('Prop_17_WaysideStoneCross',-1,19.5,0),
      ('Prop_02_MasonryWell_Windlass',34,-3.8,90),('Prop_04_HewnStone_Trough',34,-5.7,0),
      ('Prop_15_StackedFirewood',-27.4,14.4,0),('Prop_15_StackedFirewood',-22,-7.2,0),
      ('Prop_15_StackedFirewood',19.2,15,0),('Prop_06_WaterBarrel',-19.8,5.1,0),
      ('Prop_07_ClosedBarrel',5.9,6.2,0),('Prop_07_ClosedBarrel',6.9,6.2,0),
      ('Prop_15_StackedFirewood',26.8,-18,0),('Prop_15_StackedFirewood',-31.0,-17.5,0),
      ('Prop_06_WaterBarrel',15.8,-16,0),('Prop_05_OakBucket',-5.8,5.5,0),
    ]:add(name,x,y,r)
    for name,x,y in [
      ('Garden_Kitchen_Croft',-10,20),('Garden_Kitchen_Croft',21,19),('Garden_Kitchen_Croft',-12,-20),
      ('Garden_Kitchen_Croft',-2,-22),('Garden_Kitchen_Croft',8,-21),('Garden_Kitchen_Croft',-34,-9),
      ('Garden_Wicker_Skep_Apiary',15,30),('Garden_Apple_Orchard_Tree',-4,34),('Garden_Apple_Orchard_Tree',3,34),
      ('Garden_Apple_Orchard_Tree',10,34),('Garden_Apple_Orchard_Tree',17,34),('Garden_Apple_Orchard_Tree',-17,-31),
      ('Garden_Apple_Orchard_Tree',3,-31),('Garden_Apple_Orchard_Tree',-39,19),('Garden_Apple_Orchard_Tree',39,16),
      ('Garden_Apple_Orchard_Tree',-40,-19),('Garden_Apple_Orchard_Tree',39,-21)
    ]:add(name,x,y,0,'garden')
    # Separate long crop strips behind the south-facing farm properties; their
    # authored four-metre geometry remains walkable farmland, not solid walls.
    for y in [-31,-35]:
        for x in [9,13,17,21,25,29,33,37]:add('Garden_Grain_Strip' if x<25 else 'Garden_Fallow_Furrows',x,y,0,'garden')
    for x in [-35,-33,-31,-29,-27,-25,-23,-21,-19,-17]:add('Prop_11_WattleFence_2m',x,18,0)
    for x in [-35,-33,-31,-29,-27,-25,-23,-21,-19,-17]:add('Prop_11_WattleFence_2m',x,-17.5,0)
    for y in [22,24,26,28,30,32]:add('Prop_13_StoneBoundary_2m',34.8,y,90)
    for y in [-25,-27,-29,-31,-33,-35]:add('Prop_11_WattleFence_2m',38.9,y,90)
    # Worn lane narrows at its ends, widens into a green meeting space and
    # bends around the common well. Polygon transitions avoid grid-shaped road tiles.
    lane=[[-42,-2.5],[-31,-2.2],[-24,-1.7],[-13,-2.5],[-6,-3.4],[4,-3.8],[13,-1.8],[26,-2.2],[42,-2.8],[42,1.8],[27,2.1],[12,2.8],[4,2.1],[-5,1.7],[-14,2.6],[-25,3],[-32,2.5],[-42,2]]
    roads=[{'surface':'earth','polygon':lane},poly(-24,2.3,-22,5.9,'earth'),poly(7.7,1.7,10.3,5.2,'earth'),poly(-11.4,2.4,-8.6,11,'earth'),poly(18.9,1.8,21.1,9,'earth'),poly(28.8,2,31.2,7,'earth'),poly(-34,2,-32,8.5,'earth'),poly(-25.5,-8,-22.5,-2,'earth'),poly(-13.5,-7.5,-10.5,-2,'earth'),poly(-.4,-11,2.4,-3,'earth'),poly(13.5,-8.7,16.5,-2,'earth'),poly(29.6,-9.6,32.4,-2,'earth'),poly(-1.9,3,-.05,21,'earth'),poly(-1.9,5,6.1,6.5,'earth'),poly(-17,-18.5,-14,-8,'earth')]
    return {'instances':buildings+p,'extent_m':[-44,-38,44,55],'walk_m':[-42,-37,42,38],'ground':{'default':'grass','polygons':[]},'road_polygons':roads,'entry_m':[-36,0],'test_entry_m':[0,-.8],'test_area_m':[-15,-6,16,5.5], 'services':{'supplies':'provisioner','tavern':'tavern'},'gate_m':[-38,0]}

def town(castle=True,layout=ROOT/'town_layout/Town Layout.json'):
    j=json.loads(layout.read_text())
    # The castle centered on the historical north approach replaces the north
    # postern and overlapping wall lengths. Keep the unaltered east and west
    # curtain returns, including one overlapping connector by its east tower.
    already_has_castle=any(r['collection']==CASTLE for r in j['instances'])
    kept=[]
    for r in j['instances']:
        if r['kind']=='human':continue
        if castle and not already_has_castle and r['collection']!=CASTLE and r['kind']=='fortification' and r['y']==52 and -49<=r['x']<-7:continue
        if castle and not already_has_castle and r['collection']!=CASTLE and r['kind'] not in ('fortification',) and -49<r['x']<-7 and r['y']>48.5:continue
        kept.append(r)
    if castle and not any(r['collection']==CASTLE for r in kept):
        kept.append(dict(row(CASTLE,-28,53.55,0,'fortification','castle_north'),footprint_m=rectangle(-49.077358,49.076475,-6.922642,58.023525)))
    if castle and not any(abs(r['x']+50.2)<.01 and r['y']==52 and r['collection']=='Stone_Curtain_Short' for r in kept):
        kept.append(dict(row('Stone_Curtain_Short',-50.2,52,0,'fortification','castle_west_curtain'),footprint_m=rectangle(-52.2,51.3,-48.2,52.7)))
    j['instances']=kept
    j['extent_m']=[-56,-56,56,100]
    j['walk_m']=[-54,-54,54,51]
    j['entry_m']=[0,-45.5]
    j['gate_m']=[0,-47.6]
    j['gate_object']='Civic_Town_Gatehouse_052'
    j['services']={'shop':'Civic_Open_Front_Smithy_008','supplies':'Stone_Granary_Storehouse_009','tavern':'Town_Tavern_006','weaponsmith':'Town_Artisan_Workshop_026','tailor':'Urban_Drapers_Arcade_011','saddler':'Urban_London_Close_Studded_014','jeweler':'Urban_Paris_Narrow_Shop_034','apothecary':'Town_Brick_Merchant_019','chandler':'Urban_Paris_Twin_Gables_012','general_goods':'Urban_London_Corner_Jetty_013','cathedral':'Cathedral_Gothic_001','hospital':CLOISTER+'_001'}
    return j

LABELS={'shop':'Armorer','supplies':'Provisioner','tavern':'Tavern','world':'Town gate','weaponsmith':'Weaponsmith','tailor':'Tailor','saddler':'Saddler','jeweler':'Jeweler','apothecary':'Apothecary','chandler':'Chandler','general_goods':'General Goods','cathedral':'Cathedral','hospital':'Cloister'}
ORDER=['shop','supplies','tavern','world','weaponsmith','tailor','saddler','jeweler','apothecary','chandler','general_goods','cathedral','hospital']
class Builder:
    def __init__(self,castle_dir,cloister_dir,drainage_dir):
        self.atlas=Atlas(ROOT/'bake/packs');self.castle_dir=castle_dir;self.cloister_dir=cloister_dir;self.drainage_art=DrainageArt(drainage_dir)
    def single_path(self,key):return self.castle_dir if key==CASTLE else self.cloister_dir
    @lru_cache(maxsize=256)
    def pose(self,key,rot):
        if key in SINGLE:
            path=self.single_path(key)
            if not path:return None
            md=json.loads((path/(key+'.json')).read_text())
            img=Image.open(path/(key+'.png')).convert('RGBA')
            # Accept explicit single-view metadata or a canonical frame.
            if 'frames' in md:f=md['frames'][0];a=f['anchor']
            else:a=md['anchor']
            return img,a,md
        img,anchor=self.atlas.image(key,rot);return style(img,origin=(-anchor[0],-anchor[1])),anchor,self.atlas.metadata(key)
    def footprint(self,r):
        if 'footprint_m' in r:return r['footprint_m']
        rot=r.get('rotation_deg',0)
        return local_footprint(self.atlas.metadata(r['collection']),[r['x'],r['y'],0],rot)
    def collisions(self,r):
        name=r['collection']; p=bounds(self.footprint(r));x0,y0,x1,y1=p
        if name.startswith(('Garden_Grain','Garden_Kitchen','Garden_Fallow')) or r['kind']=='drainage':return []
        # Only newly rotated buildings use row-wise conservative convex
        # footprint strips. Empty diagonal corners remain genuinely walkable.
        if r['kind']=='building' and int(r['rotation_deg'])%90==45:
            polygon=self.footprint(r);rows=[];step=.5;bottom=y0
            while bottom<y1-1e-6:
                top=min(y1,bottom+step);xs=[]
                for a,b in zip(polygon,polygon[1:]+polygon[:1]):
                    if bottom<=a[1]<=top:xs.append(a[0])
                    for yy in (bottom,top):
                        if min(a[1],b[1])-1e-8<=yy<=max(a[1],b[1])+1e-8 and abs(a[1]-b[1])>1e-8:
                            t=(yy-a[1])/(b[1]-a[1]);xs.append(a[0]+t*(b[0]-a[0]))
                if xs:rows.append(rectangle(min(xs),bottom,max(xs),top))
                bottom=top
            return rows
        if 'Orchard' in name:
            x,y=r['x'],r['y'];return [rectangle(x-.28,y-.28,x+.28,y+.28)]
        # True through-opening dimensions from the source mesh. Preserve a
        # continuous walkable central interval even though its roof is opaque.
        if name=='Civic_Town_Gatehouse':
            return [rectangle(x0,y0,-1.3+r['x'],y1),rectangle(1.3+r['x'],y0,x1,y1)]
        if name=='Stone_Postern_Gate':
            if int(r['rotation_deg'])%180:
                return [rectangle(x0,y0,x1,r['y']-1.10),rectangle(x0,r['y']+1.10,x1,y1)]
            return [rectangle(x0,y0,r['x']-1.10,y1),rectangle(r['x']+1.10,y0,x1,y1)]
        return [rectangle(*p)]
    def plan(self,j):
        x0,y0,x1,y1=j['extent_m']; origin=(-round(x0*NATIVE_X),round(y1*NATIVE_Y));size=(round((x1-x0)*NATIVE_X),round((y1-y0)*NATIVE_Y))
        def point(p):return [round(float(p[0])*NATIVE_X)+origin[0],round(-float(p[1])*NATIVE_Y)+origin[1]]
        def world(p):return [n*2 for n in point(p)]
        def world_box(p):
            x0,y0,x1,y1=bounds(p);x,y=world([x0,y1]);x2,y2=world([x1,y0]);return [x,y,max(2,x2-x),max(2,y2-y)]
        return origin,size,point,world,world_box
    def requests(self,plans):
        seen={}
        for j in plans.values():
            for r in j['instances']:
                if r['kind']=='drainage':continue
                key=r['collection'];rot=int(r['rotation_deg'])%360
                p=self.pose(key,rot)
                if p is None or key in SINGLE:continue
                img,anchor,md=p
                lib=md.get('source') or 'castle/Castle North Facade.blend'
                seen[(key,rot)]={'collection':key,'library':lib,'rotation_deg':rot,'size':list(img.size),'anchor':anchor}
        return list(seen.values())
    def build(self,name,j,shadow_path=None,metadata_only=False,preview=None):
        folder=OUT/name;folder.mkdir(parents=True,exist_ok=True);sprites=OUT/'sprites';sprites.mkdir(exist_ok=True)
        origin,size,point,world,world_box=self.plan(j)
        make_ground=not metadata_only
        if make_ground:
            grass=draw_texture_period('village_grass',6.,origin,size);earth=draw_texture_period('packed_earth',6.,origin,size)
            ground=grass if j['ground'].get('default')=='grass' or name=='town' else earth
            def paint(polys,img):
                nonlocal ground
                if not polys:return
                mask=Image.new('L',size);draw=ImageDraw.Draw(mask)
                for r in polys:draw.polygon([point(p) for p in r['polygon']],fill=255)
                # Tattered 1px contour at grass/earth edges: soft transition
                # locally only; roads remain sharply legible, with no round patches.
                if name=='village':
                    # A shallow irregular eroded edge, never a repeated radial stamp.
                    soft=np.asarray(mask.filter(ImageFilter.GaussianBlur(2.2)),dtype=np.float32)
                    yy,xx=np.ogrid[:size[1],:size[0]]
                    edge_noise=20*np.sin(xx*.17+yy*.31)+14*np.cos(xx*.73-yy*.47)+10*np.sin(xx*.43-yy*.13)
                    mix=np.clip((soft-55+edge_noise)/150,0,1)*255
                    mask=Image.fromarray(mix.astype(np.uint8),'L')
                ground=Image.composite(img,ground,mask)
            if name=='town':paint([{'polygon':rectangle(-54.5,-54.5,54.5,54.5)}],earth)
            paint([r for r in j['ground'].get('polygons',[]) if r.get('surface')=='grass'],grass)
            roads=j['road_polygons']
            paint([r for r in roads if r.get('surface')=='earth'],earth)
            if name=='town':
                def stone_mask(kinds):
                    mask=Image.new('L',size);draw=ImageDraw.Draw(mask)
                    for r in roads:
                        if r.get('surface') in kinds:draw.polygon([point(p) for p in r['polygon']],fill=255)
                    return mask
                protected=Image.new('L',size);pd=ImageDraw.Draw(protected)
                for a in j.get('frontage_aprons',[]):pd.polygon([point(p) for p in a['protected_polygon']],fill=255)
                ground=road_verge(ground,grass,origin,stone_mask(('cobbles',)),stone_mask(('market','setts')),protected=protected)
            else:
                if any(r.get('surface')=='cobbles' for r in roads):paint([r for r in roads if r.get('surface')=='cobbles'],paving('cobbles',origin,size))
                if any(r.get('surface') in ('market','setts') for r in roads):paint([r for r in roads if r.get('surface') in ('market','setts')],paving('setts',origin,size))
        shadow=Image.new('L',size) if make_ground else None
        sidx=json.loads((shadow_path/'shadows.json').read_text()) if shadow_path else {}
        obj=[];lookup={};proof=[]
        for r in j['instances']:
            if r['kind']=='drainage':continue
            key=r['collection'];rot=int(r['rotation_deg'])%360; pose=self.pose(key,rot)
            if pose is None:continue
            img,a,md=pose;px=point([r['x'],r['y']]);at=[n*2 for n in px]
            # Castle art lives with its own single-angle source; avoid duplication.
            if key in SINGLE:tex='../'+SINGLE[key]+'/'+key+'.png'
            else:
                fn=f'{key}_{rot}.png';tex='../sprites/'+fn
                path=sprites/fn
                if not path.exists() or not np.array_equal(np.asarray(Image.open(path)),np.asarray(img)):img.save(path,optimize=True)
            p=self.footprint(r);bb=world_box(p);c=[world_box(p) for p in self.collisions(r)]
            height=md.get('metric_bounds',[[0,0,0],[0,0,10]])[1][2]
            o={'id':r['id'],'texture':tex,'at':at,'anchor':a,'rect':[at[0]-2*a[0],at[1]-2*a[1],img.width*2,img.height*2],'bounds':bb,'collision':c,'sort_y':bb[1]+bb[3],'occlude':height>=2.6}
            obj.append(o);lookup[r['id']]=(r,o)
            proof.append((o['sort_y'],img,(px[0]-a[0],px[1]-a[1])))
            if shadow is not None and key in SINGLE:
                q=md['shadow'];mask=Image.open(self.single_path(key)/q['file']).convert('L');ax,ay=q['anchor'];align_mask(shadow,mask,(px[0]-ax,px[1]-ay))
            elif shadow is not None and f'{key}:{rot}' in sidx:
                q=sidx[f'{key}:{rot}'];mask=Image.open(shadow_path/q['file']).convert('L');ax,ay=q['anchor'];align_mask(shadow,mask,(px[0]-ax,px[1]-ay))
            elif shadow is not None:raise ValueError('Missing actual projected shadow for '+key+' '+str(rot))
        flows=[]
        if make_ground:
            ground=style(ground,origin=(-origin[0],-origin[1]),ground=True)
            if name=='town':
                ground,patches=self.drainage_art.compose(ground,j,point)
                flows=self.drainage_art.save_flow(patches,shadow,ground,folder)
                for stale in folder.glob('drain_flow_*.png'):
                    if stale.name not in {f['file'] for f in flows}:
                        stale.unlink();stale.with_suffix('.png.import').unlink(missing_ok=True)
            sr=np.array(shadow,dtype=np.float32)/255;rgb=np.array(ground,dtype=np.float32);rgb*=1-.29*sr[:,:,None];ground=Image.fromarray(np.round(rgb).astype(np.uint8),'RGB')
        tiles=[]
        for y in range(0,size[1],CHUNK):
            for x in range(0,size[0],CHUNK):
                w,h=min(CHUNK,size[0]-x),min(CHUNK,size[1]-y);fn=f'ground_{x//CHUNK}_{y//CHUNK}.png';tiles.append({'file':fn,'rect':[x*2,y*2,w*2,h*2]})
                if make_ground:ground.crop((x,y,x+w,y+h)).save(folder/fn,optimize=True)
        collision=[b for o in obj for b in o['collision']]
        def valid(pt,r=20):return all(not (x-r<pt[0]<x+w+r and y-r<pt[1]<y+h+r) for x,y,w,h in collision)
        landmarks=[]
        def approach(r):
            if 'frontage_m' in r:f=r['frontage_m']
            else:
                lo,hi=self.atlas.metadata(r['collection'])['metric_bounds'];ang=math.radians(r['rotation_deg']);f=[r['x']-math.sin(ang)*lo[1],r['y']+math.cos(ang)*lo[1]]
            ang=math.radians(r['rotation_deg']);direction=[math.sin(ang),-math.cos(ang)];lateral=[math.cos(ang),math.sin(ang)]
            for d in [1.65,2,2.5,3,3.8,4.5]:
                for shift in [0,.5,-.5,1,-1,1.5,-1.5,2,-2]:
                    p=[f[0]+d*direction[0]+shift*lateral[0],f[1]+d*direction[1]+shift*lateral[1]];w=world(p)
                    if valid(w,32):return w
            raise ValueError('No free service approach: '+r['id'])
        order=ORDER if name=='town' else ['supplies','world','tavern']
        for d in order:
            if d=='world':
                l={'destination':'world','label':'Town gate' if name=='town' else 'Village path','position':world(j['gate_m'])};
                if j.get('gate_object'):l['object_id']=j['gate_object']
            else:
                r,o=lookup[j['services'][d]];l={'destination':d,'label':LABELS[d],'position':approach(r),'object_id':r['id']}
            assert valid(l['position']),l
            landmarks.append(l)
        data={'schema':1,'extent':[n*2 for n in size],'walk_bounds':world_box(rectangle(*j['walk_m'])),'entry':world(j['entry_m']),'ground_tiles':tiles,'objects':obj,'landmarks':landmarks}
        assert valid(data['entry']),data['entry']
        if name=='town':
            data['drain_flow']=flows if make_ground else (json.loads((folder/'layout.json').read_text()).get('drain_flow',[]) if (folder/'layout.json').exists() else [])
            data['drainage_paths']=[{'id':p['id'],'a':world(p['a']),'b':world(p['b']),'bridges':[world(x) for x in p['bridges']]} for p in j.get('drainage_paths',[])]
        if name=='village':data['test_entry']=world(j['test_entry_m']);data['test_area']=world_box(rectangle(*j['test_area_m']));assert valid(data['test_entry'])
        data['resident_spawns']=resident_spawns(data,j,world)
        (folder/'layout.json').write_text(json.dumps(data,indent=2)+'\n')
        if make_ground and preview:
            composed=ground.convert('RGBA');
            for _,im,p in sorted(proof,key=lambda i:i[0]):composed.alpha_composite(im,p)
            preview.mkdir(parents=True,exist_ok=True);composed.save(preview/(name+'.png'))
            for l in landmarks:
                x,y=[n//2 for n in l['position']];crop=composed.crop((x-320,y-180,x+320,y+180));crop.resize((1280,720),Image.Resampling.NEAREST).save(preview/(name+'_'+l['destination']+'.png'))
            if name=='town' and self.castle_dir:
                x,y=point([-28,48.5]);crop=composed.crop((x-320,y-180,x+320,y+180));crop.resize((1280,720),Image.Resampling.NEAREST).save(preview/'town_castle_gate.png')
        print(name,len(obj),'objects',len(collision),'collision rectangles',len(tiles),'ground tiles',len(landmarks),'landmarks',flush=True)
        return data

def resident_spawns(data,source,world):
    """Reachable street cells, from the exact entry + footprint rectangles.
    Population still chooses a randomized spread; only unreachable backyards
    are excluded. Use a much finer external diagnostic for route validation.
    """
    from scipy.ndimage import binary_propagation
    step=12;size=(data['extent'][0]//step+1,data['extent'][1]//step+1)
    free=Image.new('1',size);draw=ImageDraw.Draw(free)
    x,y,w,h=data['walk_bounds'];draw.rectangle((math.ceil((x+15)/step),math.ceil((y+15)/step),int((x+w-15)/step),int((y+h-15)/step)),fill=1)
    for o in data['objects']:
        for x,y,w,h in o['collision']:
            draw.rectangle((math.floor((x-15)/step),math.floor((y-15)/step),math.ceil((x+w+15)/step),math.ceil((y+h+15)/step)),fill=0)
    clear=np.array(free,dtype=bool);seed=np.zeros_like(clear);x,y=[round(n/step) for n in data['entry']];seed[y,x]=1
    reach=binary_propagation(seed,mask=clear)
    mask=Image.new('1',size);md=ImageDraw.Draw(mask)
    for r in source['road_polygons']:
        md.polygon([tuple(round(n/step) for n in world(p)) for p in r['polygon']],fill=1)
    # 4m frontage density, weathered street and plazas. Prefer accessible road
    # but include reachable village green samples too.
    good=reach & np.array(mask,dtype=bool)
    if source.get('test_area_m'):
        mx0,my0,mx1,my1=source['test_area_m'];x0,y0=world((mx0,my1));x1,y1=world((mx1,my0));green=(slice(y0//step,y1//step+1),slice(x0//step,x1//step+1));good[green]|=reach[green]
    result=[[x*step,y*step] for y in range(0,size[1],5) for x in range(0,size[0],5) if good[y,x]]
    assert len(result)>60,('not enough reachable street spawns',len(result))
    return result

def main():
    ap=argparse.ArgumentParser();ap.add_argument('--town-layout',type=Path,default=ROOT/'town_layout/Town Layout.json');ap.add_argument('--castle-dir',type=Path,default=OUT/'castle');ap.add_argument('--cloister-dir',type=Path,default=OUT/'cloister');ap.add_argument('--drainage-dir',type=Path,default=OUT/'drainage');ap.add_argument('--map',choices=['town','village','both'],default='both');ap.add_argument('--omit-castle',action='store_true');ap.add_argument('--requests',type=Path);ap.add_argument('--shadow-dir',type=Path);ap.add_argument('--metadata-only',action='store_true');ap.add_argument('--preview-dir',type=Path);a=ap.parse_args()
    b=Builder(None if a.omit_castle else a.castle_dir,a.cloister_dir,a.drainage_dir);plans={'town':town(not a.omit_castle,a.town_layout),'village':village()}
    if a.requests:a.requests.write_text(json.dumps(b.requests(plans),indent=2)+'\n');print('Wrote',len(b.requests(plans)),'shadow requests');return
    if not a.metadata_only and not a.shadow_dir:ap.error('--shadow-dir required for production ground shadows')
    data=[b.build(name,j,a.shadow_dir,a.metadata_only,a.preview_dir) for name,j in plans.items() if a.map in ('both',name)]
    if a.map!='both':
        other='village' if a.map=='town' else 'town';data.append(json.loads((OUT/other/'layout.json').read_text()))
    used={Path(o['texture']).name for d in data for o in d['objects'] if o['texture'].startswith('../sprites/')}
    for p in (OUT/'sprites').glob('*.png'):
        if p.name not in used:
            p.unlink()
            p.with_suffix('.png.import').unlink(missing_ok=True)
if __name__=='__main__':main()
