extends SceneTree
# Mounted obstacle/charge workload, using the real Game Demo stage.
const Drive=preload("res://horse_drive.gd")
const Floor=preload("res://expedition/wilderness_floor.gd")
const Wardrobe=preload("res://wardrobe.gd")
const Solar=preload("res://expedition/wilderness_art.gd")
const DT:=1./60.
var checks:=0
var failures:=0
var baseline:=false
func _initialize()->void:
	baseline="--baseline" in OS.get_cmdline_user_args()
	run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",what)
func ms(start:int)->float:return float(Time.get_ticks_usec()-start)/1000.
func stats(a:Array)->String:
	a.sort()
	return "p50 %.3f/p95 %.3f/max %.3f"%[a[a.size()/2],a[ceili(a.size()*.95)-1],a[-1]]
func legacy_gap(point:Vector2,before:Vector2,after:Vector2,axis:Vector2)->float:
	var a:=before+axis*Floor.CHARGE_START
	var b:=before+axis*Floor.CHARGE_REACH
	var c:=after+axis*Floor.CHARGE_REACH
	var d:=after+axis*Floor.CHARGE_START
	if absf((c-b).cross(b-a))>.0001 and Geometry2D.is_point_in_polygon(point,PackedVector2Array([a,b,c,d])):return 0.
	var closest:=INF
	for segment:Array in [[a,b],[b,c],[c,d],[d,a]]:
		closest=minf(closest,Geometry2D.get_closest_point_to_segment(point,segment[0],segment[1]).distance_squared_to(point))
	return sqrt(closest)

func exact_geometry(stage)->void:
	var rng:=RandomNumberGenerator.new();rng.seed=71261
	var sweep_exact:=true
	for i:int in 4096:
		var before:=Vector2(rng.randf_range(-100.,100.),rng.randf_range(-100.,100.))
		var axis:=Vector2.from_angle(rng.randf_range(-PI,PI))
		var after:=before if i%4==0 else before+Vector2(rng.randf_range(-12.,12.),rng.randf_range(-12.,12.))
		var point:=before+axis*rng.randf_range(0.,130.)+axis.orthogonal()*rng.randf_range(-50.,50.)
		sweep_exact=sweep_exact and absf(Floor.charge_gap(point,before,after,axis)-legacy_gap(point,before,after,axis))<.002
	check(sweep_exact,"4,096 static/swept contact distances match original quadrilateral exactly")
	var legal_count:=0;var forbidden:=0;var collision_exact:=true
	var old_times:Array=[];var new_times:Array=[]
	for i:int in 1500:
		var p:Vector2=stage.dungeon_bounds.position+stage.dungeon_bounds.size*Vector2(rng.randf(),rng.randf())
		if i<800 and not stage.scenery_bounds.is_empty():p=stage.scenery_bounds[i%stage.scenery_bounds.size()].get_center()+Vector2(rng.randf_range(-45.,45.),rng.randf_range(-45.,45.))
		var axis:=Vector2.from_angle(rng.randf_range(-PI,PI))
		var expected:=true
		var clock:=Time.get_ticks_usec()
		var bounds:Rect2=stage.dungeon_bounds.grow(-Drive.END_RADIUS)
		for offset:float in [-Drive.HALF_LENGTH,0.,Drive.HALF_LENGTH]:
			var sample:Vector2=p+axis*offset
			var radius:=Drive.BODY_RADIUS if offset==0. else Drive.END_RADIUS
			if not bounds.has_point(sample) or stage._resolve(sample,radius).distance_squared_to(sample)>.04:expected=false;break
		old_times.append(ms(clock))
		clock=Time.get_ticks_usec()
		var legal:bool=stage._mount_legal(p,axis)
		new_times.append(ms(clock))
		# The new direct proof is slightly stricter at tangency; never
		# admit a pose forbidden under the previous full resolver.
		collision_exact=collision_exact and (not legal or expected)
		if legal:legal_count+=1
		else:forbidden+=1
	print("MOUNT CLEARANCE old ",stats(old_times)," new ",stats(new_times)," legal=",legal_count," blocked=",forbidden)
	check(collision_exact and legal_count>100 and forbidden>100,"1,500 real forest/prop/edge placements never loosen previous physical clearance")

