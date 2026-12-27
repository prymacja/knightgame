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
		var cell:=Vector2.ZERO
		if Layout.gate_normal(gate)==Vector2.DOWN:
			var crop:Rect2=stage.painting.masonry.crops[gate.wall]
			var offset:Vector2=crop.position-stage.painting.masonry.bounds[gate.wall].position*.5
			cell=offset+(gate.sill-Vector2(36,112))*.5
		else:
			var patch:Dictionary=stage.painting.masonry.stair_patches.filter(func(p):return p.gate==gate)[0]
			cell=(patch.atlas-Vector2(36,112))*.5
		lines.append("%d %d 36 56"%[floori(cell.x),floori(cell.y)])
	var file:=FileAccess.open(output.path_join(label+"-gate-regions.txt"),FileAccess.WRITE)
	file.store_string("\n".join(lines))
# Transparent border texels in native side patches are empty, guaranteeing
# the ray shader selects the original shared masonry under those texels.
func audit_side_patch(stage,label:String)->void:
	if DisplayServer.get_name()=="headless":return
	var masonry=stage.painting.masonry
	var pigment:Image=masonry.colors.get_texture().get_image()
	var relief:Image=masonry.relief.get_texture().get_image()
	var theme:int=clampi(stage.dungeon_environment_theme(),0,2)
	var atlas:Image=load(ARCH_PATH).get_image()
	var native_relief:Image=load("res://art/dungeon_props/stone_stairways_material.png").get_image()
	var count:=0
	var mismatch:=0
	for patch:Dictionary in masonry.stair_patches:
		var g:Dictionary=patch.gate
		var cell:=Vector2i((patch.atlas-Vector2(36,112))*.5)
		var src:=Rect2i(0 if g.kind=="entry" else 36,theme*56,36,56)
		var art:Image=atlas.get_region(src)
		var material:Image=native_relief.get_region(src)
		for y in range(56):
			for x in range(36):
				var target:=cell+Vector2i(x,y)
				var a:=art.get_pixel(x,y)
				var b:=material.get_pixel(x,y)
				var actual:=relief.get_pixelv(target)
				count+=1
				var actual_ink:=pigment.get_pixelv(target)
				if actual_ink.a!=a.a or actual.a!=b.a or (a.a>0. and (actual_ink!=a or actual.r!=b.r or actual.b!=b.b or roundi(actual.g*32.)!=g.wall+1)):mismatch+=1
	if not masonry.stair_patches.is_empty():
		check(count>40 and mismatch==0,label+" exact paired native side patch with transparent masonry fallback (%d/%d)"%[count-mismatch,count])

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
		check(up.get_pixel(17,52).get_luminance()>up.get_pixel(17,54).get_luminance()*1.8 and up.get_pixel(17,51).get_luminance()>up.get_pixel(17,54).get_luminance()*1.4,"Distinct illuminated tread/nosing above near vertical riser in theme "+str(theme))
	for pair in [[0,1],[0,2],[1,2]]:
		var changed:=0
		for y in range(56):
			for x in range(36):
				if arch.get_pixel(x,pair[0]*56+y).a!=arch.get_pixel(x,pair[1]*56+y).a:changed+=1
		check(changed>25,"Themes %s and %s have distinct native portal contours (%d)"%[pair[0],pair[1],changed])

func audit_gate(stage,gate:Dictionary,label:String)->void:
	var wall:Rect2=stage.walls[gate.wall]
	var normal:=Layout.gate_normal(gate)
	var tangent:=Layout.gate_tangent(normal)
	check(gate.position==gate.sill+normal*29. and ((gate.sill.y==(wall.end.y if normal.y>0. else wall.position.y)) if normal.x==0. else gate.sill.x==(wall.end.x if normal.x>0. else wall.position.x)),label+" exact physical approach on its registered face")
	if stage.plan.get("cardinal_gates_v1",false):
		check(Layout.cardinal_gate_clear(stage.plan,gate.wall,gate.sill,normal),label+" substantial external wall and corner clearance")
	check(stage._resolve_player(gate.position).distance_to(gate.position)<8. and stage._resolve(gate.position,11.).distance_to(gate.position)<1.,label+" interaction remains reachable with the original padded wall")
	var view:=Vector2(gate.sill)+normal*75.
	stage.player=stage._resolve_player(view)
	stage.direction=-normal
	stage.settings.distance=16.
	stage.zoom_distance=-1.
	await settle(stage)
	# Exact projected material owner and black opening witness. Sample rays
	# well inside the opening where the upper tread portrait is black.
	if DisplayServer.get_name()!="headless":
		var tags:Image=stage.surface_buffer.get_texture().get_image()
		var pigments:Image=stage.world_buffer.get_texture().get_image()
		var valid:=0
		var black:=0
		for z in range(84,98,2):
			for x in range(-10,11,2):
				var point:Vector2=stage.project_wall(gate.sill+tangent*x,z)
				var px:=Vector2i((point+stage.painting.position)*.5)
				if not Rect2i(Vector2i.ZERO,tags.get_size()).has_point(px):continue
				var m:=tags.get_pixelv(px)
				if roundi(m.g*32.)==gate.wall+1 and m.b>=.94:
					valid+=1
					if pigments.get_pixelv(px).get_luminance()<.035:black+=1
		check(valid>20 and black>=valid*.65,label+" real projected wall face owns the black doorway, not an unrelated floating sprite (%d/%d)"%[black,valid])
	await capture(label+"-center")
	if "--preview" in OS.get_cmdline_user_args():
		for x in [-42.,42.]:
			stage.player=stage._resolve_player(Vector2(gate.sill)+tangent*x+normal*82.)
			stage.direction=stage.player.direction_to(gate.sill)
			await settle(stage)
			await capture(label+("-negative" if x<0. else "-positive"))

