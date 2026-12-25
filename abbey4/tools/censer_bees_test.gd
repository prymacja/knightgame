extends SceneTree
const Rig=preload("res://wardrobe.gd")
const Clerical=preload("res://clerical_hand_art.gd")
const Smoke=preload("res://censer_smoke.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
const Hives=preload("res://expedition/wilderness_hives.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
var checks:=0
var failures:=0
var out:=OS.get_temp_dir().path_join("censer-bees")
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",msg)
func snap(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK,"Actual visible "+name)
func stage_snap(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage.settings.distance=16.
	stage.zoom_distance=-1.
	stage._set_distance(1.)
	stage.mouse_in_window=false
	# Advance only presentation time for a visible continuous plume;
	# gameplay physics remains stopped so progress is deterministic.
	for i in 14:
		stage.clock+=.08
		stage._process(0.)
		stage.painting.queue_redraw()
		await process_frame
	await snap(name)
func near_point(stage,hive:Dictionary,blocked:=false)->Vector2:
	for gap in [24.,36.,48.,54.]:
		for i in 16:
			var p:Vector2=hive.position+Vector2.from_angle(i*TAU/16.)*gap
			if stage._actor_position_clear(p,11.) and stage._clear_path(p,hive.position)!=blocked:return p
	return Vector2.INF
func pose_audit()->void:
	var r:=Rig.new()
	r.look.merge({"head":"","chest":"","tunic":true,"garment":"cassock","right_arm":"","left_arm":""},true)
	var sheet:=Image.create_empty(8*96,6*100,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("242620"))
	for side in [1,-1]:
		r.look.right_arm="censer" if side==1 else ""
		r.look.left_arm="censer" if side==-1 else ""
		for h in 8:
			for motion in ["Idle","AtEase","Walk"]:
				var sys:=Smoke.new()
				for n in range(13):
					var clock:=float(n)*.1
					r.render(motion,n%8 if motion=="Walk" else 0,h,clock)
					var source:Dictionary=r.censer_cores.get(side,{})
					var p:Dictionary=r.clerical_arm_poses[side]
					var expected:=Clerical.censer_center(p.grip,p.ground.y,r.censer_sway)+Vector2.UP*3.+Vector2(.5,.5)
					if r.mirror:expected.x=-expected.x
					check(not source.is_empty() and source.position==expected and source.front==p.front and r.wicks.is_empty() and r.torch_cores.is_empty() and r.self_light_cores.is_empty(),"Exact directional native bowl source, never a light "+str(side)+str(h)+motion+str(n))
					var cells:=sys.cells(clock,Vector2(Rig.ANCHOR)*2.,r)
					var valid:=true
					for q:Dictionary in cells:
						var at:Vector2=q.position
						valid=valid and at==at.snapped(Vector2.ONE*2.) and q.color.a<.6 and q.color.a>0.
					check(valid and cells.size()<160,"Native bounded translucent plume "+str(h)+motion)
				var img:=r.fine_pixels()
				var material_before:PackedByteArray=r.relief.get_data()
				sys.composite_preview(img,1.3,r)
				check(r.relief.get_data()==material_before,"Smoke never alters paired actor material")
				var crop:=Rect2i(Rig.ANCHOR*2-Vector2i(48,78),Vector2i(96,100))
				sheet.blit_rect_mask(img,img,crop,Vector2i(h*96,(int(side==-1)*3+["Idle","AtEase","Walk"].find(motion))*100))
			r.throw_flask="water_bottle"
			r.render("ThrowRight" if side==1 else "ThrowLeft",2,h,.5)
			check(r.censer_cores.is_empty(),"Censer stowed while its hand throws")
	for h in 8:
		r.look.right_arm="";r.look.left_arm="";r.render("Idle",0,h)
		check(r.censer_cores.is_empty(),"No censer source when not equipped")
	var birth:=Smoke.puff(2,0,Vector2.ZERO,true)
	var early:=Smoke.plume(birth,.16)
	var late:=Smoke.plume(birth,.88)
	check(not early.is_empty() and late.size()>early.size() and late[0].position.y<early[0].position.y and late[0].color.a<early[0].color.a and Smoke.plume(birth,1.3).is_empty(),"Puffs rise, expand, fade and expire")
	sheet.resize(sheet.get_width()*2,sheet.get_height()*2,Image.INTERPOLATE_NEAREST)
	check(sheet.save_png(out.path_join("censer-native-all-headings.png"))==OK,"Native contact sheet")
func run()->void:
	DirAccess.make_dir_recursive_absolute(out)
	pose_audit()
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	studio._set_body_type("male")
	studio.model.look.merge({"right_arm":"censer","left_arm":"","head":"","chest":"","tunic":true,"garment":"bishop_vestments"},true)
	studio.playing=true
	studio.turning=false
	studio.heading=2
	studio.direction.select(2)
	for i in 40:studio._process(.03)
	check(studio.censer_preview.has_live(),"Actual Studio generates held smoke")
	await snap("studio-censer-smoke")
	var area:=Area.new()
	area.configure_preview(studio.model,"male",{})
	root.add_child(area)
	area.set_physics_process(false)
	await process_frame
	area.facing=Vector2.RIGHT
	for i in 40:
		area.advance_preview(.03,Vector2.ZERO,false,false)
		await process_frame
	if DisplayServer.get_name()!="headless":
		check(area.censer_smoke.has_live(),"Actual detached Test-area smoke")
	await snap("test-censer-smoke")
	area.queue_free();studio.queue_free()
	await process_frame
	var fixtures:Dictionary={}
	var endpoints_clear:=true
	for seed_value in 180:
		for terrain in ["forest","plains","road"]:
			var v:Dictionary={"seed":seed_value,"terrain":terrain,"approach":Vector2.RIGHT,"wildlife_pool_v2":true,"wildlife_coats_v3":true,"outdoor_props_v3":true,"outdoor_props_v4":true,"outdoor_hives_v1":true}
			var plan:=Land.generate(v)
			for hive:Dictionary in plan.hives:
				endpoints_clear=endpoints_clear and Hives._ground_clear(plan,hive.position,12.)
				var score:float=Vector2(hive.position).distance_squared_to(Rect2(plan.bounds).get_center())
				if not fixtures.has(hive.host) or score<float(fixtures[hive.host].score):fixtures[hive.host]={"encounter":v.duplicate(true),"id":hive.id,"score":score}
		if fixtures.size()==2 and seed_value>30:break
	check(fixtures.size()==2,"Naturally generated tree and fallen hives")
	check(endpoints_clear,"Every sampled natural hive loot/smoke endpoint has player clearance")
	if fixtures.size()!=2:quit(failures+1);return
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://censer-bee-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await process_frame
	var blocked_seen:=false
	for host in ["tree","fallen"]:
		var data:Dictionary=fixtures[host].encounter.duplicate(true)
		var legacy:=Land.state();legacy.erase("hive_smoke")
		data.merge({"state":legacy,"return_position":Vector2.ZERO,"return_zoom":1},true)
		demo.run.minutes=720.
		demo._enter_wilderness(data,"entry")
		await process_frame
		var stage=demo.stage
		stage.set_process(false);stage.set_physics_process(false)
		var hive:Dictionary=stage.plan.hives.filter(func(h):return h.id==fixtures[host].id)[0]
		var count:int=stage.enemies.size()
		var p:=near_point(stage,hive)
		check(p.is_finite(),"Reachable nearby ground "+host)
		if not p.is_finite():continue
		stage.player=p
		stage.settings.godmode=true
		stage.direction=p.direction_to(hive.position)
		if not stage.inventory.owns("censer"):stage.inventory.add_to_backpack("censer")
		stage.inventory.empty_censer("censer",false)
		for hand in ["right_arm","left_arm"]:
			var item:String=stage.inventory.body.get(hand,"")
			if not item.is_empty():stage.inventory.move(item,"backpack")
		check(stage.hive_smoke(hive)==0. and not demo.open_cache(hive),"Legacy unsmoked intact hive cannot be looted directly")
		stage._advance_hive_smoke(2.)
		check(stage.hive_smoke(hive)==0.,"Backpack-only censer does not calm bees")
		check(stage.inventory.move("censer","right_arm" if host=="tree" else "left_arm"),"Actual equip censer "+host)
		# Empty and extinguished equipped thuribles no longer affect bees.
		check(stage.inventory.censer_fuel()=="","Unloaded legacy vessel")
		stage._advance_hive_smoke(2.)
		check(stage.hive_smoke(hive)==0.,"Empty equipped censer cannot calm bees")
		stage.inventory.add_to_backpack("incense",1)
		check(stage.inventory.load_censer("censer","incense") and not stage.inventory.censer_lit(),"Load one incense without auto-ignition")
		stage._advance_hive_smoke(2.)
		check(stage.hive_smoke(hive)==0.,"Extinguished loaded censer cannot calm bees")
		check(stage.inventory.toggle_censer(),"Ignite loaded incense")
		var blocked:=near_point(stage,hive,true)
		if blocked.is_finite():
			blocked_seen=true
			stage.player=blocked
			stage._advance_hive_smoke(1.)
			check(stage.hive_smoke(hive)==0.,"Solid host/scenery blocks smoke application")
		stage.player=stage.plan.entry
		if stage.player.distance_to(hive.position)>Hives.SMOKE_RANGE:
			stage._advance_hive_smoke(1.)
			check(stage.hive_smoke(hive)==0.,"Beyond smoke range")
		stage.player=p
		stage.paused=true;stage._advance_hive_smoke(1.);stage.paused=false
		check(stage.hive_smoke(hive)==0.,"Paused stage cannot smoke hive")
		stage.throwables.timer=.2;stage.throwables.hand="right_arm" if host=="tree" else "left_arm"
		stage._advance_hive_smoke(1.);stage.throwables.timer=0.
		check(stage.hive_smoke(hive)==0.,"Throwing hand temporarily stows censer")
		await stage_snap(stage,host+"-unsmoked")
		# Enter the smoke radius through the same physical movement path used
		# by the player; the host and scenery must not stop that approach.
		var walking_start:=Vector2.INF
		var walking_key:=0
		for heading in [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP]:
			var candidate:Vector2=hive.position-heading*68.
			var destination:Vector2=hive.position-heading*43.
			if stage._actor_position_clear(candidate,11.) and stage._actor_position_clear(destination,11.) and stage._clear_path(candidate,destination,11.) and stage._clear_path(destination,hive.position):
				walking_start=candidate
				walking_key=KEY_D if heading==Vector2.RIGHT else KEY_A if heading==Vector2.LEFT else KEY_S if heading==Vector2.DOWN else KEY_W
				break
		check(walking_start.is_finite(),"Natural host has an unobstructed walking approach "+host)
		if walking_start.is_finite():
			stage.player=walking_start
			var key:=InputEventKey.new()
			key.physical_keycode=walking_key;key.pressed=true
			Input.parse_input_event(key);Input.flush_buffered_events()
			for i in 30:
				stage._physics_process(.04)
				if stage.hive_smoke(hive)>0.:break
			key=InputEventKey.new();key.physical_keycode=walking_key;key.pressed=false
			Input.parse_input_event(key);Input.flush_buffered_events()
			check(stage.player.distance_to(hive.position)<Hives.SMOKE_RANGE and stage.hive_smoke(hive)>0.,"Held censer begins smoking on actual walking approach "+host)
		stage.player=p
		stage._physics_process(.05)
		check(stage.hive_smoke(hive)>0.,"Actual live wilderness physics advances held smoke")
		stage._advance_hive_smoke(2.)
		var progress:float=stage.hive_smoke(hive)
		var less:=Hives.buzz_points(hive,0.,progress)
		var last_count:=8
		var monotonic:=true
		for sec in range(6):
			var count_now:=Hives.buzz_points(hive,0.,float(sec)).size()
			monotonic=monotonic and count_now<=last_count
			last_count=count_now
		check(monotonic and last_count==0,"Passive swarm steadily diminishes to zero")
		check(progress>1.8 and progress<3. and less.size()<Hives.buzz_points(hive,0.).size() and less.size()>0 and stage.hive_active(hive) and not stage.hive_reward_available(hive.id),"Progressive reduction before reward")
		check(stage.inventory.move("censer","backpack"),"Physically stow the censer")
		stage._advance_hive_smoke(2.)
		check(is_equal_approx(stage.hive_smoke(hive),progress),"Interrupting held smoke pauses partial progress")
		check(stage.inventory.move("censer","right_arm" if host=="tree" else "left_arm"),"Physically re-equip the censer")
		check(demo.checkpoint(),"Partial progress checkpoint")
		check(is_equal_approx(float(demo.store.load_slot(demo.run.slot).encounter.state.hive_smoke[hive.id]),progress),"Exact partial progress persisted to disk")
		demo._resume_slot(demo.run.slot)
		stage=demo.stage;stage.set_process(false);stage.set_physics_process(false)
		await process_frame
		hive=stage.plan.hives.filter(func(h):return h.id==fixtures[host].id)[0]
		check(is_equal_approx(stage.hive_smoke(hive),progress) and stage.hive_active(hive),"Exact partial progress persisted")
		stage.player=p
		stage.settings.godmode=true
		stage.direction=p.direction_to(hive.position)
		await stage_snap(stage,host+"-partial")
		stage._advance_hive_smoke(5.)
		check(stage.hive_smoked(hive) and stage.hive_active(hive) and Hives.buzz_points(hive,1.,stage.hive_smoke(hive)).is_empty() and stage.enemies.size()==count and not stage.actor_by_id.has("bees_"+hive.id),"Peaceful smoke completes without breaking hive or spawning a swarm")
		check(stage.dropped_loot().filter(func(r):return r.id==hive.id).size()==1,"Exactly one honeycomb loot marker while hive stays intact")
		check(demo.checkpoint(),"Peaceful completion checkpoint")
		demo._resume_slot(demo.run.slot)
		stage=demo.stage;stage.set_process(false);stage.set_physics_process(false)
		await process_frame
		hive=stage.plan.hives.filter(func(h):return h.id==fixtures[host].id)[0]
		check(stage.hive_smoked(hive) and stage.hive_active(hive) and stage.dropped_loot().any(func(r):return r.id==hive.id and r.loot=={"honeycomb":1}),"Intact peaceful reward persists on re-entry")
		stage.player=hive.position
		stage.direction=Vector2.UP
		await stage_snap(stage,host+"-peaceful")
		var before:int=demo.inventory.materials.get("honeycomb",0)
		check(demo.open_cache(hive) and not demo.open_cache(hive) and demo.inventory.materials.get("honeycomb",0)==before+1,"One exact ordinary loot take")
		check(stage.break_hive(hive) and not stage.hive_active(hive) and not stage.actor_by_id.has("bees_"+hive.id) and not stage.dropped_loot().any(func(r):return r.id==hive.id),"An empty broken smoked hive cannot recreate swarms or rewards")
		for enemy in stage.enemies:enemy.hp=0.;enemy.mode="dead"
		check(stage.is_calm() and stage.exit_reachable(),"Peaceful comb does not block Calm gate")
		check(demo.checkpoint(),"Taken-and-broken checkpoint")
		demo._resume_slot(demo.run.slot)
		stage=demo.stage;stage.set_process(false);stage.set_physics_process(false)
		await process_frame
		check(not stage.hive_reward_available(hive.id) and not stage.actor_by_id.has("bees_"+hive.id) and demo.inventory.materials.get("honeycomb",0)==before+1,"No duplicate honeycomb after finalize/reload")
	check(blocked_seen,"Generated encounter exercises blocked path")
	print("Censer bees: ",checks," checks, ",failures," failures")
	quit(failures)
