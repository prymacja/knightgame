extends SceneTree

# Actual arena model/lighting bindings (headless safe). GPU ray coverage
# is independently verified by enemy_shadow_render_test and the Mesa audit.
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.enemies.clear()
	var kinds:=["penitent","cantor","dragon","drake","small_demon"]
	for i in kinds.size():
		var d=game.Devil.new()
		game._configure_enemy(d,kinds[i])
		d.pos=game.player+Vector2(70.+i*28.,i*22.)
		game.enemies.append(d)
	game.light.set_shader_parameter("hand_lamp",Vector4(806,289,806,328))
	game.light.set_shader_parameter("hero_lamp_count",1)
	game._bind_actor_shadows()
	var bodies:PackedVector4Array=game.light.get_shader_parameter("actor_shadow_body")
	var axes:PackedVector4Array=game.light.get_shader_parameter("actor_shadow_axis")
	check(game.light.get_shader_parameter("actor_shadow_count")==5 and bodies.size()==12 and axes.size()==12,"all five actual species and fixed slot count")
	for i in kinds.size():
		var d=game.enemies[i]
		var b:=bodies[i]
		var a:=axes[i]
		check(Vector2(b.x,b.y).distance_to(d.pos)<6. and b.z>0. and b.w>0.,"actual moving actor footprint is active")
		check(is_equal_approx(Vector2(a.x,a.y).length(),1.) and a.z==0. and a.w>35.,"normalized facing and finite height")
		check(is_equal_approx(game.actor_tag(d),.59+.027*i),"native actor material ID does not match caster slot")
	check(bodies[3].w>bodies[2].w and bodies[3].z>bodies[0].z and axes[3].w>axes[4].w and axes[4].w<axes[0].w,"Drake wing-bearing proxy and smaller demon use distinct physical bounds")
	var saved_bodies:=bodies.duplicate()
	game.enemies[0].pos+=Vector2(17,11)
	game.enemies[0].mode="lunge"
	game.enemies[0].strike=Vector2.DOWN
	game.enemies[0].timer=.14
	game._bind_actor_shadows()
	bodies=game.light.get_shader_parameter("actor_shadow_body")
	axes=game.light.get_shader_parameter("actor_shadow_axis")
	check(Vector2(bodies[0].x,bodies[0].y)==game.enemies[0].pos and Vector2(axes[0].x,axes[0].y)==Vector2.DOWN and axes[0].z>0.,"moving/crouching Penitent did not move its proxy")
	check(bodies[1]==saved_bodies[1] and bodies[4]==saved_bodies[4],"unrelated caster moved")
	game.enemies[1].hp=0.
	game.enemies[4].mode="dead"
	game._bind_actor_shadows()
	bodies=game.light.get_shader_parameter("actor_shadow_body")
	check(bodies[1]==Vector4.ZERO and bodies[4]==Vector4.ZERO and game.light.get_shader_parameter("actor_shadow_count")==4,"dead or dispersed actor left full-height blocker")
	check(game.light.get_shader_parameter("hand_lamp")==Vector4(806,289,806,328) and game.light.get_shader_parameter("hero_lamp_count")==1,"shadow binding moved player light or hero-only glow")
	game.enemies.clear()
	game._bind_actor_shadows()
	check(game.light.get_shader_parameter("actor_shadow_count")==0,"despawn left shadow slots")
	for i in 12:
		var d=game.Devil.new()
		game._configure_enemy(d,kinds[i%kinds.size()])
		d.pos=game.player+Vector2(i*15.,60.)
		game.enemies.append(d)
	game._bind_actor_shadows()
	bodies=game.light.get_shader_parameter("actor_shadow_body")
	check(game.light.get_shader_parameter("actor_shadow_count")==12 and bodies[11].z>0.,"twelfth living actor slot absent")
	print("Enemy shadow binding audit: ",checks," checks; failures ",failures)
	quit(failures)