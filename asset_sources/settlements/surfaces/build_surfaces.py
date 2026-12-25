"""Generate original editable settlement terrain assets for later native-pixel bake.
Usage: blender -b -t 2 -P build_surfaces.py -- /tmp/settlement-surface-preview
(no argument: build & save only). All asset geometry uses local metres.
"""
from pathlib import Path
import bpy, math, random, json, sys, os
from mathutils import Vector

HERE=Path(__file__).resolve().parent
TEX=HERE/"textures"
PI=math.pi;TAU=2*PI
bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)
for c in list(bpy.data.collections):
    if not c.users: bpy.data.collections.remove(c)
for c in list(bpy.data.collections):
    if c.name=="Collection": bpy.data.collections.remove(c)
for m in list(bpy.data.materials): bpy.data.materials.remove(m)

def rgb(vals):
    return tuple((v/255/12.92 if v/255<.04045 else ((v/255+.055)/1.055)**2.4) for v in vals)
def simple(name,col,rough=.84):
    m=bpy.data.materials.new(name);m.diffuse_color=(*rgb(col),1);m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*rgb(col),1);p.inputs["Roughness"].default_value=rough
    m.asset_mark()
    return m

def rocky(name,lo,hi,scale=12,bump=.024):
    m=simple(name,lo);nt=m.node_tree;n=nt.nodes;link=nt.links.new;p=n.get("Principled BSDF")
    tc=n.new("ShaderNodeTexCoord");tc.location=(-720,0)
    noise=n.new("ShaderNodeTexNoise");noise.inputs["Scale"].default_value=scale;noise.inputs["Detail"].default_value=2.2;noise.inputs["Roughness"].default_value=.72;noise.location=(-500,120);link(tc.outputs["Object"],noise.inputs["Vector"])
    ramp=n.new("ShaderNodeValToRGB");ramp.location=(-230,160)
    ramp.color_ramp.elements[0].position=.16;ramp.color_ramp.elements[0].color=(*rgb(lo),1)
    ramp.color_ramp.elements[1].position=.86;ramp.color_ramp.elements[1].color=(*rgb(hi),1)
    link(noise.outputs["Fac"],ramp.inputs["Fac"]);link(ramp.outputs["Color"],p.inputs["Base Color"])
    bn=n.new("ShaderNodeTexNoise");bn.inputs["Scale"].default_value=scale*4;bn.inputs["Detail"].default_value=2;bn.location=(-500,-120);link(tc.outputs["Object"],bn.inputs["Vector"])
    b=n.new("ShaderNodeBump");b.inputs["Strength"].default_value=.31;b.inputs["Distance"].default_value=bump;b.location=(-100,-130);link(bn.outputs["Fac"],b.inputs["Height"]);link(b.outputs["Normal"],p.inputs["Normal"])
    return m

def textured(name,mapname,bump=.025):
    m=simple(name,(106,96,60));nt=m.node_tree;n=nt.nodes;link=nt.links.new;p=n.get("Principled BSDF")
    def load(suffix,color):
        path=TEX/(mapname+"_"+suffix+".png"); im=bpy.data.images.load(str(path),check_existing=True);im.colorspace_settings.name=color;im.pack();im.filepath="//textures/"+path.name
        node=n.new("ShaderNodeTexImage");node.image=im;node.extension="REPEAT";node.interpolation="Linear";return node
    a=load("color","sRGB");a.location=(-500,250);link(a.outputs["Color"],p.inputs["Base Color"])
    r=load("roughness","Non-Color");r.location=(-500,0);link(r.outputs["Color"],p.inputs["Roughness"])
    h=load("height","Non-Color");h.location=(-500,-250);b=n.new("ShaderNodeBump");b.inputs["Distance"].default_value=bump;b.inputs["Strength"].default_value=.48;link(h.outputs["Color"],b.inputs["Height"]);link(b.outputs["Normal"],p.inputs["Normal"])
    m["texture_kind"]="tileable, packed color + roughness + height"
    return m

STONES=[rocky("Stone | "+n,lo,hi,scale=16,bump=.013)for n,lo,hi in [
 ("cold charcoal",(65,71,66),(113,113,91)),("ochre grey",(83,80,60),(143,132,94)),
 ("green grey",(67,76,53),(126,128,85)),("weathered neutral",(87,83,70),(145,143,118)),
 ("dark taupe",(70,66,54),(121,111,85)),("light limestone",(107,102,79),(158,149,109))]]
BRICKS=[rocky("Brick | "+n,lo,hi,scale=18,bump=.012) for n,lo,hi in [
 ("burnt ochre",(84,49,32),(143,95,61)),("sienna",(105,62,43),(172,115,74)),
 ("smoked red",(83,48,38),(137,79,59)),("worn warm",(108,74,45),(163,111,73))]]
