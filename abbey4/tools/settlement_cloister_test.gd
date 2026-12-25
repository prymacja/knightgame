extends SceneTree
# Actual town/village geometry, visible service routing and whole-sprite
# alpha fade witnesses on the new cloister, cathedral and ordinary houses.
const Travel=preload("res://travel_view.gd")
const Village=preload("res://village_view.gd")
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
func tap(code:Key)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code;event.keycode=code;event.pressed=true
	root.push_input(event,true)
	event.pressed=false;root.push_input(event,true)
func marker(stage:Travel,id:String)->Dictionary:
	var matches:=stage.landmarks.filter(func(v):return v.destination==id)
	return matches[0] if matches.size()==1 else {}
func facade(stage:Travel,id:String)->Dictionary:
	return stage.native_layout.get("by_id",{}).get(marker(stage,id).get("object_id",""),{})
func alpha_witness(stage:Travel,object:Dictionary)->Vector2:
	if object.is_empty() or not object.occlude:return Vector2.INF
	var box:=stage._scenery_rect(object)
	var valid_area:=stage._walking_bounds().intersection(Rect2(box.position,box.size+Vector2(0,66.)))
	if not valid_area.has_area():return Vector2.INF
	var texture:=stage._settlement_texture(object.path)
	if texture==null:return Vector2.INF
	var pixels:=texture.get_image()
	# Independently sample actual source alpha at torso/head height; only
	# physical walkable feet, not the roof collider or a debug teleport.
	for y in range(ceili(valid_area.position.y+8),floori(minf(valid_area.end.y,float(object.sort_y))),12):
		for x in range(ceili(valid_area.position.x+8),floori(valid_area.end.x-8),12):
			var feet:=Vector2(x,y).snapped(Vector2(2,2))
			if not stage._scenery_clear(feet,feet):continue
			for h in [10.,27.,48.,66.]:
				var native:=Vector2i(((feet-Vector2(0,h)-box.position)/2.).floor())
				if Rect2i(Vector2i.ZERO,pixels.get_size()).has_point(native) and pixels.get_pixelv(native).a>.35:return feet
	return Vector2.INF
func exposed_witness(stage:Travel,object:Dictionary)->Vector2:
	# Stay in the same viewport as the faded witness to test interpolation
	# back to opacity, rather than resetting it merely through culling.
	var view:=Rect2(stage.camera_offset,Travel.MAP_SIZE)
	for y in range(ceili(view.position.y+80),floori(view.end.y-80),24):
		for x in range(ceili(view.position.x+60),floori(view.end.x-60),24):
			var feet:=Vector2(x,y)
			if not stage._scenery_clear(feet,feet):continue
			if feet.y>=float(object.sort_y):return feet
			var blocked:=false
			for h in [10.,27.,48.,66.]:
				for dx in [-12.,0.,12.]:
					if stage._scenery_opaque_at(object,feet+Vector2(dx,-h)):blocked=true;break
				if blocked:break
			if not blocked:return feet
	return Vector2.INF
func snapshot(stage:Travel,name:String)->Image:
	if DisplayServer.get_name()=="headless":return null
	stage.queue_redraw();await frames();await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image!=null and "--preview" in OS.get_cmdline_user_args():
		var folder:=OS.get_environment("SETTLEMENT_CAPTURE_DIR") if OS.has_environment("SETTLEMENT_CAPTURE_DIR") else OS.get_temp_dir()
		var path:=folder.path_join("settlement-native-cloister-"+name+".png")
		check(image.save_png(path)==OK,"Actual framebuffer capture "+name)
		print("CAPTURE ",path)
	return image
