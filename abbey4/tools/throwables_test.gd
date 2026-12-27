extends SceneTree
const Gear=preload("res://equipment_data.gd")
const Binding=preload("res://input_bindings.gd")
const Flask=preload("res://throwables.gd")
const Burn=preload("res://burn_status.gd")
const Store=preload("res://expedition/run_store.gd")
const Camp=preload("res://expedition/camp_rules.gd")
const Rig=preload("res://wardrobe.gd")
const Followers=preload("res://expedition/follower_party.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _initialize()->void:
	call_deferred("run")
func press(code:int,stage=null)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code;event.pressed=true
	root.push_input(event)
	var active_stage=stage if stage!=null else current_scene
	if Binding.matches(event,"throw") and "throwables" in active_stage:active_stage.throwables.advance(Flask.AIM_HALF_CYCLE)
	event.pressed=false;root.push_input(event)
func shot(g,path:String)->void:
	if DisplayServer.get_name()=="headless":return
	g._process(.01)
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(path))==OK,"Actual "+path)
func area_pixels(g,patch:Dictionary)->int:
	var count:=0
	var image:Image=g.throwables.images[patch.seed].alpha
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x,y).a>.5:count+=1
	return count
# The exact pre-clip raster is independent of wall visibility. Sampling the
# same seeded record with walls must remove only unreachable native pixels.
func check_clip(g,patch:Dictionary,full:Image,top:Vector2)->bool:
	var kept:Image=g.throwables.images[patch.seed].alpha
	if kept.get_size()!=full.get_size():return false
	for y in full.get_height():
		for x in full.get_width():
			var p:=top+Vector2(x*Flask.CELL+1.,y*Flask.CELL+1.)
			var expected:bool=full.get_pixel(x,y).a>.5 and g.throwables.first_wall(patch.position,p)==Vector2.INF
			if (kept.get_pixel(x,y).a>.5)!=expected:return false
	return true

func material_valid(g,patch:Dictionary)->bool:
	var data:Dictionary=g.throwables.images[patch.seed]
	var pigment:Image=data.alpha
	var material:Image=data.material_image
	for y in pigment.get_height():
		for x in pigment.get_width():
			var p:=pigment.get_pixel(x,y)
			var m:=material.get_pixel(x,y)
			if p.a>.5:
				if m.a<.5 or absi(roundi(m.b*255.)-95)>0 or m.r<.55:return false
			elif m.a>.5:return false
	return true

# Actual visible GPU material tag and paired wet-wave/no-wave comparison.
# Freeze scene inputs and use only a direct native material change.
func water_gpu(g,patch:Dictionary)->void:
	if DisplayServer.get_name()=="headless":return
	g._process(0.)
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var tags:Image=g.surface_buffer.get_texture().get_image()
	var wet:Image=g.lit.get_texture().get_image()
	g.light.set_shader_parameter("wet_impulse_count",0)
	await process_frame
	await RenderingServer.frame_post_draw
	var still:Image=g.lit.get_texture().get_image()
	var tags2:Image=g.surface_buffer.get_texture().get_image()
	var water_cells:=0
	var wet_changes:=0
	var dry_changes:=0
	for y in tags.get_height():
		for x in tags.get_width():
			var tag:=tags.get_pixel(x,y)
			var dynamic:=roundi(tag.b*255.)==95
			if dynamic:water_cells+=1
			if wet.get_pixel(x,y)!=still.get_pixel(x,y):
				if dynamic:wet_changes+=1
				else:dry_changes+=1
	check(water_cells>30,"Actual visible material buffer uses reserved water tag, not blood")
	check(wet_changes>0,"Actual ripple changes reflected thrown-water texels")
	check(tags.get_data()==tags2.get_data(),"Wet ripple leaves all paired native material texels unchanged")
	print("Thrown water GPU: ",water_cells," material texels, ",wet_changes," changed water texels; ",dry_changes," other changed texels (ordinary water can also ripple)")
	g.light.set_shader_parameter("wet_impulse_count",g.painting.wet_motion.waves.size())
	g.light.set_shader_parameter("wet_impulses",g.painting.wet_motion.shader_waves())
	await shot(g,"throwable-water-ripple.png")

