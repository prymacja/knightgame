extends SceneTree
# Standalone Control witness at the real native 1280x720 game viewport. Real
# mouse/key events pass through Godot's GUI, not merely editor method calls.
# This test deliberately discards all in-memory edits and never publishes.
const Editor=preload("res://settlement_editor.gd")
var checks:=0
var failures:=0
var editor:Control
var close_count:=0
var close_changed:=false

func _initialize()->void:run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func frames()->void:
	await process_frame
	await process_frame

func mouse(at:Vector2,button:int,pressed:bool,alt:=false)->void:
	var event:=InputEventMouseButton.new()
	event.position=at;event.global_position=at
	event.button_index=button;event.pressed=pressed;event.alt_pressed=alt
	root.push_input(event,true)

func motion(at:Vector2,button_mask:=0)->void:
	var event:=InputEventMouseMotion.new()
	event.position=at;event.global_position=at;event.button_mask=button_mask
	root.push_input(event,true)

func click(at:Vector2)->void:
	motion(at)
	mouse(at,MOUSE_BUTTON_LEFT,true)
	mouse(at,MOUSE_BUTTON_LEFT,false)

func key(code:int,ctrl:=false,shift:=false)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code;event.keycode=code;event.ctrl_pressed=ctrl;event.shift_pressed=shift;event.pressed=true
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event,true)

func center(control:Control)->Vector2:
	return control.get_global_rect().get_center()

func screen(point:Vector2)->Vector2:
	return editor.map_canvas.get_global_transform_with_canvas()*editor._world_to_screen(point)

func capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	await frames()
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image!=null and image.get_size()==Vector2i(1280,720),"Native viewport capture "+name)
	if image!=null:
		var folder:=OS.get_environment("SETTLEMENT_CAPTURE_DIR") if OS.has_environment("SETTLEMENT_CAPTURE_DIR") else OS.get_temp_dir()
		check(image.save_png(folder.path_join("settlement-editor-"+name+".png"))==OK,"Saved actual editor screenshot "+name)

func find_clickable()->Dictionary:
	# Choose a solid market prop that is not linked to a service and has
	# authored alternate views. Actual alpha and painter-order witness.
	for o:Dictionary in editor.model.data.objects:
		if editor.model.is_protected(o.id):continue
		if editor.model.catalog.get(editor.model.asset_key(o),{}).get("poses",[]).size()<2:continue
		var b:Rect2=editor._rect(o.rect)
		var at:Vector2=editor._vec(o.at)
		if b.size.x>180. or b.size.y>180. or at.x<200. or at.y<200. or at.x>editor._extent().x-200. or at.y>editor._extent().y-200.:continue
		for y in range(int(b.position.y)+2,int(b.end.y),4):
			for x in range(int(b.position.x)+2,int(b.end.x),4):
				var point:=Vector2(x,y)
				if editor._picked(point)==o.id:
					return {"id":o.id,"point":point}
	return {}

func _close(changed:bool)->void:
	close_count+=1
	close_changed=changed

