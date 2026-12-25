extends SceneTree

const Store=preload("res://expedition/run_store.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func _initialize()->void:
	run.call_deferred()

func key(code:int)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event,true)

func point(control:Control)->Vector2:
	return control.get_global_transform_with_canvas()*(control.size*.5)

func mouse(at:Vector2,down:bool)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=down
	event.position=at
	event.global_position=at
	root.push_input(event,true)

func motion(at:Vector2,held:=false)->void:
	var event:=InputEventMouseMotion.new()
	event.position=at
	event.global_position=at
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event,true)

func cell_for(panel,id:String)->Control:
	for cell in panel.body_cells.values()+panel.grid_cells:
		if cell.item_id==id: return cell
	return null

func drag(from:Control,to:Control)->void:
	var source:=point(from)
	var target:=point(to)
	motion(source)
	mouse(source,true)
	motion(target,true)
	mouse(target,false)

func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://oil-drag-regression"
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	# Simulate a legacy inventory lacking the Oil cell. Opening EQ
	# reconstructs it from the historical fuel counter.
	demo.run.fuel=4
	demo.inventory.add_to_backpack("lantern")
	demo.inventory.set_condition("lantern",.16,false)
	demo.inventory.set_condition("sword",.56,false)
	demo.inventory.set_condition("wooden_shield",.83,false)
	check(demo.checkpoint(),"save legacy-style provision counter")
	var slot:int=demo.run.slot
	demo._resume_slot(slot)
	await process_frame
	check(not demo.inventory.owns("fuel") and demo.run.fuel==4,"legacy supply works without backpack bottle")
	var inv=demo.inventory
	for dest in ["backpack","left_arm","right_arm","accessories"]:
		if dest=="right_arm": check(inv.move("sword","left_arm"),"swap handedness legally")
		if inv.location("lantern")!=dest: check(inv.move("lantern",dest),"equip in "+dest)
		inv.set_condition("lantern",.18,false)
		key(KEY_E)
		await process_frame
		await process_frame
		var eq=flow.equipment
		var oil:=cell_for(eq,"fuel")
		var lantern:=cell_for(eq,"lantern")
		check(eq.visible and is_instance_valid(oil) and is_instance_valid(lantern),"E opens actual Equipment: "+dest)
		if oil==null or lantern==null:
			quit(1)
			return
		var before:=Store.export_inventory(inv)
		var count:int=demo.run.fuel
		drag(oil,lantern)
		await process_frame
		await process_frame
		check(inv.condition_of("lantern")==1. and demo.run.fuel==count-1 and inv.location("lantern")==dest,"drag oil onto "+dest+" lantern")
		check(inv.body==before.body and inv.accessories==before.accessories and inv.condition_of("sword")==.56 and inv.condition_of("wooden_shield")==.83,"no collateral equipment mutation")
		var saved:Dictionary=demo.store.load_slot(slot)
		check(saved.fuel==count-1 and saved.inventory.condition.get("lantern",1.)==1. and saved.inventory.body==inv.body and saved.inventory.accessories==inv.accessories and saved.inventory.backpack==inv.backpack,"drag checkpoint persisted")
		if demo.run.fuel>0:
			var after:=Store.export_inventory(inv)
			drag(cell_for(eq,"fuel"),cell_for(eq,"lantern"))
			await process_frame
			check(demo.run.fuel==count-1 and Store.export_inventory(inv)==after,"full lamp drop does not swap or consume")
			drag(cell_for(eq,"fuel"),eq.body_cells.head)
			await process_frame
			check(demo.run.fuel==count-1 and Store.export_inventory(inv)==after,"invalid target preserves oil and equipment")
		else:
			check(cell_for(eq,"fuel")==null and not inv.owns("fuel"),"final oil removed from displayed and saved backpack")
		key(KEY_E)
		await process_frame
	# Read-only inventory cannot consume oil. The legacy camp action
	# remains available and does not depend on the inventory being open.
	demo.pause_stage()
	demo.run.fuel=1
	inv.set_condition("lantern",.1,false)
	flow.equipment.open(inv,true,demo.supplies(),{"refill":demo.refill_lantern,"counts":demo.supplies})
	await process_frame
	drag(cell_for(flow.equipment,"fuel"),cell_for(flow.equipment,"lantern"))
	await process_frame
	check(demo.run.fuel==1 and inv.condition_of("lantern")==.1,"locked inventory rejects gesture")
	flow.equipment.hide()
	demo.status=""
	check(demo.refill_lantern() and inv.condition_of("lantern")==1. and demo.run.fuel==0,"camp refill callback unchanged")
	check(demo.status.is_empty() and demo.notice_time==0.,"Lantern refill silently succeeds without a status popup")
	demo._resume_slot(slot)
	demo.pause_stage()
	await process_frame
	check(demo.run.fuel==0 and demo.inventory.condition_of("lantern")==1. and demo.inventory.location("lantern")=="accessories" and not demo.inventory.owns("fuel"),"real save resumes fully refilled mounted lantern")
	print("Oil drag audit: ",checks," checks, ",failures," failures")
	quit(failures)
