"""Exact combat-scene scenery in a metric settlement layout.

The production frame is cropped losslessly, never resampled or recolored.
Directions use the combat convention: 0=E, 45=SE, 90=S, 135=SW,
180=W, 225=NW, 270=N, 315=NE; single-frame assets retain their authored
orientation. Ground coordinates are native screen texels (x right, y down)
converted to the settlement plane (24 px/m x, 12 px/m y, +Y north).

Shadow rasters port the authored production algorithms in
abbey4/expedition/wilderness_art.gd and wilderness_props.gd. The default
solar vector is the settlement's upper-left light (same as
pixel_town_preview/project_shadows.py), so all objects cast consistently;
pass any combat solar vector to reproduce that projection. The raw
projection is exact native binary coverage. A .52-native-pixel feather is
applied by default, just as to settlement mesh silhouettes, before the
map builder's maximum-union shading. No contact discs or separate blobs.
"""
from functools import lru_cache
from pathlib import Path
import json
import math
import numpy as np
from PIL import Image, ImageFilter
import village_foliage

REPO = Path(__file__).resolve().parents[3]
PITCH_X = 24.0
PITCH_Y = 12.0
# Same light ray per projected height pixel, matching the metric bake's
# x=24*x, y=-12*y-24*cos(30)*z transform.
SETTLEMENT_SOLAR = (.38 / (.72 * math.sqrt(.75)), -.58 * .5 / (.72 * math.sqrt(.75)))

# Exactly the production TREE_PATHS ordering, radii (WORLD units, not
# texture pixels) and measured ROOT_FLARE_ROWS in wilderness_art.gd.
TREES = {
    'Combat_Tree_Birch': ('pack_01/tree_birch.png', 7, 11),
    'Combat_Tree_Dead_Ash': ('pack_01/tree_dead_ash.png', 10, 15),
    'Combat_Tree_Fir': ('pack_01/tree_fir.png', 7, 12),
    'Combat_Tree_Oak_1': ('pack_01/tree_oak.png', 13, 19),
    'Combat_Tree_Willow': ('pack_01/tree_willow.png', 10, 13),
    'Combat_Tree_Beech': ('pack_02/tree_beech.png', 10, 9),
    'Combat_Tree_Chestnut': ('pack_02/tree_chestnut.png', 12, 10),
    'Combat_Tree_Hornbeam': ('pack_02/tree_hornbeam.png', 8, 8),
    'Combat_Tree_Linden': ('pack_02/tree_linden.png', 9, 7),
    'Combat_Tree_Oak_2': ('pack_02/tree_oak.png', 12, 10),
}
WILDERNESS = {
    'Combat_Wagon': 'wagon', 'Combat_Wagon_Hay': 'wagon_hay',
    'Combat_Wagon_Grain': 'wagon_grain', 'Combat_Wagon_Ruined': 'wagon_ruined',
    'Combat_Grain_Sacks': 'grain_sacks',
    **{f'Combat_Boulder_{i}': f'boulder_{i}' for i in range(4)},
    **{f'Combat_Fallen_{i}': f'fallen_{i}' for i in range(10)},
    **{f'Combat_Stump_{i}': f'stump_{i}' for i in range(5)},
}
# DungeonPropArt rows/cells/anchors, Layout.PROP_HALF and .70 projection.
# These supply props are also drawn in actual roadside combat scenes.
# (atlas, row, cell, native anchor, world half extents, round, world height)
SUPPLIES = {
    'Combat_Crate': ('props', 0, 64, (32,48), (13,13), False, 30.),
    'Combat_Barrel': ('props', 1, 64, (32,48), (12,12), True, 35.6),
    'Combat_Crate_Stack_Small': ('stacks', 0, 96, (48,72), (14,15), False, 60.24),
    'Combat_Crate_Stack_Medium': ('stacks', 1, 96, (48,72), (14,26.4), False, 60.24),
    'Combat_Crate_Stack_Large': ('stacks', 2, 96, (48,72), (14,39.8), False, 60.24),
    'Combat_Barrel_Side': ('stacks', 3, 96, (48,72), (18,14), False, 28.11),
    'Combat_Barrel_Stack': ('stacks', 4, 96, (48,72), (18,39), False, 70.78),
    'Combat_Crate_Stack_Four': ('stacks', 5, 96, (48,72), (26,26), False, 60.24),
    'Combat_Barrel_Stack_Three': ('stacks', 6, 96, (48,72), (18,26.5), False, 49.19),
}
CATALOG = tuple(TREES) + tuple(WILDERNESS) + tuple(SUPPLIES)


