"""Village ground from the actual roadside arena's unchanged native pigment.
The terrain textures and per-texel variation are the same as WildernessArt's
road/plains baker. Only the single narrow encounter road is replaced by the
village's connected, hand-authored dirt-road/market polygons.
"""
from pathlib import Path
from functools import lru_cache
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter

ROOT=Path(__file__).resolve().parents[3]
TERRAIN=ROOT/'abbey4/art/world_map/repeat_tiles'
DEFAULT_SEED=1449
_U32=np.uint32

@lru_cache(maxsize=2)
def _tile(name):
    # These are precisely WildernessArt.ground_sources()' native RGB textures,
    # no neighboring material swatch, blur, recoloring or resolution conversion.
    return np.asarray(Image.open(TERRAIN/(name+'.png')).convert('RGB'),dtype=np.uint8)

def _rot32(n,k):return (n<<_U32(k))|(n>>_U32(32-k))
def _murmur32(n,seed=_U32(0x07F07C65)):
    n=n.astype(np.uint32)*_U32(0xCC9E2D51);n=_rot32(n,15)*_U32(0x1B873593)
    h=_rot32(seed^n,13);return h*_U32(5)+_U32(0xE6546B64)
def _fmix32(h):
    h=(h^(h>>_U32(16)))*_U32(0x85EBCA6B);h=(h^(h>>_U32(13)))*_U32(0xC2B2AE35)
    return h^(h>>_U32(16))
def arena_noise(x,y,seed=DEFAULT_SEED):
    """Godot hash(Vector3i(x,y,seed)) modulo 256 / 255, exactly."""
    with np.errstate(over='ignore'):
        h=_murmur32(np.asarray(x,dtype=np.int64));h=_murmur32(np.asarray(y,dtype=np.int64),h)
        h=_murmur32(np.asarray(seed,dtype=np.int64),h);return (_fmix32(h)&_U32(255)).astype(np.float32)/255.

def _coordinates(size,offset):
    w,h=map(int,size);x=(np.arange(w,dtype=np.int64)+int(offset[0]))[None,:];y=(np.arange(h,dtype=np.int64)+int(offset[1]))[:,None];return x,y

def _source_pixels(name,x,y):
    im=_tile(name);return im[y%im.shape[0],x%im.shape[1]].astype(np.float32)/255.

def _variation(pigment,x,y,noise):
    """Match WildernessArt.ground_image's subtle native blade/vein shading."""
    vein=np.sin(x.astype(np.float64)*.037+np.sin(y.astype(np.float64)*.028)*2.)*np.cos(y.astype(np.float64)*.049)
    bright=(vein>.38)&(noise>.97);dark=(~bright)&(noise<.014)
    out=np.where(bright[:,:,None],pigment+(1.-pigment)*.045,pigment)
    return np.where(dark[:,:,None],out*.945,out)

def _byte_image(rgb):
    # Image::set_pixel rounds normalized channel × 255 to nearest byte.
    return Image.fromarray(np.floor(np.clip(rgb,0.,1.)*255.+.5+1e-5).astype(np.uint8),'RGB')

def arena_reference(size,offset=(0,0),seed=DEFAULT_SEED,terrain='road',full_extent=None):
    """Independent exact reference of original X-axis arena terrain, for QA.
    Unlike the village this retains the arena's centered narrow path formula.
    """
    x,y=_coordinates(size,offset);noise=arena_noise(x,y,seed);grass=_source_pixels('grass',x,y)
    if terrain=='road':
        W,H=full_extent or size;along=x.astype(np.float64)*2.-W;across=np.abs(y.astype(np.float64)*2.-H+7.*np.sin(along*.025))
        dirt=(across<30.+8.*np.sin(along*.037)+noise*8.)
        pixel=np.where(dirt[:,:,None],_source_pixels('dirt_path',x,y)*.95,grass)
        shoulder=(~dirt)&(across<46.)&(noise>.78);pixel=np.where(shoulder[:,:,None],pixel*.85,pixel)
    elif terrain=='plains':pixel=grass
    else:raise ValueError(terrain)
    return _byte_image(_variation(pixel,x,y,noise))

def _field(x,y,cell,seed):
    """Coherent low-frequency threshold fray, not round stamped grass."""
    xx=x.astype(np.float32)/cell;yy=y.astype(np.float32)/cell;gx=np.floor(xx).astype(np.int64);gy=np.floor(yy).astype(np.int64)
    fx=xx-gx;fy=yy-gy;fx=fx*fx*(3-2*fx);fy=fy*fy*(3-2*fy)
    a=arena_noise(gx,gy,seed);b=arena_noise(gx+1,gy,seed);c=arena_noise(gx,gy+1,seed);d=arena_noise(gx+1,gy+1,seed)
    return ((a*(1-fx)+b*fx)*(1-fy)+(c*(1-fx)+d*fx)*fy)*2.-1.

def _smoothstep(a,b,q):
    t=np.clip((q-a)/(b-a),0.,1.);return t*t*(3.-2.*t)

