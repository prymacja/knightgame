#!/usr/bin/env python3
"""Optional Linux Mesa/EGL headless GLSL audit of the actual prop shape include.
Run from the repository root; validates ray/volume branches, not the Godot renderer."""
import os,ctypes as C,json,re
from pathlib import Path
os.environ['EGL_PLATFORM']='surfaceless';os.environ['LIBGL_ALWAYS_SOFTWARE']='1'
E=C.CDLL('libEGL.so.1');G=C.CDLL('libGLESv2.so.2')
def bind(lib,name,result,args):
 f=getattr(lib,name);f.restype=result;f.argtypes=args;return f
P=C.c_void_p;I=C.c_int;U=C.c_uint;F=C.c_float;B=C.c_char_p
get=bind(E,'eglGetDisplay',P,[P]);init=bind(E,'eglInitialize',U,[P,C.POINTER(I),C.POINTER(I)]);choose=bind(E,'eglChooseConfig',U,[P,C.POINTER(I),C.POINTER(P),I,C.POINTER(I)]);api=bind(E,'eglBindAPI',U,[U]);surf=bind(E,'eglCreatePbufferSurface',P,[P,P,C.POINTER(I)]);ctx=bind(E,'eglCreateContext',P,[P,P,P,C.POINTER(I)]);current=bind(E,'eglMakeCurrent',U,[P,P,P,P])
d=get(None);major=I();minor=I();assert init(d,C.byref(major),C.byref(minor))
attrs=(I*13)(0x3033,1,0x3040,0x40,0x3024,8,0x3023,8,0x3022,8,0x3021,8,0x3038)
cfg=P();num=I();assert choose(d,attrs,C.byref(cfg),1,C.byref(num)) and num.value
assert api(0x30A0)
s=surf(d,cfg,(I*5)(0x3057,64,0x3056,1,0x3038));c=ctx(d,cfg,None,(I*3)(0x3098,3,0x3038));assert s and c and current(d,s,s,c)
get_string=bind(G,'glGetString',B,[U]);print('Renderer:',get_string(0x1F01))
create=bind(G,'glCreateShader',U,[U]);source=bind(G,'glShaderSource',None,[U,I,C.POINTER(B),C.POINTER(I)]);compile=bind(G,'glCompileShader',None,[U]);getiv=bind(G,'glGetShaderiv',None,[U,U,C.POINTER(I)]);getlog=bind(G,'glGetShaderInfoLog',None,[U,I,C.POINTER(I),P])
def shader(kind,src):
 sh=create(kind);code=B(src.encode());source(sh,1,C.byref(code),None);compile(sh);ok=I();getiv(sh,0x8B81,C.byref(ok));length=I();getiv(sh,0x8B84,C.byref(length));buf=C.create_string_buffer(max(1,length.value));getlog(sh,len(buf),None,buf);print('compile',kind,ok.value,buf.value.decode());assert ok.value;return sh
vs=shader(0x8B31,'#version 300 es\nvoid main(){ vec2 p=vec2(float((gl_VertexID<<1)&2),float(gl_VertexID&2));gl_Position=vec4(p*2.-1.,0.,1.);}')
shape=Path("abbey4/prop_shadow_shapes.gdshaderinc").read_text().replace(" : filter_nearest, repeat_disable", "")
# Load the exact same primitive table used by the Godot runtime.
data=Path("abbey4/prop_shadow_data.gd").read_text()
w=int(re.search(r"const WIDTH := (\d+)",data)[1])
rows=[json.loads(line.strip().rstrip(",")) for line in data.splitlines() if line.startswith("\t[")]
art=Path("abbey4/dungeon_prop_art.gd").read_text()
groups=("BASE_KINDS","STACK_KINDS","FURNITURE_KINDS","EXTRA_STACK_KINDS","EXTRA_FURNITURE_KINDS")
kinds=[kind for group in groups for kind in json.loads(re.search(r"const "+group+r"\s*:=\s*(\[[^\n]+\])",art)[1])]
assert len(kinds)==len(set(kinds))
opened_index=int(re.search(r"const OPEN_CHEST_SHAPE\s*:=\s*(\d+)",art)[1])
depth_kinds=json.loads(re.search(r"const DEPTH_KINDS\s*:=\s*(\[[^\n]+\])",art)[1])
locked_index=int(re.search(r"const LOCKED_CHEST_SHAPE\s*:=\s*(\d+)",art)[1])
special_kinds=json.loads(re.search(r"const SPECIAL_KINDS\s*:=\s*(\[[^\n]+\])",art)[1])
assert special_kinds==["cell_bars","chapel_pew","chapel_altar"]
light_kinds=json.loads(re.search(r"const LIGHT_KINDS\s*:=\s*(\[[^\n]+\])",art)[1])
assert light_kinds==[f"candelabrum_{n}" for n in range(1,6)]+["broken_chandelier","fire_basket"]
assert opened_index==len(kinds) and locked_index==len(kinds)+1+len(depth_kinds) and len(rows)==locked_index+1+len(special_kinds)+len(light_kinds)
assert depth_kinds==["mineral_deposit","spider_cocoon","explorer_remains"]
for row in rows:
 assert len(row)==4+20*int(row[0]) and len(row)<=4*w
 for i in range(4,len(row),20):
  assert int(row[i]) in range(1,7) and row[i+3] in (0,1)
