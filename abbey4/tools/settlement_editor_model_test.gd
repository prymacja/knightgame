extends SceneTree
# Run after the production editor catalogue and native terrain assets are built.
# This test deliberately uses a distinct local override namespace, never the
# player's editor data or expedition slots.
const Model=preload("res://settlement_editor_model.gd")
const Layout=preload("res://settlement_layout.gd")
const Travel=preload("res://travel_view.gd")
var checks:=0
var failures:=0
var demo
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames()->void:
	await process_frame
	await process_frame
func snap(name:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	await RenderingServer.frame_post_draw
	var folder:=OS.get_environment("SETTLEMENT_CAPTURE_DIR") if OS.has_environment("SETTLEMENT_CAPTURE_DIR") else OS.get_temp_dir()
	var path:=folder.path_join("settlement-editor-model-"+name+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"Saved actual edited settlement screenshot "+name)
	print("CAPTURE ",path)
func signature(stage:Travel)->Array:
	var people:Array=[]
	for actor:Dictionary in stage.inhabitants.actors:
		people.append([actor.get("name"),actor.get("role"),actor.get("offer_id"),actor.get("look")])
	return people.duplicate(true)
func location_for(stage:Travel)->Vector2:
	for at:Vector2 in stage.inhabitants.resident_spawns:
		if at.distance_to(stage.player)<180.:continue
		if stage.landmarks.any(func(m):return at.distance_to(m.position)<140.):continue
		if stage._scenery_clear(at,at,true,Vector2.DOWN):return at
	return Vector2.INF
func label_edge_camera(stage:Travel,service:Dictionary)->Vector2:
	var scenery:Dictionary=stage.native_layout.by_id[service.object_id]
	var art:=stage._settlement_texture(scenery.path).get_image()
	if scenery.has("texture_region"):art=art.get_region(Rect2i(scenery.texture_region))
	var used:=art.get_used_rect()
	var y:=used.position.y
	while y<used.end.y and art.get_pixel(used.end.x-1,y).a<=0.:y+=1
	var box:Rect2=scenery.rect
	# Camera left edge meets exactly the old rightmost opaque texel's end.
	# Shifting real art four units east exposes it while the marker may
	# have been visible throughout.
	return Vector2(box.position.x+used.end.x*2.,box.position.y+y*2.-100.).snapped(Vector2(2,2))

func service_has_label(stage:Travel,service:Dictionary,at:Vector2)->bool:
	var zoom:=stage.settlement_zoom
	var camera:=stage.camera_offset
	stage.settlement_zoom=3.;stage.camera_offset=at
	var shown:=stage.settlement_labels().any(func(v):return v.marker.object_id==service.object_id)
	stage.settlement_zoom=zoom;stage.camera_offset=camera
	return shown

func check_model(mode:String,stage:Travel)->void:
	var model:=Model.new()
	if not model.open(mode):check(false,mode+" catalogue: "+model.last_error);return
	var original:=model.data.duplicate(true)
	check(model.validate(),mode+" authored service/entry routes valid "+model.last_error)
	check(model.data.objects.all(func(o):return model.catalog.has(model.asset_key(o)) and not model.pose_for(model.asset_key(o),model.rotation(o)).is_empty()),mode+" every deployed sprite resolves to actual catalogue pose")
	var service:Dictionary=model.data.landmarks[0]
	var object:=model.record(service.object_id)
	var position:=Layout.vector(object.at)
	var previous:=Layout.vector(service.position)
	check(not model.remove(object.id),mode+" protected service cannot be deleted")
	model.begin_transaction()
	check(model.move(object.id,position+Vector2(2,2)) and model.move(object.id,position+Vector2(4,4)),mode+" two drag updates within one transaction")
	model.commit_transaction()
	check(Layout.vector(model.data.landmarks[0].position)==previous+Vector2(4,4),mode+" service approach follows the same building")
	check(model.undo() and model.data==original and not model.can_undo(),mode+" whole drag undone once")
	check(model.redo() and Layout.vector(model.record(object.id).at)==position+Vector2(4,4),mode+" drag redo exact")
	model.undo()
	model.begin_transaction();model.move(object.id,position+Vector2(2,2));model.cancel_transaction()
	check(model.data==original and not model.dirty,mode+" cancelled drag exact original")
	var key:="Village_Wattle_Fence_Low" if mode=="village" else "Combat_Barrel"
	if mode=="village":
		var fence:Dictionary=model.catalog.get(key,{})
		check(fence.get("category")=="Fences and walls" and fence.get("poses",[]).size()==8,"Low wicker fence is a placeable eight-direction native editor asset")
	var pose:Dictionary=model.catalog.get(key,{}).get("poses",[{}])[0]
	if pose.is_empty():check(false,mode+" required asset in catalogue");return
	var angle:=int(pose.rotation)
	var at:=location_for(stage)
	if not at.is_finite():check(false,mode+" no open placement area");return
	var id:=model.place(key,angle,at)
	check(not id.is_empty() and Layout.vector(model.record(id).at)==at.snapped(Vector2(2,2)),mode+" new object native snapped")
	var copy:=model.duplicate(id)
	check(not copy.is_empty() and copy!=id and model.remove(copy),mode+" duplicate and delete")
	check(not model.move(id,Vector2(-20,-20)),mode+" cannot move outside map")
	check(model.rotate(id) and model.rotation(model.record(id))!=angle,mode+" rotate to authored direction")
	model.rotate(id,-1)
	# Intentionally cover the entrance: invalid save must not publish.
	var original_at:=Layout.vector(model.record(id).at)
	check(model.move(id,Layout.vector(model.data.entry)),mode+" tentative obstructing edit in memory")
	check(not model.validate() and not model.save(),mode+" blocked entry cannot be published")
	check(not FileAccess.file_exists(Layout.override_path(mode)),mode+" failed save leaves original untouched")
	model.move(id,original_at)
	var packed_id:=""
	var packed_origin:=Vector2.INF
	for key_name:String in model.catalog:
		if not key_name.begins_with("Combat_"):continue
		for candidate:Dictionary in model.catalog[key_name].poses:
			if not candidate.has("texture_region") or Layout.rect(candidate.bounds).size.length()>220.:continue
			for point:Vector2 in stage.inhabitants.resident_spawns:
				if point.distance_to(original_at)<120. or point.distance_to(stage.player)<180.:continue
				if stage.landmarks.any(func(m):return point.distance_to(m.position)<140.):continue
				if not stage._scenery_clear(point,point,true,Vector2.DOWN):continue
				packed_id=model.place(key_name,int(candidate.rotation),point)
				if not packed_id.is_empty():
					if model.validate():packed_origin=point;break
					model.remove(packed_id);packed_id=""
			if not packed_id.is_empty():break
		if not packed_id.is_empty():break
	check(not packed_id.is_empty(),mode+" authored atlas-region pose available and placed")
	check(model.append_terrain_stroke({"material":"dirt","width":32.,"points":[[at.x-20.,at.y-20.],[at.x+20.,at.y-20.]]}),mode+" terrain stroke in history")
	var stroke_count:int=model.data.terrain_strokes.size()
	check(model.undo() and model.data.terrain_strokes.size()==stroke_count-1 and model.redo(),mode+" one-transaction terrain undo/redo")
	# Place player directly on the new obstacle to exercise live relocation.
	stage.player=at;stage.facing=Vector2.DOWN
	# Existing parked mount must survive even when its old ground becomes
	# occupied by the new atlas prop. Existing actor records remain live.
	var old_owned:=stage.horse_owned
	stage.set_horse_owned(true)
	var old_parked:=stage.parked_mount
	if packed_origin.is_finite():stage.parked_mount=packed_origin;stage.parked_mount_heading=Vector2.DOWN;stage.parked_mount_delay=2.5
	stage._sync_mount_contacts()
	var people:=signature(stage)
	var edge:=label_edge_camera(stage,service)
	check(not service_has_label(stage,service,edge),mode+" old shop artwork beyond the camera hides the title")
	check(model.move(object.id,position+Vector2(4,4)),mode+" small protected shop movement included in editor save")
	var count:=stage.inhabitants.actors.size()
	var offers:Array=demo.hire_offers.duplicate(true)
	check(model.save(),mode+" validated native terrain + object revision published "+model.last_error)
	if not FileAccess.file_exists(Layout.override_path(mode)):return
	check(Layout.read(mode).by_id.has(id),mode+" effective loader reads published revision")
	check(stage.reload_settlement_layout() and stage.native_layout.by_id.has(id),mode+" actual live settlement sees edited map immediately")
	check(service_has_label(stage,service,edge),mode+" moved shop enters cropped viewport and title immediately follows live edition")
	check(stage.player!=at and stage._scenery_clear(stage.player,stage.player,stage.uses_horse(),stage.facing),mode+" obstructed player safely recovered")
	check(stage.inhabitants.actors.size()==count and signature(stage)==people and demo.hire_offers==offers,mode+" existing residents and hiring roster preserved")
	var moved:Dictionary=stage.native_layout.by_id[id]
	check(not stage._scenery_clear(moved.at,moved.at),mode+" new real collision active")
	var tex:=stage._scenery_texture(moved)
	check(tex!=null and stage._scenery_rect(moved).size==tex.get_size()*2.,mode+" actual native texture dimensions")
	if not packed_id.is_empty():
		var packed:Dictionary=stage.native_layout.by_id[packed_id]
		var sub:=stage._scenery_texture(packed)
		check(sub is AtlasTexture and sub.get_size()*2.==Rect2(packed.rect).size,mode+" exact atlas subregion draw registration")
		var point:=Rect2(packed.rect).position
		var page:=stage._settlement_texture(packed.path).get_image().get_region(Rect2i(packed.texture_region))
		var tested:=false
		for y in range(page.get_height()):
			for x in range(page.get_width()):
				if page.get_pixel(x,y).a<=.35:continue
				tested=stage._scenery_opaque_at(packed,point+Vector2(x,y)*2.+Vector2.ONE);break
			if tested:break
		check(tested,mode+" actual region alpha hit-test")
		check(stage.horse_owned and stage.parked_mount.is_finite() and stage.parked_mount!=packed_origin and stage._scenery_clear(stage.parked_mount,stage.parked_mount,true,stage.parked_mount_heading),mode+" obstructed parked horse safely recovered")

	stage._update_camera();stage.queue_redraw()
	await snap(mode)
	var reopened:=Model.new()
	check(reopened.open(mode) and reopened.record(id).id==id and reopened.data.terrain_strokes.size()==stroke_count,mode+" durable edit and terrain reopen")
	check(reopened.reset_defaults() and reopened.save() and not FileAccess.file_exists(Layout.override_path(mode)),mode+" explicit Reset+Save restores original manifest")
	check(stage.reload_settlement_layout() and not stage.native_layout.by_id.has(id),mode+" reset effective live geometry")
	check(not service_has_label(stage,service,edge),mode+" reset hides absent shop again, no stale cached visibility")
	check(Layout.read_raw(mode)==Layout.read_raw(mode,true),mode+" reset byte-equivalent source manifest")
	stage.parked_mount=old_parked;stage.set_horse_owned(old_owned)

func run()->void:
	Layout.edit_root="user://settlement-editor-proof-"+str(Time.get_ticks_usec())+"/"
	Layout.invalidate("town");Layout.invalidate("village")
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	demo=current_scene.active
	demo.store.directory="user://settlement-editor-run-proof-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	var town:Travel=demo.stage;town.set_process(false)
	await check_model("town",town)
	demo.run.village_id="west";demo._open_surface("village");await frames()
	var village:Travel=demo.stage;village.set_process(false)
	await check_model("village",village)
	print("Settlement editor model: ",checks," checks, ",failures," failures")
	quit(failures)
