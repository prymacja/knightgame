#!/usr/bin/env python3
"""Exercise the actual lighting fragment with synthetic and optional native material cells.
Run from repository root (Mesa/EGL); optional --preview-dir points to exported Godot proof.
"""
import ctypes as C
import json
from pathlib import Path
import runpy
import sys

# Reuse the existing Mesa context and renderer adapter. That audit also
# compiles the complete (unmodified, actual) Godot lighting shader.
base=runpy.run_path('asset_sources/dungeon_props/validate_shadow_shapes.py')
globals().update({k:v for k,v in base.items() if not k.startswith('__')})

# Adapt only viewport inputs, retaining the exact shade implementation.
shade_fragment=full.rsplit('void main()',1)[0]+'''
uniform vec2 proof_size;
uniform vec2 proof_world;
uniform bool proof_fixed;
uniform bool proof_transparent;
void main() {
    vec2 uv=gl_FragCoord.xy/proof_size;
    vec2 pixel=1./proof_size;
    vec2 world=proof_fixed ? proof_world : camera+gl_FragCoord.xy*2.;
    vec4 ink=texture(TEXTURE,uv);
    vec2 h=vec2(pixel.x,0.), v=vec2(0.,pixel.y);
    vec3 mat=texture(material_map,uv).rgb;
    vec3 left=vec3(0.), right=vec3(0.), up=vec3(0.), down=vec3(0.);
    // Same exact inputs as the runtime foreground layer. Only the stone
    // branch reads material neighbours. Preserve their order and native UV.
    if (mat.b>.93) {
        left=texture(material_map,uv-h).rgb;
        right=texture(material_map,uv+h).rgb;
        up=texture(material_map,uv-v).rgb;
        down=texture(material_map,uv+v).rgb;
    }
    vec3 out_ink=shade(ink.rgb,texture(TEXTURE,uv-h).rgb-texture(TEXTURE,uv+h).rgb,
        texture(TEXTURE,uv-v).rgb-texture(TEXTURE,uv+v).rgb,mat,left,right,up,down,uv,world,world-player+vec2(0.,24.));
    COLOR=proof_transparent && ink.a<.42 ? vec4(.06,.05,.04,1.) : vec4(out_ink,1.);
}'''
proof=shader(0x8B30,header+shade_fragment)
prog=bind(G,'glCreateProgram',U,[])();attach(prog,vs);attach(prog,proof);link(prog);gp(prog,0x8B82,C.byref(ok));assert ok.value
bind(G,'glUseProgram',None,[U])(prog)
loc=bind(G,'glGetUniformLocation',I,[U,B])
def set_uniform(name,values,kind='f',array=False):
    if not isinstance(values,(list,tuple)): values=[values]
    slot=loc(prog,name.encode())
    if slot<0:return
    if array:
        length=len(values[0]); flat=[v for vec in values for v in vec]
        native=(F*len(flat))(*flat)
        bind(G,'glUniform'+str(length)+'fv',None,[I,I,C.POINTER(F)])(slot,len(values),native)
    else:
        native=F if kind=='f' else I
        bind(G,'glUniform'+str(len(values))+kind,None,[I]+[native]*len(values))(slot,*values)

def texture(unit,name,pixels,width,height):
    t=U();bind(G,'glGenTextures',None,[I,C.POINTER(U)])(1,C.byref(t))
    bind(G,'glActiveTexture',None,[U])(0x84C0+unit)
    bind(G,'glBindTexture',None,[U,U])(0x0DE1,t)
    param=bind(G,'glTexParameteri',None,[U,U,I]);param(0x0DE1,0x2801,0x2600);param(0x0DE1,0x2800,0x2600)
    param(0x0DE1,0x2802,0x812F);param(0x0DE1,0x2803,0x812F)
    pixel_data=(C.c_ubyte*len(pixels)).from_buffer_copy(pixels)
    bind(G,'glTexImage2D',None,[U,I,I,I,I,I,U,U,P])(0x0DE1,0,0x8058,width,height,0,0x1908,0x1401,pixel_data)
    set_uniform(name,unit,'i')
    return t

