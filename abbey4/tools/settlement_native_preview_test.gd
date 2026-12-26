extends SceneTree
# End-to-end native settlement witness. Open a real expedition, enter every
# distinct service through physical input, then leave/enter actual world POIs.
# PNGs are actual render-target captures (not static asset compositions).
const Travel=preload("res://travel_view.gd")
const Village=preload("res://village_view.gd")
const World=preload("res://world_view.gd")
const Catalog=preload("res://expedition/town_shop_catalog.gd")
var checks:=0
var failures:=0
var demo

func _initialize()->void:run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func frames()->void:
	await process_frame
	await process_frame

func data(kind:String)->Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://art/settlements/"+kind+"/layout.json"))

func xy(a:Array)->Vector2:
	return Vector2(float(a[0]),float(a[1]))

func box(a:Array)->Rect2:
	return Rect2(Vector2(float(a[0]),float(a[1])),Vector2(float(a[2]),float(a[3])))

func put(stage:Travel,near:Vector2)->Vector2:
	var chosen:=Vector2.INF
	for distance in range(0,320,8):
		for h in 16:
			var p:Vector2=(near+Vector2.from_angle(h*TAU/16.)*distance).snapped(Vector2(2,2))
			if stage._settlement_ground(p) and stage._building_clear(p,p):
				chosen=p
				break
		if chosen.is_finite():break
	check(chosen.is_finite(),"Safe ground found near "+str(near))
	if chosen.is_finite():
		stage.player=chosen
		stage._update_camera()
		stage.queue_redraw()
	return chosen

