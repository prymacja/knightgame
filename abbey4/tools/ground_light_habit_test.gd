extends SceneTree
# Regression through actual game flow and player physics, rather than a
# separate mock inventory. Peaceful travel and full daylight preserve fuel.
const Gear=preload("res://equipment_data.gd")
const Rig=preload("res://wardrobe.gd")
const Art=preload("res://garment_art.gd")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok: failures+=1
func _initialize()->void:
	run.call_deferred()
func freeze(stage)->void:
	stage.set_process(false)
	stage.set_physics_process(false)
func stationary(game)->void:
	game.paused=false
	game.freeze=0.
	game.phase=game.Phase.READY
	game.enemies.clear()
	game.mouse_in_window=false
	game._physics_process(1.)
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://light-ground-regression"
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo.set_process(false)
	var gear:Gear=demo.inventory
	if not gear.owns("torch"): gear.add_to_backpack("torch")
	gear.add_to_backpack("torch")
	if not gear.owns("lantern"): gear.add_to_backpack("lantern")
	gear.lantern_enabled=true
	var torch_count:=gear.torch_count()
	for where in ["town","village","world"]:
		demo._open_surface(where,Vector2(416,480))
		freeze(demo.stage)
		gear.move("lantern","accessories")
		gear.set_condition("lantern",.7,false)
		demo._process(2.)
		check(gear.lantern_mounted() and is_equal_approx(gear.condition_of("lantern"),.7),where+" time advances without consuming lit mounted lantern")
		gear.move("lantern","backpack")
		gear.move("torch","left_arm")
		gear.set_condition("torch",.6,false)
		demo._process(2.)
		check(gear.body.left_arm=="torch" and is_equal_approx(gear.condition_of("torch"),.6) and gear.torch_count()==torch_count,where+" time advances without consuming lit torch")
	var world=demo.stage
	var encounter={"seed":42,"terrain":"forest","approach":Vector2.RIGHT,"return_position":world.player,"return_zoom":world.zoom,"state":preload("res://expedition/wilderness_floor.gd").new_state()}
	demo.run.minutes=720.
	demo._enter_wilderness(encounter,"entry")
	freeze(demo.stage)
	gear.set_condition("torch",.6,false)
	stationary(demo.stage)
	demo._process(2.)
	check(demo._in_encounter() and gear.body.left_arm=="torch" and is_equal_approx(gear.condition_of("torch"),.6),"Full daylight battle physics preserves torch")
	gear.move("torch","backpack")
	gear.move("lantern","accessories")
	gear.set_condition("lantern",.7,false)
	stationary(demo.stage)
	demo._process(2.)
	check(gear.lantern_mounted() and is_equal_approx(gear.condition_of("lantern"),.7),"Full daylight battle physics preserves lit lantern")
	demo.run.minutes=0.
	stationary(demo.stage)
	check(is_equal_approx(gear.condition_of("lantern"),.7-1./Gear.LANTERN_SECONDS),"Midnight mounted lantern consumes exact lit duration")
	gear.lantern_enabled=false
	gear.set_condition("lantern",.7,false)
	stationary(demo.stage)
	check(is_equal_approx(gear.condition_of("lantern"),.7),"Extinguished midnight lantern preserves oil")
	gear.lantern_enabled=true
	gear.move("lantern","backpack")
	gear.move("torch","left_arm")
	gear.set_condition("torch",.6,false)
	stationary(demo.stage)
	check(is_equal_approx(gear.condition_of("torch"),.6-1./Gear.TORCH_SECONDS),"Midnight torch consumes active burn time")
	gear.move("torch","backpack")
	gear.move("lantern","accessories")
	demo._enter_floor(0,"entry")
	freeze(demo.stage)
	gear.set_condition("lantern",.7,false)
	stationary(demo.stage)
	check(not demo._in_encounter() and is_equal_approx(gear.condition_of("lantern"),.7-1./Gear.LANTERN_SECONDS),"Dungeon physics consumes exactly elapsed lit mounted lantern")
	gear.lantern_enabled=false
	gear.set_condition("lantern",.7,false)
	stationary(demo.stage)
	check(is_equal_approx(gear.condition_of("lantern"),.7),"Extinguished dungeon lantern preserves oil")
	gear.lantern_enabled=true
	gear.move("lantern","left_arm")
	gear.set_condition("lantern",.7,false)
	stationary(demo.stage)
	check(is_equal_approx(gear.condition_of("lantern"),.7-1./Gear.LANTERN_SECONDS),"Hand-held dungeon lantern burns")
	check(Gear.LANTERN_SECONDS==2.*Gear.CALENDAR_DAY_SECONDS and demo.stage.lamp_fill_seconds()==2.*demo.run.cycle_seconds,"One lamp oil fill lasts two full days at the saved default cycle")
	demo.run.cycle_seconds=120.
	gear.set_condition("lantern",.7,false)
	stationary(demo.stage)
	check(is_equal_approx(gear.condition_of("lantern"),.7-1./240.),"Changing the calendar day-length preserves two in-game days per fill")
	demo.run.cycle_seconds=Gear.CALENDAR_DAY_SECONDS
	gear.move("lantern","backpack")
	gear.move("torch","left_arm")
	gear.set_condition("torch",.6,false)
	stationary(demo.stage)
	check(gear.body.left_arm=="torch" and is_equal_approx(gear.condition_of("torch"),.6-1./Gear.TORCH_SECONDS),"Dungeon physics consumes exactly elapsed equipped torch")
	gear.move("torch","backpack")
	gear.set_condition("torch",.6,false)
	stationary(demo.stage)
	check(is_equal_approx(gear.condition_of("torch"),.6),"Stored dungeon torch does not burn")
	# Upper-body width tracks exactly the original tunic cut, including
	# prayer poses where a flared cuff can project across the shoulder band.
	for profile in [false,true]:
		for row in range(15):
			var w:int=Rig.CHEST[row]
			if profile and w>2: w-=1
			check(Art.width_at("habit_black",row,profile)==w,"Monk body has tunic width at row %d"%row)
			check(Art.width_at("bishop_vestments",row,profile)==w,"Bishop body has tunic width at row %d"%row)
	# Upper garment width is measured on the very same rig and joints.
	var tunic:=Rig.new()
	var habit:=Rig.new()
	var bishop:=Rig.new()
	var naked_gear:=Gear.new()
	naked_gear.body.head=""
	naked_gear.body.chest=""
	naked_gear.body.left_arm=""
	naked_gear.body.right_arm=""
	naked_gear.body.under="tunic"
	tunic.equip(naked_gear.body)
	naked_gear.body.under="habit"
	habit.equip(naked_gear.body)
	naked_gear.body.under="bishop_vestments"
	bishop.equip(naked_gear.body)
	for h in range(8):
		for pose in [["Idle",0],["Walk",3]]:
			tunic.render(pose[0],pose[1],h)
			habit.render(pose[0],pose[1],h)
			bishop.render(pose[0],pose[1],h)
			var a:=tunic.pixels
			var b:=habit.pixels
			var c:=bishop.pixels
			var center:=Vector2i(Rig.ANCHOR)+Vector2i(tunic.j.torso.round())
			var same:=true
			var bishop_same:=true
			for y in range(center.y-3,center.y+1):
				var aw:=0
				var bw:=0
				var cw:=0
				for x in range(center.x-12,center.x+13):
					aw+=int(a.get_pixel(x,y).a>.5)
					bw+=int(b.get_pixel(x,y).a>.5)
					cw+=int(c.get_pixel(x,y).a>.5)
				same=same and bw<=aw+1
				bishop_same=bishop_same and cw<=aw+1
			check(same,"Habit shoulders no broader than tunic %s %d"%[pose[0],h])
			check(bishop_same,"Bishop shoulders no broader than tunic %s %d"%[pose[0],h])
	print("Ground light and habit fit audit: ",checks," checks, failures ",failures)
	quit(failures)