# Explicit shader defaults after removing Godot-only uniform initializers.
for name,value in [('span',1.),('brightness',1.),('wick',[0.,0.,1.]),('carried_torch',1.),('global_light',0.),('saturation',1.),('dithering',0.),('specular_strength',1.),('player',[0.,0.]),('hero_sprite_foot',[0.,0.]),('hand_lamp',[0.,-39.,0.,0.]),('fire',[-9000.,-9000.]),('regent',[-9000.,-9000.]),('flagstone_bounds',[-100.,-100.,200.,200.])]:set_uniform(name,value)
for name,value in [('perspective',0),('local_wall_cover',0),('hero_carried_extra',-1),('extra_count',0),('fixture_count',0),('proof_fixed',1),('proof_transparent',0)]:set_uniform(name,value,'i')
set_uniform('walls',[[1000.,1000.,1001.,1001.]]*15,array=True)
set_uniform('rocks',[[1000.,1000.,0.]]*11,array=True)
set_uniform('cover',[[1.]]*26,array=True)
set_uniform('face_exposure',[[1.]]*15,array=True)
set_uniform('figures',[[0.,0.]]*12,array=True)
texture(2,'weather_map',bytes([0,0,0,255]),1,1)
texture(3,'flagstones',bytes([128,128,100,255]),1,1)
# Hero pigment, independent flame, floor, corpse, enemy, bone, prop, wall.
tags=[(110,166,102,255),(43,7,114,255),(0,0,0,255),(110,166,55,255),(110,166,153,255),(110,166,130,255),(110,166,28,255),(110,8,247,255)]
width=len(tags)
texture(0,'TEXTURE',bytes((156,144,122,255))*width,width,1)
texture(1,'material_map',bytes(v for cell in tags for v in cell),width,1)
set_uniform('proof_size',[width,1])

def lamps(sources):
    set_uniform('hero_lamp_count',len(sources),'i')
    set_uniform('hero_lamps',sources+[[0.,0.,0.,0.]]*(3-len(sources)),array=True)

def capture(world):
    set_uniform('proof_world',world)
    bind(G,'glViewport',None,[I,I,I,I])(0,0,width,1)
    bind(G,'glDrawArrays',None,[U,I,I])(4,0,3)
    raw=(C.c_ubyte*(width*4))();bind(G,'glReadPixels',None,[I,I,I,I,U,U,P])(0,0,width,1,0x1908,0x1401,raw)
    return [tuple(raw[k:k+3]) for k in range(0,len(raw),4)]

def lum(x):return sum(x)/3.

lamps([]);bare=capture([-15.,-35.])
lamps([[-28.,-35.,12.,0.]]);left=capture([-15.,-35.])
lamps([[28.,-35.,12.,0.]]);right=capture([-15.,-35.])
assert bare[0]==(0,0,0),bare
assert lum(left[0])>lum(right[0])*1.25 and lum(right[0])>45,(left,right)
assert bare[1:]==left[1:]==right[1:],(bare,left,right)
# The center lamp still lights a floor and other actors normally, with
# exact same pixels irrespective of the hero's directional light state.
assert lum(bare[2])>30 and lum(bare[4])>10,bare
lamps([[0.,-82.,3.,0.]]);top=capture([0.,-58.]);bottom=capture([0.,-10.])
assert lum(top[0])>lum(bottom[0])*1.25 and lum(bottom[0])>45,(top,bottom)
# The silhouette remains lit even at a distant weapon tip and below the
# overhead lamp. Haze must follow the actual wick, not the old body center.
tip=capture([110.,-12.]);assert lum(tip[0])>40,tip
lamps([[28.,-35.,12.,0.]]);near_wick=capture([27.,-35.])
lamps([[-90.,-35.,12.,0.]]);far_wick=capture([27.,-35.])
assert near_wick[0][0]>far_wick[0][0]+25 and near_wick[0][0]>near_wick[0][1]>near_wick[0][2],(near_wick,far_wick)
# A dark native garment or weapon pigment must not be crushed entirely
# to black by the lighting toe. Preserve the actual pigment, not a flat tint.
texture(0,'TEXTURE',bytes((48,36,23,255))*width,width,1)
lamps([]);dark_unlit=capture([110.,-12.])
lamps([[-90.,-35.,12.,0.]]);dark=capture([110.,-12.])
assert dark_unlit[0]==(0,0,0) and lum(dark[0])>lum((48,36,23))*.20 and dark[0][0]>dark[0][1]>dark[0][2]>0,(dark_unlit,dark)
assert dark_unlit[1:]==dark[1:],(dark_unlit,dark)
texture(0,'TEXTURE',bytes((156,144,122,255))*width,width,1)
set_uniform('brightness',0.);disabled=capture([-15.,-35.]);lamps([]);disabled_bare=capture([-15.,-35.])
assert disabled==disabled_bare and disabled[0]==(0,0,0),(disabled,disabled_bare)
set_uniform('brightness',1.)
# Empty own light: external fixtures/placed lights still contribute to
# the hero, and the second *carried* world emitter is counted only there.
lamps([]);set_uniform('extra_count',1,'i');set_uniform('extra_lamps',[[20.,0.]]+[[0.,0.]]*8,array=True)
set_uniform('hero_carried_extra',0,'i');own_extra=capture([-15.,-35.])
set_uniform('hero_carried_extra',-1,'i');external=capture([-15.,-35.])
assert own_extra[0]==bare[0] and lum(external[0])>20,(own_extra,external)
assert own_extra[1:]==external[1:],(own_extra,external)
set_uniform('extra_count',0,'i');set_uniform('fixture_count',1,'i')
set_uniform('fixtures',[[20.,-26.,160.,40.]]+[[0.,0.,0.,0.]]*7,array=True)
set_uniform('fixture_grounds',[[20.,0.,-1.]]+[[0.,0.,0.]]*7,array=True)
set_uniform('campfire_fixture',-1,'i');set_uniform('campfire_power',1.65)
fixture=capture([15.,-35.]);assert lum(fixture[0])>10,fixture
print('Hero GLSL audit: reflected silhouette and weapon fill, wick-local gold haze, directional shading; native flame tags, no-light controls, nonhero tags and external light unchanged')
print('  directional luminance: left %.1f/right %.1f; overhead top %.1f/bottom %.1f'%(lum(left[0]),lum(right[0]),lum(top[0]),lum(bottom[0])))

