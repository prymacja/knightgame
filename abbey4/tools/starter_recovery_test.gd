extends SceneTree

const Store=preload("res://expedition/run_store.gd")
const Gear=preload("res://equipment_data.gd")
const Recovery=preload("res://health_recovery.gd")
var failures:=0

func check(ok:bool, description:String)->void:
	print("PASS " if ok else "FAIL ",description)
	if not ok: failures+=1

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var store:=Store.new()
	var data:=store.new_run(1,42,{"name":"Martin"})
	var gear:=Gear.new()
	Store.restore_inventory(gear,data.inventory)
	check(gear.backpack==["torch","surcoat"] and gear.torch_count()==1 and gear.condition_of("torch")==1. and gear.gold==20,"Fresh run gives exactly one full torch and one surcoat at no cost")
	check(gear.body==Gear.new().body,"Starting gifts do not replace equipped knight gear")
	var legacy:=Gear.new()
	Store.restore_inventory(legacy,{"gold":20})
	check(not legacy.owns("torch") and not legacy.owns("surcoat"),"Earlier saves without the gifts stay untouched")
	gear.set_condition("torch",.42,false)
	var restored:=Gear.new()
	Store.restore_inventory(restored,Store.export_inventory(gear))
	check(restored.torch_count()==1 and restored.backpack.count("surcoat")==1 and is_equal_approx(restored.condition_of("torch"),.42),"Restoring a save does not duplicate or refill starter items")
	var regen:=Recovery.new()
	var hp:=40
	for i in 99: hp=regen.advance(hp,.1)
	check(hp==40,"No recovery before ten seconds of active time")
	hp=regen.advance(hp,.1)
	check(hp==41,"Only one HP restored after ten seconds")
	for i in 70: hp=regen.advance(hp,.1)
	hp=30
	for i in 99: hp=regen.advance(hp,.1)
	check(hp==30,"Taking damage restarts the healing clock")
	hp=regen.advance(hp,.1)
	check(hp==31,"Recovery can resume after the damage-free interval")
	regen.reset()
	check(regen.advance(1,180.)==1,"Large render/loading delta does not accrue frozen time")
	for i in 200: hp=regen.advance(0,.1)
	check(hp==0,"Passive recovery cannot resurrect the player")
	for i in 200: hp=regen.advance(100,.1)
	check(hp==100 and regen.advance(99,.1)==99,"Full health cannot bank healing")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	flow.tuning.values.godmode=false
	demo.store.directory="user://starter-recovery-regression"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	check(demo.inventory.torch_count()==1 and demo.inventory.owns("surcoat") and demo.run.profile.name=="Martin","Live New Run receives both gifts and retains selected character")
	demo.set_process(false)
	demo.run.hp=67
	demo.surface_recovery.reset()
	for i in 100: demo._process(.1)
	check(demo.run.hp==68,"Live town play restores one HP in ten seconds")
	demo.pause_stage()
	for i in 200: demo._process(.1)
	check(demo.run.hp==68,"Paused expedition does not heal")
	demo.resume_stage()
	demo.stage._ask(demo.stage.landmarks[0])
	for i in 200: demo._process(.1)
	check(demo.run.hp==68,"A blocking town prompt does not heal")
	demo.stage.dismiss_prompt()
	demo._enter_floor(0)
	# Accommodate asynchronous floor transition implementations.
	for i in 240:
		if demo._in_floor(): break
		await process_frame
	check(demo._in_floor(),"Live descent enters a dungeon floor")
	if not demo._in_floor():
		quit(failures+1)
		return
	var dungeon=demo.stage
	dungeon.set_process(false)
	dungeon.set_physics_process(false)
	dungeon.hp=50
	dungeon.health_recovery.reset()
	# A stationary READY pose uses the same real physics path while avoiding
	# enemy strikes and their random timing during this regression.
	dungeon.phase=dungeon.Phase.READY
	dungeon.paused=false
	for i in 600: dungeon._physics_process(1./60.)
	check(dungeon.hp==51,"Live dungeon physics recovers one HP in ten seconds")
	dungeon.paused=true
	for i in 1200: dungeon._physics_process(1./60.)
	check(dungeon.hp==51,"Paused dungeon physics cannot heal")
	dungeon.paused=false
	dungeon.hp=0
	dungeon.phase=dungeon.Phase.DEAD
	for i in 100: dungeon._physics_process(.1)
	check(dungeon.hp==0,"Dungeon death cannot heal")
	dungeon.hp=51
	dungeon.phase=dungeon.Phase.READY
	check(demo.checkpoint() and demo.store.load_slot(demo.run.slot).hp==51,"Recovered HP persists in the normal checkpoint")
	print("Starter/recovery failures ",failures)
	quit(failures)
