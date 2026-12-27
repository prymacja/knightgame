extends SceneTree
const Calendar=preload("res://expedition/run_calendar.gd")
const Grade=preload("res://outdoor_light.gd")
const Roof=preload("res://roof_fissures.gd")
const Art=preload("res://expedition/wilderness_art.gd")
const Dial=preload("res://expedition/day_night_dial.gd")
const HorseDrive=preload("res://horse_drive.gd")
var checks:=0
var failures:=0
var out:=""
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func _initialize()->void:
	run.call_deferred()

func settle()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

func motion(pressed:bool)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_D
	event.pressed=pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func save_frame(demo,minutes:float,name:String)->void:
	demo.run.minutes=minutes
	demo._update_hud()
	demo.stage.queue_redraw()
	await settle()
	if DisplayServer.get_name()!="headless" and not out.is_empty():root.get_texture().get_image().save_png(out.path_join(name+".png"))

func run()->void:
	out=OS.get_temp_dir().path_join("knight-calendar-audit")
	DirAccess.make_dir_recursive_absolute(out)
	var summer:=120.*1440.
	var winter:=303.*1440.
	var spring:=28.*1440.
	var summer_bounds:=Calendar.solar_bounds(summer)
	var winter_bounds:=Calendar.solar_bounds(winter)
	var spring_bounds:=Calendar.solar_bounds(spring)
	print("Solar bounds winter ",winter_bounds," spring ",spring_bounds," summer ",summer_bounds)
	check(summer_bounds.x<270. and summer_bounds.y>1170. and winter_bounds.x>440. and winter_bounds.y<1000.,"At temperate latitude midsummer days over 15 hours and midwinter days under 9.5 hours")
	check(absf(spring_bounds.x-360.)<12. and absf(spring_bounds.y-1080.)<12.,"Near equinox, day and night approximately equal")
	var good:=true
	var continuous:=true
	for day in range(0,800):
		var base:=day*1440.
		var bounds:=Calendar.solar_bounds(base)
		good=good and bounds.x>0. and bounds.x<720. and bounds.y>720. and bounds.y<1440. and is_equal_approx(bounds.x+bounds.y,1440.)
		var previous:=-1.
		for minute in range(0,1440,15):
			var solar:=Calendar.solar_minute(base+minute)
			good=good and solar>previous and absf(Calendar.at_solar_minute(base,solar)-(base+minute))<.01
			previous=solar
		continuous=continuous and Grade.grade(base+1439.99)==Grade.NIGHT and Grade.grade(base+1440.)==Grade.NIGHT
	check(good and continuous,"800 seasonal days: monotonic invertible solar time and seamless midnight, including leap day")
	check(Grade.sunlight(summer+360.)>Grade.sunlight(winter+360.) and Roof.daylight(summer+420.)>Roof.daylight(winter+420.),"Same clock hour receives more summer sunlight in outdoor and roof light")
	check(Art.sun_slot(summer+420.)<48 and Art.sun_slot(winter+420.)==48 and Art.sun_slot(summer+720.)==Art.sun_slot(winter+720.),"Solar projection and seasonal direct sunlight share the same daily progress")
	var next_slots:=true
	for season:float in [summer,winter,spring]:
		for canonical in range(405,1020,15):
			var actual:=Calendar.at_solar_minute(season,float(canonical))
			next_slots=next_slots and Art.sun_slot(Art.next_solar_sample(actual))==Art.sun_slot(actual)+1
	check(next_slots,"Solar cache prewarm advances exactly one canonical shadow slot in every season")
	check(is_equal_approx(Calendar.lunar_phase(summer+Calendar.SYNODIC_DAYS*1440.),Calendar.lunar_phase(summer)),"Mean lunar cycle repeats with 29.53 days")
	var night:=Dial.render_native(0.,.5)
	var day:=Dial.render_native(720.,.5)
	var full:=Dial.render_native(0.,.5)
	var new_moon:=Dial.render_native(0.,0.)
	var waxing:=Dial.render_native(0.,.25)
	var waning:=Dial.render_native(0.,.75)
	check(day.get_size()==Vector2i(40,40) and day.get_pixel(0,0).a==0. and day.get_pixel(20,20).r>day.get_pixel(20,20).b and night.get_pixel(20,28).b>night.get_pixel(20,28).r,"Native transparent 40-square gold/blue celestial globe")
	check(full.get_pixel(20,17).get_luminance()>new_moon.get_pixel(20,17).get_luminance()+.20 and waxing.get_pixel(22,17).get_luminance()>waxing.get_pixel(17,17).get_luminance() and waning.get_pixel(17,17).get_luminance()>waning.get_pixel(22,17).get_luminance(),"Lunar art correctly distinguishes new, full and both quarter phases")
	var dawn:=Dial.render_native(360.,.5)
	var dusk:=Dial.render_native(1080.,.5)
	check(dawn.get_pixel(26,25).r>dawn.get_pixel(26,25).b and dawn.get_pixel(13,25).b>dawn.get_pixel(13,25).r and dusk.get_pixel(13,25).r>dusk.get_pixel(13,25).b and dusk.get_pixel(26,25).b>dusk.get_pixel(26,25).r,"Reversed celestial rotation lights right side at dawn and left at dusk")
	var names:=["New moon","Waxing crescent","First quarter","Waxing gibbous","Full moon","Waning gibbous","Last quarter","Waning crescent"]
	var named:=true
	for i in 8:named=named and Dial.phase_label(float(i)/8.)==names[i]
	check(named and Dial.phase_label(.99)=="New moon" and Dial.moon_at(0.,Vector2(40,34)) and not Dial.moon_at(720.,Vector2(40,34)) and not Dial.moon_at(0.,Vector2(0,0)),"Eight moon names and exact visible-disk hover mask, none at noon or bezel")

	# Contact sheet uses native frames, enlarged only for audit readability.
	var sheet:=Image.create(40*6,40*2,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("212321"))
	for i in 12:
		var frame:=Dial.render_native(float((i%6)*240) if i<6 else 0.,float(i%6)/6.)
		sheet.blit_rect(frame,Rect2i(0,0,40,40),Vector2i((i%6)*40,floori(float(i)/6.)*40))
	sheet.resize(960,320,Image.INTERPOLATE_NEAREST)
	sheet.save_png(out.path_join("dial-native-audit.png"))
	change_scene_to_file("res://game_flow.tscn")
	await settle()
	var flow=current_scene
	flow.open_destination("expedition")
	await settle()
	var demo=flow.active
	demo.store.directory="user://calendar-test-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	demo.set_process(false)
	flow.set_process(false)
	flow.screen_display.present(false,flow.tuning.values,false)
	await settle()
	var root_size:Vector2=root.get_visible_rect().size
	var dial_rect:Rect2=demo.day_night_dial.get_global_rect()
	var label_rect:Rect2=demo.date_hud.get_global_rect()
	check(demo.day_night_dial.visible and demo.date_hud.visible and dial_rect.size==Vector2(80,80) and dial_rect.end.x<=root_size.x and dial_rect.position.x>=root_size.x*.85 and label_rect.end.x<dial_rect.position.x and label_rect.position.y>=0.,"Native calendar and globe at top right, unscaled and nonintersecting")
	var labels_fit:=true
	for month_day in range(0,366):
		for line in Calendar.surface_label(float(month_day)*1440.).split("\n"):
			var width:float=demo.date_hud.get_theme_font("font").get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
			labels_fit=labels_fit and width<label_rect.size.x
	check(labels_fit and label_rect.position.x>=800.,"Every weekday and month fits compact two-line date without overlapping centered settlement heading")
	for place in ["town","village","world"]:
		demo._open_surface(place,Vector2(585,484))
		await settle()
		var stage=demo.stage
		# Disable unrelated pedestrian movement so contact cannot interfere
		# with the controlled free-path speed measurement.
		var residents=stage.inhabitants
		stage.inhabitants=null
		check(stage.process_priority<demo.process_priority and demo.day_night_dial.visible and demo.date_hud.visible,place+" calendar visible; movement resolves before clock")
		for mounted in [false,true]:
			stage.set_horse_owned(mounted)
			if place=="world":
				stage.player=Vector2(1136,1066)
			else:
				# Use an actual clear authored street witness; the old
				# placeholder coordinates no longer belong to Town.
				var path_start:=Vector2.INF
				for point:Vector2 in stage.native_layout.resident_spawns:
					if stage._scenery_clear(point,point,mounted,Vector2.RIGHT) and stage._scenery_clear(point,point+Vector2(12.,0.),mounted,Vector2.RIGHT):
						path_start=point
						break
				check(path_start.is_finite(),place+" has clear real speed-measurement street")
				if path_start.is_finite():stage.player=path_start
				stage.facing=Vector2.RIGHT
			var before:Vector2=stage.player
			var speed:=(107.5 if mounted else 123.625) if place=="world" else 247.25
			if place=="world":speed*=stage.region.travel_multiplier(before)
			speed*=HorseDrive.WORLD_SPEED_RATIO if mounted and place=="world" else (HorseDrive.SETTLEMENT_SPEED_RATIO if mounted else 1.)
			demo.run.minutes=720.
			motion(true)
			stage._process(1./60.)
			demo._process(1./60.)
			motion(false)
			var actual:float=stage.player.distance_to(before)
			print("Travel sample ",place," ",mounted," actual ",actual," expected ",speed/60.," clock ",demo.run.minutes)
			var rate:float=1440./float(demo.run.cycle_seconds)
			check(absf(actual-speed/60.)<.06 and absf(float(demo.run.minutes)-720.-rate*(10. if place=="world" else 1.)/60.)<.001,place+" "+("mounted" if mounted else "foot")+" real input speed and world-only clock multiplier")
			var old:float=demo.run.minutes
			stage._process(1./60.)
			demo._process(1./60.)
			check(absf(float(demo.run.minutes)-old-rate/60.)<.001,place+" input release immediately restores normal time rate")
			if mounted and place!="world":
				# Physical braking intentionally continues after input ends. Each
				# coast frame must still advance only normal settlement time.
				var coast_start:Vector2=stage.player
				var coast_clock:=true
				var steps:=0
				while stage.is_walking and steps<120:
					old=demo.run.minutes
					stage._process(1./60.)
					demo._process(1./60.)
					coast_clock=coast_clock and absf(float(demo.run.minutes)-old-rate/60.)<.001
					steps+=1
				check(coast_clock and not stage.is_walking and steps<120 and stage.player.distance_to(coast_start)<=speed*speed/(2.*stage.LOCAL_BRAKE_DECEL)+1.,place+" mounted coast retains normal clock and reaches bounded stop")
			else:check(not stage.is_walking,place+" stops immediately without settlement momentum")
		if place=="world":
			for x in range(int(stage.map_extent.x/2.)-1,0,-1):
				if stage.region.walkable(Vector2i(x,533)):
					stage.player=Vector2(x*2.,1066.)
					break
			# Actual boundary exact after one outward step; hold again.
			motion(true)
			stage._process(.1)
			var blocked:Vector2=stage.player
			stage._process(.1)
			var old:float=demo.run.minutes
			demo._process(.1)
			motion(false)
			check(stage.player==blocked and not stage.is_walking and absf(float(demo.run.minutes)-old-144./float(demo.run.cycle_seconds))<.001,"Input held against real map edge does not accelerate time")
			stage.player=stage.region.valid_arrival(Vector2(1136,1066))
			stage._update_camera()
		stage.set_horse_owned(false)
		stage.inhabitants=residents
		if stage.inhabitants!=null:
			for i in 12:stage.inhabitants.advance(1./60.,stage.player)
		stage.set_process(false)
		await save_frame(demo,summer+720.,place+"-summer-noon")
		await save_frame(demo,winter+Calendar.solar_bounds(winter).y,place+"-winter-sunset")
		await save_frame(demo,winter+0.,place+"-winter-midnight")
		if place=="world":
			var to_full:=fposmod(.5-Calendar.lunar_phase(winter),1.)*Calendar.SYNODIC_DAYS
			await save_frame(demo,winter+roundf(to_full)*1440.,"world-full-moon")
			var pointer:=root.get_node("GamePointer")
			var moon_point:=dial_rect.position+Vector2(40,34)
			if DisplayServer.get_name()!="headless":
				root.warp_mouse(moon_point)
				await settle()
			pointer.pointer_position=moon_point
			demo.day_night_dial._process(0.)
			check(demo.day_night_dial.hover_phase=="Full moon" and demo.day_night_dial.mouse_filter==Control.MOUSE_FILTER_IGNORE,"Actual world HUD only hovers lunar disk, without capturing map clicks")
			await save_frame(demo,demo.run.minutes,"world-full-moon-hover")
			if DisplayServer.get_name()!="headless":
				check(demo.day_night_dial.hover_phase=="Full moon","Actual displayed hover persists through the rendered frame")
				root.warp_mouse(dial_rect.position+Vector2(4,4))
				await settle()
			pointer.pointer_position=dial_rect.position+Vector2(4,4)
			demo.day_night_dial._process(0.)
			check(demo.day_night_dial.hover_phase.is_empty(),"Leaving moon immediately hides tooltip")

		stage.set_process(true)
	demo.run.minutes=winter+1320.
	var prior:float=demo.run.minutes
	var save_ok:bool=demo.checkpoint()
	demo._resume_slot(1)
	await settle()
	check(save_ok and absf(float(demo.run.minutes)-prior)<.001 and demo.day_night_dial.visible and demo.date_hud.text==Calendar.surface_label(prior),"Checkpoint restores seasonal date and moon indicator immediately")
	# Check both actual combat scene entry points; the shared floor wrapper
	# accounts physics motion independently of the render update.
	demo._enter_floor(0)
	await settle()
	check_floor_clock(demo,"dungeon")
	check(dungeon_layout_ok(demo) and demo.floor_hud.text=="Floor 1 / 11", "Dungeon shares visible native date/hour and floor label without a celestial globe")
	# Use actual torchlit dungeon art and the ordinary CRT for the review,
	# not a mostly black unlit threshold or a synthetic menu backdrop.
	demo.inventory.move("torch","left_arm")
	demo.inventory.set_condition("torch",1.,false)
	demo.stage.player=demo.stage.plan.rooms[0]
	demo.stage.direction=Vector2.DOWN
	demo.stage.mouse_in_window=false
	demo.stage._process(0.)
	flow.screen_display.present(true,flow.tuning.values,false)
	await save_frame(demo,1200.,"dungeon-clock")
	var alternates_ok:=true
	for style:String in ["Your Debt Is Paid","Darkwood","Cyclopean: The Great Abyss"]:
		demo.stage.settings.style=style
		demo.stage._sync_style()
		await settle()
		alternates_ok=alternates_ok and dungeon_layout_ok(demo)
		if DisplayServer.get_name()!="headless":alternates_ok=alternates_ok and demo.stage.hud.style_hud.level.is_empty()
		await save_frame(demo,1200.,"dungeon-clock-"+style.replace(" ","-").replace(":",""))
	check(alternates_ok,"Dungeon clock and floor have one non-overlapping layout across alternate HUD styles")
	demo.stage.settings.style="Default"
	demo.stage._sync_style()
	if DisplayServer.get_name()!="headless":
		var old_size:=DisplayServer.window_get_size()
		DisplayServer.window_set_size(Vector2i(960,540))
		await settle()
		check(dungeon_layout_ok(demo),"Dungeon clock and floor fit the reduced viewport")
		DisplayServer.window_set_size(old_size)
		await settle()
	# Ordinary time, including midnight, remains continuous across actual
	# floor-entry and persisted clock restoration in the same run.
	demo.run.minutes=1440.
	demo._update_hud()
	check(demo.date_hud.text==Calendar.surface_label(1440.) and dungeon_layout_ok(demo),"Dungeon clock rolls over the date at midnight without the globe")
	var saved_day:bool=demo.checkpoint()
	demo._resume_slot(1)
	await settle()
	check(saved_day and demo.run.minutes==1440. and dungeon_layout_ok(demo),"Dungeon resume restores the same visible calendar and floor label")
	demo._enter_floor(9)
	await settle()
	check(dungeon_layout_ok(demo) and demo.floor_hud.text=="Boss-1","Boss floor also presents its actual location name and calendar without the globe")
	demo._open_surface("world",Vector2(1136,1066))
	check(demo.date_hud.visible and demo.day_night_dial.visible and not demo.floor_hud.visible and demo.date_hud.offset_right==-112.,"Returning to the World Map restores the exact surface clock layout")
	await settle()
	demo._start_wilderness()
	await settle()
	check(demo._in_encounter(),"Actual wilderness encounter opens from the map")
	if demo._in_encounter():
		check_floor_clock(demo,"wilderness")
		check(demo.day_night_dial.offset_left==-100. and demo.day_night_dial.offset_right==-20. and demo.date_hud.offset_left==-442. and demo.date_hud.offset_right==-112.,"Wilderness restores exact right-corner date and globe anchors")
	print("Calendar audit: ",checks," checks, ",failures," failures. Screenshots in ",out)
	quit(failures)

