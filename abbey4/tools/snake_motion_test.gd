extends SceneTree
# Shared motion rate and exact real game/Studio rendering for the refined
# serpent family. The offline geometry audit additionally checks body
# travel direction, native arc length, bilateral wing plane and hood.
const Kind=preload("res://enemy_kind.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Area=preload("res://sprite_test_area.gd")
const Studio=preload("res://sprite_studio.gd")
const IDS=["giant_snake","two_legged_snake","winged_snake","king_cobra"]
const SPEEDS=[61.,64.,64.,61.]
var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func frame()->void:
	await process_frame
	await process_frame
	if graphical:await RenderingServer.frame_post_draw
func capture(label:String)->void:
	if graphical:
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("snake-motion-"+label+".png"))
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	var studio:=Studio.new()
	root.add_child(studio)
	await frame()
	studio.set_process(false);studio.playing=false
	if graphical:root.warp_mouse(Vector2(30,40))
	for i in IDS.size():
		var id:String=IDS[i]
		var profile:Dictionary=Kind.profile(id)
		studio._set_body_type(id);await frame()
		var rig=studio.enemy_model
		var cycle:=float(rig.motions().Walk)/float(rig.fps("Walk"))
		check(absf(cycle-TAU/(2.65*1.5))<.001 and profile.speed==SPEEDS[i] and profile.contact_phase==.5,id+" slower 1.58s gait, unchanged chase speed and bite phase")
		studio.clip="Strike";studio.motion_picker.select(studio.motion_values.find("Strike"));studio.clock=5.
		for h in 8:
			studio.heading=h;studio.direction.select(h)
			studio._process(0.);await frame()
			if id in ["winged_snake","king_cobra"]:capture(id+"-studio-flare-"+str(h))
		var area:=Area.new()
		area.configure_preview(rig,id,{})
		root.add_child(area);await frame()
		area.set_physics_process(false)
		var frames:Dictionary={}
		var first:Vector2=area.player
		area.aim_valid=false
		for n in ceili(cycle*60.):
			area.advance_preview(1./60.,Vector2.RIGHT,false,false)
			frames[area.pose_frame]=true
		check(area.pose_clip=="Walk" and frames.size()==12 and absf(area.player.x-first.x-float(SPEEDS[i])*ceili(cycle*60.)/60.)<1.,id+" actual detached Test visits every gait frame without slowing travel")
		area.queue_free();await frame()
	studio.queue_free();await frame()
	change_scene_to_file("res://game_flow.tscn");await frame()
	current_scene.open_destination("dungeon");await frame()
	var game=current_scene.active
	game.set_process(false);game.set_physics_process(false)
	game.settings.global_light=.65;game.settings.brightness=1.
	game.settings.distance=16.;game.zoom_distance=-1.;game._set_distance(1.)
	game.player=Vector2(742,310);game.direction=Vector2.RIGHT;game.phase=game.Phase.FIGHT
	game.inventory.body.right_arm="sword"
	if not "lantern" in game.inventory.accessories:game.inventory.accessories.append("lantern")
	game.inventory.set_condition("lantern",1.,false)
	game.mouse_in_window=false
	for id:String in IDS:
		game.enemies.clear()
		var d=game.Devil.new();game._configure_enemy(d,id);game.enemies.append(d)
		d.pos=Vector2(842,270);d.mode="walk"
		var coherent:=true
		for f in 12:
			d.stride=float(f)*TAU/(12.*1.5)+.0001
			var pose:Dictionary=game.painting.creature_pose(d)
			var shadow:Dictionary=game.painting.enemy_shadow_pose(d)
			coherent=coherent and pose.clip=="Walk" and floori(pose.phase*12.)==f and shadow.frame==8+f
		check(coherent,id+" all twelve real arena gait poses bind matching canonical shadows")
		d.stride=3.*TAU/(12.*1.5)+.0001
		game._process(0.);game.painting.queue_redraw();await frame()
		capture(id+"-dungeon-walk")
		if id in ["winged_snake","king_cobra"]:
			d.mode="wind";d.timer=float(Kind.profile(id).wind)*.29;d.strike=Vector2.DOWN
			game._process(0.);game.painting.queue_redraw();await frame()
			capture(id+"-dungeon-flare")
	print("Snake motion audit: ",checks," checks, ",failures," failures")
	quit(failures)
