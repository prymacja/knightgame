extends SceneTree
const Party=preload("res://surface_party.gd")
const Population=preload("res://settlement_population.gd")
const Gear=preload("res://equipment_data.gd")
const Travel=preload("res://travel_view.gd")
const World=preload("res://world_view.gd")
const Village=preload("res://village_view.gd")
const Camp=preload("res://surface_camp.gd")
const Shadow=preload("res://actor_contact_shadow.gd")
var failures:=0
var checks:=0

func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok: failures+=1

func _initialize()->void: run.call_deferred()

func _party()->Array[Dictionary]:
	var pop:=Population.new()
	pop.rng.seed=177
	var records:Array[Dictionary]=[]
	var roles:=["knight","woman","elder","priest","monk","nun","knight","woman"]
	for i in roles.size():
		var role:String=roles[i]
		var look:Dictionary=pop._look_for(role)
		records.append({"id":"surface-test-%d"%i,"name":"Companion %d"%i,"role":role,"body":pop._body(role),"look":look,"combat":role=="knight","hp":100.,"price":40})
	return records

func _capture(name:String)->void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	var filename:=OS.get_temp_dir().path_join("party-"+name+".png")
	root.get_texture().get_image().save_png(filename)
	print("Actual surface party screenshot: ",filename)

# Independent reproduction of the original dungeon contact ellipse
# sampling, in world units. The surface layer must match its silhouette
# and one-quarter opacity after compositing the two overlapping inks.
func expected_alpha(at:Vector2i,size:float)->float:
	var x:float=float(at.x-Shadow.MASK_PIVOT.x)*2.
	var y:float=float(at.y-Shadow.MASK_PIVOT.y)*2.+1.
	var alpha:=0.
	for layer in [[1.25,.37],[1.,.62]]:
		var radius:=Vector2(1.,.34)*size*float(layer[0])
		var dy:=y/radius.y
		if absf(dy)>=1.:continue
		var width:=radius.x*sqrt(1.-dy*dy)
		var left:=roundf(-width/2.)*2.
		var right:=roundf(width/2.)*2.
		if x>=left and x<right:alpha=1.-(1.-alpha)*(1.-float(layer[1]))
	return alpha*.25

func audit_shadow()->void:
	for size in [Shadow.PLAYER_SIZE,Shadow.FOLLOWER_SIZE]:
		var image:=Shadow.mask(size)
		var opaque:=0
		var max_alpha:=0.
		var correct:=true
		var image_copy:=Image.create_empty(64,40,false,Image.FORMAT_RGBA8)
		var pigment:=Color("8b816d")
		image_copy.fill(pigment)
		var feet:=Vector2i(16,10)
		Shadow.stamp(image_copy,feet,size,2)
		for y in image.get_height():
			for x in image.get_width():
				var at:=Vector2i(x,y)
				var alpha:=image.get_pixelv(at).a
				correct=correct and absf(alpha-expected_alpha(at,size))<=1./255.
				if alpha>0.:opaque+=1
				max_alpha=maxf(max_alpha,alpha)
				var stamped:Vector2i=(feet-Shadow.MASK_PIVOT+at)*2
				var expected_color:=pigment.blend(Color(0,0,0,alpha))
				for dy in 2:
					for dx in 2:
						var actual:=image_copy.get_pixelv(stamped+Vector2i(dx,dy))
						correct=correct and absf(actual.r-expected_color.r)<=1./255. and absf(actual.g-expected_color.g)<=1./255. and absf(actual.b-expected_color.b)<=1./255.
		check(correct and absf(max_alpha-.25*(1.-(1.-.37)*(1.-.62)))<=1./255.,"Original dungeon contact geometry and quarter composite opacity, world radius "+str(size))
		check(opaque>0 and opaque<image.get_used_rect().get_area() and image.get_used_rect().size.x>image.get_used_rect().size.y*2 and Shadow.texture(size)==Shadow.texture(size),"Stepped nonrectangular native shadow and cached texture, world radius "+str(size))