def _round(value):
    """Godot round/Vector2.round(): symmetric half away from zero."""
    v = np.asarray(value, dtype=np.float64)
    return np.where(v >= 0, np.floor(v + .5), np.ceil(v - .5)).astype(np.int64)


def _rotation(degrees):
    if int(degrees) != degrees or int(degrees) % 45:
        raise ValueError(f'Combat frames require an authored 45-degree heading, got {degrees}')
    return int(degrees) // 45 % 8


def _rotate(p, heading):
    a = heading * math.tau / 8.
    c, s = math.cos(a), math.sin(a)
    return np.asarray(p, dtype=np.float64) @ np.array([[c, s], [-s, c]])


def _rectangle(x0, y0, x1, y1):
    return [[x0,y0],[x1,y0],[x1,y1],[x0,y1]]


def _metric_rect(x, y, bounds):
    # Match Builder.plan's integer native origin before adding offsets,
    # including placements at fractional metres. Avoid rounding sprite and
    # collision independently, especially at half-native ties.
    native_x, native_y = round(x*PITCH_X), -round(y*PITCH_Y)
    a,b,c,d = bounds
    return _rectangle((native_x+a)/PITCH_X, -(native_y+d)/PITCH_Y,
                      (native_x+c)/PITCH_X, -(native_y+b)/PITCH_Y)


def _capsule_poly(a, b, radius):
    # Convex hull of two outward circumscribed regular circles: the
    # resulting polygon is conservative for the entire exact capsule.
    # The tiny inflation (<.5%) avoids missing curved tips at integer cells.
    from scipy.spatial import ConvexHull
    angles = np.arange(32)*math.tau/32
    ring = radius/math.cos(math.pi/32)*np.stack((np.cos(angles),np.sin(angles)), axis=1)
    points = np.concatenate((ring+a, ring+b))
    return points[ConvexHull(points).vertices]


def _capsule_strips(a,b,r):
    """Conservative native-grid rects (2 px tall) for a physical capsule.

    Settlement collision uses Rect2 records, so tightly tile the capsule
    rather than block the empty diagonal corners of a shaft or log.
    """
    polygon = _capsule_poly(a,b,r)
    # Clip the circumscription to the mathematically exact capsule AABB
    # before outward native-grid quantization (no extra phantom strip).
    exact_lo=np.floor(np.minimum(a,b)-r).astype(int)
    exact_hi=np.ceil(np.maximum(a,b)+r).astype(int)
    low,high=int(exact_lo[1]),int(exact_hi[1])
    strips = []
    for y0 in range(low,high,2):
        y1 = min(y0+2,high)
        xs = [float(p[0]) for p in polygon if y0 <= p[1] <= y1]
        for p,q in zip(polygon,np.roll(polygon,-1,axis=0)):
            if abs(p[1]-q[1])<1e-10:continue
            for yy in (y0,y1):
                if min(p[1],q[1]) <= yy <= max(p[1],q[1]):
                    xs.append(float(p[0]+(q[0]-p[0])*(yy-p[1])/(q[1]-p[1])))
        if not xs:continue
        x0,x1 = max(int(exact_lo[0]),math.floor(min(xs))),min(int(exact_hi[0]),math.ceil(max(xs)))
        if x1<=x0:continue
        if strips and strips[-1][0]==x0 and strips[-1][2]==x1 and strips[-1][3]==y0:
            strips[-1]=(x0,strips[-1][1],x1,y1)
        else:strips.append((x0,y0,x1,y1))
    return strips


