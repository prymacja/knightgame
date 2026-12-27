extends SceneTree

const Pop=preload("res://settlement_population.gd")
const Animals=preload("res://settlement_animals.gd")
const Drive=preload("res://horse_drive.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(what)

func _initialize()->void:run.call_deferred()

func resident(role:String,at:Vector2)->Dictionary:
	return {"role":role,"body":"male","position":at,"target":at,"home":at,"heading":0,"wait":1.,"phase":0.,"walking":false,"at_ease":false,"speed":60.,"cache":{},"pose":{}}

# Mounted inhabitants are actual longitudinal capsules, not the broad
# radius used to cheaply reject potential crowd contacts.
func contact_radius(pop:Pop,a:Dictionary)->float:
	return Drive.SETTLEMENT_BODY_RADIUS if pop._mounted(a) else pop._radius(a)

func no_overlaps(pop:Pop,player:Vector2)->bool:
	var player_axis:Vector2=(pop.player_contact_axis/Pop.COLLISION_ASPECT).normalized()*Drive.SETTLEMENT_HALF_LENGTH
	for i in pop.actors.size():
		var a:Dictionary=pop.actors[i]
		var axis_a:=pop._resident_axis(a)
		if pop._mounted(a):
			if pop.mounted_path_clear.is_valid() and not pop.mounted_path_clear.call(a.position,a.position,true,Vector2.from_angle(float(a.heading)*TAU/8.)):return false
		elif pop._blocked(a.position):return false
		if Animals.gap(a.position,axis_a,player,player_axis)<pop.player_contact_radius+contact_radius(pop,a)-.001:return false
		for k in range(i+1,pop.actors.size()):
			var b:Dictionary=pop.actors[k]
			if Animals.gap(a.position,axis_a,b.position,pop._resident_axis(b))<contact_radius(pop,a)+contact_radius(pop,b)-.001:return false
		for animal:Dictionary in pop.ambient.actors:
			if Animals.gap(a.position,axis_a,animal.position,Animals.long_axis(animal))<contact_radius(pop,a)+Animals.radius(animal)-.001:return false
	if not pop.ambient.clear_step(player,player,pop.player_contact_radius,player_axis):return false
	return true

func audit_geometry()->void:
	var pop:=Pop.new()
	pop.area=Rect2(0,0,400,200)
	pop.actors.assign([resident("man",Vector2(125,100)),resident("woman",Vector2(148,100)),resident("elder",Vector2(171,100))])
	var from:=Vector2(100,100)
	var target:=from+Vector2(60,0)
	var after:=pop.move_player(from,target)
	check(after.is_equal_approx(target),"Long-frame walking pushes a three-person chain without stopping")
	check(no_overlaps(pop,after),"Chain push separates all elliptical feet and player")
	check(pop.actors[0].position.x>175. and pop.actors[1].position.x>198. and pop.actors[2].position.x>218.,"Every person in a crowd is moved through contact")
	check(pop.actors.all(func(a):return a.pushed_for>0. and not a.at_ease and pop._pose_key(a).z==1),"Pushed people play locomotion rather than snapping static")
	# A narrow cul-de-sac is deliberately too narrow to slip through.
	pop.area=Rect2(50,97,151,6)
	pop.actors.assign([resident("man",Vector2(200,100))])
	from=Vector2(170,100)
	after=pop.move_player(from,Vector2(198,100))
	check(after.x<180. and no_overlaps(pop,after),"Pinned resident stops player without clipping or leaving bounds")
	check(pop.move_player(after,Vector2(155,100)).is_equal_approx(Vector2(155,100)),"Knight can retreat from blocked resident without becoming trapped")
	# A wall on the pushing side prevents a person entering scenery.
	pop.area=Rect2(0,0,400,200)
	pop.obstacles.assign([Rect2(200,0,20,200)])
	pop.actors.assign([resident("man",Vector2(199,100))])
	after=pop.move_player(Vector2(160,100),Vector2(198,142))
	check(no_overlaps(pop,after) and not pop._blocked(pop.actors[0].position),"Diagonal movement slides around obstacle-pinned person safely")
	check(after.y>130.,"Pinned resident does not block movement around its side")
	# Debug placement on an existing person can be escaped rather than locking.
	pop.obstacles.clear()
	pop.actors.assign([resident("woman",Vector2(120,100))])
	after=pop.move_player(Vector2(120,100),Vector2(80,100))
	check(after.is_equal_approx(Vector2(80,100)) and no_overlaps(pop,after),"An initially overlapping player can retreat")
	# The same ellipses constrain autonomous motion towards the knight.
	pop.actors.assign([resident("man",Vector2(148,100))])
	var actor:Dictionary=pop.actors[0]
	actor.target=Vector2(100,100);actor.walking=true
	for i in 30:pop._update_actor(actor,1./60.,Vector2(100,100))
	check(pop._gap(actor.position,Vector2(100,100))>=Pop.PLAYER_RADIUS+Pop.RESIDENT_RADIUS-.001,"Wandering resident respects stationary knight hitbox")
	check(not actor.walking,"Resident stops or replans when obstructed instead of walking through player")

# Verify the foot shape is not the full tall sprite rectangle: a knight
	# walking past an inhabitant's head without meeting feet must not shove.
	pop.actors.assign([resident("man",Vector2(120,100))])
	after=pop.move_player(Vector2(90,80),Vector2(160,80))
	check(after.is_equal_approx(Vector2(160,80)) and pop.actors[0].position==Vector2(120,100),"Projected feet permit passing close to a tall sprite without false contact")
	# A rider remains solid but cannot be shoved like a pedestrian.
	# Its two long-axis endpoints stay outside the walking footprint.
	var mount:=resident("knight",Vector2(180,100))
	mount.mounted=true;mount.heading=0
	pop.actors.assign([mount])
	after=pop.move_player(Vector2(100,100),Vector2(180,100))
	check(after.x<123. and mount.position==Vector2(180,100) and no_overlaps(pop,after),"Mounted resident stops physical contact without being displaced")
	check(pop.move_player(after,Vector2(95,100)).is_equal_approx(Vector2(95,100)),"Knight can retreat from a mounted resident")
	# Repeated random movement through a crowded patch, including long
	# sampled frames, cannot penetrate another ellipse or create runaway pushes.
	pop.area=Rect2(50,50,350,240)
	pop.actors.clear()
	for row in 4:
		for column in 4:pop.actors.append(resident("elder" if (row+column)%3==0 else "man",Vector2(160+30*column,100+21*row)))
	var rng:=RandomNumberGenerator.new();rng.seed=997218
	var point:=Vector2(100,100)
	var valid:=true
	for i in 200:
		var step:=Vector2.from_angle(rng.randf_range(0.,TAU))*rng.randf_range(2.,40.)
		var candidate:Vector2=(point+step).clamp(Vector2(51,51),Vector2(399,289))
		var old:Vector2=point
		point=pop.move_player(point,candidate)
		valid=valid and no_overlaps(pop,point) and point.distance_to(old)<=candidate.distance_to(old)+.01
	check(valid,"Crowd stress audit: 200 varied movement steps preserve all contacts and movement bounds")

func press(key:int,down:bool)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=key as Key;event.pressed=down
	Input.parse_input_event(event)

func find_lane(pop:Pop,index:int)->Vector2:
	for y in range(ceili(pop.area.position.y+20),floori(pop.area.end.y-20),20):
		for x in range(ceili(pop.area.position.x+20),floori(pop.area.end.x-145),20):
			var start:=Vector2(x,y)
			var clear:=true
			for step in range(0,126,5):
				var at:=start+Vector2(step,0)
				if pop._blocked(at) or not pop.ambient.clear_step(at,at,48.):clear=false;break
				for n in pop.actors.size():
					var other:Dictionary=pop.actors[n]
					if n!=index and Animals.gap(other.position,pop._resident_axis(other),at,Vector2.ZERO)<contact_radius(pop,other)+29.:clear=false;break
				if not clear:break
			if clear:return start
	return Vector2.INF

func capture(path:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	var file:=OS.get_temp_dir().path_join(path)
	root.get_texture().get_image().save_png(file)
	print("Actual contact screenshot: ",file)

func audit_stage(stage,label:String)->void:
	stage.set_process(false)
	var pop:Pop=stage.inhabitants
	check(pop!=null and pop.actors.size()>0,label+" actual settlement owns inhabitants")
	# Choose an actual pedestrian, not a random mounted male. Keep the
	# original pushable contact requirement and leave riders/dogs in view.
	var index:int=pop.actors.find_custom(func(a):return a.role=="man" and not a.get("mounted",false))
	if index<0:index=pop.actors.find_custom(func(a):return a.body=="male" and a.role not in ["leper","knight"] and not a.get("mounted",false))
	if index<0:check(false,label+" no eligible on-foot contact witness");return
	var start:=find_lane(pop,index)
	check(start.is_finite(),label+" open lane for actual walking test")
	if not start.is_finite():return
	var actor:Dictionary=pop.actors[index]
	stage.player=start
	actor.position=start+Vector2(40,0)
	for other:Dictionary in pop.actors:
		other.target=other.position;other.wait=100.;other.walking=false;other.at_ease=false
	var original:Vector2=actor.position
	var before_inventory:=Store.export_inventory(stage.inventory).duplicate(true)
	stage.queue_redraw()
	await capture("settlement-push-"+label+"-before.png")
	press(KEY_D,true)
	check(stage._motion().x>.9,label+" actual configured walking input registered")
	var max_move:=0.
	var valid:=true
	for i in 24:
		var before:Vector2=actor.position
		stage._process(1./60.)
		valid=valid and no_overlaps(pop,stage.player)
		max_move=maxf(max_move,before.distance_to(actor.position))
	press(KEY_D,false)
	check(stage.player.x-start.x>80. and actor.position.x-original.x>55.,label+" knight walks into and pushes actual resident")
	check(valid and max_move<=8.,label+" all residents maintain collision separation and bounded movement each frame")
	check(actor.pushed_for>0. and pop._pose_key(actor).z==1,label+" person uses walking pose in contact")
	check(Store.export_inventory(stage.inventory)==before_inventory,label+" physical contact never modifies inventory or health")
	stage.queue_redraw()
	await capture("settlement-push-"+label+"-after.png")
	var freed:Vector2=stage.player
	press(KEY_A,true)
	for i in 8:stage._process(1./60.)
	press(KEY_A,false)
	check(stage.player.x<freed.x-20.,label+" knight can walk away from contact")
	check(actor.wait<.4,label+" shoved resident resumes its ordinary wander timer")

func run()->void:
	audit_geometry()
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://settlement-contact-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo.set_process(false)
	await audit_stage(demo.stage,"town")
	demo._open_surface("village")
	await process_frame
	await audit_stage(demo.stage,"village")
	demo._open_surface("world")
	await process_frame
	check(demo.stage.inhabitants==null,"Overland world map never gains resident collisions")
	print("Settlement contact audit ",checks," checks; failures ",failures)
	quit(failures)