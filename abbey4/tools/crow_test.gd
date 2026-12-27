extends SceneTree
# Original directional bird geometry and real campaign/Studio/Test routes.
const Kind=preload("res://enemy_kind.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
const Idle=preload("res://ambient_idle.gd")
const Flight=preload("res://crow_flight.gd")
const Pool=preload("res://expedition/wildlife_pool.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
const Solar=preload("res://expedition/snake_solar_shadow.gd")
const SpawnCell=preload("res://enemy_spawn_cell.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await frames()
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))==OK,"Actual visible "+name)
func encounter(seed_value:int,terrain:String,crows:bool)->Dictionary:
	return {"seed":seed_value,"terrain":terrain,"approach":Vector2.RIGHT,"return_position":Vector2(812,512),"return_zoom":1,"regional_encounter_v5":true,"regional_props_v6":true,"wide_arena_v7":true,"ambient_wildlife_v8":true,"ambient_crows_v10":crows,"serpent_groups_v9":true,"regional_theme":"bear" if terrain!="plains" else "wolves","difficulty":"strong" if terrain!="plains" else "medium","wildlife_pool_v2":true,"wildlife_coats_v3":true,"outdoor_hives_v1":true,"state":Land.state()}
func button(test,label:String)->Button:
	for b:Button in test.test_return_buttons:
		if b.text==label:return b
	return null
func raven_samples(stage,actor)->Dictionary:
	var material:Image=stage.surface_buffer.get_texture().get_image()
	var ink:Image=stage.world_buffer.get_texture().get_image()
	var lit:Image=stage.lit.get_texture().get_image()
	var tag:float=stage.actor_tag(actor)
	var bounds:Rect2=stage.painting.enemy_poses[actor][0]
	var at:=Rect2i(Vector2i(((bounds.position+stage.painting.position)*.5).floor()),Vector2i((bounds.size*.5).ceil())).intersection(Rect2i(Vector2i.ZERO,material.get_size()))
	var pigment:=PackedColorArray()
	var luma:=0.
	var raw:=0.
	var lit_colors:Dictionary={}
	for y in range(at.position.y,at.end.y):
		for x in range(at.position.x,at.end.x):
			if absf(material.get_pixel(x,y).b-tag)>1./255.:continue
			var color:=ink.get_pixel(x,y)
			var light_color:=lit.get_pixel(x,y)
			pigment.append(color);raw+=color.get_luminance()
			luma+=light_color.get_luminance();lit_colors[light_color.to_rgba32()]=true
	return {"count":pigment.size(),"pigment":pigment,"raw_mean":raw/maxi(1,pigment.size()),"lit_mean":luma/maxi(1,pigment.size()),"lit_colors":lit_colors.size()}

func connected(cell:Image)->bool:
	var occupied:Dictionary={}
	var used:=cell.get_used_rect()
	for y in range(used.position.y,used.end.y):
		for x in range(used.position.x,used.end.x):
			if cell.get_pixel(x,y).a>0.:occupied[Vector2i(x,y)]=true
	if occupied.is_empty():return false
	var first:Vector2i=occupied.keys()[0]
	var todo:Array[Vector2i]=[first]
	occupied.erase(first)
	while not todo.is_empty():
		var p:Vector2i=todo.pop_back()
		for y in range(-1,2):
			for x in range(-1,2):
				var q:=p+Vector2i(x,y)
				if occupied.erase(q):todo.append(q)
	return occupied.is_empty()

func profile_column(cell:Image,x:int)->Array[int]:
	var rows:Array[int]=[]
	for y in cell.get_height():
		if cell.get_pixel(x,y).a>0.:rows.append(y)
	return rows

