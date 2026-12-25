extends SceneTree

const Art=preload("res://item_icons.gd")
const Gear=preload("res://equipment_data.gd")
var checks:=0
var failures:=0
var out:=""
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",msg)
func frames()->void:
	await process_frame;await process_frame
func shot(name:String)->void:
	if out.is_empty():return
	await frames();await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK,"Actual rendered "+name)
func run()->void:
	if DisplayServer.get_name()!="headless":
		out=OS.get_temp_dir().path_join("incense-icon-proof")
		DirAccess.make_dir_recursive_absolute(out)
	var expected:=Art.new().icon("incense").get_image()
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://incense-art-audit-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	demo.pause_stage();demo._open_settings(true);await frames()
	var tuning=flow.tuning
	tuning.open_item_spawner();await frames()
	var cell:Button=tuning.spawn_cells.get("incense")
	check(is_instance_valid(cell) and cell.icon!=null and cell.icon.get_size()==Vector2(32,32) and cell.icon.get_image().get_data()==expected.get_data() and cell.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"Actual spawner uses revised native incense icon and nearest filtering")
	if not is_instance_valid(cell):quit(1);return
	cell.get_parent().get_parent().ensure_control_visible(cell);await frames()
	await shot("incense-spawner")
	var where:Vector2=cell.get_global_transform_with_canvas()*(cell.size*.5)
	var m:=InputEventMouseMotion.new();m.position=where;m.global_position=where;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=where;e.global_position=where;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
	await frames()
	check(demo.inventory.material_count("incense")==1,"Incense remains one physical stack unit from a real click")
	tuning.hide();flow.equipment.open(demo.inventory,false,demo.supplies());await frames()
	var matching:Array=flow.equipment.grid_cells.filter(func(c):return c.item_id=="incense")
	check(matching.size()==1 and matching[0].icon.get_size()==Vector2(32,32) and matching[0].icon.get_image().get_data()==expected.get_data() and matching[0].texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"Actual Equipment native incense matches the spawner texels exactly")
	if not matching.is_empty():
		matching[0].get_parent().get_parent().ensure_control_visible(matching[0]);await frames()
	await shot("incense-equipment")
	print("Incense icon audit: ",checks," checks, ",failures," failures")
	quit(failures)
