extends SceneTree
# Real campaign encounter with one owned lit lamp at noon and midnight.
const Gear=preload("res://equipment_data.gd")
const Wild=preload("res://expedition/wilderness_floor.gd")
const Grade=preload("res://outdoor_light.gd")
var checks:=0
var failures:=0
func check(ok:bool,words:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",words)
	if not ok:failures+=1
func _initialize()->void:
	run.call_deferred()
func settle()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

func apply_sky(demo,stage,minutes:float)->void:
	demo.run.minutes=minutes
	stage._process(.01)
	stage.painting._bind_lamps(stage.player)
	stage.painting.queue_redraw()
	await settle()

func ground_samples(stage,day:Image,night:Image,torch:Image)->Dictionary:
	# Use the exact native registered materials to exclude actor/prop pixels.
	var tags:Image=stage.surface_buffer.get_texture().get_image()
	var center:Vector2=(stage.player+stage.painting.position)*.5
	var near_sum:=Vector3.ZERO
	var night_sum:=Vector3.ZERO
	var lit_sum:=Vector3.ZERO
	var near_count:=0
	var far_change:=0.
	var far_count:=0
	var gain_count:=0
	var visible:=Rect2i(Vector2i((center-stage.view_size*.25).floor()),Vector2i((stage.view_size*.5).ceil()))
	var extent:=visible.intersection(Rect2i(Vector2i.ZERO,tags.get_size()))
	var groups:Dictionary={}
	for y in range(extent.position.y,extent.end.y,4):
		for x in range(extent.position.x,extent.end.x,4):
			var code:=tags.get_pixel(x,y).to_rgba32()
			groups[code]=int(groups.get(code,0))+1
	var ordered:Array=groups.keys()
	ordered.sort_custom(func(a,b):return int(groups[a])>int(groups[b]))
	var ground_tag:Color=Color.hex(int(ordered[0]))
	print("Native world/material viewport ",tags.get_size()," visible ",extent," dominant pigment tag ",ground_tag)
	for y in range(extent.position.y,extent.end.y,2):
		for x in range(extent.position.x,extent.end.x,2):
			var p:=Vector2i(x,y)
			var radius:=Vector2(p).distance_to(center)
			# Plain ground in the native foreground/between tree art.
			var tag:=tags.get_pixelv(p)
			if tag.to_rgba32()!=ground_tag.to_rgba32():continue
			if radius>=25. and radius<62.:
				var a:=day.get_pixelv(p)
				var b:=night.get_pixelv(p)
				var c:=torch.get_pixelv(p)
				near_sum+=Vector3(a.r,a.g,a.b)
				night_sum+=Vector3(b.r,b.g,b.b)
				lit_sum+=Vector3(c.r,c.g,c.b)
				near_count+=1
				if c.get_luminance()>b.get_luminance()+.04:gain_count+=1
			elif radius>164. and radius<210.:
				var a:=night.get_pixelv(p)
				var b:=torch.get_pixelv(p)
				far_change+=absf(a.get_luminance()-b.get_luminance())
				far_count+=1
	var divisor:=maxi(1,near_count)
	return {"day":near_sum/divisor,"night":night_sum/divisor,"lamp":lit_sum/divisor,"near_count":near_count,"gained":gain_count,"far_mean":far_change/maxi(1,far_count),"far_count":far_count}

func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await settle()
	var flow=current_scene
	flow.open_destination("expedition")
	await settle()
	var demo=flow.active
	demo.store.directory="user://outdoor-night-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	demo.set_process(false)
	var gear:Gear=demo.inventory
	gear.add_to_backpack("lantern")
	gear.move("lantern","accessories")
	gear.lantern_enabled=true
	var encounter:Dictionary={"seed":42,"terrain":"forest","approach":Vector2.RIGHT,"return_position":Vector2(100,100),"return_zoom":1,"state":Wild.new_state()}
	demo.run.minutes=720.
	demo._enter_wilderness(encounter,"entry")
	await settle()
	var stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	stage.mouse_in_window=false
	stage.player=stage.plan.bounds.get_center()
	stage.direction=Vector2.RIGHT
	stage.settings.distance=16.
	stage.zoom_distance=-1.
	stage._set_distance(1.)
	check(stage is Wild and gear.lantern_mounted(),"Real outdoor expedition retains its mounted equipment")
	await apply_sky(demo,stage,720.)
	check(stage.daylight()==1. and stage.light_burn_seconds(10.)==0. and stage.light.get_shader_parameter("wick")==Vector3.ZERO and int(stage.light.get_shader_parameter("actor_shadow_count"))==0 and int(stage.light.get_shader_parameter("hero_lamp_count"))==0,"Full daylight has only sunlight, no fuel or carried/actor light")
	var noon:Image
	if DisplayServer.get_name()!="headless":
		noon=stage.lit.get_texture().get_image()
		check(not stage.painting.outdoor_shadow_records.is_empty(),"Daytime uses exact native solar projections")
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-forest-noon.png"))
	await apply_sky(demo,stage,1020.)
	var dusk:=Grade.grade(1020.)
	check(stage.daylight()>0. and stage.daylight()<1. and stage.light_burn_seconds(10.)>0. and stage.light_burn_seconds(10.)<10. and stage.light.get_shader_parameter("outdoor_grade")==Vector4(dusk.r,dusk.g,dusk.b,dusk.a),"Dusk continuously blends sunlight, sunset hue and local lamp intensity")
	if DisplayServer.get_name()!="headless":
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-forest-sunset.png"))
	gear.lantern_enabled=false
	await apply_sky(demo,stage,0.)
	check(stage.daylight()==0. and stage.light_burn_seconds(10.)==10. and stage.ambient_light()>0. and int(stage.light.get_shader_parameter("hero_lamp_count"))==0 and stage.light.get_shader_parameter("wick")==Vector3.ZERO,"Extinguished midnight lamp leaves moon ambient only")
	var ambient:Image
	if DisplayServer.get_name()!="headless":
		ambient=stage.lit.get_texture().get_image()
		check(stage.painting.outdoor_shadow_records.is_empty(),"No solar shadow is drawn in complete darkness")
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-forest-moon.png"))
	gear.lantern_enabled=true
	await apply_sky(demo,stage,0.)
	check(stage.light.get_shader_parameter("wick").z>0. and int(stage.light.get_shader_parameter("hero_lamp_count"))==1,"Nighttime uses real equipped dungeon light and body illumination")
	check(int(stage.light.get_shader_parameter("actor_shadow_count"))>0 and int(stage.light.get_shader_parameter("solid_prop_count"))>=28,"Native actor and tree/prop shadow blockers participate after dark")
	if DisplayServer.get_name()!="headless":
		var lamp:Image=stage.lit.get_texture().get_image()
		var result:=ground_samples(stage,noon,ambient,lamp)
		print("Outdoor native ground samples: ",result)
		check(result.near_count>100 and result.night.z>result.night.x and result.day.length()>result.night.length(),"Moonlit ground is visible and blue, day remains brighter")
		check(result.gained>result.near_count*.25 and result.lamp.x>result.night.x+.04 and result.lamp.x>result.lamp.z,"Actual mounted lantern restores warm local light")
		check(result.far_count>100 and result.far_mean<.04,"Distant moonlit cells do not brighten with equipped lamp")
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-forest-night-lamp.png"))
	await apply_sky(demo,stage,1440.+720.)
	check(stage.daylight()==1. and stage.light.get_shader_parameter("wick")==Vector3.ZERO and int(stage.light.get_shader_parameter("actor_shadow_count"))==0,"Next noon restores exact full daylight lighting path")
	check(demo.run.minutes==2160.,"Clock follows saved campaign minutes without changing time on render")
	print("Outdoor combat night audit: ",checks," checks, failures ",failures)
	quit(failures)
