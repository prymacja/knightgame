extends SceneTree
const Ease=preload("res://at_ease.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func _initialize()->void: run.call_deferred()
func motion()->InputEventMouseMotion:
	var e:=InputEventMouseMotion.new()
	e.position=Vector2(640,350)
	e.relative=Vector2(1,0)
	return e
func run()->void:
	var clock:=Ease.new()
	for weapon in ["sword","spear","mace","halberd","battle_axe"]:
		for side in ["right_arm","left_arm"]:
			var body:={"right_arm":"","left_arm":""}
			body[side]=weapon
			clock.reset()
			clock.advance(10.,false,body)
			check(not clock.active(body),"Exactly ten seconds must remain normal")
			clock.advance(.017,false,body)
			check(clock.active(body),"Supported weapon and hand")
			clock.advance(.017,true,body)
			check(not clock.active(body) and clock.seconds==0.,"Busy immediately interrupts")
	for weapon in ["torch","lantern","greatsword","shield",""]:
		var body:={"left_arm":weapon}
		clock.advance(11.,false,body)
		check(not clock.active(body) and clock.seconds==0.,"Unsupported weapon remains normal")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://at-ease-test-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo.set_process(false)
	var town=demo.stage
	town.set_process(false)
	demo.inventory.body.right_arm="sword"
	demo.inventory.body.left_arm=""
	var inventory_before:=Store.export_inventory(demo.inventory)
	var pos:Vector2=town.player
	town.ease.seconds=9.9
	town._process(.05)
	check(not town.at_ease_active(),"Actual Town player stays normal before threshold")
	town._process(.08)
	check(town.at_ease_active() and town.player==pos,"Actual Town player at ease without translation")
	if DisplayServer.get_name()!="headless":
		await process_frame
		await RenderingServer.frame_post_draw
		check(town.knight.last[0]=="AtEase","Town draws actual native pose")
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("at-ease-town.png"))
	town._input(motion())
	check(not town.at_ease_active(),"Town aim movement cancels immediately")
	town.ease.seconds=11.
	town.process_mode=Node.PROCESS_MODE_DISABLED
	check(town.ease.seconds==0.,"Surface pause clears inactivity")
	town.process_mode=Node.PROCESS_MODE_INHERIT
	var foot_count:=0
	# The real Town now has three or four mounted knights. Test each
	# remaining pedestrian, across the actual entry and two deterministic
	# population variants, without changing anyone's mounted assignment.
	# This retains at least the three original planted-pose witnesses.
	for seed_value:int in [-1,883,884]:
		if seed_value>=0:town._populate_settlement(seed_value,false)
		var pop=town.inhabitants
		var knights:Array=pop.actors.filter(func(a):return a.role=="knight")
		var foot_knights:Array=knights.filter(func(a):return not pop._mounted(a))
		var riders:Array=knights.filter(func(a):return pop._mounted(a))
		check(knights.size()==5 and not foot_knights.is_empty() and not riders.is_empty(),"Town population has actual mounted and on-foot knights in entry %d"%seed_value)
		for actor:Dictionary in foot_knights:
			foot_count+=1
			check(Ease.supported(actor.look),"On-foot knight has supported actual weapon")
			actor.until_ease=0.
			pop._stop(actor,.5)
			check(actor.at_ease and actor.wait>=5. and actor.wait<=18. and pop._pose_key(actor).z==2,"NPC knight pauses with native AtEase key")
			pop._prepare_pose(actor,pop._pose_key(actor))
			check(actor.pose.key.z==2 and actor.pose.pitch==2.,"Cached native knight rest pose")
			var at:Vector2=actor.position
			actor.wait=1.
			pop._update_actor(actor,.5,pos)
			check(actor.at_ease and actor.position==at,"AtEase knight does not translate")
			actor.wait=.01
			pop._update_actor(actor,.02,pos)
			check(not actor.at_ease,"Knight leaves pose at end of pause")
		for rider:Dictionary in riders:
			# Rider has its own real stopping/starting path. Even with the
			# pedestrian rest timer expired, the rider stays mounted and
			# never plants a weapon through the horse or caches a foot pose.
			rider.until_ease=0.
			rider.walking=false
			rider.wait=1.
			var at:Vector2=rider.position
			pop._update_actor(rider,.5,pos)
			pop._prepare_pose(rider,pop._pose_key(rider))
			check(not rider.at_ease and rider.position==at and rider.pose.key.z==3 and rider.pose.pitch==2.,"Mounted knight pauses in the native saddle pose")
			rider.wait=.01
			pop._update_actor(rider,.02,pos)
			check(not rider.at_ease and pop._mounted(rider) and pop._pose_key(rider).z==3,"Mounted knight remains in saddle after pause ends")
		var peasants:Array=pop.actors.filter(func(a):return a.role=="man" and not pop._mounted(a))
		check(not peasants.is_empty(),"Actual on-foot commoner available")
		if not peasants.is_empty():
			var peasant:Dictionary=peasants[0]
			pop._stop(peasant,.5)
			check(not peasant.at_ease and pop._pose_key(peasant).z!=2,"Ordinary wandering actor remains unchanged")
	check(foot_count>=3,"At least three independently generated on-foot knight rest witnesses")
	check(Store.export_inventory(demo.inventory)==inventory_before,"Town inactivity changes no inventory")
	demo._open_surface("world")
	await process_frame
	var world=demo.stage
	world.set_process(false)
	world.ease.seconds=9.99
	world._process(.03)
	check(world.at_ease_active(),"Overland character enters armed idle")
	world._input(motion())
	check(not world.at_ease_active(),"Overland input wakes immediately")
	demo._enter_floor(0)
	await process_frame
	var game=demo.stage
	game.set_physics_process(false)
	game.enemies.clear()
	game.phase=game.Phase.READY
	game.velocity=Vector2.ZERO
	game.impulse=Vector2.ZERO
	game.ease.seconds=9.9
	game._physics_process(.05)
	check(not game.at_ease_active(),"Actual dungeon player remains idle before threshold")
	game._physics_process(.08)
	check(game.at_ease_active(),"Actual dungeon player enters armed idle")
	if DisplayServer.get_name()!="headless":
		game.painting.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		check(game.painting.knight.last[0]=="AtEase","Actual dungeon renderer selects AtEase")
		var saved_accessories:Array[String]=game.inventory.accessories.duplicate()
		var saved_condition:Dictionary=game.inventory.condition.duplicate(true)
		var saved_lantern:bool=game.inventory.lantern_enabled
		if not game.inventory.lantern_mounted(): game.inventory.accessories.append("lantern")
		game.inventory.set_condition("lantern",1.,false)
		game.inventory.lantern_enabled=true
		game._process(.016)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("at-ease-dungeon-lit.png"))
		# Finished native turn shown on uninterrupted terrain, rather than
		# the shadowed arrival threshold. This is the actual game renderer
		# at a normal close-distance setting, not a rescaled asset mockup.
		var saved_position:Vector2=game.player
		var saved_direction:Vector2=game.direction
		var saved_aimed:bool=game.aimed
		var saved_zoom:float=game.settings.distance
		var saved_global:float=game.settings.global_light
		var saved_body:Dictionary=game.inventory.body.duplicate()
		for room:Vector2 in game.plan.rooms:
			if game._resolve(room+Vector2.RIGHT*45.,13.).distance_to(room+Vector2.RIGHT*45.)<1. and game._resolve(room-Vector2.RIGHT*45.,13.).distance_to(room-Vector2.RIGHT*45.)<1.:
				game.player=room
				break
		game.direction=Vector2.DOWN
		game.aimed=true
		game.settings.distance=16.
		game.settings.global_light=.38
		game.zoom_distance=-1.
		game._set_distance(1.)
		for weapon in ["sword","mace","spear"]:
			game.inventory.body.right_arm=weapon
			game.inventory.body.left_arm="plain_wooden_shield"
			game.ease.seconds=11.
			game._process(.016)
			game.painting.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			check(game.painting.knight.last[0]=="AtEase","Actual terrain renders "+weapon+" rest")
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("at-ease-dungeon-reworked-"+weapon+".png"))
		for left in [false,true]:
			game.direction=Vector2(1.,-1.).normalized() if left else Vector2(-1.,-1.).normalized()
			for weapon in ["sword","mace","spear"]:
				game.inventory.body.right_arm="plain_wooden_shield" if left else weapon
				game.inventory.body.left_arm=weapon if left else "plain_wooden_shield"
				game.ease.seconds=11.
				game._process(.016)
				game.painting.queue_redraw()
				await process_frame
				await RenderingServer.frame_post_draw
				check(game.painting.knight.primary_arm_pose.get("far_rear",false),"Actual terrain shows tucked rear diagonal "+weapon)
				root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(("at-ease-dungeon-ne-left-" if left else "at-ease-dungeon-nw-right-")+weapon+".png"))
		game.inventory.body.assign(saved_body)
		game.player=saved_position
		game.direction=saved_direction
		game.aimed=saved_aimed
		game.settings.distance=saved_zoom
		game.settings.global_light=saved_global
		game.zoom_distance=-1.
		game._set_distance(1.)
		game.inventory.accessories=saved_accessories
		game.inventory.condition=saved_condition
		game.inventory.lantern_enabled=saved_lantern
	game._input(motion())
	check(game.ease.seconds==0. and not game.at_ease_active(),"Dungeon aim movement wakes immediately")
	game.ease.seconds=11.
	game.attack_queue=.1
	check(not game.at_ease_active(),"Attack supersedes rest before physics")
	game.attack_queue=0.
	game.ease.seconds=11.
	game.pause_game()
	check(game.ease.seconds==0. and not game.at_ease_active(),"Pause resets timer")
	check(Store.export_inventory(demo.inventory)==inventory_before,"Idle pose leaves gameplay equipment untouched")
	var sandbox=preload("res://sprite_test_area.gd").new()
	var rig=preload("res://wardrobe.gd").new()
	rig.look.right_arm="sword"
	rig.look.left_arm=""
	sandbox.configure_preview(rig,"male",{})
	root.add_child(sandbox)
	await process_frame
	sandbox.set_physics_process(false)
	sandbox.ease.seconds=9.9
	sandbox.advance_preview(.05,Vector2.ZERO,false,false)
	check(sandbox.pose_clip=="Idle","Male Studio playtest remains idle before threshold")
	sandbox.advance_preview(.08,Vector2.ZERO,false,false)
	check(sandbox.pose_clip=="AtEase","Male Studio playtest enters isolated native pose")
	sandbox._input(motion())
	sandbox.advance_preview(.016,Vector2.ZERO,false,false)
	check(sandbox.pose_clip=="Idle","Male Studio aim cancels rest")
	sandbox.ease.seconds=11.
	sandbox.advance_preview(.016,Vector2.RIGHT,false,false)
	check(sandbox.pose_clip=="Walk","Male Studio movement cancels rest")
	sandbox.queue_free()
	print("AtEase runtime audit ",checks," checks; failures ",failures)
	quit(failures)