DIRT=textured("Ground | Packed earth", "packed_earth",.035)
GRASS=textured("Ground | Village grass", "village_grass",.024)
MORTAR=rocky("Mortar | Weathered clay and sand",(59,53,37),(90,82,56),17,.018)
MUD=rocky("Ground | Damp clay",(44,37,26),(85,68,43),11,.026)
PUDDLE=simple("Ground | Standing muddy water",(57,59,39),.18)
MOSS=[simple("Plant | muted grass %d"%i,c,.94) for i,c in enumerate([(57,70,30),(74,81,39),(101,103,50),(88,89,43)])]
LIME=textured("Wall | Weathered lime plaster","lime_plaster",.034)
OAK=textured("Timber | Rough oak boards","oak_boards",.022)
THATCH=textured("Roof | Bundled reed thatch","bundled_thatch",.037)
COBBLEMAP=textured("Tile | Rounded cobbles","round_cobbles",.045)
SETTMAP=textured("Tile | Quarried setts","quarried_setts",.045)
RUBBLEMAP=textured("Tile | Rubble stone","rubble_stone",.045)
BRICKMAP=textured("Tile | Fired brick","fired_brick",.025)
# 9 independently appendable image-based swatch materials alongside
# native stone/brick variants, with no external texture dependency.

def blend_ground_material():
    m=simple("Ground | Earth, turf and wet-rut blend",(103,94,58))
    n=m.node_tree.nodes;link=m.node_tree.links.new;p=n.get("Principled BSDF")
    a=n.new("ShaderNodeVertexColor");a.layer_name="GroundWeathering";a.location=(-960,100)
    split=n.new("ShaderNodeSeparateColor");split.location=(-760,100);link(a.outputs["Color"],split.inputs["Color"])
    def img(name,suffix,col,at):
        node=n.new("ShaderNodeTexImage");node.image=bpy.data.images.get(name+"_"+suffix+".png");node.location=at;return node
    e=img("packed_earth","color","sRGB",(-750,450));g=img("village_grass","color","sRGB",(-750,750))
    mix=n.new("ShaderNodeMixRGB");mix.location=(-420,520);link(e.outputs["Color"],mix.inputs[1]);link(g.outputs["Color"],mix.inputs[2]);link(split.outputs["Red"],mix.inputs[0])
    damp=n.new("ShaderNodeMixRGB");damp.blend_type="MULTIPLY";damp.inputs[2].default_value=(.42,.36,.25,1);damp.location=(-160,420);link(split.outputs["Green"],damp.inputs[0]);link(mix.outputs["Color"],damp.inputs[1]);link(damp.outputs["Color"],p.inputs["Base Color"])
    noise=n.new("ShaderNodeTexNoise");noise.inputs["Scale"].default_value=32;noise.inputs["Detail"].default_value=2
    b=n.new("ShaderNodeBump");b.inputs["Strength"].default_value=.21;b.inputs["Distance"].default_value=.024
    link(noise.outputs["Fac"],b.inputs["Height"]);link(b.outputs["Normal"],p.inputs["Normal"])
    return m
BLENDED_GROUND=blend_ground_material()
def smooth(x):
    x=max(0,min(1,x));return x*x*(3-2*x)