func dungeon_layout_ok(demo)->bool:
	var date_rect:Rect2=demo.date_hud.get_global_rect()
	var floor_rect:Rect2=demo.floor_hud.get_global_rect()
	var view:=root.get_visible_rect()
	return demo.date_hud.visible and demo.floor_hud.visible and not demo.day_night_dial.visible and demo.date_hud.text==Calendar.surface_label(demo.run.minutes) and demo.floor_hud.text==demo.stage.floor_title() and demo.stage.hud.uses_dungeon_clock() and view.encloses(date_rect) and view.encloses(floor_rect) and not date_rect.intersects(floor_rect) and date_rect.position.x>=800. and demo.date_hud.offset_left==-370. and demo.date_hud.offset_right==-40. and demo.floor_hud.offset_left==-350. and demo.floor_hud.offset_right==-40. and is_equal_approx(date_rect.end.x,floor_rect.end.x) and demo.date_hud.get_theme_font("font")==demo.face and demo.floor_hud.get_theme_font("font")==demo.face and demo.date_hud.mouse_filter==Control.MOUSE_FILTER_IGNORE and demo.floor_hud.mouse_filter==Control.MOUSE_FILTER_IGNORE

func check_floor_clock(demo,place:String)->void:
	var floor_stage=demo.stage
	floor_stage.enemies.clear()
	floor_stage.set_physics_process(false)
	floor_stage.set_process(false)
	floor_stage.consume_campaign_movement_time()
	var initial:float=demo.run.minutes
	var before:Vector2=floor_stage.player
	var motion_found:=false
	for key:int in [KEY_D,KEY_S,KEY_W,KEY_A]:
		var move:=InputEventKey.new()
		move.physical_keycode=key
		move.pressed=true
		Input.parse_input_event(move)
		Input.flush_buffered_events()
		floor_stage._physics_process(1./60.)
		var release:=move.duplicate() as InputEventKey
		release.pressed=false
		Input.parse_input_event(release)
		Input.flush_buffered_events()
		if not before.is_equal_approx(floor_stage.player):
			motion_found=true
			break
	demo._process(1./60.)
	var rate:float=1440./float(demo.run.cycle_seconds)
	var expected:=rate/60.
	check(motion_found and absf(float(demo.run.minutes)-initial-expected)<.001 and demo.day_night_dial.visible==(place=="wilderness") and demo.date_hud.visible and demo.floor_hud.visible==(place=="dungeon"),"Real "+place+" movement uses its intended calendar rate; globe only in wilderness")
	initial=demo.run.minutes
	floor_stage._physics_process(1./60.)
	demo._process(1./60.)
	check(absf(float(demo.run.minutes)-initial-rate/60.)<.001,"Stationary "+place+" physics returns to ordinary time rate")