func capture(stage:Travel,name:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	# Allow camera and occluder animation to settle. Use actual viewport.
	stage.queue_redraw()
	await frames()
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	check(img!=null and img.get_size()==Vector2i(1280,720),"Native viewport "+name)
	if img!=null:
		var target_dir:=OS.get_environment("SETTLEMENT_CAPTURE_DIR") if OS.has_environment("SETTLEMENT_CAPTURE_DIR") else OS.get_temp_dir()
		var path:=target_dir.path_join("settlement-native-"+name+".png")
		check(img.save_png(path)==OK,"Saved actual game screenshot "+name)
		print("CAPTURE ",path)

func tap_space()->void:
	var press:=InputEventKey.new()
	press.physical_keycode=KEY_SPACE
	press.keycode=KEY_SPACE
	press.pressed=true
	root.push_input(press,true)
	var release:=press.duplicate()
	release.pressed=false
	root.push_input(release,true)

func verify_service(stage:Travel,marker:Dictionary)->void:
	var destination:=str(marker.destination)
	stage.player=marker.position
	stage._update_camera()
	check(stage._building_clear(stage.player,stage.player),destination+" real approach is clear")
	tap_space()
	await frames()
	check(demo.stage==stage and demo.suspended and demo.surface_service==Catalog.service_for(destination),destination+" opens expected actual service immediately")
	if demo.suspended:demo.escape()
	await frames()
	check(demo.stage==stage and not demo.suspended and stage.player.distance_to(marker.position)<1.,destination+" returns to exact approach")

func verify_layout(stage:Travel,layout:Dictionary,name:String)->void:
	check(stage.map_extent==xy(layout.extent),name+" uses authored extent")
	check(stage.landmarks.size()==layout.landmarks.size(),name+" exact landmark count")
	var collisions:Array=[]
	for o in layout.objects:
		var draw_bounds:=box(o.rect)
		check(draw_bounds.size.x>0 and draw_bounds.size.y>0 and draw_bounds.size.snapped(Vector2(2,2))==draw_bounds.size,name+" native footprint "+str(o.id))
		for c in o.collision:collisions.append(box(c))
	var expected:=20 if stage is Village else 35
	check(stage.inhabitants.actors.size()==expected,name+" exact population")
	for a in stage.inhabitants.actors:
		check(not stage.inhabitants._blocked(a.position),name+" resident on free ground")
	for marker in stage.landmarks:
		check(stage._settlement_ground(marker.position) and stage._building_clear(marker.position,marker.position),name+" free approach "+str(marker.destination))

func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	current_scene.open_destination("expedition")
	await frames()
	demo=current_scene.active
	demo.store.directory="user://settlement-native-proof-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	var town:Travel=demo.stage
	town.set_process(false)
	var town_data:=data("town")
	check(town.mode=="town" and town.player.distance_to(xy(town_data.entry))<1.,"New expedition at authored town entry")
	verify_layout(town,town_data,"Town")
	check(town_data.objects.any(func(o):return str(o.texture).contains("/Combat_Tree_")),"Town reuses native combat tree art")
	check(town_data.objects.filter(func(o):return str(o.texture).contains("/Combat_Wagon")).size()==2,"Two town cargo carts, not an overwhelming quantity")
	check(not town_data.objects.any(func(o):return str(o.texture).contains("/Garden_Kitchen_Croft") or str(o.texture).contains("/Garden_Apple_Orchard_Tree")),"No miniature ornamental gardens or artificial orchard trees")

	demo.run.minutes=720.
	demo._update_hud()
	await capture(town,"town-entry")
	check(town.native_layout.drain_flow.size()==5,"Town loads five native animated drainage strips")
	for flow:Dictionary in town.native_layout.drain_flow:
		var texture:=town._settlement_texture(flow.path)
		var dest:Rect2=flow.rect
		check(texture!=null and flow.frames==8 and flow.fps==5. and texture.get_size()==Vector2(dest.size.x/2.,dest.size.y*flow.frames/2.),"Native flow atlas and rect align: "+str(flow.path))
	put(town,Vector2(960,2500))
	town.elapsed=0.
	await capture(town,"drainage-phase-a")
	town.elapsed=.8
	await capture(town,"drainage-phase-b")

	var castle:Array=town_data.objects.filter(func(o):return str(o.texture).ends_with("Castle_North_Facade.png"))
	check(castle.size()==1,"Northern castle present exactly once")
	if castle.size()==1:
		var cb:=box(castle[0].bounds)
		check(not town._building_clear(cb.get_center(),cb.get_center()),"Closed castle facade is a physical obstacle")
		put(town,Vector2(cb.get_center().x,cb.end.y+200.))
		await capture(town,"castle-gate")
		put(town,Vector2(cb.position.x+250,cb.end.y+150.))
		await capture(town,"castle-wall")
	# The civic lawn and churchyard are actual authored world objects,
	# physical native footprints and one single baked solar shadow each.
	check(town.native_layout.by_id.has("town_gallows") and town.native_layout.by_id.has("town_stocks"),"Gallows and empty stocks installed on civic lawn")
	var graves:Array=town_data.objects.filter(func(o):return str(o.id).begins_with("town_grave_"))
	check(graves.size()==50 and graves.filter(func(o):return str(o.id).begins_with("town_grave_west_")).size()==22 and graves.filter(func(o):return str(o.id).begins_with("town_grave_east_")).size()==28,"Fifty grave sites occupy the two actual cathedral flanks")
	var cemetery_clear:=true
	var grave_types:Dictionary={}
	var grave_columns:Dictionary={}
	for grave:Dictionary in graves:
		var stem:=str(grave.texture).get_file().get_basename()
		grave_types[stem.substr(0,stem.rfind("_"))]=true
		grave_columns[int(grave.at[0])]=true
		for other:Dictionary in town_data.objects:
			if grave.id==other.id:continue
			for c:Array in grave.collision:
				for d:Array in other.collision:
					if box(c).intersects(box(d)):cemetery_clear=false
	check(cemetery_clear and grave_types.size()==5 and grave_columns.size()>16,"Scattered varied gravestones leave actual surrounding footprints unobstructed")
	put(town,Vector2(1040,1450))
	await capture(town,"gallows-stocks")
	put(town,Vector2(3100,1940))
	await capture(town,"west-cemetery")
	put(town,Vector2(4605,2040))
	await capture(town,"east-cemetery")
	# Town square centre of authored geographic plane, south of the bishop's close.
	put(town,Vector2(2688,2460))
	await capture(town,"market")
	for label:String in ["cathedral","hospital","jeweler"]:
		var marks:Array=town.landmarks.filter(func(m):return str(m.destination)==label)
		if marks.size()==1:
			put(town,marks[0].position+Vector2(0,96))
			await capture(town,"cloister" if label=="hospital" else label)
	demo.run.minutes=0.
	demo._update_hud()
	await capture(town,"town-night")
	demo.run.minutes=720.
	demo._update_hud()
	for marker:Dictionary in town.landmarks:
		if marker.destination!="world":
			await verify_service(town,marker)
	# Exit actual town gate by its normal action, visit an ordinary village.
	town.player=town.landmarks[3].position
	tap_space()
	await frames()
	check(demo.stage is World,"Town gate opens overland travel")
	if not demo.stage is World:
		quit(failures+1)
		return
	var world:World=demo.stage
	var ordinary:Array=world.landmarks.filter(func(m):return m.kind=="village" and m.id!="east")
	check(not ordinary.is_empty(),"Ordinary village remains on region")
	if ordinary.is_empty():
		quit(failures+1)
		return
	var site:Dictionary=ordinary[0]
	world.player=world.region.valid_arrival(site.position)
	var exact_return:=world.player
	world._update_camera()
	demo._travel(site.destination)
	await frames()
	check(demo.stage is Village,"Entered ordinary Village via real region route")
	if not demo.stage is Village:
		quit(failures+1)
		return
	var village:Village=demo.stage
	village.set_process(false)
	var village_data:=data("village")
	verify_layout(village,village_data,"Village")
	check(village_data.objects.filter(func(o):return str(o.texture).contains("/Combat_Tree_")).size()>=12,"Village uses actual combat-scene trees")
	check(village_data.objects.filter(func(o):return str(o.texture).contains("/Combat_Tree_Oak_")).size()>=15,"One dominant village tree species")
	check(village_data.objects.filter(func(o):return str(o.texture).contains("/Combat_Crate_Stack_")).size()>=10,"Many working crate stacks")
	check(village_data.objects.filter(func(o):return str(o.texture).contains("/Combat_Grain_Sacks_")).size()>=10,"Many grain sacks near working yards")
	check(village_data.objects.filter(func(o):return str(o.texture).contains("/Prop_04_HewnStone_Trough")).size()==4,"Four village watering troughs")
	var plant_keys:Array=["Village_Nettles_","Village_Broadleaf_Weeds_","Village_Dry_Grass_","Village_Bramble_","Village_Scraggy_Shrub_","Village_Fern_"]
	var plants:Array=village_data.objects.filter(func(o):return plant_keys.any(func(k):return str(o.texture).contains("/"+str(k))))
	check(plants.size()>=70 and plants.all(func(o):return o.collision.is_empty() and not o.occlude),"Low vegetation does not obstruct movement or vision")
	check(village_data.objects.filter(func(o):return str(o.texture).contains("/Combat_Wagon")).size()>=5,"Village uses scattered actual cargo carts")
	check(village_data.objects.filter(func(o):return str(o.id).begins_with("village_market_stall")).size()==4,"Four small market stalls")
	check(village.native_layout.by_id.has("village_market_well") and village.native_layout.by_id.has("village_church"),"Well and independent stone church implemented")
	check(not village_data.objects.any(func(o):return str(o.texture).contains("/Garden_")),"Village mini-gardens removed")

	await capture(village,"village-entry")
	put(village,Vector2(2112,1320))
	await capture(village,"village-market")
	put(village,Vector2(1850,820))
	await capture(village,"village-church")
	put(village,Vector2(3312,1920))
	await capture(village,"village-farmyards")
	for marker:Dictionary in village.landmarks:
		if marker.destination!="world":
			put(village,marker.position)
			await capture(village,"village-"+str(marker.destination))
			await verify_service(village,marker)
	village.player=village.landmarks[1].position
	tap_space()
	await frames()
	check(demo.stage is World and demo.stage.player.distance_to(exact_return)<1.,"Village exit restores precise overland position")
	print("Native settlement preview audit: %d checks, %d failures"%[checks,failures])
	quit(failures)
