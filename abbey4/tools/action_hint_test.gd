extends SceneTree

const Hint=preload("res://action_hint.gd")
const Travel=preload("res://travel_view.gd")
const Village=preload("res://village_view.gd")
const World=preload("res://world_view.gd")
const Gear=preload("res://equipment_data.gd")
var failures:=0

func check(ok:bool,description:String)->void:
	print("PASS " if ok else "FAIL ",description)
	if not ok: failures+=1

func _initialize()->void:
	_test.call_deferred()

func _test()->void:
	var font:Font=preload("res://interface_font.tres")
	for text in ["Ctrl to loot","Ctrl to ascend","Ctrl to descend","Ctrl to light campfire","C to camp","Armorer  |  Space or click"]:
		var at:=Hint.baseline(font,text)
		var width:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,Hint.FONT_SIZE).x
		check(absf(at.x+width-Hint.CORNER.x)<1. and at.y==690. and at.x>0.,"All action hints share the same fixed right/bottom margin: "+text)
	check(Hint.baseline(font,"Space to enter",1).y==666.,"Multiple action hints stack neatly above the bottom-right baseline")
	var inventory:=Gear.new()
	var town:=Travel.new()
	town.configure("town",inventory)
	root.add_child(town)
	town.set_process(false)
	town.player=town.landmarks[0].position
	check(town.interaction_hint_lines()==["Armorer  |  Space or click"],"Town interaction uses bottom-right hint")
	town._enter_landmark(town.landmarks[0])
	check(town.interaction_hint_lines().is_empty() and not is_instance_valid(town.prompt_layer),"Direct town entry hides the hint without a confirmation dialog")
	town.clear_pending_entry()
	town.player=Vector2(-500,-500)
	check(town.interaction_hint_lines().is_empty(),"Town has no stale out-of-range action hint")
	town.queue_free()
	await process_frame
	var village:=Village.new()
	village.inventory=inventory
	root.add_child(village)
	village.set_process(false)
	village.player=village.landmarks[0].position
	check(village.interaction_hint_lines()==["Provisioner  |  Space or click"],"Village provisioner uses the shared corner hint")
	village.player=village.landmarks[1].position
	check(village.interaction_hint_lines()==["Village path  |  Space or click"],"Village exit uses the shared corner hint")
	village.queue_free()
	await process_frame
	var world:=World.new()
	world.inventory=inventory
	root.add_child(world)
	world.set_process(false)
	world.player=world.landmarks[0].position
	check(world.interaction_hint_lines()==["Monastery Gate  |  Space or click to enter","C to camp"],"World map puts entrance and camp hints in a shared bottom-right stack")
	world.player=Vector2(-500,-500)
	check(world.interaction_hint_lines()==["C to camp"],"Camp action remains available on the open world map")
	world._enter_landmark(world.landmarks[0])
	check(world.interaction_hint_lines().is_empty() and not is_instance_valid(world.prompt_layer),"Direct world entry hides gameplay hints without confirmation")
	world.clear_pending_entry()
	world.editing=true
	check(world.interaction_hint_lines().is_empty(),"Map editor retains independent editing instructions")
	world.queue_free()
	await process_frame
	print("Action hint audit failures ",failures)
	quit(failures)
