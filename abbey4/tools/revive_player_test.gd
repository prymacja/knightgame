extends SceneTree
# Actual expedition entry, real lethal hit and Game Over button routes,
# durable pending death/revival, failure rollback and explicit Codex exit.
const Store=preload("res://expedition/run_store.gd")
# Exercise the exact interruption window: Codex committed, but the
# stale slot remains. Use only a disposable audit directory.
class PartialDeathStore extends Store:
	var fail_delete_once:=true
	func record_death(data:Dictionary)->Error:
		var path:=_path(data.slot)
		var stale:=FileAccess.get_file_as_bytes(path)
		var result:=super.record_death(data)
		if result==OK and fail_delete_once:
			fail_delete_once=false
			var file:=FileAccess.open(path,FileAccess.WRITE)
			file.store_buffer(stale)
			file.close()
			return ERR_CANT_CREATE
		return result

var checks:=0
var failures:=0
var flow
var demo
var game
var graphical:=false

func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func _initialize()->void:
	run.call_deferred()

func frames()->void:
	for i in 3:await process_frame
	if graphical:await RenderingServer.frame_post_draw

func freeze_stage()->void:
	game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	demo.set_process(false)
	game.settings.godmode=false

func capture(label:String)->void:
	if not graphical:return
	game._process(0.)
	game.painting.queue_redraw()
	await frames()
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("revive-player-"+label+".png"))

func click(button:Button)->void:
	var at:=button.get_global_rect().get_center()
	var movement:=InputEventMouseMotion.new()
	movement.position=at;movement.global_position=at
	root.push_input(movement,true)
	for held in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT;event.position=at;event.global_position=at;event.pressed=held
		root.push_input(event,true)

func kill()->void:
	game.hp=1
	game.stamina=17.
	game.invulnerable=0.
	var foe=game.Devil.new()
	game._configure_enemy(foe,"small_demon")
	game._apply_hit_damage(1000.,Vector2.RIGHT,foe)
	check(game.hp==0 and game.phase==game.Phase.DEAD,"Actual lethal unblocked hit reaches dead combat phase")
	demo._process(0.)
	check(game.death_reveal_active() and not demo.death_choice_active and saved().death_pending,"Lethal injury saves immediately, but the fall plays before the modal")
	for i in range(ceili(preload("res://death_presentation.gd").HUMAN_ANIMATION*60.)+9):game._combat_step(1./60.)
	demo._process(0.)
	await frames()

