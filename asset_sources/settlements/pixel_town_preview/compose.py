"""Diagnostic native sprite composition of the separate metric town model.
No runtime integration or edits to saves/lighting. Uses only final baked sprites,
existing game's Wardrobe at native pitch, and original settlement texture maps.

The ground projection matches bake.py exactly: x = 24*x_m, y = -12*y_m
at 30 degree orthographic elevation; no object is rescaled. The town layout
plan provides world coordinates, surface polygons, and physical footprints.
"""
import argparse,json,math,random,zipfile,io
from pathlib import Path
from functools import lru_cache
import numpy as np
from PIL import Image,ImageDraw,ImageFilter,ImageChops
from paving import paving

ROOT=Path(__file__).resolve().parents[1]
SCALE=24
Y_SCALE=12
SINE=.5
COSINE=math.sqrt(.75)
BAYER=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]],dtype=np.float32)/16-.5
HEADINGS=['E','SE','S','SW','W','NW','N','NE']
ROTATIONS=[90,45,0,-45,-90,-135,-180,-225]

class Atlas:
    def __init__(self,path):
        self.path=path
        self.zips=[]
        self.entries={}
        for p in path.glob('*.zip'):
            z=zipfile.ZipFile(p);self.zips.append(z)
            for k in z.namelist():
                self.entries[Path(k).name]=(z,k)
    def read(self,name):
        if (p:=self.path/name).is_file():return p.read_bytes()
        z,key=self.entries[name]
        return z.read(key)
    @lru_cache(maxsize=256)
    def metadata(self,key):return json.loads(self.read(key+'.json'))
    @lru_cache(maxsize=96)
    def image(self,key,rot):
        meta=self.metadata(key)
        if meta['px_per_m']!=24 or meta['elevation_deg']!=30:raise ValueError(f'Native scale changed for {key}')
        frame=next(f for f in meta['frames'] if int(f['rotation_deg'])%360==rot%360)
        x,y,w,h=frame['rect']
        atlas=Image.open(io.BytesIO(self.read(key+'.png'))).convert('RGBA')
        im=atlas.crop((x,y,x+w,y+h))
        return im,frame['anchor']

def instance_key(row):
    # The canonical layout uses these keys; permit the earlier assembly
    # diagnostic keys too (explicitly reject missing collection/position).
    name=row.get('collection',row.get('asset'))
    pos=row.get('translation',row.get('position',row.get('location')))
    if pos is None and 'x' in row: pos=[row['x'],row['y'],row.get('z',0)]
    rot=row.get('rotation_deg',row.get('heading_deg',row.get('heading',0)))
    if isinstance(rot, str):
        rot=ROTATIONS[HEADINGS.index(rot.upper())]
    if name is None or pos is None:raise ValueError(row)
    if abs(rot/45-round(rot/45))>1e-5 and not name.startswith('Reference_'):
        raise ValueError(f'{name} has unsupported rotation {rot}')
    return name,list(pos)+([0] if len(pos)==2 else []),int(round(rot/45))*45%360

def polygon(row):
    if isinstance(row,list):return row
    if isinstance(row,dict):
        for key in ('polygon','points','footprint','vertices','outline'):
            if key in row:return row[key]
    raise ValueError(row)

def local_footprint(meta,pos,rot):
    low,high=meta['metric_bounds'];ang=math.radians(rot);c,s=math.cos(ang),math.sin(ang)
    return [[pos[0]+c*x-s*y,pos[1]+s*x+c*y] for x,y in [(low[0],low[1]),(high[0],low[1]),(high[0],high[1]),(low[0],high[1])]]

def align_mask(canvas,img,at):
    # Max-union of projected ground shadows: overlaps never stack darker.
    # Crop at the canvas edge without shifting the registered anchor.
    x,y=map(int,at);x0,y0=max(0,x),max(0,y);x1,y1=min(canvas.width,x+img.width),min(canvas.height,y+img.height)
    if x0>=x1 or y0>=y1:return
    overlap=canvas.crop((x0,y0,x1,y1))
    canvas.paste(ImageChops.lighter(overlap,img.crop((x0-x,y0-y,x1-x,y1-y))),(x0,y0))