func fade_audit(stage:Travel,object:Dictionary,feet:Vector2,label:String)->void:
	check(feet.is_finite(),label+" independently found opaque foreground pixels above walkable player feet")
	if not feet.is_finite():return
	stage.player=feet;stage._update_camera();stage.scenery_fades.clear()
	# With the same player, viewport and actual sprite, compare an opaque
	# frame against the true faded frame, not an isolated source preview.
	var before:=await snapshot(stage,label+"-opaque")
	stage._advance_scenery_fades(.06)
	var partial:=float(stage.scenery_fades.get(object.id,1.))
	check(is_equal_approx(partial,1.-Travel.OCCLUSION_SPEED*.06) and partial>Travel.OCCLUSION_ALPHA,label+" opacity eases, not an instantaneous/dithered disappearance")
	stage._advance_scenery_fades(.2)
	check(is_equal_approx(float(stage.scenery_fades.get(object.id,1.)),Travel.OCCLUSION_ALPHA),label+" full building reaches smooth 24% alpha")
	var faded:=await snapshot(stage,label+"-faded")
	if before!=null and faded!=null:
		var box:=stage._scenery_rect(object).intersection(Rect2(stage.camera_offset,Travel.MAP_SIZE))
		var screen:=Rect2i((box.position-stage.camera_offset)*Vector2(before.get_size())/Travel.MAP_SIZE,box.size*Vector2(before.get_size())/Travel.MAP_SIZE)
		var diff:=0
		for y in range(screen.position.y,screen.end.y,8):
			for x in range(screen.position.x,screen.end.x,8):
				if x<0 or y<0 or x>=before.get_width() or y>=before.get_height():continue
				if before.get_pixel(x,y)!=faded.get_pixel(x,y):diff+=1
		check(diff>30,label+" real framebuffer changes across the foreground sprite")
	var exposed:=exposed_witness(stage,object)
	check(exposed.is_finite(),label+" open visible-foot witness for smooth recovery")
	if not exposed.is_finite():return
	stage.player=exposed
	stage._advance_scenery_fades(.06)
	var recovering:=float(stage.scenery_fades.get(object.id,1.))
	check(is_equal_approx(recovering,Travel.OCCLUSION_ALPHA+Travel.OCCLUSION_SPEED*.06) and recovering<1.,label+" opacity recovers gradually without snapping")
	stage._advance_scenery_fades(.2)
	check(not stage.scenery_fades.has(object.id),label+" complete opacity restored on unobstructed ground")
func ordinary_fade(stage:Travel,label:String)->void:
	var object:Dictionary={}
	var feet:=Vector2.INF
	for candidate:Dictionary in stage._settlement_scenery():
		var file:=String(candidate.path).get_file()
		if not candidate.occlude or not (file.begins_with("Urban_") or file.begins_with("Town_") or file.begins_with("Village_")):continue
		feet=alpha_witness(stage,candidate)
		if feet.is_finite():object=candidate;break
	await fade_audit(stage,object,feet,label)
func visible_labels()->Array:
	if not is_instance_valid(demo.dialog):return []
	return demo.dialog.find_children("*","Label",true,false).filter(func(v):return v.visible and not v.text.is_empty()).map(func(v):return v.text)
func menu_buttons()->Array:
	return demo.dialog.find_children("*","Button",true,false) if is_instance_valid(demo.dialog) else []