def _road_wear(plan,size,point):
    # Max-union of joined road/market polygons, with optional minor-track
    # wear. Drawing low-to-high prevents a small path from bleaching a main
    # road when the two overlap. No per-polygon round dirt-stamp seams.
    im=Image.new('L',tuple(size),0);draw=ImageDraw.Draw(im);roads=[]
    for r in plan.get('road_polygons',[]):
        if isinstance(r,dict):
            if r.get('surface','earth') not in ('earth','dirt','dirt_path','market'):continue
            p=r['polygon'];wear=float(r.get('wear',1.))
        else:p=r;wear=1.
        if len(p)>=3 and wear>0:roads.append((round(np.clip(wear,0,1)*255),p))
    for grade,p in sorted(roads,key=lambda r:r[0]):draw.polygon([tuple(map(int,point(v))) for v in p],fill=grade)
    return np.asarray(im,dtype=np.float32)/255.

def _road_mask(plan,size,point):return _road_wear(plan,size,point)>0

def roadside_ground(plan,origin,size,point,*,seed=None,details=True):
    """Return RGB native village terrain for its full projected metric extent.

    ``size``: (width,height) native texels, not 2x world units.
    ``point``: existing plan world-metre -> native integer pixel projection.
    ``origin``: projection origin, accepted for compatibility with the shared
    map compiler. Arena pigment repeats from full-map native (0,0), just as
    ground_image repeats from extent.position. Build once, crop tiles after.
    ``plan['road_polygons']``: irregular joined dirt lane and market geometry.
    Optional road ``wear`` (0–1) lowers minor beaten tracks into coherent
    grass/dirt blends, with softened margins and max-unioned intersections.
    Optional ``plan['seed']`` or explicit seed uses the arena's per-texel hash.
    ``details=False`` bypasses village-only grass and traffic material detail,
    preserving the exact original combat-derived pigment for regression tests.
    """
    wear=_road_wear(plan,size,point);mask=wear>0
    seed=int(plan.get('seed',DEFAULT_SEED) if seed is None else seed)
    base=_masked_ground(mask,size,seed=seed,wear=wear)
    if details:
        from village_detail import decorate_village_ground
        return decorate_village_ground(base,plan,point,wear,seed)
    return base

def _masked_ground(mask,size,seed=DEFAULT_SEED,strip_height=192,wear=None):
    w,h=map(int,size);mask=np.asarray(mask,dtype=bool);assert mask.shape==(h,w)
    # The exact native source tiles repeat at their actual 96×96 scale. There
    # are no synthetic grass patterns, saturation filters, random large
    # patches, checkerboard overlay or a resampling pass.
    if not mask.any():return arena_reference(size,seed=seed,terrain='plains')
    inside=distance_transform_edt(mask).astype(np.float32);outside=distance_transform_edt(~mask).astype(np.float32)
    signed=inside-outside;del inside,outside
    # Normalize the smoothed wear map by the smoothed mask, so verge grading
    # does not artificially diminish full-strength roads. Along a minor/main
    # junction the level eases over a few native texels rather than snapping.
    grades=None
    if wear is not None and np.any(wear[mask]<.999):
        den=gaussian_filter(mask.astype(np.float32),3.,mode='nearest',truncate=4.5)
        num=gaussian_filter(np.asarray(wear,dtype=np.float32),3.,mode='nearest',truncate=4.5)
        grades=np.divide(num,den,out=np.ones_like(num),where=den>1e-5).clip(0,1)
    # Gradual native-scale irregular edge fraying replaces a geometric mask
    # contour, matching the roadside's ±4px stochastic grass shoulder. Much
    # broader shapes are the authored road/market polygons, not noise blobs.
    out=Image.new('RGB',(w,h))
    for y0 in range(0,h,strip_height):
        sh=min(strip_height,h-y0);x,y=_coordinates((w,sh),(0,y0));n=arena_noise(x,y,seed)
        d=signed[y0:y0+sh]
        fray=3.0*_field(x,y,27,seed+8307)+1.55*_field(x,y,9,seed+4129)+(n-.5)*2.1
        dist=d+fray
        f=_smoothstep(-2.0,1.8,dist)
        if grades is not None:
            level=grades[y0:y0+sh];minor=1.-level
            # Track shoulders feather more broadly than heavily trampled
            # lanes. Vegetation returns in quiet irregular contiguous streaks
            # through the underused path, never isolated spots of bright turf.
            tuft=_field(x,y,21,seed+5511)*.68+_field(x,y,8,seed+6419)*.32
            wider=dist+minor*7.5*tuft
            f=_smoothstep(-2.0-minor*10.0,1.8+minor*6.0,wider)
            retained=np.clip(level+minor*.48*tuft-minor*.10,0.,1.)
            f*=retained
        grass=_source_pixels('grass',x,y);dirt=_source_pixels('dirt_path',x,y)*.95
        # Same restrained dark grass shoulder as the roadside arena, but with
        # continuous edge coverage. Never apply mottling across the field/road.
        shoulder=(n>.78)*np.clip(1.-np.abs(dist+2.)/5.5,0.,1.)*(1.-f)
        meadow=grass*(1.-.15*shoulder[:,:,None])
        pixels=meadow*(1.-f[:,:,None])+dirt*f[:,:,None]
        pixels=_variation(pixels,x,y,n)
        out.paste(_byte_image(pixels),(0,y0))
    return out
