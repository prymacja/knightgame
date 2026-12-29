extends SceneTree
## Actual game flow, real slot persistence, native final pigment/anchor,
## no actor or loot duplication, and existing wilderness/Boss lifecycle.
const Motion=preload("res://human_fall_motion.gd")
const Rig=preload("res://wardrobe.gd")
const Kind=preload("res://enemy_kind.gd")
const Boss=preload("res://expedition/boss_one_layout.gd")
var checks:=0
var failures:=0
var graphical:=false
var demo
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",label)
func frames()->void:
	await process_frame
	await process_frame
	if graphical:await RenderingServer.frame_post_draw
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false);stage.resume_game()
func follower(id:String,body:String,role:String,look:Dictionary)->Dictionary:
	return {"id":id,"name":id,"body":body,"role":role,"look":look,"hp":100.,"price":5,"combat":role in ["knight","dog"]}
func room(g)->Vector2:
	for p:Vector2 in g.plan.rooms:
		if g._resolve(p,30.).distance_to(p)<.2 and g._resolve(p+Vector2(45,0),20.).distance_to(p+Vector2(45,0))<.2 and g._clear_path(p,p+Vector2(45,0)):return p
	return g.plan.entry
func add(g,id:String,sprite:String,at:Vector2,heading:int):
	var d=g.Devil.new();d.pos=at
	g._configure_enemy(d,sprite,hash(id),g.depth,2,false)
	var source:Dictionary={"id":id,"sprite":sprite,"position":at,"kind":"bandit" if sprite=="bandit" else "reanimated" if sprite=="skeleton" else "demon" if Kind.demon(sprite) or Kind.loose_swarm(sprite) else "dragon" if sprite in ["dragon","drake"] else "wild beast","bandit_seed":hash(id)}
	if sprite=="skeleton":source.skeleton_seed=hash(id);source.skeleton_depth=g.depth
	if sprite=="bandit":d.bandit_data.face=Vector2.from_angle(heading*TAU/8.)
	d.turn_heading=heading;d.facing=1. if heading in [0,1,7] else -1.;d.tactic_facing=Vector2.from_angle(heading*TAU/8.)
	g.floor_state.spawned_enemies.append(source);g.enemy_source_by_id[id]=source;g.actor_by_id[id]=d;g.enemies.append(d)
	return d
func ink(g,d)->Dictionary:
	var posed:Dictionary=g.painting._final_body_art(d)
	if posed.is_empty():return {}
	return {"pixels":posed.texture.get_image().get_region(Rect2i(posed.region)).get_data(),"pivot":posed.pivot,"scale":posed.scale,"at":d.pos,"wound":d.wound_seed,"face":d.recoil_facing,"order":d.death_order}
func actor_at(g,p:Vector2):
	for d in g.painting.fallen_bodies:
		if d.pos==p:return d
	return null
func settle(g,d)->void:
	g._devil(d,d.timer+.01)
	g.enemies.erase(d)
