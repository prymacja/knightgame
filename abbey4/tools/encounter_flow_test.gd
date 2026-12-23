extends SceneTree
# Real Game Demo transition via V from the World Map, mid-encounter resume,
# normal drop collection, exit lock and exact overland return. The separate
# wilderness art/combat and follower audits cover rendering and AI.
const Roster=preload("res://expedition/follower_roster.gd")
const Bindings=preload("res://input_bindings.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func snap(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await frames()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))
func key_v()->void:
	var press:=InputEventKey.new()
	press.physical_keycode=KEY_V
	press.pressed=true
	root.push_input(press)
	var release:=press.duplicate()
	release.pressed=false
	root.push_input(release)
func run()->void:
	Bindings.reset()
	check(Bindings.bindings().encounter==[[KEY_V,0],[]],"V is the default remappable encounter action")
	var old:=Bindings.defaults()
	old.erase("encounter")
	old.camp[0]=[KEY_V,0]
	Bindings.load_saved(old)
	check(Bindings.bindings().camp[0]==[KEY_V,0] and Bindings.bindings().encounter==[[],[]],"Existing remapped V is preserved instead of resetting old controls")
	Bindings.reset()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://encounter-flow-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	var offers:=Roster.make_offers(73)
	Roster.recruit(demo.run,offers[0])
	Roster.recruit(demo.run,offers[3])
	demo._open_surface("world")
	await frames()
	var world=demo.stage
	var origin:Vector2=world.player
	var heading:=Vector2.RIGHT
	world.facing=heading
	world.zoom=2
	world._update_camera()
	var depth:int=demo.run.depth
	var floors:Dictionary=demo.run.floors.duplicate(true)
	var gold:int=demo.inventory.gold
	var terrain:String=world.region.encounter_terrain(origin)
	demo.pause_stage()
	key_v()
	await frames()
	check(demo.run.location=="world" and not demo.run.has("encounter"),"V cannot enter encounter from paused world")
	demo.resume_stage()
	key_v()
	await frames(5)
	check(demo._in_encounter() and demo.run.location=="encounter","Real V input creates wilderness combat stage")
	if not demo._in_encounter():quit(failures+1);return
	var stage=demo.stage
	stage.set_physics_process(false)
	var encounter:Dictionary=demo.run.encounter
	check(encounter.return_position==origin and encounter.terrain==terrain and encounter.approach==heading and encounter.return_zoom==2,"Encounter records actual terrain and exact world return coordinates")
	check(stage.plan.enemies.size()==1 and stage.enemies.size()==1 and stage.plan.walls.is_empty(),"Exactly one existing enemy, no real dungeon walls")
	check(demo.run.depth==depth and demo.run.floors==floors,"Wilderness does not descend or pollute dungeon floor state")
	check(not stage.exit_reachable() and demo.interaction_prompt().get("kind","")!="encounter_exit","Exit unavailable while hostile enemy lives")
	demo._leave_wilderness()
	check(demo._in_encounter(),"Direct early exit cannot abandon combat")
	stage.player=stage.plan.entry+heading*36.
	var interrupted_at:Vector2=stage.player
	var id:int=stage.get_instance_id()
	check(demo.checkpoint(),"Active encounter checkpoints separately")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.location=="encounter" and saved.encounter.return_position==origin and saved.encounter.state.position==interrupted_at and saved.floors==floors,"Saved unfinished combat and exact interrupted position")
	demo._restore_location()
	await frames(5)
	stage=demo.stage
	stage.set_physics_process(false)
	check(demo._in_encounter() and stage.get_instance_id()!=id and stage.player==interrupted_at and stage.enemies.size()==1,"Resume reconstructs live encounter without respawning duplicate enemy")
	await snap("knight-wilderness-encounter-active")
	# Resolve a defeat through the actual shared death/loot hook. Dedicated
	# combat tests independently confirm manual and AI strike contact.
	var foe=stage.enemies[0]
	var drop_at:Vector2=foe.pos
	foe.hp=0.
	stage._finish_enemy_death(foe,heading)
	await frames()
	check(stage.is_calm() and stage.loot_marker_records().size()==1,"Real defeat creates exactly one collectible loot marker")
	stage.player=drop_at
	var prompt:Dictionary=demo.interaction_prompt()
	check(prompt.get("kind")=="loot" and not prompt.get("loot",{}).is_empty(),"Ordinary loot UI handles encounter enemy drops")
	demo._quick_pickup()
	check(stage.loot_marker_records().is_empty(),"Collect enemy loot through the normal pickup action")
	check(demo.checkpoint(),"Checkpoint completed encounter and claimed loot")
	demo._restore_location()
	await frames(5)
	stage=demo.stage
	stage.set_physics_process(false)
	check(stage.is_calm() and stage.enemies.is_empty() and stage.loot_marker_records().is_empty(),"Resumed completed encounter has no duplicate enemy or reward")
	stage.player=drop_at
	check(stage.player.distance_to(stage.plan.entry)>62. and stage.exit_reachable() and demo.interaction_prompt().get("kind")=="encounter_exit","Return option after victory is immediately available away from entry")
	demo._interact()
	await frames()
	check(demo.run.location=="world" and demo.stage.player==origin and demo.stage.zoom==2 and demo.stage.facing==heading,"Return to exact World position, same zoom and heading")
	check(not demo.run.has("encounter") and demo.run.floors==floors and demo.run.depth==depth,"Leaving clears only encounter state without modifying dungeon progress")
	check(demo.run.followers.size()==2 and demo.run.followers[0].combat and not demo.run.followers[1].combat,"Party identity remains persistent through encounter and return")
	key_v()
	await frames(5)
	check(demo._in_encounter() and demo.run.encounter.seed!=encounter.seed and demo.stage.enemies.size()==1,"Second V starts fresh independently seeded encounter")
	print("Wilderness encounter flow audit: ",checks," checks, failures ",failures)
	quit(failures)