func run()->void:
	root.size=Vector2i(1280,720)
	editor=Editor.new()
	editor.setup("village",_close)
	root.add_child(editor)
	await frames()
	check(editor.opened,"Editor opens the native village model")
	check(editor.ground!=null,"Ground brush/compositor is available")
	if not editor.opened or editor.ground==null:
		quit(1)
		return
	check(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(editor.get_global_rect()),"Editor stays within viewport")
	check(editor.map_canvas.size.x>=840. and editor.map_canvas.size.y>=500.,"Large dedicated camera viewport")
	check(editor._palette.get_global_rect().end.x<=1280. and editor._palette.get_global_rect().end.y<=700.,"Palette has its own clipped panel")
	var clean:Dictionary=editor.model.data.duplicate(true)
	var start_objects:int=clean.objects.size()
	var fit_zoom:float=editor.zoom
	check(fit_zoom*editor._extent().x<=editor.map_canvas.size.x+.1 and fit_zoom*editor._extent().y<=editor.map_canvas.size.y+.1,"Fit shows complete map")
	await capture("village-overview")

	var target:=find_clickable()
	check(not target.is_empty(),"An actual visible alpha pixel of a rotatable prop is pickable")
	if target.is_empty():
		quit(1)
		return
	var point:Vector2=target.point
	var id:String=target.id
	editor.zoom=1.
	editor.camera=point-editor.map_canvas.size*.5
	editor._clamp_camera()
	editor.map_canvas.queue_redraw()
	await frames()
	var at:=screen(point)
	click(at)
	check(editor.model.selected_id==id,"Actual mouse selects the top opaque sprite")
	var pos:Vector2=editor._vec(editor.model.record(id).at)
	var before_angle:int=editor.model.rotation(editor.model.record(id))
	mouse(at,MOUSE_BUTTON_LEFT,true)
	motion(at+Vector2(52,30),MOUSE_BUTTON_MASK_LEFT)
	check(editor.dragging,"Press and drag starts a single object gesture")
	key(KEY_RIGHT)
	mouse(at+Vector2(52,30),MOUSE_BUTTON_LEFT,false)
	check(not editor.dragging and editor._vec(editor.model.record(id).at)!=pos,"Drag release moves the object at a native-grid coordinate")
	check(editor.model.rotation(editor.model.record(id))!=before_angle,"Arrow turns the dragged object to an authored heading")
	check(editor.model.can_undo(),"One drag/rotation creates undo history")
	key(KEY_Z,true)
	check(editor._vec(editor.model.record(id).at)==pos and editor.model.rotation(editor.model.record(id))==before_angle,"One undo reverses both move and rotation")
	key(KEY_Y,true)
	check(editor._vec(editor.model.record(id).at)!=pos,"Redo replays both drag transforms")
	key(KEY_Z,true)
	check(editor.model.data==clean,"Undo restores complete native layout")
	await capture("selection")

	# Genuine GUI overlap cycle (two identical solid sprites at one anchor).
	var overlapping:String=editor.model.duplicate(id)
	editor.model.move(overlapping,pos)
	editor._sync_objects()
	click(at)
	var top_id:String=editor.model.selected_id
	mouse(at,MOUSE_BUTTON_LEFT,true,true)
	mouse(at,MOUSE_BUTTON_LEFT,false,true)
	check(top_id in [id,overlapping] and editor.model.selected_id in [id,overlapping] and editor.model.selected_id!=top_id,"Alt-click reaches the opaque object underneath")
	key(KEY_Z,true)
	key(KEY_Z,true)
	check(editor.model.data==clean,"Overlap fixture fully removed by history")
	click(at)
	mouse(at,MOUSE_BUTTON_LEFT,true)
	motion(at+Vector2(45,28),MOUSE_BUTTON_MASK_LEFT)
	mouse(Vector2(1270.,710.),MOUSE_BUTTON_LEFT,false)
	check(editor.model.data==clean and not editor.dragging,"Release outside the camera cancels the unsaved drag")

	# Existing object duplicate/delete shortcuts; no protected service deleted.
	key(KEY_D,true)
	check(editor.model.data.objects.size()==start_objects+1,"Ctrl+D duplicates an object")
	key(KEY_DELETE)
	check(editor.model.data.objects.size()==start_objects,"Delete removes duplicate only")
	key(KEY_Z,true)
	key(KEY_Z,true)
	check(editor.model.data==clean,"Undo duplicate/delete restores layout")
	var service:Dictionary=editor.model.data.landmarks.filter(func(row):return not String(row.get("object_id","")).is_empty())[0]
	editor.model.selected_id=service.object_id
	editor._update_controls()
	check(editor._delete_button.disabled,"Protected service delete button disabled")
	key(KEY_DELETE)
	check(not editor.model.record(service.object_id).is_empty(),"Physical Delete cannot remove protected shops")
	editor.model.selected_id=""
	editor._update_controls()

	# Palette search/filter and object placement use actual controls.
	var key_name:String="Village_Wattle_Fence_Low"
	var title:String=editor.model.catalog[key_name].label
	editor._search.text=title
	editor._search.text_changed.emit(title)
	var item:int=editor._palette_keys.find(key_name)
	check(item>=0,"Palette search finds the desired native asset")
	if item>=0:
		await frames()
		click(editor._palette.get_global_transform_with_canvas()*editor._palette.get_item_rect(item).get_center())
		check(editor.tool=="place","Palette selection enters placement mode")
		var placed_at:Vector2=point+Vector2(100,50)
		var before_count:int=editor.model.data.objects.size()
		click(screen(placed_at))
		check(editor.model.data.objects.size()==before_count+1 and editor.model.asset_key(editor.model.data.objects[-1])==key_name,"Actual click places the low wicker fence")
		await capture("low-wicker-fence")
		key(KEY_Z,true)
		check(editor.model.data==clean,"Undo placement restores layout")
	key(KEY_ESCAPE)
	check(editor.tool=="select","Escape cancels placement mode before leaving")
	editor._search.text=""
	editor._search.text_changed.emit("")

	# A stroke combines all motion witnesses into one undo command.
	click(center(editor._tool_buttons.paint))
	check(editor.tool=="paint" and editor._paint_panel.visible,"Terrain toolbar activates brush panel")
	var p1:Vector2=point+Vector2(-70,40)
	var p2:Vector2=p1+Vector2(75,10)
	var p3:Vector2=p2+Vector2(20,35)
	motion(screen(p1))
	mouse(screen(p1),MOUSE_BUTTON_LEFT,true)
	motion(screen(p2),MOUSE_BUTTON_MASK_LEFT)
	motion(screen(p3),MOUSE_BUTTON_MASK_LEFT)
	mouse(screen(p3),MOUSE_BUTTON_LEFT,false)
	var strokes:Array=editor.model.data.terrain_strokes
	check(strokes.size()==clean.terrain_strokes.size()+1 and strokes[-1].points.size()==3,"A continuous mouse stroke is one command, with interpolated segments")
	await capture("paint")
	key(KEY_Z,true)
	check(editor.model.data==clean,"A single undo removes the whole stroke")
	key(KEY_Y,true)
	check(editor.model.data.terrain_strokes.size()==1,"Redo reinstates the brush stroke")
	click(center(editor._tool_buttons.erase))
	check(editor.tool=="erase","Erase tool is separate")
	click(screen(p2))
	check(editor.model.data.terrain_strokes.size()==2 and editor.model.data.terrain_strokes[-1].material=="erase","Erase is a recorded reversible brush")
	key(KEY_Z,true)
	key(KEY_Z,true)
	check(editor.model.data==clean,"Both terrain operations undone exactly")
	key(KEY_ESCAPE)

	# Mouse-focused zoom preserves world under pointer and middle drag pans,
	# without modifying edit history.
	var viewport_point:Vector2=editor.map_canvas.size*.5
	var world_before:Vector2=editor._screen_to_world(viewport_point)
	var global_at:Vector2=editor.map_canvas.get_global_transform_with_canvas()*viewport_point
	mouse(global_at,MOUSE_BUTTON_WHEEL_UP,true)
	mouse(global_at,MOUSE_BUTTON_WHEEL_UP,false)
	check(editor.zoom>1. and editor._screen_to_world(viewport_point).distance_to(world_before)<=2.,"Wheel zoom anchors the world point under the pointer")
	var cam:Vector2=editor.camera
	mouse(global_at,MOUSE_BUTTON_MIDDLE,true)
	motion(global_at+Vector2(40,24),MOUSE_BUTTON_MASK_MIDDLE)
	mouse(global_at+Vector2(40,24),MOUSE_BUTTON_MIDDLE,false)
	check(editor.camera!=cam and not editor.panning,"Middle mouse pans independently")
	check(editor.model.data==clean,"Camera actions do not edit the layout")

	# Cancel unsaved closure, then explicitly discard; never publish.
	editor.model.selected_id=id
	editor._update_controls()
	key(KEY_D,true)
	editor._return_requested()
	await frames()
	check(is_instance_valid(editor._confirmation) and close_count==0,"Dirty Return offers explicit Save / Discard / Continue")
	key(KEY_ESCAPE)
	check(not is_instance_valid(editor._confirmation) and close_count==0,"Escape cancels the unsaved-exit confirmation")
	editor._return_requested()
	await frames()
	var row:HBoxContainer=editor._confirmation.get_child(0).get_child(0).get_child(0).get_child(1)
	click(center(row.get_child(1)))
	await frames()
	check(close_count==1 and not close_changed,"Only explicit Discard returns with saved flag false")
	editor.queue_free()
	await frames()
	editor=Editor.new()
	editor.setup("town",_close)
	root.add_child(editor)
	await frames()
	check(editor.opened and editor.ground!=null,"Independent Town editor opens without publishing Village edits")
	check(editor._native_flows.size()==5,"Town editor retains all five native animated drainage layers")
	check(editor.zoom*editor._extent().x<=editor.map_canvas.size.x+.1 and editor.zoom*editor._extent().y<=editor.map_canvas.size.y+.1,"Town Fit also covers its full horizontal and vertical extents")
	await capture("town-overview")
	editor.escape()
	check(close_count==2 and not close_changed,"Clean Town Return requires no save")
	editor.queue_free()
	await frames()
	print("Settlement editor UI audit: ",checks," checks, ",failures," failures")
	quit(failures)