class Mesh:
    def __init__(self):self.v=[];self.f=[];self.m=[];self.slots=[]
    def face(self,verts,mat):
        if mat not in self.slots:self.slots.append(mat)
        self.f.append(tuple(verts));self.m.append(self.slots.index(mat))
    def addv(self,p):self.v.append(tuple(p));return len(self.v)-1
    def box(self,x,y,z,w,d,h,mat):
        xo=x-w/2;yo=y-d/2;zo=z; q=[self.addv((xo+dx*w,yo+dy*d,zo+dz*h)) for dx,dy,dz in ((0,0,0),(1,0,0),(1,1,0),(0,1,0),(0,0,1),(1,0,1),(1,1,1),(0,1,1))]
        for face in [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]:self.face([q[k]for k in face],mat)
    def stone(self,cx,cy,rx,ry,z,h,mat,rng,shape="round",angle=0):
        """Actual low-poly crowned stone with beveled shoulder and irregular plan."""
        if shape=="sett":
            p=[(-.78,-1),(.78,-1),(1,-.72),(1,.72),(.78,1),(-.78,1),(-1,.72),(-1,-.72)]
        else:
            phase=rng.uniform(-.22,.22)+PI/8
            p=[]
            for k in range(8):
                a=k*TAU/8+phase
                # Superellipse broad irregular rocks with fewer circular
                # medallion silhouettes than a regular round tessellation.
                u,v=math.cos(a),math.sin(a)
                p.append((math.copysign(abs(u)**.68,u),math.copysign(abs(v)**.68,v)))
        pts=[]
        for a,b in p:
            a*=rng.uniform(.84,1);b*=rng.uniform(.84,1)
            px=a*rx;py=b*ry
            pts.append((px*math.cos(angle)-py*math.sin(angle),px*math.sin(angle)+py*math.cos(angle)))
        # shoulder face wider than top; broad shallow dome, not spherical balls.
        layers=[]
        for level,(scale,height) in enumerate(((.95,z),(1,z+h*.50),(.88,z+h))):
            layers.append([self.addv((cx+px*scale,cy+py*scale,height+(rng.uniform(-.006,.006) if level==2 else 0))) for px,py in pts])
        n=len(pts)
        self.face(layers[0][::-1],mat)
        for level in range(2):
            for i in range(n):
                j=(i+1)%n;self.face([layers[level][i],layers[level][j],layers[level+1][j],layers[level+1][i]],mat)
        peak=self.addv((cx+rng.uniform(-.03,.03)*rx,cy+rng.uniform(-.03,.03)*ry,z+h+rng.uniform(.001,.009)))
        for i in range(n):self.face([layers[2][i],layers[2][(i+1)%n],peak],mat)
    def object(self,collection,name,mapping="xy",meters=1.5):
        mesh=bpy.data.meshes.new(name+" | Editable mesh")
        vertices=self.v
        if collection.get("asset_category")=="road":
            vertices=[(max(-2,min(2,x)),max(-2,min(2,y)),z) for x,y,z in vertices]
        mesh.from_pydata(vertices,[],self.f);mesh.update()
        for mat in self.slots:mesh.materials.append(mat)
        for poly,j in zip(mesh.polygons,self.m):poly.material_index=j
        uv=mesh.uv_layers.new(name="Metre-based tile UV")
        for poly in mesh.polygons:
            for li in poly.loop_indices:
                p=mesh.vertices[mesh.loops[li].vertex_index].co
                if mapping=="wall": u,v=(p.x,p.z) if abs(poly.normal.y)>.5 else (p.y,p.z) if abs(poly.normal.x)>.5 else (p.x,p.y)
                else:u,v=p.x,p.y
                uv.data[li].uv=(u/meters,v/meters)
        ob=bpy.data.objects.new(name,mesh);collection.objects.link(ob)
        return ob

assets=[]
def asset(id,label,category,width,depth,notes):
    c=bpy.data.collections.new("Surface_"+id);c.asset_mark();c.asset_data.description=notes;c.asset_data.author="Lord’s Will / original source kit";c.instance_offset=(0,0,0)
    c["asset_category"]=category;c["local_ground_origin"]="(0,0,0) footprint centre; front -Y";c["width_m"]=width;c["depth_m"]=depth
    assets.append({"name":label,"collection":c.name,"category":category,"nominal_footprint_m":[width,depth],"notes":notes,"local_origin_m":[0,0,0],"instance_offset":[0,0,0]})
    return c

W=4.
def verge_shape(x,y,kind):
    if kind=="corner":
        # distance to centerline following straight legs and quarter bend
        if y<=-1.50 and x<1.50:return abs(x)<1.35
        if x>=1.50 and y>-1.50:return abs(y)<1.35
        return .15<math.hypot(x-1.50,y+1.50)<2.85 and x<1.50 and y>-1.50
    if kind=="curb":return abs(x)<1.35
    return True

