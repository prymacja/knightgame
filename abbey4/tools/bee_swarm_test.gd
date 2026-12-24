extends SceneTree
# Run through the actual Abbey scene and shared movement/damage hooks.
# Direct helper driving also makes the audit independent of spawn weighting.
const Swarm=preload("res://bat_swarm.gd")
const PATH:="res://art/bee_swarm_turn"
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func step(game,d,dt:float)->void:
	game.invulnerable=maxf(0.,game.invulnerable-dt)
	game._devil(d,dt)
func run()->void:
	var resource:Resource=load(PATH+".tres")
	var atlas:Image=(load(PATH+".png") as Texture2D).get_image()
	var material:Image=(load(PATH+"_spec.png") as Texture2D).get_image()
	var mask:BitMap=load(PATH+"_hit_mask.res")
	var cells:Array=resource.get_meta("cells")
	var anchors:PackedVector2Array=resource.get_meta("anchors")
	check(cells.size()==480 and anchors.size()==480 and resource.get_meta("directions")==8,"Eight headings, 60 distinct frames")
	check(mask.get_size()==atlas.get_size() and atlas.get_size()==material.get_size(),"Matching native atlases and mask")
	for i in range(60):
		var r:Rect2i=cells[i*8]
		var pose:=atlas.get_region(r)
		var data:=material.get_region(r)
		var used:=pose.get_used_rect()
		check(used.position.x>=1 and used.position.y>=1 and used.end.x<r.size.x and used.end.y<r.size.y,"Cell padding and silhouette %d: %s"%[i,used])
		var covered:=0
		var matched:=true
		for y in range(r.size.y):
			for x in range(r.size.x):
				var color_alpha:=pose.get_pixel(x,y).a
				if color_alpha>0.:covered+=1
				if absf(color_alpha-data.get_pixel(x,y).a)>.001:matched=false
				if (color_alpha>.13)!=mask.get_bitv(r.position+Vector2i(x,y)):matched=false
		check(matched and covered>100,"Frame material registration and hit silhouette %d"%i)
		var coherent:=true
		for heading in range(8):
			var idx:=i*8+heading
			if cells[idx]!=r or anchors[idx]!=Vector2(40,56):coherent=false
		check(coherent,"Cloud holds heading/anchor %d"%i)
		if i<24:
			var next:Rect2i=cells[((i+1)%24)*8]
			check(pose.get_data()!=atlas.get_region(next).get_data(),"No duplicate loop frame %d"%i)
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.enemies.clear()
	game.phase=game.Phase.FIGHT
	game.settings.global_light=0.
	game.settings.godmode=false
	game.settings.enemy_speed=1.
	for slot in game.inventory.body:game.inventory.body[slot]=""
	game.guard=false
	game.player=Vector2(842,328)
	var d=game.Devil.new()
	game._configure_enemy(d,"bee_swarm")
	d.cooldown=0.
	d.pos=game.player+Vector2(104.,0.)
	game.enemies.append(d)
	check(game._clear_path(d.pos,game.player,d.radius),"Actual arena clear pursuit corridor")
	var max_delta:=0.
	for i in range(100):
		var old:Vector2=d.pos
		step(game,d,1./60.)
		max_delta=maxf(max_delta,old.distance_to(d.pos))
		check(game._actor_position_clear(d.pos,d.radius),"Shared stage collision %d"%i)
	check(max_delta<=106./60.+.02 and d.pos.distance_to(game.player)<12.,"Continual non-teleporting approach to envelop target")
	check(game.hp<100 and game.hp>=85,"Small contact, no ordinary attack-size damage")
	check(game.impulse.length_squared()<.001,"No central body knockback on bites")
	d.pos=game.player+Vector2(6,0)
	game.invulnerable=0.
	d.cooldown=0.
	var exact_damage:=roundi(2.*game.inventory.damage_multiplier())
	var old_hp:float=game.hp
	step(game,d,1./60.)
	check(game.hp==old_hp-exact_damage,"Exact base two damage with ordinary unarmored multiplier")
	old_hp=game.hp
	for i in range(28):step(game,d,1./60.)
	check(game.hp==old_hp,"No per-frame or rapid duplicate contact")
	for i in range(13):step(game,d,1./60.)
	check(game.hp==old_hp-exact_damage,"New bite after standard invulnerability")
	game.settings.godmode=true
	d.cooldown=0.
	game.invulnerable=0.
	old_hp=game.hp
	step(game,d,1./60.)
	check(game.hp==old_hp,"God Mode preserved")
	game.settings.godmode=false
	d.pos=game.player+Vector2(30.,0.)
	var rock:=Vector3(game.player.x+15.,game.player.y,3.)
	game.obstacles.append(rock)
	game.invulnerable=0.
	d.cooldown=0.
	old_hp=game.hp
	check(not game._clear_path(d.pos,game.player),"Real obstruction between close-by target and swarm")
	var old_pos:Vector2=d.pos
	step(game,d,1./60.)
	check(game.hp==old_hp and d.pos.distance_to(old_pos)<5. and game._actor_position_clear(d.pos,d.radius),"No contact through obstacle or collision bypass")
	game.obstacles.erase(rock)
	d.hit_stun=.3
	d.cooldown=0.
	game.invulnerable=0.
	old_hp=game.hp
	old_pos=d.pos
	step(game,d,1./60.)
	check(game.hp==old_hp and d.pos.is_equal_approx(old_pos),"Stun pauses new pursuit/bites")
	game._bind_actor_shadows()
	var model:Dictionary=game.SHADOW_VOXELS.get_meta("models")["bee_swarm"]
	var pose:Dictionary=game.painting.enemy_shadow_pose(d)
	var slots:PackedInt32Array=game.light.get_shader_parameter("actor_shadow_pose")
	check(slots[0]==int(model.first)+int(pose.frame)+1 and int(game.light.get_shader_parameter("actor_shadow_soft_mask"))==1,"Actual fractional cloud geometry")
	var rig=load("res://enemy_studio_rig.gd").new()
	rig.select_entity("bee_swarm")
	check(rig.render("Idle",0,0) and rig.fine_pixels().get_data()==atlas.get_region(cells[0]).get_data(),"Studio displays exact native bee bank")
	check(rig.render("Strike",8,5) and rig.fine_pixels().get_data()==atlas.get_region(cells[(24+8)*8]).get_data(),"Studio tests full fixed-view bee attack")
	check(load("res://expedition/corpse_loot.gd").record({"id":"bee","sprite":"bee_swarm","kind":"wild beast"},Vector2.ZERO,Vector2.RIGHT,1,1).is_empty(),"Bee swarm does not produce meat, gold or corpse loot")
	if DisplayServer.get_name()!="headless":
		var out:=OS.get_temp_dir().path_join("kg-bee-swarm")
		DirAccess.make_dir_recursive_absolute(out)
		game.settings.godmode=true
		game.settings.distance=16.
		game.zoom_distance=-1.
		game._set_distance(1.)
		game.settings.brightness=1.
		game.settings.highlight_enemies=false
		game.mouse_in_window=false
		game.inventory.body.head="helmet"
		game.inventory.body.chest="chestplate"
		game.inventory.body.right_arm="sword"
		game.inventory.add_to_backpack("torch")
		game.inventory.set_condition("torch",1.)
		game.inventory.body.left_arm="torch"
		game.direction=Vector2.RIGHT
		d.hit_stun=0.
		d.hurt=0.
		d.mode="walk"
		d.pos=game.player+Vector2(48,4)
		var grid:=Image.create_empty(120*4,120*2,false,Image.FORMAT_RGBA8)
		for frame in range(8):
			d.stride=float(frame)*TAU/(8.*1.5)
			game._process(0.)
			await process_frame
			await RenderingServer.frame_post_draw
			await process_frame
			await RenderingServer.frame_post_draw
			check(game.painting.enemy_poses.has(d),"Actual renderer registered swarm frame %d"%frame)
			var lit:Image=game.lit.get_texture().get_image()
			var center:=Vector2i(((d.pos+game.painting.position)*.5).round())-Vector2i(0,40)
			var rect:=Rect2i(center-Vector2i(60,60),Vector2i(120,120))
			grid.blit_rect(lit,rect,Vector2i(frame%4*120,(frame/4)*120))
			if frame==2:root.get_texture().get_image().save_png(out.path_join("bee-swarm-pursuit.png"))
		grid.save_png(out.path_join("bee-swarm-actual-frames.png"))
		d.pos=game.player+Vector2(5.,1.)
		game._process(0.)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("bee-swarm-envelop.png"))
	print("Bee swarm audit: ",checks," checks, ",failures," failures")
	quit(failures)
