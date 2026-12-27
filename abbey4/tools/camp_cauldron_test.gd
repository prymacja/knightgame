extends SceneTree
# Exercise the exact production surface compositor, floor depth submission,
# and live graphic output. No visual approximation or external mock scene.
const Cook=preload("res://camp_cauldron.gd")
const Flame=preload("res://camp_flame.gd")
const Surface=preload("res://surface_camp.gd")
const Roster=preload("res://expedition/follower_roster.gd")

var checks:=0
var failures:=0
var directory:=""
func _initialize()->void:_test.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func _capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or directory=="":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(directory.path_join(name))==OK,"Actual game capture: "+name)

class DrawProbe:
	var draws:Array=[]
	var sparks:Array=[]
	func draw_prop_sprite(texture,dest,support,brightness,region,flame,lift:=0.):
		draws.append({"texture":texture,"dest":dest,"region":region,"flame":flame,"lift":lift})
	func draw_raised_prop_sprite(texture,dest,ground_y):
		draws.append({"texture":texture,"dest":dest,"ground_y":ground_y,"flame":false})
	func draw_torch_spark(spark,support,lift):sparks.append(spark)

func _key(code:int)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event,true)

func _wait_camp(demo,opening:bool)->bool:
	var until:=Time.get_ticks_msec()+20000
	while Time.get_ticks_msec()<until:
		var exists:=is_instance_valid(demo.surface_camp)
		if opening and exists and not demo.surface_camp.transitioning:return true
		if not opening and not exists:return true
		await process_frame
	return false

# A generated floor can include other bandit hearths in the same cull
# region. Each camp and all three rods carry their own hearth anchor.
func _hearth_view(stage)->Rect2:
	return Rect2(stage._fire_position()-Vector2(200,200),Vector2(400,400))

func _hearth_props(stage,view:Rect2)->Array:
	return stage.visible_props(view).filter(func(p):return p[1].kind in ["camp","camp_cauldron_rear","camp_cauldron_front"])

func _cooking_props(stage,view:=Rect2())->Array:
	var rect:=view if view.has_area() else _hearth_view(stage)
	var hearth:Vector2=stage._fire_position()
	return _hearth_props(stage,rect).filter(func(p):return p[0]==hearth)

func _alpha_overlap(first:Dictionary,second:Dictionary)->int:
	var a:Image=first.image
	var b:Image=second.image
	var at_a:=Vector2i(first.at)
	var at_b:=Vector2i(second.at)
	var overlap:=Rect2i(at_a,a.get_size()).intersection(Rect2i(at_b,b.get_size()))
	var clashes:=0
	for y in range(overlap.position.y,overlap.end.y):
		for x in range(overlap.position.x,overlap.end.x):
			var at:=Vector2i(x,y)
			if a.get_pixelv(at-at_a).a>.5 and b.get_pixelv(at-at_b).a>.5:clashes+=1
	return clashes

func _rod_overlap(layer:Dictionary,piece:Dictionary)->int:
	return _alpha_overlap(layer,{"image":piece.fine,"at":(Surface.FIRE_AT+Vector2i(piece.offset))*2})

func _material_at(stage,material:Image,local:Vector2i)->Color:
	var world:Vector2=(stage._fire_position()+Vector2(local)*2.).snapped(Vector2(2,2))
	var at:=Vector2i((world+stage.painting.position)*.5)
	return material.get_pixelv(at)