def terrain(c,kind,seed):
    rng=random.Random(seed);g=Mesh();step=.12;n=34; rng2=random.Random(seed+1)
    # Continuous local 4m slab. Exact footprint; matching end elevations.
    for j in range(n+1):
        for i in range(n+1):
            x=-2+4*i/n;y=-2+4*j/n
            taper=min(1.,(2-abs(x))/.25,(2-abs(y))/.25)
            phase=math.sin(y*2.7)*.07+math.sin(y*5.2+.65)*.04
            bend=.15*math.sin(y*1.6+.1)
            ripple=.012*(math.sin(x*5.1+y*1.7)+math.sin(x*2.3-y*4.8+.6))
            z=-.05+taper*ripple
            if kind=="ruts":
                rut=(math.exp(-((x+.72+bend)/.16)**2)+math.exp(-((x-.72+bend)/.17)**2));z-=taper*.10*rut
            elif kind in ("earth","grass"):z=-.02+taper*(.5*ripple)
            g.addv((x,y,z))
    for j in range(n):
        for i in range(n):
            p=j*(n+1)+i;poly=[p,p+1,p+n+2,p+n+1]
            mat=BLENDED_GROUND if kind in ("grass","earth","ruts","curb","corner") else MORTAR
            g.face(poly,mat)
    g.box(0,0,-.17,4,4,.065,DIRT)
    ob=g.object(c,"Continuous foundation and wear field")
    if BLENDED_GROUND in g.slots:
        colors=ob.data.color_attributes.new(name="GroundWeathering",type="FLOAT_COLOR",domain="POINT")
        for i,v in enumerate(ob.data.vertices):
            x,y,z=v.co;bend=.15*math.sin(y*1.6+.1);absx=abs(x+bend)
            edge=1.02+.14*math.sin(y*3)+.08*math.sin(x*9+y*8)
            wet=0.
            if kind=="grass":grass=1.
            elif kind in ("earth","ruts"):
                grass=smooth((absx-edge+.16)/.32)
                if kind=="ruts":wet=smooth((.22-abs(absx-.72))/.15)*(.72+.15*math.sin(y*5))
            elif kind=="curb":grass=smooth((absx-1.42+.08)/.25)*(.8+.15*math.sin(y*7))
            else:
                grass=(.68+.21*math.sin(x*5+y*6)) if not verge_shape(x,y,kind) else .13
            colors.data[i].color=(grass,wet,0,1)
    return rng

def grass_clumps(c,kind,rng):
    mesh=Mesh()
    for _ in range(230 if kind=="grass" else 140):
        x=rng.uniform(-1.87,1.87);y=rng.uniform(-1.87,1.87)
        if kind=="grass":pass
        elif kind in ("earth","ruts"):
            if abs(x+.15*math.sin(y*1.6+.1))<1.10:continue
        elif kind in ("curb","corner"):
            if verge_shape(x,y,kind):continue
        else:continue
        z=-.025
        for b in range(rng.randint(2,5)):
            a=rng.uniform(0,TAU);r=rng.uniform(.012,.036);height=rng.uniform(.035,.10)
            dx=math.cos(a)*r;dy=math.sin(a)*r
            p=[mesh.addv((x-dx,y-dy,z)),mesh.addv((x+dx,y+dy,z)),mesh.addv((x+dx*2.4,y+dy*2.4,z+height))]
            mesh.face(p,rng.choice(MOSS))
    if mesh.f:mesh.object(c,"Sparse rooted grass and verge clumps")

def cobbles(id,label,kind="cobbles",seed=12,variant=None):
    c=asset(id,label,"road",4,4,("4m modular masonry surface; "+{"cobbles":"rounded hand-laid cobbles","setts":"quarried setts and shallow stone-lined center gutter","market":"worn irregular market-square paving, eroded patch", "curb":"paved carriageway with curb and broad verge", "corner":"right-angle road bend from south to east; staggered cobbles and edge blocks"}[kind]))
    rng=terrain(c,kind,seed);m=Mesh()
    if kind=="setts":dx=.26;dy=.22
    elif kind=="market":dx=.24;dy=.28
    else:dx=.215;dy=.24
    nx=math.floor(4/dx);ny=math.floor(4/dy)
    heights=[rng.uniform(.75,1.26) for _ in range(ny)];heights=[h*4/sum(heights) for h in heights]
    edge_y=-2
    for j,rh in enumerate(heights):
        # Non-uniform hand-laid courses, staggered full/half stones and exact edge closure.
        widths=[rng.uniform(.72,1.34) for _ in range(nx)]
        if j%2:widths=[widths[0]*.53]+widths[1:]+[widths[0]*.47]
        widths=[v*4/sum(widths) for v in widths];edge_x=-2
        for rw in widths:
            x=edge_x+rw*.5+rng.uniform(-.032,.032)*rw;y=edge_y+rh*.5+rng.uniform(-.033,.033)*rh
            edge_x+=rw
            if not verge_shape(x,y,kind):continue
            if kind=="market":
                patch=((x-.55)/.7)**2+((y+.62)/.54)**2
                if (patch<1.15 and rng.random()<.43) or rng.random()<.019:continue
            z=-.048;h=rng.uniform(.034,.068);shape="round" if kind!="setts" and kind!="market" else "sett"
            if kind=="setts" and abs(x)<.31:h=rng.uniform(.017,.029)
            if kind=="market" and abs(y+.2)<.3:h*=.66
            rx=min(rw*rng.uniform(.48,.50),1.999-abs(x));ry=min(rh*rng.uniform(.47,.50),1.999-abs(y))
            angle=rng.uniform(-.05,.05) if shape=="sett" else rng.uniform(-.13,.13)
            if max(abs(x)+rx,abs(y)+ry)>1.94:angle=0
            m.stone(x,y,rx,ry,z,h,rng.choices(STONES,[1,4,2,6,2,1])[0],rng,shape,angle)
        edge_y+=rh
    m.object(c,"Individual crowned paving stones")
    curb=Mesh()
    if kind=="setts":
        for side in (-1,1):
            for j in range(16):
                y=-2+(j+.5)*.25;curb.stone(side*.37,y,.074,.12,-.045,.055,rng.choice(STONES[3:]),rng,"sett")
    if kind=="curb":
        for side in (-1,1):
            for j in range(13):
                y=-2+(j+.5)*4/13;curb.stone(side*1.38,y,.105,.147,-.045,.13,rng.choice(STONES[1:]),rng,"sett")
    if kind=="corner":
        # clear outside contour with short stones aligned to boundary
        for j in range(2):
            y=-2+(j+.5)*.25
            x=1.50+(j+.5)*.25
            for side in (-1,1):
                curb.stone(side*1.38,y,.105,.12,-.045,.105,rng.choice(STONES),rng,"sett")
                curb.stone(x,side*1.38,.12,.105,-.045,.105,rng.choice(STONES),rng,"sett")
        for j in range(15):
            a=PI-(j+.5)*PI/30;r=2.88
            x=1.50+r*math.cos(a);y=-1.50+r*math.sin(a)
            if -1.87<x<1.87 and -1.87<y<1.87:
                curb.stone(x,y,.10,.138,-.045,.10,rng.choice(STONES),rng,"sett",a+PI/2)
    if curb.f:curb.object(c,"Raised border and gutter lining")
    if kind in ("curb","corner"):grass_clumps(c,kind,rng)
    return c

