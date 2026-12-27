extends SceneTree
# Actual settlement entry, native ambient animal art and mounted pedestrian
# identities, physical route constraints, pause, re-entry and editor recovery.
const Travel=preload("res://travel_view.gd")
const Village=preload("res://village_view.gd")
const Horse=preload("res://horse_art.gd")
const Drive=preload("res://horse_drive.gd")
const Animals=preload("res://settlement_animals.gd")
const Population=preload("res://settlement_population.gd")
var checks:=0
var failures:=0
var demo
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func snap(population)->Array:
	var result:Array=[]
	for actor in population.actors:result.append([actor.name,actor.role,actor.look.duplicate(true),actor.get("offer_id",""),actor.get("mounted",false),actor.get("horse_coat",""),actor.position])
	for a in population.ambient.actors:result.append([a.kind,a.coat,a.home,a.heading,a.wait])
	return result
func native_footprint(stage,actor:Dictionary)->bool:
	if actor.pose.is_empty():return false
	var image:Image=actor.pose.texture.get_image()
	var mask:BitMap=actor.pose.hover_mask
	if image.get_size()!=mask.get_size():return false
	for y in image.get_height():
		for x in image.get_width():
			if mask.get_bit(x,y)!=(image.get_pixel(x,y).a>.5):return false
	return actor.pose.size==Vector2(image.get_size())*2.
func capture(stage,name:String,p:Vector2,zoom_value:=1.)->void:
	if DisplayServer.get_name()=="headless":return
	stage.player=p
	stage.settlement_zoom=zoom_value
	stage._update_camera()
	stage.queue_redraw()
	await frames(3);await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("settlement-animals-"+name+".png"))==OK,"Actual captured "+name)
func eligible(actor:Dictionary)->bool:
	return actor.body=="male" and actor.role in ["knight","man"]
