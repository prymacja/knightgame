"""Editable medieval rural asset collection, metric 1 BU/m. Run Blender -b -t 2 --python build.py -- [--preview /tmp/village]."""
from pathlib import Path
import math, json, random, sys
import bpy, bmesh
from mathutils import Vector

OUT=Path(__file__).resolve().parent
ARG=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
PREVIEW=Path(ARG[ARG.index('--preview')+1]) if '--preview' in ARG else None
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
for c in list(bpy.data.collections):
    if c.name!='Collection': bpy.data.collections.remove(c)
for m in list(bpy.data.materials): bpy.data.materials.remove(m)
root=bpy.context.scene.collection
bpy.context.scene.unit_settings.system='METRIC'; bpy.context.scene.unit_settings.scale_length=1

# Material swatches, values specified in sRGB for natural, muted pigment.
# Subtle procedural weathering is local-coordinate, so assets may be instanced.
PALETTE={
 'oak':('#66513A','#433627',1.8), 'oak_light':('#86704C','#685135',2.2), 'oak_dark':('#483A2C','#332C22',2.1),
 'wood_silver':('#767568','#4F5145',2.6), 'wood_plank':('#756044','#534737',2.1),
 'daub':('#B1A27C','#807456',1.7), 'daub_dirty':('#958661','#726547',1.7), 'daub_light':('#C1B18B','#95835D',1.7),
 'stone':('#818075','#5A594E',3.3), 'stone_light':('#959286','#68675E',3.3), 'stone_dark':('#626556','#4C4F43',3.3),
 'mortar':('#5C5847','#433E34',2.8), 'thatch':('#8C8050','#6C633C',3.8), 'thatch_dark':('#766E42','#595733',4.8), 'thatch_light':('#A7985D','#857842',4.2),
 'shingle':('#77705B','#514F42',4), 'shingle_dark':('#5C5D4C','#42453A',4), 'shingle_light':('#8C8162','#6D6650',4),
 'tile':('#825845','#634635',3.5), 'tile_dark':('#734D3E','#503B31',3.5), 'tile_light':('#98684E','#76513B',3.5),
 'shadow':('#221F19','#28251F',2), 'iron':('#45483C','#30342D',4), 'moss':('#626B43','#464F30',2.7),
 'reed':('#897A52','#564E36',3), 'smoky':('#625342','#463B2D',2.5),
 'reference':('#E2C79A','#CFB17F',2), 'floor':('#595C49','#4D5142',1),
}
def linear(hexstr):
    s=hexstr.strip('#'); v=[int(s[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(x/12.92 if x<.04045 else ((x+.055)/1.055)**2.4 for x in v)+(1,)
def material(name,a,b,scale):
    m=bpy.data.materials.new(name.replace('_',' ').title());m.diffuse_color=linear(a);m.use_nodes=True
    nt=m.node_tree; p=nt.nodes.get('Principled BSDF');p.inputs['Roughness'].default_value=.97
    tex=nt.nodes.new('ShaderNodeTexCoord');noise=nt.nodes.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=scale; noise.inputs['Detail'].default_value=2.4; noise.inputs['Roughness'].default_value=.72
    nt.links.new(tex.outputs['Object'],noise.inputs['Vector']);r=nt.nodes.new('ShaderNodeValToRGB');r.color_ramp.elements[0].position=.16;r.color_ramp.elements[0].color=linear(b);r.color_ramp.elements[1].position=.90;r.color_ramp.elements[1].color=linear(a)
    nt.links.new(noise.outputs['Fac'],r.inputs['Fac']);nt.links.new(r.outputs['Color'],p.inputs['Base Color'])
    bump=nt.nodes.new('ShaderNodeBump');bump.inputs['Strength'].default_value=.18;bump.inputs['Distance'].default_value=.025;nt.links.new(noise.outputs['Fac'],bump.inputs['Height']);nt.links.new(bump.outputs['Normal'],p.inputs['Normal'])
    return m
M={key:material(key,*val) for key,val in PALETTE.items()}
FACES=[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
class Builder:
    def __init__(self,id,title,seed,notes):
        self.id=id.replace('Rural_','Village_'); self.title=title;self.notes=notes;self.rng=random.Random(seed);self.parts={};self.coll=bpy.data.collections.new(self.id);root.children.link(self.coll)
    def add(self,part,vs,faces,mat):
        k=(part,mat);v,f=self.parts.setdefault(k,([],[]));n=len(v);v.extend([tuple(x) for x in vs]);f.extend([tuple(n+i for i in face) for face in faces])
    def box(self,part,c,d,mat):
        x,y,z=c;a,b,e=[q/2 for q in d];self.add(part,[(x+i*a,y+j*b,z+k*e) for k in (-1,1) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],FACES,mat)
    def beam(self,part,a,b,width,depth,mat):
        a,b=Vector(a),Vector(b);u=(b-a).normalized();s=u.cross(Vector((0,0,1)))
        if s.length<.00001:s=Vector((1,0,0))
        s.normalize();s*=width/2;t=u.cross(s.normalized())*depth/2
        self.add(part,[a-s-t,a+s-t,a+s+t,a-s+t,b-s-t,b+s-t,b+s+t,b-s+t],FACES,mat)
    def cylinder(self,part,a,b,r1,r2,mat,n=10,phase=0):
        a,b=Vector(a),Vector(b);u=(b-a).normalized();s=u.cross(Vector((0,0,1)))
        if s.length<.00001:s=Vector((1,0,0))
        s.normalize();t=u.cross(s);vs=[]
        for p,r in ((a,r1),(b,r2)):
            vs.extend([p+r*(s*math.cos(phase+i*math.tau/n)+t*math.sin(phase+i*math.tau/n)) for i in range(n)])
        fs=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
        self.add(part,vs,fs,mat)
    def finalize(self):
        for (part,mat),(v,f) in self.parts.items():
            mesh=bpy.data.meshes.new(f'{self.id} | {part} | {mat}');mesh.from_pydata(v,[],f);mesh.update();bm=bmesh.new();bm.from_mesh(mesh);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(mesh);bm.free();mesh.materials.append(M[mat]);ob=bpy.data.objects.new(f'{part} | {mat}',mesh);self.coll.objects.link(ob)
        self.coll.asset_mark();self.coll.asset_data.description=self.notes
        self.coll['ground_pivot']='(0,0,0)';self.coll['front']='-Y';self.coll['metres_per_unit']=1.0
        return self.coll

# Transform local facade coordinates: u along facade; n points outward; z vertical.
def face_pt(side,u,n,z,L,W):
    if side==0:return (u,-W/2-n,z)
    if side==1:return (-u,W/2+n,z)
    if side==2:return (-L/2-n,-u,z)
    return (L/2+n,u,z)
def fbox(b,part,side,u,n,z,du,dn,dz,L,W,mat):
    d=(du,dn,dz) if side<2 else (dn,du,dz)
    b.box(part,face_pt(side,u,n,z,L,W),d,mat)
def fbeam(b,part,side,u1,z1,u2,z2,width,dep,L,W,mat,n=.05):
    b.beam(part,face_pt(side,u1,n,z1,L,W),face_pt(side,u2,n,z2,L,W),width,dep,mat)

def door(x,w=.95,h=1.87,z=0):return (x-w/2,x+w/2,z,z+h,'door')
def win(x,w=.64,h=.78,z=1.14,kind='window'):return (x-w/2,x+w/2,z,z+h,kind)
def blocked(u,z,ops):return any(a-1e-5<=u<=c+1e-5 and d-1e-5<=z<=e+1e-5 for a,c,d,e,t in ops)

def wall(b,L,W,H,side,base,ops,kind='daub',frames=True):
    length=L if side<2 else W
    # Build actual aperture gaps, not just windows painted atop the walls.
    if kind=='log':
        z=base+.12
        while z<H:
            hl=.21; cuts=[-length/2,length/2]+[q for op in ops if op[2]<z+hl/2 and op[3]>z-hl/2 for q in op[:2]]
            for aa,cc in zip(sorted(set(cuts))[:-1],sorted(set(cuts))[1:]):
                if blocked((aa+cc)/2,z,ops):continue
                if cc-aa<.02:continue
                # Long faceted peeled logs with overlapping corner, alternating protrusion.
                a=aa-(.16 if abs(aa+length/2)<.01 else 0);c=cc+(.16 if abs(cc-length/2)<.01 else 0)
                b.cylinder('Stacked hewn logs',face_pt(side,a,0,z,L,W),face_pt(side,c,0,z+b.rng.uniform(-.015,.015),L,W),.125,.12,b.rng.choice(['oak_light','wood_plank','oak','wood_silver']),8,phase=.12)
                # Shadow interstice between logs.
                fbox(b,'Mud chinking',side,(aa+cc)/2,-.035,z-.111,cc-aa,.18,.035,L,W,'mortar')
            z+=.218
    else:
        cutsx=sorted(set([-length/2,length/2]+[q for a,c,_,__,___ in ops for q in [a,c]]));cutsz=sorted(set([base,H]+[q for _,__,d,e,t in ops for q in [max(base,d),min(H,e)] if base<q<H]))
        for a,c in zip(cutsx,cutsx[1:]):
            for d,e in zip(cutsz,cutsz[1:]):
                if blocked((a+c)/2,(d+e)/2,ops):continue
                fbox(b,'Wall infill',side,(a+c)/2,-.055,(d+e)/2,c-a,.15,e-d,L,W,'mortar' if kind=='stone' else 'oak_dark' if kind=='boards' else 'daub')
        if kind=='stone': stone_course(b,L,W,side,base,H,ops)
        elif kind=='boards':
            for i in range(math.ceil(length/.24)):
                x=-length/2+.12+i*.24
                if x>length/2:break
                spans=[base,H]+[q for a,c,d,e,t in ops if a-.12<x<c+.12 for q in [max(base,d),min(H,e)] if base<q<H];spans=sorted(set(spans))
                for z1,z2 in zip(spans,spans[1:]):
                    if blocked(x,(z1+z2)/2,ops):continue
                    fbox(b,'Riven vertical boards',side,x,.022,(z1+z2)/2,.23,.05,z2-z1,L,W,b.rng.choice(['wood_plank','wood_silver','oak','oak_dark']))
        else:
            # Hand-coloured infill fields with darker foot bands.
            for i in range(10):
                u=b.rng.uniform(-length/2+.2,length/2-.2);z=b.rng.uniform(base+.12,H-.2);a=b.rng.uniform(.16,.42);h=b.rng.uniform(.09,.20)
                if not any(blocked(u+sx*a/2,z+sy*h/2,ops) for sx,sy in ((-1,-1),(-1,1),(1,-1),(1,1),(0,0))):
                    fbox(b,'Repaired earth patches',side,u,.024,z,a,.012,h,L,W,b.rng.choice(['daub_dirty','daub','daub_light']))
    if frames and kind!='log':
        for z in [base+.04,H-.04]:fbeam(b,'Sill & wall plate',side,-length/2,z,length/2,z,.17,.16,L,W,'oak_dark')
        upr=[-length/2+.03,length/2-.03]+[v for op in ops for v in op[:2]]
        if kind!='stone':
            for i in range(1,math.ceil(length/1.75)):
                u=-length/2+length*i/math.ceil(length/1.75)
                if not any(a-.18<u<c+.18 for a,c,d,e,t in ops):upr.append(u)
        for u in sorted(set(upr)):
            fbeam(b,'Structural posts',side,u,base,u+.009,H,.14,.17,L,W,b.rng.choice(['oak','oak_dark']))
        # Short diagonal braces in genuinely open wall bays, not across apertures.
        if kind=='daub':
            for a,c in zip(sorted(upr),sorted(upr)[1:]):
                gap=c-a
                if gap<.7:continue
                z0=max(base+.2,H-.82); x0=a+.07; x1=a+min(.68,gap-.1)
                if not any(blocked(x0+(x1-x0)*t,z0+(H-.13-z0)*t,ops) for t in (0,.25,.5,.75,1)):
                    fbeam(b,'Curved oak knee braces',side,x0,z0,x1,H-.13,.105,.15,L,W,'oak')
    for a,c,z1,z2,t in ops: opening(b,L,W,side,a,c,z1,z2,t)

def stone_course(b,L,W,side,z0,H,ops=()):
    length=L if side<2 else W;z=z0;row=0
    while z<H-.015:
        h=min(.20+b.rng.uniform(-.025,.045),H-z);u=-length/2
        while u<length/2-.015:
            w=min(b.rng.uniform(.30,.58),length/2-u);mid=u+w/2
            if not any(a<u+w and c>u and d<z+h and e>z for a,c,d,e,t in ops):
                dpth=b.rng.uniform(.095,.146); mat=b.rng.choice(['stone','stone','stone','stone_dark','stone_light'])
                # Faceted rough ashlar with bevels; still large enough to read when reduced.
                x0=u+.012;x1=u+w-.012;y0=z+.009;y1=z+h-.01;cx=(x0+x1)/2;cz=(y0+y1)/2
                a1=min(.045,(x1-x0)*.20);a2=min(.039,(y1-y0)*.20)
                uv=[(x0+a1,y0),(x1-a1,y0),(x1,y0+a2),(x1,y1-a2),(x1-a1,y1),(x0+a1,y1),(x0,y1-a2),(x0,y0+a2)]
                vs=[face_pt(side,x,-.025 if end==0 else dpth,zz,L,W) for end in (0,1) for x,zz in uv]
                fs=[tuple(range(7,-1,-1)),tuple(range(8,16))]+[(i,(i+1)%8,(i+1)%8+8,i+8) for i in range(8)]
                b.add('Rough fieldstone courses',vs,fs,mat)
            u+=w
        z+=h;row+=1

def opening(b,L,W,side,a,c,z1,z2,t):
    mid=(a+c)/2;w=c-a;h=z2-z1;z=(z1+z2)/2
    fbox(b,'Recess',side,mid,-.075,z,w,.03,h,L,W,'shadow')
    if t in ('door','double','byre'):
        n=max(3,math.ceil(w/.21));sp=w/n
        for i in range(n):fbox(b,'Rough plank door',side,a+(i+.5)*sp,-.012,z,sp-.013,.07,h-.055,L,W,b.rng.choice(['wood_plank','oak_dark','oak','wood_silver']))
        for edge in [a,c]:fbeam(b,'Door jamb',side,edge,z1,edge,z2+.045,.12,.17,L,W,'oak_dark',.066)
        fbeam(b,'Door lintel',side,a-.08,z2,c+.08,z2,.13,.18,L,W,'oak_dark',.068)
        for zz in [z1+h*.24,z1+h*.72]:
            fbox(b,'Iron strap hinges',side,a+w*.18,.04,zz,w*.30,.028,.065,L,W,'iron')
            if t=='double':fbox(b,'Iron strap hinges',side,c-w*.18,.04,zz,w*.30,.028,.065,L,W,'iron')
        if t=='double':fbeam(b,'Meeting stile',side,mid,z1+.015,mid,z2-.015,.045,.045,L,W,'oak_dark',.035)
        if t=='byre':fbox(b,'Byre brace',side,mid,.044,z1+h*.42,w-.1,.055,.12,L,W,'oak')
        fbox(b,'Latch',side,mid+w*.25,.055,z1+min(1.05,h*.5),.09,.055,.06,L,W,'iron')
        fbox(b,'Step',side,mid,.19,max(.065,z1-.07),w+.21,.38,.13,L,W,'stone_dark')
    else:
        for e in (a,c):fbeam(b,'Window surround',side,e,z1,e,z2,.09,.13,L,W,'oak_dark',.035)
        for zz in (z1,z2):fbeam(b,'Window surround',side,a-.04,zz,c+.04,zz,.09,.13,L,W,'oak_dark',.035)
        if t=='shutter':
            for j in range(3): fbox(b,'Closed plank shutter',side,a+(j+.5)*w/3,-.005,z,w/3-.01,.064,h-.05,L,W,'wood_plank')
            fbox(b,'Shutter batten',side,mid,.043,z1+h*.28,w-.06,.04,.06,L,W,'oak_dark')
        else:
            fbeam(b,'Unglazed mullion',side,mid,z1,mid,z2,.045,.055,L,W,'oak_light',.032)
            if h>.6:fbeam(b,'Unglazed cross bar',side,a,z,c,z,.045,.055,L,W,'oak_light',.032)
            # Open wooden shutters flat against facade.
            for e in (-1,1):
                x=mid+e*(w*.72+.05)
                if t!='vent':fbox(b,'Open shutter leaves',side,x,.061,z,w*.38,.075,h-.035,L,W,'wood_plank')
        fbox(b,'Sloped sill',side,mid,.095,z1-.025,w+.16,.23,.07,L,W,'oak_light')

def foundation(b,L,W,base,ops):
    if base<=.01:return
    b.box('Foundation mortar',(0,0,base/2),(L+.08,W+.08,base),'mortar')
    for side in range(4):stone_course(b,L+.08,W+.08,side,0,base,ops[side])

def gable(b,L,W,H,R,side,kind='daub'):
    # Triangular gable faces at the short ends are true geometry.
    pts=[face_pt(side,-W/2,-.035,H,L,W),face_pt(side,W/2,-.035,H,L,W),face_pt(side,0,-.035,H+R,L,W)]
    back=[face_pt(side,-W/2,-.14,H,L,W),face_pt(side,W/2,-.14,H,L,W),face_pt(side,0,-.14,H+R,L,W)]
    b.add('Gable infill',pts+back,[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)],'oak_dark' if kind in ('boards','log') else 'daub_dirty' if kind=='daub' else 'stone')
    if kind in ('boards','log'):
        for i in range(math.ceil(W/.25)):
            u=-W/2+.125+i*.25
            if abs(u)>=W/2:continue
            top=H+R*(1-abs(u)/(W/2))-.065
            if top>H+.07:fbox(b,'Gable boardwork',side,u,.026,(H+top)/2,.225,.053,top-H,L,W,b.rng.choice(['wood_plank','oak_dark','wood_silver']))
    else:
        for u in [-W*.25,0,W*.25]:
            top=H+R*(1-abs(u)/(W/2))-.085
            fbeam(b,'Gable king and queen posts',side,u,H,u,top,.11,.14,L,W,'oak_dark')
    for s in (-1,1):fbeam(b,'Gable rafter',side,s*W/2,H,0,H+R,.145,.16,L,W,'oak_dark',.028)
    # Narrow smoke ventilation beneath ridge, no modern glass.
    fbox(b,'Gable smoke vent',side,0,.065,H+R*.67,.28,.05,.30,L,W,'shadow')
    for s in (-1,1):fbox(b,'Vent slats',side,s*.07,.106,H+R*.67,.035,.035,.29,L,W,'oak_light')

def roof(b,L,W,H,R,kind='thatch',over=.41,offset_x=0,offset_y=0):
    # The eave continues below the true wall plate; ridge rises gently irregular.
    # Shingle/thatch geometry contains laid overlapping strips instead of a painted triangle.
    width=W/2+over;length=L+2*over;hs=H+.20-over*R/(W/2);rise=H+.20+R-hs
    colors={'thatch':['thatch','thatch','thatch_light','thatch_dark'],'shingle':['shingle','shingle','shingle_dark','shingle_light'],'tile':['tile','tile','tile_dark','tile_light']}[kind]
    def pt(x,t,s,raise_=0):
        arch=.10*math.sin(math.pi*t) if kind=='thatch' else .045*math.sin(math.pi*t)
        ridge=.045*math.cos(x*math.pi/max(.1,L)) if kind=='thatch' else .02*math.cos(x*math.pi/max(.1,L))
        return (x+offset_x,offset_y+s*width*(1-t),hs+rise*t+arch+ridge+raise_)
    for side in (-1,1):
        # Solid continuous slightly faceted roof beneath its surface course pieces.
        for i in range(10):
            a=i/10;c=(i+1)/10
            vs=[pt(x,t,side,z) for z in (-.14,0) for x,t in [(-length/2,a),(length/2,a),(length/2,c),(-length/2,c)]]
            b.add('Continuous roof undercourse',vs,FACES,colors[0])
        if kind=='thatch':
            # Distinct thatch, not slate tiles: closely packed longitudinal
            # reed bundles run continuously from the ragged eave to the ridge.
            # Their raised crowns and narrow shaded seams survive downsampling.
            n=math.ceil(length/.105);step=length/n;sections=17
            offsets=[b.rng.uniform(-.026,.026) for _ in range(n+1)]
            offsets[0]=offsets[-1]=0
            for j in range(n):
                x0=-length/2+j*step+offsets[j];x1=-length/2+(j+1)*step+offsets[j+1]
                mid=(x0+x1)/2;variation=b.rng.uniform(-.012,.018);eave=b.rng.uniform(-.032,.011)
                mat=b.rng.choices(colors,weights=[9,9,1,1])[0]
                vs=[]
                # Width crown tapers toward the ridge; each strip is connected.
                for i in range(sections+1):
                    t=i/sections
                    tt=t+eave*(1-t)**3
                    lift=.095+.057*math.sin(math.pi*t)+variation*(1-t)+.015*math.sin(t*9.5+mid*3.)+.014*math.cos(mid*4.9-t*8.)
                    wander=.009*math.sin(t*5+mid*2)*math.sin(math.pi*t)
                    vs.extend([pt(x0+wander,tt,side,lift-.0045),pt(mid+wander,tt,side,lift),pt(x1+wander,tt,side,lift-.0045)])
                faces=[]
                for i in range(sections):
                    for k in range(2):faces.append((i*3+k,i*3+k+1,(i+1)*3+k+1,(i+1)*3+k))
                # End caps join the continuous base, avoiding detached reed tips.
                vs+= [pt(x0,eave,side,-.13),pt(x1,eave,side,-.13)]
                faces += [(0,1,3*(sections+1)),(1,2,3*(sections+1)+1,3*(sections+1))]
                b.add('Longitudinal reed bundles',vs,faces,mat)
                # Short coarse aligned weathered fragments subtly interrupt the
                # bundles. Keep their height near the crown, not suspended.
                if j%3==0:
                    t0=b.rng.uniform(.035,.68);t1=min(.98,t0+b.rng.uniform(.08,.22))
                    for k in (-1,1):
                        u=mid+k*.018
                        def reed_z(t):return .10+.057*math.sin(math.pi*t)+variation*(1-t)+.015*math.sin(t*9.5+mid*3.)+.014*math.cos(mid*4.9-t*8.)
                        b.beam('Short weathered straw',pt(u,t0,side,reed_z(t0)),pt(u,t1,side,reed_z(t1)),.012,.008,'reed')
            # Ridge cord is made of the underlying reed material, not roof tiles.
        else:
            slope=math.hypot(width,rise); row_step=.27 if kind=='thatch' else .24
            rows=math.ceil(slope/row_step);n=math.ceil(length/(.38 if kind=='thatch' else .26));step=length/n
            for row in range(rows):
                t0=row/rows; t1=min(1.,(row+1.22)/rows)
                start=-length/2+(-.5*step if row%2 else 0)
                for j in range(n+1):
                    x0=max(-length/2,start+j*step);x1=min(length/2,start+(j+1)*step)
                    if x1-x0<.04:continue
                    t=t0+((b.rng.uniform(-.016,.005) if row==0 else b.rng.uniform(-.003,.003)) if kind=='thatch' else b.rng.uniform(-.003,.002))
                    xx0=x0+.003;xx1=x1-.003
                    p0=pt(xx0,t,side,.065 if kind=='thatch' else .027);p1=pt(xx1,t,side,.055 if kind=='thatch' else .025);p2=pt(xx1,t1,side,.018);p3=pt(xx0,t1,side,.018)
                    thick=.075 if kind=='thatch' else .035
                    vs=[(p[0],p[1],p[2]-thick) for p in (p0,p1,p2,p3)]+[p0,p1,p2,p3]
                    b.add('Overlapping '+kind+' courses',vs,FACES,b.rng.choice(colors))
        # Under-eave beam and exposed rafter ends.
        b.beam('Eave timber',pt(-length/2,0,side,-.16),pt(length/2,0,side,-.16),.14,.16,'oak_dark')
        for i in range(math.ceil(L/.65)+1):
            x=-L/2+min(i*.65,L);b.beam('Exposed rafter tips',pt(x,0,side,-.12),pt(x,.22,side,-.205),.12,.13,'oak')
        for x in (-length/2,length/2):b.beam('Verge/bargeboard',pt(x,0,side,-.075),pt(x,1,side,-.07),.13,.14,'oak_dark')
    for i in range(math.ceil(length/.39)):
        a=-length/2+i*.39;c=min(length/2,a+.415);pa=pt(a,1,1,.095);pb=pt(c,1,1,.095)
        b.cylinder('Ridge binding',pa,pb,.13 if kind=='thatch' else .085,.125 if kind=='thatch' else .08,b.rng.choice(colors),8)
    if kind=='thatch':
        for x in (-length/2+.24,0,length/2-.24):
            b.beam('Ridge hazel peg',(x+offset_x,offset_y-.145,H+R+.21),(x+offset_x,offset_y+.16,H+R+.35),.049,.045,'oak_dark')

def house(b,L,W,H,R,base,kind,roof_kind,ops):
    foundation(b,L,W,base,ops)
    for side in range(4):wall(b,L,W,H,side,base,ops[side],kind,frames=kind!='stone')
    for side in (2,3):gable(b,L,W,H,R,side,kind)
    roof(b,L,W,H,R,roof_kind)

def lean_to(b,L,ystart,H,ground=0):
    # Timber extension sharing a host wall. Sloped shed roof and three actual posts.
    depth=1.35; y=ystart+depth
    for x in (-L/2,0,L/2):b.beam('Lean-to posts',(x,y,ground+.12),(x,y,H-.58),.14,.14,'oak_dark')
    b.beam('Lean-to plate',(-L/2-.14,y,H-.55),(L/2+.14,y,H-.55),.15,.16,'oak')
    for i in range(math.ceil(L/.3)+1):
        x=-L/2-.15+i*.3
        b.beam('Lean-to roof boards',(x,ystart-.08,H+.02),(x,y+.22,H-.62),.29,.085,b.rng.choice(['shingle','shingle_dark','wood_silver']))
    for s in (-1,1):b.beam('Lean-to braces',(s*L/2,y,H-1.10),(s*(L/2-.55),y,H-.59),.095,.10,'oak')

def model_set():
    B=[]
    b=Builder('Rural_Cot_Daub','Daub cot',175,'One-room cottar house, rough 5.2 × 3.7 m wattle-and-daub walls, low fieldstone sill and layered steep thatch.');L,W,H,R=5.2,3.7,2.38,1.95
    house(b,L,W,H,R,.24,'daub','thatch',[[door(-.78,.85,1.82),win(1.05,.51,.60,1.14,'shutter')],[win(-.32,.46,.54,1.24,'vent')],[],[win(.24,.39,.45,1.37,'vent')]]);B.append(b)
    b=Builder('Rural_Log_Cottage','Log cottage',186,'Central/Eastern European notched horizontal log cottage with wooden shingle roof and small shuttered windows.');L,W,H,R=6.0,4.0,2.58,2.25
    house(b,L,W,H,R,.27,'log','shingle',[[door(.46,.93,1.90),win(-1.38,.73,.77,1.09,'shutter')],[win(.95,.48,.55,1.27,'shutter')],[win(-.62,.49,.59,1.24,'vent')],[]]);B.append(b)
    b=Builder('Rural_Stone_Longhouse','Stone longhouse',198,'Low elongated rubble longhouse with separate human and livestock entrances, thatched roof and small side shelter.');L,W,H,R=10.4,4.6,2.45,2.05
    house(b,L,W,H,R,.15,'stone','thatch',[[door(-2.70,.96,1.88),win(-.68,.67,.67,1.18),door(2.42,1.28,1.79),win(3.94,.39,.45,1.45,'vent')],[win(-2.70,.58,.57,1.37,'vent'),win(1.31,.51,.50,1.37,'vent')],[win(.6,.58,.57,1.3,'vent')],[]]);lean_to(b,3.1,W/2,2.09);B.append(b)
    b=Builder('Rural_Hall_Farmhouse','Hall farmhouse',210,'Prosperous rural timber hall with higher end chambers, projecting jetty, peg-tiled roof, solid threshold and shutters.');L,W,H,R=9.0,5.25,4.16,2.65
    house(b,L,W,H,R,.42,'daub','tile',[[door(-.6,1.05,2.00),win(-2.63,.88,.90,1.21),win(2.71,1.0,.95,1.14),win(-3.28,.88,.86,2.85),win(2.85,1.0,.93,2.85)],[door(.85,.89,1.87),win(-2.0,.7,.7,1.33,'shutter'),win(2.7,.67,.78,2.84),win(-2.3,.65,.76,2.82,'shutter')],[win(-.40,.73,.78,1.25),win(.60,.82,.89,2.72)],[win(.12,.75,.80,1.17),win(-.5,.71,.83,2.87)]])
    # Upper end bay jetties: extended horizontal beam plus quarter-length timber facade
    for cx in (-3.15,3.15):
        jet=2.36;z=2.49; y=-W/2-.26
        # True projecting chamber wall, apertured separately from recessed hall.
        projection=Builder('temp','temp',int(100+cx*10),'temporary chamber')
        wall(projection,jet,0,H-.34,0,z+.18,[win(0,.88,.86,2.85)],'daub')
        for (part,mat),(verts,faces) in projection.parts.items():
            b.add('Jettied chamber '+part,[(x+cx,yy+y,zz) for x,yy,zz in verts],faces,mat)
        bpy.data.collections.remove(projection.coll)
        for sx in (-1,1):
            b.box('Chamber return wall',(cx+sx*jet/2,-W/2-.13,(H-.34+z+.18)/2),(.105,.29,H-.34-z-.18),'daub')
            b.beam('Jetty corner post',(cx+sx*jet/2,y,z+.13),(cx+sx*jet/2,y,H-.34),.14,.14,'oak_dark')
        b.box('Jetty sill',(cx,y,z),(jet,.48,.21),'oak_dark')
        b.box('Chamber overhang infill',(cx,y+.07,z+.13),(jet,.35,.075),'daub_dirty')
        for i in range(5):
            x=cx-jet/2+.14+i*.52;b.beam('Exposed joist ends',(x,-W/2+.17,z),(x,-W/2-.53,z),.135,.145,'oak_light')
        for x in (cx-jet*.42,cx+jet*.42):b.beam('Jetty brackets',(x,-W/2-.035,z-.51),(x,-W/2-.48,z-.07),.16,.16,'oak_dark')
    # Smoke vent and stone chimney chosen for wealthy later-period household.
    x=-1.85;y=W*.10;z=H+R-.60
    b.box('Smoke stack',(x,y,z+.58),(.65,.59,1.16),'stone_dark'); b.box('Chimney shoulders',(x,y,z+1.145),(.77,.70,.16),'stone_light'); b.box('Chimney throat',(x,y,z+1.233),(.43,.38,.02),'shadow')
    B.append(b)
    b=Builder('Rural_Threshing_Barn','Threshing barn',222,'Large timber-framed threshing barn, weatherboarded, tall double plank doors and steep shingle roof.');L,W,H,R=10.,6.0,3.50,3.06
    house(b,L,W,H,R,.32,'boards','shingle',[[(-1.425,1.425,0,3.04,'double'),win(-3.5,.38,.52,2.26,'vent'),win(3.48,.38,.52,2.26,'vent')],[(-1.10,1.60,0,2.94,'double'),win(-3.5,.38,.52,2.36,'vent')],[win(-1.1,.38,.45,2.37,'vent')],[win(.85,.38,.45,2.37,'vent')]])
    # Barn doors divided into two leaves and strong external diagonal braces.
    for side,center in [(0,0),(1,.25)]:
        for s in (-1,1):
            fbeam(b,'Thresher door braces',side,center+s*.11,.40,center+s*1.28,2.83,.14,.12,L,W,'oak_dark',.095)
        fbeam(b,'Barn door mid rail',side,center-1.36,1.56,center+1.36,1.56,.14,.12,L,W,'oak_dark',.095)
    B.append(b)
    b=Builder('Rural_Raised_Granary','Raised granary',235,'Small elevated ventilated grain store with stone footings, heavy sill and removable timber steps.');L,W,H,R=3.65,3.12,2.92,1.52
    for x in (-1.35,1.35):
        for y in (-1.06,1.06):
            b.cylinder('Staddle stones',(x,y,.025),(x,y,.39),.28,.18,'stone_dark',8);b.cylinder('Overhanging capstone',(x,y,.39),(x,y,.51),.31,.27,'stone',10);b.box('Staddle timber post',(x,y,.70),(.245,.23,.47),'oak_dark')
    b.box('Raised plank floor',(0,0,.92),(L+.10,W+.10,.20),'oak_dark')
    for side in range(4):wall(b,L,W,H,side,1.02,[[door(0,.82,1.67,1.02)],[],[win(.30,.40,.45,2.19,'vent')],[win(-.30,.40,.45,2.19,'vent')]][side],'boards')
    for s in (2,3):gable(b,L,W,H,R,s,'boards')
    roof(b,L,W,H,R,'shingle',.27)
    for x in (-.36,.36):b.beam('Removable access steps',(x,-W/2-1.19,.04),(x,-W/2-.07,.99),.10,.12,'oak_dark')
    for i in range(5):
        t=(i+1)/5;b.box('Step treads',(0,-W/2-1.19+1.10*t,.055+.93*t),(.82,.20,.085),'wood_plank')
    B.append(b)
    b=Builder('Rural_Sheepcote','Sheepcote / byre',247,'Low agricultural shelter with broad cattle opening, timber weatherboarding, low stone wall and single-sided extension.');L,W,H,R=6.7,3.75,2.18,1.56
    house(b,L,W,H,R,.37,'boards','thatch',[[door(-1.63,1.45,1.80),door(1.38,1.25,1.77),win(0,.45,.43,1.36,'vent')],[win(-1.7,.44,.47,1.31,'vent'),win(1.4,.4,.45,1.35,'vent')],[],[]]);lean_to(b,2.6,W/2,1.97);B.append(b)
    return B

def bounds(coll):
    p=[ob.matrix_world @ Vector(v) for ob in coll.objects if ob.type=='MESH' for v in ob.bound_box]
    return [min(v[i] for v in p) for i in range(3)],[max(v[i] for v in p) for i in range(3)]

models=model_set();manifest=[]
for model in models:
    c=model.finalize();a,z=bounds(c);dims=[round(z[i]-a[i],4) for i in range(3)]
    manifest.append(dict(name=model.title,collection=c.name,dimensions_m=dims,local_bounds_min=[round(x,4) for x in a],local_bounds_max=[round(x,4) for x in z],ground_pivot_m=[0,0,0],front='-Y',instance_offset=[0,0,0],notes=model.notes,mesh_objects=len(c.objects)))
    # Separate local geometry, not placed at world-space gallery positions. Unlink
    # the source collections and show editable collection instances for browsing.
    root.children.unlink(c);c.use_fake_user=True
# Preview collection instances are the only objects in the scene. The native source
# collections above remain independently editable/appendable in the Blender asset browser.
gallery=bpy.data.collections.new('Village asset gallery (instances)');root.children.link(gallery)
gallery_offsets=[(-14,-10),(0,-10),(14,-10),(-13,10),(0,10),(13,10),(24,10)]
instances=[]
for model,offset in zip(models,gallery_offsets):
    ob=bpy.data.objects.new(model.title,None);ob.instance_type='COLLECTION';ob.instance_collection=model.coll;ob.location=(*offset,0);gallery.objects.link(ob);instances.append(ob)
# Human scale standee, separate preview collection. The head top is 1.75 m.
h=bpy.data.collections.new('Scale reference (preview only)');root.children.link(h)
ref=Builder('Scale_Reference','Scale reference',1,'Height 1.75 m')
# Faceted sensible human silhouette with small articulated limbs; not a new game character.
ref.cylinder('Head',(0,0,1.49),(0,0,1.72),.102,.085,'reference',10)
ref.cylinder('Crown',(0,0,1.70),(0,0,1.75),.085,.024,'reference',10)
ref.cylinder('Neck',(0,0,1.35),(0,0,1.49),.058,.064,'reference',8)
ref.cylinder('Torso',(0,0,.92),(0,0,1.41),.15,.202,'reference',8)
for s in (-1,1):
    ref.cylinder('Upper arm',(s*.20,0,1.35),(s*.25,0,1.09),.065,.054,'reference',8)
    ref.cylinder('Forearm',(s*.25,0,1.09),(s*.24,-.015,.85),.054,.043,'reference',8)
    ref.cylinder('Hand',(s*.24,-.015,.86),(s*.24,-.015,.78),.045,.040,'reference',8)
    ref.cylinder('Thigh',(s*.083,0,.96),(s*.089,0,.53),.086,.066,'reference',8)
    ref.cylinder('Lower leg',(s*.089,0,.53),(s*.09,0,.09),.066,.044,'reference',8)
    ref.box('Foot',(s*.09,-.07,.05),(.12,.25,.10),'reference')
ref.finalize();root.children.unlink(ref.coll);ref.coll.use_fake_user=True;ref.coll.asset_clear()
stand=[]
for model,offset,entry in zip(models,gallery_offsets,manifest):
    ob=bpy.data.objects.new('1.75m by '+model.title,None);ob.instance_type='COLLECTION';ob.instance_collection=ref.coll;ob.location=(offset[0]+entry['dimensions_m'][0]/2+.45,offset[1]-entry['dimensions_m'][1]/2+.2,0);h.objects.link(ob);stand.append(ob)
scene=bpy.context.scene
# Set a welcoming overview in the saved file, useful for inspecting all buildings.
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_distance=49
            area.spaces.active.region_3d.view_location=(4,0,1.5)
            area.spaces.active.region_3d.view_rotation=Vector((.44,-.84,.56)).to_track_quat('Z','Y')
scene.render.engine='BLENDER_WORKBENCH';scene.display.shading.light='STUDIO';scene.display.shading.color_type='MATERIAL';scene.display.shading.show_shadows=True;scene.display.shading.show_cavity=True;scene.display.shading.cavity_type='BOTH';scene.display.shading.curvature_ridge_factor=.65;scene.display.shading.curvature_valley_factor=.75;scene.display.shading.show_object_outline=False;scene.display.shading.background_type='WORLD';scene.world.color=(.026,.028,.022)
scene.view_settings.view_transform='Standard';scene.render.resolution_percentage=100
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Village_Architecture.blend'),compress=True)
(OUT/'manifest.json').write_text(json.dumps({'format':1,'unit':'metre','up':'Z','front':'-Y','human_reference_height_m':1.75,'models':manifest},indent=2)+'\n')
print('SAVED',len(manifest),'assets', [(e['collection'],e['dimensions_m']) for e in manifest])

if PREVIEW:
    PREVIEW.mkdir(parents=True,exist_ok=True)
    # Isolated orthographic render scene at constant metric scale. The backdrop
    # and standee are preview helpers; neither part of the asset collections.
    preview=bpy.data.scenes.new('QA isolated model');preview.unit_settings.system='METRIC';preview.world=scene.world
    preview.render.engine='BLENDER_WORKBENCH';preview.display.shading.light='STUDIO';preview.display.shading.color_type='MATERIAL';preview.display.shading.show_shadows=True;preview.display.shading.show_cavity=True;preview.display.shading.cavity_type='BOTH';preview.display.shading.curvature_ridge_factor=.65;preview.display.shading.curvature_valley_factor=.75;preview.display.shading.show_object_outline=False;preview.display.shading.background_type='WORLD';preview.view_settings.view_transform='Standard';preview.render.resolution_x=720;preview.render.resolution_y=480;preview.render.resolution_percentage=100;preview.render.image_settings.file_format='PNG'
    pc=preview.collection
    # Floor is only a comparison plane, not stored in the production asset .blend.
    mesh=bpy.data.meshes.new('Comparison ground');mesh.from_pydata([(-60,-60,-.006),(60,-60,-.006),(60,60,-.006),(-60,60,-.006)],[],[(0,1,2,3)]);mesh.materials.append(M['floor']);ground=bpy.data.objects.new('Ground (preview)',mesh);pc.objects.link(ground)
    cam_data=bpy.data.cameras.new('Orthographic');cam=bpy.data.objects.new('Orthographic',cam_data);pc.objects.link(cam);preview.camera=cam;cam_data.type='ORTHO';cam_data.ortho_scale=17.4
    inst=bpy.data.objects.new('Asset (preview)',None);inst.instance_type='COLLECTION';pc.objects.link(inst)
    human=bpy.data.objects.new('1.75m figure (preview)',None);human.instance_type='COLLECTION';human.instance_collection=ref.coll;pc.objects.link(human)
    for model,rec in zip(models,manifest):
        inst.instance_collection=model.coll; human.location=(rec['dimensions_m'][0]/2+.42,-rec['dimensions_m'][1]/2+.22,0)
        for label,vec in [('front',(0.55,-1,.76)),('rear',(-.52,1,.76))]:
            target=Vector((.3,0,rec['dimensions_m'][2]*.41));cam.location=target+Vector(vec).normalized()*23;cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
            preview.render.filepath=str(PREVIEW/f'{model.id}-{label}.png');bpy.ops.render.render(write_still=True,scene=preview.name)