def rural(id,label,kind,seed):
    c=asset(id,label,"road",4,4,("Rural 4m wet double cart rut, embedded stones and verge" if kind=="ruts" else "4m native rural packed earth lane" if kind=="earth" else "4m village green with sparse blades and patchy worn turf"))
    rng=terrain(c,kind,seed);m=Mesh()
    for _ in range(48 if kind!="grass" else 25):
        x=rng.uniform(-1.9,1.9);y=rng.uniform(-1.9,1.9)
        if kind!="grass" and abs(x)>.94 and rng.random()<.66:continue
        rx=rng.uniform(.025,.075);ry=rng.uniform(.027,.064)
        mat=rng.choice(STONES);m.stone(x,y,rx,ry,-.037,rng.uniform(.025,.050),mat,rng)
    if m.f:m.object(c,"Embedded gravel")
    if kind=="ruts":
        puddles=Mesh()
        for side in [-1,1]:
            for y in [-1.2,.43,1.52]:
                x=side*.72-.15*math.sin(y*1.6+.1);z=-.091
                points=[puddles.addv((x+math.cos(a*TAU/14)*rng.uniform(.095,.13),y+math.sin(a*TAU/14)*rng.uniform(.20,.39),z)) for a in range(14)]
                puddles.face(points,PUDDLE)
        puddles.object(c,"Irregular standing water in rut depressions")
    grass_clumps(c,kind,rng)
    return c

road_assets=[
 cobbles("CobbledStreet","Rounded cobbled street",seed=31),
 cobbles("StoneSettsDrain","Setts with central drain","setts",seed=32),
 cobbles("WornMarketPaving","Worn market paving","market",seed=33),
 cobbles("CurbAndVerge","Raised curb and verge","curb",seed=34),
 cobbles("Corner90","South-to-east road bend","corner",seed=35),
 rural("EarthLane","Rural beaten earth lane","earth",37),
 rural("CartRuts","Muddy cart ruts","ruts",38),
 rural("VillageGreen","Village green","grass",39),
]

def wall_stone(builder,rng,cx,z,w,h,depth,mat,y=0):
    # Irregular broad masonry face with hand-chipped bevel, true front/back relief.
    # Mesh.stone uses XY plane and +Z; remap its axes to XZ and -Y.
    start=len(builder.v);builder.stone(cx,z,w*.5,h*.5,-depth*.5,depth,mat,rng,"sett",0)
    for i in range(start,len(builder.v)):
        x,zz,yy=builder.v[i];builder.v[i]=(x,y-yy,zz)

