extends SceneTree

const World=preload("res://world_view.gd")
const OutdoorGrade=preload("res://outdoor_light.gd")
const Calendar=preload("res://expedition/run_calendar.gd")

func solar(minute:float,day:=0.)->float:return Calendar.at_solar_minute(day,minute)
var checks:=0
var failures:=0

func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1

func _initialize()->void:
	run.call_deferred()

func settle()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

func capture(demo,world,minutes:float)->Image:
	demo.run.minutes=minutes
	demo._update_hud()
	world.queue_redraw()
	await settle()
	return root.get_texture().get_image()

func scene_mean(image:Image)->Color:
	# Spread samples across the terrain, well away from text/actors.
	var sum:=Color(0,0,0,0)
	var count:=0
	for y in range(120,600,17):
		for x in range(36,380,19):
			sum+=image.get_pixel(x,y)
			count+=1
	return sum/float(count)

func unchanged_ink(day:Image,night:Image,area:Rect2i,pigment:Color)->Dictionary:
	var present:=0
	var same:=0
	var box:=area.intersection(Rect2i(Vector2i.ZERO,day.get_size()))
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var c:=day.get_pixel(x,y)
			# Count only opaque authored glyph/reticle pixels, excluding
			# anti-aliased edges and the terrain changing underneath them.
			if absf(c.r-pigment.r)>.015 or absf(c.g-pigment.g)>.015 or absf(c.b-pigment.b)>.015:continue
			present+=1
			var other:=night.get_pixel(x,y)
			if absf(c.r-other.r)<=1./255. and absf(c.g-other.g)<=1./255. and absf(c.b-other.b)<=1./255.:same+=1
	return {"present":present,"same":same}