func run()->void:
	check(Kind.passive("crow") and Kind.wildlife("crow") and Kind.natural_animal("crow") and "crow" in Kind.spawn_ids() and "crow" in Rig.ids() and Kind.profile("crow").damage==0.,"Crow in real passive bestiary and native spawner, never a hostile species")
	var meta:Resource=load("res://art/crow_turn.tres")
	var art:Image=load("res://art/crow_turn.png").get_image()
	var spec:Image=load("res://art/crow_turn_spec.png").get_image()
	var palette:Image=load("res://art/crow_turn_palette.png").get_image()
	var mask:BitMap=load("res://art/crow_turn_hit_mask.res")
	var preview:Resource=load("res://art/crow_turn_preview.res")
	var cells:Array=meta.get_meta("cells")
	var anchors:PackedVector2Array=meta.get_meta("anchors")
	var clips:Dictionary=meta.get_meta("clips")
	check(clips=={"Idle":Vector2i(0,6),"Peck":Vector2i(6,12),"Fly":Vector2i(18,16)} and cells.size()==272 and anchors.size()==272 and meta.get_meta("directions")==8,"All 272 original cells have fixed pivot and exactly Idle/Peck/Fly")
	var exact:=true
	var distinct:=true
	var width:=0
	var near_black:=true
	var linked:=true
	for i in cells.size():
		var rect:Rect2i=cells[i]
		var ink:=art.get_region(rect)
		var finish:=spec.get_region(rect)
		var ids:=palette.get_region(rect)
		var use:=ink.get_used_rect()
		exact=exact and anchors[i]==Vector2(28,40) and use.has_area() and use.position.x>0 and use.position.y>0 and use.end.x<rect.size.x and use.end.y<rect.size.y
		width=maxi(width,use.size.x)
		linked=linked and connected(ink)
		var count:=0
		var luma:=0.
		var levels:Dictionary={}
		for y in range(use.position.y,use.end.y):
			for x in range(use.position.x,use.end.x):
				var at:=Vector2i(x,y);var opacity:=ink.get_pixelv(at).a
				exact=exact and opacity==finish.get_pixelv(at).a and opacity==ids.get_pixelv(at).a and mask.get_bitv(rect.position+at)==(opacity>.13)
				if opacity>0.:
					var color:=ink.get_pixelv(at)
					var value:=color.get_luminance()
					count+=1;luma+=value;levels[color.to_rgba32()]=true
					near_black=near_black and value<.19
		# Every pose must read as near-black, without collapsing its
		# visible feather clusters to a flat silhouette.
		near_black=near_black and count>20 and luma/maxi(1,count)>=.065 and luma/maxi(1,count)<.11 and levels.size()>=12
	check(near_black,"Every native Raven pose has truly black pigment and at least twelve distinct feather tones")
	check(linked,"Every revised pose remains one connected native silhouette")
	# The old profile ended at native X 35/20, with a tiny one-pixel
	# crow bill. Check actual ink coverage: a longer pointed profile in
	# both directions, a substantial root, and a downward peck landing.
	var bill_ok:=true
	for f in 6:
		for heading in [0,4]:
			var bird:=art.get_region(cells[f*8+heading])
			var pos:=37 if heading==0 else 18
			var root_x:=pos-4 if heading==0 else pos+4
			var bounds:=bird.get_used_rect()
			bill_ok=bill_ok and (bounds.end.x-1 if heading==0 else bounds.position.x)==pos and profile_column(bird,pos).size()==1 and profile_column(bird,root_x).size()>=2
	for heading in [0,4]:
		var peak:=art.get_region(cells[11*8+heading])
		var tip_x:=40 if heading==0 else 15
		var tip_rows:=profile_column(peak,tip_x)
		var flying:=art.get_region(cells[22*8+heading])
		var bounds:=flying.get_used_rect()
		bill_ok=bill_ok and tip_rows==[39] and (bounds.end.x-1 if heading==0 else bounds.position.x)==(38 if heading==0 else 17)
	check(bill_ok,"Longer substantial bill tapers to a single native tip in all twelve side idle views and remains registered while pecking/flying")
	check(exact and width>=24 and width<=34,"All authored silhouettes and hit/material/palette cells register exactly at realistic native wingspan")
	for h in 8:
		var poked:=art.get_region(cells[(6+5)*8+h])
		var rested:=art.get_region(cells[h])
		var flown:=art.get_region(cells[(18+4)*8+h])
		var down:=art.get_region(cells[(18+8)*8+h])
		distinct=distinct and rested.get_data()!=poked.get_data() and flown.get_data()!=down.get_data() and rested.get_data()!=flown.get_data()
	check(distinct,"Each of the eight headings has visibly pecking, lifted and downstroke poses")
	var prev:Image=preview.get_meta("texture").get_image()
	var prev_boxes:Array=preview.get_meta("cells")
	var prev_anchor:PackedVector2Array=preview.get_meta("anchors")
	var crops:=true
	for i in 48:
		var cell:Image=art.get_region(cells[i]);var used:=cell.get_used_rect()
		crops=crops and prev.get_region(prev_boxes[i]).get_data()==cell.get_region(used).get_data() and prev_anchor[i]==anchors[i]-Vector2(used.position)
	check(crops,"All spawner preview crops use direct native Idle texels")
	var model:Resource=load("res://art/enemy_shadow_voxels.res")
	var models:Dictionary=model.get_meta("models")
	check(models.has("crow") and models.crow.bounds.size()==34,"All 34 exact physical lamp caster poses")
	var rays:=true
	for f in 34:
		var data:=Solar.points("crow",f)
		rays=rays and data.size()>10 and data.size()%3==0
		for h in 8:
			var sun:=Vector2(.6,-.42)
			var cast:=Solar.image("crow",f,h,sun)
			var basis:=Vector2.from_angle(h*TAU/8.)
			var side:=Vector2(-basis.y,basis.x)
			var origin:=Vector2i(Vector2(cast.offset)*.5)
			for j in range(0,data.size(),3):
				var point:=basis*(int(data[j])-128)+side*(int(data[j+1])-128)+sun*maxf(0.,int(data[j+2])-128)
				rays=rays and cast.image.get_pixelv(Vector2i(point.round())-origin).a>.5
	check(rays,"All poses and eight headings cast registered native 3D surfaces, not flattened silhouettes")
	var studio:=Studio.new();root.add_child(studio);await frames()
	studio._set_body_type("crow")
	var spawner:=SpawnCell.new()
	root.add_child(spawner);spawner.configure("crow")
	check(Kind.label("crow")=="Raven" and studio.body_picker.get_item_text(studio.entity_values.find("crow"))=="Raven" and spawner.tooltip_text=="Raven" and spawner.sprite_id=="crow","Visible Raven naming in real Studio and spawner retains the stable crow ID")
	spawner.queue_free()
	check(studio.motion_values==["Idle","Peck","Fly"],"Actual Studio selector shows exactly three authored motions")
	studio.set_process(false);studio.playing=false
	for clip:String in ["Idle","Peck","Fly"]:
		var pick:int=studio.motion_values.find(clip)
		studio.motion_picker.select(pick);studio.motion_picker.item_selected.emit(pick)
		for h in 8:
			studio.direction.select(h);studio.direction.item_selected.emit(h)
			studio.heading=h
			studio.clock=float({"Idle":0,"Peck":5,"Fly":4}[clip])
			studio._process(0.)
			if h in [0,2,6]:await capture("crow-studio-"+clip.to_lower()+"-"+str(h))
	studio.queue_free();await frames()
	var rig:=Rig.new();rig.select_entity("crow")
	var test:=Area.new();test.configure_preview(rig,"crow",{});root.add_child(test);await frames();test.set_physics_process(false)
	var peck:=button(test,"Peck");var fly:=button(test,"Fly")
	check(peck!=null and fly!=null and rig.action().is_empty(),"Detached Test has real Peck/Fly buttons and no attack")
	if peck!=null:
		var before:=test.player
		peck.pressed.emit();test.advance_enemy(.52,Vector2.ZERO,false,false)
		check(test.pose_clip=="Peck" and test.pose_frame>=4 and test.player==before,"Peck button lowers the beak without movement")
		await capture("crow-peck-test")
		test.advance_enemy(.8,Vector2.ZERO,false,false)
		test.advance_enemy(.1,Vector2.ZERO,false,false)
		check(test.pose_clip=="Idle" and test.player==before,"Peck returns safely to Idle")
	if fly!=null:
		var before:=test.player
		test.facing=Vector2.RIGHT
		fly.pressed.emit()
		for i in 25:test.advance_enemy(1./60.,Vector2.ZERO,false,false)
		check(test.pose_clip=="Fly" and test.player.x>before.x and test.pose_frame>=4,"Fly action takes off and translates in committed direction")
		await capture("crow-fly-test")
		for i in 50:test.advance_enemy(1./60.,Vector2.ZERO,false,false)
		check(test.pose_clip=="Idle" and test.enemy_action=="","Explicit Fly completes and lands")
	var before:=test.player
	for i in 20:test.advance_enemy(1./60.,Vector2.UP,true,true)
	check(test.pose_clip=="Fly" and test.player.y<before.y and test.enemy_action=="" and not test.guard_held,"Held movement flaps and flies, attack/guard ignored")
	for i in 70:test.advance_enemy(1./60.,Vector2.ZERO,false,false)
	check(test.pose_clip=="Idle","Stopping movement lands through the remaining flight frames")
	test.queue_free();await frames()
	# Seed-local replacement never changes old encounters, hostile pools,
	# terrain or easter-egg killer hare. Test across all three terrains.
	var seed_value:=-1
	var unchanged:=true
	var counts:Dictionary={}
	for terrain in ["road","plains","forest"]:
		var count:=0
		for key in 125:
			var old:=Land.generate(encounter(key,terrain,false));var fresh:=Land.generate(encounter(key,terrain,true))
			unchanged=unchanged and Pool.primary_foes(old)==Pool.primary_foes(fresh) and old.props==fresh.props and old.rocks==fresh.rocks and old.trees==fresh.trees and old.scenery==fresh.scenery and old.get("ambush_marks",[])==fresh.get("ambush_marks",[])
			unchanged=unchanged and not old.enemies.any(func(r):return r.sprite=="crow") and fresh.enemies.size()+fresh.hives.size()<=12
			if fresh.enemies.any(func(r):return r.sprite=="crow"):
				count+=1
				if terrain=="road" and seed_value<0:seed_value=key
		counts[terrain]=count
	check(unchanged and int(counts.road)>0 and int(counts.plains)>0 and int(counts.forest)>0 and seed_value>=0,"Crow appears occasionally in every appropriate region; 375 old/new plans preserve enemy/scenery and cap "+str(counts))
	if seed_value<0:quit(failures+1);return
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	var demo=current_scene.active
	demo.store.directory="user://crow-audit-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	demo.run.minutes=720.
	demo._enter_wilderness(encounter(seed_value,"road",true),"entry");await frames(5)
	var stage=demo.stage;stage.set_physics_process(false);stage.set_process(false);demo.set_process(false)
	var source:Dictionary=stage.plan.enemies.filter(func(e):return e.sprite=="crow")[0]
	var actor=stage.actor_by_id[source.id]
	check(actor.incidental_wildlife and actor.hp==Kind.profile("crow").hp,"Actual procedurally spawned crow has ordinary native body and no hostile role")
	for foe in stage.enemies:
		if not foe.incidental_wildlife:
			foe.hp=0.;stage._finish_enemy_death(foe,Vector2.RIGHT)
	check(stage.is_calm() and stage.exit_reachable() and actor.hp>0.,"Living crow does not block Calm/camp/retreat")
	stage.player=stage._resolve(actor.pos-Vector2(300,0),11.)
	actor.mode="idle";actor.velocity=Vector2.ZERO;actor.idle_action_wait=0.
	Idle.advance(actor,.05,actor.pos,stage.player,Vector2.RIGHT,stage.player)
	check(Idle.active(actor) and stage.painting.creature_pose(actor).clip=="Peck","Real ambient scheduler starts optional ground peck from safe idle")
	stage.player=actor.pos-Vector2(84,0);actor.mode="idle";actor.stride=0.
	var before_pos:Vector2=actor.pos
	var hp:float=stage.hp
	for i in 28:stage._devil(actor,1./60.)
	Idle.advance(actor,.05,before_pos,stage.player,Vector2.RIGHT,stage.player)
	check(actor.mode=="walk" and actor.pos.distance_to(stage.player)>100. and actor.strike==Vector2.ZERO and not Idle.active(actor) and stage.hp==hp and stage.painting.creature_pose(actor).clip=="Fly","Approaching knight interrupts peck, flies away via real step/collision, no combat action")
	stage.player=stage._resolve(actor.pos-Vector2(108,20),11.)
	stage.settings.distance=16.;stage.zoom_distance=-1.;stage._set_distance(1.)
	stage.direction=Vector2.RIGHT;stage.mouse_in_window=false
	stage._process(0.);stage.painting.queue_redraw();await frames()
	var pose:Dictionary=stage.painting.enemy_shadow_pose(actor)
	var key:Array=["crow","crow",pose.frame,pose.heading,stage.solar_slot()]
	if DisplayServer.get_name()!="headless":
		check(stage.painting.outdoor_shadow_records.any(func(r):return r.key is Array and r.key==key),"Actual daylit crow registers physical flight shadow at exact directional frame")
	await capture("crow-wilderness-in-flight")
	var saved_pos:Vector2=actor.pos;var saved_stride:float=actor.stride
	check(demo.checkpoint(),"Checkpoint an actual live airborne crow")
	demo._resume_slot(demo.run.slot)
	stage=demo.stage;stage.set_physics_process(false);stage.set_process(false)
	actor=stage.actor_by_id[source.id]
	check(actor.mode=="walk" and actor.pos.is_equal_approx(saved_pos) and is_equal_approx(actor.stride,saved_stride) and actor.incidental_wildlife and stage.is_calm(),"Saved pose phase, identity and passive encounter status resume")
	stage.player=stage._resolve(actor.pos-Vector2(300.,0.),11.)
	for i in 100:stage._devil(actor,1./60.)
	check(actor.mode=="idle" and stage.painting.creature_pose(actor).clip=="Idle","Real crow lands after reaching safe distance")
	stage.player=stage._resolve(actor.pos-Vector2(65,0),11.)
	stage._process(0.);stage.painting.queue_redraw();await frames()
	await capture("crow-wilderness-idle")
	# Same living bird, facing, native pose and receiver in daylight,
	# moonlight and the player's actual owned lantern. Material tags keep
	# the comparison restricted to the bird, excluding road and shadows.
	var gear=demo.inventory
	gear.add_to_backpack("lantern");gear.move("lantern","accessories")
	gear.lantern_enabled=false
	stage.settings.highlight_enemies=false
	stage.clock=0.;actor.stride=0.
	stage._process(0.);stage.painting._bind_lamps(stage.player);stage.painting.queue_redraw()
	await frames()
	var noon:Dictionary={}
	if DisplayServer.get_name()!="headless":noon=raven_samples(stage,actor)
	await capture("raven-noon")
	demo.run.minutes=0.
	stage._process(0.);stage.painting._bind_lamps(stage.player);stage.painting.queue_redraw()
	await frames()
	check(stage.daylight()==0. and stage.light.get_shader_parameter("wick")==Vector3.ZERO,"Raven moonlight uses no carried light")
	var dark:Dictionary={}
	if DisplayServer.get_name()!="headless":dark=raven_samples(stage,actor)
	await capture("raven-moon")
	gear.lantern_enabled=true
	stage._process(0.);stage.painting._bind_lamps(stage.player);stage.painting.queue_redraw()
	await frames()
	check(stage.light.get_shader_parameter("wick").z>0.,"Real lantern lights the same living nighttime bird")
	if DisplayServer.get_name()!="headless":
		var lamp:=raven_samples(stage,actor)
		print("Raven native day/night samples count ",noon.count," native luma ",noon.raw_mean," lit ",[noon.lit_mean,dark.lit_mean,lamp.lit_mean]," tone counts ",[noon.lit_colors,dark.lit_colors,lamp.lit_colors])
		check(int(noon.count)>20 and noon.count==dark.count and noon.count==lamp.count and noon.pigment==dark.pigment and noon.pigment==lamp.pigment and float(noon.raw_mean)<.11,"Same registered near-black Raven pigment in sunlight, moonlight and lantern")
		check(float(noon.lit_mean)>float(dark.lit_mean) and float(lamp.lit_mean)>float(dark.lit_mean) and float(lamp.lit_mean)<.50 and dark.lit_colors>1 and noon.lit_colors>3,"Actual day/night and lantern response keeps subdued articulated plumage")
	await capture("raven-lantern")
	print("Crow audit: ",checks," checks, ",failures," failures")
	quit(failures)