def masonry(id,label,kind,seed):
    rng=random.Random(seed);c=asset(id,label,"wall",3.2,.42,"Freestanding 3.2m modular "+kind+" wall; full relief on both sides, ground anchored.")
    base=Mesh();base.box(0,0,0,3.2,.43 if kind=="brick" else .40,2.1,MORTAR);base.object(c,"Continuous mortar core","wall")
    b=Mesh()
    if kind=="brick":rh=.15;rw=.31;rows=14
    elif kind=="ashlar":rh=.35;rw=.53;rows=6
    else:rh=.30;rw=.42;rows=7
    rh=2.1/rows
    for j in range(rows):
        shift=.5*rw*(j%2);x=-1.60
        while x<1.599:
            w=min((rw-shift if x==-1.60 and shift else rw)* (rng.uniform(.78,1.23) if kind=="rubble" else 1),1.6-x)
            if w<.04:break
            mat=rng.choice(BRICKS if kind=="brick" else STONES)
            cx=x+w/2;z=(j+.5)*rh
            # relief blocks centered through wall, varying depth for real shading
            wall_stone(b,rng,cx,z,max(.025,w-.013),rh-.013,(rng.uniform(.446,.475) if kind=="brick" else rng.uniform(.44,.49)),mat)
            x+=w
    b.object(c,"Hand-laid masonry courses","wall")
    if kind!="brick":
        cap=Mesh()
        for i in range(7):
            cap.box(-1.6+(i+.5)*3.2/7,0,2.08,3.2/7-.014,.48,.12,STONES[i%len(STONES)])
        cap.object(c,"Weathered capstones","wall")
    return c

stone=masonry("RubbleWall","Rubble stone wall","rubble",60)
ashlar=masonry("AshlarWall","Dressed ashlar wall","ashlar",61)
brick=masonry("FiredBrickWall","Fired brick wall","brick",62)

def plaster_wall():
    c=asset("LimePlasterWall","Weathered lime plaster","wall",3.2,.23,"Rough limewashed wall with a recessed exposed-brick repair scar and grounded oak edges.")
    m=Mesh();m.box(0,0,0,3.2,.20,2.1,LIME);m.object(c,"Plaster exterior","wall")
    # Broken plaster area approximated by a shallow irregular inset decal mesh
    # using the packed fired-brick map; no black outlines.
    mesh=Mesh(); poly=[(-.95,-.108,.12),(-.36,-.108,.16),(-.17,-.108,.42),(-.32,-.108,.67),(-.71,-.108,.54),(-1.13,-.108,.31)]
    indices=[mesh.addv(v) for v in poly];mesh.face(indices,BRICKMAP);mesh.object(c,"Exposed brick under flaked plaster","wall",1.3)
    b=Mesh()
    for x in (-1.53,1.53):b.box(x,0,0,.13,.26,2.1,OAK)
    b.box(0,0,0,3.2,.30,.15,STONES[1]);b.object(c,"Oak margins and stone plinth","wall")
    return c

def board_wall():
    c=asset("OakBoardWall","Weathered timber boards","wall",3.2,.24,"Overlapping rough hewn oak boards, uneven edges and pegged support rails; front and reverse.")
    rng=random.Random(67);m=Mesh()
    # distinct boards rather than repeated decal-only panel
    for i in range(14):
        h=rng.uniform(2.03,2.14);x=-1.6+(i+.5)*3.2/14
        m.box(x,rng.uniform(-.017,.017),0,3.2/14-.012,.16,h,OAK)
    for z in (.12,1.79):
        m.box(0,.1,z,3.2,.12,.13,OAK)
    for x in (-1.5,1.5):m.box(x,.13,0,.13,.14,2.12,OAK)
    m.object(c,"Uneven boards and structural rails","wall",1.2)
    return c

def thatch_panel():
    c=asset("ThatchRoofPanel","Bundled thatch roof panel","wall",3.2,1.55,"Overlapping bundled reeds forming a 45-degree roof slope, 3.2m of eaves; coarse irregular weathered ends.")
    rng=random.Random(69);m=Mesh()
    # Local base/front ledge is ground level; roof mockup is a material swatch,
    # roof pitch and eave profile carry real 3D geometry.
    straw_mats=[rocky("Thatch | reeds %s"%i,col,tuple(min(255,v+12) for v in col),30,.008) for i,col in enumerate([(99,83,42),(118,103,54),(133,114,58),(108,94,45)])]
    for row in range(7):
        y=-.77+row*.23;z=row*.23
        # A continuous overlapping bundle skirt, irregular lower eave.
        edge=[]
        for i in range(81):
            x=-1.60+i*.04;jit=rng.uniform(-.027,.027)
            edge.append((x,jit))
        rings=[]
        for t,thick in [(-.16,.025),(-.12,.071),(.035,.095),(.15,.024)]:
            rings.append([m.addv((x,y+t+(jit if t<0 else 0),z+t+thick+jit*.40)) for x,jit in edge])
        for a,b in zip(rings,rings[1:]):
            for i in range(80):m.face([a[i],a[i+1],b[i+1],b[i]],THATCH)
        for i in range(150):
            x=rng.uniform(-1.58,1.58);w=rng.uniform(.007,.017);p=rng.uniform(-.16,-.11);q=rng.uniform(.05,.14);cross=rng.uniform(-.019,.019)
            y0=y+p;z0=z+p+.073; y1=y+q;z1=z+q+.050
            pts=[m.addv((x-w/2,y0,z0)),m.addv((x+w/2,y0,z0)),m.addv((x+cross+w*.26,y1,z1)),m.addv((x+cross-w*.26,y1,z1))]
            m.face(pts,rng.choice(straw_mats))
    m.v=[(x,y,z+.17) for x,y,z in m.v]
    m.object(c,"Continuous overlapping reed sheaves and straw strands","xy",1.3)
    return c