func run()->void:
	check(World.night_factor(720.)==0. and World.night_factor(0.)==1. and World.night_factor(1440.)==1.,"Full midday transparent; midnight at full deep-blue night")
	check(is_equal_approx(World.night_factor(solar(270.)),1.) and is_zero_approx(World.night_factor(solar(480.))) and is_zero_approx(World.night_factor(solar(960.))) and is_equal_approx(World.night_factor(solar(1140.)),1.),"Full darkness ends at dawn and resumes after the sunset")
	var smooth:=true
	var previous:=World.night_factor(solar(270.))
	for minute in range(271,481):
		var value:=World.night_factor(solar(float(minute)))
		smooth=smooth and value<=previous and previous-value<.02
		previous=value
	previous=World.night_factor(solar(960.))
	for minute in range(961,1141):
		var value:=World.night_factor(solar(float(minute)))
		smooth=smooth and value>=previous and value-previous<.02
		previous=value
	var morning:=OutdoorGrade.grade(solar(330.))
	var sunset:=OutdoorGrade.grade(solar(1020.))
	check(smooth and morning.a<.32 and sunset.a<.32 and sunset.r>sunset.g and sunset.g>sunset.b and morning.b>morning.r and sunset.is_equal_approx(OutdoorGrade.grade(solar(1020.,1440.))),"Smooth monotonic twilight with distinct morning and orange sunset, repeated daily")
	var calm_palette:=Color(.4,.42,.3)
	check(OutdoorGrade.apply_grade(calm_palette,720.)==calm_palette and OutdoorGrade.apply_grade(calm_palette,0.,1.)==calm_palette,"Neutral daylight and local warm exposure preserve pigment")

	change_scene_to_file("res://game_flow.tscn")
	await settle()
	var flow=current_scene
	flow.open_destination("expedition")
	await settle()
	var demo=flow.active
	demo.store.directory="user://world-daynight-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	demo.set_process(false)
	demo.run.minutes=720.
	demo._open_surface("world")
	await settle()
	var world=demo.stage
	world.set_process(false)
	check(world is World and world.world_clock.is_valid() and world.night_tint().a==0.,"Actual expedition World Map reads the saved run clock at noon")
	demo.run.minutes=solar(1020.)
	check(world.night_tint()==OutdoorGrade.grade(solar(1020.)),"Actual active map immediately reads the warm campaign dusk value")
	var prior:float=demo.run.minutes
	demo._process(.5)
	check(demo.run.minutes>prior and world.night_tint().a>=OutdoorGrade.grade(prior).a,"Ordinary campaign time advancement smoothly increases dusk opacity")
	demo.run.minutes=0.
	check(is_equal_approx(world.night_tint().a,World.NIGHT_OPACITY),"Actual midnight map has maximum dim blue wash")
	world.editing=true
	check(world.night_tint().a==0.,"Map editor retains the authored terrain palette")
	world.editing=false
	var clock:Callable=world.world_clock
	world.world_clock=Callable()
	check(world.night_tint().a==0.,"Standalone map without a campaign clock stays normally lit")
	world.world_clock=clock
	if DisplayServer.get_name()!="headless":
		# Compare the real rendered scenes before the common CRT pass so its
		# independent grain cannot corrupt exact pixel comparisons.
		flow.set_process(false)
		flow.screen_display.present(false,flow.tuning.values,false)
		var cursor=root.get_node("GamePointer")
		cursor.set_process(false)
		cursor.pointer_position=Vector2(90,90)
		cursor.mouse_inside=true
		var day:Image=await capture(demo,world,720.)
		var morning_frame:Image=await capture(demo,world,solar(360.))
		var dusk:Image=await capture(demo,world,solar(1020.))
		var night:Image=await capture(demo,world,0.)
		var dawn_again:Image=await capture(demo,world,1440.+720.)
		var a:=scene_mean(day)
		var b:=scene_mean(dusk)
		var c:=scene_mean(night)
		var d:=scene_mean(dawn_again)
		print("Rendered sampled terrain day ",a," dusk ",b," night ",c," next day ",d)
		check(a.get_luminance()>b.get_luminance() and b.get_luminance()>c.get_luminance() and c.get_luminance()<a.get_luminance()*.52 and c.b>c.g+.045 and c.g>c.r+.02 and b.r-b.b>a.r-a.b and scene_mean(morning_frame).get_luminance()<a.get_luminance(),"Rendered morning dim, sunset warm, midnight deep blue")
		check(absf(a.r-d.r)<.002 and absf(a.g-d.g)<.002 and absf(a.b-d.b)<.002,"Next day's full daylight exactly restores terrain colors")
		var hint:=unchanged_ink(day,night,Rect2i(1050,600,230,110),World.TEXT)
		var date:=unchanged_ink(day,night,Rect2i(demo.date_hud.get_global_rect()),demo.PARCHMENT)
		var pointer:=unchanged_ink(day,night,Rect2i(77,77,26,26),cursor.PARCHMENT)
		print("Unchanged opaque ink: hint ",hint," date ",date," cursor ",pointer)
		check(hint.present>20 and hint.same==hint.present and date.present>20 and date.same>=date.present*.96,"Native action hint remains ungraded; only changing AM/PM glyphs differ")
		check(cursor.layer>30 and cursor.reticle.visible and pointer.present>0 and pointer.same==pointer.present,"Root pointer remains above the night wash")
		# Finished captures use the same common CRT setup as ordinary play.
		flow.screen_display.present(true,flow.tuning.values,true)
		var temp:=OS.get_temp_dir()
		for item in [[720.,"day"],[solar(360.),"morning"],[solar(1020.),"dusk"],[0.,"night"]]:
			var shot:Image=await capture(demo,world,float(item[0]))
			var path:=temp.path_join("knight-world-"+str(item[1])+".png")
			shot.save_png(path)
			print("Actual World Map: ",path)
		cursor.set_process(true)
		flow.set_process(true)
	# Re-entering a saved world must derive its tint immediately from the
	# saved calendar, with no transient animation clock to initialize.
	demo.run.minutes=1320.
	var return_at:Vector2=world.player
	var saved:bool=demo.checkpoint()
	demo._resume_slot(1)
	await settle()
	check(saved and demo.stage is World and demo.stage.player==return_at and is_equal_approx(demo.stage.night_tint().a,World.NIGHT_OPACITY),"Resuming an actual nighttime world save restores exact position and tint")
	for mode in ["town","village"]:
		demo._open_surface(mode,Vector2(416,480))
		await settle()
		var local=demo.stage
		local.set_process(false)
		demo.run.minutes=720.
		check(local.night_tint().a==0. and local.world_clock.is_valid(),mode+" uses neutral noon display")
		demo.run.minutes=solar(1020.)
		check(local.night_tint()==OutdoorGrade.grade(solar(1020.)),mode+" uses identical warm sunset display")
		demo.run.minutes=0.
		check(local.night_tint()==OutdoorGrade.NIGHT and demo.date_hud.visible,mode+" uses identical dim blue night and calendar")
		if DisplayServer.get_name()!="headless":
			var day:Image=await capture(demo,local,720.)
			var dusk:Image=await capture(demo,local,solar(1020.))
			var night:Image=await capture(demo,local,0.)
			check(scene_mean(day).get_luminance()>scene_mean(dusk).get_luminance() and scene_mean(dusk).get_luminance()>scene_mean(night).get_luminance(),mode+" actual rendered scenes darken continuously")
			for pair in [[day,"day"],[dusk,"dusk"],[night,"night"]]:
				pair[0].save_png(OS.get_temp_dir().path_join("knight-"+mode+"-"+pair[1]+".png"))
	# The real field camp shares the calendar grade but preserves warm
	# light around the native fire. Its cached scene must follow actions.
	demo._open_surface("world")
	demo.run.minutes=0.
	demo._start_surface_camp()
	var started:=Time.get_ticks_msec()
	while is_instance_valid(demo.surface_camp) and demo.surface_camp.transitioning and Time.get_ticks_msec()-started<12000:
		await process_frame
	var camp=demo.surface_camp
	check(is_instance_valid(camp) and not camp.transitioning and camp.date_hud.visible,"Actual field camp displays the saved clock")
	if is_instance_valid(camp):
		camp.minutes=0.
		var midnight:Image=camp.render_native_frame(.3)
		var corner:=Vector2i(12,8)*2
		var moon:=midnight.get_pixelv(corner)
		var old_ground:Image=camp.ground
		demo.run.minutes=solar(1020.)
		camp.minutes=float(demo.run.minutes)
		var camp_sunset:Image=camp.render_native_frame(.3)
		var warm:=camp_sunset.get_pixelv(corner)
		check(camp.ground!=old_ground and camp.date_hud.text.ends_with(Calendar.hour_label(demo.run.minutes)),"Advancing camp clock invalidates native light cache and updates whole-hour readout")
		demo.run.minutes=720.
		camp.minutes=float(demo.run.minutes)
		var midday:Image=camp.render_native_frame(.3)
		check(midday.get_pixelv(corner).get_luminance()>moon.get_luminance() and moon.b>moon.r and warm.r>warm.b,"Actual camp ground is blue at night and golden in evening")
		if DisplayServer.get_name()!="headless":
			for item in [[720.,"day"],[solar(1020.),"dusk"],[0.,"night"]]:
				demo.run.minutes=item[0]
				camp.minutes=demo.run.minutes
				await settle()
				root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-camp-"+item[1]+".png"))
	print("World day-night audit: ",checks," checks, failures ",failures)
	quit(failures)