func legal(stage)->bool:
	var pop=stage.inhabitants
	for a in pop.ambient.actors:
		if not pop.ambient._clear(a,a.position,pop,stage.player):return false
	for actor in pop.actors:
		if not pop._mounted(actor):continue
		if not pop._resident_clear(actor,actor.position,actor.position,actor.heading):return false
		if pop._resident_player_gap(actor,actor.position,stage.player)<Drive.SETTLEMENT_BODY_RADIUS+pop.player_contact_radius:return false
	return true
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	demo=current_scene.active
	demo.store.directory="user://settlement-animals-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	demo.set_process(false)
	demo.run.minutes=720.;demo._update_hud()
	var town:Travel=demo.stage;town.set_process(false)
	town._populate_settlement(883,false)
	var pop=town.inhabitants
	var mounted:Array=pop.actors.filter(func(a):return a.get("mounted",false))
	check(pop.actors.size()==35 and mounted.size()>=4 and mounted.size()<=7 and mounted.all(eligible),"Town retains exact 35 human residents; selected riders are only eligible men")
	check(mounted.filter(func(a):return a.role=="knight").size()>=3 and mounted.filter(func(a):return a.look.get("wardrobe_set","")=="burgher_man").size()>=1,"Knights and male burghers are preferred mounted residents")
	check(pop.ambient.actors.size()==4 and pop.ambient.actors.all(func(a):return a.kind=="dog" and a.coat in Animals.DOGS),"Four native nonhostile dogs supplement the Town human count")
	check(legal(town),"Initial mounted and dog footprints are clear of buildings, other animals, residents and the knight")
	var exact:=true
	for offer:Dictionary in demo.hire_offers:
		if offer.role=="dog":continue # Companion dog uses its own nonhuman recruitment path.
		var matches:Array=pop.actors.filter(func(a):return a.get("offer_id","")==offer.id)
		exact=exact and matches.size()==1 and matches[0].look==offer.look and matches[0].name==offer.name and matches[0].role==offer.role
	check(exact,"Every Tavern candidate retains actual name, appearance and offered identity")
	var first:=snap(pop)
	town._populate_settlement(883,false);pop=town.inhabitants
	check(snap(pop)==first,"Same explicit entry seed repeats original human identities plus separate mounted/animal choices")
	mounted=pop.actors.filter(func(a):return a.get("mounted",false))
	if mounted.is_empty():quit(failures+1);return
	var rider:Dictionary=mounted.filter(func(a):return a.role=="knight")[0]
	var all_poses:=true
	# All eight headings of saddle, standing and moving poses must keep
	# a native aligned combined silhouette and the actual alpha hover mask.
	for h in 8:
		rider.heading=h
		for moving in [false,true]:
			rider.walking=moving;rider.mount_gait=.40
			pop._prepare_pose(rider,pop._pose_key(rider))
			var valid:=native_footprint(town,rider)
			var key:=pop._pose_key(rider)
			var horse:=Horse.pose(Vector2.from_angle(float(h)*TAU/8.),moving,(float(key.y-Horse.IDLE_FRAMES)+.1)/Horse.RUN_FRAMES,(key.y+.1)/2.,rider.horse_coat)
			var base:Image=horse.texture.get_image().get_region(Rect2i(horse.region))
			var native_mask:BitMap=rider.pose.hover_mask
			var mask_origin:=Vector2i(Vector2(rider.pose.offset)*.5)
			var mask_bounds:=Rect2i(Vector2i.ZERO,native_mask.get_size())
			for y in base.get_height():
				for x in base.get_width():
					if base.get_pixel(x,y).a<=.5:continue
					var cell:=Vector2i(x,y)-Horse.ANCHOR-mask_origin
					if not mask_bounds.has_point(cell) or not native_mask.get_bitv(cell):valid=false
			# The actual outfit, weapon, hairstyle and mount heading may
			# legitimately change the crop dimensions. Compare every native
			# rider alpha witness too, instead of an arbitrary minimum box.
			var rig=pop._renderer("male")
			var body:Image=rig.pixels
			var body_origin:=Vector2i(Vector2(horse.rider)*.5)-Vector2i(rig.ANCHOR)
			var used:=body.get_used_rect()
			var rider_only:=0
			for y in range(used.position.y,used.end.y):
				for x in range(used.position.x,used.end.x):
					if body.get_pixel(x,y).a<=.5:continue
					var local:=Vector2i(x,y)+body_origin
					var cell:=local-mask_origin
					if not mask_bounds.has_point(cell) or not native_mask.get_bitv(cell):valid=false
					var horse_cell:=local+Horse.ANCHOR
					if not Rect2i(Vector2i.ZERO,base.get_size()).has_point(horse_cell) or base.get_pixelv(horse_cell).a<=.5:rider_only+=1
			all_poses=all_poses and valid and rider_only>=8
	check(all_poses,"Sixteen exact native mounted silhouettes and alpha masks including armored knight equipment")
	# Reset deterministic scene before testing ordinary in-game movement.
	town._populate_settlement(883,false);pop=town.inhabitants
	rider=pop.actors.filter(func(a):return a.get("mounted",false))[0]
	var p:Vector2=rider.position
	town.player=p+Vector2(70.,35.);town._update_camera()
	var visible:=false
	var origin:=Vector2(rider.position).snapped(Vector2(2,2))+Vector2(rider.pose.offset)
	var mask:BitMap=rider.pose.hover_mask
	for y in mask.get_size().y:
		for x in mask.get_size().x:
			if not mask.get_bit(x,y):continue
			if is_same(town.hovered_npc(origin+Vector2(x,y)*2.+Vector2.ONE),rider):visible=true;break
		if visible:break
	check(visible and town.npc_nameplate(rider).label==rider.display_name,"Mounted resident retains native actual hover and historical nameplate")
	await capture(town,"town-rider",p+Vector2(58.,36.),2.)
	var dog:Dictionary=pop.ambient.actors[1]
	for candidate in pop.ambient.actors:
		if pop.ambient.visible_score(candidate,candidate.position)==0.:
			dog=candidate;break
	await capture(town,"town-dog",Vector2(dog.position)+Vector2(80.,30.),2.)
	town.player=town.native_layout.entry
	var before_mount:Array=pop.actors.filter(func(a):return a.get("mounted",false)).map(func(a):return a.position)
	var before_dog:Array=pop.ambient.actors.map(func(a):return a.position)
	for i in 240:pop.advance(.05,town.player)
	var after_mount:Array=pop.actors.filter(func(a):return a.get("mounted",false)).map(func(a):return a.position)
	var after_dog:Array=pop.ambient.actors.map(func(a):return a.position)
	check(before_mount!=after_mount and before_dog!=after_dog,"Mounted residents and dogs actually wander under the active simulation")
	check(legal(town),"Wandered animals and riders retain legal physical footprints")
	var prior_names:Array=pop.actors.map(func(a):return [a.name,a.role,a.look,a.get("offer_id","")])
	var prior_coats:Array=pop.ambient.actors.map(func(a):return a.coat)
	check(town.reload_settlement_layout() and pop==town.inhabitants and pop.actors.map(func(a):return [a.name,a.role,a.look,a.get("offer_id","")])==prior_names and pop.ambient.actors.map(func(a):return a.coat)==prior_coats,"Real layout reload retains human identities and animal coats")
	demo.run.village_id="village_west"
	demo._open_surface("village",Village.entry_position("village_west"));await frames()
	var village:Travel=demo.stage;village.set_process(false);village._populate_settlement(883,false);pop=village.inhabitants
	var dogs:Array=pop.ambient.actors.filter(func(a):return a.kind=="dog")
	var horses:Array=pop.ambient.actors.filter(func(a):return a.kind=="horse")
	check(pop.actors.size()==20 and dogs.size()==3 and horses.size()==4 and pop.actors.all(func(a):return not a.get("mounted",false)),"Village adds three dogs and four horses without changing its 20 human population")
	check(horses.all(func(a):return not a.walking and Animals.PASTURE.any(func(site):return site.distance_to(a.position)<=180.)) and legal(village),"Unridden horses start grazing in four spacious peripheral pastures")
	var frames_clear:=true
	for horse in horses:
		var pos:Vector2=horse.position
		frames_clear=frames_clear and not pop.ambient.clear_step(pos,pos,Population.PLAYER_RADIUS) and Horse.grazing_pose(Vector2.from_angle(float(horse.heading)*TAU/8.),horse.clock,horse.coat).region.has_area()
	check(frames_clear,"Native grazing art has real solid ground collision, not a clickable prop")
	if not horses.is_empty():
		var side_horse:Dictionary=horses[0]
		for horse in horses:
			if int(horse.heading) in [0,1,3,4,5,7] and pop.ambient.visible_score(horse,horse.position)==0.:side_horse=horse;break
		await capture(village,"village-pasture",Vector2(side_horse.position)+Vector2(80.,42.),2.)
	if not dogs.is_empty():await capture(village,"village-market-dog",Vector2(dogs[1].position)+Vector2(70.,32.),2.)
	check(demo.checkpoint(),"Actual village checkpoint succeeds without adding ambient actor data")
	check(not demo.run.has("settlement_animals") and not demo.run.has("mounted_residents"),"Ephemeral animals do not become saved horse ownership or party records")
	demo.run.village_id=Village.LEPER_TEST_ID
	demo._open_surface("village",Village.entry_position(Village.LEPER_TEST_ID));await frames()
	check(demo.stage.inhabitants.actors.size()==20 and demo.stage.inhabitants.ambient.actors.is_empty() and demo.stage.inhabitants.actors.all(func(a):return a.role=="leper"),"Village D retains exact dedicated leper test, no added animals")
	print("Settlement animals audit: %d checks, %d failures"%[checks,failures]);quit(failures)