flat=[v for row in rows for v in row+[0.]*(4*w-len(row))]
texels=(F*len(flat))(*flat)
test=[(0,(13.5,13.5,2),(.5,.5,0),False),(0,(18,0,10),(-12,0,0),True),(1,(10,0,.4),(1,0,0),False),(1,(13,0,18),(-4,0,0),True),(4,(8,0,1),(1,0,0),False),(4,(12,0,19),(-4,0,0),True),(3,(-5,0,3),(10,0,0),False),(3,(-18,-11,5),(8,0,0),True),(7,(-4,0,5),(8,0,0),False),(7,(-14,0,29),(20,0,0),True),(12,(0,0,1),(6,0,0),False),(12,(0,0,60),(0,14,0),True),(14,(-3,0,3),(6,0,0),False),(16,(-5,0,32),(10,0,0),False),(20,(-22,22,5),(0,3,0),False),(20,(2,-2,40),(3,0,0),True),(21,(0,0,37.5),(0,2,0),True),(22,(0,-1,32),(0,2,0),False),(22,(7,-4,27),(0,8,0),True)]
test.extend([(opened_index,(7,0,9),(8,0,0),True),
             (opened_index,(0,-6,9),(0,12,0),False), # empty interior
             (opened_index,(-25,0,31),(15,0,0),True), # raised lid wall
             (opened_index,(2,0,25),(18,0,0),False)]) # opening now clear
test.extend([(24,(3,-4,30),(1,0,0),True),  # crystal shaft
             (24,(14,14,30),(1,0,0),False), # empty air beside it
             (25,(0,0,20),(3,0,0),True),    # cocoon centre
             (25,(15,15,20),(2,0,0),False), # no broad rectangular shadows
             (26,(-20,-2,4),(1,0,0),True),  # explorer skull
             (26,(16,0,12),(1,0,0),False)]) # air above fallen body
test.extend([(28,(-35,-10,20),(0,20,0),True), # iron bar
             (28,(-30,-10,20),(0,20,0),False), # genuine gap in grille
             (29,(12,-15,16),(0,30,0),True), # solid pew seat
             (29,(12,-5,6),(0,10,0),False), # air below seat
             (30,(0,-25,20),(0,50,0),True), # altar body
             (30,(38,-25,20),(0,50,0),False)]) # air beside altar
test.extend([(31,(-4,0,45),(8,0,0),True),  # candlestick shaft
             (31,(10,10,45),(2,0,0),False), # empty air
             (35,(-4,0,45),(8,0,0),True),  # five candle shaft
             (35,(22,22,45),(2,0,0),False),
             (36,(0,0,50),(5,0,0),False), # fallen chandelier, no height
             (37,(0,0,25),(5,0,0),True),  # basket fuel
             (37,(22,22,25),(2,0,0),False)])
def v(x):return 'vec3('+','.join(str(float(i)) for i in x)+')'
body='void main(){ int q=int(gl_FragCoord.x); bool hit=false; bool expected=false;'
for i,(k,p,r,h) in enumerate(test):body+=f'if(q=={i}){{hit=prop_shape_hit({k},{v(p)},{v(r)});expected={str(h).lower()};}}'
body+='frag=hit==expected?vec4(0.,1.,0.,1.):vec4(1.,0.,0.,1.);}'
fs=shader(0x8B30,'#version 300 es\nprecision highp float;precision highp int;\nout vec4 frag;\n'+shape+'\n'+body)
program=bind(G,'glCreateProgram',U,[])();attach=bind(G,'glAttachShader',None,[U,U]);attach(program,vs);attach(program,fs);link=bind(G,'glLinkProgram',None,[U]);link(program);gp=bind(G,'glGetProgramiv',None,[U,U,C.POINTER(I)]);ok=I();gp(program,0x8B82,C.byref(ok));assert ok.value
bind(G,'glUseProgram',None,[U])(program);vao=U();bind(G,'glGenVertexArrays',None,[I,C.POINTER(U)])(1,C.byref(vao));bind(G,'glBindVertexArray',None,[U])(vao)
tex=U();bind(G,'glGenTextures',None,[I,C.POINTER(U)])(1,C.byref(tex))
bind(G,'glBindTexture',None,[U,U])(0x0DE1,tex)
param=bind(G,'glTexParameteri',None,[U,U,I]);param(0x0DE1,0x2801,0x2600);param(0x0DE1,0x2800,0x2600)
bind(G,'glTexImage2D',None,[U,I,I,I,I,I,U,U,P])(0x0DE1,0,0x8814,w,len(rows),0,0x1908,0x1406,texels)
loc=bind(G,'glGetUniformLocation',I,[U,B])(program,b'prop_shape_data');assert loc>=0
bind(G,'glUniform1i',None,[I,I])(loc,0)
bind(G,'glViewport',None,[I,I,I,I])(0,0,len(test),1);bind(G,'glDrawArrays',None,[U,I,I])(4,0,3)
out=(C.c_ubyte*(len(test)*4))();bind(G,'glReadPixels',None,[I,I,I,I,U,U,P])(0,0,len(test),1,0x1908,0x1401,out)
results=[out[i*4+1]==255 for i in range(len(test))]
print('Actual GLES shader shape cases:',results,'passes',sum(results),'/',len(results));assert all(results)

