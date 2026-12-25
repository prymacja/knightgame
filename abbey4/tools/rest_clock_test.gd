extends SceneTree
const Calendar=preload("res://expedition/run_calendar.gd")
const World=preload("res://world_view.gd")
const Daylight=preload("res://roof_fissures.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok: failures+=1
func _initialize()->void:
	run.call_deferred()
func frame()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
func bed_button(demo)->Button:
	for b in demo.dialog.find_children("*","Button",true,false):
		if b.text.begins_with("Sleep"): return b
	return null
func wait_fade(demo)->bool:
	var until:=Time.get_ticks_msec()+4000
	while Time.get_ticks_msec()<until:
		if not is_instance_valid(demo.dialog_rest_fade): return true
		await process_frame
	return false
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))
func run()->void:
	# Explicit next calendar day for every boundary, even before 08:00.
	for pair in [[0.,1920.],[315.,1920.],[479.99,1920.],[480.,1920.],[1439.99,1920.],[1440.,3360.],[1440.+479.,3360.],[2880.+1300.,4800.]]:
		check(Calendar.next_rest_morning(pair[0])==pair[1],"Calendar rest "+str(pair[0])+" -> "+str(pair[1]))
	check(Store.START_TIME==360.,"New runs retain original 06:00 start; only resting changed")
	check(Daylight.daylight(480.)>0. and World.night_factor(480.)<.6,"08:00 next-day clock uses the actual seasonal winter morning")
	change_scene_to_file("res://game_flow.tscn")
	await frame()
	var flow=current_scene
	flow.open_destination("expedition")
	await frame()
	var demo=flow.active
	demo.store.directory="user://rest-clock-0800-regression"
	demo.seed_text="42"
	demo._start_run()
	await frame()
	# The real Tavern menu, with an early-morning clock (not today's sunrise).
	demo.teleport("tavern")
	await frame()
	var stage=demo.stage
	var position:Vector2=stage.player
	demo.run.minutes=1440.+315.
	demo.run.last_rest=1440.+60.
	demo.run.hp=41
	demo.run.stamina=23.
	demo.inventory.gold=20
	demo._update_hud()
	var bed:=bed_button(demo)
	check(is_instance_valid(bed) and not bed.disabled and not demo.dialog.find_children("*","Label",true,false).any(func(label:Label):return label.text.contains("A bed restores")),"Real Tavern sleep button enabled without explanatory text")
	await capture("rest-tavern-before")
	var old_time:float=demo.run.minutes
	bed.pressed.emit()
	bed.pressed.emit()
	demo.escape()
	check(demo.suspended and is_instance_valid(demo.dialog_rest_fade) and demo.run.minutes==old_time and demo.inventory.gold==20,"Sleep begins blackout, ignores duplicate click and Escape, no immediate time or fee")
	var fade_down:=false
	var pre_black:=false
	var restored_black:=false
	var fade_up:=false
	var invalid:=false
	var captured:=false
	var until:=Time.get_ticks_msec()+4000
	while Time.get_ticks_msec()<until and is_instance_valid(demo.dialog_rest_fade):
		var opacity:float=demo.dialog_rest_fade.color.a
		var changed:bool=demo.run.minutes!=old_time
		if not changed and opacity>.05 and opacity<.95: fade_down=true
		if not changed and opacity>=.999: pre_black=true
		if not changed and (demo.run.hp!=41 or demo.run.stamina!=23. or demo.inventory.gold!=20): invalid=true
		if changed and not restored_black and opacity<.999: invalid=true
		if changed and opacity>=.999 and demo.run.minutes==3360. and demo.run.hp==100 and demo.run.stamina==100. and demo.inventory.gold==18:
			restored_black=true
			if not captured:
				captured=true
				await capture("rest-tavern-black")
		if changed and opacity>.05 and opacity<.95 and not is_instance_valid(demo.dialog): fade_up=true
		await process_frame
	check(fade_down and pre_black and restored_black and fade_up and not invalid,"Actual Tavern fee, health, stamina and next-day clock change only at full black; smooth fade back")
	check(not is_instance_valid(demo.dialog_rest_fade) and not demo.suspended and demo.stage==stage and demo.stage.player==position and demo.notice_time==0. and demo.status.is_empty(),"Tavern rest returns to exact location without success popup or stuck fade")
	var saved:Dictionary=demo.store.load_slot(1)
	check(saved.minutes==3360. and saved.last_rest==3360. and saved.hp==100 and saved.stamina==100. and saved.location=="town" and saved.map_position==position,"Tavern saves exact 08:00 next calendar day and physiology/location")
	check(demo.date_hud.text==Calendar.surface_label(3360.) and demo.hud.text.contains("08:00"),"Calendar and clock display immediately reflect the next day")
	await capture("rest-tavern-after")
	demo._resume_slot(1)
	check(demo.run.minutes==3360. and demo.run.last_rest==3360. and demo.inventory.gold==18 and demo.run.hp==100,"Reload preserves exact 08:00 and paid bed fee")
	# Simulate a checkpoint failure via a disposable existing file, not a
	# real save; rollback includes the gold, clock and recovery.
	demo.teleport("tavern")
	await frame()
	demo.run.minutes=1440.+1440.+480.
	demo.run.last_rest=demo.run.minutes-90.
	demo.run.hp=57
	demo.run.stamina=35.
	var old_rest:float=demo.run.last_rest
	var old_dir:String=demo.store.directory
	demo.store.directory=old_dir.path_join("run_1.cfg")
	bed=bed_button(demo)
	bed.pressed.emit()
	check(await wait_fade(demo),"Failed bed checkpoint completes its return fade")
	check(demo.run.minutes==3360. and demo.run.last_rest==old_rest and demo.run.hp==57 and demo.run.stamina==35. and demo.inventory.gold==18 and demo.suspended and demo.error_label.visible,"Failed bed save rolls back gold, time and physiology, reopening same Tavern with local error")
	check(is_instance_valid(bed_button(demo)) and not bed_button(demo).disabled,"Failed bed save enables retry once fade finishes")
	demo.store.directory=old_dir
	bed_button(demo).pressed.emit()
	check(await wait_fade(demo),"Retry after failed save completes")
	saved=demo.store.load_slot(1)
	check(saved.minutes==4800. and saved.last_rest==4800. and demo.inventory.gold==16,"Rest at exactly 08:00 still goes to next day, charging the fee once")
	demo.teleport("world")
	await frame()
	check(demo.stage is World and demo.stage.night_tint()==preload("res://outdoor_light.gd").grade(float(demo.run.minutes)) and demo.date_hud.text.begins_with("Day 4"),"Actual World Map uses same restored seasonal morning clock and calendar")
	await capture("rest-world-morning")
	print("Rest clock audit: ",checks," checks; ",failures," failures")
	quit(failures)