wall_assets=[stone,ashlar,brick,plaster_wall(),board_wall(),thatch_panel()]

# A shared surface library board is a separate appendable collection:
# packed material specimens on local 1m planes; does not drive geometry.
def swatch(id,label,mat):
    c=asset(id,label,"swatch",1,1,"One metre source-texture material swatch; packed color, roughness and height maps. Unlit source pigment.")
    m=Mesh();m.box(0,0,-.045,1,1,.045,mat);m.object(c,"Material swatch",meters=1.)
    return c
swatches=[swatch("Swatch_"+id,label,m) for id,label,m in [
 ("Cobbles","Round cobble texture",COBBLEMAP),("Setts","Setts texture",SETTMAP),("Rubble","Rubble texture",RUBBLEMAP),
 ("Brick","Brick texture",BRICKMAP),("Plaster","Plaster texture",LIME),("Oak","Oak texture",OAK),("Thatch","Thatch texture",THATCH),
 ("Earth","Earth texture",DIRT),("Grass","Grass texture",GRASS)]]

# Three overview scenes with references kept entirely outside asset collections.
def scene_setup(scene,label):
    scene.name=label;scene.unit_settings.system="METRIC";scene.unit_settings.scale_length=1.
    scene.render.engine="CYCLES";scene.cycles.samples=24;scene.cycles.use_denoising=False
    scene.render.resolution_x=1440;scene.render.resolution_y=1000;scene.render.resolution_percentage=100
    scene.world=bpy.data.worlds.new(label+" | daylight");scene.world.use_nodes=True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value=(.35,.35,.30,1)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value=.31
    scene.view_settings.view_transform="AgX";scene.view_settings.look="AgX - Medium High Contrast"
    scene.render.image_settings.file_format="PNG"
def obj(scene,collection):
    scene.collection.children.link(collection)
def collection_instance(c,col,at):
    ob=bpy.data.objects.new(c.name+" | local instance",None);col.objects.link(ob);ob.instance_type="COLLECTION";ob.instance_collection=c;ob.location=at
    return ob
def human(col,at):
    # Meter-scale measuring figure (bounds 1.75m); not an exported asset.
    base=simple("Reference | bone grey",(150,148,125),.95)
    def sphere(name,location,scale):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=7,radius=1,location=location)
        o=bpy.context.object;o.name=name;o.scale=scale;o.data.materials.append(base)
        for cl in list(o.users_collection):cl.objects.unlink(o)
        col.objects.link(o)
        return o
    x,y,z=at
    sphere("1.75m reference | head",(x,y,z+1.63),(.10,.09,.12));sphere("1.75m reference | torso",(x,y,z+1.25),(.19,.12,.28))
    sphere("1.75m reference | hips",(x,y,z+.92),(.15,.10,.14))
    for s in (-1,1):
        sphere("1.75m reference | leg",(x+.085*s,y,z+.48),(.068,.073,.43))
        sphere("1.75m reference | foot",(x+.085*s,y-.035,z+.06),(.075,.12,.06))
        sphere("1.75m reference | arm",(x+.23*s,y,z+1.12),(.063,.067,.30))