# Compile/link the complete lighting fragment, not just the shape helper.
# Godot's canvas-item annotations and builtins are adapted to plain GLES.
# This detects compiler expansion on compatibility drivers before gameplay.
def include_shader(path):
 return re.sub(r'#include "res://([^"]+)"',lambda m:include_shader(Path('abbey4')/m[1]),path.read_text())
full=include_shader(Path('abbey4/lantern.gdshader'))
full=re.sub(r'^\s*(shader_type|render_mode)\b[^;]+;','',full,flags=re.M)
full=re.sub(r'(uniform\s+\w+\s+\w+(?:\[\d+\])?)\s*:[^;]+;',r'\1;',full)
full=re.sub(r'(uniform\s+\w+\s+\w+(?:\[\d+\])?)\s*=[^;]+;',r'\1;',full)
full=full.replace('void fragment()', 'void main()')
header='#version 300 es\nprecision highp float;precision highp int;\nuniform sampler2D TEXTURE; uniform vec2 TEXTURE_PIXEL_SIZE; uniform vec2 UV; out vec4 COLOR;\n'
import time
start=time.monotonic();fragment=shader(0x8B30,header+full)
complete=bind(G,'glCreateProgram',U,[])();attach(complete,vs);attach(complete,fragment);link(complete);gp(complete,0x8B82,C.byref(ok));assert ok.value
cold_link_seconds=time.monotonic()-start
print('Complete lighting GLSL linked in %.2fs'%cold_link_seconds)
assert cold_link_seconds<8.,('Cold Compatibility shader compile/link exceeded 8s',cold_link_seconds)

# The pickup marker intentionally ignores walls while the knight covers it.
# Execute the actual marker fragment with exact RGBA8 material tags, rather
# than a reimplementation of its predicate. This checks edge tags as well as
# floor/fixture/prop/wall tags and the native knight's crest/weapon pixels.
tags=[0,20,55,80,95,96,102,109,115,121,122,147,240,255]
expected=[True,True,True,True,True,False,False,False,False,False,True,True,True,True]
mask=Path('abbey4/loot_marker_mask.gdshader').read_text()
mask=re.sub(r'^\s*shader_type\b[^;]+;','',mask,flags=re.M)
mask=re.sub(r'(uniform\s+\w+\s+\w+)\s*:[^;]+;',r'\1;',mask)
mask=mask.replace('SCREEN_UV','vec2(gl_FragCoord.x/'+str(float(len(tags)))+',.5)')
mask=mask.replace('void fragment()','void main()').replace('void main() {','void main() {\n COLOR=vec4(0.,1.,0.,1.);')
mf=shader(0x8B30,'#version 300 es\nprecision highp float; out vec4 COLOR;\n'+mask)
mp=bind(G,'glCreateProgram',U,[])();attach(mp,vs);attach(mp,mf);link(mp);gp(mp,0x8B82,C.byref(ok));assert ok.value
bind(G,'glUseProgram',None,[U])(mp)
mt=U();bind(G,'glGenTextures',None,[I,C.POINTER(U)])(1,C.byref(mt));bind(G,'glBindTexture',None,[U,U])(0x0DE1,mt)
param(0x0DE1,0x2801,0x2600);param(0x0DE1,0x2800,0x2600)
tag_data=(C.c_ubyte*(4*len(tags)))(*[x for tag in tags for x in (0,0,tag,255)])
bind(G,'glTexImage2D',None,[U,I,I,I,I,I,U,U,P])(0x0DE1,0,0x8058,len(tags),1,0,0x1908,0x1401,tag_data)
mloc=bind(G,'glGetUniformLocation',I,[U,B])(mp,b'surfaces');assert mloc>=0
bind(G,'glUniform1i',None,[I,I])(mloc,0)
bind(G,'glClearColor',None,[F,F,F,F])(0.,0.,0.,1.)
bind(G,'glClear',None,[U])(0x4000)
bind(G,'glViewport',None,[I,I,I,I])(0,0,len(tags),1)
bind(G,'glDrawArrays',None,[U,I,I])(4,0,3)
mask_out=(C.c_ubyte*(4*len(tags)))()
bind(G,'glReadPixels',None,[I,I,I,I,U,U,P])(0,0,len(tags),1,0x1908,0x1401,mask_out)
actual=[mask_out[i*4+1]==255 for i in range(len(tags))]
assert actual==expected,(tags,actual,expected)
print('Loot marker native material mask: %d / %d cases passed'%(len(tags),len(tags)))
