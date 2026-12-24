extends SceneTree
const CampFlame = preload("res://camp_flame.gd")
const WildernessArt=preload("res://expedition/wilderness_art.gd")

const Calendar=preload("res://expedition/run_calendar.gd")
const World=preload("res://world_view.gd")
const Village=preload("res://village_view.gd")
const Region=preload("res://world_region.gd")
var failures:=0

func check(ok:bool, words:String)->void:
	print("PASS " if ok else "FAIL ",words)
	if not ok: failures+=1

func _initialize()->void:
	call_deferred("_test")

func _press(keycode:int)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=keycode
	event.pressed=true
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event,true)

func _wait_camp(demo, opened:bool)->bool:
	var until:=Time.get_ticks_msec()+4000
	while Time.get_ticks_msec()<until:
		var exists:=is_instance_valid(demo.surface_camp)
		if opened and exists and not demo.surface_camp.transitioning: return true
		if not opened and not exists: return true
		await process_frame
	return false

func _test()->void:
	check(Calendar.label(360.)=="Day 1   |   Monday, 21 February   |   6 AM","Campaign begins Monday 21 February")
	check(Calendar.label(7.*1440.+360.)=="Day 8   |   Monday, 28 February   |   6 AM","Week rollover stays Monday")
	check(Calendar.label(8.*1440.+360.)=="Day 9   |   Tuesday, 1 March   |   6 AM","Month rollover is deterministic")
	check(Calendar.hour_label(0.)=="12 AM" and Calendar.hour_label(719.99)=="11 AM" and Calendar.hour_label(720.)=="12 PM" and Calendar.hour_label(1439.99)=="11 PM" and Calendar.hour_label(1440.)=="12 AM","Whole-hour clock handles noon, midnight and the final minute")
	var year:=Calendar.date(373.*1440.)
	check(year.year==1404 and year.month==2 and year.day==29,"Gregorian leap day is preserved")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	var demo=flow.active
	demo.store.directory="user://world-surface-camp-regression"
	demo.seed_text="42"
	demo._start_run()
	check(demo.run.location=="town" and demo.date_hud.visible and demo.date_hud.text.begins_with("Day 1"),"Town Map date visible with debug readouts off")
	_press(KEY_C)
	await process_frame
	check(not is_instance_valid(demo.surface_camp),"C does not camp in Town")
	demo._travel("world")
	await process_frame
	var world=demo.stage
	check(world is World and demo.date_hud.visible,"World Map date visible")
	demo.run.minutes=1439.
	demo._process(1.)
	demo._update_hud()
	check(demo.date_hud.text=="Day 2   |   Tuesday, 22 February   |   12 AM","HUD advances across midnight from the run clock")
	var site_list:Array=world.landmarks.filter(func(site):return site.kind=="village")
	check(site_list.size()==5 and site_list.map(func(site):return site.label)==["Village A","Village B","Village C","Village D","Village E"],"All five village POIs have stable provisional labels")
	# Village local coordinates and exact return point are kept separately.
	for index in site_list.size():
		world=demo.stage
		var site:Dictionary=site_list[index]
		var return_at:Vector2=world.region.valid_arrival(site.position+Vector2(6.,4.))
		world.player=return_at
		world._update_camera()
		if index%2==0:
			_press(KEY_SPACE)
		else:
			var click:=InputEventMouseButton.new()
			click.button_index=MOUSE_BUTTON_LEFT
			click.pressed=true
			click.position=(site.position-world.camera_offset)*world.zoom
			world._gui_input(click)
		await process_frame
		await process_frame
		check(demo.run.location=="village" and not is_instance_valid(demo.stage.prompt_layer),"%s accepts nearby input without confirmation"%site.label)
		check(demo.run.location=="village" and demo.stage is Village and demo.stage.village_label==site.label and demo.date_hud.visible,"%s opens reusable Village Map with calendar"%site.label)
		check(demo.run.village_world_return==return_at,"%s retains exact overland arrival"%site.label)
		if index==0:
			demo.stage.player=demo.stage.landmarks[0].position+Vector2(4,8)
			demo.checkpoint()
			var local_return:Vector2=demo.stage.player
			demo._resume_slot(1)
			check(demo.stage is Village and demo.stage.player==local_return and demo.stage.village_label==site.label,"Village ID, position and calendar survive saved-run reopen")
			_press(KEY_ENTER)
			await process_frame
			await process_frame
			check(demo.surface_service=="supplies" and not is_instance_valid(demo.stage.prompt_layer),"Village provisioner accepts Enter directly")
			var prior:int=demo.run.food
			check(demo.surface_service=="supplies" and demo.buy_supply("food") and demo.run.food==prior+1,"Village provisioner supplies real run inventory")
			demo._leave_supplies()
			_press(KEY_C)
			await process_frame
			check(not is_instance_valid(demo.surface_camp),"C does not camp inside a village")
		demo.stage.player=demo.stage.landmarks[1].position
		_press(KEY_SPACE)
		await process_frame
		await process_frame
		check(demo.stage is World and not is_instance_valid(demo.stage.prompt_layer),"%s exit travels directly"%site.label)
		check(demo.stage is World and demo.stage.player==return_at,"%s returns to exact world position"%site.label)
	# Camps are intentionally transient overlays: they freeze the current
	# scene, checkpoint the world coordinates and leave no duplicate map.
	world=demo.stage
	var at:Vector2=world.player
	demo.pause_stage()
	_press(KEY_C)
	await process_frame
	check(not is_instance_valid(demo.surface_camp),"C cannot start a second camp while paused")
	demo.resume_stage()
	_press(KEY_C)
	await process_frame
	await process_frame
	check(is_instance_valid(demo.surface_camp) and demo.suspended and demo.surface_camp.transitioning,"World C starts an actual fade and pauses travel")
	var surface_started:=Time.get_ticks_msec()+4000
	var lowering_seen:=false
	while Time.get_ticks_msec()<surface_started:
		if is_instance_valid(demo.surface_camp) and demo.surface_camp.scene_visible and demo.surface_camp.surface_pose_amount>.25 and demo.surface_camp.surface_pose_amount<.85:
			lowering_seen=true
			break
		await process_frame
	check(lowering_seen,"Field camp avatar visibly lowers during its entrance")
	check(await _wait_camp(demo,true),"Fade finishes with field camp menu")
	var camp=demo.surface_camp
	check(camp.date_hud.visible and camp.date_hud.text==Calendar.label(demo.run.minutes),"Field camp displays the same whole-hour calendar as travel")
	var stopped:float=demo.run.minutes
	demo._process(10.)
	check(demo.run.minutes==stopped and demo.stage==world and demo.stage.player==at,"Camp keeps the stage, clock and position frozen")
	var frame:Image=camp.render_native_frame(0.35)
	check(camp.surface_pose_amount>=.999 and camp.rig.j.clip in ["Sit","SitDown"] and camp.rig.primary.is_empty() and camp.rig.secondary.is_empty() and camp.rig.torch_cores.is_empty(),"Actual field camp renderer settles seated with no held flame")
	check(camp.NATIVE==Vector2i(240,135) and camp.SEAT_BOUNDS.size==Vector2i(176,99)*2 and camp.KNIGHT_AT.x>camp.FIRE_AT.x and camp.KNIGHT_AT.y<camp.FIRE_AT.y and int(camp.rig.j.side)==camp.KNIGHT_HEADING*2 and camp.KNIGHT_HEADING==3 and camp.title_label.text.is_empty() and not camp.title_label.visible and not camp.menu.find_children("*","Label",true,false).any(func(label:Label):return label.visible and not label.text.is_empty()),"Field camp frames a wider native clearing with knight northeast facing SW and no title or flavor text")
	# Compare the actual camp pigment to the exact combat plains generator,
	# then compare unlit corners at day/night and nearest enlarged ground.
	var extent:=Rect2(Vector2.ZERO,Vector2(camp.NATIVE)*2.)
	var combat_grass:Image=WildernessArt.ground({"seed":camp.seed_value,"terrain":"plains","axis":Vector2.RIGHT,"bounds":extent},extent).get_image()
	var native_grass:Image=camp.make_grass(camp.seed_value)
	check(native_grass.get_size()==camp.NATIVE and native_grass.get_data()==combat_grass.get_data(),"Field camp samples the exact combat plains terrain pigment one texel per native pixel")
	# Check every native cell against a separately composed equal mixture at
	# both daylight endpoints. The actual field ground is checked separately
	# in all transparent campsite pixels, before whole-scene magnification.
	var midpoint_errors:=0
	var visibly_mixed:=0
	for time in [0.,720.]:
		var old:Image=camp.legacy_grass(camp.seed_value,time)
		var combat:Image=camp.lit_combat_grass(camp.seed_value,time)
		var mixed:Image=camp.blended_grass(camp.seed_value,time)
		for y in camp.NATIVE.y:
			for x in camp.NATIVE.x:
				var a:=old.get_pixel(x,y)
				var b:=combat.get_pixel(x,y)
				var c:=mixed.get_pixel(x,y)
				if c!=a and c!=b: visibly_mixed+=1
				if 2*c.r8-a.r8-b.r8 not in [0,1] or 2*c.g8-a.g8-b.g8 not in [0,1] or 2*c.b8-a.b8-b.b8 not in [0,1] or 2*c.a8-a.a8-b.a8 not in [0,1]: midpoint_errors+=1
	print("Grass blend errors ",midpoint_errors," / mixed texels ",visibly_mixed)
	check(midpoint_errors==0 and visibly_mixed>camp.NATIVE.x*camp.NATIVE.y,"Every grass pixel is exactly the 50/50 midpoint of historical and combat grass at daylight and midnight")
	var day:Image=camp.blended_grass(camp.seed_value,720.)
	var night:Image=camp.blended_grass(camp.seed_value,0.)
	var twilight:Image=camp.blended_grass(camp.seed_value,420.)
	var corner:=Vector2i(12,8)
	check(night.get_pixelv(corner).get_luminance()<twilight.get_pixelv(corner).get_luminance() and twilight.get_pixelv(corner).get_luminance()<day.get_pixelv(corner).get_luminance() and combat_grass.get_data()==native_grass.get_data(),"Blended grass fades at dusk/night and never mutates the immutable combat pigment")
	var actual_mix:Image=camp.blended_grass(camp.seed_value,camp.minutes)
	var decal:Image=camp.CAMP_GROUND.get_image()
	var decal_rect:=Rect2i(camp.camp_ground_origin(),decal.get_size())
	var actual_mismatch:=0
	for y in camp.NATIVE.y:
		for x in camp.NATIVE.x:
			var p:=Vector2i(x,y)
			if decal_rect.has_point(p) and decal.get_pixelv(p-decal_rect.position).a>0.: continue
			if camp.ground.get_pixelv(p)!=actual_mix.get_pixelv(p): actual_mismatch+=1
	check(actual_mismatch==0,"Actual field camp ground uses the exact blend at every cell unoccupied by campsite decal")
	var fine:Image=camp.cached_ground_fine
	var corner_match:=true
	for dy in 2:
		for dx in 2: corner_match=corner_match and fine.get_pixelv(corner*2+Vector2i(dx,dy))==camp.ground.get_pixelv(corner)
	check(corner_match,"Blended grass remains one identical 2x2 fine-pixel block per native texel in the actual cached camp composition")
	var production:Image=camp.CAMP_GROUND.get_image()
	var tinted:Image=camp.camp_ground_art(camp.minutes)
	var origin:Vector2i=camp.camp_ground_origin()
	var matching:=true
	var bedroll_pixels:=0
	var alpha_errors:=0
	var ground_errors:=0
	var frame_errors:=0
	for y in production.get_height():
		for x in production.get_width():
			var original_pixel:=production.get_pixel(x,y)
			var colored:=tinted.get_pixel(x,y)
			if original_pixel.a!=colored.a: alpha_errors+=1; matching=false
			if original_pixel.a==1. and camp.ground.get_pixelv(origin+Vector2i(x,y))!=colored:
				if ground_errors==0: print("Sample native pixel ",Vector2i(x,y)," source ",original_pixel.to_html()," tinted ",colored.to_html()," ground ",camp.ground.get_pixelv(origin+Vector2i(x,y)).to_html()," clock ",camp.minutes)
				ground_errors+=1
				matching=false
			# The far right bedroll is outside the flame/knight footprints.
			# It must be enlarged only as part of the complete native scene.
			if original_pixel.a==1. and x>=55:
				bedroll_pixels+=1
				var at2:Vector2i=(origin+Vector2i(x,y))*2
				for dy in 2:
					for dx in 2:
						if frame.get_pixelv(at2+Vector2i(dx,dy))!=colored: frame_errors+=1; matching=false
	print("Camp native alpha/ground/frame errors ",alpha_errors," / ",ground_errors," / ",frame_errors," bedroll ",bedroll_pixels," origin ",origin," source ",production.get_size())
	check(matching and production.get_size()==Vector2i(72,48) and origin+production.get_size()/2==camp.FIRE_AT and bedroll_pixels>=50,"Field camp uses the complete production dungeon decal with matching native hearth, alpha and bedroll pixels")
	var different:Image=camp.render_native_frame(0.72)
	check(frame.get_size()==camp.NATIVE*2 and frame.get_data()!=different.get_data(),"Native camp image preserves pixel grid and animated fire")
	var base:Image=camp.cached_base_scene
	var ground_base:Image=camp.cached_ground_fine
	var start_us:=Time.get_ticks_usec()
	for step in range(84): camp.render_native_frame(15.+float(step)/CampFlame.FPS)
	var average_ms:=float(Time.get_ticks_usec()-start_us)/84./1000.
	print("Cached surface camp frame average: ",average_ms," ms at 21fps native cadence")
	check(camp.cached_base_scene==base and camp.cached_ground_fine==ground_base and average_ms<30.,"Static ground and seated knight are cached; small animated flame composition remains below the 21fps frame budget")
	if OS.get_cmdline_user_args().size()>0:
		frame.resize(frame.get_width()*4,frame.get_height()*4,Image.INTERPOLATE_NEAREST)
		frame.save_png(OS.get_cmdline_user_args()[0].path_join("field-camp.png"))
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("field-camp-menu.png"))
			camp.menu.hide()
			camp.title_label.hide()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("field-camp-gameplay.png"))
			camp.menu.show()
			camp.title_label.show()
	camp.exit_button.pressed.emit()
	var surface_exit:=Time.get_ticks_msec()+4000
	var rising_seen:=false
	while Time.get_ticks_msec()<surface_exit:
		if is_instance_valid(camp) and camp.scene_visible and camp.surface_pose_amount>.25 and camp.surface_pose_amount<.80:
			rising_seen=true
			break
		await process_frame
	check(rising_seen,"Field camp avatar visibly stands before its exit fade")
	check(await _wait_camp(demo,false) and demo.stage==world and demo.stage.player==at and not demo.suspended,"Exit Camp fades back to the same world location")
	# Rest is the existing actual sleep mechanic, and must checkpoint the
	# restored health/stamina and the next day rather than change maps.
	demo.run.minutes=1440.+23.*60.
	demo.run.hp=37
	demo.run.stamina=24.
	_press(KEY_C)
	await process_frame
	check(await _wait_camp(demo,true),"Second camp opens normally")
	camp=demo.surface_camp
	var old_time:float=demo.run.minutes
	var old_hp:float=demo.run.hp
	var old_stamina:float=demo.run.stamina
	var expected_wake:float=demo.camp_sleep_plan().wake
	camp.rest_button.pressed.emit()
	camp.request_rest()
	camp.request_exit()
	var fade_down:=false
	var pre_black:=false
	var restored_black:=false
	var fade_up:=false
	var invalid_change:=false
	var first_change:=false
	var checked_black:=false
	var until:=Time.get_ticks_msec()+4000
	while Time.get_ticks_msec()<until and is_instance_valid(camp):
		var opacity:float=camp.fade.color.a
		var changed:bool=demo.run.minutes!=old_time
		if not changed and opacity>.05 and opacity<.95: fade_down=true
		if not changed and opacity>=.999: pre_black=true
		if opacity>=.999 and not checked_black and DisplayServer.get_name()!="headless":
			checked_black=true
			await RenderingServer.frame_post_draw
			var shot:Image=root.get_texture().get_image()
			var mean:=0.
			var samples:=0
			for y in range(0,shot.get_height(),12):
				for x in range(0,shot.get_width(),12):
					mean+=shot.get_pixel(x,y).get_luminance()
					samples+=1
			check(mean/maxi(samples,1)<.01,"Actual field rest blackout obscures the rendered scene and HUD")
			if not OS.get_cmdline_user_args().is_empty(): shot.save_png(OS.get_cmdline_user_args()[0].path_join("field-rest-black.png"))
		if not changed and (demo.run.hp!=old_hp or demo.run.stamina!=old_stamina): invalid_change=true
		if changed and not first_change:
			first_change=true
			if opacity<.999: invalid_change=true
		if changed and opacity>=.999 and demo.run.hp==100 and demo.run.stamina==100.: restored_black=true
		if changed and opacity>.05 and opacity<.95 and not camp.scene_visible: fade_up=true
		await process_frame
	check(fade_down and pre_black and restored_black and fade_up and not invalid_change,"Overland sleep restores health, stamina and dawn only at full black, then reveals world travel")
	check(await _wait_camp(demo,false) and demo.status.is_empty() and demo.notice_time==0.,"Rest Until Sunrise closes camp after saving, without a success popup")
	if DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().is_empty():
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("field-rest-dawn.png"))
	var saved:Dictionary=demo.store.load_slot(1)
	check(saved.minutes==expected_wake and saved.last_rest==expected_wake and saved.hp==100 and saved.stamina==100.,"Sleep advances to computed full recovery wake, replenishes physiology and checkpoints")
	check(demo.date_hud.visible and demo.date_hud.text==preload("res://expedition/run_calendar.gd").label(expected_wake),"Sunrise immediately updates calendar HUD")
	check(saved.location=="world" and saved.map_position==at and demo.stage==world,"Camp save remains an exact overworld location")
	_press(KEY_C)
	await process_frame
	check(await _wait_camp(demo,true),"Camp opens after sunrise")
	if DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().is_empty():
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("field-camp-day-menu.png"))
	demo.checkpoint()
	demo._resume_slot(1)
	check(not is_instance_valid(demo.surface_camp) and demo.stage is World and demo.stage.player==at and not demo.suspended,"Reopening a save from camp resumes the exact world location")
	# The map editor is a separate World view and has no camp signal hookup.
	demo.teleport("map_editor")
	await process_frame
	_press(KEY_C)
	await process_frame
	check(not is_instance_valid(demo.surface_camp),"C does not camp in the map editor")
	demo.escape()
	check(not demo.suspended,"World resumes after closing the editor")
	print("Surface travel audit failures ",failures)
	quit(failures)