func image_delta(a:Image,b:Image)->int:
	var aa:=a.get_data()
	var bb:=b.get_data()
	var total:=0
	for i in mini(aa.size(),bb.size()):total+=absi(int(aa[i])-int(bb[i]))
	return total

func run()->void:
	var inv:=Gear.new()
	var prior_pixels:=-1
	var monotonic:=true
	for level in 17:
		var mask:=Flask.fade_flame_image(level)
		var count:=0
		for y in mask.get_height():
			for x in mask.get_width():
				if mask.get_pixel(x,y).a>.5:count+=1
		monotonic=monotonic and count>=prior_pixels
		prior_pixels=count
	check(monotonic and prior_pixels>60 and not Flask.fade_flame_image(0).get_used_rect().has_area(),"Shared pigment/material tongue coverage retires monotonically to empty")
	inv.add_to_backpack("water_bottle",2)
	inv.add_to_backpack("flame_flask",3)
	check(Gear.item_info("water_bottle").label=="Water Flask" and Gear.item_info("flame_flask").label=="Fire Flash","Exact item labels")
	check(Camp.recipes(inv,{"fuel":2}).is_empty(),"No craft without bandage")
	inv.add_to_backpack("bandage")
	check(Camp.recipes(inv,{"fuel":2})[0].label=="Fire Flash","Existing recipe uses new label")
	check(inv.move_to("water_bottle","accessories",10) and inv.move_to("flame_flask","accessories",1),"Throwable stack can be slotted in Accessories")
	inv.add_to_backpack("flame_flask",2)
	check(inv.material_count("flame_flask")==5 and not "flame_flask" in inv.backpack,"Extra units merge into equipped stack")
	var restored:=Gear.new()
	Store.restore_inventory(restored,Store.export_inventory(inv))
	check(restored.accessories==inv.accessories and restored.materials==inv.materials,"Stack counts and exact reading-order indices persist")
	check(Flask.throwing_hand({"right_arm":"sword","left_arm":"shield"})=="right_arm" and Flask.throwing_hand({"right_arm":"wooden_shield","left_arm":"spear"})=="left_arm" and Flask.throwing_hand({"right_arm":"mace","left_arm":""})=="left_arm" and Flask.throwing_hand({"right_arm":"","left_arm":"sword"})=="right_arm" and Flask.throwing_hand({"right_arm":"","left_arm":""})=="right_arm","All hand fallback rules")
	Binding.reset()
	check(Binding.hint("throw")=="R" and Binding.hint("restart")=="F5","Default R throws and old restart moves to F5")
	var old:=Binding.defaults();old.erase("throw");old.restart=[[KEY_R,0],[]]
	old.interact=[[KEY_G,0],[]]
	Binding.load_saved(old)
	check(Binding.hint("throw")=="R" and Binding.hint("restart")=="F5" and Binding.hint("interact")=="G","Old defaults safely migrate without losing custom controls")
	old.restart=[[KEY_H,0],[]]
	Binding.load_saved(old)
	check(Binding.hint("restart")=="H" and Binding.hint("throw")=="R","Custom nonconflicting restart remains")
	old.restart=[[KEY_R,0],[]];old.interact=[[KEY_F5,0],[]]
	Binding.load_saved(old)
	check(Binding.hint("restart")=="F6" and Binding.hint("throw")=="R" and Binding.hint("interact")=="F5","Existing custom F5 binding preserved by safe restart fallback")
	Binding.reset()
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	g.set_physics_process(false);g.set_process(false)
	g.phase=g.Phase.FIGHT;g.enemies.clear();g.hp=100;g.settings.godmode=false
	g.player=Vector2(820,340);g.direction=Vector2.RIGHT;g.mouse_in_window=false
	g.inventory=restored
	g.inventory.add_to_backpack("lantern")
	g.inventory.move_to("lantern","accessories",4)
	g.inventory.set_condition("lantern",1.,false)
	g.inventory.lantern_enabled=true
	g.throwables.game=g
	check(g.throwables.equipped()==["flame_flask","water_bottle"],"Equipped items use reading order, not creation order")
	press(KEY_R)
	check(g.throwables.active() and g.throwables.item=="flame_flask" and g.throwables.pose()=="ThrowRight","Actual R input initiates right hand fire throw")
	g.throwables.advance(.20)
	check(g.inventory.material_count("flame_flask")==5 and g.throwables.projectiles.is_empty(),"No inventory charge before release")
	await shot(g,"throwable-windup.png")
	g.throwables.advance(.10)
	check(g.inventory.material_count("flame_flask")==4 and g.throwables.projectiles.size()==1,"Exactly one item consumed on release")
	g.throwables.advance(.13)
	check(g.throwables.projectiles.size()==1 and g.throwables.projectiles[0].lift>40.,"Airborne parabola rises before descending")
	await shot(g,"throwable-flight.png")
	g.throwables.advance(.5)
	check(g.throwables.projectiles.is_empty() and g.throwables.zones.size()==1,"Projectile shatters at landing")
	var patch:Dictionary=g.throwables.zones[0]
	check(patch.id=="flame_flask" and g.throwables.contains(patch,patch.position),"Ground fire extends over actual patch")
	check(g.throwables.images[patch.seed].sites.size()<=9 and not g.throwables.images[patch.seed].sites.is_empty(),"Irregular flame patch has bounded, separated burning sites")
	var d=g.Devil.new();g._configure_enemy(d,"penitent");d.pos=patch.position;g.enemies.append(d)
	g.player=patch.position+Vector2(-12,10)
	# Follower and caster and enemy all receive the existing status.
	var party:=Followers.new()
	var ally:=Followers.Actor.new();ally.record={"hp":100.};ally.pos=patch.position
	party.actors.append(ally);g.follower_party=party
	g.throwables.advance(.1)
	check(Burn.active(g) and Burn.active(d) and Burn.active(ally),"Caster, follower and enemy walking in flames all ignite")
	g.follower_party=null
	g._bind_dynamic_fire_lights()
	var sources:PackedVector4Array=g.light.get_shader_parameter("throwable_fire_lights")
	check(g.light.get_shader_parameter("throwable_fire_count")==1 and sources[0].w==48. and is_equal_approx(g.light.get_shader_parameter("campfire_power"),1.65),"Independent bonfire-power fire light, no displaced original lamps")
	check("kind==3 ? 360." in g.LANTERN.code and "mobile && kind==3" in g.LANTERN.code,"Bonfire radius and power use exact production shader path")
	g.player=patch.position+Vector2(-60,10);g.direction=Vector2.RIGHT
	await shot(g,"throwable-fire-ground.png")
	var fire_alpha:Image=g.throwables.images[patch.seed].alpha
	var fire_seed:int=patch.seed
	var fire_other:=patch.duplicate(true)
	fire_other.seed=fire_seed+1
	g.throwables._build_patch(fire_other)
	check(fire_alpha.get_data()!=g.throwables.images[fire_other.seed].alpha.get_data(),"Fire footprint and scorch vary with seeded impact")
	g.throwables.images.erase(fire_other.seed)
	var full_opacity:=Flask.fire_opacity(patch)
	patch.remaining=Flask.FIRE_FADE*.5
	g._bind_dynamic_fire_lights()
	var fade_power:PackedFloat32Array=g.light.get_shader_parameter("throwable_fire_power")
	check(full_opacity==1. and is_equal_approx(Flask.fire_opacity(patch),.5) and is_equal_approx(fade_power[0],.5),"Ground pigment and thrown source fade continuously with remaining life")
	await shot(g,"throwable-fire-fade.png")
	patch.remaining=.16
	check(Flask.fire_opacity(patch)<.01,"Final fire is almost entirely dispersed")
	g.throwables.advance(.20)
	check(g.throwables.zones.is_empty() and not g.throwables.images.has(fire_seed),"Faded fire expires and releases cached texture")
	var original_walls:Array=g.walls
	var original_voids:Array=g.voids
	g.walls=[];g.voids=[]
	g.throwables.zones.clear();g.throwables.images.clear()
	var point:=Vector2(600.,200.)
	g.throwables._shatter("water_bottle",point)
	var water_patch:Dictionary=g.throwables.zones.back()
	var water_data:Dictionary=g.throwables.images[water_patch.seed]
	var full_image:Image=water_data.alpha
	var top:Vector2=water_data.top
	var full:=area_pixels(g,water_patch)
	check(water_data.pools.size()>=4 and water_data.pools.size()<=6 and full>80 and material_valid(g,water_patch),"Several differently sized dungeon-row puddles with authentic water depth and tilt")
	var other:=water_patch.duplicate(true)
	other.seed=int(water_patch.seed)+1
	g.throwables._build_patch(other)
	check(g.throwables.images[other.seed].alpha.get_data()!=full_image.get_data(),"Different seed produces a new irregular splash distribution")
	g.throwables.images.erase(other.seed)
	g.walls=[Rect2(point+Vector2(1,-100),Vector2(30,200))]
	var contact:Vector2=g.throwables.first_wall(point-Vector2(80,0),point+Vector2(80,0))
	check(contact.distance_to(point+Vector2.RIGHT)<.001,"Swept projectile collides at exact wall face")
	g.throwables._build_patch(water_patch)
	var half:=area_pixels(g,water_patch)
	check(half>0 and half<full and check_clip(g,water_patch,full_image,top) and not g.throwables.water_at(point+Vector2(20,0)),"Every dispersed pool is clipped precisely at a flat wall")
	g.walls.append(Rect2(point+Vector2(-100,1),Vector2(100,30)))
	g.throwables._build_patch(water_patch)
	var quarter:=area_pixels(g,water_patch)
	check(quarter>0 and quarter<half and check_clip(g,water_patch,full_image,top),"Corner clips every water pixel by the actual ray, not a circular approximation")
	var saved_image:PackedByteArray=g.throwables.images[water_patch.seed].alpha.get_data()
	var snap:Dictionary=g.throwables.snapshot()
	g.throwables.restore(snap)
	check(g.throwables.images[water_patch.seed].alpha.get_data()==saved_image and material_valid(g,g.throwables.zones.back()),"Persistent water zone restores precise clipped pigment and wet material")
	# Fire follows the very same conservative wall clipping, retains a
	# reachable central burn, and has no circular hazard outside the art.
	g.walls=[]
	g.throwables.zones.clear();g.throwables.images.clear()
	g.throwables._shatter("flame_flask",point)
	var fire_patch:Dictionary=g.throwables.zones.back()
	var fire_full:Image=g.throwables.images[fire_patch.seed].alpha
	var fire_top:Vector2=g.throwables.images[fire_patch.seed].top
	g.walls=[Rect2(point+Vector2(1,-100),Vector2(30,200)),Rect2(point+Vector2(-100,1),Vector2(100,30))]
	g.throwables._build_patch(fire_patch)
	check(check_clip(g,fire_patch,fire_full,fire_top) and not g.throwables.contains(fire_patch,point+Vector2(20,0)),"Irregular fire hazard and pigment clip identically against the corner")
	g.walls=original_walls;g.voids=original_voids
	g.throwables.zones.clear();g.throwables.images.clear();g.enemies.clear();Burn.clear(g)
	g.player=Vector2(480,250);g.direction=Vector2.RIGHT
	# Real projectile hitting the arena wall, with the player on the
	# correct side. Use the horizontal bar south of the corridor.
	g.inventory.move_to("flame_flask","backpack",g.inventory._first_free("backpack"))
	g.inventory.body.left_arm=""
	g.throwables.timer=0.
	press(KEY_R)
	check(g.throwables.active() and g.throwables.hand=="left_arm" and g.throwables.item=="water_bottle","Empty left hand prioritized once fire stack stowed")
	g.throwables.advance(.30)
	g.throwables.advance(.5)
	check(g.inventory.material_count("water_bottle")==1 and g.throwables.zones.size()==1 and g.throwables.water_at(g.throwables.zones.back().position) and g.throwables.zones.back().position.x<548.,"Water flask shatters against real arena wall and creates a clipped puddle")
	await shot(g,"throwable-water-ground.png")
	# The real gameplay footstep sampler sees the same registered alpha.
	var pool_center:Vector2=g.throwables.zones.back().position
	g.player=pool_center-Vector2(12.,0.)
	g.painting.wet_motion.tracks.clear()
	g.painting.wet_motion.waves.clear();g.painting.wet_motion.drops.clear()
	for i in 13:
		g.player=pool_center-Vector2(12.-i,0.)
		g.painting._wet_footsteps(1./60.)
	check(not g.painting.wet_motion.waves.is_empty() and not g.painting.wet_motion.drops.is_empty() and g.painting.wet_motion.waves[0].kind==1,"Real grounded walking through thrown pools creates water splashes and waves")
	g.player=pool_center-Vector2(35.,12.)
	await water_gpu(g,g.throwables.zones.back())
	var rig:=Rig.new()
	rig.throw_flask="flame_flask"
	var all:=true
	for direction in 8:
		for clip in Rig.THROW_CLIPS:
			var frames:Dictionary={}
			for f in 8:
				rig.render(clip,f,direction)
				var rect:=rig.pixels.get_used_rect()
				all=all and rect.has_area() and rig.relief.get_used_rect()==rect
				frames[hash(rig.pixels.get_data())]=true
			all=all and frames.size()>=4
	check(all,"Both arms, all eight headings, material-registered moving throw frames")
	# Controls remap and zero-stack cleanup
	Binding.set_slot("throw",0,[KEY_H,0])
	g.throwables.timer=0.;g.player=Vector2(820,340);g.direction=Vector2.RIGHT
	press(KEY_H);g.throwables.advance(.30)
	check(g.inventory.material_count("water_bottle")==0 and not "water_bottle" in g.inventory.accessories,"Remapped throw consumes last unit and frees accessory")
	g.throwables.advance(.5)
	Binding.reset()
	# Production expedition checkpoint persists a spent stack and in-flight
	# projectile together, then restores the landed zone on floor re-entry.
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://throwable-regression-"+str(Time.get_ticks_usec())
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo._enter_floor(0)
	var deadline:=Time.get_ticks_msec()+40000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	check(demo._in_floor() and not demo.loading_floor,"Actual expedition floor reached")
	if demo._in_floor():
		var stage=demo.stage
		stage.set_physics_process(false);stage.set_process(false)
		stage.paused=false;stage.mouse_in_window=false;stage.direction=Vector2.RIGHT
		demo.inventory.add_to_backpack("water_bottle",2)
		demo.inventory.move_to("water_bottle","accessories",0)
		check(stage.throwables.begin(),"Real expedition throw begins")
		stage.throwables.advance(.27)
		var saved:Dictionary=demo.store.load_slot(demo.run.slot)
		var data:Dictionary=saved.floors.get(0,saved.floors.get("0",{}))
		check(int(saved.inventory.materials.water_bottle)==1 and data.throwables.projectiles.size()==1,"Released flask and spent unit atomically checkpointed")
		stage.throwables.advance(.60)
		check(demo.checkpoint() and stage.throwables.zones.size()==1,"Actual landed pool checkpointed in floor state")
		var saved_patch:Dictionary=stage.throwables.snapshot()
		demo._enter_floor(0,"resume")
		deadline=Time.get_ticks_msec()+40000
		while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
		check(demo._in_floor() and demo.stage.throwables.zones.size()==1 and demo.stage.throwables.zones[0].position==saved_patch.zones[0].position and demo.inventory.material_count("water_bottle")==1,"Real floor re-entry restores patch and consumed count")

	# Capture real Game Demo dungeon throw impacts (not generated previews).
	if demo._in_floor() and DisplayServer.get_name()!="headless":
		var stage=demo.stage
		stage.set_physics_process(false);stage.set_process(false);demo.set_process(false)
		stage.paused=false;stage.mouse_in_window=false;stage.enemies.clear()
		stage.settings.distance=16.;stage.zoom_distance=-1.;stage._set_distance(1.)
		stage.settings.global_light=.23
		if not stage.inventory.owns("lantern"):stage.inventory.add_to_backpack("lantern")
		stage.inventory.move_to("lantern","accessories",4)
		stage.inventory.set_condition("lantern",1.,false);stage.inventory.lantern_enabled=true
		# Find a genuine clear 174-unit cast ending in a roomy floor cell.
		var start:Vector2=stage.player
		var axis:=Vector2.RIGHT
		var found:=false
		var best_clearance:=-1.
		for room:Vector2 in stage.plan.rooms:
			for offset:Vector2 in [Vector2.ZERO,Vector2(36,0),Vector2(-36,0),Vector2(0,36),Vector2(0,-36)]:
				var landing:=room+offset
				if stage._resolve(landing,38.).distance_to(landing)>.2:continue
				var clearance:=1000.
				for prop:Dictionary in stage.plan.get("props",[]):clearance=minf(clearance,landing.distance_to(Vector2(prop.position)))
				if clearance<=best_clearance:continue
				for heading in 8:
					var direction:=Vector2.from_angle(heading*TAU/8.)
					var origin:=landing-direction*Flask.RANGE
					if stage._resolve(origin,12.).distance_to(origin)>.2 or not stage._clear_path(origin,landing,2.):continue
					start=origin;axis=direction;found=true;best_clearance=clearance;break
		check(found,"Game Demo contains a clear room-scale trajectory for visual impact audit")
		stage.throwables.zones.clear();stage.throwables.images.clear();stage.throwables.projectiles.clear();stage.throwables.timer=0.
		stage.player=start;stage.direction=axis
		# Slot the actual remaining water unit and use the real R binding.
		if not stage.inventory.owns("water_bottle"):stage.inventory.add_to_backpack("water_bottle")
		stage.inventory.move_to("water_bottle","accessories",0)
		press(KEY_R,stage);stage.throwables.advance(.27);stage.throwables.advance(.50)
		check(stage.throwables.zones.size()==1 and stage.throwables.zones[0].id=="water_bottle","Actual Game Demo R throw creates dispersed water")
		if not stage.throwables.zones.is_empty():
			var pool:Dictionary=stage.throwables.zones[0]
			var center:Vector2=pool.position
			stage.player=stage._resolve(center+Vector2(-22,-45),12.)
			await shot(stage,"throwable-dungeon-water-pools.png")
			stage.painting.wet_motion.tracks.clear();stage.painting.wet_motion.waves.clear();stage.painting.wet_motion.drops.clear()
			for i in 16:
				stage.player=center+Vector2(-14.+i,0.)
				stage.painting._wet_footsteps(1./60.)
			stage.player=stage._resolve(center+Vector2(-22,-45),12.)
			await water_gpu(stage,pool)
			await shot(stage,"throwable-dungeon-water-ripple.png")
		stage.throwables.zones.clear();stage.throwables.images.clear();stage.throwables.projectiles.clear();stage.throwables.timer=0.
		stage.player=start;stage.direction=axis
		if stage.inventory.owns("water_bottle") and stage.inventory.location("water_bottle")=="accessories":stage.inventory.move("water_bottle","backpack")
		stage.inventory.add_to_backpack("flame_flask")
		stage.inventory.move_to("flame_flask","accessories",0)
		press(KEY_R,stage);stage.throwables.advance(.27);stage.throwables.advance(.50)
		check(stage.throwables.zones.size()==1 and stage.throwables.zones[0].id=="flame_flask","Actual Game Demo R throw creates irregular burning ground")
		if not stage.throwables.zones.is_empty():
			var fire:Dictionary=stage.throwables.zones[0]
			stage.player=stage._resolve(Vector2(fire.position)+Vector2(-50,-32),12.)
			await shot(stage,"throwable-dungeon-fire-ground.png")
			var full_fire:Image=stage.lit.get_texture().get_image()
			fire.remaining=Flask.FIRE_FADE*.45
			await shot(stage,"throwable-dungeon-fire-fade.png")
			# At the final invisible increment neither material nor reflection
			# should abruptly switch when the expired zone is removed.
			fire.remaining=.20
			stage._process(0.)
			await process_frame
			await RenderingServer.frame_post_draw
			var late_fire:Image=stage.lit.get_texture().get_image()
			fire.remaining=.001
			stage._process(0.)
			await process_frame
			await RenderingServer.frame_post_draw
			var almost_gone:Image=stage.lit.get_texture().get_image()
			stage.throwables.zones.clear();stage.throwables.images.clear()
			stage._process(0.)
			await process_frame
			await RenderingServer.frame_post_draw
			var gone:Image=stage.lit.get_texture().get_image()
			check(almost_gone.get_data()==gone.get_data(),"Final faded fire has no residual or abrupt reflection/light pixels")
			var full_delta:=image_delta(full_fire,gone)
			var late_delta:=image_delta(late_fire,gone)
			check(full_delta>0 and late_delta<full_delta*.15,"Near-transparent flame retains less than 15% of full appearance and light energy before cutoff")
			print("Fire fade image deltas: full=",full_delta," late=",late_delta," final=",image_delta(almost_gone,gone))
	print("Throwable audit ",checks," checks, ",failures," failures")
	quit(failures)
