"""Settlement-only native details: damp soil, traffic wear and long grass.

Work in the existing projected texel grid, paint before the common solar
shadow union. No assets, geometry, gameplay collision or arena pigment change.
"""
import math
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter1d


def _draw_ribbon(draw, points, widths, color):
    """Variable-width footprint following a curved centre, no round stamps."""
    left=[];right=[]
    for i,(p,w) in enumerate(zip(points,widths)):
        a=points[max(0,i-1)];b=points[min(len(points)-1,i+1)]
        dx,dy=b-a;norm=max(.01,math.hypot(dx,dy))
        normal=np.array([-dy,dx])/norm
        left.append(tuple(np.rint(p+normal*w).astype(int)))
        right.append(tuple(np.rint(p-normal*w).astype(int)))
    if len(left)>1:draw.polygon(left+right[::-1],fill=color)


def _track_points(plan,point):
    roads=plan.get('road_polygons',[])
    if not roads:return None
    r=roads[0]
    p=np.asarray(r['polygon'] if isinstance(r,dict) else r,dtype=float)
    if len(p)<6 or len(p)%2:return None
    # village_plan.path creates two corresponding lists of verge vertices.
    # This reconstructs the actual centre of the authored through road, so
    # wheel ruts bend with the road even when the plan is subsequently edited.
    l=p[:len(p)//2];right=p[len(p)//2:][::-1]
    c=(l+right)*.5
    ds=np.r_[0,np.cumsum(np.linalg.norm(np.diff(c,axis=0),axis=1))]
    if ds[-1]<1:return None
    s=np.linspace(0,ds[-1],int(ds[-1]*13)+1)
    centers=np.stack([np.interp(s,ds,c[:,i]) for i in range(2)],axis=1)
    centers=gaussian_filter1d(centers,6,axis=0,mode='nearest')
    tangent=np.gradient(centers,axis=0);tangent/=np.maximum(.001,np.linalg.norm(tangent,axis=1))[:,None]
    normal=np.stack([-tangent[:,1],tangent[:,0]],axis=1)
    return s,centers,normal


def _pixel_line(draw,pts,c,width=1):draw.line([tuple(map(int,p)) for p in pts],fill=tuple(map(int,c)),width=width)


def decorate_village_ground(base,plan,point,wear,seed):
    """Paint only village ground using stable randomness and source pigment.

    Road grades and distances confine wet mud and wheels to the through-road,
    and keep long grass out of the main worn dirt. The underlying roadside
    pixel pitch and terrain are retained. Shadows are applied by the caller.
    """
    from roadside_ground import _field, _coordinates, arena_noise, _source_pixels, _variation
    im=base.copy();w,h=im.size
    wear=np.asarray(wear,dtype=np.float32)
    if wear.shape!=(h,w):raise ValueError('road wear shape mismatch')
    rng=np.random.default_rng(seed+73115)
    xx,yy=_coordinates((w,h),(0,0))
    field=lambda cell,offset:_field(xx,yy,cell,seed+offset)
    fine=arena_noise(xx,yy,seed+4836)
    mat=np.array(base,dtype=np.float32)
    # Native broken verge: pull the existing grass pigment through the
    # outer 7px of packed ground in irregular clumps, not round stamped spots.
    d=distance_transform_edt(wear>0)-distance_transform_edt(wear<=0)
    ragged=np.clip((field(13,2518)*.70+field(5,2519)*.3-.08)*2.1,0.,1.)
    fringe=np.clip(1.-np.abs(d-2.)/7.,0.,1.)*ragged
    grass=_variation(_source_pixels('grass',xx,yy),xx,yy,arena_noise(xx,yy,seed))*255.
    mat=mat*(1.-fringe[:,:,None])+grass*fringe[:,:,None]
    # Broad overworked wet areas are sparse and shallow, never isolated
    # circular stains. The dirt grain remains visible through the darkening.
    damp=np.clip((field(38,1721)*.52+field(13,1722)*.34+field(5,1723)*.14-.06)*2.1,0.,.75)
    damp=np.round(damp*7+(fine-.5)*.55)/7.
    damp*=np.clip((wear-.64)*3.2,0.,1.)
    mat*=1.-damp[:,:,None]*np.array([.15,.17,.19])
    # Deliberately subdued rough meadow variation with a natural continuous
    # field and native tuft edges, not a second high contrast grass texture.
    dry=(field(76,9231)*.55+field(24,9242)*.3+field(8,9253)*.15)*(1-wear)
    dry=np.round(dry*6+(fine-.5)*.60)/6.
    mat+=dry[:,:,None]*np.array([8.,9.,4.])
    im=Image.fromarray(np.uint8(np.clip(mat+.5,0,255)),'RGB')
    # Paired wagon wheel ruts: ~1.4m wheel gauge, compressed ground beneath,
    # broken muddy grooves and a slightly lighter displaced earth rim.
    track=_track_points(plan,point)
    if track is not None:
        s,centers,normal=track
        rut=Image.new('L',(w,h));ridge=Image.new('L',(w,h))
        dr=ImageDraw.Draw(rut);rim=ImageDraw.Draw(ridge)
        for side in (-1,1):
            # Proper metric offset, so diagonal roads preserve axle width.
            offset=.72+.08*np.sin(s*.42)+.035*np.sin(s*1.1+side)
            pos=centers+normal*(offset*side+.13*np.sin(s*.31)+.03*np.sin(s*2.7))[:,None]
            pts=np.asarray([point(p) for p in pos],dtype=float)
            radius=1.25+.53*np.sin(s*.95+side)+.4*np.sin(s*3.1)
            # Unequal worn lengths, separated by the raised soil's quiet gaps.
            k=0
            while k<len(s)-2:
                k+=int(rng.integers(10,31));j=min(len(s),k+int(rng.integers(38,135)))
                if j-k<2:break
                t=np.linspace(0,1,j-k);taper=np.minimum(1,np.minimum(t*7,(1-t)*7))**.67
                widths=np.maximum(.25,radius[k:j]*taper);_draw_ribbon(rim,pts[k:j],widths+1.2,int(rng.integers(40,100)))
                _draw_ribbon(dr,pts[k:j],widths,int(rng.integers(133,225)));k=j
        # Short, curved, diverging cart tracks into the edges of the market.
        # Each follows an actual wagon's position; clip to worn soil rather
        # than extending through grass or drawing a path to each cottage.
        for wagon in [it for it in plan.get('instances',[]) if it.get('collection') in ('Combat_Wagon','Combat_Wagon_Grain')]:
            target=np.array([wagon['x'],wagon['y']],dtype=float)
            j=int(np.argmin(np.linalg.norm(centers-target,axis=1)))
            if abs(target[0])>19 or abs(target[1])>7:continue
            i=max(0,j-int(rng.integers(30,75)));start=centers[i];finish=target
            ctrl=(start+finish)*.5+np.array([.8,-.25])
            t=np.linspace(0,1,65)
            curve=(1-t[:,None])**2*start+2*(1-t[:,None])*t[:,None]*ctrl+t[:,None]**2*finish
            tangent=np.gradient(curve,axis=0);tangent/=np.maximum(.001,np.linalg.norm(tangent,axis=1))[:,None]
            n2=np.stack([-tangent[:,1],tangent[:,0]],axis=1)
            for side in (-1,1):
                pp=np.array([point(v) for v in curve+n2*.72*side],dtype=float)
                for k,v in [(3,24),(30,49),(54,64)]:
                    scale=np.sin(np.linspace(0,np.pi,v-k))**.45
                    _draw_ribbon(rim,pp[k:v],scale*2.7,66)
                    _draw_ribbon(dr,pp[k:v],scale*1.3,174)
        rv=np.asarray(rut,dtype=np.float32)/255.;rd=np.asarray(ridge,dtype=np.float32)/255.
        rv*=np.clip(.58+field(7,5122)*.45+field(19,5123)*.40+(fine-.5)*.24,.08,1.)
        market=np.abs(xx-w/2)<285
        rv*=np.where(market,np.clip(.55+field(18,7771)*.65+field(5,7772)*.22,0,1),1)
        road_grade=np.clip((wear-.68)*3.15,0.,1.)
        mat=np.array(im,dtype=np.float32)
        # Rut is incised, with fragmented surface highlights (sun from NW).
        mat*=1.-rv[:,:,None]*road_grade[:,:,None]*np.array([.19,.23,.24])
        raised=(rd*(1-rv)*road_grade*(.55+.45*fine))
        mat+=raised[:,:,None]*np.array([12,10,7])
        im=Image.fromarray(np.uint8(np.clip(mat+.5,0,255)),'RGB')
        # Puddles follow actual rut bottoms. Select irregular lengths and
        # widths rather than evenly spaced paired ovals; pooled rain settles
        # in the deeper worn stretches, not every metre of track.
        wet=Image.new('L',(w,h));wd=ImageDraw.Draw(wet)
        for side in (-1,1):
            p=centers+normal*((.72+.08*np.sin(s*.42)+.035*np.sin(s*1.1+side))*side)[:,None]
            pp=np.asarray([point(v) for v in p],dtype=float)
            k=int(rng.integers(35,90))
            while k<len(s)-20:
                k+=int(rng.integers(75,220))
                j=min(len(s),k+int(rng.integers(10,38)))
                if j-k<4:break
                t=np.linspace(0,1,j-k);r=np.sin(np.pi*t)**.54
                # One end often breaks into a small satellite patch.
                widths=r*(rng.uniform(1.7,5.6)+.60*np.sin(t*21+rng.uniform(0,6)))
                _draw_ribbon(wd,pp[k:j],widths,255);k=j
        # A few wider shallow puddles in the central marketplace, worn by
        # turning carts, are ragged polygon ribbons aligned with traffic.
        for _ in range(6):
            c=int(rng.integers(len(s)//3,2*len(s)//3));n=int(rng.integers(10,36))
            if c+n>=len(s):continue
            pp=np.array([point(v) for v in (centers[c:c+n]+normal[c:c+n]*rng.uniform(-1.9,1.9))],dtype=float)
            t=np.linspace(0,1,n);rw=np.sin(np.pi*t)**.65*(rng.uniform(3.0,7.0)+np.sin(t*17)*.9)
            _draw_ribbon(wd,pp,rw,255)
        wm=np.asarray(wet)>0
        distance=distance_transform_edt(wm)-distance_transform_edt(~wm)
        # Tear back the polygon edges by one or two pixels to produce
        # wet, tracked banks, and occasional irregular pinching.
        water=(distance+field(6,7193)*1.6+field(3,7194)*.8+(fine-.5)*.75>0)&(wear>.76)
        edge=distance_transform_edt(water)
        outer=distance_transform_edt(~water)
        mat=np.array(im,dtype=np.float32)
        # Damp bank feathers into the untouched grain, one or two pixels.
        halo=np.clip(1.-outer/3.,0.,1.)*(wear>.72)*(~water)
        mat*=1.-halo[:,:,None]*np.array([.12,.15,.13])
        # Muted earth-coloured sky reflection, rusty silt below; discrete
        # thin ripples highlight only parts of north-facing broken shores.
        shallow=np.clip(edge/2.5,0,1)
        ripple=(np.sin(yy*.73+field(15,2717)*1.6)>.73).astype(float)
        exposed=(field(13,2718)>.26)&(edge>1.5)&(ripple>0)
        pigment=np.stack([80+5*shallow+4*ripple,77+8*shallow+5*ripple,53+14*shallow+6*ripple],axis=-1)
        pigment+=((fine-.5)*5)[:,:,None]
        pigment+=exposed[:,:,None]*np.array([18,19,17])
        sky=((np.sin(yy*.98)>.90)&(field(10,2721)>.38)&(edge>2.0))
        pigment+=sky[:,:,None]*np.array([18,21,24])
        # Water is legible as a material but not an icy bright blue outline.
        mat[water]=mat[water]*.22+pigment[water]*.78
        im=Image.fromarray(np.uint8(np.clip(mat+.5,0,255)),'RGB')
    # Hoof scuffs and clods in traffic: irregular compacted imprints with
    # a chipped ridge toward the sun. Sparse varied sizes, not a dot grid.
    draw=ImageDraw.Draw(im);pixels=np.asarray(im).copy()
    for _ in range(12000):
        x=int(rng.integers(4,w-4));y=int(rng.integers(4,h-4))
        if wear[y,x]<.7 or rng.random()>.35+damp[y,x]*.6:continue
        color=pixels[y,x].astype(float)
        dark=np.clip(color-[18,17,13]-rng.uniform(0,8),0,255)
        light=np.clip(color+[10,8,4],0,255)
        a=int(rng.integers(-2,3));b=int(rng.integers(0,3))
        if rng.random()<.30:
            _pixel_line(draw,[(x-1,y),(x-1+a,y-1),(x+a,y-2),(x+1+a,y-1)],dark)
            draw.point((x+1+a,y-2),fill=tuple(np.uint8(light)))
        else:
            _pixel_line(draw,[(x,y),(x+a,y+b)],dark)
            if rng.random()<.7:draw.point((x,y-1),fill=tuple(np.uint8(light)))
    return _grass_tufts(im,plan,point,wear,rng,field)


def _grass_tufts(im,plan,point,wear,rng,field,allowed=None):
    """Shared native blade clusters, cast as part of the unshaded ground.

    An optional urban lawn mask protects the road edge and excludes tips
    that would extend onto stone. The original village random stream,
    geometry and pigment stay unchanged when no mask is supplied.
    """
    w,h=im.size
    # The longest untouched grass emerges in small staggered blade clusters,
    # especially in sheltered yards and verges. Choose points from a
    # continuous density field, not a carpet of equally spaced identical V's.
    draw=ImageDraw.Draw(im);base_pixels=np.asarray(im).copy()
    house=np.zeros((h,w),dtype=bool)
    house_img=Image.new('L',(w,h));hd=ImageDraw.Draw(house_img)
    for it in plan.get('instances',[]):
        if it.get('kind')!='building':continue
        x,y=point([it['x'],it['y']]);hd.rectangle((x-55,y-24,x+55,y+24),fill=255)
    house=np.asarray(house_img)>0
    sheltered=np.exp(-distance_transform_edt(~house)/90.) if house.any() else np.zeros((h,w))
    verge=distance_transform_edt(wear<.24)
    clumps=np.clip((field(58,11751)+.32)*1.0+field(19,11752)*.42,0,1)
    density=np.clip(.055+clumps*.74+sheltered*.23+np.exp(-verge/18)*.14+(.08 if allowed is not None else 0.),0,1)
    # A quiet foreground of fine shoots plus uneven groups of 6–10 pixel
    # vegetation. At x2 a large tuft remains shorter than a person's shin.
    anchors=[]
    for gy in range(8,h-8,11):
        for gx in range(8,w-8,11):
            x=gx+int(rng.integers(-5,6));y=gy+int(rng.integers(-5,6))
            if wear[y,x]>.27 or rng.random()>density[y,x]*1.18:continue
            if allowed is not None and (x<8 or x>=w-8 or y<16 or y>=h-8):continue
            anchors.append((x,y))
    anchors.sort(key=lambda p:p[1])
    for x,y in anchors:
        shade=np.median(base_pixels[y-2:y+2,x-2:x+3],axis=(0,1))
        long=bool(rng.random()<.20+.48*clumps[y,x]+(.09 if allowed is not None else 0.));height=int(rng.integers(6,13) if long else rng.integers(2,5))
        n=int(rng.integers(4,8) if long else rng.integers(2,5))
        for i in range(n):
            bx=x+int(rng.integers(-3,4));by=y+int(rng.integers(-1,2))
            if wear[by,bx]>.33:continue
            bh=int(rng.integers(max(2,height//2),height+1));lean=int(rng.integers(-3,4))
            if allowed is not None and not (allowed[by,bx] and allowed[by-bh,bx+lean] and allowed[by-bh//3,bx+lean//3]):continue
            # Root darkens into turf, tips take a little olive daylight.
            root=shade*np.array([.78,.80,.71]);mid=shade+np.array([-15.,-10.,-12.] if allowed is not None else [-9.,-3.,-9.])+rng.uniform(-5,5)
            tip=shade+np.array([24.,27.,5.] if allowed is not None else [12.,15.,-2.])+rng.uniform(-4,7)
            # Low-contrast native olive lawn already has a mottled palette;
            # a few brighter blade faces distinguish the same shaped tufts.
            if allowed is not None and rng.random()<.30:mid=shade+np.array([4.,9.,-4.])+rng.uniform(-3,4)
            _pixel_line(draw,[(bx,by),(bx+lean//3,by-bh//3)],np.clip(root,0,255))
            _pixel_line(draw,[(bx+lean//3,by-bh//3),(bx+lean,by-bh)],np.clip(mid,0,255))
            if bh>3 and rng.random()<.68:draw.point((bx+lean,by-bh),fill=tuple(np.uint8(np.clip(tip,0,255))))
        # Occasional low broadleaf/sedge accent; no standalone floating dots.
        if long and rng.random()<.10:
            if allowed is not None and not all(allowed[py,px] for px,py in [(x,y),(x-1,y-2),(x-3,y-3),(x+2,y-2),(x+3,y-4)]):continue
            c=np.clip(shade+[7,13,-4],0,255)
            _pixel_line(draw,[(x,y),(x-1,y-2),(x-3,y-3)],c)
            _pixel_line(draw,[(x,y-1),(x+2,y-2),(x+3,y-4)],c*.92)
    return im


def town_lawn_mask(plan,size,point):
    """The actual grassy material areas, clear of stone verges and roads."""
    lawn=Image.new('L',size,255);d=ImageDraw.Draw(lawn)
    d.polygon([point(p) for p in [(-54.5,-54.5),(54.5,-54.5),(54.5,54.5),(-54.5,54.5)]],fill=0)
    for p in plan.get('ground',{}).get('polygons',[]):
        if p.get('surface')=='grass':d.polygon([point(v) for v in p['polygon']],fill=255)
    road=Image.new('L',size);rd=ImageDraw.Draw(road)
    for p in plan.get('road_polygons',[]):
        rd.polygon([point(v) for v in p['polygon']],fill=255)
    for a in plan.get('frontage_aprons',[]):
        rd.polygon([point(v) for v in a['protected_polygon']],fill=255)
    # Loose stones and weathered joint pigment extend up to ten native
    # pixels past the authored outline. Never recolor that original verge.
    return (np.asarray(lawn)>0)&(distance_transform_edt(np.asarray(road)==0)>10.)


def decorate_town_lawns(base,plan,point,seed=1449):
    """Same grass overgrowth as the village, only the urban grass material.

    Preserve the existing urban palette instead of pasting rural pigment.
    The hard material witness is intentionally independent of RGB hues:
    olive moss at a stone verge remains stone, not an eligible lawn.
    """
    from roadside_ground import _field, _coordinates, arena_noise
    w,h=base.size;allowed=town_lawn_mask(plan,(w,h),point)
    xx,yy=_coordinates((w,h),(0,0))
    field=lambda cell,offset:_field(xx,yy,cell,seed+offset)
    fine=arena_noise(xx,yy,seed+4836)
    wear=(~allowed).astype(np.float32)
    dry=(field(76,9231)*.55+field(24,9242)*.3+field(8,9253)*.15)*(1-wear)
    dry=np.round(dry*6+(fine-.5)*.60)/6.
    fade=np.clip((distance_transform_edt(allowed)-1.)/5.,0.,1.)
    mat=np.array(base,dtype=np.float32)+dry[:,:,None]*fade[:,:,None]*np.array([8.,9.,4.])
    im=Image.fromarray(np.uint8(np.clip(mat+.5,0,255)),'RGB')
    result=_grass_tufts(im,plan,point,wear,np.random.default_rng(seed+73115),field,allowed=allowed)
    # Second proof: even a slanted blade crossing a curved margin cannot
    # change any masonry, roadway or frontage pixel outside the lawn.
    return Image.composite(result,base,Image.fromarray(np.uint8(allowed)*255,'L'))