func exact_visuals(stage)->void:
	var rig:=Wardrobe.new()
	rig.look=rig.DEFAULT.duplicate()
	rig.look.merge(stage.inventory.appearance,true)
	var art_same:=true
	var shadow_same:=true
	for weapon:String in ["spear","halberd"]:
		for h:int in 8:
			var body:Dictionary=stage.inventory.body.duplicate()
			body.right_arm=weapon if h%2==0 else "shield"
			body.left_arm="shield" if h%2==0 else weapon
			rig.equip(body,stage.inventory.accessories)
			stage.horse_drive.reset(Vector2.from_angle(h*TAU/8.))
			var horse:Dictionary=stage.horse_pose()
			rig.mounted_heading=h
			rig.mount_stirrups=horse.stirrups
			rig.mount_cape_frame=int(horse.frame)
			var aim:=Vector2.from_angle(h*TAU/8.+.17)
			rig.set_sword_tattering(.36)
			rig.render("Jab",8,h,0.,aim,1.,true,true)
			var pigment:=rig.pixels.get_data()
			var relief:PackedByteArray=rig.relief.get_data()
			var projected:=Solar.image_shadow(rig.pixels,Vector2(rig.ANCHOR),stage.solar_vector(),-horse.rider.y)
			var shadow:PackedByteArray=projected.texture.get_image().get_data()
			rig.set_sword_tattering(0.)
			rig.render("Jab",8,h,0.,aim,1.,true,false)
			art_same=art_same and rig.pixels.get_data()==pigment and rig.relief.get_data()==relief and rig.spark.get_used_rect().size==Vector2i.ZERO
			var next:=Solar.image_shadow(rig.pixels,Vector2(rig.ANCHOR),stage.solar_vector(),-horse.rider.y)
			shadow_same=shadow_same and next.offset==projected.offset and next.texture.get_image().get_data()==shadow
	check(art_same,"All mounted polearm headings retain byte-identical pigment/material, with no unused thrust ribbon")
	check(shadow_same,"All mounted polearm headings retain byte-identical projected solar shadows")