def _union_strips(rects):
    """Exact rectangular union at native integer edges, no inflation.

    Sweep horizontal intervals for each slab between existing y edges.
    Extend equal intervals vertically; preserve the input if the exact
    non-overlapping decomposition would cost more Rect2 records.
    """
    if len(rects)<2:return rects
    ys=sorted({y for r in rects for y in (r[1],r[3])})
    active={};out=[]
    for y0,y1 in zip(ys,ys[1:]):
        runs=[]
        for x0,x1 in sorted((a,c) for a,b,c,d in rects if b<=y0 and d>=y1):
            if runs and x0<=runs[-1][1]:
                runs[-1]=(runs[-1][0],max(runs[-1][1],x1))
            else:runs.append((x0,x1))
        next_active={}
        for run in runs:
            if run in active:
                i=active[run];a,b,c,_=out[i];out[i]=(a,b,c,y1)
            else:
                i=len(out);out.append((run[0],y0,run[1],y1))
            next_active[run]=i
        active=next_active
    return out if len(out)<=len(rects) else rects


def _root_footprint(alpha,anchor,rows):
    ax,ay=anchor
    ys,xs=np.where(alpha[max(0,ay-rows+1):ay+1]>127)
    occupied={(int(x),int(y)+max(0,ay-rows+1)) for y,x in zip(ys,xs)}
    remaining=set(occupied);main=set()
    while remaining:
        first=min(remaining,key=lambda p:(p[1],p[0]));remaining.remove(first)
        component=[first]
        for x,y in component:
            for dx in (-1,0,1):
                for dy in (-1,0,1):
                    p=(x+dx,y+dy)
                    if p in remaining:remaining.remove(p);component.append(p)
        if len(component)>len(main):main=set(component)
    connected=[(x-ax,y-ay) for x,y in sorted(occupied,key=lambda p:(p[1],p[0]))
               if any((x+dx,y+dy) in main for dx in range(-2,3) for dy in range(-2,3))]
    return np.asarray(connected,dtype=np.float64).reshape(-1,2)


def _mask_canvas(points,solar,support=None):
    all_points=points if support is None else np.concatenate((points,support),axis=0)
    low=np.minimum(0,all_points.min(axis=0));high=np.maximum(0,all_points.max(axis=0))
    pad=math.ceil(float(np.linalg.norm(solar)))+2
    origin=np.floor(low).astype(np.int64)-pad
    end=np.ceil(high).astype(np.int64)+pad
    dims=end-origin+1
    return np.zeros((dims[1],dims[0]),np.uint8),origin


def _paint(mask,origin,points):
    cells=_round(points)-origin
    if not len(cells):return
    assert cells.min(axis=0).min()>=0 and cells[:,0].max()<mask.shape[1] and cells[:,1].max()<mask.shape[0]
    mask[cells[:,1],cells[:,0]]=255


def _silhouette_shadow(alpha,anchor,solar,basal=None,flare_rows=0):
    """Native WildernessArt.project_cells/image_shadow/tree_cast port."""
    yy,xx=np.where(alpha>33)
    cells=np.column_stack((xx,yy)).astype(np.float64)-np.array(anchor)
    across=np.array((solar[1],-solar[0]))/np.linalg.norm(solar)
    h=np.maximum(0,-cells[:,1]);t=np.clip(h/10.,0,1);t=t*t*(3.-2.*t)
    cross=np.array((1.,0.))[None,:]*(1.-t[:,None])+across[None,:]*t[:,None]
    projected=cross*cells[:,0,None]+solar*h[:,None]+np.column_stack((np.zeros(len(cells)),np.maximum(0,cells[:,1])*.65))
    support=None;edges=[];close_rows=0;shift=np.array((0,0),dtype=np.int64)
    if basal is not None:
        # Exactly the existing three-native-texel trunk registration and
        # short root sweeps, not a circle or a convex hull around the roots.
        shift=np.array((0,-3),dtype=np.int64)
        support=np.concatenate((basal-shift,_round(basal+solar/np.linalg.norm(solar)*1.5)-shift))
        lowest={}
        for x,y in basal:lowest[int(x)]=max(lowest.get(int(x),-math.inf),y)
        edges=np.asarray([(x,y) for x,y in lowest.items()],dtype=np.int64)-shift
        close_rows=flare_rows+3
    mask,origin=_mask_canvas(projected,solar,support)
    for dx in (-.42,.42):
        for dy in (-.42,0.,.42):_paint(mask,origin,projected+across*dx+solar*dy)
    if len(edges):
        links=set();height,width=mask.shape
        for bx,by in edges-origin:
            limit=min(by+close_rows-3,height-1,math.ceil(close_rows*.5)-origin[1])
            for y in range(int(by+1),int(limit+1)):
                if mask[y,bx]<=127:continue
                links.update((int(bx),bridge) for bridge in range(int(by+1),y));break
        links.update((x+1,y) for x,y in list(links) if (x+1,y) not in links and (x+2,y) in links)
        for x,y in links:mask[y,x]=255
    if support is not None:_paint(mask,origin,support)
    if close_rows:
        heights,width=mask.shape;holes=[]
        for y in range(max(2,-close_rows-origin[1]),min(heights-2,close_rows-origin[1]+1)):
            for x in range(2,width-2):
                if mask[y,x]>127:continue
                if all(mask[y+dy,x+dx]>127 or mask[y+2*dy,x+2*dx]>127 for dx,dy in ((-1,0),(1,0),(0,-1),(0,1))):holes.append((x,y))
        for x,y in holes:mask[y,x]=255
    return Image.fromarray(mask,'L'),[-int(v) for v in origin+shift]