func stub_audit(town:Travel,key_code:Key)->void:
	var site:=marker(town,"hospital")
	town.player=site.approach;town._update_camera()
	var at:=town.player
	var gold:int=demo.inventory.gold
	var health:float=demo.run.hp
	var followers:Array=demo.run.followers.duplicate(true)
	tap(key_code);await frames()
	var buttons:=menu_buttons()
	check(demo.stage==town and demo.suspended and demo.surface_service=="hospital" and not is_instance_valid(town.prompt_layer),str(key_code)+" enters Cloister immediately through actual existing hospital route")
	check(buttons.map(func(v):return v.text)==["Hospital","Orphanage","Back"] and visible_labels()==["Cloister"] and demo.armorer_buttons.is_empty() and not demo.equipment_allowed(),"Cloister has only its title, two placeholder destinations and Back, no invented gameplay")
	if buttons.size()!=3:
		if demo.suspended:demo.escape();await frames()
		return
	for index in 2:
		var title:String=["Hospital","Orphanage"][index]
		buttons=menu_buttons()
		if buttons.size()!=3:check(false,"Cloister options still present");break
		buttons[index].pressed.emit();await frames()
		var inner:=menu_buttons()
		check(demo.stage==town and demo.suspended and demo.surface_service=="cloister_"+title.to_lower() and visible_labels()==[title] and inner.size()==1 and inner[0].text=="Back" and demo.armorer_buttons.is_empty() and not demo.equipment_allowed(),title+" is only a titled Back stub")
		if index==0 and inner.size()==1:inner[0].pressed.emit()
		else:tap(KEY_ESCAPE)
		await frames()
		check(demo.stage==town and demo.suspended and demo.surface_service=="hospital" and visible_labels()==["Cloister"] and town.player==at,title+" Back/Escape returns to Cloister, not the town")
	if demo.suspended:demo.escape();await frames()
	check(demo.stage==town and not demo.suspended and town.player==at and demo.inventory.gold==gold and demo.run.hp==health and demo.run.followers==followers,"Cloister Back preserves exact approach, inventory, health and followers")
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	demo=current_scene.active
	demo.store.directory="user://settlement-cloister-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false)
	var town:Travel=demo.stage;town.set_process(false)
	demo.run.minutes=720.;demo._update_hud()
	var cloister:=marker(town,"hospital")
	var church:=marker(town,"cathedral")
	var cloister_art:=facade(town,"hospital")
	var cathedral_art:=facade(town,"cathedral")
	check(not cloister.is_empty() and not church.is_empty() and town.landmarks.size()==13 and town.landmarks[12].destination=="hospital" and Catalog.LABELS.hospital=="Cloister" and cloister.label=="Cloister" and church.label=="Cathedral","Separate Cloister visible service retains the original hospital destination and landmark index")
	check(town.landmarks.filter(func(v):return v.label=="Cloister").size()==1 and town.landmarks.all(func(v):return v.label!="Hospital"),"Town has one Cloister marker and no duplicate Hospital label")
	check(not cloister_art.is_empty() and not cathedral_art.is_empty() and cloister_art.id!=cathedral_art.id and String(cloister_art.path).to_lower().contains("cloister") and Rect2(cloister_art.bounds).has_area(),"Actual distinct Cloister geometry, not a relabelled cathedral or ordinary house")
	if cloister_art.is_empty() or cathedral_art.is_empty():quit(failures+1);return
	var c:Rect2=cloister_art.bounds
	var near:Rect2=cathedral_art.bounds
	var gap:=Vector2(maxf(0.,maxf(c.position.x-near.end.x,near.position.x-c.end.x)),maxf(0.,maxf(c.position.y-near.end.y,near.position.y-c.end.y)))
	check(not c.intersects(near) and gap.length()<650. and town._scenery_clear(cloister.approach,cloister.approach),"Separate Cloister footprint is near the cathedral and has a real walkable approach")
	await stub_audit(town,KEY_SPACE)
	await stub_audit(town,KEY_ENTER)
	# A historical save that names the old standalone service normalizes
	# back to the real settlement and the new Cloister landing page.
	demo.run.location="hospital";demo._restore_location();await frames()
	town=demo.stage;town.set_process(false)
	check(demo.run.location=="town" and demo.surface_service=="hospital" and town.player==Travel.service_position("hospital") and visible_labels()==["Cloister"],"Legacy saved hospital location resumes at the new Cloister with the original route ID")
	demo._leave_supplies()
	await fade_audit(town,cloister_art,alpha_witness(town,cloister_art),"cloister")
	await fade_audit(town,cathedral_art,alpha_witness(town,cathedral_art),"cathedral")
	await ordinary_fade(town,"town-house")
	demo.run.village_id="west";demo._open_surface("village",Village.entry_position("west"));await frames()
	var village:Village=demo.stage;village.set_process(false)
	await ordinary_fade(village,"village-house")
	print("Settlement Cloister audit: %d checks, %d failures"%[checks,failures])
	quit(failures)
