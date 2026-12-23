extends SceneTree
# Optional capture/verification only. The session override never enters saves
# and the production default returns unchanged once the test ends.
const Fire=preload("res://camp_flame.gd")
const CANDIDATES=["forked","rolling","flare"]
var failures:=0
func check(ok:bool,words:String)->void:
	print("PASS " if ok else "FAIL ",words)
	if not ok: failures+=1

class Probe:
	var draws:Array=[]
	func draw_prop_sprite(texture,dest,support,brightness,region,flame):
		draws.append({"texture":texture,"dest":dest,"region":region,"flame":flame})
	func draw_torch_spark(_spark,_support,_lift): pass

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var textures:Array[Texture2D]=[]
	for name:String in CANDIDATES:
		var texture:Texture2D=load("res://art/dungeon_props/flame_candidates/camp_flame_"+name+".png")
		if texture==null:
			check(false,"Candidate loaded: "+name)
			quit(failures)
			return
		textures.append(texture)
		var pixels:=texture.get_image()
		var distinct:Dictionary={}
		var valid:bool=pixels.get_size()==Vector2i(576,360)
		var seam:=pixels.get_region(Fire.rect_at(0))
		for frame in range(Fire.BANKS*Fire.BANK_LENGTH):
			var cell:=pixels.get_region(Fire.rect_at(frame))
			var area:=cell.get_used_rect()
			valid=valid and area.has_area() and area.position.x>0 and area.end.x<Fire.CELL.x and area.position.y>0
			for y in range(cell.get_height()):
				for x in range(cell.get_width()):
					var c:=cell.get_pixel(x,y)
					if c.a not in [0.,1.]: valid=false
					if c.a==0.: cell.set_pixel(x,y,Color(0,0,0,0))
					if frame%Fire.BANK_LENGTH==0:
						var a:=seam.get_pixel(x,y)
						if a.a!=c.a or (a.a>0. and a!=c): valid=false
			distinct[cell.get_data()]=true
		check(valid and distinct.size()>=180,"Native "+name+" atlas: 192 cells, at least 180 genuinely distinct, shared bank seams, binary alpha and padded top/sides")
	check(Fire.texture()==Fire.ATLAS and Fire.ATLAS==textures[2],"Selected Ragged Flare is the production default")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	flow.tuning.values.godmode=false
	demo.store.directory="user://bonfire-candidate-preview"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.enemies.clear()
	demo._update_floor_status()
	stage.light_camp()
	var foot:Vector2=stage._fire_position()
	stage.player=foot+Vector2(-56,16)
	stage.direction=Vector2.RIGHT
	for i in textures.size():
		Fire.preview_atlas=textures[i]
		var probe:=Probe.new()
		stage.draw_prop_flame(probe,foot,{"kind":"camp_flame"})
		check(probe.draws.size()==1 and probe.draws[0].texture==textures[i] and probe.draws[0].dest==Rect2((foot-Vector2(Fire.HEARTH)*2.).snapped(Vector2(2,2)),Vector2(Fire.CELL)*2.) and probe.draws[0].flame,"Production floor binds "+CANDIDATES[i]+" at exact native scale and emissive hearth")
	if DisplayServer.get_name()!="headless":
		demo._start_dungeon_camp()
		var deadline:=Time.get_ticks_msec()+15000
		while Time.get_ticks_msec()<deadline:
			if is_instance_valid(demo.surface_camp) and not demo.surface_camp.transitioning: break
			await process_frame
		check(is_instance_valid(demo.surface_camp) and stage.camp_zoom_active,"Actual live dungeon camp view opened")
		if is_instance_valid(demo.surface_camp):
			demo.surface_camp.menu.hide()
			demo.surface_camp.title_label.hide()
			stage.set_process(false)
			var base_camera:Vector2=stage.view_size
			var base_power:float=stage.light.get_shader_parameter("campfire_power")
			var base_lamps:PackedVector4Array=stage.light.get_shader_parameter("fixtures")
			var strip:=Image.create_empty(136*4*3,105*4,false,Image.FORMAT_RGB8)
			var out:String=OS.get_environment("TEMP")
			var hashes:Dictionary={}
			for i in textures.size():
				# Same timestamp, stable pose, camera and camp light for all.
				Fire.preview_atlas=textures[i]
				stage.camp_visual_clock=1.43
				stage._process(0.)
				stage.painting.queue_redraw()
				stage.light.set_shader_parameter("campfire_clock",stage.camp_visual_clock)
				for draw_frame in 4: await process_frame
				await RenderingServer.frame_post_draw
				var lit:Image=stage.lit.get_texture().get_image()
				var center:=Vector2i((foot+Vector2(stage.painting.position))*.5)
				var rect:=Rect2i(center-Vector2i(68,58),Vector2i(136,105))
				var crop:=lit.get_region(rect)
				hashes[crop.get_data()]=true
				crop.resize(136*4,105*4,Image.INTERPOLATE_NEAREST)
				crop.convert(Image.FORMAT_RGB8)
				strip.blit_rect(crop,Rect2i(Vector2i.ZERO,crop.get_size()),Vector2i(i*136*4,0))
				root.get_texture().get_image().save_png(out.path_join("bonfire-"+CANDIDATES[i]+"-godot.png"))
				check(stage.view_size==base_camera and is_equal_approx(float(stage.light.get_shader_parameter("campfire_power")),base_power) and stage.light.get_shader_parameter("fixtures")==base_lamps,"Same rendered camera, native pitch and physical light: "+CANDIDATES[i])
			check(hashes.size()==3,"Three genuinely distinct live renderer captures")
			strip.save_png(out.path_join("bonfire-godot-comparison.png"))
	Fire.preview_atlas=null
	check(Fire.texture()==Fire.ATLAS,"Preview closes with selected game flame restored")
	print("Bonfire alternatives audit failures ",failures)
	quit(failures)