def draw_texture_period(name,world_size_m,origin,size):
    source=ROOT/'surfaces'/'textures'
    tile_wh=(round(SCALE*world_size_m),round(Y_SCALE*world_size_m))
    im=Image.open(source/(name+'_color.png')).convert('RGB').resize(tile_wh,Image.Resampling.BOX)
    ht=Image.open(source/(name+'_height.png')).convert('L').resize(tile_wh,Image.Resampling.BOX)
    arr=np.array(im,dtype=np.float32)
    # Restrained actual height map slope, no crisp black outline. The sunlight
    # comes from upper left in world coordinates, same as the object bake.
    h=np.array(ht,np.float32)/255
    dx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*.5
    dy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*.5
    l=np.clip(1+.36*dx+.42*dy,.85,1.15)
    arr*=l[:,:,None]

    W,H=size
    X=(np.arange(W)-origin[0])%tile_wh[0]
    Y=(np.arange(H)-origin[1])%tile_wh[1]
    # Dirt and grass have no discrete mortar edges; blend two offset
    # copies using broad coherent noise. Stone relief is never mirrored
    # or mixed across joints: its grid receives a mild continuous warp.
    xx=(np.arange(W)-origin[0])[None,:]
    yy=(np.arange(H)-origin[1])[:,None]
    if name in ('packed_earth','village_grass'):
        result=arr[Y[:,None],X[None,:]]
        other=arr[((Y+tile_wh[1]//3)%tile_wh[1])[:,None],((X+tile_wh[0]//3)%tile_wh[0])[None,:]]
        mix=(.5+.35*np.sin(xx*.012+np.cos(yy*.014)*2.1)*np.cos(yy*.017-xx*.005))[:,:,None]
        result=result*(1-mix)+other*mix
    else:
        result=arr[Y[:,None],X[None,:]]
    # Very gentle deterministic broad weathering to break identical tile
    # repetitions without mirroring relief or disrupting the road edge.
    xx=(np.arange(W)-origin[0])[None,:]
    yy=(np.arange(H)-origin[1])[:,None]
    var=(.035*np.sin(xx*.017+yy*.023)+.026*np.cos(xx*.043-yy*.011)+.022*np.sin(xx*.031+yy*.059))
    result*=1+var[:,:,None]
    jitter=BAYER[(np.arange(H)[:,None]-origin[1])%4,(np.arange(W)[None,:]-origin[0])%4]
    result=np.clip(np.floor(result/6+.5+jitter[:,:,None]*.6)*6,0,255).astype(np.uint8)
    return Image.fromarray(result,'RGB')

def choose_pose(row,atlas):
    name,pos,rot=instance_key(row)
    im,anchor=atlas.image(name,rot)
    footprint=row.get('footprint_m',row.get('footprint',row.get('footprint_polygon')))
    if footprint is None:footprint=local_footprint(atlas.metadata(name),pos,rot)
    if isinstance(footprint,dict):footprint=polygon(footprint)
    # Ground footprint far-to-near order. For rectangular buildings, use
    # foremost contact rather than a notional center/texture bottom; this
    # fallback is not the exact per-pixel geometry pass below.
    order=min(float(p[1]) for p in footprint)
    return name,pos,rot,im,anchor,order,footprint

def read_layout(args):
    layout=json.loads(args.layout.read_text())
    instances=layout.get('instances',layout.get('placements'))
    if instances is None:raise ValueError('Layout has no instances')
    return layout,instances

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--layout',required=True,type=Path)
    parser.add_argument('--sprites',required=True,type=Path)
    parser.add_argument('--actors',type=Path)
    parser.add_argument('--shadows',type=Path)
    parser.add_argument('--shadow-request',type=Path)
    parser.add_argument('--request-only',action='store_true',help='Write shadow request JSON then exit without composing')
    parser.add_argument('--crop',nargs=4,type=float,metavar=('X0','Y0','X1','Y1'))
    parser.add_argument('--out',required=True,type=Path)
    parser.add_argument('--viewport',action='append',nargs=3,metavar=('NAME','X','Y'),default=[],help='Save a 640x360-native screen crop for a ground-centred camera and its exact nearest-2x companion')
    args=parser.parse_args()
    layout,instances=read_layout(args)
    atlas=Atlas(args.sprites)
    name_instances=[(r,*instance_key(r)) for r in instances]
    # Surface models are represented by their world-anchored pigment tiles in
    # this proof. The actual eight poses still remain in the sprite pack.
    def is_geometry(name):return not (name.startswith('Surface_') or name.startswith('Reference_'))
    items=[]
    for row,name,pos,rot in name_instances:
        if is_geometry(name):items.append(choose_pose(row,atlas))
    if args.shadow_request:
        records={}
        for _,name,_,rot in name_instances:
            if is_geometry(name):
                library=atlas.metadata(name)['source']
                im,anchor=atlas.image(name,rot)
                records[(name,rot)]={'collection':name,'library':library,'rotation_deg':rot,'size':list(im.size),'anchor':anchor}
        args.shadow_request.write_text(json.dumps(list(records.values()),indent=2))
        if args.request_only:
            print(f'Wrote {len(records)} unique source frame requests')
            return
    elif args.request_only:raise ValueError('--request-only requires --shadow-request')
    if args.crop:x0,y0,x1,y1=args.crop
    else:
        bounds=[p for item in items for p in item[-1]]
        x0=min(p[0] for p in bounds)-5;x1=max(p[0] for p in bounds)+5
        y0=min(p[1] for p in bounds)-5;y1=max(p[1] for p in bounds)+5
        y1=max(y1,max(pos[1]+atlas.metadata(name)['metric_bounds'][1][2]*COSINE/SINE for name,pos,*_ in items)+3)
    # Leave full headroom above the cropped ground extent. At gameplay
    # scale the top of a tall church can be outside the camera, so the
    # crop flag deliberately limits the screen rectangle, not model size.
    W=math.ceil((x1-x0)*SCALE);H=math.ceil((y1-y0)*Y_SCALE)
    origin=(-round(x0*SCALE),round(y1*Y_SCALE))
    def point(p):return (round(p[0]*SCALE)+origin[0],round(-p[1]*Y_SCALE-(p[2] if len(p)>2 else 0)*SCALE*COSINE)+origin[1])
    earth=draw_texture_period('packed_earth',6.0,origin,(W,H))
    grass=draw_texture_period('village_grass',6.0,origin,(W,H))
    cobbles=paving('cobbles',origin,(W,H))
    setts=paving('setts',origin,(W,H))
    ground=earth
    # The layout can declare ground and pavement polygons; absence is a
    # deliberate omission and no road is invented from the sprite bounding box.
    def paint(polys,img):
        nonlocal ground
        mask=Image.new('L',(W,H));draw=ImageDraw.Draw(mask)
        for row in polys:draw.polygon([point(p[:2]) for p in polygon(row)],fill=255)
        ground=Image.composite(img,ground,mask)
    paint([r for r in layout.get('ground',{}).get('polygons',[]) if r.get('surface')=='grass']+layout.get('green_polygons',[]),grass)
    roads=layout.get('road_polygons',layout.get('street_polygons',[]))
    markets=layout.get('market_polygons',[])
    if not markets and layout.get('market_polygon'):markets=[layout['market_polygon']]
    # Respect material-specific passages from the metric town plan.
    paint([r for r in roads if not isinstance(r,dict) or r.get('surface')=='cobbles'],cobbles)
    paint([r for r in roads if isinstance(r,dict) and r.get('surface')=='earth'],earth)
    paint([r for r in roads if isinstance(r,dict) and r.get('surface') in ('market','setts')]+markets,setts)
    # Actual source-projected silhouette, maximum union and one uniform
    # opacity. No generic disk at the foot of a large building.
    shadow=Image.new('L',(W,H))
    actor_rows=[]
    if args.actors:
        data=json.loads((args.actors/'wardrobe.json').read_text())
        actor_rows=layout.get('preview_actors')
        if actor_rows is None:
            refs=[(pos,rot) for _,name,pos,rot in name_instances if name.startswith('Reference_')]
            actor_rows=[{'position':pos,'variant':(4 if i%7==0 else i%7),'heading':next((j for j,v in enumerate(ROTATIONS) if v%360==rot),2)} for i,(pos,rot) in enumerate(refs)]
    if args.shadows:
        sidx=json.loads((args.shadows/'shadows.json').read_text())
        for name,pos,rot,im,anchor,order,p in items:
            r=sidx[f'{name}:{rot}'];mask=Image.open(args.shadows/r['file']).convert('L')
            x,y=point(pos);ax,ay=r['anchor']
            align_mask(shadow,mask,(x-ax,y-ay))
        # Include the exact current game surface contact mask for the real
        # Wardrobe witnesses. Convert to the same union-opacity convention.
        # Overlapping actor/architecture shade is still a max, never a sum.
        for r in actor_rows:
            fn='contact_player.png' if r.get('variant')==4 else 'contact_follower.png'
            mask_path=args.actors/fn
            if mask_path.exists():
                alpha=np.asarray(Image.open(mask_path).convert('RGBA'))[:,:,3]
                mask=Image.fromarray(np.minimum(255,np.rint(alpha/.29)).astype(np.uint8))
                x,y=point(r['position'])
                align_mask(shadow,mask,(x-mask.width//2,y-mask.height//2))
        s=np.array(shadow,dtype=np.float32)/255
        rgb=np.array(ground,dtype=np.float32)
        rgb*=1-.29*s[:,:,None]
        ground=Image.fromarray(np.round(rgb).astype(np.uint8),'RGB')
    # Use genuine current game's native sprites for comparative scale only.
    if args.actors:
        for i,row in enumerate(actor_rows):
            pos=row['position'];key=f"{row.get('variant',i%7)}_{row.get('heading',i%8)}"
            r=data[key];items.append(('@'+key,pos,0,Image.open(args.actors/r['file']).convert('RGBA'),r['anchor'],pos[1],[]))
    canvas=ground.convert('RGBA')
    depth_mode=bool(args.shadows and sidx and all('depth' in v for v in sidx.values()))
    if depth_mode:
        depth=np.full((H,W),-np.inf,np.float32)
        pixels=np.array(canvas)
        missing_depth=0
        total_pixels=0
    for name,pos,rot,im,anchor,order,footprint in sorted(items,key=lambda q:(-q[5],-q[1][1],q[0])):
        x,y=point(pos)
        # Coordinates are exact source texel anchors. Use painter ordering only
        # when the optional projected mesh-depth diagnostics are absent.
        if not depth_mode:
            canvas.alpha_composite(im,(x-anchor[0],y-anchor[1]))
            continue
        x-=anchor[0];y-=anchor[1]
        x0,y0=max(0,x),max(0,y);x1,y1=min(W,x+im.width),min(H,y+im.height)
        if x0>=x1 or y0>=y1:continue
        region=(slice(y0-y,y1-y),slice(x0-x,x1-x))
        raw=np.array(im)[region]
        opaque=raw[:,:,3]>0
        if name.startswith('@'):
            # Actors use the true native foot pivot and approximate .5*z
            # along the camera depth. No actor is scaled or transformed.
            z=(anchor[1]-np.arange(im.height)[:,None])/(SCALE*COSINE)
            d=np.broadcast_to(.5*z,(im.height,im.width))[region]
        else:
            m=sidx[f'{name}:{rot}']
            assert m['depth_anchor']==anchor and m['depth_size']==list(im.size)
            d_raw=np.asarray(Image.open(args.shadows/m['depth']),dtype=np.float32)
            d=d_raw[region]/256-80
            invalid=opaque&(d_raw[region]==0)
            missing_depth+=np.count_nonzero(invalid)
            total_pixels+=np.count_nonzero(opaque)
            # If a subpixel rope/leaf was covered by the color render but
            # missed a depth sample, use the closest surrounding native
            # geometry; never delete the original visible pigment.
            if invalid.any():
                local=d_raw.copy()
                for _ in range(2):
                    padded=np.pad(local,1,mode='edge')
                    neighbors=np.maximum.reduce([padded[a:a+local.shape[0],b:b+local.shape[1]] for a in range(3) for b in range(3)])
                    local=np.where(local==0,neighbors,local)
                filled=local[region]/256-80
                d=np.where(invalid, np.where(local[region]>0,filled, -.866*(order-pos[1])),d)
        absolute=d-COSINE*pos[1]+.5*pos[2]
        current=depth[y0:y1,x0:x1]
        show=opaque&(absolute>=current)
        dest=pixels[y0:y1,x0:x1]
        # All architecture bakes and the native Wardrobe poses use binary alpha.
        # Blend a partial actor pixel conservatively if one is ever returned.
        alpha=raw[:,:,3:4].astype(np.float32)/255
        dest[show,:3]=np.round(raw[show,:3]*alpha[show]+dest[show,:3]*(1-alpha[show])).astype(np.uint8)
        dest[show,3]=255
        current[show]=absolute[show]
    if depth_mode:
        canvas=Image.fromarray(pixels)
        print(f"Mesh-depth coverage {total_pixels-missing_depth}/{total_pixels}; edge-only fallback {missing_depth}")
    args.out.parent.mkdir(parents=True,exist_ok=True)
    canvas.convert('RGB').save(args.out)
    print(f"Native {W}x{H} ({len(items)} actors/props). Actual scale {SCALE}px/m horizontal; no asset resampling.")
    for name,cx,cy in args.viewport:
        px,py=point((float(cx),float(cy),0.))
        # The town screen uses 1280x720 logical pixels at native 2x pitch.
        # Save both native and the actual 2x pixel display.
        crop=canvas.convert('RGB').crop((px-320,py-180,px+320,py+180))
        crop.save(args.out.with_name(name+'_native.png'))
        crop.resize((1280,720),Image.Resampling.NEAREST).save(args.out.with_name(name+'_2x.png'))

if __name__=='__main__':main()
