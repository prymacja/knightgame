extends SceneTree
# Actual projected masonry, paired ground receiver and locked boss entrance.
const Layout=preload("res://expedition/layout.gd")
const BossOne=preload("res://expedition/boss_one_layout.gd")
const ARCH_PATH="res://art/dungeon_props/stone_stairways.png"
const TREAD_PATH="res://art/dungeon_props/descending_stair_treads.png"
const MATERIAL_PATH="res://art/dungeon_props/descending_stair_treads_material.png"
var checks:=0
var failures:=0
var output:String
func _initialize()->void:run.call_deferred()
func check(ok:bool,words:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+words)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func settle(stage)->void:
	stage.paused=false
	stage._process(0.)
	await frames(4)
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	root.get_texture().get_image().save_png(output.path_join(name+".png"))
func capture_masonry(stage,label:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	stage.painting.masonry.colors.get_texture().get_image().save_png(output.path_join(label+"-masonry-pigment.png"))
	stage.painting.masonry.relief.get_texture().get_image().save_png(output.path_join(label+"-masonry-material.png"))
	var lines:PackedStringArray=[]
	for gate:Dictionary in stage.plan.gates:
		var crop:Rect2=stage.painting.masonry.crops[gate.wall]
		var offset:Vector2=crop.position-stage.painting.masonry.bounds[gate.wall].position*.5
		var cell:Vector2=offset+(gate.sill-Vector2(36,112))*.5
		lines.append("%d %d 36 56"%[floori(cell.x),floori(cell.y)])
	var file:=FileAccess.open(output.path_join(label+"-gate-regions.txt"),FileAccess.WRITE)
	file.store_string("\n".join(lines))
func wait_floor(demo)->bool:
	var deadline:=Time.get_ticks_msec()+40000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	return not demo.loading_floor and demo._in_floor()
func audit_art()->void:
	var arch:Image=load(ARCH_PATH).get_image()
	var arch_material:Image=load("res://art/dungeon_props/stone_stairways_material.png").get_image()
	var tread:Image=load(TREAD_PATH).get_image()
	var material:Image=load(MATERIAL_PATH).get_image()
	check(arch.get_size()==Vector2i(108,168),"Nine native 36x56 themed arch and grille cells")
	check(tread.get_size()==Vector2i(36,60) and tread.get_size()==material.get_size(),"Three native 36x20 paired tread cells")
	var wrong:=0
	for y in arch.get_height():
		for x in arch.get_width():
			if arch.get_pixel(x,y).a!=arch_material.get_pixel(x,y).a:wrong+=1
	check(wrong==0,"Exact arch pigment/material alpha")
	for y in range(tread.get_height()):
		for x in range(tread.get_width()):
			if tread.get_pixel(x,y).a!=material.get_pixel(x,y).a:wrong+=1
	check(wrong==0,"Exact descending ground pigment/material alpha")
	for theme in range(3):
		var up:=arch.get_region(Rect2i(0,theme*56,36,56))
		var down:=arch.get_region(Rect2i(36,theme*56,36,56))
		check(up.get_pixel(17,12)==Color.BLACK and down.get_pixel(17,12)==Color.BLACK,"Black aperture depths in theme "+str(theme))
		check(up.get_pixel(17,48).get_luminance()>down.get_pixel(17,48).get_luminance(),"Upward flight visible within passage in theme "+str(theme))
func audit_gate(stage,gate:Dictionary,label:String)->void:
	var wall:Rect2=stage.walls[gate.wall]
	check(wall.end.y==gate.sill.y and gate.position==gate.sill+Vector2(0,29),label+" unchanged physical approach")
	check(stage._resolve_player(gate.position).distance_to(gate.position)<8. and stage._resolve(gate.position,11.).distance_to(gate.position)<1.,label+" interaction remains reachable with the original padded wall")
	var view:=Vector2(gate.sill)+Vector2(0,75)
	stage.player=stage._resolve_player(view)
	stage.direction=Vector2.UP
	stage.settings.distance=16.
	stage.zoom_distance=-1.
	await settle(stage)
	await capture(label+"-center")
	for x in [-42.,42.]:
		stage.player=stage._resolve_player(Vector2(gate.sill)+Vector2(x,82.))
		stage.direction=stage.player.direction_to(gate.sill)
		await settle(stage)
		await capture(label+("-west" if x<0. else "-east"))
func run()->void:
	output=OS.get_temp_dir().path_join("knight-stone-stairways")
	DirAccess.make_dir_recursive_absolute(output)
	audit_art()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://stone-stair-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	for depth in [0,3,6,9]:
		demo._enter_floor(depth)
		await frames()
		if not await wait_floor(demo):check(false,"Floor loads "+str(depth));quit(failures+1);return
		var stage=demo.stage
		stage.set_process(false)
		stage.set_physics_process(false)
		stage.settings.global_light=.6
		stage.settings.distance=16.
		stage.zoom_distance=-1.
		stage.enemies.clear()
		stage.inventory.add_to_backpack("torch");stage.inventory.move("torch","left_arm");stage.inventory.set_condition("torch",1.)
		stage.clock=0.
		var label="floor-"+str(depth+1)
		check(stage.plan.gates.size()==2,label+" retains both saved gate records")
		await settle(stage)
		capture_masonry(stage,label)
		for gate:Dictionary in stage.plan.gates:
			await audit_gate(stage,gate,label+"-"+gate.kind)
		if depth==9:
			check(not stage.exit_unlocked(),"Boss descent begins locked")
			stage.boss_actor().hp=0.
			stage.snapshot()
			check(stage.exit_unlocked(),"Persisted Basilisk defeat unlocks terminal stairs")
			stage._refresh_stair_gate()
			check(stage.stair_gate_state==1,"Actual unlock state invalidates both static masonry pages")
			await audit_gate(stage,stage.plan.gates[1],"boss-unlocked")
	print("Stone stairways audit: ",checks," checks, failures ",failures)
	quit(failures)
