extends SceneTree

const Female=preload("res://female_studio_rig.gd")
const Store=preload("res://expedition/run_store.gd")
var failures:=0
var checks:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok: failures+=1
func mat_eq(a:Color,b:Color)->bool:
	return a.a>.99 and absf(a.r-b.r)<.0045 and absf(a.g-b.g)<.0045 and absf(a.b-b.b)<.0045
func valid_native(r:Female)->bool:
	var box:=r.pixels.get_used_rect().merge(r.relief.get_used_rect())
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var a:=r.pixels.get_pixel(x,y).a
			var b:=r.relief.get_pixel(x,y).a
			if a!=b or (a!=0. and a!=1.): return false
	return box.size.x<=34 and box.size.y<=44 and box.end.y<=Female.ANCHOR.y+7
func material_at(r:Female,at:Vector2)->Color:
	return r.relief.get_pixelv(Female.ANCHOR+Vector2i(at.round()))
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual Studio render: "+name)
func run()->void:
	var r:=Female.new()
	var native:=true
	var opening:=true
	var border:=true
	var modest_rear:=true
	var habit_closed:=true
	var actual_opening:=true
	var count:=0
	for heading in range(8):
		for clip in ["Idle","Walk","Pray","Sit"]:
			for frame in range(Female.MOTIONS[clip]):
				r.look.garment="medieval_dress"
				r.last=[]
				r.render(clip,frame,heading)
				native=native and valid_native(r)
				count+=1
				var torso:=Vector2(r.j.torso)+Vector2.DOWN
				if clip=="Idle" and frame in [2,3]: torso.y-=1.
				var fore:=Vector2(r.j.fore)
				var rear:=fore.y<-.4
				var forward:=Vector2.UP if rear else fore
				var profile:=absf(forward.x)>.95
				var cx:=roundi(forward.x*(2. if profile else 1.4))
				# The actual frontal view must expose skin and a colored
				# dress row; no leftover linen panel at the neckline.
				if heading==2 and clip!="Pray":
					actual_opening=actual_opening and mat_eq(material_at(r,torso+Vector2(0,0)),Female.SKIN_MAT) and mat_eq(material_at(r,torso+Vector2(0,1)),Female.CLOTH_MAT)
				# Inspect exact solved garment plane before natural hair,
				# cowl, prayer hands or near sleeve occlusion.
				r.pixels.fill(Color.TRANSPARENT)
				r.relief.fill(Color.TRANSPARENT)
				r.bodice(torso,forward)
				if rear:
					modest_rear=modest_rear and mat_eq(material_at(r,torso+Vector2(0,-2)),Female.SKIN_MAT) and mat_eq(material_at(r,torso+Vector2(0,0)),Female.CLOTH_MAT)
				else:
					for y in range(-3,0 if profile else 1):
						opening=opening and mat_eq(material_at(r,torso+Vector2(cx,y)),Female.SKIN_MAT)
					border=border and mat_eq(material_at(r,torso+Vector2(cx,0 if profile else 1)),Female.CLOTH_MAT)
					if profile:
						border=border and mat_eq(material_at(r,torso+Vector2(-signf(fore.x),-4)),Female.CLOTH_MAT)
				r.look.garment="nun_habit_black"
				r.pixels.fill(Color.TRANSPARENT)
				r.relief.fill(Color.TRANSPARENT)
				r.bodice(torso,forward)
				habit_closed=habit_closed and mat_eq(material_at(r,torso+Vector2(cx,0)),Female.CLOTH_MAT)
	check(count==112 and native,"All 112 female Idle/Walk/Pray/Sit directional frames retain binary native art/material coverage")
	check(opening and actual_opening,"Ordinary front/profile neckline exposes real skin from the throat to upper chest, including actual frontal frames")
	check(border,"Single uninterrupted dress-pigment row closes each front neckline beneath exposed skin")
	check(modest_rear,"North and rear diagonals preserve a modest exposed nape rather than a lowered rear chest opening")
	check(habit_closed,"Nun habit remains fully covered; its neckline was not modified")
	var colors_ok:=true
	var seen:Dictionary={}
	for tone in range(Female.SKIN.size()):
		r.look.garment="medieval_dress"
		r.look.skin=tone
		r.render("Idle",0,2)
		var torso:=Vector2(r.j.torso)+Vector2.DOWN
		var point:=Female.ANCHOR+Vector2i(torso.round())
		colors_ok=colors_ok and mat_eq(r.relief.get_pixelv(point),Female.SKIN_MAT)
		seen[r.pixels.get_pixelv(point)]=true
	check(colors_ok and seen.size()==3,"All three skin tones apply to the real exposed neckline")
	# Actual game entry, using a fresh temporary profile only.
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://female-neckline-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var live=demo.stage
	live.crt=false
	demo.pause_stage()
	var old_profile:Dictionary=Store.export_inventory(demo.inventory).duplicate(true)
	var old_player:Vector2=live.player
	demo._open_settings(true)
	var menu=flow.tuning
	menu.open_studio()
	await process_frame
	var studio=menu.studio
	studio._set_body_type("female")
	studio.playing=false
	studio.motion_picker.select(studio.motion_values.find("Idle"))
	studio.motion_picker.item_selected.emit(studio.motion_values.find("Idle"))
	studio.heading=2
	studio.direction.select(2)
	studio.clock=0.
	studio._process(0.)
	await capture("female-neckline-front-studio.png")
	studio.heading=1
	studio.direction.select(1)
	studio._process(0.)
	await capture("female-neckline-diagonal-studio.png")
	studio.heading=0
	studio.direction.select(0)
	studio._process(0.)
	await capture("female-neckline-profile-studio.png")
	studio.heading=2
	studio.direction.select(2)
	studio.layer_selectors["female_body"].select_layer("apron",true)
	studio._process(0.)
	await capture("female-neckline-apron-studio.png")
	check(Store.export_inventory(demo.inventory)==old_profile and live.player==old_player,"Actual Studio neckline rendering leaves live profile, equipment and player unchanged")
	print("Female neckline audit ",checks," checks, ",failures," failures")
	quit(failures)