func capture(g,label:String)->void:
	if not graphical:return
	g._process(0.);g.painting.queue_redraw();await frames()
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("persistent-corpse-"+label+".png"))
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	demo=current_scene.active
	demo.store.directory="user://persistent-corpse-test-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run()
	demo.run.followers=[follower("corpse_knight","male","knight",Rig.DEFAULT.duplicate(true)),follower("corpse_dog","dog","dog",{"entity":"dog_black"})]
	demo._enter_floor(4);await frames()
	demo.set_process(false)
	var g=demo.stage;freeze(g)
	var base:=room(g);g.player=base;g.settings.global_light=.85;g.settings.distance=16.;g.zoom_distance=-1.;g._set_distance(1.)
	# Register actual real kill hooks for six distinct physical body types.
	# A saved mid-fall enemy restores immediately at its terminal native pose.
	var types:=["bandit","skeleton","wolf","giant_snake","drake","dragon"]
	var old:Dictionary={};var positions:Dictionary={};var expected:Dictionary={};var captured:Dictionary={}
	for i in types.size():
		var id:="persist_"+str(i);var at:=base+Vector2(36.+i*2.,i*4.);var d=add(g,id,types[i],at,(i+2)%8)
		d.wound_seed=(13+i)%16
		g._finish_enemy_death(d,Vector2.RIGHT)
		check(g.painting.fallen_bodies.has(d),types[i]+" fresh death registered")
		positions[id]=d.pos
		var remaining:float=d.timer
		settle(g,d);expected[id]=ink(g,d)
		check(not expected[id].is_empty(),types[i]+" native terminal pigment")
		if i==0: # simulate checkpoint in the middle of the collapse
			d.timer=remaining*.66;g.enemies.append(d)
		captured[id]=d
		old[id]=g.floor_state.corpses.get("corpse_"+id,{}).duplicate(true)
	# No-loot/claimed bodies still persist; don't mint anything on re-entry.
	g.floor_state.opened["corpse_persist_0"]=true
	for id in ["penitent","cantor","small_demon","bat_swarm","bee_swarm"]:
		var d=add(g,"cloud_"+id, id,base+Vector2(-30,20),0)
		if id=="bee_swarm":d.mode="dead";d.hp=0.;d.timer=0.
		else:g._finish_enemy_death(d,Vector2.RIGHT);settle(g,d)
		g.enemies.erase(d)
		check(not g.painting.fallen_bodies.has(d),id+" must never have a solid body")
	var escaped=add(g,"escaped_test","bandit",base+Vector2(-18,-29),0);escaped.flight_state="escaped";escaped.hp=0.;escaped.mode="dead";g.enemies.erase(escaped)
	# More than previous 24-body cap, process only one active actor at once.
	for i in 27:
		var d=add(g,"many_"+str(i),"giant_rat",base+Vector2(100+i*3,40),i%8)
		g._finish_enemy_death(d,Vector2.RIGHT);settle(g,d)
	check(g.painting.fallen_bodies.size()==33,"No eviction of real corpse positions past old 24-body cap")
	# Follower corpse gets the true outfit and heading, on this floor only.
	var follower_expected:Dictionary={}
	for a in g.follower_party.actors:
		a.pos=base+Vector2(-32.,float(a.index)*18.);a.facing=Vector2.LEFT;a.record.hp=0.
		g.follower_party._begin_death(a);g.follower_party.advance_deaths(a.death_remaining+.01)
		var b:Dictionary=g.floor_state.follower_bodies[a.record.id]
		var body_art:Dictionary=g.painting._final_follower_art(a.record.id,b)
		follower_expected[a.record.id]={"body":b.duplicate(true),"pixels":body_art.texture.get_image().get_data()}
		check(a.death_remaining==0. and not g.follower_party.render_entries().any(func(e):return e.actor==a),"Dead follower not in live roster draw")
	check(g.floor_state.follower_bodies.size()==2,"Two independent follower corpse records")
	await capture(g,"before")
	check(demo.checkpoint(),"Actual checkpoint mid-fall and final bodies")
	var slot:int=demo.run.slot
	var saved:Dictionary=demo.store.load_slot(slot)
	check(saved.floors[4].enemies.persist_0.timer>0. and saved.floors[4].follower_bodies.size()==2,"Disk save holds mid-fall enemy and ally poses")
	demo._enter_floor(5);await frames();g=demo.stage;freeze(g)
	check(g.painting.fallen_bodies.is_empty() and g.floor_state.follower_bodies.is_empty(),"Corpses do not move onto other floor with party")
	demo._enter_floor(4,"resume");await frames();g=demo.stage;freeze(g);g.player=base
	check(g.painting.fallen_bodies.size()==33,"Re-entry restores every corpse with no duplicates")
	check(g.painting.fallen_bodies.map(func(d):return d.death_order)==range(33),"Same death order when corpses overlap")
	for id:String in expected:
		var d=actor_at(g,positions[id]);check(d!=null and d.hp==0. and d.timer==0. and not g.enemies.has(d) and not g.actor_by_id.has(id),id+" not a simulation actor")
		if d!=null:check(ink(g,d)==expected[id],id+" exact native final pose, orientation, location and wound seed")
		check(g.floor_state.corpses.get("corpse_"+id,{})==old[id],id+" unchanged loot ledger")
	check(g.floor_state.opened.has("corpse_persist_0") and g.loot_marker_records().all(func(e):return e.id!="corpse_persist_0"),"Loot removal never removes body or regenerates reward")
	for id:String in follower_expected:
		var b:Dictionary=g.floor_state.follower_bodies[id];check(b==follower_expected[id].body and g.painting._final_follower_art(id,b).texture.get_image().get_data()==follower_expected[id].pixels,id+" exact ally pose after floor return")
	await capture(g,"returned")
	if graphical:
		var raw:PackedByteArray=g.world_buffer.get_texture().get_image().get_data();var material:PackedByteArray=g.surface_buffer.get_texture().get_image().get_data();var lit:PackedByteArray=g.lit.get_texture().get_image().get_data()
		var bodies:Array=g.painting.fallen_bodies.duplicate();var allies:Dictionary=g.floor_state.follower_bodies.duplicate(true)
		g.painting.fallen_bodies.clear();g.floor_state.follower_bodies.clear();g.painting.queue_redraw();await frames()
		check(raw!=g.world_buffer.get_texture().get_image().get_data() and material!=g.surface_buffer.get_texture().get_image().get_data() and lit!=g.lit.get_texture().get_image().get_data(),"Actual returned body changes pigment, material and illuminated framebuffer")
		g.painting.fallen_bodies.assign(bodies);g.floor_state.follower_bodies.merge(allies,true);g.painting.queue_redraw();await frames()
		check(raw==g.world_buffer.get_texture().get_image().get_data() and material==g.surface_buffer.get_texture().get_image().get_data(),"Actual corpse drawing restores exact paired native buffers")
	check(demo.checkpoint(),"Returned map checkpoints without duplicate rewards")
	demo._resume_slot(slot);await frames();g=demo.stage;freeze(g)
	check(g.painting.fallen_bodies.size()==33 and g.floor_state.follower_bodies.size()==2,"Fresh slot reload restores all enemy and ally bodies")
	for id:String in expected:
		var d=actor_at(g,positions[id]);check(d!=null and ink(g,d)==expected[id],id+" exact final native pose after save/reload")
	# Authored bosses keep the exact local body scale and cannot replay defeat.
	demo._enter_floor(9);await frames();g=demo.stage;freeze(g)
	var boss=g.actor_by_id.get("foe_boss1_basilisk")
	if boss!=null:
		g._finish_enemy_death(boss,Vector2.DOWN);settle(g,boss);var boss_pose:=ink(g,boss);var at:Vector2=boss.pos
		check(boss_pose.scale==6. and demo.checkpoint(),"Boss-1 scaled death checkpoint")
		demo._enter_floor(9,"resume");await frames();g=demo.stage;freeze(g)
		var returned=actor_at(g,at);check(returned!=null and ink(g,returned)==boss_pose and g.exit_unlocked(),"Boss-1 3x final body and defeated gate persist")
	else:check(false,"Actual Boss-1 available")
	# The developer Idol's stone fragments persist, not a second live boss.
	# Historical developer Idol keeps its original exact stone rubble.
	demo._state(10).erase("boss2_chieftain_v1")
	demo._enter_floor(10);await frames();g=demo.stage;freeze(g)
	var idol=g.boss_actor()
	if idol!=null:
		g._finish_enemy_death(idol,Vector2.DOWN);settle(g,idol);var idol_pose:=ink(g,idol);var at:Vector2=idol.pos
		check(not idol_pose.is_empty() and demo.checkpoint(),"Boss-2 stone terminal checkpoint")
		demo._enter_floor(10,"resume");await frames();g=demo.stage;freeze(g)
		var returned=actor_at(g,at);check(returned!=null and ink(g,returned)==idol_pose and g.exit_unlocked(),"Boss-2 exact settled stone rubble and unlocked exit")
	else:check(false,"Actual Boss-2 available")
	# An active outdoor encounter survives its checkpoint/resume without
	# making the next independent random encounter inherit old corpses.
	demo.teleport("world");await frames();demo._start_wilderness();await frames();g=demo.stage;freeze(g)
	if demo._in_encounter():
		var at:Vector2=g.player+Vector2(45.,0.);var d=add(g,"outdoor_terminal","boar",at,4)
		g._finish_enemy_death(d,Vector2.LEFT);settle(g,d);var outdoor_pose:=ink(g,d)
		check(demo.checkpoint(),"Active wilderness checkpoint")
		demo._resume_slot(slot);await frames();g=demo.stage;freeze(g)
		var returned=actor_at(g,at);check(demo._in_encounter() and returned!=null and ink(g,returned)==outdoor_pose,"Wilderness restores exact terminal pose without active enemy")
		await capture(g,"outdoor")
	else:check(false,"Actual wilderness encounter available")
	print("Persistent corpse audit: ",checks," checks, ",failures," failures")
	quit(failures)
