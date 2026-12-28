extends SceneTree
## Actual terminal native art and rig lifetime for off-camera kills, flight,
## stone collapse and dead companions persisted into a newly entered floor.
const Rig=preload("res://wardrobe.gd")
const Skeletons=preload("res://skeleton_enemy.gd")
const IdolCollapse=preload("res://idol_collapse.gd")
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
	stage.set_process(false);stage.set_physics_process(false);stage.resume_game()
func make_actor(g,species:String,at:Vector2,seed_value:int):
	var d=g.Devil.new();g._configure_enemy(d,species,seed_value,4,2,false);d.pos=at;d.mode="idle";d.tactic_facing=Vector2.LEFT;d.turn_heading=4
	return d
func rig_refs(g,d)->Array:
	if d.creature=="bandit":
		g.Bandits.render(d,g.clock);g.Bandits.render(d,g.clock,true)
		return [weakref(d.bandit_rig),weakref(d.bandit_body)]
	Skeletons.render(d,g.clock,Vector2.LEFT);Skeletons.render(d,g.clock,Vector2.LEFT,true)
	return [weakref(d.skeleton_rig),weakref(d.skeleton_body)]
func exact_final(g,d)->PackedByteArray:
	var t:float=d.timer;d.timer=0.
	var model=g.Bandits.render(d,g.clock) if d.creature=="bandit" else Skeletons.render(d,g.clock,d.recoil_facing)
	var pixels:PackedByteArray=model.pixels.get_data()
	d.timer=t
	return pixels
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames();current_scene.open_destination("expedition");await frames()
	var demo=current_scene.active
	demo.store.directory="user://retired-art-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false)
	demo._enter_floor(4,"entry");freeze(demo.stage);await frames()
	var g=demo.stage;g._process(0.)
	var view:=Rect2(g.camera,g.view_size).grow(184.)
	var remote:Vector2=Vector2.INF
	for room:Vector2 in g.plan.rooms:
		if not view.has_point(room):remote=room;break
	if not remote.is_finite():remote=g.plan.exit
	check(not view.has_point(remote),"Actual off-camera floor room found")
	for species:String in ["bandit","skeleton"]:
		var d=make_actor(g,species,remote,77)
		var refs:=rig_refs(g,d)
		g._finish_enemy_death(d,Vector2.LEFT)
		check(refs[0].get_ref()!=null and refs[1].get_ref()==null,"Only visible rig is needed for active "+species+" collapse; contact rig released")
		var expected:=exact_final(g,d)
		g._devil(d,d.timer+.01)
		check(refs[0].get_ref()==null and d.timer==0. and g.painting.fallen_bodies.has(d),"Off-camera terminal "+species+" frees heavy visible rig without losing body")
		var art:Dictionary=g.painting._final_body_art(d)
		check(art.texture.get_image().get_data()==expected,"Lazy terminal "+species+" rebuilding matches original native pixels")
	var fleeing=make_actor(g,"bandit",remote,98);var flight_refs:=rig_refs(g,fleeing)
	g._retire_fleeing_foe(fleeing)
	check(flight_refs.all(func(r):return r.get_ref()==null) and fleeing.flight_state=="escaped" and not g.painting.fallen_bodies.has(fleeing),"A spared/escaped actor releases both rigs without a corpse")
	var idol=make_actor(g,"idol",remote,100);g._finish_enemy_death(idol,Vector2.LEFT)
	var final:Dictionary=IdolCollapse.frame(idol.idol_collapse,1.);var expected_stone:PackedByteArray=final.ink.get_image().get_data();final={}
	IdolCollapse.frame(idol.idol_collapse,.4);IdolCollapse.frame(idol.idol_collapse,.7)
	g._devil(idol,idol.timer+.01)
	check(idol.idol_collapse.is_empty(),"Off-camera stone rubble releases intermediate animation cache")
	var stone:Dictionary=g.painting._final_body_art(idol)
	check(stone.texture.get_image().get_data()==expected_stone and idol.idol_collapse.is_empty(),"Exact rebuilt stone rubble releases all intermediate frames again")
	demo.run.followers=[{"id":"dead_retired","role":"knight","body":"male","name":"Sir Dead","combat":true,"hp":0.,"look":Rig.DEFAULT.duplicate(true)},{"id":"live_retired","role":"knight","body":"male","name":"Sir Live","combat":true,"hp":100.,"look":Rig.DEFAULT.duplicate(true)}]
	demo._enter_floor(5,"entry");freeze(demo.stage);await frames();g=demo.stage
	var party=g.follower_party
	check(party.actors.size()==2 and party.actors[0].rig==null and party.actors[1].rig!=null and party.render_entries().size()==1,"Persisted dead allies retain records but do not allocate new unused rigs")
	# A record reactivated by a developer tool still lazily obtains the
	# same authoritative outfit rather than a null renderer.
	party.actors[0].record.hp=100.
	check(party.render_entries().size()==2 and party.actors[0].rig!=null and party.actors[0].rig.look.right_arm=="sword","Reactive live record lazily initializes correct actual gear")
	party.actors[0].record.hp=0.
	if DisplayServer.get_name()!="headless":
		# Submit an actual visible modular body then drop its last rig
		# owner before the next CanvasItem draw; raw material RID must
		# remain usable until the command list is explicitly replaced.
		g.enemies.clear();g.player=g.plan.entry;g._process(0.)
		# The HUD marker has its own process clock inside the lit viewport.
		# Keep it fully visible and fixed for full-buffer comparisons.
		g.hud.set_process(false)
		g.hud.sword_alpha=1.;g.hud.guard_alpha=0.;g.hud.reticle.modulate.a=0.
		g.hud.markers.queue_redraw();g.hud.reticle.queue_redraw()
		var d=make_actor(g,"bandit",g.player+Vector2(12.,0.),37);g.enemies.append(d)
		g._process(0.);await frames()
		var refs:Array=[weakref(d.bandit_rig.art),weakref(d.bandit_rig.spec)]
		var full:Array=[g.world_buffer.get_texture().get_image().get_data(),g.surface_buffer.get_texture().get_image().get_data(),g.lit.get_texture().get_image().get_data()]
		d.bandit_rig=null;g.enemies.clear();g.painting.enemy_poses.clear();await frames()
		check(refs.all(func(r):return r.get_ref()!=null),"Current actual draw owns both textures after rig retirement")
		check(full==[g.world_buffer.get_texture().get_image().get_data(),g.surface_buffer.get_texture().get_image().get_data(),g.lit.get_texture().get_image().get_data()],"No expired RID changes native pigment/material/lit until draw replacement")
		g._process(0.);await frames()
		check(refs.all(func(r):return r.get_ref()==null),"Next draw releases former actor texture references")
	print("Retired actor art audit: ",checks," checks, ",failures," failures")
	quit(failures)
