extends SceneTree
# Real Town/Village input and actual surface party, including interruption
# of an in-progress formation change. The original implementation reset
# every actor's feet synchronously on Q; detect that before any frame.
const Drive=preload("res://horse_drive.gd")
const Party=preload("res://surface_party.gd")
const Roster=preload("res://expedition/follower_roster.gd")
const Bindings=preload("res://input_bindings.gd")
const DT:=1./60.
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func settle()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func tap_q()->void:
	for pressed:bool in [true,false]:
		var input:=InputEventKey.new()
		input.physical_keycode=KEY_Q
		input.pressed=pressed
		Input.parse_input_event(input)
		Input.flush_buffered_events()
func feet(stage)->Array:
	return stage.followers.actors.map(func(actor):return actor.position)
func capture(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage.queue_redraw()
	await settle()
	var path:=OS.get_temp_dir().path_join("mount-formation-"+name+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"Actual in-game capture "+name)
func walk_transition(stage,ticks:int)->Dictionary:
	var bounded:=true
	var valid:=true
	var moved:=false
	for t in ticks:
		var prior:=feet(stage)
		stage._advance_party(DT)
		for i in prior.size():
			var actor:Dictionary=stage.followers.actors[i]
			var distance:float=Vector2(prior[i]).distance_to(actor.position)
			bounded=bounded and distance<=215.*DT+.001
			valid=valid and stage._valid_party_position(actor.position)
			moved=moved or actor.walking
	return {"bounded":bounded,"valid":valid,"moved":moved}
func audit(demo,place:String)->void:
	demo._open_surface(place,Vector2(720,550))
	await settle()
	var stage=demo.stage
	stage.set_process(false)
	stage.facing=Vector2.RIGHT
	# Native maps are scrollable: the old fixed 650..900 x 510..600
	# fixture is outside the actual Town's walk bounds. Find a real
	# authored reachable street witness with room for all eight followers
	# and a legal full mounted footprint; never bypass collision/landing.
	var safe:=false
	if place=="town":
		var candidates:Array=stage.native_layout.get("resident_spawns",[]).duplicate()
		for at:Vector2 in candidates:
			stage.player=at
			if not stage._scenery_clear(at,at,true,stage.facing) or not stage.can_toggle_mount():continue
			var room:=false
			for axis:Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				var legal:=true
				for d in range(0,Party.MAX_PARTY*int(Party.SPACING)+int(stage.followers.lead_gap)+12,8):
					if not stage._valid_party_position(at+axis*d):legal=false;break
				if legal:room=true;break
			if room:safe=true;break
	else:
		# Retain the already valid Village test witness unchanged.
		for y in range(510,601,15):
			for x in range(650,901,15):
				stage.player=Vector2(x,y)
				if stage.can_toggle_mount():safe=true;break
			if safe:break
	check(safe and stage.followers.actors.size()==8 and stage.uses_horse(),place+" real mounted party and safe landing")
	if not safe:return
	stage.followers.reset(stage.player,stage.facing,stage._valid_party_position)
	var before:=feet(stage)
	await capture(stage,place+"-before")
	tap_q()
	await settle()
	check(not stage.uses_horse() and feet(stage)==before and stage.followers.reforming,place+" Q dismount leaves every follower exactly in place")
	var off:=walk_transition(stage,18)
	check(off.bounded and off.valid and off.moved,place+" dismounted transition walks at bounded pace on legal ground")
	await capture(stage,place+"-in-motion")
	# Reverse the transition mid-stride. No positions or cached frames are
	# recreated just because the goal line now has a different lead gap.
	var mid:=feet(stage)
	tap_q()
	await settle()
	check(stage.uses_horse() and feet(stage)==mid and stage.followers.reforming,place+" Q remount mid-transition preserves all eight feet")
	var on:=walk_transition(stage,240)
	check(on.bounded and on.valid and on.moved and not stage.followers.reforming and stage.followers.actors.all(func(a):return not a.walking and Drive.follower_clear(a.position,stage.player,stage.facing)),place+" remounted followers smoothly converge outside the full horse")
	before=feet(stage)
	tap_q()
	await settle()
	check(not stage.uses_horse() and feet(stage)==before,place+" second dismount still does not snap")
	off=walk_transition(stage,240)
	check(off.bounded and off.valid and not stage.followers.reforming and stage.followers.actors.all(func(a):return not a.walking),place+" foot spacing settles on valid ground after a full dismount")
	await capture(stage,place+"-settled")
func run()->void:
	# A straight route from nose to tail crosses the parked capsule;
	# exercise both possible detour sides in every heading.
	var model:=Party.new()
	var detours:=true
	for heading in range(8):
		var axis:=Vector2.from_angle(heading*TAU/8.)
		var center:=Vector2(700,380)
		var clearance:=38.
		var valid:=func(at:Vector2)->bool:return Drive.settlement_gap(at,center,axis)>=clearance and Rect2(50,145,1200,475).has_point(at)
		for index in [0,1]:
			var start:=center+axis*100.
			var goal:=center-axis*100.
			var at:=start
			for tick in 240:
				var next:=model._parked_step(at,goal,center,axis,clearance,215.*DT,valid,index)
				detours=detours and valid.call(next) and at.distance_to(next)<=215.*DT+.001
				at=next
			detours=detours and at.distance_to(goal)<.01
			if at.distance_to(goal)>=.01:print("Blocked detour ",heading,"/",index," final ",at," target ",goal)
	check(detours,"Both detour choices traverse nose-to-tail around the parked horse in eight headings")
	Bindings.reset()
	change_scene_to_file("res://game_flow.tscn")
	await settle()
	var flow=current_scene
	flow.open_destination("expedition")
	await settle()
	var demo=flow.active
	demo.store.directory="user://mount-formation-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	demo.set_process(false)
	demo.run.horse_owned=true
	demo.run.followers=Roster.make_offers(177).slice(0,6)+Roster.make_offers(178).slice(0,1)+Roster.make_offers(179).slice(0,1)
	await audit(demo,"town")
	demo.run.village_id="west"
	await audit(demo,"village")
	print("Mount formation audit: ",checks," checks, ",failures," failures")
	quit(failures)
