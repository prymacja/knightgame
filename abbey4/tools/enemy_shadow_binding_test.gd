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
	var poses:PackedInt32Array=game.light.get_shader_parameter("actor_shadow_pose")
	var data:Resource=game.SHADOW_VOXELS
	var models:Dictionary=data.get_meta("models")
	check(game.light.get_shader_parameter("actor_shadow_count")==5 and bodies.size()==12 and axes.size()==12 and poses.size()==12,"all five actual species and fixed slot count")
	var required:Array=["penitent","cantor","dragon","drake","wolf_actions","dog_actions","hare_fall","doe_fall","stag_fall","crow_fall","dragon_fall","drake_fall"]
	for family:String in game.AmbientIdle.SHADOW_START:required.append(family+"_idle")
	for id:String in game.EnemyKind.NEW_IDS+game.EnemyKind.WILDLIFE_IDS+game.EnemyKind.BOSS_IDS:
		var family:String=game.EnemyKind.family(id)
		if family not in required:required.append(family)
	var count_frames:=0
	for model:Dictionary in models.values():count_frames=maxi(count_frames,int(model.first)+model.bounds.size())
	check(models.size()==required.size() and required.all(func(id):return models.has(id)) and data.get_meta("texture").get_size()==Vector2(768,ceili(float(count_frames)/16.)*48),"All original and new source models packed into one exact byte atlas")
	for i in kinds.size():
		var d=game.enemies[i]
		var b:=bodies[i]
		var a:=axes[i]
		check(Vector2(b.x,b.y)==d.pos.snapped(Vector2(2,2)) and b.z>0. and b.w>0.,"actual moving actor footprint is active")
		check(is_equal_approx(Vector2(a.x,a.y).length(),1.) and a.z>=-16. and a.w>35.,"normalized facing and finite height")
		check(is_equal_approx(game.actor_tag(d),.59+.027*i),"native actor material ID does not match caster slot")
		if i<4:
			var info:Dictionary=game.painting.enemy_shadow_pose(d)
			var model:Dictionary=models[kinds[i]]
			check(poses[i]==int(model.first)+int(info.frame)+1,"model uses same frame as the actual sprite")
			check(Vector2(a.x,a.y).distance_to(Vector2.from_angle(float(info.heading)*TAU/8.))<.001,"model turns at same discrete heading as actual sprite")
		else:
			check(poses[i]==-1,"only the small demon uses a cylinder")
	check(bodies[3].w>bodies[2].w and bodies[3].z>bodies[0].z and axes[3].w>axes[4].w,"Drake actual wings and smaller demon use distinct physical bounds")
	var saved_bodies:=bodies.duplicate()
	var saved_pose:=poses[0]
	game.enemies[0].pos+=Vector2(17,11)
	game.enemies[0].mode="lunge"
	game.enemies[0].strike=Vector2.DOWN
	game.enemies[0].timer=.14
	game._bind_actor_shadows()
	bodies=game.light.get_shader_parameter("actor_shadow_body")
	axes=game.light.get_shader_parameter("actor_shadow_axis")
	poses=game.light.get_shader_parameter("actor_shadow_pose")
	check(Vector2(bodies[0].x,bodies[0].y)==game.enemies[0].pos.snapped(Vector2(2,2)) and Vector2(axes[0].x,axes[0].y).distance_to(Vector2.DOWN)<.001 and poses[0]!=saved_pose,"moving Penitent switches to exact lunging geometry")
	check(bodies[1]==saved_bodies[1] and bodies[4]==saved_bodies[4],"unrelated caster moved")
	game.enemies[1].hp=0.
	game.enemies[4].mode="dead"
	game._bind_actor_shadows()
	bodies=game.light.get_shader_parameter("actor_shadow_body")
	poses=game.light.get_shader_parameter("actor_shadow_pose")
	check(poses[1]==0 and poses[4]==0 and bodies[1]==Vector4.ZERO and bodies[4]==Vector4.ZERO and game.light.get_shader_parameter("actor_shadow_count")==4,"dead or dispersed actor left full-height blocker")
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