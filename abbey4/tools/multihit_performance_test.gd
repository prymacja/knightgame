extends SceneTree

const Cut=preload("res://blade.gd")
var checks:=0
var failures:=0
var graphical:=false

func _initialize()->void:
	graphical=DisplayServer.get_name()!="headless"
	run.call_deferred()

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func ms(start:int)->float:
	return float(Time.get_ticks_usec()-start)/1000.

func frame_cost(game)->float:
	var start:=Time.get_ticks_usec()
	game._process(0.)
	await process_frame
	if graphical:
		await RenderingServer.frame_post_draw
		# A fixed readback fences real GPU execution in both comparisons.
		game.lit.get_texture().get_image()
	return ms(start)

func prep(game,item:String,charged:bool=false,clear_enemies:=true)->void:
	game.player=Vector2(806,328)
	game.direction=Vector2.RIGHT
	game.hold_direction=game.direction
	game.velocity=Vector2.ZERO
	game.impulse=Vector2.ZERO
	game.hp=100
	game.dodge=0.
	game.dodge_queue=0.
	game.broken=0.
	game.stamina=100.
	game.invulnerable=0.
	game.swing=0.
	game.mace_hit_cooldown=0.
	game.swing_id+=1
	game.strike_condition_id=-1
	game.attack_linger_frames_left=0
	game.attack_pose_hold=false
	game.attack_queue=0.
	game.attack_held=false
	game.tap_left=0.
	game.released_after_tap=false
	game.queued_stab=false
	game.swing_alt=charged
	game.slash_index=0
	if clear_enemies: game.enemies.clear()
	game.inventory.body.right_arm=item
	game.inventory.body.left_arm="shield"
	game.inventory.set_condition(item,1.,false)
	game.inventory.set_condition("shield",1.,false)
	game.painting.touched.clear()
	game.painting.inner_touched.clear()
	game.painting.clear_head_contacts()
	game.painting.sword_touched.clear()
	game.painting.traced_id=-1
	game.painting.sword_motion=null

func pose_for(game,weapon:String,center:Vector2,count:int,lethal:bool)->void:
	prep(game,weapon)
	game.cut=Cut.attack_cut(weapon,false,0)
	game.swing_duration=Cut.attack_duration(weapon,false)
	game.swing=Cut.release_time(weapon)*.64
	game.attack_pose_hold=true
	game.strike_condition_id=game.swing_id
	game.strike_condition_weapon=weapon
	game.strike_condition_factor=game.inventory.weapon_multiplier(weapon)
	game.painting.chunks.clear()
	game.painting.sparks.clear()
	game.painting.paving.remains.clear()
	game.painting.paving.queue_redraw()
	for i in count:
		var d=game.Devil.new()
		d.hp=.2 if lethal else 8.
		d.max_hp=8.;d.radius=13.
		d.pos=center+Vector2(float(i%4-2)*2.,float(floori(float(i)/4.)-1)*2.)
		game.enemies.append(d)
func stats(values:Array)->String:
	values.sort()
	return "p50 %.3f/p95 %.3f/max %.3f"%[values[values.size()/2],values[mini(values.size()-1,ceili(values.size()*.95)-1)],values[-1]]
# Original dictionary insertion/rank scan, kept independent of the
# production rank-sort. Compare exact contact position, not merely hit count.
func legacy_contacts(game)->Dictionary:
	var scene=game.painting
	var contacts:Dictionary={}
	var width:int=scene.knight.spark.get_width()
	if scene.sword_motion!=null and scene.sword_motion_id==game.swing_id and scene.sword_motion_is_mace:
		var ranks:PackedByteArray=scene.sword_motion.get_data()
		for index:int in scene.knight.tip_motion_cells:
			contacts[Vector2i(index%width,index/width)]=ranks[index]-1
	for cell:Vector2i in scene.knight.mace_samples:
		var p:=Vector2i(width-1-cell.x,cell.y) if scene.knight.mirror else cell
		if not contacts.has(p):contacts[p]=256+int(scene.knight.mace_samples[cell])
	if game._strike_weapon()=="spear" and game.swing_alt and game.cut!=Cut.THRUST:
		var old:=contacts.duplicate()
		var size:Vector2i=scene.knight.spark.get_size()
		for q:Vector2i in old:
			for delta in [Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1)]:
				var p:Vector2i=q+delta
				if p.x<0 or p.y<0 or p.x>=size.x or p.y>=size.y:continue
				if not contacts.has(p) or int(old[q])<int(contacts[p]):contacts[p]=old[q]
	return contacts