# Reuse this exact already linked shade program to verify dynamic actor
# occlusion (no second compilation). Slot index matches the native actor tag.
def shadow_casters(bodies,axes):
    assert len(bodies)==len(axes)<=12
    set_uniform('actor_shadow_count',len(bodies),'i')
    set_uniform('actor_shadow_body',bodies+[[0.,0.,0.,0.]]*(12-len(bodies)),array=True)
    set_uniform('actor_shadow_axis',axes+[[0.,0.,0.,0.]]*(12-len(axes)),array=True)

def player_source(x,y):
    set_uniform('player',[x,y])
    set_uniform('hand_lamp',[x,y-39.,x,y])

# Earlier hero tests leave a fixture bound. Isolate the centered world light.
lamps([]);set_uniform('fixture_count',0,'i');set_uniform('extra_count',0,'i')
player_source(0.,0.)
body=[45.,0.,13.,13.];axis=[1.,0.,0.,72.];floor_tag=2;actor_tag=4
shadow_casters([],[])
base=capture([105.,0.]);near_base=capture([20.,0.]);side_base=capture([105.,70.])
shadow_casters([[0.,0.,0.,0.]],[[0.,0.,0.,0.]])
assert capture([105.,0.])==base,'inactive slot changes original lighting'
shadow_casters([body],[axis])
behind=capture([105.,0.]);assert lum(base[floor_tag])>20 and lum(behind[floor_tag])<lum(base[floor_tag])*.25,(base,behind)
assert capture([20.,0.])[floor_tag]==near_base[floor_tag],'caster beyond receiver produced shade'
assert capture([105.,70.])[floor_tag]==side_base[floor_tag],'clear lateral path darkened'
shadow_casters([[45.,30.,13.,13.]],[axis])
assert capture([105.,0.])[floor_tag]==base[floor_tag],'old shadow persisted after movement'
assert lum(capture([105.,70.])[floor_tag])<lum(side_base[floor_tag])*.25,'shadow failed to follow moving actor'
shadow_casters([[-45.,0.,13.,13.]],[axis])
assert capture([105.,0.])[floor_tag]==base[floor_tag],'caster behind emitter blocked the departing ray'
player_source(80.,0.);shadow_casters([],[]);reverse=capture([105.,0.])
shadow_casters([body],[axis]);assert capture([105.,0.])[floor_tag]==reverse[floor_tag],'shadow does not follow moving light'
player_source(0.,0.);set_uniform('figures',[[45.,0.]]+[[0.,0.]]*11,array=True)
shadow_casters([],[]);own=capture([45.,-36.]);shadow_casters([body],[axis])
assert capture([45.,-36.])[actor_tag]==own[actor_tag],'native receiver blocked its own light'
shadow_casters([body,[22.,0.,10.,10.]],[axis,axis])
assert lum(capture([45.,-36.])[actor_tag])<lum(own[actor_tag])*.35,'other creature failed to cast shadow on actor'
set_uniform('figures',[[105.,0.]]+[[0.,0.]]*11,array=True)
shadow_casters([],[]);high=capture([105.,-60.]);shadow_casters([[0.,0.,0.,0.],body],[[0.,0.,0.,0.],[1.,0.,0.,20.]])
assert capture([105.,-60.])[actor_tag]==high[actor_tag],'short caster blocks elevated receiver'
shadow_casters([[0.,0.,0.,0.]]*11+[body],[[0.,0.,0.,0.]]*11+[axis])
assert lum(capture([105.,0.])[floor_tag])<lum(base[floor_tag])*.25,'twelfth active caster missing'
shadow_casters([],[])
print('Enemy dynamic GLSL audit: finite segment, actor owner exclusion, inactive slots, height limits, moving sources/casters and twelve-slot support passed.')
if '--preview-dir' in sys.argv:
    from PIL import Image,ImageDraw
    directory=Path(sys.argv[sys.argv.index('--preview-dir')+1]); proofs=json.loads((directory/'hero-proof.json').read_text())
    # Render actual exported game material and pigment per native pixel.
    # This is the runtime GLSL evaluated by llvmpipe, not a gameplay capture.
    set_uniform('fixture_count',0,'i');set_uniform('proof_fixed',0,'i');set_uniform('proof_transparent',1,'i');set_uniform('global_light',.025)
    viewport=(144,162)
    surface=surf(d,cfg,(I*5)(0x3057,viewport[0],0x3056,viewport[1],0x3038));assert surface and current(d,surface,surface,c)
    set_uniform('proof_size',list(viewport))
    chosen=[(k,v) for k,v in proofs.items() if v['heading'] in (0,2,4,6) and v['label'] in ('["torch", "shield", false]','["lantern", "sword", false]','["sword", "shield", true]')]
    # GDScript str formatting can differ, so group by first loadout label.
    if not chosen:chosen=[(k,v) for k,v in proofs.items() if v['heading'] in (0,2,4,6) and (v['label'].startswith('["torch"') or v['label'].startswith('["lantern"') or 'true' in v['label'])][:12]
    rows={}
    for key,v in chosen:
        art=Image.open(directory/('hero-'+key+'-art.png')).convert('RGBA');material=Image.open(directory/('hero-'+key+'-mat.png')).convert('RGBA')
        width,height=art.size;assert (width,height)==viewport
        texture(0,'TEXTURE',art.tobytes(),width,height); texture(1,'material_map',material.tobytes(),width,height)
        set_uniform('camera',[-2*a for a in v['anchor']]);lamps([v['source']]);
        bind(G,'glViewport',None,[I,I,I,I])(0,0,width,height);bind(G,'glDrawArrays',None,[U,I,I])(4,0,3)
        raw=(C.c_ubyte*(width*height*4))();bind(G,'glReadPixels',None,[I,I,I,I,U,U,P])(0,0,width,height,0x1908,0x1401,raw)
        rendered=Image.frombytes('RGBA',(width,height),bytes(raw));box=art.getbbox();crop=(box[0]-5,box[1]-5,box[2]+5,box[3]+5)
        tile=rendered.crop(crop); rows.setdefault(v['label'],{})[v['heading']]=tile
    sheet=Image.new('RGB',(800,len(rows)*210+45),'#171411'); draw=ImageDraw.Draw(sheet);draw.text((10,10),'Native player equipment-only GLSL lighting • 3x nearest-pixel',fill='#dbcfb3')
    for i,(label,heading_images) in enumerate(rows.items()):
        draw.text((10,40+i*210),label,fill='#dbcfb3')
        for col,heading in enumerate((0,2,4,6)):
            if heading not in heading_images:continue
            img=heading_images[heading];img=img.resize((img.width*3,img.height*3),Image.Resampling.NEAREST);sheet.paste(img,(col*200+(200-img.width)//2,66+i*210),img)
    sheet.save('documentation/hero-equipment-light-preview.png')
