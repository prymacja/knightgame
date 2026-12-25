extends SceneTree

# Cross-feature regression: actual game entry, legal simultaneous equipment,
# mounted light/guard/attack art together, item catalog and live persistence.
const Inventory=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const Rig=preload("res://wardrobe.gd")
const Icon=preload("res://item_icons.gd")
const DIR:="user://major-expansion-integration"
var failures:=0
func check(ok:bool,words:String)->void:
	print("PASS " if ok else "FAIL ",words)
	if not ok: failures+=1
func _initialize()->void:
	run.call_deferred()

func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	var demo=flow.active
	demo.store.directory=DIR
	demo.selected_profile={"name":"Integration","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	var gear:Inventory=demo.inventory
	gear.move("wooden_shield","backpack")
	for item in ["spear","mace","wooden_shield","lantern"]:
		check(demo.spawn_item(item),"Real expedition spawner grants %s"%item)
	check(demo.spawn_item("amber",3) and demo.spawn_item("water_bottle",2) and gear.material_count("amber")==3 and gear.material_count("water_bottle")==2,"Material stacks granted through the persistent spawner")
	check(gear.move("spear","right_arm") and gear.move("wooden_shield","left_arm") and gear.move("lantern","accessories"),"Spear, wooden shield and mounted lantern equip together through actual inventory transactions")
	check(gear.can_attack() and gear.can_guard() and gear.lantern_mounted() and gear.has_torch_equipped(),"All three live combat/lighting capabilities remain active")
	var before:=Store.export_inventory(gear)
	check(not gear.move("mace","left_arm") and not gear.move("torch","left_arm") and not gear.move("lantern","hand") and Store.export_inventory(gear)==before,"Invalid second weapon/light and synthetic hand are rejected transactionally")
	var legacy:=Inventory.new()
	var legacy_record:=Store.export_inventory(legacy)
	legacy_record.body["hand"]="torch"
	Store.restore_inventory(legacy,legacy_record)
	check(not legacy.body.has("hand") and legacy.location("torch")=="backpack","Legacy synthetic hand is stowed without losing its item")
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	stage.enemies.clear()
	stage.player=stage.plan.entry
	stage.painting._bind_lamps(stage.player)
	var lamp:Vector4=stage.light.get_shader_parameter("hand_lamp")
	check(Vector2(lamp.z,lamp.w)==stage.player and lamp!=Vector4.ZERO and not stage.light.get_shader_parameter("held_torch"),"Mounted lantern emits centered body light, not a held-torch pulse")
	check(stage.guard_capacity()==65.,"Actual wooden guard capacity applies with spear and mounted lantern")
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	stage._input(click)
	stage._knight(1./60.,Vector2.ZERO,false)
	check(stage.cut==stage.Cut.THRUST and stage._strike_weapon()=="spear" and is_equal_approx(stage.swing_duration,stage.Cut.SPEAR_THRUST_SECONDS),"Real mounted-lantern/wood-shield loadout starts the correct spear thrust on left click")
	click.pressed=false
	stage._input(click)
	stage.swing=0.
	stage.attack_linger_frames_left=0
	stage.attack_pose_hold=false
	stage.attack_queue=0.

	# Check the three systems compose on the same native rig without edge
	# cropping, loss of a bright wick, or mismatched material/pigment alpha.
	var model:=Rig.new()
	model.lantern_lit=true
	var poses:=0
	var lit_poses:=0
	var ok:=true
	for weapon in ["spear","mace"]:
		if gear.body.right_arm!=weapon and not gear.move(weapon,"right_arm"): ok=false
		model.equip(gear.body,gear.accessories)
		for side in 8:
			for clip in ["Idle","Walk","Guard","Jab","Across","Rise","FallCut","AirJab","AirAcross"]:
				var count:int=Rig.CLIPS[clip]
				for frame in range(0,count,3):
					model.render(clip,frame,side,0.)
					var bounds:=model.pixels.get_used_rect()
					if not bounds.has_area() or bounds.position.x<1 or bounds.position.y<1 or bounds.end.x>=model.pixels.get_width() or bounds.end.y>=model.pixels.get_height(): ok=false
					# The real pose can briefly cover the wick with steel;
					# when visible its material must be fully emissive.
					if model.mounted_wick.is_finite():
						lit_poses+=1
						var at:=Vector2i(Vector2(Rig.ANCHOR)+model.mounted_wick.floor())
						if not Rect2i(Vector2i.ZERO,model.relief.get_size()).has_point(at) or model.relief.get_pixelv(at).b<.99: ok=false
					poses+=1
	check(ok and lit_poses>poses*.95,"All %d combined spear/mace + wooden shield + lit-mounted-lantern poses keep the native plate intact (%d visible wicks)"%[poses,lit_poses])
	check(gear.move("spear","right_arm") and gear.legal_loadout(),"Switching mace back to spear preserves legal guard and lantern mount")
	gear.set_condition("lantern", .5, false)
	gear.burn_lights(3.)
	check(is_equal_approx(gear.condition_of("lantern"), .5-3./Inventory.LANTERN_SECONDS),"Mounted lamp expends oil exactly once")
	gear.set_condition("spear", .6, false)
	gear.set_condition("wooden_shield", .7, false)
	stage.barrier=36.
	var had_seed:int=demo.run.seed
	var exports:=Store.export_inventory(gear)
	check(demo.checkpoint(),"Combined loadout checkpoints in a real dungeon run")
	var slot:int=demo.run.slot
	demo._resume_slot(slot)
	var restored:Inventory=demo.inventory
	check(demo.run.seed==had_seed and Store.export_inventory(restored)==exports and restored.lantern_mounted(),"Save reload restores all three equipped items and condition exactly")
	check(restored.material_count("amber")==3 and restored.material_count("water_bottle")==2,"Material quantities survive real save with mounted combat equipment")
	check(is_equal_approx(demo.stage.barrier,36.) and demo.stage.guard_capacity()==65.,"Wooden guard's partial barrier survives save/reload")
	# Every catalogue entry and provision has one independently prepared
	# 32x32 transparent icon even if it is not currently equipable.
	var icons:=Icon.new()
	icons.configure(Rig.DEFAULT)
	var keys:Array=Inventory.registered_ids()
	var icon_ok:=true
	for id:String in keys:
		var tex:Texture2D=icons.icon(id)
		if tex==null or tex.get_size()!=Vector2(32,32) or not tex.get_image().get_used_rect().has_area():
			print("Missing or malformed catalog icon: ",id)
			icon_ok=false
	check(icon_ok,"All %d equipment/provision/material registry icons are native 32x32 and nonempty"%keys.size())
	print("Major expansion integration failures ",failures)
	quit(failures)
