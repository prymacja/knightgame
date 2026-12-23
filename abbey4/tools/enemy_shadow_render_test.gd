extends SceneTree

# Actual GL Compatibility regression on the production lighting shader.
# This tiny isolated viewport does not need a gameplay save or live window.
const SIZE:=Vector2i(16,16)
const SAMPLE:=Vector2i(8,8)
var viewport:SubViewport
var material:ShaderMaterial
var pigment:ImageTexture
var tags:ImageTexture
var tag_image:Image
var failures:=0
var checks:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func uniform(name:String,value:Variant)->void:
	material.set_shader_parameter(name,value)

func casters(items:Array[Vector4],forms:Array[Vector4])->void:
	uniform("actor_shadow_count",items.size())
	var b:=PackedVector4Array(items)
	var f:=PackedVector4Array(forms)
	b.resize(12)
	f.resize(12)
	uniform("actor_shadow_body",b)
	uniform("actor_shadow_axis",f)

func source(p:Vector2)->void:
	uniform("player",p)
	uniform("hand_lamp",Vector4(p.x,p.y-39.,p.x,p.y))

func surface(color:Color)->void:
	tag_image.set_pixelv(SAMPLE,color)
	tags.update(tag_image)

func capture(world:Vector2)->Image:
	uniform("camera",world-Vector2(SAMPLE)*2.-Vector2.ONE)
	for n in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func value(img:Image)->float:
	return img.get_pixelv(SAMPLE).get_luminance()

