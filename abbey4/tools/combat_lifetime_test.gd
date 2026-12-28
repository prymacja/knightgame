extends SceneTree
## Scene transitions must release reciprocal enemy/companion references.
## Real campaign stages, actual run checkpoint, exact ally commitment restore.
const Rig=preload("res://wardrobe.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",label)
func frames()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false)
func prepare(stage)->Dictionary:
	var a=stage.follower_party.actors[0]
	var d=stage.enemies[0]
	# Explicitly arrange an actual committed exchange, including the
	# companion's physical per-strike hit ledger as well as current target.
	a.target=d;a.hit[d]=true;d.ally_target=a;d.ally_mark=a.pos
	d.mode="wind";d.timer=.45
	if d.creature=="bandit":stage.Bandits.render(d,stage.clock)
	var rig_refs:Array=[weakref(a.rig)]
	if d.bandit_rig!=null:rig_refs.append(weakref(d.bandit_rig))
	return {"actors":[weakref(a),weakref(d)],"rigs":rig_refs,"foe_id":stage.actor_by_id.find_key(d),"ally_id":a.record.id,"mark":d.ally_mark}
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames();current_scene.open_destination("expedition");await frames()
	var demo=current_scene.active
	demo.store.directory="user://combat-lifetime-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false)
	demo.run.followers=[{"id":"lifetime_ally","role":"knight","body":"male","name":"Sir Test","combat":true,"hp":100.,"look":Rig.DEFAULT.duplicate(true)}]
	var old_refs:Array=[]
	for iteration:int in 5:
		demo._enter_floor(0,"resume");await frames();freeze(demo.stage)
		var witness:=prepare(demo.stage)
		check(demo.checkpoint(),"Actual combat checkpoint before stage transition")
		var disk:Dictionary=demo.store.load_slot(demo.run.slot)
		check(disk.floors[0].enemies[witness.foe_id].ally_target_id==witness.ally_id and disk.floors[0].enemies[witness.foe_id].ally_mark==witness.mark,"Retain the real committed enemy target in saved data")
		old_refs.append_array(witness.actors+witness.rigs)
		# Real expedition floor change snapshots before freeing its Node.
		demo._enter_floor(4,"resume");await frames();freeze(demo.stage)
		var retained:=old_refs.filter(func(r):return r.get_ref()!=null).size()
		print("Transition ",iteration+1," retained old actor/rig references ",retained," / ",old_refs.size())
		check(retained==0,"Freed old combat actors and rigs after moving to another floor")
		demo._enter_floor(0,"resume");freeze(demo.stage)
		var new_foe=demo.stage.actor_by_id[witness.foe_id]
		check(new_foe.ally_target!=null and new_foe.ally_target.record.id==witness.ally_id and new_foe.ally_mark==witness.mark,"Re-entry restores target to the new companion, not its retired actor")
		new_foe=null
		await frames()
	# Exercise the other normal teardown route: exit to the slot panel,
	# then load the disk save with the same committed ally identity.
	var witness:=prepare(demo.stage)
	check(demo.checkpoint(),"Save mid-exchange before leaving to slots")
	var slot:int=demo.run.slot
	demo._show_slots();await frames()
	check((witness.actors+witness.rigs).all(func(r):return r.get_ref()==null),"Save-and-quit releases reciprocal combat references")
	demo._resume_slot(slot);freeze(demo.stage)
	var d=demo.stage.actor_by_id[witness.foe_id]
	check(d.ally_target!=null and d.ally_target.record.id==witness.ally_id and d.ally_mark==witness.mark,"Fresh slot resume binds exact stable ally ID and mark")
	d=null
	print("Combat lifetime audit: ",checks," checks, ",failures," failures")
	quit(failures)
