"""Game-scale crowned ossuary. Origin on the crypt floor below the spine."""
from pathlib import Path
src=Path(__file__).parent
# Reuse the vertex-colour mesh helpers without running the earlier scene build.
exec((src/'forge.py').read_text(encoding='utf-8-sig').split('def knight():')[0])
bone='cfb67e'
ivory='ebd098'
dark='675c47'
shadow='465243'
black='0b1214'
king=Part('Bones')
def line(points,rs,c=bone,n=7):
    for i,(a,z) in enumerate(zip(points,points[1:])):
        king.rod(a,z,rs[i],c,rs[i+1],n)
def lump(p,r,c=bone,n=8):
    king.orb(p,r,c,n,.044)
def skull(p):
    # Tilt the head onto one shoulder. A narrow, dropped jaw leaves an open mouth.
    return Vector((-14,3,146))+Matrix.Rotation(-.53,3,'Y')@Matrix.Rotation(-.49,3,'X')@Vector((p[0],p[1],p[2]*.94))
def chunk(p,dimensions,c=bone,n=10):
    start=len(king.v)
    lump(p,dimensions,c,n)
    for i in range(start,len(king.v)):king.v[i]=skull(king.v[i])
def jaw(a,z,r,q,c=bone):king.rod(skull(a),skull(z),r,c,q,7)
# Vertebrae, clavicles, sternum.
for i in range(17):
    q=i/16
    x=4*sin(q*pi)-9*q
    lump((x,9+4*sin(q*pi),7+i*7.65),(6.1,5,5),dark if i%3==0 else bone)
    king.rod((x,10,i*7.65),(x,21,i*7.65+2),3.7,shadow,1.3)
line([(-3,-8,97),(-6,-18,80),(-10,-19,54),(-15,-18,39)],[7,6,5,2],ivory)
for s in [-1,1]:
    def v(x,y,z):
        tilt=max(0,min(1,(z-12)/58))
        return (s*x+.18*(z-88)*tilt,y,z+s*x*.123*tilt)
    line([v(1,-8,96),v(15,-9,100),v(39,0,103),v(55,2,100)],[4.3,4,3.8,5],ivory)
    lump(v(34,10,87),(13,5,8),'24332c')
    for i in range(6):
        z=97-i*12.3
        w=34+15*sin(i*.48)
        rear=[v(3,9,z-10),v(w*.67,14,z-13),v(w,4,z-6)]
        line(rear,[2,2,2.1],'202b26',6)
        pts=[rear[-1],v(w+1,-7,z),v(w*.78,-16,z+3),v(w*.44,-20,z+6),v(3 if i<4 else (i-3)*9,-18,z+12-i*.64)]
        line(pts,[2.1,2.9,3.15,2.75,2.25],bone if i%3 else ivory,6)
    # Shoulder socket and exposed paired forearm bones.
    shoulder=v(56,1,96)
    elbow=v(67,-2,42)
    wrist=v(77,-16,10)
    lump(shoulder,(11,10,11),bone)
    line([shoulder,v(62,0,84),v(63,-2,57),elbow],[8,5.2,4.2,6.6])
    lump(elbow,(7,7,6),dark)
    for sign in [-1,1]:
        line([elbow,v(72+3.4*sign,-9,27),wrist],[4.3,2.55,3.7],bone if sign<0 else ivory)
    lump(wrist,(7,7,5))
    for j in range(5):
        x=77+(j-2)*7
        reach=[28,34,40,36,29][j]
        end=x+5*(j-2)-(16 if s>0 else -6)
        line([wrist,v(x,-25,7),v(end,-reach+4,5),v(end+2,-reach,2)],[3.3,2.9,2,1.2],ivory if j%2 else bone)
        lump(v(x,-25,7),(3.4,3.1,2.8))
    # Ragged strips at the shoulders.
    for j in range(3):
        x=40+j*4
        king.add([v(x,6,108),v(x+5,6,108),v(x+3,-14,101),v(x-2,-14,101),v(x-6,-23,76-j*6),v(x,-22,69-j*6)],[(0,1,2,3),(3,2,5,4)],['76202a','471720','93352a'][j])
chunk((0,3,7),(25,22,25),bone,12)
chunk((0,-7,-4),(18,16,15),bone)
chunk((0,-15,-9),(13,10,9),ivory)
for s in [-1,1]:
    chunk((s*10.4,-17.6,3),(8.2,6.9,7.8),black)
    chunk((s*16,-12,-6),(5,8,4.6),bone)
    jaw((s*3,-21,9),(s*20,-13,13),3.3,3.0,ivory)
    jaw((s*17,-9,-5),(s*12,-8,-24),2.6,3.8)
    jaw((s*12,-8,-24),(s*8,-23,-29),3.7,3.8)
    jaw((s*8,-23,-29),(0,-26,-29),4.2,4.3)
    for j in range(4):
        x=s*(1.55+j*3.1)
        jaw((x,-23+j*.5,-12),(x,-24+j*.5,-18+rand(-1,1)),1.64,1.25,ivory)
        jaw((x,-25+j*.65,-29),(x,-25+j*.65,-24-rand(0,2)),1.4,1.21,ivory)
    jaw((s*3,-25,-7),(s*.9,-22,1),2.75,.91,black)
for i in range(12):
    a=tau*i/12
    z=26+3*cos(a)
    def ring(a,z):return (19*cos(a),3+18*sin(a),z)
    jaw(ring(a,z),ring(a+tau/12,z),4,4,'aa7635')
    jaw(ring(a,z+3),ring(a+tau/12,z+3),1.25,1.25,'e5bb6f')
    if i%2==0:
        jaw(ring(a,z),(23*cos(a),3+22*sin(a),z+17),4.3,.55,'d19d50')
    chunk((21*cos(a),3+21*sin(a),z),(2.2,2.2,2.4),'623021',6)
king.v=[q/30 for q in king.v]
obs=emit('regent',[king])
m=b.data.materials.new("Ossuary");m.use_nodes=True
m.node_tree.links.new(m.node_tree.nodes.new('ShaderNodeVertexColor').outputs['Color'],m.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
obs[0].data.materials.append(m)
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(src/'Regent.blend'))
