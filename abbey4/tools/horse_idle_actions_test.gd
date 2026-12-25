extends SceneTree
const Art=preload("res://horse_art.gd")
const Idle=preload("res://horse_idle.gd")
const Rig=preload("res://horse_studio_rig.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
var checks:=0
var failures:=0
var out:=""
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func settle()->void:
	await process_frame;await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func capture(label:String)->void:
	if DisplayServer.get_name()=="headless":return
	await settle()
	root.get_texture().get_image().save_png(out.path_join(label+".png"))
func cell(sheet:Image,heading:int,row:int)->Image:
	return sheet.get_region(Rect2i(heading*Art.CELL.x,row*Art.CELL.y,Art.CELL.x,Art.CELL.y))
func run()->void:
	out=OS.get_temp_dir().path_join("knight-horse-idle-actions")
	DirAccess.make_dir_recursive_absolute(out)
	check(Art.action_sheet==null and Art.action_finish==null,"Action atlases are not preloaded at startup")
	var brown:Image=Art.action_texture().get_image()
	var finish:Image=Art.action_material().get_image()
	var old:Image=Art.COLOR.get_image()
	var graze:Image=Art.GRAZING.get_image()
	var native_ok:=true
	for clip:String in Art.ACTION_ROWS:
		var row:int=Art.ACTION_ROWS[clip];var count:int=Art.ACTION_FRAMES[clip];var loop_ok:=true
		for h in 8:
			var hashes:Dictionary={}
			for f in count:
				var a:=cell(brown,h,row+f);var b:=cell(finish,h,row+f)
				var r:=a.get_used_rect()
				native_ok=native_ok and r==b.get_used_rect() and r.position.x>0 and r.position.y>0 and r.end.x<Art.CELL.x and r.end.y<Art.CELL.y
				hashes[hash(a.get_data())]=true
			loop_ok=loop_ok and cell(brown,h,row).get_data()==cell(graze if clip=="Raise" else old,h,0).get_data() and cell(brown,h,row+count-1).get_data()==cell(old,h,0).get_data() and hashes.size()>3
		check(loop_ok,clip+" eight directions have meaningful motion and exact approved start/end frames")
	check(native_ok and brown.get_size()==Vector2i(Art.CELL.x*8,Art.CELL.y*45),"360 native pigment/material cells register inside original anchor and dimensions")
	for coat:String in Art.COATS:
		var valid:=true
		var rig:=Rig.new();rig.look.coat=coat
		for clip:String in Idle.GESTURES:
			for h in 8:
				var axis:=Vector2.from_angle(h*TAU/8.)
				var resting:=Art.pose(axis,false,0.,0.,coat)
				for f in Art.ACTION_FRAMES[clip]:
					var pose:=Art.action_pose(axis,clip,f,coat)
					rig.render(clip,f,h,0.)
					valid=valid and pose.material==Art.action_material() and pose.rider==resting.rider and pose.stirrups==resting.stirrups and pose.fore_region==resting.region and rig.fine_pixels().get_used_rect()==cell(brown,h,Art.ACTION_ROWS[clip]+f).get_used_rect()
		check(valid,coat+" all gestures preserve rider, stirrup, foreground and native coat registration")
	var idle:=Idle.new();idle.rng.seed=42;idle.reset()
	var seen:Dictionary={};var prior:="";var scheduler_ok:=true
	for i in 12:
		idle.advance(idle.wait+.01,false,true)
		var action:=idle.gesture
		seen[action]=true
		scheduler_ok=scheduler_ok and idle.active() and action!=prior and idle.phase=="raise" and idle.pose(Vector2.RIGHT,"brown").action=="Raise"
		idle.advance(1.,false,true);scheduler_ok=scheduler_ok and idle.phase=="gesture"
		idle.advance(2.,false,true);scheduler_ok=scheduler_ok and idle.phase=="lower"
		idle.advance(1.,false,true);scheduler_ok=scheduler_ok and not idle.active() and idle.wait>=12.
		prior=action
	check(scheduler_ok and seen.size()==3,"Parked gestures alternate, raise/act/lower once with long quiet intervals")
	idle.wait=0.;idle.advance(.01,false,false,true)
	check(idle.gesture=="Tail flick" and idle.phase=="gesture","Mounted scheduler permits only safe tail flick")
	idle.advance(.01,true,false,true)
	check(not idle.active() and idle.wait>=12.,"Movement or another action immediately cancels gesture")
	change_scene_to_file("res://game_flow.tscn");await settle()
	current_scene.open_destination("expedition");await settle()
	var flow=current_scene
	var demo=flow.active
	demo.store.directory="user://horse-idle-test-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await settle()
	demo.pause_stage();demo.checkpoint();var saved:Dictionary=demo.run.duplicate(true)
	demo._open_settings(true);var menu=flow.tuning;menu.open_studio();await settle()
	var studio=menu.studio;studio.set_process(false);studio._set_body_type("horse");studio.playing=false
	studio.coat_picker.select(2);studio.coat_picker.item_selected.emit(2)
	for clip:String in Idle.GESTURES:
		var slot:int=studio.motion_values.find(clip)
		studio.motion_picker.select(slot);studio.motion_picker.item_selected.emit(slot)
		studio.clock=3.;studio._process(0.)
		check(slot>=0 and studio.clip==clip and studio.image.texture.get_size()==Vector2(Art.CELL),"Actual Studio selects native "+clip)
		await capture("studio-"+clip.replace(" ","-"))
	menu.open_studio_test();await settle()
	var area=menu.studio_test;area.set_physics_process(false);area.aim_valid=false;area.facing=Vector2.RIGHT
	for clip:String in Idle.GESTURES:
		var button:Button=null
		for node in area.find_children("*","Button",true,false):
			if node.text==clip:button=node;break
		if button!=null:button.pressed.emit()
		area.advance_preview(.22,Vector2.ZERO,false,false)
		check(button!=null and area.pose_clip==clip and area.pose_frame>0,"Actual Test button starts "+clip)
		await capture("test-"+clip.replace(" ","-"))
		area.advance_preview(.02,Vector2.RIGHT,false,false)
		check(area.pose_clip=="Run",clip+" interrupted by Test movement")
	menu.close_studio_test();check(demo.run==saved,"Studio and Test gestures never mutate saved campaign")
	menu.return_studio_game();await settle()
	demo.run.horse_owned=true;demo.run.horse_coat="grey";demo.run.minutes=720.
	var encounter={"seed":42,"terrain":"plains","approach":Vector2.RIGHT,"wildlife_pool_v2":true,"state":Land.state(),"return_position":Vector2(640,320),"return_zoom":1}
	demo._enter_wilderness(encounter,"entry");await settle()
	var stage=demo.stage;stage.set_physics_process(false);stage.set_process(false)
	stage.settings.distance=16.;stage.zoom_distance=-1.;stage._set_distance(1.)
	stage.mouse_in_window=false
	stage.mount_heading();stage.mounted_idle.begin("Tail flick",false);stage.mounted_idle.advance(.28,false,false,true)
	var mounted:Dictionary=stage.horse_pose()
	check(mounted.get("action")=="Tail flick" and mounted.fore_region==Art.pose(stage.mount_heading(),false,0.,0.,"grey").region,"Actual mounted arena tail flick preserves foreground metadata")
	stage._process(0.);stage.painting.queue_redraw();await capture("arena-mounted-tail")
	if DisplayServer.get_name()!="headless":
		check(stage.painting.outdoor_shadow_records.any(func(r):return str(r.key).contains(str(Art.action_texture().get_instance_id()))),"Mounted action submits actual native solar cache key")
	stage.player=stage._safe_mount_entry(stage.player);stage.horse_drive.stop();stage.mounted_idle.reset()
	check(stage.toggle_mount(),"Actual arena dismount")
	stage.parked_graze_delay=0.;stage.parked_wait=3.;stage.parked_idle.wait=0.
	stage._advance_parked_horse(.01)
	var anchor:Vector2=stage.parked_position
	check(stage.parked_idle.active() and stage.parked_pose().action=="Raise","Actual park scheduler naturally begins a raised gesture")
	stage.parked_idle.begin("Paw",false);stage._advance_parked_horse(.33)
	stage.player=stage.parked_position+Vector2(0,55);stage._process(0.);stage.painting.queue_redraw();await capture("arena-parked-paw")
	check(stage.parked_pose().action=="Paw" and stage.parked_position==anchor and stage.parked_remaining==0.,"Actual parked hoof motion holds ground and postpones wander")
	stage.parked_idle.begin("Head shake",false);stage._advance_parked_horse(.22);stage._process(0.);stage.painting.queue_redraw();await capture("arena-parked-head-shake")
	stage.player=stage.parked_position+Vector2(0,30)
	check(stage.toggle_mount() and not stage.parked_idle.active() and not stage.mounted_idle.active(),"Actual remount cancels ongoing gesture")
	demo._open_surface("town",Vector2(630,550));await settle()
	var town=demo.stage;town.set_process(false);town.facing=Vector2.RIGHT
	var parked:=false
	var town_area:Rect2=town._walking_bounds()
	for y in range(ceili(town_area.position.y+80),floori(town_area.end.y-100),36):
		for x in range(ceili(town_area.position.x+100),floori(town_area.end.x-100),36):
			town.player=Vector2(x,y)
			if town._scenery_clear(town.player,town.player,true,town.facing) and town.can_toggle_mount():parked=town.toggle_mount();break
		if parked:break
	if parked:
		town.parked_mount_delay=0.;town.parked_idle.wait=0.;town._process(.01)
		check(town.parked_idle.active(),"Actual settlement parked horse enters cosmetic gesture")
		town.parked_idle.begin("Tail flick",false);town._process(.26);town.queue_redraw();await capture("town-parked-tail")
	else:check(false,"Settlement parked horse available")
	print("Horse idle gestures audit: ",checks," checks, ",failures," failures")
	quit(failures)