func legacy_head(game,contacts:Dictionary)->Dictionary:
	var scene=game.painting
	var box:=Rect2(scene.trace_top,Vector2(scene.knight.spark.get_size())*2.)
	var results:Dictionary={}
	for enemy in scene.enemy_poses:
		var data:Array=scene.enemy_poses[enemy]
		var overlap:=box.intersection(data[0])
		if not overlap.has_area():continue
		var first:=Vector2i(((overlap.position-scene.trace_top)*.5).floor())
		var last:=Vector2i(((overlap.end-scene.trace_top)*.5).ceil())
		var bits:BitMap=scene._mask(data[1])
		var inv:Transform2D=data[2]
		var region:Rect2=data[3]
		var rank:=2147483647
		var point:=Vector2.ZERO
		for p:Vector2i in contacts:
			var order:int=contacts[p]
			if order>=rank or p.x<first.x or p.y<first.y or p.x>=last.x or p.y>=last.y:continue
			var pixel:Vector2=scene.trace_top+Vector2(p)*2.+Vector2.ONE
			var local:Vector2=inv*pixel-data[4]+region.position
			if region.has_point(local) and bits.get_bitv(Vector2i(local)):
				rank=order
				point=pixel
		if rank!=2147483647: results[enemy]=[rank,point]
	return results

# Independently expand the original pigment + fresh-motion support by a
# Euclidean disk; never read the production grown BitMap. The old exact
# sample (including the original spear cross margin) remains authoritative.
# For near misses, find the earliest original neighbouring sample, breaking
# equal ranks by the first native enemy texel in row-major order.
func expanded_head(game,contacts:Dictionary,exact:Dictionary)->Dictionary:
	var scene=game.painting
	var expanded:=exact.duplicate()
	var size:Vector2i=scene.knight.spark.get_size()
	var native:=Rect2i(Vector2i.ZERO,size)
	var radius:=3 if game._strike_weapon()=="spear" and game.swing_alt and game.cut!=Cut.THRUST else 2
	var offsets:Array[Vector2i]=[]
	for y in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			if x*x+y*y<=radius*radius:offsets.append(Vector2i(x,y))
	var occupied:Dictionary={}
	var image:Image=scene.knight.spark
	var bytes:=image.get_data()
	var used:=image.get_used_rect()
	for y in range(used.position.y,used.end.y):
		for x in range(used.position.x,used.end.x):
			if bytes[(y*size.x+x)*4+3]>=34:occupied[Vector2i(x,y)]=true
	if scene.sword_motion!=null and scene.sword_motion_id==game.swing_id and scene.sword_motion_is_mace:
		for index:int in scene.knight.tip_motion_cells:occupied[Vector2i(index%size.x,index/size.x)]=true
	var support:Dictionary={}
	for p:Vector2i in occupied:
		for offset:Vector2i in offsets:
			var q:=p+offset
			if native.has_point(q):support[q]=true
	var ranks:Dictionary={}
	for p:Vector2i in contacts:
		var rank:int=contacts[p]
		for offset:Vector2i in offsets:
			var q:=p+offset
			if support.has(q) and rank<int(ranks.get(q,2147483647)):ranks[q]=rank
	for enemy in scene.enemy_poses:
		if exact.has(enemy):continue
		var data:Array=scene.enemy_poses[enemy]
		var box:=Rect2(scene.trace_top,Vector2(size)*2.)
		var overlap:=box.intersection(data[0])
		if not overlap.has_area():continue
		var first:=Vector2i(((overlap.position-scene.trace_top)*.5).floor())
		var last:=Vector2i(((overlap.end-scene.trace_top)*.5).ceil())
		var bits:BitMap=scene._mask(data[1])
		var inv:Transform2D=data[2]
		var region:Rect2=data[3]
		var rank:=2147483647
		var point:=Vector2.ZERO
		for y in range(first.y,last.y):
			for x in range(first.x,last.x):
				var q:=Vector2i(x,y)
				var candidate:int=ranks.get(q,2147483647)
				if candidate>=rank:continue
				var pixel:Vector2=scene.trace_top+Vector2(q)*2.+Vector2.ONE
				var sample:Vector2=inv*pixel-data[4]+region.position
				if region.has_point(sample) and bits.get_bitv(Vector2i(sample)):
					rank=candidate;point=pixel
		if rank!=2147483647:expanded[enemy]=[rank,point]
	return expanded

