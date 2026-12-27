extends SceneTree
# Actual expedition entry, both authored maps, native-pitch scenery, input,
# camera, physical clearance/fades and migration from the retired layout.
const Travel=preload("res://travel_view.gd")
const Village=preload("res://village_view.gd")
const World=preload("res://world_view.gd")
const Layout=preload("res://settlement_layout.gd")
const Bindings=preload("res://input_bindings.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames()->void:
	await process_frame
	await process_frame
func snap(label:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	await frames()
	await RenderingServer.frame_post_draw
	var target_dir:=OS.get_environment("SETTLEMENT_CAPTURE_DIR") if OS.has_environment("SETTLEMENT_CAPTURE_DIR") else OS.get_temp_dir()
	var path:=target_dir.path_join("settlement-scroll-"+label+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"Actual view "+label)
	print("CAPTURE ",path)
func walk(stage:Travel,key:Key,seconds:float)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=key
	event.pressed=true
	Input.parse_input_event(event)
	for i in roundi(seconds*60.):stage._process(1./60.)
	event=event.duplicate()
	event.pressed=false
	Input.parse_input_event(event)
func tap(key:Key)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=key
	event.pressed=true
	root.push_input(event,true)
	event.pressed=false
	root.push_input(event,true)
func wheel(button:MouseButton)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=true
	event.position=Vector2(640,360)
	event.global_position=event.position
	root.push_input(event,true)
	event.pressed=false
	root.push_input(event,true)
func click_screen(stage:Travel,screen:Vector2)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	event.position=stage.get_global_transform_with_canvas()*(screen*stage.size/Travel.MAP_SIZE)
	event.global_position=event.position
	root.push_input(event,true)
	event.pressed=false
	root.push_input(event,true)
# Independent per-native-texel oracle for actual building visibility. It does
# not call Travel's crop or its cached visibility decision.
var label_art:Dictionary={}
func building_in_view(stage:Travel,scenery:Dictionary,view:Rect2)->bool:
	var box:Rect2=scenery.rect
	if not box.intersects(view):return false
	if view.encloses(box):return true
	var key:String=scenery.path+str(scenery.get("texture_region",""))
	if not label_art.has(key):
		var image:=stage._settlement_texture(scenery.path).get_image()
		if scenery.has("texture_region"):image=image.get_region(Rect2i(scenery.texture_region))
		label_art[key]=image
	var image:Image=label_art[key]
	for y in range(maxi(0,floori((view.position.y-box.position.y)/2.)),mini(image.get_height(),ceili((view.end.y-box.position.y)/2.))):
		for x in range(maxi(0,floori((view.position.x-box.position.x)/2.)),mini(image.get_width(),ceili((view.end.x-box.position.x)/2.))):
			if image.get_pixel(x,y).a>0.:return true
	return false

func label_audit(stage:Travel)->bool:
	var view:=Rect2(stage.camera_offset,Travel.MAP_SIZE/stage.settlement_zoom)
	var expected:Array[String]=[]
	for marker:Dictionary in stage.landmarks:
		var doorway:Rect2=stage._marker_rect(marker.position)
		var scenery:Dictionary=stage.native_layout.by_id.get(marker.get("object_id",""),{})
		var shown:=view.intersects(doorway) or (not scenery.is_empty() and view.intersects(Rect2(scenery.rect))) if scenery.is_empty() or marker.destination=="world" else building_in_view(stage,scenery,view)
		if shown:expected.append(marker.label)
	var labels:=stage.settlement_labels()
	if labels.map(func(record):return record.marker.label)!=expected:return false
	for i in labels.size():
		var rect:Rect2=labels[i].rect
		if not Travel.SETTLEMENT_LABEL_AREA.encloses(rect) or rect.size.y!=24. or rect.position!=rect.position.snapped(Vector2(2,2)):return false
		for j in range(i):
			if Rect2(labels[j].rect).intersects(rect):return false
	return true
func zoomed_npc_hover(stage:Travel)->bool:
	var previous:=stage.player
	var pointer:=root.get_node("GamePointer")
	var previous_pointer:Vector2=pointer.pointer_position
	var previous_inside:bool=pointer.mouse_inside
	var found:=false
	for actor:Dictionary in stage.inhabitants.actors:
		var pose:Dictionary=actor.pose
		if pose.is_empty() or not pose.has("hover_mask"):continue
		stage.player=Vector2(actor.position)+Vector2(70.,35.)
		stage._update_camera()
		var foot:=Vector2(actor.position).snapped(Vector2(2,2))
		var start:=foot+Vector2(pose.offset)
		var mask:BitMap=pose.hover_mask
		for y in range(mask.get_size().y):
			for x in range(mask.get_size().x):
				if not mask.get_bit(x,y):continue
				var at:=start+Vector2(x,y)*2.+Vector2.ONE
				var screen:=stage.settlement_world_to_screen(at)
				if not Rect2(Vector2.ZERO,Travel.MAP_SIZE).has_point(screen) or not is_same(stage.hovered_npc(at),actor):continue
				pointer.pointer_position=stage.get_global_transform_with_canvas()*(screen*stage.size/Travel.MAP_SIZE)
				pointer.mouse_inside=true
				var plate:=stage.npc_nameplate(actor)
				var screen_foot:=stage.settlement_world_to_screen(foot)
				found=is_same(stage.pointer_npc(),actor) and plate.label==actor.display_name and Rect2(plate.rect).size.y==26. and Rect2(plate.rect).position.y>screen_foot.y
				if found:break
			if found:break
		if found:break
	stage.player=previous;stage._update_camera()
	pointer.pointer_position=previous_pointer;pointer.mouse_inside=previous_inside
	return found
func zoom_audit(stage:Travel,demo,label:String)->void:
	var original:=stage.player
	var marker:Dictionary=stage.landmarks.filter(func(v):return v.destination=="supplies" if stage is Village else v.destination=="jeweler")[0]
	stage.player=marker.position;stage._update_camera()
	var mounted:=stage.uses_horse()
	var inventory_gold:int=stage.inventory.gold
	check(stage.settlement_zoom==1.,label+" enters at the original 1x camera")
	wheel(MOUSE_BUTTON_WHEEL_DOWN);await frames()
	check(stage.settlement_zoom==.5,label+" actual wheel-down zooms out to one screen pixel per native texel")
	wheel(MOUSE_BUTTON_WHEEL_DOWN);await frames()
	check(stage.settlement_zoom==.5,label+" minimum zoom clamped")
	var remap:=Bindings.bindings().duplicate(true)
	check(Bindings.set_slot("zoom_in",1,[KEY_Z,0]).is_empty(),label+" zoom accepts actual remap")
	# Every zoom must maintain the precise world position and a stable
	# screen-space hit test for both the title and the service doorway.
	for expected:float in Travel.SETTLEMENT_ZOOMS:
		var physical:=stage.player
		if expected!=.5:
			if expected==2.:tap(KEY_Z)
			else:wheel(MOUSE_BUTTON_WHEEL_UP)
			await frames()
		check(stage.settlement_zoom==expected,label+" input reaches "+str(expected)+"x")
		check(stage.player==physical and stage.uses_horse()==mounted and stage.inventory.gold==inventory_gold,label+" zoom does not edit position, horse or inventory")
		var title:Array=stage.settlement_labels().filter(func(v):return v.marker.destination==marker.destination)
		check(title.size()==1 and stage._pointed_settlement_label(Rect2(title[0].rect).get_center()).get("destination","")==marker.destination,label+" service title tracks its world landmark at "+str(expected)+"x")
		var point:=stage.settlement_world_to_screen(marker.position)
		check(stage.settlement_screen_to_world(point).is_equal_approx(marker.position) and stage.settlement_world_to_screen(marker.position+Vector2(2,2))-point==Vector2(2,2)*expected,label+" pointer inverse and native pixel pitch at "+str(expected)+"x")
		await snap(label.to_lower()+"-zoom-"+str(expected).replace(".","_"))
		if expected==.5:
			var distant:=stage.settlement_labels().filter(func(v):return stage.player.distance_to(v.marker.position)>Travel.INTERACTION_RADIUS)
			check(not distant.is_empty(),label+" zoomed-out view labels distant services")
			if not distant.is_empty():
				click_screen(stage,Rect2(distant[0].rect).get_center());await frames()
				check(demo.stage==stage and not demo.suspended,label+" distant visible title cannot open service")
		check(zoomed_npc_hover(stage),label+" zoomed virtual pointer hits actual NPC sprite and fixed-size nameplate at "+str(expected)+"x")
		if title.size()==1:
			click_screen(stage,Rect2(title[0].rect).get_center());await frames()
			check(demo.stage==stage and demo.suspended and not demo.surface_service.is_empty(),label+" actual screen-space service click opens merchant at "+str(expected)+"x")
			if demo.suspended:
				wheel(MOUSE_BUTTON_WHEEL_DOWN);await frames()
				check(stage.settlement_zoom==expected,label+" merchant menu wheel does not zoom background")
				demo.escape();await frames();stage.set_process(false)
			check(demo.stage==stage and not demo.suspended and stage.settlement_zoom==expected,label+" returns preserving zoom")
		var labels_ok:=true
		var samples:=0
		for yy in range(0,int(stage.map_extent.y)+1,260):
			for xx in range(0,int(stage.map_extent.x)+1,320):
				stage.player=Vector2(xx,yy);stage._update_camera()
				labels_ok=labels_ok and label_audit(stage)
				samples+=1
		check(labels_ok,label+" every visible service label fully present, fixed-pitch and nonoverlapping across "+str(samples)+" camera positions at "+str(expected)+"x")
		stage.player=stage.map_extent;stage._update_camera()
		check(Rect2(Vector2.ZERO,stage.map_extent).encloses(stage.settlement_viewport()) and (stage.map_extent-stage.settlement_viewport().end).length()<2.,label+" far map boundary clamps at "+str(expected)+"x")
		stage.player=marker.position;stage._update_camera()
	wheel(MOUSE_BUTTON_WHEEL_UP);await frames()
	check(stage.settlement_zoom==3.,label+" maximum zoom clamped")
	Bindings.load_saved(remap)
	wheel(MOUSE_BUTTON_WHEEL_DOWN);wheel(MOUSE_BUTTON_WHEEL_DOWN);await frames()
	check(stage.settlement_zoom==1.,label+" wheel returns to default zoom")
	stage.player=original;stage._update_camera()
func label_edge_audit(stage:Travel,label:String)->void:
	var original_player:=stage.player
	var original_zoom:=stage.settlement_zoom
	stage.settlement_zoom=3.
	var span:=Travel.MAP_SIZE/stage.settlement_zoom
	var seen_marker_only:=false
	var seen_clear_corner:=false
	var seen_partial_art:=false
	var seen_offscreen:=false
	var exact:=true
	for marker:Dictionary in stage.landmarks:
		if marker.destination=="world" or marker.get("object_id","").is_empty():continue
		var art:Dictionary=stage.native_layout.by_id[marker.object_id]
		var box:Rect2=art.rect
		var anchors:=[box.position,box.end,Vector2(box.position.x,box.end.y),Vector2(box.end.x,box.position.y),Vector2(marker.position)]
		for anchor:Vector2 in anchors:
			for corner:Vector2 in [Vector2.ZERO,Vector2(1,0),Vector2(0,1),Vector2.ONE]:
				for shift:Vector2 in [Vector2(-12,-12),Vector2(12,12),Vector2(0,0)]:
					stage.player=anchor+(Vector2(.5,.5)-corner)*span+shift
					stage._update_camera()
					var view:=stage.settlement_viewport()
					var visible:=building_in_view(stage,art,view)
					var shown:=stage.settlement_labels().any(func(v):return v.marker.destination==marker.destination)
					exact=exact and visible==shown
					if not visible and view.intersects(stage._marker_rect(marker.position)):
						if not seen_marker_only:await snap(label.to_lower()+"-shop-marker-only")
						seen_marker_only=true
					if not visible and view.intersects(box):seen_clear_corner=true
					if visible and not view.encloses(box) and not view.intersects(stage._marker_rect(marker.position)):
						if not seen_partial_art:await snap(label.to_lower()+"-shop-partial-art")
						seen_partial_art=true
					if not visible and not view.intersects(box):seen_offscreen=true
	check(exact and seen_marker_only and seen_clear_corner and seen_partial_art and seen_offscreen,label+" actual camera edge witnesses: marker-only, transparent corner, facade-only and fully offscreen")
	stage.settlement_zoom=original_zoom;stage.player=original_player;stage._update_camera()

func open_lane(stage:Travel,direction:Vector2,distance:=320.)->Vector2:
	# Search the actual scrolling region, away from clamped camera sides
	# and on real safe ground, independently of the specific street plan.
	var area:=stage._walking_bounds()
	var x_bounds:=Vector2(maxf(area.position.x+70.,Travel.MAP_SIZE.x*.5+80.),minf(area.end.x-70.,stage.map_extent.x-Travel.MAP_SIZE.x*.5-80.))
	var y_bounds:=Vector2(maxf(area.position.y+70.,Travel.MAP_SIZE.y*.5+80.),minf(area.end.y-70.,stage.map_extent.y-Travel.MAP_SIZE.y*.5-80.))
	for y in range(ceili(y_bounds.x),floori(y_bounds.y),36):
		for x in range(ceili(x_bounds.x),floori(x_bounds.y),36):
			var start:=Vector2(x,y)
			if start.x+direction.x*distance>x_bounds.y or start.y+direction.y*distance>y_bounds.y:continue
			var clear:=true
			for j in range(0,ceili(distance)+8,8):
				var at:=start+direction*j
				if not stage._scenery_clear(at,at) or stage.inhabitants._blocked(at):clear=false;break
				if stage.inhabitants.actors.any(func(a):return Vector2(a.position).distance_to(at)<55.):clear=false;break
			if clear:return start
	return Vector2.INF
func layout(stage:Travel,label:String)->void:
	check(stage.layout_version()==Layout.VERSION and stage.map_extent.x>Travel.MAP_SIZE.x*2. and stage.map_extent.y>Travel.MAP_SIZE.y*2.,label+" authored human-scale extent in both axes")
	check(stage.inhabitants.actors.size()==(20 if stage is Village else 35),label+" exact resident count")
	check(stage.inhabitants.actors.all(func(a):return not stage.inhabitants._blocked(a.position)),label+" all resident feet clear")
	check(stage._settlement_scenery().size()>45 and not stage.native_layout.ground_tiles.is_empty(),label+" actual buildings and native ground tiles")
	var old:=stage.player
	stage.player=stage.map_extent*.5
	stage._update_camera()
	check(stage.camera_offset==((stage.map_extent-Travel.MAP_SIZE)*.5).snapped(Vector2(2,2)),label+" camera follows both axes exactly")
	stage.player=stage.map_extent
	stage._update_camera()
	check(stage.camera_offset==stage.map_extent-Travel.MAP_SIZE,label+" far camera clamps without exposing void")
	stage.player=old
	stage._update_camera()
	var dimensions:=true
	for scenery:Dictionary in stage._settlement_scenery():
		var texture:=stage._settlement_texture(scenery.path)
		var box:=stage._scenery_rect(scenery)
		dimensions=dimensions and texture!=null and box.size==texture.get_size()*2. and box.position==Vector2(scenery.at)-Vector2(scenery.anchor)*2. and box.position==box.position.snapped(Vector2(2,2))
	for tile:Dictionary in stage.native_layout.ground_tiles:
		var texture:=stage._settlement_texture(tile.path)
		dimensions=dimensions and texture!=null and Rect2(tile.rect).size==texture.get_size()*2. and Rect2(tile.rect).position==Rect2(tile.rect).position.snapped(Vector2(2,2))
	check(dimensions,label+" every actual sprite and ground tile uses the exact native 2-world-unit pitch and anchor")
	check(stage.landmarks.all(func(v):return stage._scenery_clear(v.approach,v.approach)),label+" all physically clear service approaches")
	var real_shops:=true
	for site:Dictionary in stage.landmarks:
		if site.destination=="world":continue
		var house:Dictionary=stage.native_layout.by_id.get(site.object_id,{})
		real_shops=real_shops and not house.is_empty() and stage._scenery_rect(house).has_area()
	check(real_shops,label+" services physically assigned to new houses")
func obstacle_audit(stage:Travel)->void:
	var site:Dictionary=stage.landmarks.filter(func(v):return v.destination=="weaponsmith")[0]
	var house:Dictionary=stage.native_layout.by_id[site.object_id]
	var at:Vector2=site.approach
	stage.player=at
	stage._move_settlement_player(Rect2(house.bounds).get_center())
	check(stage._scenery_clear(stage.player,stage.player) and not Rect2(house.bounds).has_point(stage.player),"Actual swept foot movement cannot enter a house footprint")
	check(stage.player.distance_to(at)<at.distance_to(Rect2(house.bounds).get_center()),"Swept movement stops before facade rather than teleporting")
	# Interior point blocks both a foot actor and oriented mount capsule.
	var solid:=Rect2(house.bounds).get_center()
	check(not stage._scenery_clear(solid,solid) and not stage._scenery_clear(solid,solid,true,Vector2.RIGHT),"Real house collides with both foot and mounted actors")
func fade_witness(stage:Travel)->bool:
	for scenery:Dictionary in stage._settlement_scenery():
		if not scenery.occlude or not Rect2(scenery.bounds).has_area():continue
		var box:=stage._scenery_rect(scenery)
		var floor_box:Rect2=scenery.bounds
		for y in range(ceili(box.position.y+75.),floori(floor_box.position.y-12.),18):
			for x in range(ceili(box.position.x+20.),floori(box.end.x-20.),18):
				var at:=Vector2(x,y)
				if not stage._scenery_clear(at,at) or not stage._scenery_opaque_at(scenery,at-Vector2(0,35)):continue
				stage.player=at;stage._update_camera();stage.scenery_fades.clear()
				stage._advance_scenery_fades(.06)
				var first:=float(stage.scenery_fades.get(scenery.id,1.))
				if first>=1. or first<=Travel.OCCLUSION_ALPHA:continue
				stage._advance_scenery_fades(.2)
				return is_equal_approx(float(stage.scenery_fades.get(scenery.id,1.)),Travel.OCCLUSION_ALPHA)
	return false
func click_at(stage:Travel,point:Vector2)->void:
	var mouse:=InputEventMouseButton.new()
	mouse.button_index=MOUSE_BUTTON_LEFT
	mouse.pressed=true
	var local:Vector2=(point-stage.camera_offset)*stage.size/Travel.MAP_SIZE
	mouse.position=stage.get_global_transform_with_canvas()*local
	mouse.global_position=mouse.position
	stage._unhandled_input(mouse)
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	check(Layout.manifests.is_empty(),"Main menu does not load settlement manifests or art")
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://settlement-scroll-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo.run.minutes=720.
	demo._update_hud()
	var town:Travel=demo.stage
	town.set_process(false)
	if town.layout_version()==0:
		check(false,"Town native layout unavailable");quit(failures);return
	check(town.scenery_textures.size()<town._settlement_scenery().size()+town.native_layout.ground_tiles.size(),"Settlement texture work is culled on entry")
	check(town.player==Travel.town_entry_position() and demo.run.settlement_layout_version==Layout.VERSION,"Fresh expedition begins at authored town entrance and checkpoints layout version")
	layout(town,"Town")
	check(town.landmarks.size()==13 and town.landmarks.map(func(v):return v.destination)==["shop","supplies","tavern","world","weaponsmith","tailor","saddler","jeweler","apothecary","chandler","general_goods","cathedral","hospital"],"All Town service markers and original indices registered")
	await snap("town-entry")
	await zoom_audit(town,demo,"Town")
	await label_edge_audit(town,"Town")
	obstacle_audit(town)
	for movement:Array in [[Vector2.RIGHT,KEY_D,"horizontally"],[Vector2.DOWN,KEY_S,"vertically"]]:
		var lane:=open_lane(town,movement[0])
		check(lane.is_finite(),"Find clear real Town lane "+movement[2])
		if not lane.is_finite():continue
		town.player=lane;town._update_camera()
		var before_camera:=town.camera_offset
		walk(town,movement[1],1.15)
		check((town.player-lane).dot(movement[0])>230. and (town.camera_offset-before_camera).dot(movement[0])>220.,"Actual keyboard moves and scrolls the town "+movement[2])
	town.player=Travel.service_position("hospital");town._update_camera();await snap("town-civic")
	town.player=Travel.service_position("general_goods");town._update_camera();await snap("town-market")
	town.player=Travel.service_position("jeweler");town._update_camera();await snap("town-trade")
	var received:Array[String]=[]
	town.navigate.disconnect(demo._queue_travel)
	town.navigate.connect(func(id:String):received.append(id))
	click_at(town,town.landmarks[7].position)
	check(received==["jeweler"],"Scrolled pointer click translates back to actual service world position")
	town.clear_pending_entry()
	var jeweler:Dictionary=town.native_layout.by_id[town.landmarks[7].object_id]
	var target:=Vector2.INF
	var draw_box:=town._scenery_rect(jeweler)
	for y in range(ceili(draw_box.position.y),floori(draw_box.end.y),8):
		for x in range(ceili(draw_box.position.x),floori(draw_box.end.x),8):
			var point:=Vector2(x,y)
			if Rect2(town.camera_offset,Travel.MAP_SIZE).has_point(point) and not town._marker_rect(town.landmarks[7].position).grow(9.).has_point(point) and town._scenery_opaque_at(jeweler,point) and town._pointed_landmark(point).get("destination","")=="jeweler":target=point;break
		if target.is_finite():break
	if target.is_finite():click_at(town,target)
	check(received==["jeweler","jeweler"],"Opaque facade itself enters its real shop beyond old marker rectangle")
	town.clear_pending_entry()
	# Overlay a duplicate actual opaque wall crop at the same pixels as a
	# near foreground surface. Marker is outside this witness: the layer
	# alone must prevent an otherwise eligible shop click.
	if target.is_finite():
		var foreground:=jeweler.duplicate(true)
		foreground.id="foreground-click-witness";foreground.sort_y=float(jeweler.sort_y)+1.
		town.settlement_scenery.append(foreground)
		check(town._pointed_landmark(target).is_empty(),"Opaque unrelated foreground scenery prevents clicking through to a shop")
		town.scenery_fades[foreground.id]=Travel.OCCLUSION_ALPHA
		check(town._pointed_landmark(target).get("destination","")=="jeweler","Faded foreground reveals the same shop facade for picking")
		town.scenery_fades.erase(foreground.id);town.settlement_scenery.pop_back()
	else:
		check(false,"Opaque foreground click witness available")
	town.player=Travel.town_entry_position();town._update_camera()
	check(town._pointed_landmark(target).is_empty(),"Distant shop facade cannot be entered through a click")
	check(fade_witness(town),"Foreground sprite smoothly fades over actual occluded player pixels")
	await snap("town-fade")
	var faded:=town.scenery_fades.keys()
	town.player=Travel.service_position("jeweler");town._update_camera();town._advance_scenery_fades(.3)
	check(faded.all(func(id):return not town.scenery_fades.has(id)),"Opacity recovers after leaving obstruction")
	var castles:Array=town._settlement_scenery().filter(func(v):return String(v.path).to_lower().contains("castle_north"))
	check(castles.size()==1,"North side includes dedicated castle facade and gate")
	if not castles.is_empty():
		var castle:Dictionary=castles[0]
		town.player=town._safe_position(Vector2(castle.bounds.get_center().x,castle.bounds.end.y+94.));town._update_camera();await snap("town-castle")
	# Native positions survive direct resume and checkpoint without reprojecting.
	var far:=Travel.service_position("hospital")
	demo._open_surface("town",far);await frames()
	check(demo.stage.player==far and demo.stage.camera_offset==(far-Travel.MAP_SIZE*.5).clamp(Vector2.ZERO,demo.stage.map_extent-Travel.MAP_SIZE).snapped(Vector2(2,2)),"Native far settlement restoration begins on the right camera")
	demo.run.map_position=Vector2(587,339)
	demo.run.erase("settlement_layout_version")
	demo.run.horse_owned=true
	demo.run.settlement_mount={"location":"town","position":Vector2(587,400),"heading":Vector2.RIGHT,"graze_delay":1.}
	demo._restore_location();await frames()
	town=demo.stage;town.set_process(false)
	check(town.player.distance_to(Travel.service_position("shop"))<150. and town._scenery_clear(town.player,town.player) and town.parked_mount.is_finite() and town._scenery_clear(town.parked_mount,town.parked_mount,true,town.parked_mount_heading) and demo.run.settlement_layout_version==Layout.VERSION,"Legacy player/shop vicinity and parked horse safely migrate once")
	var restored_at:=town.player
	var restored_mount:=town.parked_mount
	demo._restore_location();await frames()
	check(demo.stage.player==restored_at and demo.stage.parked_mount==restored_mount,"Following resume preserves migrated player and parked mount exactly")
	demo.run.horse_owned=false
	demo._travel("world");await frames()
	var world:World=demo.stage
	var site:Dictionary=world.landmarks.filter(func(v):return v.kind=="village" and v.id!="east")[0]
	world.player=world.region.valid_arrival(site.position)
	var return_at:Vector2=world.player
	demo._travel(site.destination);await frames()
	var village:Village=demo.stage
	village.set_process(false)
	layout(village,"Village")
	await snap("village-entry")
	await zoom_audit(village,demo,"Village")
	await label_edge_audit(village,"Village")
	village.player=village.landmarks[2].approach;village._update_camera();await snap("village-far")
	village.player=village.landmarks[1].position
	tap(KEY_SPACE);await frames()
	check(demo.stage is World and demo.stage.player==return_at,"Village exit restores exact original overland coordinate")
	world=demo.stage
	var east:Dictionary=world.landmarks.filter(func(v):return v.kind=="village" and v.id=="east")[0]
	world.player=east.position
	demo._travel(east.destination);await frames()
	check(demo.stage is Village and demo.stage.is_leper_testing() and demo.stage.inhabitants.actors.size()==20 and demo.stage.inhabitants.actors.all(func(a):return a.role=="leper"),"Village D still owns its 20 dedicated test lepers")
	if demo.stage is Village:await snap("village-d")
	print("Settlement scrolling audit: %d checks, %d failures"%[checks,failures])
	quit(failures)
