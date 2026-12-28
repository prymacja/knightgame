extends SceneTree
# Actual shared renderer, AI, contact, shadow and detached creature pose
# paths; no sample art or bypassed weapon timing. Authoring suites also
# check every native raster and transparent padding independently.
const Kind=preload("res://enemy_kind.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Area=preload("res://sprite_test_area.gd")
const Cut=preload("res://blade.gd")
const Bees=preload("res://bee_swarm.gd")
var checks:=0
var failures:=0
var graphical:=false
var game
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",what)
func capture(name:String)->void:
	if not graphical:return
	game._process(0.)
	game.painting.queue_redraw()
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual production capture "+name)
func clear_place(distance:float,radius:float)->Vector2:
	for i in 16:
		var p:Vector2=game.player+Vector2.from_angle(float(i)*TAU/16.)*distance
		if game._actor_position_clear(p,radius) and game._clear_path(p,game.player,maxf(0.,radius-.5)):return p
	return Vector2.INF
func check_art(id:String)->void:
	var path:="res://art/%s_turn"%id
	check(Kind.atlas_available(id),id+" exact native assets imported")
	if not Kind.atlas_available(id):return
	var info:Resource=load(path+".tres")
	var ink:Image=(load(path+".png") as Texture2D).get_image()
	var spec:Image=(load(path+"_spec.png") as Texture2D).get_image()
	if ink.is_compressed():ink.decompress()
	if spec.is_compressed():spec.decompress()
	ink.convert(Image.FORMAT_RGBA8);spec.convert(Image.FORMAT_RGBA8)
	var cells:Array=info.get_meta("cells")
	var anchors:PackedVector2Array=info.get_meta("anchors")
	var spans:Dictionary=info.get_meta("clips")
	var dirs:int=info.get_meta("directions")
	check(dirs==8 and cells.size()==anchors.size() and ["Idle","Run" if Kind.assault_hare(id) else "Walk","Strike","Recoil","Fall"].all(func(clip):return spans.has(clip)),id+" complete native motion metadata")
	check(ink.get_size()==spec.get_size(),id+" registered texture and material dimensions")
	var valid:=true
	for clip in spans:
		var span:Vector2i=spans[clip]
		for h in 8:
			for f in [0,span.y/2,span.y-1]:
				var k:int=(span.x+f)*dirs+h
				var region:Rect2i=cells[k]
				if not Rect2i(Vector2i.ZERO,ink.get_size()).encloses(region):valid=false;continue
				var raw:=ink.get_region(region)
				var mat:=spec.get_region(region)
				var a:=raw.get_used_rect()
				if not a.has_area() or a.position.x<1 or a.position.y<1 or a.end.x>=region.size.x or a.end.y>=region.size.y:valid=false
				var data_a:=raw.get_data();var data_b:=mat.get_data()
				for n in range(3,data_a.size(),4):
					if data_a[n]!=data_b[n]:valid=false;break
	check(valid,id+" sampled native all-direction coverage, padding and material alignment")
	# Cropped Idle bank is an exact registered crop, never a resized asset.
	var preview:Resource=load(path+"_preview.res")
	check(preview!=null,id+" compact visual spawn bank")
	if preview!=null:
		var pr:Image=preview.get_meta("texture").get_image()
		var pcells:Array=preview.get_meta("cells")
		var pivots:PackedVector2Array=preview.get_meta("anchors")
		var idle:Vector2i=spans.Idle
		var precise:=true
		for h in 8:
			for f in [0,idle.y-1]:
				var source_index:int=(idle.x+f)*8+h
				var trim:=ink.get_region(cells[source_index]).get_used_rect()
				var crop:=ink.get_region(Rect2i(cells[source_index].position+trim.position,trim.size))
				if crop.get_data()!=pr.get_region(pcells[f*8+h]).get_data() or pivots[f*8+h]!=anchors[source_index]-Vector2(trim.position):precise=false
		check(precise,id+" spawner preview exact native Idle crop and foot pivot")
	if Kind.family(id)!=id:
		var family_path:="res://art/%s_turn"%Kind.family(id)
		var family_mat:Image=(load(family_path+"_spec.png") as Texture2D).get_image()
		var family_ink:Image=(load(family_path+".png") as Texture2D).get_image()
		family_mat.convert(Image.FORMAT_RGBA8);family_ink.convert(Image.FORMAT_RGBA8)
		var same_alpha:=true
		var pix:=ink.get_data();var other:=family_ink.get_data()
		for n in range(3,pix.size(),4):
			if pix[n]!=other[n]:same_alpha=false;break
		check(same_alpha and family_mat.get_data()==spec.get_data() and pix!=other,id+" distinct fur pigment, same exact shape/material")
# Test actual player weapon/actor intersection, including short low
# creatures and bats' sparse occupied pixels. No logical circle shortcut.
func player_contact(id:String)->bool:
	game.enemies.clear()
	game.guard=false
	game.inventory.body.left_arm=""
	game.inventory.body.right_arm="sword"
	game.inventory.set_condition("sword",1.,false)
	var d=game.Devil.new();game._configure_enemy(d,id)
	d.mode="idle";d.hp=.05;game.enemies.append(d)
	var origin:Vector2=game.player
	for heading in 8:
		var ray:=Vector2.from_angle(heading*TAU/8.)
		for distance:float in [30.,42.,54.,66.,78.,90.]:
			d.pos=origin+ray*distance
			if not game._actor_position_clear(d.pos,d.radius) or not game._clear_path(origin,d.pos):continue
			for phase:float in [.85,.70,.58,.46,.32,.20]:
				game.direction=ray;game.hold_direction=ray
				game.swing_id+=1
				game.swing_duration=Cut.attack_duration("sword",false)
				game.swing=Cut.release_time("sword")*phase
				game.attack_pose_hold=true;game.swing_alt=false;game.cut=0
				game.strike_condition_id=game.swing_id
				game.strike_condition_weapon="sword"
				game.strike_condition_factor=game.inventory.weapon_multiplier("sword")
				game.painting.trace_headless()
				if game.painting.touched.get(d,-1)!=game.swing_id:continue
				game._sweep()
				game.swing=0.;game.attack_pose_hold=false
				game._bind_actor_shadows()
				var poses:PackedInt32Array=game.light.get_shader_parameter("actor_shadow_pose")
				var expected_cast:bool=not Kind.demon(id)
				var initial:bool=d.hp<=0. and d.mode=="dead" and d.timer>0. and ((poses[0]!=0)==expected_cast)
				game._devil(d,d.timer+.01)
				game._bind_actor_shadows()
				return initial and game.light.get_shader_parameter("actor_shadow_count")==0
	game.swing=0.;game.attack_pose_hold=false
	return false
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	for id:String in Kind.NEW_IDS:check_art(id)
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	current_scene.open_destination("dungeon")
	await process_frame
	game=current_scene.active
	game.set_process(false)
	game.set_physics_process(false)
	game.settings.godmode=false
	game.settings.global_light=0.
	game.settings.brightness=1.
	game.settings.enemy_speed=1.
	game.settings.enemy_attack=1.
	game.settings.enemy_recovery=1.
	game.player=Vector2(842,328)
	game.phase=game.Phase.FIGHT
	game.enemies.clear()
	game.direction=Vector2.RIGHT
	var outfit:Dictionary=game.inventory.body.duplicate(true)
	var accessories:Array=game.inventory.accessories.duplicate()
	for slot in game.inventory.body:game.inventory.body[slot]=""
	game.inventory.accessories.clear()
	var models:Dictionary=game.SHADOW_VOXELS.get_meta("models")
	for id:String in Kind.NEW_IDS:
		game.enemies.clear()
		var d=game.Devil.new()
		game._configure_enemy(d,id)
		var profile:=Kind.profile(id)
		var contact:Vector2=clear_place(maxf(d.radius+12.,float(profile.trigger)-.25),d.radius)
		check(contact.is_finite(),id+" real arena clearance")
		if not contact.is_finite():continue
		d.pos=contact;d.strike=d.pos.direction_to(game.player)
		d.mode="idle";d.cooldown=0.
		game.enemies.append(d)
		game.guard=false;game.hp=100;game.invulnerable=0.;game.impulse=Vector2.ZERO
		if Kind.loose_swarm(id):
			d.pos=game.player+Vector2(6,0)
			var expected:=roundi(float(profile.damage)*game.inventory.damage_multiplier())
			game._devil(d,1./60.)
			check(game.hp==100-expected and d.pos.distance_to(game.player)<13. and game.impulse.length_squared()<.001,"Swarm actual ordinary update envelops and delivers small contact damage")
			var hp_after:int=game.hp
			game._devil(d,1./60.)
			check(game.hp==hp_after,"Swarm cannot damage every physics frame")
		else:
			game._devil(d,1./60.)
			if Kind.canid(id):
				check(d.canid_pose in ["Bow","Play"],id+" first encounters use the native warning")
				for tick in 100:
					if d.mode=="wind":break
					game._devil(d,1./60.)
			check(d.mode=="wind",id+" actual AI commits to the authored attack")
			var expected:=roundi(float(profile.damage)*game.inventory.damage_multiplier())
			# Execute every windup tick from the trigger distance, rather
			# than teleporting past the authored attack approach.
			var active_profile:=Kind.combat_profile(d) if Kind.canid(id) else profile
			for tick in ceili((float(active_profile.wind)+.12)*60.):
				if d.mode!="wind":break
				game._devil(d,1./60.)
			check(d.mode=="recover" and game.hp==100-expected,id+" actual full windup and timed armor damage")
			var hp_after:int=game.hp
			game._devil(d,1./60.)
			check(game.hp==hp_after,id+" recovery does not repeat contact")
		# Exercise the standard full-width shield contact and body attack
		# from behind in actual game updates, including the enveloping cloud.
		game.inventory.body.left_arm="shield"
		game.inventory.body.right_arm="sword"
		game.inventory.set_condition("shield",1.,false)
		game.guard=true;game.guard_age=.40;game.hp=100;game.invulnerable=0.
		game.barrier=game.guard_capacity("shield")
		var guard_before:float=game.barrier
		d.pos=contact;d.strike=d.pos.direction_to(game.player)
		game.direction=game.player.direction_to(d.pos)
		var shield_distance:float=game._contact_distance(game.direction,d.radius)
		if Kind.loose_swarm(id):
			var rim:Vector2=clear_place(shield_distance-1.,d.radius)
			if rim.is_finite():d.pos=rim;game.direction=game.player.direction_to(d.pos)
			d.mode="walk";d.cooldown=0.;d.timer=0.
		else:
			# An instantaneous contact fixture must be within authored strike
			# reach; a long telegraph (Basilisk) begins appreciably farther away.
			if d.pos.distance_to(game.player)>maxf(float(profile.contact),shield_distance+5.):
				var rim:Vector2=clear_place(maxf(d.radius+12.,float(profile.contact)-1.),d.radius)
				if rim.is_finite():
					d.pos=rim;d.strike=d.pos.direction_to(game.player);game.direction=-d.strike
					shield_distance=game._contact_distance(game.direction,d.radius)
			d.mode="wind";d.timer=.001
		d.hit_stun=0.;game._devil(d,1./60.)
		check(shield_distance>0. and game.hp==100 and game.barrier<guard_before,id+" real shield front contact, no HP loss")
		game.guard=false
		game.inventory.body.left_arm="";game.inventory.body.right_arm=""
		if not Kind.loose_swarm(id):
			game.inventory.body.left_arm="shield";game.inventory.body.right_arm="sword"
			game.inventory.set_condition("shield",1.,false)
			game.guard=true;game.hp=100;game.invulnerable=0.
			d.pos=clear_place(maxf(d.radius+12.,float(profile.contact)-2.),d.radius)
			if not d.pos.is_finite():d.pos=contact
			d.strike=d.pos.direction_to(game.player);game.direction=-game.player.direction_to(d.pos)
			d.mode="wind";d.timer=.001;d.hit_stun=0.
			game._devil(d,1./60.)
			check(game.hp<100,id+" rear contact is not protected by a forward shield")
			game.guard=false;game.inventory.body.left_arm="";game.inventory.body.right_arm=""
		if id=="giant_toad":
			d.pos=clear_place(float(profile.contact)-1.,d.radius);d.mode="walk";d.cooldown=0.;d.hit_stun=0.;d.stride=.50*TAU/1.5
			game.invulnerable=0.
			game._devil(d,1./60.)
			check(d.mode=="walk","Airborne toad does not snap to ground when target enters attack range")
			for tick in 50:
				if d.mode!="walk":break
				game._devil(d,1./60.)
			check(d.mode in ["idle","wind","recover"],"Toad completes landing before grounded action")
		# All new bodies use real per-pose occupied geometry, not cylinders.
		d.hp=d.max_hp;d.mode="idle";d.timer=0.
		game._bind_actor_shadows()
		var slots:PackedInt32Array=game.light.get_shader_parameter("actor_shadow_pose")
		var model:Dictionary=models.get(Kind.family(id),{})
		var pose:Dictionary=game.painting.enemy_shadow_pose(d)
		check(not model.is_empty() and not pose.is_empty() and slots[0]==int(model.first)+int(pose.frame)+1,id+" exact model-derived active shadow pose")
		check(int(game.light.get_shader_parameter("actor_shadow_soft_mask"))==(1 if Kind.loose_swarm(id) else 0),id+" only loose cloud uses fractional shadow")
		var far:Vector2=clear_place(112.,d.radius)
		if far.is_finite():
			d.pos=far;d.mode="idle";d.cooldown=10.;d.velocity=Vector2.ZERO;d.hit_stun=0.;d.repath=0.
			for tick in 50:game._devil(d,1./60.)
			check(d.pos.distance_to(far)>2. and game._actor_position_clear(d.pos,d.radius),id+" actual pursuit movement retains terrain clearance")
		# The same native sheet is available in detached Sprite Studio.
		var rig:=Rig.new();rig.select_entity(id)
		var actual:=Area.new();actual.configure_preview(rig,id,{})
		root.add_child(actual)
		await process_frame
		actual.set_physics_process(false)
		var start:Vector2=actual.player
		for tick in 12:actual.advance_preview(1./60.,Vector2.RIGHT,false,false)
		check(actual.pose_clip==("Run" if Kind.assault_hare(id) else "Walk") and actual.player.x>start.x,id+" Sprite Studio Test moves the actual native actor")
		actual.request_enemy_action(rig.action())
		for tick in 60:
			actual.advance_preview(1./60.,Vector2.ZERO,false,false)
			if actual.pose_clip=="Strike":break
		check(actual.pose_clip=="Strike",id+" Sprite Studio Test attack after any necessary landing")
		actual.queue_free();await process_frame
	# Distinct broad/low/swarming shapes can all be struck and defeated by
	# the actual native sword mask; corporeal shadows retire after Fall,
	# demonic clouds never cast solid shadows.
	var base_ids:Array=[]
	for id:String in Kind.NEW_IDS:
		if Kind.family(id) not in base_ids:base_ids.append(Kind.family(id))
	for id:String in base_ids:
		if id=="bee_swarm":
			# Bees are the intentional exception to the killable native bodies.
			game.enemies.clear()
			var cloud=game.Devil.new();game._configure_enemy(cloud,id)
			cloud.pos=clear_place(42.,cloud.radius)
			game.enemies.append(cloud)
			game.inventory.body.right_arm="sword"
			game.inventory.set_condition("sword",1.,false)
			game.direction=game.player.direction_to(cloud.pos);game.hold_direction=game.direction
			game.swing_id+=1;game.cut=0;game.swing_duration=Cut.attack_duration("sword",false);game.swing=Cut.release_time("sword")*.5;game.attack_pose_hold=true
			game.painting.trace_headless()
			var not_traced:bool=game.painting.touched.get(cloud,-1)!=game.swing_id
			game.painting.touched[cloud]=game.swing_id
			game._sweep()
			check(not_traced and cloud.hp==cloud.max_hp and game.inventory.condition_of("sword")==1.,"Bee cloud is immune to actual native and forced sword contacts")
			game.swing=0.;game.attack_pose_hold=false
			cloud.bee_lifetime=.001
			game._devil(cloud,1./60.)
			for tick in ceili(Bees.FADE_SECONDS*60.)+1:game._devil(cloud,1./60.)
			game._bind_actor_shadows()
			check(cloud.hp==0. and cloud.mode=="dead" and game.light.get_shader_parameter("actor_shadow_count")==0,"Bee natural dispersal retires caster")
		else:check(player_contact(id),id+" actual sword contact, death, and caster removal")
	game.enemies.clear()
	for i in 12:
		var id:String=Kind.NEW_IDS[i]
		var d=game.Devil.new();game._configure_enemy(d,id)
		d.pos=game.player+Vector2.from_angle(float(i)*TAU/12.)*108.
		game.enemies.append(d)
	game._bind_actor_shadows()
	var crowded_slots:PackedInt32Array=game.light.get_shader_parameter("actor_shadow_pose")
	check(game.light.get_shader_parameter("actor_shadow_count")==12 and crowded_slots.size()==12 and Array(crowded_slots).all(func(slot):return slot>0),"Twelve simultaneous bestiary actors bind distinct live geometry slots")
	game.enemies.clear()
	# Finished captures use the real normal dungeon renderer, loaded gear
	# and normal carried lantern, not a separately drawn mockup.
	game.inventory.body.assign(outfit)
	game.inventory.accessories.assign(accessories)
	game.inventory.body.left_arm=""
	game.inventory.body.right_arm="sword"
	if not "lantern" in game.inventory.accessories:game.inventory.accessories.append("lantern")
	game.inventory.set_condition("lantern",1.,false)
	game.hp=100;game.invulnerable=0.;game.injury=0.;game.parry=0.;game.impulse=Vector2.ZERO
	if graphical:
		# Fresh actual scene: do not show test-created gore or injury
		# from the preceding lethal contact audit in the review captures.
		current_scene.open_destination("dungeon")
		await process_frame
		await process_frame
		game=current_scene.active
		game.set_process(false);game.set_physics_process(false)
		game.phase=game.Phase.FIGHT
		game.settings.godmode=false
		game.settings.global_light=0.;game.settings.brightness=1.
		game.settings.distance=16.;game.zoom_distance=-1.;game._set_distance(1.)
		game.inventory.body.assign(outfit)
		game.inventory.accessories.assign(accessories)
		game.inventory.body.left_arm="";game.inventory.body.right_arm="sword"
		if not "lantern" in game.inventory.accessories:game.inventory.accessories.append("lantern")
		game.inventory.set_condition("lantern",1.,false)
		game.player=Vector2(842,328);game.direction=Vector2.RIGHT
		game.mouse_in_window=false
		for id:String in ["wolf","dog","giant_snake","two_legged_snake","winged_snake","bear","boar","giant_rat","bat_swarm","giant_toad"]:
			game.enemies.clear()
			var d=game.Devil.new();game._configure_enemy(d,id)
			var at:=clear_place(68.,d.radius)
			check(at.is_finite(),id+" clear actual graphical capture site")
			if not at.is_finite():continue
			d.pos=at;d.strike=d.pos.direction_to(game.player);d.mode="idle"
			game.enemies.append(d)
			await capture("bestiary-"+id+"-idle.png")
			if Kind.loose_swarm(id):
				d.pos=game.player+Vector2(5,1);d.mode="walk";d.stride=.7
				await capture("bestiary-bat_swarm-envelop.png")
			if id=="giant_toad":
				d.mode="walk";d.stride=.5*TAU/1.5;d.tactic_facing=d.strike
				await capture("bestiary-giant_toad-hop.png")
			if id in ["giant_snake","two_legged_snake","winged_snake"]:
				d.mode="wind";d.timer=float(Kind.profile(id).wind)*.38
				await capture("bestiary-"+id+"-raised.png")
			if not Kind.loose_swarm(id):
				d.mode="wind";d.timer=float(Kind.profile(id).wind)*.07
				await capture("bestiary-"+id+"-strike.png")
	print("Bestiary integration audit: ",checks," checks, ",failures," failures")
	quit(failures)