func approach_case(stage,skip:Array=[])->Dictionary:
	# Find an actual natural obstacle edge where a small commanded pivot
	# is blocked at a legal mounted center, but translation can retreat.
	var centers:Array=[]
	for rock:Vector3 in stage.obstacles:centers.append(Vector2(rock.x,rock.y))
	for rect:Rect2 in stage.scenery_bounds:centers.append(rect.get_center())
	for rect:Rect2 in stage.prop_collision:centers.append(rect.get_center())
	for center:Vector2 in centers:
		if center in skip:continue
		for radial:int in 8:
			var ray:=Vector2.from_angle(radial*TAU/8.)
			for dist:int in range(18,76,2):
				var at:=center+ray*dist
				for h:int in 8:
					var axis:=Vector2.from_angle(h*TAU/8.)
					if not stage._mount_legal(at,axis):continue
					for sign_value:int in [-1,1]:
						var desired:=axis.rotated(sign_value*PI*.65)
						var turn:=axis.rotated(sign_value*7.5*DT)
						if stage._mount_legal(at,turn):continue
						# Escape in some adjacent ground direction is possible.
						if stage._mount_legal(at+ray*3.,axis):
							return {"at":at,"axis":axis,"desired":desired,"center":center}
	return {}
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://mounted-obstacle-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await process_frame
	demo.set_process(false);demo.run.horse_owned=true;demo.run.minutes=720.
	var encounter={"seed":421,"terrain":"forest","approach":Vector2.RIGHT,"return_position":Vector2(416,480),"return_zoom":1,"state":Floor.new_state(),"regional_props_v6":true}
	demo._enter_wilderness(encounter,"entry");await process_frame
	var stage=demo.stage;stage.set_process(false);stage.set_physics_process(false)
	stage.enemies.clear();stage.mouse_in_window=false;stage.settings.godmode=false
	stage.hp=100;stage.stamina=100.;stage.phase=stage.Phase.FIGHT
	check(stage.player_mounted() and not stage.scenery_capsules.is_empty(),"Real forest arena has mounted actor and complex obstacles")
	var jam:=approach_case(stage)
	check(not jam.is_empty(),"Find legal constrained pivot at a real natural obstacle")
	if not jam.is_empty():
		print("MOUNT JAM ",jam)
		stage.player=jam.at;stage.horse_drive.reset(jam.axis)
		stage.impulse=Vector2.ZERO;stage.velocity=Vector2.ZERO
		var samples:Array=[]
		var legal:=true
		for i in 90:
			var start:=Time.get_ticks_usec()
			stage._knight(DT,jam.desired,false)
			samples.append(ms(start))
			legal=legal and stage._mount_legal(stage.player,stage.horse_drive.heading)
		print("MOUNT ESCAPE distance=",stage.player.distance_to(jam.at)," direction=",stage.horse_drive.heading.dot(jam.desired),"; CPU ",stats(samples))
		check(legal,"All maneuver samples retain actual mounted clearance")
		check(stage.player.distance_to(jam.at)>15. and stage.horse_drive.heading.dot(jam.desired)>.7,"Holding a blocked steering direction escapes instead of deadlocking")
	# Further independently generated obstacle-edge witnesses must not
	# turn the escape fix into a single hard-coded tree coordinate.
	if not baseline and not jam.is_empty():
		var seen:Array=[jam.center]
		var escapes:=0
		for i:int in 4:
			var other:=approach_case(stage,seen)
			if other.is_empty():break
			seen.append(other.center)
			stage.player=other.at
			stage.horse_drive.reset(other.axis)
			stage.velocity=Vector2.ZERO;stage.impulse=Vector2.ZERO
			var legal:=true
			for tick:int in 60:
				stage._knight(DT,other.desired,false)
				legal=legal and stage._mount_legal(stage.player,stage.horse_drive.heading)
			check(legal and (stage.player.distance_to(other.at)>10. or stage.horse_drive.heading.dot(other.desired)>.9),"Independent generated obstacle approach can safely escape or complete intended turn")
			escapes+=1
		check(escapes>=3,"Multiple real natural obstacle edges exercised")
	# Natural open approach strip; fixed enemy witnesses reproduce sustained
	# multi-target held polearm contacts without changing tangent/AI clocks.
	var origin:Vector2=stage.plan.entry
	var axis:Vector2=stage.plan.axis
	check(stage._mount_legal(origin,axis) and stage._clear_path(origin,origin+axis*260.,10.),"Natural arena has clear sustained charge path")
	var gear=stage.inventory
	gear.body.left_arm="shield";gear.body.right_arm="spear"
	stage.player=origin;stage.horse_drive.reset(axis);stage.impulse=Vector2.ZERO;stage.velocity=Vector2.ZERO
	stage.attack_held=true;stage.attack_queue=0.;stage.swing=0.;stage.dodge=0.;stage.direction=axis
	gear.set_condition("spear",1.,false)
	var foes:Array=[]
	for i in 12:
		var foe=stage.Devil.new();stage._configure_enemy(foe,"giant_rat")
		foe.hp=.08;foe.pos=origin+axis*(100.+i%4*32.)+axis.orthogonal()*float(i/4-1)*11.
		stage.enemies.append(foe);foes.append(foe)
	var hits:Array=[];var debris:Array=[];var cold_render:Array=[]
	var successful:=0
	for i in 85:
		var live:=foes.filter(func(e):return e.hp>0.).size()
		var start:=Time.get_ticks_usec()
		stage._knight(DT,axis,false)
		var duration:=ms(start)
		var left:=foes.filter(func(e):return e.hp>0.).size()
		if left<live:hits.append(duration);successful+=live-left
		start=Time.get_ticks_usec()
		stage.painting.advance(DT)
		debris.append(ms(start))
		if DisplayServer.get_name()!="headless":
			start=Time.get_ticks_usec()
			stage._process(0.);stage.painting.queue_redraw()
			await process_frame;await RenderingServer.frame_post_draw
			stage.lit.get_texture().get_image()
			cold_render.append(ms(start))
	print("CHARGE killed=",successful," hit CPU ",stats(hits) if not hits.is_empty() else "none"," debris CPU ",stats(debris),"; rendered ",stats(cold_render) if not cold_render.is_empty() else "headless")
	check(successful==12,"Real held charge passes through and kills all twelve registered enemy profiles")
	check(stage.charge_hits.size()<=12 and stage.horse_drive.actual_speed>0. and stage.painting.paving.remains.size()>0,"Multi-target contact retains momentum, bounded ledger, blood and gore")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("mounted-obstacle-charge.png"))
	exact_geometry(stage)
	if not baseline:exact_visuals(stage)
	print("Mounted obstacle/charge audit: ",checks," checks, ",failures," failures")
	quit(0 if baseline else failures)
