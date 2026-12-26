extends SceneTree
# Native round-shield render, equipment, crest exclusion, both hand/guard
# behavior and completed in-game front/profile/rear screenshots.
const Rig=preload("res://wardrobe.gd")
const Gear=preload("res://equipment_data.gd")
const Icons=preload("res://item_icons.gd")
const Layout=preload("res://expedition/layout.gd")
const Store=preload("res://expedition/run_store.gd")
const Item:="round_wooden_shield"
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func frames()->void:
	await process_frame
	await process_frame
func native_audit()->void:
	var icons:=Icons.new()
	icons.configure({"crest":"cross"})
	var icon:=icons.icon(Item).get_image()
	check(icon.get_size()==Vector2i(32,32) and icon.get_used_rect().size.x>=26 and icon.get_used_rect().size.y>=26,"Independent inventory drawing fills native 32 texel slot")
	var alpha:Dictionary={}
	for y in 32:
		for x in 32: alpha[icon.get_pixel(x,y).a]=true
	check(alpha.size()==2 and alpha.has(0.) and alpha.has(1.),"Hard native alpha only")
	check(icon.get_pixel(15,15).r>.5 and icon.get_pixel(9,15)!=icon.get_pixel(15,15),"Raised central boss distinct from planked wood")
	icons.configure({"crest":"not-a-valid-crest","cloth":Color.RED})
	check(icons.icon(Item).get_image().get_data()==icon.get_data(),"Icon never adopts heraldry")
	var r:=Rig.new()
	for right in [false,true]:
		r.look=Rig.DEFAULT.duplicate()
		r.look.left_arm="sword" if right else Item
		r.look.right_arm=Item if right else "sword"
		r.look.surcoat=false
		r.look.crest="cross"
		for heading in 8:
			for clip in ["Idle","Guard","Walk","Jab"]:
				var frame:=mini(3,r.CLIPS[clip]-1)
				r.render(clip,frame,heading)
				var count:=r.shield_face_pixels.size()
				check(count>4,"Visible round shield in %s hand heading %d %s (%d pixels)"%[right,heading,clip,count])
				var wood:=0
				var iron:=0
				for at:Vector2i in r.shield_face_pixels:
					var screen:=Vector2i(r.pixels.get_width()-1-at.x,at.y) if r.mirror else at
					var mat:Color=r.relief.get_pixelv(screen)
					if mat.r>.20: iron+=1
					if mat.r<.10: wood+=1
					check(not r.visible_stamps.has(at),"Round shield cannot own crest detail")
				check(wood>0 and iron>0,"Round shield retains wood and metal materials in final pose")
				var before:=r.pixels.get_data()
				r.look.crest=""
				r.render(clip,frame,heading)
				check(before==r.pixels.get_data(),"Crest does not affect round shield body pixels")
				r.look.crest="cross"