func run()->void:
	if DisplayServer.get_name()=="headless":
		push_error("enemy_shadow_render_test requires GL Compatibility")
		quit(1)
		return
	root.set_flag(Window.FLAG_NO_FOCUS,true)
	viewport=SubViewport.new()
	viewport.size=SIZE
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var panel:=TextureRect.new()
	panel.size=Vector2(SIZE)
	panel.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var pixels:=Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
	pixels.fill(Color8(156,144,122))
	pigment=ImageTexture.create_from_image(pixels)
	panel.texture=pigment
	material=ShaderMaterial.new()
	material.shader=preload("res://lantern.gdshader")
	panel.material=material
	viewport.add_child(panel)
	tag_image=Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
	tag_image.fill(Color8(0,0,0))
	tags=ImageTexture.create_from_image(tag_image)
	uniform("material_map",tags)
	var neutral:=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
	neutral.fill(Color8(128,128,100))
	uniform("flagstones",ImageTexture.create_from_image(neutral))
	neutral.fill(Color8(0,0,0))
	uniform("weather_map",ImageTexture.create_from_image(neutral))
	uniform("flagstone_bounds",Vector4(-100,-100,400,400))
	uniform("span",1.)
	uniform("brightness",1.)
	uniform("wick",Vector3(0,0,1))
	uniform("carried_torch",1.)
	uniform("global_light",0.)
	uniform("wear",0.)
	uniform("saturation",1.)
	uniform("dithering",0.)
	uniform("specular_strength",1.)
	uniform("fire",Vector2(-9000,-9000))
	uniform("regent",Vector2(-9000,-9000))
	uniform("local_wall_cover",false)
	uniform("perspective",false)
	uniform("hero_lamp_count",0)
	uniform("hero_carried_extra",-1)
	uniform("fixture_count",0)
	uniform("extra_count",0)
	var walls:=PackedVector4Array()
	walls.resize(15)
	walls.fill(Vector4(1000,1000,1001,1001))
	uniform("walls",walls)
	var rocks:=PackedVector3Array()
	rocks.resize(11)
	rocks.fill(Vector3(1000,1000,0))
	uniform("rocks",rocks)
	var values:=PackedFloat32Array()
	values.resize(26)
	values.fill(1.)
	uniform("cover",values)
	var figures:=PackedVector2Array()
	figures.resize(12)
	figures[0]=Vector2(45,0)
	figures[1]=Vector2(105,0)
	uniform("figures",figures)
	var shape:=Vector4(1,0,0,72)
	var actor:=Vector4(45,0,13,13)
	var far_point:=Vector2(105,0)
	source(Vector2.ZERO)
	casters([],[])
	var baseline:=await capture(far_point)
	var near_baseline:=await capture(Vector2(20,0))
	var off_baseline:=await capture(Vector2(105,70))
	casters([Vector4.ZERO],[Vector4.ZERO])
	var inactive:=await capture(far_point)
	check(inactive.get_data()==baseline.get_data(),"vacant/dead slot changes unchanged lighting")
	casters([actor],[shape])
	var shadow:=await capture(far_point)
	check(value(shadow)<value(baseline)*.25 and value(baseline)>.2,"caster does not shade floor behind its body")
	var before_caster:=await capture(Vector2(20,0))
	check(before_caster.get_pixelv(SAMPLE)==near_baseline.get_pixelv(SAMPLE),"a body beyond the receiver shades visible floor")
	var aside:=await capture(Vector2(105,70))
	check(aside.get_pixelv(SAMPLE)==off_baseline.get_pixelv(SAMPLE),"unobstructed side of the light darkened")
	# Reposition the same body: the previous ray recovers and a new ray
	# behind its current ground anchor gets shade on the same frame.
	casters([Vector4(45,30,13,13)],[shape])
	var moved:=await capture(far_point)
	var moving_shadow:=await capture(Vector2(105,70))
	check(moved.get_pixelv(SAMPLE)==baseline.get_pixelv(SAMPLE) and value(moving_shadow)<value(off_baseline)*.25,"moving caster does not move its shadow")
	casters([Vector4(-45,0,13,13)],[shape])
	var behind:=await capture(far_point)
	check(behind.get_pixelv(SAMPLE)==baseline.get_pixelv(SAMPLE),"actor behind source blocks the exiting ray")
	# Direction also follows the light when the actor stays still.
	source(Vector2(80,0))
	casters([],[])
	var reverse_base:=await capture(far_point)
	casters([actor],[shape])
	var reverse:=await capture(far_point)
	check(reverse.get_pixelv(SAMPLE)==reverse_base.get_pixelv(SAMPLE),"shadow remains at old player position")
	source(Vector2.ZERO)
	# Actor's own native material tag maps to its caster slot. It must not
	# interfere with its receiving surface, unlike another intervening body.
	surface(Color8(110,166,153))
	casters([],[])
	var own_base:=await capture(Vector2(45,-36))
	casters([actor],[shape])
	var own:=await capture(Vector2(45,-36))
	check(own.get_pixelv(SAMPLE)==own_base.get_pixelv(SAMPLE) and value(own)>.1,"actor self darkened its native material")
	casters([actor,Vector4(22,0,10,10)],[shape,shape])
	var other:=await capture(Vector2(45,-36))
	check(value(other)<value(own)*.35,"intervening actor cannot shade another creature")
	# A short silhouette cannot shadow a high receiver if the finite light
	# ray passes above it (actor slot one receives the light, not slot zero).
	surface(Color8(110,166,160))
	casters([],[])
	var high_base:=await capture(Vector2(105,-60))
	casters([actor],[Vector4(1,0,0,20)])
	var high:=await capture(Vector2(105,-60))
	check(high.get_pixelv(SAMPLE)==high_base.get_pixelv(SAMPLE),"small caster incorrectly blocks an elevated receiver")
	surface(Color8(0,0,0))
	# Extra admin torch, brazier/campfire fixture and legacy fire all use
	# the same living proxy, with their own source/height and normal falloff.
	source(Vector2(900,900))
	uniform("extra_count",1)
	var extras:=PackedVector2Array()
	extras.resize(9)
	uniform("extra_lamps",extras)
	casters([],[])
	var extra_base:=await capture(far_point)
	casters([actor],[shape])
	var extra_shadow:=await capture(far_point)
	check(value(extra_shadow)<value(extra_base)*.25 and value(extra_base)>.2,"placed torch ignores enemy shadow")
	uniform("extra_count",0)
	uniform("fixture_count",1)
	var fixtures:=PackedVector4Array([Vector4(0,-39,300,39)])
	fixtures.resize(8)
	uniform("fixtures",fixtures)
	var grounds:=PackedVector3Array([Vector3(0,0,-1)])
	grounds.resize(8)
	uniform("fixture_grounds",grounds)
	uniform("campfire_fixture",-1)
	casters([],[])
	var fixture_base:=await capture(far_point)
	casters([actor],[shape])
	var fixture_shadow:=await capture(far_point)
	check(value(fixture_shadow)<value(fixture_base)*.25 and value(fixture_base)>.05,"wall/camp fixture ignores enemy shadow (%.4f / %.4f)" % [value(fixture_base),value(fixture_shadow)])
	uniform("fixture_count",0)
	uniform("fire",Vector2.ZERO)
	casters([],[])
	var fire_base:=await capture(Vector2(80,0))
	casters([actor],[shape])
	var fire_shadow:=await capture(Vector2(80,0))
	check(value(fire_shadow)<value(fire_base)*.35 and value(fire_base)>.02,"legacy fire ignores enemy shadow")
	# Maximum twelve live slots, including an active last one.
	source(Vector2.ZERO)
	uniform("fire",Vector2(-9000,-9000))
	var bodies:Array[Vector4]=[]
	var axes:Array[Vector4]=[]
	for i in 12:
		bodies.append(actor if i==11 else Vector4.ZERO)
		axes.append(shape if i==11 else Vector4.ZERO)
	casters(bodies,axes)
	var twelfth:=await capture(far_point)
	check(value(twelfth)<value(baseline)*.25,"twelfth caster slot is lost")
	# The knight's equipment-only illuminated silhouette ignores this world
	# shadow while independently registered flame material is still luminous.
	uniform("hero_lamp_count",1)
	var held:=PackedVector4Array([Vector4(0,-35,12,0)])
	held.resize(3)
	uniform("hero_lamps",held)
	uniform("hero_sprite_foot",Vector2.ZERO)
	surface(Color8(110,166,102))
	casters([],[])
	var hero_base:=await capture(Vector2(0,-36))
	casters([actor],[shape])
	var hero_lit:=await capture(Vector2(0,-36))
	check(hero_lit.get_pixelv(SAMPLE)==hero_base.get_pixelv(SAMPLE),"enemy world caster altered dedicated hero self-light")
	print("Enemy dynamic shadow GPU audit: ",checks," checks; failures ",failures,"; floor lit/shadow ",value(baseline),"/",value(shadow),"; near ",value(before_caster),"; moved ",value(moved),"; own/other ",value(own),"/",value(other))
	quit(failures)