func head_ledger(game)->Dictionary:
	var scene=game.painting
	var actual:Dictionary={}
	for d in scene.head_touched:
		if scene.head_touched[d].x!=game.swing_id:continue
		actual[d]=[posmod(scene.head_touched[d].y,1024),scene.contact_points[d]]
	return actual

func exact_heads(game,center:Vector2)->void:
	var scene=game.painting
	var total:=0
	var added:=0
	for weapon in ["halberd","battle_axe","mace","spear"]:
		for heading in 8:
			for left in [false,true]:
				for frame in [4,7,9,12]:
					pose_for(game,weapon,center,12,false)
					if weapon=="spear":
						game.swing_alt=true
						game.cut=Cut.attack_cut(weapon,true,0)
					game.player=center
					game.direction=Vector2.from_angle(heading*TAU/8.)
					game.hold_direction=game.direction
					game.inventory.body.left_arm=weapon if left else "shield"
					game.inventory.body.right_arm="shield" if left else weapon
					var phase:float=(float(frame)+.31)/14.
					var low:=0. if phase<.705 else .36
					var high:=.36 if phase<.705 else 1.
					for j in 20:
						var mid:=(low+high)*.5
						var f:=lerpf(.286,.705,smoothstep(0.,.36,mid)) if phase<.705 else lerpf(.705,.999,smoothstep(.36,1.,mid))
						if f<phase:low=mid
						else:high=mid
					game.swing=Cut.release_time(weapon)*(1.-(low+high)*.5)
					game.attack_pose_hold=false
					game.inventory.set_condition(weapon,.35 if frame%2 else 1.,false)
					for i in 12:
						game.enemies[i].pos=center+Vector2.from_angle(i*TAU/12.+heading*TAU/8.)*(32.+(i%3)*26.)
					scene.contact_margin_enabled=false
					scene.trace_headless()
					var contacts:=legacy_contacts(game)
					var expected:=legacy_head(game,contacts)
					total+=expected.size()
					check(head_ledger(game)==expected and scene.touched.size()==expected.size() and scene.inner_touched.size()==expected.size(),"Native rank/tie/point/zone mismatch %s/%s/%s/%s"%[weapon,heading,left,frame])
					var expanded:=expanded_head(game,contacts,expected)
					added+=expanded.size()-expected.size()
					# Use precisely the same frozen sprite/interval for the additional
					# live collision pass; don't advance animation or discard steel.
					scene.touched.clear();scene.inner_touched.clear();scene.clear_head_contacts()
					scene.contact_margin_enabled=true
					scene._trace_trail()
					check(head_ledger(game)==expanded and scene.touched.size()==expanded.size() and scene.inner_touched.size()==expanded.size(),"Expanded rank/tie/point/zone mismatch %s/%s/%s/%s"%[weapon,heading,left,frame])
	check(total>100,"Paired head oracle must contain actual hits")
	check(added>20,"Expanded head oracle actually contains formerly missed targets")
	print("Exact contact oracle: ",total," overlapping hit ledgers; ",added," independent extra margin contacts.")