func run()->void:
	audit_shadow()
	var roster:=_party()
	var model:=Party.new()
	var valid:=func(at:Vector2)->bool:return Rect2(0,0,1800,1800).has_point(at)
	var leader:=Vector2(650,650)
	model.set_party(roster,leader,Vector2.RIGHT,valid)
	check(model.actors.size()==8 and model.actors.all(func(actor):return not actor.pose.is_empty()),"All eight native follower poses available on first draw")
	var gaps:=true
	for i in model.actors.size():
		gaps=gaps and is_equal_approx(leader.distance_to(model.actors[i].position),Party.SPACING*(i+1))
	check(gaps,"Initial fixed-distance single-file positions")
	for step in 90:
		leader.x+=4.
		model.advance(leader,Vector2.RIGHT,1./60.,valid)
	for step in 15:
		leader.y+=4.
		model.advance(leader,Vector2.DOWN,1./60.,valid)
	check(Vector2(model.actors[0].position).is_equal_approx(leader-Vector2(0,48)) and Vector2(model.actors[1].position).is_equal_approx(Vector2(974,650)),"Spacing follows actual right-angle route rather than cutting corner")
	var before:Vector2=model.actors[0].position
	var cache:Dictionary=model.actors[0].cache
	model.set_party(roster.slice(0,7),leader,Vector2.DOWN,valid)
	check(model.actors.size()==7 and model.actors[0].position==before and is_same(cache,model.actors[0].cache),"Roster changes retain existing follower positions/poses")
	model.set_party(roster,leader,Vector2.DOWN,valid)
	model.advance(leader,Vector2.DOWN,1./60.,valid)
	check(model.actors.size()==8 and model.actors[0].position==before and not model.actors[0].walking,"Leader stop immediately stops chain without drift")
	model.advance(Vector2(1300,1300),Vector2.RIGHT,1./60.,valid)
	check(model.actors.all(func(a):return valid.call(a.position) and a.position.distance_to(Vector2(1300,1300))<=Party.HISTORY_LENGTH),"Scene jumps rebuild bounded valid formation")
	# Mounted reversal used to teleport the first follower between the
	# alternative clear targets. Audit an actual out-and-back route at
	# full travel pace, including the stopped catch-up afterwards.
	var mounted:=Party.new()
	mounted.lead_gap=preload("res://horse_drive.gd").FOLLOWER_LEAD
	var rider:=Vector2(650,900)
	mounted.set_party(roster,rider,Vector2.RIGHT,valid)
	var bounded:=true
	var walked:=false
	for leg in [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP,Vector2.ZERO]:
		for tick in 90 if leg!=Vector2.ZERO else 160:
			var prior_positions:=mounted.actors.map(func(a):return a.position)
			rider+=leg*8.
			mounted.advance(rider,leg if leg!=Vector2.ZERO else Vector2.UP,1./60.,valid)
			for i in mounted.actors.size():
				bounded=bounded and prior_positions[i].distance_to(mounted.actors[i].position)<=9.201 and valid.call(mounted.actors[i].position)
				walked=walked or (leg==Vector2.LEFT and mounted.actors[i].walking)
	check(bounded and walked,"Mounted full-speed reversal follows a bounded walking route instead of snapping")
	check(mounted.actors.all(func(a):return not a.walking and preload("res://horse_drive.gd").follower_clear(a.position,rider,Vector2.UP)),"Mounted followers settle outside the full mount after reversal")
	var empty:=Party.new()
	empty.set_party([],Vector2(350,350),Vector2.RIGHT,valid)
	empty.set_party(roster.slice(0,1),Vector2(600,600),Vector2.RIGHT,valid)
	check(empty.actors[0].position.distance_to(Vector2(600,600))==Party.SPACING,"First hire starts at current leader rather than obsolete empty-roster arrival")
	var deceased:=roster.duplicate(true)
	deceased[0].hp=0.
	model.set_party(deceased,Vector2(1300,1300),Vector2.RIGHT,valid)
	check(model.actors.size()==7 and model.actors.all(func(a):return a.record.id!=deceased[0].id),"Dead roster records never reappear on surface")
	check(model.history.size()<300 and model.last_build_count<=1 and model.actors.all(func(a):return a.cache.size()<=Party.CACHE_LIMIT),"Bounded trail and incremental pose cache")
	# Instantiate real surface controls with live inventory and their normal
	# production draw routines. No static mock images are used.
	var inventory:=Gear.new()
	var town:=Travel.new()
	town.expedition_mode=true
	town.configure("town",inventory,roster)
	root.add_child(town)
	town.set_process(false)
	check(town.followers.actors.size()==8 and town.inhabitants.actors.size()==35,"Town party is independent of existing population")
	await _capture("town")
	town.free()
	var village:=Village.new()
	village.expedition_mode=true
	village.configure("village",inventory,roster)
	root.add_child(village)
	village.set_process(false)
	check(village.followers.actors.size()==8 and village.inhabitants.actors.size()==20,"Village party is independent of existing population")
	var tavern:Array=village.landmarks.filter(func(site):return site.destination=="tavern")
	check(tavern.size()==1 and tavern[0].label=="Tavern","Village has functional Tavern marker")
	village.player=tavern[0].position+Vector2(0,8)
	check(village._nearest_landmark().destination=="tavern","Tavern reachable in ordinary interaction system")
	village.player=Village.entry_position(village.village_id)
	village._update_camera()
	village.followers.reset(village.player,Vector2.DOWN,village._valid_party_position)
	village.queue_redraw()
	await _capture("village")
	village.free()
	var world:=World.new()
	world.configure("world",inventory,roster)
	world.player=Vector2.INF
	root.add_child(world)
	world.set_process(false)
	check(world.followers.actors.size()==8 and world.followers.actors.all(func(a):return world._valid_party_position(a.position)),"World arrival produces eight valid party positions without scenery collision")
	var valid_step:=true
	for frame in 60:
		world.player=world.region.travel(world.player,Vector2.RIGHT,world.WALK_SPEED,1./60.)
		world._advance_party(1./60.)
		valid_step=valid_step and world.followers.actors.all(func(a):return world._valid_party_position(a.position))
	check(valid_step,"Followers traverse actual world path without crossing the map edge")
	world._update_camera()
	await _capture("world")
	world.free()
	var camp:=Camp.new()
	camp.configure(inventory,577,1320.,roster)
	root.add_child(camp)
	camp.surface_pose_amount=1.
	camp.scene_visible=true
	camp.scene_art.update(camp.render_native_frame(0.))
	camp.queue_redraw()
	check(camp.party_layers.size()==8 and camp.party_layers.all(func(a):return a.image.get_used_rect().has_area()),"Camp paints all eight seated followers with native art")
	check(camp.party_layers.all(func(a):return Rect2i(Vector2i.ZERO,Camp.NATIVE*2).encloses(Rect2i(a.at,a.image.get_size()))),"Every seated camp follower silhouette fits native frame")
	var camp_cache:Image=camp.cached_base_scene
	for i in 12: camp.render_native_frame(float(i)*.08)
	check(camp.cached_base_scene==camp_cache,"Camp base and static follower poses stay cached while flame animates")
	# Wait until actual menu transition completes.
	var stop:=Time.get_ticks_msec()+4000
	while camp.transitioning and Time.get_ticks_msec()<stop: await process_frame
	check(not camp.transitioning and camp.menu.visible,"Real field camp transition and menu")
	await _capture("camp")
	camp.free()
	print("Surface party audit ",checks," checks, ",failures," failures")
	quit(failures)
