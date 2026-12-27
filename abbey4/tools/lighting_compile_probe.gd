extends SceneTree
# Manual GPU-only diagnostic, not game warmup: isolate first-use driver
# compilation from dungeon layout, actors, material uploads and save IO.
func _initialize()->void:run.call_deferred()
func run()->void:
	if DisplayServer.get_name()=="headless":
		push_error("A real Compatibility renderer is required for shader first-draw timing")
		quit(1);return
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
	if "--touch" in OS.get_cmdline_user_args():
		await touch_probe()
		quit();return
	var t:=Time.get_ticks_usec()
	var shader:Shader=load("res://lantern.gdshader")
	if "--dungeon" in OS.get_cmdline_user_args():shader=load("res://expedition/dungeon_light_shader.gd").specialize(shader)
	print("SHADER source load ms ",(Time.get_ticks_usec()-t)/1000.)
	var img:=Image.create_empty(8,8,false,Image.FORMAT_RGBA8);img.fill(Color("504a3b"));var tex:=ImageTexture.create_from_image(img)
	var tags:=Image.create_empty(8,8,false,Image.FORMAT_RGBA8);tags.fill(Color(0,0,0,1));var mat_tex:=ImageTexture.create_from_image(tags)
	var view:=TextureRect.new();view.texture=tex;view.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;view.size=Vector2(8,8)
	var mat:=ShaderMaterial.new();mat.shader=shader
	mat.set_shader_parameter("perspective",true);mat.set_shader_parameter("local_wall_cover",true);mat.set_shader_parameter("dungeon_touch_enabled",true);mat.set_shader_parameter("material_map",mat_tex);mat.set_shader_parameter("flagstones",mat_tex);mat.set_shader_parameter("weather_map",mat_tex);mat.set_shader_parameter("flagstone_bounds",Vector4(0,0,16,16));mat.set_shader_parameter("global_light",.8);mat.set_shader_parameter("span",1.)
	view.material=mat
	t=Time.get_ticks_usec();root.add_child(view)
	print("SHADER add canvas ms ",(Time.get_ticks_usec()-t)/1000.)
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image()
	print("SHADER actual first draw + readback ms ",(Time.get_ticks_usec()-t)/1000.)
	quit()


# Separate one-cell exposure shader. It is not prewarmed by the game and
# should never draw on the live World Map merely to move compilation cost.
func touch_probe()->void:
	var t:=Time.get_ticks_usec()
	var shader:Shader=load("res://touch_sense_probe.gdshader")
	print("TOUCH source load ms ",(Time.get_ticks_usec()-t)/1000.)
	var view:=SubViewport.new();view.size=Vector2i.ONE
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	var cell:=ColorRect.new();cell.size=Vector2.ONE
	var material:=ShaderMaterial.new();material.shader=shader;cell.material=material
	view.add_child(cell);root.add_child(view)
	t=Time.get_ticks_usec();view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await process_frame;await RenderingServer.frame_post_draw
	view.get_texture().get_image()
	print("TOUCH actual first draw + readback ms ",(Time.get_ticks_usec()-t)/1000.)