func saved()->Dictionary:
	return demo.store.load_slot(demo.run.slot)

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	flow=current_scene
	flow.open_destination("expedition")
	await frames()
	demo=flow.active
	var folder:="user://revive-player-"+str(Time.get_ticks_usec())
	demo.store.directory=folder
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await frames()
	freeze_stage()
	demo.inventory.gold=53
	demo.inventory.add_to_backpack("bandage",3)
	demo.run.last_rest=float(demo.run.minutes)-20.*60.
	game.player=game._resolve_player(game.plan.entry+Vector2(45.,26.))
	var site:Vector2=game.player
	var initial_clock:float=demo.run.minutes
	var initial_rest:float=demo.run.last_rest
	var run_id:String=demo.run.id
	var slot:int=demo.run.slot
	var first_fixture:String=game.plan.fixtures[0].id
	game.light_fixture(game.plan.fixtures[0])
	game.floor_state.opened["revive-audit"]=true
	var old_enemy_count:int=game.enemies.size()
	var old_stage:Node=game
	await kill()
	var dead_inventory:=Store.export_inventory(demo.inventory)
	var death_save:=saved()
	check(demo.death_choice_active and demo.suspended and game.paused and is_instance_valid(demo.death_revive_button) and demo.death_revive_button.text=="Revive" and demo.death_exit_button.text=="Return to Expeditions","Game Over offers revive and original exit while world is frozen")
	check(death_save.hp==0 and death_save.death_pending and death_save.id==run_id and death_save.inventory==dead_inventory and demo.store.codex().is_empty(),"Death checkpoints exact zero-health inventory without a Codex outcome")
	check(demo.checkpoint() and saved().death_pending and demo.store.codex().is_empty(),"Repeated checkpoint cannot prematurely finalize death")
	await capture("game-over")
	# Failed revive must leave the prior dead checkpoint usable.
	var invalid:=folder+"-not-a-directory"
	var output:=FileAccess.open(invalid,FileAccess.WRITE)
	output.store_string("fixture");output.close()
	demo.store.directory=invalid
	demo.death_revive_button.pressed.emit()
	demo.store.directory=folder
	check(game==old_stage and game.hp==0 and game.phase==game.Phase.DEAD and demo.suspended and demo.run.death_pending and demo.run.last_rest==initial_rest and saved().hp==0,"Failed Revive rolls back health, fatigue and pending marker")
	check(Store.export_inventory(demo.inventory)==dead_inventory and demo.store.codex().is_empty(),"Failed Revive leaves inventory and Codex untouched")
	# A fresh successful button click keeps the very same scene/objects.
	click(demo.death_revive_button)
	await frames()
	check(game==old_stage and demo.stage==old_stage and game.player==site and game.hp==100 and game.stamina==100. and game.stamina_cap==100. and game.phase==game.Phase.FIGHT and not game.paused and not demo.suspended and not is_instance_valid(demo.dialog),"Actual Revive click restores full vitals and resumes same floor at exact point")
	check(demo.run.minutes==initial_clock and demo.run.last_rest==initial_clock-demo.STAMINA_RESTED_HOURS*60. and Store.export_inventory(demo.inventory)==dead_inventory,"Revive changes only necessary excess fatigue, not calendar or physical inventory")
	check(game.enemies.size()==old_enemy_count and game.floor_state.opened.has("revive-audit") and game.floor_state.lit_fixtures.has(first_fixture),"Enemies, loot ledger and ordinary fixtures remain exactly in place")
	var healthy:=saved()
	check(healthy.hp==100 and healthy.stamina==100. and not healthy.has("death_pending") and demo.store.codex().is_empty(),"Durable revived run is alive with no death outcome")
	var attack:=InputEventMouseButton.new()
	attack.button_index=MOUSE_BUTTON_LEFT;attack.pressed=true;attack.position=Vector2(900,360)
	root.push_input(attack,true)
	check(game.attack_queue>0. or game.attack_held,"Actual player attack input works again after Revival")
	attack.pressed=false;root.push_input(attack,true)
	game.pause_game();game.resume_game()
	await capture("revived-floor")
	# Pending death is saved through GameFlow's ordinary exit/reopen route.
	await kill()
	var pending_position:Vector2=game.player
	flow.open_destination("")
	await frames()
	flow.open_destination("expedition")
	await frames()
	demo=flow.active
	demo.store.directory=folder
	demo._resume_slot(slot)
	await frames()
	freeze_stage()
	check(demo.run.id==run_id and game.player==pending_position and game.hp==0 and game.paused and demo.death_choice_active and demo.store.codex().is_empty(),"Closing/reopening the ordinary game destination restores pending Game Over at exact floor")
	click(demo.death_revive_button)
	await frames()
	check(game.hp==100 and not game.paused and saved().hp==100 and demo.store.codex().is_empty(),"Resumed pending save can Revive without recording a death")
	# The same mechanism on a live wilderness encounter also keeps its
	# return data and the parked horse rather than resetting the scene.
	demo.run.horse_owned=true
	demo._open_surface("world")
	await frames()
	demo._start_wilderness()
	await frames()
	check(demo._in_encounter(),"Actual wilderness combat encounter entered")
	if not demo._in_encounter():
		quit(failures+1)
		return
	freeze_stage()
	if game.player_mounted():game.toggle_mount()
	var parked:bool=game.parked_horse
	var parked_at:Vector2=game.parked_position
	var encounter_id:int=demo.run.encounter.seed
	var return_at:Vector2=demo.run.encounter.return_position
	var encounter_stage:Node=game
	var encounter_at:Vector2=game.player
	await kill()
	check(saved().death_pending and saved().encounter.seed==encounter_id and saved().encounter.return_position==return_at and demo.store.codex().is_empty(),"Dead wilderness checkpoint retains original encounter and overland return")
	click(demo.death_revive_button)
	await frames()
	check(demo.stage==encounter_stage and game.player==encounter_at and game.hp==100 and game.stamina==100. and game.parked_horse==parked and game.parked_position==parked_at and not saved().has("death_pending"),"Revive preserves same mounted or parked horse encounter, position and full vitals")
	await capture("revived-wilderness")
	await kill()
	var dead:=saved()
	var interruption:=PartialDeathStore.new()
	interruption.directory=folder
	demo.store=interruption
	click(demo.death_exit_button)
	await frames()
	var stale_path:=interruption._path(slot)
	var stale_bytes:=FileAccess.get_file_as_bytes(stale_path)
	check(demo.death_finalized and demo.death_revive_button.disabled and demo.death_exit_button.text=="Retry Saving Outcome" and FileAccess.file_exists(stale_path) and demo.store.load_slot(slot).is_empty(),"Codex commit with interrupted deletion disables Revive and suppresses stale slot")
	demo.death_revive_button.pressed.emit()
	check(game.hp==0 and demo.suspended and demo.checkpoint() and FileAccess.get_file_as_bytes(stale_path)==stale_bytes,"Finalized outcome cannot be revived or overwritten by another checkpoint")
	click(demo.death_exit_button)
	await frames()
	var outcomes:Array=demo.store.codex().filter(func(entry):return entry.id==run_id)
	check(demo.run.is_empty() and demo.store.load_slot(slot).is_empty() and outcomes.size()==1 and outcomes[0].outcome=="Died in the wilderness","Only original death-exit button removes slot and records exactly one correct Codex outcome")
	check(demo.store.record_death(dead)==OK and demo.store.codex().filter(func(entry):return entry.id==run_id).size()==1,"Permanent death retry stays idempotent")
	var invalid_dead:Dictionary=demo.store.new_run(3,77,{"name":"Audit"})
	invalid_dead.hp=0
	check(demo.store.save_run(invalid_dead)==ERR_INVALID_DATA,"Arbitrary zero HP save is still rejected")
	invalid_dead.hp=100
	invalid_dead.death_pending=true
	check(demo.store.save_run(invalid_dead)==ERR_INVALID_DATA,"A living slot cannot be saved with a pending-death marker")
	print("Temporary player revive audit: ",checks," checks, failures ",failures)
	quit(failures)