func _test()->void:
	if not OS.get_cmdline_user_args().is_empty():
		directory=OS.get_cmdline_user_args()[0]
		if directory=="--preview":
			var temp_root:=OS.get_environment("TEMP")
			if temp_root.is_empty():temp_root=OS.get_temp_dir()
			directory=temp_root.path_join("knightgame-cauldron")
		DirAccess.make_dir_recursive_absolute(directory)
	var roster:Array=Roster.make_offers(203212,false)
	var woman:Dictionary=roster.filter(func(r):return r.role=="woman")[0]
	var nun:Dictionary=roster.filter(func(r):return r.role=="nun")[0]
	var elder:Dictionary=roster.filter(func(r):return r.role=="elder")[0]
	var monk:Dictionary=roster.filter(func(r):return r.role=="monk")[0]
	var older_woman:=elder.duplicate(true)
	older_woman.look.hairstyle="shoulder"
	var older_man:=elder.duplicate(true)
	older_man.look.hairstyle="short"
	var dead:=woman.duplicate(true)
	dead.hp=0.
	check(Cook.has_cook([woman]) and Cook.has_cook([nun]) and Cook.has_cook([older_woman]),"Living peasant woman, nun and elderly woman each trigger cooking rig")
	check(not Cook.has_cook([]) and not Cook.has_cook([dead,older_man,monk]) and Roster.female_name_role(older_woman.role,older_woman.look),"Empty party, deceased cook, male elder and monk do not trigger pot; elder follows canonical gender convention")
	var ground:=Surface.CAMP_GROUND.get_image()
	var all_feet_clear:=true
	for p in [Cook.REAR_FOOT,Cook.LEFT_FOOT,Cook.RIGHT_FOOT]:
		var at:Vector2i=Vector2i(ground.get_size()/2)+p
		var rod:Image=Cook._rear() if p==Cook.REAR_FOOT else Cook._near(p==Cook.RIGHT_FOOT)
		all_feet_clear=all_feet_clear and ground.get_pixelv(at).a==0. and rod.get_pixelv(Cook.HEARTH+p).a>0.
		for dx in [-1,1]:
			if rod.get_pixelv(Cook.HEARTH+p+Vector2i(dx,0)).a>.5:
				all_feet_clear=all_feet_clear and ground.get_pixelv(at+Vector2i(dx,0)).a==0.
	check(all_feet_clear,"All three tripod feet attach to actual iron rods on open ground outside rock circle/bedrolls")
	var base:=Cook._body(0)
	var rig_bounds:=Cook._rear().get_used_rect().merge(Cook._near(false).get_used_rect()).merge(Cook._near(true).get_used_rect()).merge(Cook._back().get_used_rect()).merge(base.get_used_rect())
	var bowl_size:=base.get_used_rect().size
	check(rig_bounds.size.x<=31 and rig_bounds.size.y<=51 and bowl_size.x<=17 and bowl_size.y<=14 and bowl_size.x>=15 and bowl_size.y>=12,"Compact pot and tripod occupy approximately three quarters of the old native geometry, with full-size pixels")
	var mask_ok:=true
	var unique:Dictionary={}
	for i in Cook.SOUP_PHASES:
		var body:=Cook._body(i)
		unique[hash(body.get_data())]=true
		for y in body.get_height():
			for x in body.get_width():
				var p:=Vector2i(x,y)
				var a:=base.get_pixelv(p)
				var b:=body.get_pixelv(p)
				if a.a!=b.a or (a!=b and Cook._mouth_distance(p-Cook.HEARTH)>.85):mask_ok=false
	check(mask_ok and unique.size()>=8,"Simmer remains inside the stable open iron bowl silhouette; multiple distinct native bubble frames")
	var day:=Cook.surface_layer(Cook.body(0.),true)
	var night:=Cook.surface_layer(Cook.body(0.),false)
	var stable:=true
	var dimmer:=0
	for y in day.get_height():
		for x in day.get_width():
			var a:=day.get_pixel(x,y)
			var b:=night.get_pixel(x,y)
			if a.a!=b.a:stable=false
			if a.a>.5 and a.get_luminance()>b.get_luminance():dimmer+=1
	check(stable and dimmer>100,"Day/night ambient iron response preserves native alpha with dimmer night pigments")
	var exact:=true
	var n:=0
	var source:=Flame.texture().get_image()
	# Ensure the material sample at the relocated rear contact survives
	# the whole original flame cycle, not merely one lucky frame.
	for frame in Flame.BANK_LENGTH*Flame.BANKS:
		var rear:=Flame.rect_at(frame).position+Flame.HEARTH+Cook.REAR_FOOT
		exact=exact and source.get_pixelv(rear).a<=.5
	for k in 120:
		var clock:float=float(k)/Flame.FPS
		var cell:=Flame.source_at(clock,917)
		var piece:=Cook.front_flame(clock,917)
		if piece.is_empty():continue
		var crop:Image=piece.image
		for y in crop.get_height():
			for x in crop.get_width():
				var p:=Vector2i(x,y)
				var c:=crop.get_pixelv(p)
				if c.a<=0.:continue
				var local:Vector2i=p+piece.offset
				var other:=source.get_pixelv(cell.position+Flame.HEARTH+local)
				exact=exact and other==c and absi(local.x)<=Cook.FRONT_FLAME_HALF_WIDTH and local.y>=Cook.FRONT_FLAME_TOP and Cook._mouth_distance(local)>.85
				n+=1
	check(exact and n>1000,"Every foreground flame pixel matches the simultaneously sampled source flame, never crossing into the soup")
	# Enter a live expedition rather than relying solely on isolated art.
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	var demo=flow.active
	flow.tuning.values.godmode=false
	demo.store.directory="user://camp-cauldron-regression"
	demo.seed_text="42"
	demo._start_run()
	demo._travel("world")
	await process_frame
	demo.run.followers=[woman.duplicate(true)]
	demo.stage.set_party(demo.run.followers)
	demo.run.minutes=720.
	_key(KEY_C)
	check(await _wait_camp(demo,true),"Actual world-map camp opens and settles")
	var camp=demo.surface_camp
	var original:Image=camp.render_native_frame(1.0)
	var bare_party:Array=camp.party
	var no_cook := woman.duplicate(true)
	no_cook.role="monk"
	camp.party=[no_cook]
	var bare:Image=camp.render_native_frame(1.0)
	camp.party=bare_party
	var changed:=0
	var apex:=Surface.FIRE_AT+Cook.APEX
	for y in range((apex.y-1)*2,(Surface.FIRE_AT.y+Cook.FRONT_DEPTH+1)*2):
		for x in range((Surface.FIRE_AT.x-20)*2,(Surface.FIRE_AT.x+21)*2):
			if original.get_pixel(x,y)!=bare.get_pixel(x,y):changed+=1
	check(changed>600,"Actual camp compositing changes raised iron/soup and front flames only with qualifying follower")
	var start:=Time.get_ticks_usec()
	for i in 84:camp.render_native_frame(10.+float(i)/Flame.FPS)
	var mean:=float(Time.get_ticks_usec()-start)/84./1000.
	print("Cooking surface warm frame mean ",mean," ms")
	check(mean<25.,"Cooking compositor stays below native 21fps budget")
	var raw:=original.duplicate() as Image
	raw.resize(raw.get_width()*4,raw.get_height()*4,Image.INTERPOLATE_NEAREST)
	if directory!="":raw.save_png(directory.path_join("cauldron-surface-native-day.png"))
	await _capture("cauldron-field-menu-day.png")
	camp.menu.hide()
	await _capture("cauldron-field-day.png")
	# Real full-size hire roster: verify every production actor alpha mask
	# against every projected tripod rod and actual ground contact.
	var full_party:Array=Roster.make_offers(203213,true).slice(0,1)+Roster.make_offers(203214,true).slice(0,1)+Roster.make_offers(203212,true).slice(0,6)
	camp.party=full_party
	camp.party_cache_ready=false
	camp.cached_base_scene=null
	var full_image:Image=camp.render_native_frame(1.0)
	var collisions:=0
	var min_gap:=999.
	for actor:Dictionary in camp.party_layers:
		for piece in [Cook.rear(),Cook.near(true),Cook.near(false)]:
			collisions+=_rod_overlap(actor,piece)
		for foot in [Cook.REAR_FOOT,Cook.RIGHT_FOOT,Cook.LEFT_FOOT]:
			min_gap=minf(min_gap,Vector2(actor.feet-Surface.FIRE_AT-foot).length())
	print("Full field camp: ",camp.party_layers.size()," visitors, ",collisions," actor/rod overlapping fine texels; nearest foot distance ",min_gap)
	check(camp.party_layers.size()==8 and collisions==0 and min_gap>=9.,"Eight actual clothed followers frame the cooking rig without foot contact or rod clipping")
	var all_people:Array=camp.party_layers.duplicate()
	var hero:Image=camp.rig.fine_pixels()
	var hero_used:=hero.get_used_rect()
	all_people.append({"image":hero.get_region(hero_used),"at":(Surface.KNIGHT_AT-Vector2i(camp.rig.ANCHOR))*2+hero_used.position})
	var touching:=0
	for a in all_people.size():
		for b in range(a+1,all_people.size()):
			var overlap:=_alpha_overlap(all_people[a],all_people[b])
			if overlap>0:print("Overlap: ",a," ",all_people[a].at," / ",b," ",all_people[b].at," count ",overlap)
			touching+=overlap
	print("Full field camp: ",touching," fine texels of overlap between all eight visitors and seated knight")
	check(touching==0,"All full-party actor silhouettes, including the seated knight, remain mutually separate")
	camp.scene_art.update(full_image)
	# Check the actual bottom panel's screen footprint as well as actor and
	# tripod masks. The widened clearing should expose every seated visitor.
	camp.menu.show()
	await process_frame
	var panel_rect:Rect2=camp.menu.get_child(0).get_global_rect()
	var pitch:Vector2=camp.size/Vector2(Surface.NATIVE*2)
	check(all_people.all(func(actor):return not panel_rect.intersects(Rect2(camp.global_position+Vector2(actor.at)*pitch,Vector2(actor.image.get_size())*pitch))),"All eight visitors and player clear the real visible camp menu")
	await _capture("cauldron-field-full-party-menu.png")
	camp.menu.hide()
	await _capture("cauldron-field-full-party.png")
	# Replace one of the three combat followers by the actual Bard offer;
	# all eight animation frames must keep every original seat and rod clear.
	var bard_party:=full_party.duplicate()
	bard_party[0]=Roster.make_offers(203212,true).back()
	camp.party=bard_party
	camp.party_cache_ready=false
	camp.cached_base_scene=null
	var animated_clear:=true
	var animation_hashes:Dictionary={}
	for frame in range(8):
		var composed:Image=camp.render_native_frame(float(frame)/6.+.005)
		var bards:Array=camp.party_layers.filter(func(actor):return actor.has("frames"))
		animated_clear=animated_clear and camp.party_layers.size()==8 and bards.size()==1
		if bards.size()!=1:continue
		var bard:Dictionary=bards[0]
		animation_hashes[hash(bard.image.get_data())]=true
		for piece in [Cook.rear(),Cook.near(true),Cook.near(false)]:
			animated_clear=animated_clear and _rod_overlap(bard,piece)==0
		for actor:Dictionary in camp.party_layers:
			if not is_same(actor,bard):animated_clear=animated_clear and _alpha_overlap(bard,actor)==0
		animated_clear=animated_clear and _alpha_overlap(bard,all_people.back())==0
		camp.scene_art.update(composed)
	check(animated_clear and animation_hashes.size()>2,"All eight Bard frames clear tripod and full-party actors in actual field camp")
	await _capture("cauldron-field-bard-party.png")
	camp.party=bare_party
	camp.party_cache_ready=false
	camp.cached_base_scene=null
	camp.scene_art.update(camp.render_native_frame(1.0))
	camp.menu.show()
	camp.exit_button.pressed.emit()
	check(await _wait_camp(demo,false),"Actual camp exits normally with cooking rig")
	demo.run.minutes=30.
	_key(KEY_C)
	check(await _wait_camp(demo,true),"Actual camp reopens at night")
	camp=demo.surface_camp
	camp.menu.hide()
	await _capture("cauldron-field-night.png")
	camp.menu.show()
	camp.exit_button.pressed.emit()
	check(await _wait_camp(demo,false),"Night camp exits normally")
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	check(stage.painting!=null and stage.world_buffer!=null and stage.light!=null and stage.follower_party!=null and stage.follower_party.actors.size()==1,"Dungeon painting buffers and actual hired follower actor initialized successfully")
	if stage.painting==null or stage.world_buffer==null or stage.light==null or stage.follower_party==null:quit(failures+1);return
	stage.player=stage._fire_position()+Vector2(-56,16)
	# Choose a reachable position that satisfies the real interaction gate.
	# The preferred offset can be behind a procedurally placed wall.
	var preferred:Vector2=stage.player
	var legal:bool=stage.camp_nearby() and stage._resolve_player(preferred).distance_to(preferred)<.2
	if not legal:
		for radius in [58.,50.,42.,34.]:
			for heading in 16:
				var candidate:Vector2=stage._fire_position()+Vector2.from_angle(heading*TAU/16.)*radius
				stage.player=candidate
				if stage.camp_nearby() and stage._resolve_player(candidate).distance_to(candidate)<.2:
					legal=true
					break
			if legal:break
	check(legal,"Dungeon camp test approaches from a legal, visible foot position")
	for foe in stage.enemies:foe.hp=0.
	demo._update_floor_status()
	stage.set_physics_process(false)
	# Seed 42 now has a neighboring bandit hearth within the player's
	# broad cull region. Its independent flame/cauldron must still render.
	var hearth_view:=_hearth_view(stage)
	var foreign_before:=_hearth_props(stage,hearth_view).filter(func(p):return p[0]!=stage._fire_position())
	var expected_foreign:=0
	for fixture:Dictionary in stage.plan.fixtures:
		if fixture.kind=="campfire" and hearth_view.grow(150.).has_point(fixture.sill):
			expected_foreign+=4 if fixture.get("cooking",false) else 1
	check(expected_foreign>0 and foreign_before.size()==expected_foreign,"Real generated neighboring non-player hearth records remain independently rendered")
	check(_cooking_props(stage).size()==1 and not _cooking_props(stage)[0][1].cooking,"Even with cook follower, unlit dungeon hearth has no cauldron")
	stage.light_camp()
	check(stage.light.get_shader_parameter("campfire_fixture")>=0,"Actual cooking camp retains one live light emitter")
	var props:=_cooking_props(stage)
	check(props.size()==4 and bool(props[0][1].cooking) and props[1][1].kind=="camp_cauldron_rear" and props[1][1].sort_position==stage._fire_position()+Vector2(Cook.REAR_FOOT)*2. and props[2][1].sort_position==stage._fire_position()+Vector2(Cook.RIGHT_FOOT)*2. and props[3][1].sort_position==stage._fire_position()+Vector2(Cook.LEFT_FOOT)*2.,"Lit dungeon hearth draws pot and all three independently depth-sorted tripod rods")
	if props.size()!=4:quit(failures+1);return

	var apex_view:=Rect2(stage._fire_position()+Vector2(-3,Cook.APEX.y-2)*2.,Vector2(12.,12.))
	check(not apex_view.has_point(stage._fire_position()) and Cook.world_bounds(stage._fire_position()).intersects(apex_view) and _cooking_props(stage,apex_view).size()==4,"Production culling retains the full tripod with only apex visible and hearth off-screen")
	var depth_probe:=DrawProbe.new()
	for i in range(1,4):stage.draw_prop(depth_probe,props[i][0],props[i][1])
	var exact_depth:=depth_probe.draws.size()==3
	for i in depth_probe.draws.size():
		var entry:Dictionary=depth_probe.draws[i]
		exact_depth=exact_depth and entry.ground_y==props[i+1][1].sort_position.y
	check(exact_depth,"Production drawer encodes each iron rod against its own exact ground Y")
	var probe:=DrawProbe.new()
	stage.draw_prop_flame(probe,stage._fire_position(),props[0][1])
	check(probe.draws.size()==4 and probe.draws[0].texture==Cook.back().texture and probe.draws[1].texture==Flame.texture() and probe.draws[2].texture==Cook.body(stage.camp_visual_clock).texture and probe.draws[3].flame,"Dungeon paint submits rear iron, original flame, pot and exact foreground flame in order")
	var records:Array=demo.run.followers
	demo.run.followers=[older_man]
	check(_cooking_props(stage).size()==1 and not _cooking_props(stage)[0][1].cooking,"Dungeon cooking marker is derived live and disappears when qualification is lost")
	check(_hearth_props(stage,hearth_view).filter(func(p):return p[0]!=stage._fire_position())==foreign_before,"Player hearth ignition and cook qualification never alter neighboring bandit hearth records")
	demo.run.followers=records
	_key(KEY_C)
	var opened:=await _wait_camp(demo,true)
	if not opened:print("Camp entry guard: near=",stage.camp_nearby()," calm=",stage.is_calm()," lit=",stage.floor_state.fire," paused=",stage.paused," suspended=",demo.suspended," loading=",demo.loading_floor," distance=",stage.player.distance_to(stage._fire_position())," instantiated=",is_instance_valid(demo.surface_camp)," transitioning=",demo.surface_camp.transitioning if is_instance_valid(demo.surface_camp) else false)
	check(opened,"Actual lit dungeon camp starts with cooking follower")
	if not opened:quit(failures+1);return
	await process_frame
	var live_camp=demo.surface_camp
	var skill_frame:Control=live_camp.follower_overlay.find_child("FollowerSkills",true,false)
	check(live_camp.follower_tab=="Skills" and live_camp.follower_cards.size()==Roster.living(demo.run.followers).size() and is_instance_valid(skill_frame) and skill_frame.get_global_rect().position.y>=live_camp.size.y*.105 and not skill_frame.get_global_rect().intersects(live_camp.menu.get_child(0).get_global_rect()),"Live dungeon follower portrait skills sidebar opens alongside anchor/player actions")
	var cooking_bounds:=Rect2(stage._fire_position()+Vector2(Cook.LEFT_FOOT.x-2,Cook.APEX.y-2)*2.,Vector2(Cook.RIGHT_FOOT.x-Cook.LEFT_FOOT.x+4,Cook.FRONT_DEPTH-Cook.APEX.y+4)*2.)
	check(Rect2(stage.camera,stage.view_size).encloses(cooking_bounds),"Cooking close-up fits the complete compact tripod from apex to feet")
	await _capture("cauldron-dungeon-menu.png")
	demo.surface_camp.menu.hide()
	await _capture("cauldron-dungeon.png")
	demo.surface_camp.menu.show()
	if DisplayServer.get_name()!="headless":
		await process_frame
		await RenderingServer.frame_post_draw
		var material:Image=stage.surface_buffer.get_texture().get_image()
		var top_tag:=_material_at(stage,material,Cook.APEX)
		var rear_tag:=_material_at(stage,material,Cook.REAR_FOOT)
		var left_tag:=_material_at(stage,material,Cook.LEFT_FOOT)
		var right_tag:=_material_at(stage,material,Cook.RIGHT_FOOT)
		print("Raised apex ",top_tag,", rear foot ",rear_tag,", near left ",left_tag,", near right ",right_tag)
		var ground_tags:=true
		for tag in [rear_tag,left_tag,right_tag]:
			ground_tags=ground_tags and tag.b>.20 and tag.b<.23 and tag.r<=.02
		check(top_tag.b>.20 and top_tag.b<.23 and top_tag.r>.65 and ground_tags,"Real dungeon surface buffer places rear foot and both near feet at zero height, with a raised apex")
	var original_player:Vector2=stage.player
	var framing:=true
	for direction in range(8):
		stage.player=stage._fire_position()+Vector2.from_angle(direction*TAU/8.)*64.
		stage.set_camp_zoom(1.)
		var view:=Rect2(stage.camera,stage.view_size)
		framing=framing and view.encloses(cooking_bounds) and view.has_point(stage.player+Vector2(0,4.)) and view.has_point(stage.player-Vector2(0,54.))
	stage.player=original_player
	stage.set_camp_zoom(1.)
	check(framing,"Cooking close-up encompasses tripod and seated knight across all eight edges of interaction radius")
	demo.surface_camp.exit_button.pressed.emit()
	check(await _wait_camp(demo,false),"Dungeon cooking camp exits without a separate state")
	check(demo.checkpoint(),"Lit hearth and roster checkpoint successfully")
	demo._resume_slot(1)
	await process_frame
	stage=demo.stage
	check(stage.floor_state.fire and _cooking_props(stage).size()==4 and Cook.has_cook(demo.run.followers),"Save/reload restores cooking from existing follower and lit-hearth state")
	flow.queue_free()
	await process_frame
	await process_frame
	print("Camp cauldron audit ",checks," checks, ",failures," failures")
	quit(failures)
