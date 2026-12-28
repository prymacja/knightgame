extends SceneTree
## Live death presentation replaces the old exploded-body contract.
## This test still exercises exact actual hit/loot hooks and pools.
const Kind=preload("res://enemy_kind.gd")
const DeathPose=preload("res://death_presentation.gd")
const Mist=preload("res://demon_dispersal.gd")
var checks:=0
var failures:=0
var game
var graphical:=false
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL: ",msg)
func frames()->void:
	await process_frame
	await process_frame
	if graphical:await RenderingServer.frame_post_draw
func capture(label:String)->void:
	if not graphical:return
	game._process(0.)
	game.painting.queue_redraw()
	await frames()
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("death-live-"+label+".png"))
func _initialize()->void:
	run.call_deferred()
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	current_scene.open_destination("dungeon")
	await frames()
	game=current_scene.active
	game.set_process(false);game.set_physics_process(false);game.resume_game()
	game.phase=game.Phase.FIGHT;game.exploration=true
	game.player=Vector2(824,328);game.direction=Vector2.RIGHT;game.mouse_in_window=false
	game.settings.distance=16.;game.settings.global_light=.38;game.settings.brightness=1.
	game.inventory.accessories.assign(["lantern"]);game.inventory.set_condition("lantern",1.,false)
	game.zoom_distance=-1.;game._set_distance(1.)
	var ids:Array=Kind.spawn_ids();ids.append("idol")
	for id:String in ids:
		if id=="bee_swarm":continue # dedicated finite harmless bee fade tested separately
		game.enemies.clear();game.painting.fallen_bodies.clear();game.painting.chunks.clear();game.painting.sparks.clear();game.painting.paving.remains.clear()
		var d=game.Devil.new();game._configure_enemy(d,id)
		d.pos=game.player+Vector2.RIGHT*70.;d.mode="idle";d.timer=0.;d.cooldown=20.;d.turn_heading=2
		game.enemies.append(d)
		var gold:int=game.inventory.gold
		var at:Vector2=d.pos
		d.hp=0.
		game._finish_enemy_death(d,Vector2.RIGHT)
		check(d.mode=="dead" and d.timer>0. and d.velocity.is_zero_approx() and d.hp==0.,id+" combat ends before finite presentation")
		var remaining:float=d.timer
		var before:float=game.hp
		var blood:bool=Kind.bleeds(d) and id!="bat_swarm"
		check((game.painting.paving.remains.size()>0)==blood,id+" only flesh leaves a death pool")
		check((game.painting.chunks.size()>0)==(id=="skeleton"),id+" only dry bones scatter, no exploded flesh")
		check((not d.demon_disperse.is_empty())==Kind.demon(id),id+" apparition cloud only on demon")
		if id=="bandit":check(game.Bandits.pose(d,game.clock).clip=="Fall",id+" live rig chooses authored kneel-and-collapse")
		elif not Kind.demon(id) and id!="idol" and id!="dragon":check(game.painting.creature_pose(d).clip=="Fall",id+" exact native Fall clip is selected")
		if id=="dragon":check(game.painting.ATLAS.get_meta("clips").has("Fall"),id+" distinct authored legacy dragon Fall")
		game._bind_actor_shadows()
		check((int(game.light.get_shader_parameter("actor_shadow_count"))==0)==Kind.demon(id),id+" corporeal pose retains caster; vapour does not")
		var award:int=game.inventory.gold
		var marks:int=game.painting.paving.remains.size()
		game._finish_enemy_death(d,Vector2.LEFT)
		check(game.inventory.gold==award and d.timer==remaining and game.painting.paving.remains.size()==marks,id+" repeated death cannot restart or duplicate it")
		check(award>=gold,id+" original reward semantics retained")
		game._devil(d,remaining*.42)
		check(d.pos==at and game.hp==before and d.timer<remaining,id+" animation advances without motion or contact")
		if id in ["bandit","bear","giant_snake","dragon","basilisk","penitent","idol"]:await capture(id+"-middle")
		game._devil(d,maxf(0.,d.timer-.10))
		if id in ["bandit","bear","giant_snake","dragon","basilisk","idol"]:await capture(id+"-final")
		game._devil(d,.11)
		game._bind_actor_shadows()
		check(d.timer==0. and game.light.get_shader_parameter("actor_shadow_count")==0 and game.hp==before,id+" finished actor retires from active caster/contact lists")
		check(game.painting.fallen_bodies.has(d)==(not Kind.demon(id) and id!="bat_swarm"),id+" grounded remains retained for current scene, no apparition body")
		game.enemies.clear()
		if id in ["bandit","bear","dragon","idol"]:
			await capture(id+"-ground")
			if graphical:
				var actual:PackedByteArray=game.world_buffer.get_texture().get_image().get_data()
				var lit:PackedByteArray=game.lit.get_texture().get_image().get_data()
				game.painting.fallen_bodies.clear()
				game.painting.queue_redraw();await frames()
				check(actual!=game.world_buffer.get_texture().get_image().get_data() and lit!=game.lit.get_texture().get_image().get_data(),id+" ground body actually changes both native and lit framebuffer")
	print("Enemy death audit: ",checks," checks, failures ",failures)
	quit(failures)