func exact_resolver(game)->void:
	var dice:=RandomNumberGenerator.new()
	dice.seed=91967
	var cells:Dictionary={}
	var clear:=0
	var failures_before:=failures
	for i in 4096:
		var goal:=Vector2(dice.randf_range(game.dungeon_bounds.position.x-32.,game.dungeon_bounds.end.x+32.),dice.randf_range(game.dungeon_bounds.position.y-32.,game.dungeon_bounds.end.y+32.))
		if i<2048 and not game.prop_collision.is_empty():
			var prop:Rect2=game.prop_collision[i%game.prop_collision.size()]
			if game.is_wilderness() and not game.scenery_bounds.is_empty():prop=game.scenery_bounds[i%game.scenery_bounds.size()]
			goal=prop.get_center()+Vector2(dice.randf_range(-32.,32.),dice.randf_range(-32.,32.))
		var expected:Vector2=game._resolve(goal,2.)
		if expected==goal:clear+=1
		var actual:Vector2=game.resolve_debris(goal,cells) if game.has_method("resolve_debris") else expected
		if actual!=expected:failures+=1
	check(clear>64 and clear<4000 and failures==failures_before,"Exact debris resolution across 4096 inside/edge/prop/void points")
	print("Paired debris oracle: ",clear," free outcomes, ",4096-clear," collision outcomes.")

func capture_fixture(game,base:Vector2,chosen:Vector2)->void:
	var output:=OS.get_environment("MULTIHIT_CAPTURE")
	if output.is_empty() or not graphical:return
	DirAccess.make_dir_recursive_absolute(output)
	seed(999)
	pose_for(game,"halberd",chosen,12,false)
	game.player=base
	game.clock=17.
	game.camp_visual_clock=17.
	game.expedition.run.minutes=720.
	game.inventory.add_to_backpack("lantern")
	game.inventory.move("lantern","accessories")
	game.inventory.set_condition("lantern",1.,false)
	if not game.inventory.is_lit("lantern"):game.inventory.toggle_lantern(false)
	check(game.inventory.has_torch_equipped(),"Actual capture carries a working light source")
	game.painting.trace_headless()
	game._sweep()
	# Seeded bleed and bone fragments retain exact pigment and motion; use
	# a deterministic fragment fixture alongside the real nonlethal hit.
	var d=game.Devil.new()
	d.pos=chosen
	game.painting.spill_bones(d,Vector2.RIGHT)
	for frame in 15:game.painting.advance(1./60.)
	for i in 3:await frame_cost(game)
	for pair:Array in [["pigment",game.world_buffer],["material",game.surface_buffer],["lit",game.lit]]:
		pair[1].get_texture().get_image().save_png(output.path_join(pair[0]+".png"))
	root.get_texture().get_image().save_png(output.path_join("actual.png"))

