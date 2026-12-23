extends SceneTree

# Optional real GL Compatibility test: uses the production lighting shader
# on exact native-sized material/pigment textures, without game save state.
# Requires a rendering display (not --headless).
var viewport: SubViewport
var material: ShaderMaterial
var pigment: ImageTexture
var checks:=0
var failures:=0
const SIZE:=Vector2i(16,16)
const HERO:=Vector2i(8,8)

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func _initialize()->void:
	run.call_deferred()

func uniform(name:String,value:Variant)->void:
	material.set_shader_parameter(name,value)

func lamps(sources:Array[Vector4])->void:
	uniform("hero_lamp_count",sources.size())
	var values:=PackedVector4Array(sources)
	values.resize(3)
	uniform("hero_lamps",values)

func capture(world:Vector2)->Image:
	uniform("camera",world-Vector2(HERO)*2.-Vector2.ONE)
	for frame in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func color_at(img:Image)->float:
	return img.get_pixelv(HERO).get_luminance()

func run()->void:
	if DisplayServer.get_name()=="headless":
		push_error("hero_relief_render_test requires the GL Compatibility renderer")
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
	var material_tags:=Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
	material_tags.fill(Color8(0,0,0))
	# hero material, independent flame, floor, corpse, enemy, bone, prop
	var tags:=[Color8(110,166,102),Color8(43,7,114),Color8(0,0,0),Color8(110,166,55),Color8(110,166,153),Color8(110,166,130),Color8(110,166,28)]
	for y in SIZE.y:
		for x in tags.size(): material_tags.set_pixel(HERO.x+x,y,tags[x])
	uniform("material_map",ImageTexture.create_from_image(material_tags))
	var neutral:=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
	neutral.fill(Color8(128,128,100))
	uniform("flagstones",ImageTexture.create_from_image(neutral))
	neutral.fill(Color8(0,0,0))
	uniform("weather_map",ImageTexture.create_from_image(neutral))
	uniform("flagstone_bounds",Vector4(-100,-100,200,200))
	uniform("span",1.)
	uniform("brightness",1.)
	uniform("wick",Vector3(0,0,1))
	uniform("carried_torch",1.)
	uniform("global_light",0.)
	uniform("wear",0.)
	uniform("saturation",1.)
	uniform("dithering",0.)
	uniform("specular_strength",1.)
	uniform("player",Vector2.ZERO)
	uniform("hero_sprite_foot",Vector2.ZERO)
	uniform("hand_lamp",Vector4(0,-39,0,0))
	uniform("fire",Vector2(-9000,-9000))
	uniform("regent",Vector2(-9000,-9000))
	uniform("local_wall_cover",false)
	uniform("perspective",false)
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
	uniform("figures",figures)
	lamps([])
	var bare:=await capture(Vector2(-15,-35))
	lamps([Vector4(-28,-35,12,0)])
	var near:=await capture(Vector2(-15,-35))
	lamps([Vector4(28,-35,12,0)])
	var far:=await capture(Vector2(-15,-35))
	check(color_at(bare)<.01,"no equipped light still lights the silhouette")
	check(color_at(near)>color_at(far)*1.25 and color_at(far)>.16,"reflected fill or handed direction missing")
	for y in SIZE.y:
		for x in SIZE.x:
			if x==HERO.x: continue
			check(bare.get_pixel(x,y)==near.get_pixel(x,y) and near.get_pixel(x,y)==far.get_pixel(x,y),"nonhero or independent flame changed with self light")
	lamps([Vector4(0,-82,3,0)])
	var top:=await capture(Vector2(0,-58))
	var feet:=await capture(Vector2(0,-10))
	var tip:=await capture(Vector2(110,-12))
	check(color_at(top)>color_at(feet)*1.25 and color_at(feet)>.16 and color_at(tip)>.15,"mounted light crushes feet or distant weapon silhouette")
	lamps([Vector4(28,-35,12,0)])
	var golden:=await capture(Vector2(27,-35))
	lamps([Vector4(-90,-35,12,0)])
	var away:=await capture(Vector2(27,-35))
	var close_pixel:=golden.get_pixelv(HERO)
	check(close_pixel.r>away.get_pixelv(HERO).r+.09 and close_pixel.r>close_pixel.g and close_pixel.g>close_pixel.b,"golden haze did not follow wick")
	pixels.fill(Color8(48,36,23))
	pigment.update(pixels)
	var dark:=await capture(Vector2(110,-12))
	check(color_at(dark)>.045,"dark native pigment crushed in reflected fill")
	uniform("brightness",0.)
	var disabled:=await capture(Vector2(-15,-35))
	lamps([])
	var disabled_bare:=await capture(Vector2(-15,-35))
	check(disabled.get_data()==disabled_bare.get_data(),"brightness=0 leaks fill or haze")
	print("Hero real renderer audit: ",checks," checks; failures ",failures,"; near/far ",color_at(near),"/",color_at(far),"; top/feet/tip ",color_at(top),"/",color_at(feet),"/",color_at(tip),"; dark ",color_at(dark))
	quit(failures)