func _initialize()->void:
	native_audit()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("dungeon")
	await frames()
	var g=flow.active
	g.set_process(false)
	g.set_physics_process(false)
	g.resume_game()
	g.exploration=true
	g.phase=g.Phase.FIGHT
	g.settings.godmode=false
	g.settings.global_light=.38
	g.settings.brightness=1.
	g.settings.distance=16.
	g.player=Vector2(824,328)
	g.zoom_distance=-1.
	g._set_distance(1.)
	g.mouse_in_window=false
	g.inventory.accessories.assign(["lantern"])
	g.inventory.set_condition("lantern",1.,false)
	g.enemies.clear()
	check(Item in Gear.SHIELDS and Item in Gear.HANDS and Item in Gear.registered_ids() and Item in Gear.SHOP_STOCK,"New shield is a purchasable/spawnable unique inventory item")
	check(Gear.shield_type(Item)=="wooden_shield","All common guard behavior delegates to existing medium wooden shield")
	for right in [false,true]:
		g.inventory.body.left_arm="sword" if right else Item
		g.inventory.body.right_arm=Item if right else "sword"
		g.inventory.set_condition(Item,1.,false)
		check(g.inventory.shield_item()==Item and g.inventory.can_guard() and is_equal_approx(g.inventory.guard_speed_factor(),.58),"Actual guard item in either hand retains wooden movement")
		check(g.guard_capacity(Item)==65. and g.guard_texture(Item)==g.guard_texture("wooden_shield") and g.guard_origin(Item)==g.guard_origin("wooden_shield") and g._guard_runs_for(Item)==g._guard_runs_for("wooden_shield"),"Exact shared wooden reticle, origin, capacity and collision mask")
		check(g.bash_push_speed(Item)==g.bash_push_speed("wooden_shield"),"Same wooden bash")
		g.hp=100
		g.barrier=65.
		g.guard=true
		g.broken=0.
		g.shield_lock=0.
		g.direction=Vector2.RIGHT
		g.guard_age=.1
		var d=g.Devil.new()
		d.pos=g.player+Vector2.RIGHT*45.
		g._receive(d)
		check(g.hp==100 and g.barrier==57. and is_equal_approx(g.inventory.condition_of(Item),1.-.018*1.55/5.),"Perfect block identical wear and capacity")
		g.guard_age=.35
		g._receive(d)
		check(g.hp==100 and g.barrier==23. and is_equal_approx(g.inventory.condition_of(Item),1.-(.018+.06)*1.55/5.),"Regular block identical wear")
		g.inventory.set_condition(Item,0.,false)
		check(not g.inventory.can_guard(),"Broken round shield cannot block")
		g.inventory.set_condition(Item,.76,false)
		g.guard=false
		g.parry=0.
		g.injury=0.
		g.flash=0.
		g.painting.sparks.clear()
		g.impulse=Vector2.ZERO
		if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
			var out:=OS.get_environment("TEMP").path_join("knightgame-round-shield")
			DirAccess.make_dir_recursive_absolute(out)
			for heading in [1,2,4,6]:
				g.direction=Vector2.from_angle(heading*TAU/8.)
				g._process(.01)
				g.hud._process(.016)
				g.painting.queue_redraw()
				await frames()
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join("%s-%d.png"%["right" if right else "left",heading]))
			# Actual blocking face with medium shield reticle.
			g.guard=true
			g.guard_age=.4
			g.barrier=65.
			g.barrier_shown=65.
			g.direction=Vector2.DOWN
			g._process(.01)
			g.hud._process(.25)
			g.painting.queue_redraw()
			await frames()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("%s-guard.png"%["right" if right else "left"]))
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		var out:=OS.get_environment("TEMP").path_join("knightgame-round-shield")
		flow.equipment.open(g.inventory)
		await frames()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("inventory.png"))
		flow.equipment.close()
	# Chest reward selection must retain all pre-existing deterministic
	# choices on legacy floors, including exposed/partially collected
	# caches, while the new flag alone adds the new shield to new floors.
	var new_drops:=0
	var old_drops:=0
	for seed in 256:
		var old:=RandomNumberGenerator.new()
		old.seed=seed
		var expected:Dictionary={"gold":old.randi_range(5,9)}
		expected[Layout.LEGACY_CHEST_GEAR[old.randi_range(0,Layout.LEGACY_CHEST_GEAR.size()-1)]]=1
		expected[["fuel","potion","torch"][old.randi_range(0,2)]]=1
		old.seed=seed
		var legacy:=Layout.revised_prop_loot("chest",0,old,false,false,false,true)
		check(legacy==expected,"Legacy chest seed and exact reward preserved")
		old_drops+=int(legacy.has(Item))
		old.seed=seed
		new_drops+=int(Layout.revised_prop_loot("chest",0,old,false,true).has(Item))
	check(old_drops==0 and new_drops>0,"Only new floor chest pool may roll round shield (%d/%d)"%[new_drops,256])
	# Real generated floor save/load with active shield, worn condition,
	# and depleted temporary barrier, including the new pool flag.
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://round-shield-test"
	demo.selected_profile={"name":"Round shield audit"}
	demo.seed_text="42"
	demo._start_run()
	demo.inventory.body.left_arm=Item
	demo.inventory.body.right_arm="sword"
	demo.inventory.set_condition(Item,.76,false)
	demo.run.barrier=100.
	demo._enter_floor(0)
	var deadline:=Time.get_ticks_msec()+20000
	while demo.loading_floor and Time.get_ticks_msec()<deadline: await process_frame
	check(demo._in_floor(),"Generated expedition floor loaded")
	if demo._in_floor():
		var stage=demo.stage
		stage.set_process(false)
		stage.set_physics_process(false)
		check(stage.barrier==65. and stage.floor_state.get("round_shield_loot_v1",false),"New floor clamps guard to wood and stores explicit loot revision")
		stage.barrier=27.
		stage.snapshot()
		check(demo.checkpoint(),"Actual round shield checkpoint succeeds")
		var saved:Dictionary=demo.store.load_slot(demo.run.slot)
		var restored:=Gear.new()
		Store.restore_inventory(restored,saved.inventory)
		check(restored.shield_item()==Item and is_equal_approx(restored.condition_of(Item),.76) and restored.shield_type(Item)=="wooden_shield" and saved.barrier==27.,"Saved item ID, material class, condition and depleted barrier round-trip")
	print("Round wooden shield audit: ",checks," checks, failures ",failures)
	quit(failures)