def _model_shadow(points,heading,solar):
    """WildernessProps.solar_shadow: exact authored canonical samples."""
    p=np.asarray(points,dtype=np.float64).copy();p[:,2]=np.maximum(p[:,2],0)
    # Production deduplicates sampled surfaces once on the native grid.
    p=np.unique(_round(p),axis=0)
    projected=_rotate(p[:,:2],heading)+solar*p[:,2,None]
    mask,origin=_mask_canvas(projected,solar)
    side=np.array((solar[1],-solar[0]))/np.linalg.norm(solar)
    for offset in ((0.,0.),side*.4,-side*.4,solar*.42,-solar*.42):_paint(mask,origin,projected+offset)
    return Image.fromarray(mask,'L'),[-int(v) for v in origin]


class CombatScenery:
    def __init__(self,repo=None):
        self.repo=Path(repo) if repo is not None else REPO
        self.art=self.repo/'abbey4'/'art'

    def owns(self,key):return key in CATALOG or key in village_foliage.CATALOG

    @lru_cache(maxsize=48)
    def _wild_meta(self,key):
        return json.loads((self.art/'wilderness_props'/(WILDERNESS[key]+'.json')).read_text())

    @lru_cache(maxsize=48)
    def _atlas(self,path):
        with Image.open(path) as source:return source.convert('RGBA')

    @lru_cache(maxsize=320)
    def _raw_frame(self,key,rot):
        """Source cell and original pivot in production native pixels."""
        heading=_rotation(rot)
        if key in TREES:
            path=self.art/'trees'/TREES[key][0]
            im=self._atlas(path)
            box=im.getbbox();bottom=box[3]-1
            alpha=np.asarray(im)[:,:,3]
            _,xs=np.where(alpha[max(box[1],bottom-5):bottom+1,box[0]:box[2]]>127)
            ax=int(_round((xs+box[0]).mean()));anchor=[ax,bottom]
            return im,anchor,path,(0,0,im.width,im.height),0,1
        if key in WILDERNESS:
            meta=self._wild_meta(key);w,h=meta['cell'];heading%=meta['directions']
            path=self.art/'wilderness_props'/(WILDERNESS[key]+'.png')
            page=self._atlas(path);assert page.size==(w*meta['directions'],h)
            rect=(heading*w,0,w,h)
            return page.crop((rect[0],0,rect[0]+w,h)),list(meta['anchor']),path,rect,heading,meta['directions']
        atlas,row,cell,anchor,_,_,_=SUPPLIES[key]
        path=self.art/'dungeon_props'/(atlas+'.png');page=self._atlas(path)
        rect=(heading*cell,row*cell,cell,cell)
        return page.crop((rect[0],rect[1],rect[0]+cell,rect[1]+cell)),list(anchor),path,rect,heading,8

    @lru_cache(maxsize=320)
    def _capsules(self,key,rot):
        heading=_rotation(rot)
        if key in TREES:return [(np.zeros(2),np.zeros(2),TREES[key][1]/2.)]
        if key not in WILDERNESS:return []
        meta=self._wild_meta(key);heading%=meta['directions']
        return [(_rotate((a,b),heading),_rotate((c,d),heading),r) for a,b,c,d,r in meta['capsules']]

    def _supply_bounds(self,key,rot):
        _,_,_,_,(hx,hy),round_prop,_=SUPPLIES[key]
        heading=_rotation(rot)
        if not round_prop:
            c=abs(math.cos(heading*math.pi/4));s=abs(math.sin(heading*math.pi/4))
            hx,hy=c*hx+s*hy,s*hx+c*hy
        # World-unit half sizes -> native texel half sizes.
        return (-hx/2.,-.70*hy/2.,hx/2.,.70*hy/2.)

    @lru_cache(maxsize=320)
    def _bounds(self,key,rot):
        if key in SUPPLIES:
            x0,y0,x1,y1=self._supply_bounds(key,rot)
            return math.floor(x0),math.floor(y0),math.ceil(x1),math.ceil(y1)
        # Production footprint is the union of physical ground capsule
        # bounds, not the full tall sprite rectangle or canopy width.
        c=self._capsules(key,rot)
        lo=np.zeros(2);hi=np.zeros(2)
        for a,b,r in c:lo=np.minimum(lo,np.minimum(a,b)-r);hi=np.maximum(hi,np.maximum(a,b)+r)
        return *np.floor(lo).astype(int),*np.ceil(hi).astype(int)

    def footprint(self,key,x,y,rot=0):
        if key in village_foliage.CATALOG:return _metric_rect(x,y,village_foliage.bounds_native(key))
        return _metric_rect(x,y,self._bounds(key,rot))

    @lru_cache(maxsize=320)
    def _strips(self,key,rot):
        if key in SUPPLIES:return [self._bounds(key,rot)]
        # Actual capsule footprints preserved by native grid rectangles.
        return _union_strips([b for a,c,r in self._capsules(key,rot) for b in _capsule_strips(a,c,r)])

    def collisions(self,key,x,y,rot=0):
        if key in village_foliage.CATALOG:return []
        return [_metric_rect(x,y,b) for b in self._strips(key,rot)]

    @lru_cache(maxsize=320)
    def pose(self,key,rot=0):
        if key in village_foliage.CATALOG:return village_foliage.pose(key)
        raw,a,path,rect,h,directions=self._raw_frame(key,rot)
        box=raw.getbbox();crop=raw.crop(box)
        anchor=[int(a[0])-box[0],int(a[1])-box[1]]
        if key in TREES:height=box[3]-box[1]
        elif key in WILDERNESS:height=self._wild_meta(key)['height']
        else:height=SUPPLIES[key][-1]/2.
        x0,y0,x1,y1=self._bounds(key,rot)
        md={'source':path.relative_to(self.repo).as_posix(),'source_rect':[rect[0]+box[0],rect[1]+box[1],crop.width,crop.height],
            'native_anchor':list(a),'directions':directions,'heading':h,'rotation_deg':h*45,'px_per_m':24,'elevation_deg':30,
            'metric_bounds':[[x0/PITCH_X,-y1/PITCH_Y,0],[x1/PITCH_X,-y0/PITCH_Y,float(height)/(PITCH_X*math.sqrt(.75))]],
            'sort_y_offset_native':0 if key in TREES else int(y1)}
        return crop,anchor,md

    def shadow(self,key,rot=0,solar=None,feather=True):
        vector=tuple(float(v) for v in (SETTLEMENT_SOLAR if solar is None else solar))
        if len(vector)!=2 or not all(math.isfinite(v) for v in vector) or math.hypot(*vector)<1.e-6:
            raise ValueError('Solar projection must be a finite nonzero native vector')
        if key in village_foliage.CATALOG:return village_foliage.shadow(key,vector,bool(feather))
        return self._shadow(key,rot,vector,bool(feather))

    @lru_cache(maxsize=320)
    def _shadow(self,key,rot,vector,feather):
        solar=np.array(vector,dtype=np.float64)
        raw,anchor,_,_,heading,_=self._raw_frame(key,rot)
        if key in WILDERNESS:
            mask,a=_model_shadow(self._wild_meta(key)['shadow_points'],heading,solar)
        else:
            alpha=np.asarray(raw)[:,:,3]
            if key in TREES:
                flare=TREES[key][2];basal=_root_footprint(alpha,anchor,flare)
                mask,a=_silhouette_shadow(alpha,anchor,solar,basal,flare)
            else:mask,a=_silhouette_shadow(alpha,anchor,solar)
        if feather:mask=mask.filter(ImageFilter.GaussianBlur(.52))
        return mask,a