func run()->void:
	if graphical:DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://multihit-probe-"+str(Time.get_ticks_usec())
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(4)
	await process_frame
	var game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	demo.set_process(false)
	game.phase=game.Phase.FIGHT
	game.exploration=true
	game.mouse_in_window=false
	game.settings.attack_speed=1.
	game.crt=false
	game.enemies.clear()
	game.actor_by_id.clear()
	game.enemy_source_by_id.clear()
	game.floor_state.spawned_enemies.clear()
	var chosen:=Vector2.INF
	var base:=Vector2.INF
	var weapon:="halberd"
	for room:Vector2 in game.plan.rooms:
		for radius in [42.,50.,58.,66.,74.,82.,90.,98.,106.,114.]:
			for side in range(-4,5):
				var center:Vector2=room+Vector2.from_angle(side*PI/12.)*radius
				if not game._clear_path(room,center) or game._resolve(center,20.).distance_squared_to(center)>.001:continue
				pose_for(game,weapon,center,12,false)
				game.player=room
				game.painting.trace_headless()
				if game.enemies.all(func(d):return game.painting.touched.get(d,-1)==game.swing_id and game._clear_path(room,d.pos)):
					chosen=center
					base=room
					break
			if chosen.is_finite():break
		if chosen.is_finite():break
	check(chosen.is_finite(),"No dense real dungeon pack")
	print("Chosen ",base," -> ",chosen," walls ",game.walls.size()," props ",game.prop_collision.size())
	if not chosen.is_finite():quit(1);return
	if not "--timings" in OS.get_cmdline_user_args():
		exact_heads(game,base)
		exact_resolver(game)
	await capture_fixture(game,base,chosen)
	var timings:Dictionary={"trace":[],"sweep":[],"particles_first":[],"particles_worst":[],"particles_total":[],"checkpoint":[],"render":[],"impact_render":[]}
	for i in range(-2,10 if not graphical else 5):
		seed(87+i)
		pose_for(game,weapon,chosen,12,true)
		# A historical marker must survive a mass demon defeat without
		# creating any new blood, corpse fragments or persisted smoke.
		var old_mark:Dictionary={"rect":Rect2(base-Vector2(4,4),Vector2(2,2)),"color":Color("452622"),"decorative":true}
		game.painting.paving.remains.append(old_mark)
		game.player=base
		game.actor_by_id.clear();game.enemy_source_by_id.clear();game.floor_state.corpses.clear()
		# Register real actor IDs so every physical kill takes the actual loot path.
		for index in game.enemies.size():
			var d=game.enemies[index]
			var id:="probe_"+str(index)
			game.actor_by_id[id]=d
			game.enemy_source_by_id[id]={"id":id,"sprite":"penitent","kind":"demon","position":d.pos}
		if graphical:
			game.swing=0.
			game.attack_pose_hold=false
			await frame_cost(game)
			game.swing=Cut.release_time(weapon)*.64
			game.attack_pose_hold=true
		var start:=Time.get_ticks_usec()
		game.painting.trace_headless()
		var t:=ms(start)
		start=Time.get_ticks_usec()
		game._sweep()
		var sw:=ms(start)
		var first_render:=await frame_cost(game) if graphical else 0.
		check(game.enemies.all(func(d):return d.hp<=0.),"All 12 halberd targets were not killed")
		check(game.floor_state.corpses.is_empty(),"Demons incorrectly left lootable corpses")
		start=Time.get_ticks_usec()
		var worst:=0.
		var first:=0.
		var total:=0.
		for frame in 45:
			var began:=Time.get_ticks_usec()
			game.painting.advance(1./60.)
			var pt:=ms(began)
			if frame==0:first=pt
			worst=maxf(worst,pt)
			total+=pt
		var render:=0.
		if graphical:render=await frame_cost(game)
		start=Time.get_ticks_usec()
		check(demo.checkpoint(),"Real checkpoint failed")
		var cp:=ms(start)
		var saved:Dictionary=demo.store.load_slot(demo.run.slot)
		var saved_floor:Dictionary=saved.get("floors",{}).get(game.depth,{})
		var saved_actors:Dictionary=saved_floor.get("enemies",{})
		var saved_marks:Array=saved_floor.get("marks",[])
		var all_dead:=true
		for id in game.actor_by_id:
			all_dead=all_dead and float(saved_actors.get(id,{}).get("hp",1.))<=0.
		check(not saved.is_empty() and all_dead and saved_marks==[old_mark] and saved_marks==game.floor_state.marks,"Reload retains killed demons and prior stain exactly, with no new demon blood")
		if i>=0:
			timings.trace.append(t);timings.sweep.append(sw);timings.particles_first.append(first);timings.particles_worst.append(worst);timings.particles_total.append(total);timings.checkpoint.append(cp);timings.render.append(render);timings.impact_render.append(first_render)
	for k in timings:print("DUNGEON halberd lethal 12 ",k," ",stats(timings[k]))
	if not "--timings" in OS.get_cmdline_user_args():
		var land=load("res://expedition/wilderness_layout.gd")
		demo._enter_wilderness({"seed":42,"terrain":"forest","approach":Vector2.RIGHT,"return_position":Vector2(640,320),"return_zoom":1,"state":land.state(),"outdoor_props_v3":true,"outdoor_props_v4":true}, "entry")
		await process_frame
		var wild=demo.stage
		wild.set_process(false);wild.set_physics_process(false)
		check(not wild.scenery_bounds.is_empty(),"Wilderness oracle includes real scenery bounds")
		exact_resolver(wild)
	print("Multi hit probe checks ",checks," failures ",failures)
	quit(failures)
