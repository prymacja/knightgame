"""Vertex-painted counterpart of the red-robed caster in the painted demo."""
from pathlib import Path
src=Path(__file__).parent
exec((src/'forge.py').read_text(encoding='utf-8-sig').split('def knight():')[0])
robe=Part('Vestment')
mask=Part('Mask',(0,0,1.58))
parts=[robe,mask]
bone='b0a180'
wine='8f2431'
gold='c69551'
shadow='3b1b2b'
horn='4e3626'
# Pleated, torn cloth suspended above the ground.
for i in range(24):
    a=tau*i/24
    c=tau*(i+1)/24
    patch=[]
    for j in [i,i+1]:
        t=tau*j/24
        fold=1+.09*cos(j*pi)
        for z,r in [(.15+.13*sin(t*5)+.086*cos(3*t),.41),(.56,.39),(.96,.27),(1.39,.38),(1.52,.21)]:
            patch.append((r*cos(t)*fold,.06*(1.5-z)+r*.73*sin(t)*fold,z))
    robe.add(patch,[(j,j+1,j+6,j+5) for j in range(4)],wine if i%2 else '5d1425')
robe.orb((0,-.134,1.18),(.255,.187,.36),'756044')
for s,name in [(-1,'R'),(1,'L')]:
    for j in range(4):
        z=1.38-j*.069
        robe.rod((0,-.31,z),(.18*s,-.253,z-.08),.024,bone,.015)
    pts=[(.18*s,-.16,1.51),(.24*s,-.26,1.26),(.21*s,-.24,.94),(.32*s,-.28,.33)]
    for p,q in zip(pts,pts[1:]):
        robe.rod(p,q,.064,'782530')
        robe.rod(Vector(p)+Vector((.037*s,-.046,0)),Vector(q)+Vector((.037*s,-.046,0)),.019,gold)
    arm=Part('Sleeve'+name,(.29*s,0,1.395))
    arm.rod((.26*s,0,1.415),(.54*s,-.09,1.13),.123,wine,.18)
    arm.rod((.53*s,-.09,1.14),(.76*s,-.226,1.29),.076,bone,.048)
    arm.orb((.78*s,-.23,1.29),(.105,.074,.051),bone)
    for k in range(4):
        arm.rod((.8*s,-.16-.042*k,1.29),((.91+.045*sin(k))*s,-.19-.042*k,1.36),.022,bone,.008)
    for k in range(4):
        arm.add([(.43*s,.07,1.28),(.65*s,-.12,1.16),((.48+.071*k)*s,-.02*k,.57+.14*sin(k))],[(0,1,2)],wine if k%2 else shadow)
    parts.append(arm)
    mask.orb((s*.098,-.218,1.79),(.065,.064,.063),'e7d59a')
    # Tapered curled horns.
    def p(i):
        t=i*.36-1.6
        r=.16-i*.005
        return (s*(.258+cos(t)*r),-.1-.009*i,1.76-sin(t)*r)
    for i in range(14):mask.rod(p(i),p(i+1),.072-i*.004,horn,.068-i*.004)
    mask.rod((s*.031,-.285,1.627),(.1*s,-.368,1.47),.034,wine,.01)
mask.orb((0,-.055,1.78),(.202,.19,.207),bone)
mask.orb((0,-.195,1.65),(.132,.076,.124),'23141c')
for i in range(6):
    x=(i-2.5)*.032
    mask.rod((x,-.256,1.711),(x,-.26,1.669),.017,'edd090',.008)
def halo(i,r):
    a=tau*i/22
    return (cos(a)*r,.095,1.75+sin(a)*r)
for i in range(22):
    mask.rod(halo(i,.31),halo(i+1,.31),.022,gold)
    mask.rod(halo(i,.31),halo(i,.54 if i%2 else .46),.026,gold,.004)
objs=emit('cantor',parts)
mat=b.data.materials.new('Worn gold')
mat.use_nodes=True
mat.node_tree.links.new(mat.node_tree.nodes.new('ShaderNodeVertexColor').outputs['Color'],mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
for obj in objs:obj.data.materials.append(mat)
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(src/'Cantor.blend'))