def presentation(scene,asset_list,cols,sx,sy,angle,scale=None,humans=False):
    scene_setup(scene,scene.name);col=bpy.data.collections.new("Gallery | "+scene.name);obj(scene,col)
    rows=math.ceil(len(asset_list)/cols)
    floor_top=0 if scene.name.startswith("Wall") else (-.17 if scene.name.startswith("Road") else -.065)
    for i,c in enumerate(asset_list):
        x=(i%cols-(cols-1)/2)*sx;y=((rows-1)/2-i//cols)*sy
        collection_instance(c,col,(x,y,0))
        if humans:human(col,(x+sx*.43,y+sy*.33,floor_top))
    # mat stage overviews use a low matte colored plane rather than attached base.
    board=Mesh();board.box(0,0,floor_top-.02,cols*sx+1,rows*sy+1,.02,simple("Gallery | dark olive slate",(52,56,48),.98));board.object(col,"Presentation floor")
    target=Vector((0,0,.1 if not humans else .4));direction=Vector(angle).normalized();cam=bpy.data.cameras.new("Orthographic overview");o=bpy.data.objects.new(cam.name,cam);col.objects.link(o);o.location=target+direction*50;o.rotation_euler=(target-o.location).to_track_quat("-Z","Y").to_euler();cam.type="ORTHO";cam.ortho_scale=scale or cols*sx+1.8;scene.camera=o
    key=bpy.data.lights.new("Soft overcast sun","SUN");key.energy=2.2;key.angle=.20;k=bpy.data.objects.new(key.name,key);col.objects.link(k);k.rotation_euler=(math.radians(31),math.radians(-29),math.radians(-36))
    fill=bpy.data.lights.new("Broad soft sky fill","AREA");fill.energy=750;fill.shape="DISK";fill.size=18;f=bpy.data.objects.new(fill.name,fill);col.objects.link(f);f.location=(2,-6,9);f.rotation_euler=(Vector((0,0,0))-f.location).to_track_quat("-Z","Y").to_euler()
    return scene
main=bpy.context.scene
main.name="Road kit | Orthographic gallery"
presentation(main,road_assets,4,4.85,4.95,(.9,-6.8,10),scale=22.0,humans=True)
walls_scene=bpy.data.scenes.new("Wall kit | Orthographic gallery")
presentation(walls_scene,wall_assets,3,4.40,3.3,(3.0,-11,7),scale=14.5,humans=True)
swatch_scene=bpy.data.scenes.new("Packed material library | Orthographic gallery")
presentation(swatch_scene,swatches,3,1.45,1.45,(0,0,1),scale=6.4,humans=False)
# Top view shares exactly the same road instance scene; alternate camera.
top_cam=bpy.data.cameras.new("Top view");top=bpy.data.objects.new("Top view",top_cam);main.collection.objects.link(top);top.location=(0,0,45);top.rotation_euler=(Vector((0,0,0))-top.location).to_track_quat("-Z","Y").to_euler();top_cam.type="ORTHO";top_cam.ortho_scale=20.1
main["model_scale"]="1 BU = 1 metre; reference standing person 1.75m"
# Bounding box manifest: assets are true local coordinates, no gallery transform.
for a in assets:
    c=bpy.data.collections[a["collection"]];verts=[ob.matrix_basis@Vector(v) for ob in c.objects if ob.type=="MESH" for v in ob.bound_box]
    lo=[min(v[i] for v in verts) for i in range(3)];hi=[max(v[i] for v in verts) for i in range(3)]
    a["local_bounds_m"]=[lo,hi];a["dimensions_m"]=[hi[i]-lo[i] for i in range(3)];a["mesh_count"]=len([ob for ob in c.objects if ob.type=="MESH"])
    assert c.instance_offset.length<1e-6 and a["mesh_count"]>0
manifest={"kit":"Medieval settlement surfaces","scale":"1 Blender unit = 1 metre","z_up":True,"front":"-Y","source":"build_surfaces.py and make_textures.py","reference_human_height_m":1.75,"textures":{"path":"textures/","resolution":384,"channels":["color","roughness","height"],"packed":True,"periodic":True},"assets":assets,"collections":{a["collection"]:a for a in assets},"references":["https://her.northamptonshire.gov.uk/Source/SNN116794","https://libraetd.lib.virginia.edu/public_view/mg74qm37v","https://www.english-heritage.org.uk/visit/places/wharram-percy-deserted-medieval-village/history/description","https://www.wealddown.co.uk/buildings/medieval-building-hangleton/"]}
(HERE/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
# Save using source-local paths. Gallery scene is the entry point; all source collections are marked assets.
bpy.context.window.scene=main
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/"Settlement Surfaces.blend"),compress=True)
if "--" in sys.argv and len(sys.argv)>sys.argv.index("--")+1:
    out=Path(sys.argv[sys.argv.index("--")+1]);out.mkdir(parents=True,exist_ok=True)
    for scene,filename in [(main,"roads-perspective"),(walls_scene,"wall-swatches"),(swatch_scene,"material-swatches")]:
        bpy.context.window.scene=scene;scene.render.filepath=str(out/(filename+".png"));bpy.ops.render.render(write_still=True,scene=scene.name)
    prior=main.camera;main.camera=top;bpy.context.window.scene=main;main.render.filepath=str(out/"roads-top.png");bpy.ops.render.render(write_still=True,scene=main.name);main.camera=prior
print("Built",len(assets),"local Blender assets")