func audit_layouts()->void:
	var names:Dictionary={}
	var n:=0
	var seeds:Array[int]=[0,1,7,17,42,99,12345,-15,2147483647,-2147483648]
	if "--stress" in OS.get_cmdline_user_args():
		for seed_value in range(1000,1050):seeds.append(seed_value)
	for seed_value:int in seeds:
		for depth:int in range(9):
			var p:=Layout.generate(seed_value,depth,true,false,true,true,true,true,depth<3,true,true,true)
			var label:="%s/%s"%[seed_value,depth+1]
			check(not p.is_empty(),"Cardinal plan "+label)
			if p.is_empty():continue
			n+=1
			var grid:=Layout.player_route_grid(p)
			var start:=Layout.nearest_cell(p.entry,grid)
			check(p.cardinal_gates_v1 and p.gates.size()==2 and p.entry.distance_to(p.exit)>=310. and Layout.room_index(p,p.entry)!=Layout.room_index(p,p.exit),label+" distinct rooms and gate distance")
			check(Layout.room_index(p,p.camp)==Layout.room_index(p,p.exit) and p.camp.distance_to(p.exit)>=110. and p.camp.distance_to(p.exit)<=250.,label+" descent-room bonfire")
			check(Layout._player_reaches(grid,start,p.exit) and Layout._player_reaches(grid,start,p.camp),label+" route to descent and bonfire")
			for g:Dictionary in p.gates:
				var normal:=Layout.gate_normal(g)
				var tangent:=Layout.gate_tangent(normal)
				var w:Rect2=p.walls[g.wall]
				var key:="%s/%s/%s"%[Layout.environment_for(depth),g.kind,str(normal)]
				names[key]=int(names.get(key,0))+1
				check(Layout.cardinal_gate_clear(p,g.wall,g.sill,normal) and not Layout.cardinal_gate_clear(p,g.wall,tangent*(w.position.dot(tangent)+22.)+g.sill*normal.abs(),normal),label+" valid long external face and rejects corner")
				check(Layout._clear(g.position,22.,p.walls,p.rocks,p) and Layout.inside_floor(p,g.position),label+" real reachable approach")
			if seed_value==42:check(p==Layout.generate(seed_value,depth,true,false,true,true,true,true,depth<3,true,true,true),label+" exact seeded regeneration")
	check(names.size()==24,"Both door roles occur on all four directions in all three themes ("+str(names.size())+"/24)")
	print("Cardinal gate matrix: ",n," plans, ",names)
	var cache=preload("res://expedition/floor_plan_cache.gd").new()
	var mask:=(1<<9)-1
	cache.reset(42,mask,0,mask,mask,mask,mask,7,mask,mask)
	cache.request(0)
	cache.reset(42,mask,0,mask,mask,mask,mask,7,mask,mask,{},mask)
	check(cache.obtain(0)==Layout.generate(42,0,true,false,true,true,true,true,true,true,true,true),"In-flight legacy worker never publishes beneath the cardinal layout key")
	cache.reset(42,mask,0,mask,mask,mask,mask,7,mask,mask)
	check(cache.obtain(0)==Layout.generate(42,0,true,false,true,true,true,true,true,true,true,false),"Old visited exit-room layouts remain exactly selected without the cardinal key")
	cache.close()


func run()->void:
	output=OS.get_temp_dir().path_join("knight-stone-stairways")
	DirAccess.make_dir_recursive_absolute(output)
	audit_art()
	if not "--runtime-only" in OS.get_cmdline_user_args():audit_layouts()
	if "--matrix-only" in OS.get_cmdline_user_args():
		print("Stone stairways audit: ",checks," checks, failures ",failures)
		quit(failures);return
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
	for depth in [0,1,2,3,4,5,6,7,8,9]:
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
		audit_side_patch(stage,label)
		capture_masonry(stage,label)
		for gate:Dictionary in stage.plan.gates:
			await audit_gate(stage,gate,label+"-"+gate.kind)
		if depth==0:
			check(stage.floor_state.cardinal_gates_v1,"Fresh runtime preserves cardinal generation bit")
			var prior:Dictionary=stage.plan.duplicate(true)
			check(demo.checkpoint(),"Cardinal floor checkpoint")
			demo._resume_slot(demo.run.slot)
			await frames()
			if not await wait_floor(demo):check(false,"Saved cardinal floor reloads");quit(failures+1);return
			stage=demo.stage
			stage.set_process(false);stage.set_physics_process(false)
			check(stage.plan==prior and stage.floor_state.cardinal_gates_v1,"Reload preserves both exact oriented gates")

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
