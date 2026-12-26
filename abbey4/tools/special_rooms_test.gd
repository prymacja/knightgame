extends SceneTree

const Art=preload("res://dungeon_prop_art.gd")
const Shapes=preload("res://prop_shadow_data.gd")
const Layout=preload("res://expedition/layout.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func _initialize()->void:
	run.call_deferred()

func capture(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage.mouse_in_window=false
	stage.settings.distance=16.
	stage.zoom_distance=-1.
	stage._set_distance(1.)
	stage._process(.01)
	stage.painting.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var out:=OS.get_environment("TEMP")
	root.get_texture().get_image().save_png(out.path_join("special-room-"+name+".png"))

func run()->void:
	check(Art.load_atlases(),"Paired native special-room sprites load")
	for i in Art.SPECIAL_KINDS.size():
		var kind:String=Art.SPECIAL_KINDS[i]
		for h in 8:
			var p:={"kind":kind,"heading":h,"position":Vector2.ZERO}
			var a:=Art.atlas_image(p).get_region(Art.cell(p))
			var b:=Art.atlas_image(p,true).get_region(Art.cell(p))
			var mismatch:=0
			var normals:Dictionary={}
			for y in a.get_height():
				for x in a.get_width():
					var albedo:=a.get_pixel(x,y)
					var material:=b.get_pixel(x,y)
					if albedo.a!=material.a or albedo.a not in [0.,1.]: mismatch+=1
					if albedo.a>.5: normals[Vector2i(roundi(material.r*31),roundi(material.g*31))]=true
			check(mismatch==0 and normals.size()>1 and not a.get_used_rect().has_point(Vector2i.ZERO),"Native mask and physical face orientation %s heading %d"%[kind,h])
			check(Art.shape_index(p)==28+i and Shapes.ROWS[Art.shape_index(p)][0]>3,"Physical primitives registered for %s heading %d"%[kind,h])
	var row:Array=Shapes.ROWS[28]
	check(row[0]>=13 and row.size()==4+row[0]*20,"Grate uses individual bar/rail primitives, never opaque rectangle")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://special-room-regression-"+str(Time.get_ticks_usec())
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	stage.enemies.clear()
	# Current production floor: no grille is even registered. The assets
	# remain usable on pre-version saves, which are tested below.
	check(stage.floor_state.open_cells_v1 and stage.plan.open_cells_v1,"New production floor persists open cells version")
	check(stage.plan.props.all(func(p):return p.kind!="cell_bars"),"New floor generates zero rusty bars")
	var new_pews:Array=stage.plan.props.filter(func(p):return p.kind=="chapel_pew")
	var new_altars:Array=stage.plan.props.filter(func(p):return p.kind=="chapel_altar")
	check(new_pews.size()==6 and new_altars.size()==1,"New open floor preserves six pews and altar")
	var new_block:Dictionary=stage.plan.special_rooms.filter(func(r):return r.kind=="cell_block")[0]
	var open_target:Vector2=new_block.cells[1].get_center()
	check(stage._resolve(open_target,11.).distance_to(open_target)<.01,"New cells have no phantom collision")
	var passage:Vector2=Vector2(new_block.cells[1].get_center().x,new_block.corridor.get_center().y)
	check(stage._clear_path(passage,open_target),"Direct passage from cell corridor is unobstructed")
	stage.player=passage
	stage.inventory.body.left_arm="torch"
	stage.inventory.set_condition("torch",1.,false)
	stage.direction=Vector2.UP
	await capture(stage,"open-cells")
	stage.player=Vector2(new_altars[0].position)+Vector2(0,90)
	await capture(stage,"open-layout-chapel")
	# Now simulate an already visited irregular floor saved with bars. The
	# legacy explicit false flag must retain previous placements and breakage.
	demo._state(0).erase("open_cells_v1")
	demo._state(0).erase("exit_room_v1")
	demo._enter_floor(0)
	await process_frame
	stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	stage.enemies.clear()
	check(not stage.floor_state.has("open_cells_v1") and not stage.plan.has("open_cells_v1"),"Visited pre-version state keeps original generator without injecting a flag")
	var bars:Array=[]
	var pews:Array=[]
	var altar:Dictionary={}
	for p:Dictionary in stage.plan.props:
		match p.kind:
			"cell_bars":bars.append(p)
			"chapel_pew":pews.append(p)
			"chapel_altar":altar=p
	check(bars.size()==3 and pews.size()==6 and not altar.is_empty(),"Actual generated upper floor has three independent cells and a six-pew chapel")
	if bars.size()!=3 or pews.size()!=6 or altar.is_empty():quit(1);return
	for p:Dictionary in bars+pews+[altar]:
		var slot:int=stage.prop_slots[p.id]
		check(stage.prop_active(p) and stage.light.get_shader_parameter("solid_prop_kinds")[slot]==Art.shape_index(p) and stage.light.get_shader_parameter("solid_prop_heights")[slot]==Art.height(p),"Actual shadow registry for "+p.id)
		check(stage._resolve(p.position,11.).distance_to(p.position)>5.,"Actual movement hitbox for "+p.id)
		check(p.loot.is_empty(),"No undesired loot from "+p.id)
	check(not stage.break_prop(altar),"Altar does not break or create loot")
	var target:Dictionary=bars[1]
	var before:Vector2=target.position+Vector2(0,30)
	var after:Vector2=target.position-Vector2(0,30)
	check(not stage._clear_path(before,after),"Intact middle gate blocks passage")
	stage.inventory.body.right_arm="sword"
	stage.inventory.body.left_arm="torch"
	stage.inventory.set_condition("torch",1.,false)
	stage.player=before+Vector2(0,30)
	stage.direction=Vector2.UP
	await capture(stage,"gate-intact")
	stage.player=Vector2(altar.position)+Vector2(0,90)
	stage.direction=Vector2.UP
	await capture(stage,"chapel")
	stage.inventory.body.right_arm="sword"
	stage.inventory.body.left_arm="shield"
	stage.phase=stage.Phase.FIGHT
	stage.swing_duration=.495
	stage.attack_pose_hold=true
	stage.swing=.1824
	stage.cut=0
	var slot:int=stage.prop_slots[target.id]
	for n in 3:
		var struck:=false
		for heading:int in range(8):
			if struck:break
			var direction:=Vector2.from_angle(heading*PI/4.)
			for distance:float in [38.,48.,58.,68.,78.]:
				var desired:Vector2=(target.position-direction*distance).snapped(Vector2(2,2))
				if stage._resolve_player(desired).distance_to(desired)>1.:continue
				stage.player=desired
				stage.direction=direction
				stage.hold_direction=direction
				if not stage.prop_reachable(target): continue
				stage.swing_id+=1
				stage.painting.trace_headless()
				if not stage.painting.overlaps_prop(target):continue
				var left:int=stage.prop_remaining_hits(target)
				stage._sweep()
				struck=stage.prop_remaining_hits(target)<left
				if struck:break
		check(struck and stage.prop_remaining_hits(target)==2-n,"Real sword contact %d removes one bar hit point"%(n+1))
	check(not stage.prop_active(target) and not stage.prop_slots.has(target.id) and stage.light.get_shader_parameter("solid_prop_heights")[slot]==0.,"Destroyed gate removes shadow owner immediately")
	check(stage._clear_path(before,after) and stage._resolve(target.position,11.).distance_to(target.position)<.01,"Destroyed gate permits crossing the former barrier")
	check(stage.prop_active(bars[0]) and stage.prop_active(bars[2]),"Other gates remain intact")
	check(not stage.dropped_loot().any(func(p):return p.id==target.id),"Broken bars leave no loot marker")
	stage.player=before+Vector2(0,30)
	stage.inventory.body.left_arm="torch"
	stage.swing=0.
	await capture(stage,"gate-broken")
	check(demo.checkpoint(),"Destroyed grate state checkpoint")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.floors[0].broken.has(target.id),"Saved grate break uses durable prop ID")
	demo._enter_floor(0,"resume")
	await process_frame
	stage=demo.stage
	check(not stage.prop_active(target) and not stage.prop_slots.has(target.id) and stage._clear_path(before,after),"Floor re-entry preserves broken passage and absent shadow")
	print("Special room checks ",checks," failures ",failures)
	quit(failures)
