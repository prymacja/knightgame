extends SceneTree

const Layout=preload("res://expedition/layout.gd")
const Corpse=preload("res://expedition/corpse_loot.gd")
const Inventory=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const HUD=preload("res://overlay.gd")
var failures:=0
func check(ok:bool,description:String)->void:
	print("PASS " if ok else "FAIL ",description)
	if not ok: failures+=1

func _initialize()->void:
	run_test.call_deferred()

func _setup_game():
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.tuning.values.godmode=false
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://corpse-loot-regression"
	return demo

func _freeze(stage)->void:
	stage.set_process(false)
	stage.set_physics_process(false)

func _test_marker_shimmer()->void:
	var seed:=HUD.loot_marker_seed("actual_drop_1",Vector2(120,264))
	var other:=HUD.loot_marker_seed("actual_drop_2",Vector2(240,264))
	check(seed==HUD.loot_marker_seed("actual_drop_1",Vector2(120,264)) and seed!=other and HUD.loot_marker_phase(seed)!=HUD.loot_marker_phase(other),"Stable per-marker phase is independent of frame/camera")
	var low:=1.
	var high:=0.
	var fastest:=0.
	var same:=true
	var spatial_difference:=0.
	var aligned_error:=0.
	var stationary_error:=0.
	for marker in 8:
		var marker_seed:=seed+marker*7919
		for row in range(-30,-5):
			var cell:=Vector2i(0,row)
			for tick in range(120):
				var time:=float(tick)/60.
				var alpha:=HUD.loot_marker_shimmer(cell,time,marker_seed)
				low=minf(low,alpha)
				high=maxf(high,alpha)
				fastest=maxf(fastest,absf(alpha-HUD.loot_marker_shimmer(cell,time+1./60.,marker_seed)))
				same=same and alpha==HUD.loot_marker_shimmer(cell,time,marker_seed)
				spatial_difference+=absf(alpha-HUD.loot_marker_shimmer(cell+Vector2i(1,0),time,marker_seed))
				if tick%12==0:
					var later:=time+6./(17.*.82)
					aligned_error+=absf(alpha-HUD.loot_marker_shimmer(cell-Vector2i(0,6),later,marker_seed))
					stationary_error+=absf(alpha-HUD.loot_marker_shimmer(cell,later,marker_seed))
	check(same and low>=.0849 and low<.10 and high>.99 and high<=1.,"Seeded shimmer deterministically spans nearly translucent to full original pigment (%0.3f-%0.3f)"%[low,high])
	check(fastest<.14 and spatial_difference>500.,"Native glints vary independently and never snap per 60 Hz frame (peak alpha step %0.3f)"%fastest)
	check(aligned_error<stationary_error*.55,"Shimmer energy wave climbs the shaft instead of flashing in place (%0.2f vs %0.2f)"%[aligned_error,stationary_error])

func run_test()->void:
	_test_marker_shimmer()
	var art:=Corpse.SHEET.get_image()
	var all_cells:=true
	var unique:Dictionary={}
	for sprite in ["penitent","cantor","dragon"]:
		for heading in range(8):
			var image:=art.get_region(Rect2i(Corpse.cell({"sprite":sprite,"heading":heading})))
			all_cells=all_cells and not image.is_invisible() and image.get_used_rect().size.x<=96 and image.get_used_rect().size.y<=64
			unique[image.get_data().hex_encode()]=true
	check(all_cells and unique.size()==24,"All 24 native prone sprites derive from existing enemy art")
	var valid:=true
	var raw_count:=0
	var demon_count:=0
	for i in range(400):
		var source:Dictionary={"id":"foe_%d"%i,"kind":"bandit","sprite":"penitent"}
		var pos:=Vector2(i,130)
		var a:=Corpse.record(source,pos,Vector2.UP,42,0)
		var b:=Corpse.record(source,pos,Vector2.UP,42,0)
		valid=valid and a==b and a.loot.size()>=2 and not a.condition.is_empty() and a.position==pos and a.heading==6
		for gear:String in a.condition:
			valid=valid and Inventory.ITEMS.has(gear) and a.condition[gear]>=.04 and a.condition[gear]<=.32
		source.kind="wild beast"
		var meat:=Corpse.record(source,pos,Vector2.UP,42,0)
		if meat.loot.has("raw_meat"): raw_count+=1
		source.kind="demon"
		if Corpse.record(source,pos,Vector2.UP,42,3).is_empty(): demon_count+=1
	check(valid and raw_count>110 and raw_count<250 and demon_count==400,
		"Seeded bandit condition/loot, occasional meat, and zero demon drops (%d/400 raw meat)"%raw_count)
	var demo=await _setup_game()
	var args:=OS.get_cmdline_user_args()
	if "resume" in args:
		demo._resume_slot(1)
		await process_frame
		var stage=demo.stage
		_freeze(stage)
		var saved:Dictionary=demo.run.floors[0]
		var count:int=saved.corpses.size()
		check(saved.corpses.values().any(func(c):return saved.opened.has(c.id)),"Fresh process retains claimed corpse and dead enemy")
		check(count>=2 and stage.actor_by_id.size()<stage.plan.enemies.size()+saved.spawned_enemies.size(),"Fresh process retains all death records but no living duplicate")
		check(not stage.dropped_loot().any(func(c):return c.has("source_enemy") and saved.opened.has(c.id)),"Fresh resume never offers collected corpse")
		check(saved.marks.size()>0 and saved.broken.size()>0 and saved.lit_fixtures.size()>0,"Blood/debris, destructibles and fixture state persist across processes")
		print("Corpse loot resume audit failures ",failures)
		quit(failures)
		return
	var candidate:=0
	while candidate<200 and Layout._roll(candidate,0,6).randi_range(0,2)!=2: candidate+=1
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text=str(candidate)
	demo._start_run()
	await process_frame
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	_freeze(stage)
	var source:Dictionary={}
	for foe_source:Dictionary in stage.plan.enemies:
		if foe_source.kind=="bandit":
			source=foe_source
			break
	check(not source.is_empty(),"Generated real bandit monastery")
	if source.is_empty():quit(failures+1);return
	var enemy=stage.actor_by_id[source.id]
	var clear_axis:=Vector2.ZERO
	for h in range(8):
		var axis:=Vector2.from_angle(h*TAU/8.)
		var p:Vector2=enemy.pos-axis*32.
		if stage._resolve_player(p).distance_to(p)<1. and stage._clear_path(p,enemy.pos):
			clear_axis=axis
			stage.player=p
			break
	check(clear_axis!=Vector2.ZERO,"A bandit has reachable actual combat approach")
	var before_gold:int=demo.inventory.gold
	stage.direction=clear_axis
	stage.cut=stage.Cut.THRUST
	stage.swing_id+=1
	stage.swing=.06
	# The graphical capture drives the same death-ledger callback directly;
	# the full headless path continues to require a real weapon hit.
	if "preview" in args:
		stage.resume_game()
		enemy.hp=0.
		enemy.mode="dead"
		stage._enemy_killed(enemy,clear_axis)
	else:
		enemy.hp=.1
		stage._knight(1./60.,Vector2.ZERO,false)
	var id:String="corpse_"+source.id
	check(enemy.hp<=0. and stage.floor_state.corpses.has(id),"Death path writes actual corpse record" if "preview" in args else "Actual weapon physics kills existing enemy and writes corpse record")
	check(demo.inventory.gold==before_gold,"Expedition kills no longer grant automatic gold")
	if not stage.floor_state.corpses.has(id): quit(failures+1);return
	var body:Dictionary=stage.floor_state.corpses[id].duplicate(true)
	check(not body.loot.is_empty() and stage.dropped_loot().any(func(p):return p.id==id),"Unsearched body exposes loot")
	check(stage.visible_props(Rect2(body.position-Vector2(50,50),Vector2(100,100))).any(func(p):return p[1].kind=="corpse" and p[1].corpse.id==id),"Prone corpse joins actual floor render list")
	check(stage.loot_markers(Rect2(body.position-Vector2(50,50),Vector2(100,100))).any(func(m):return m.id==id and m.opacity==1.),"Unlit but unobstructed native loot cue retains full visibility multiplier, even beyond preview distance")
	var walls=stage.walls.duplicate()
	var midpoint:Vector2=(stage.player+body.position)*.5
	stage.walls.append(Rect2(midpoint-Vector2(4,4),Vector2(8,8)))
	check(stage.loot_markers(Rect2(body.position-Vector2(50,50),Vector2(100,100))).any(func(m):return m.id==id and m.opacity==.25),"Marker remains visible across solid masonry at exactly 25% visibility multiplier")
	check(not demo.interaction_prompt().has("loot"),"Through-wall marker does not reveal contents or grant interaction")
	stage.walls=walls
	check(stage.loot_markers(Rect2(body.position-Vector2(50,50),Vector2(100,100))).any(func(m):return m.id==id and m.opacity==1.),"LOS restoration returns marker to full opacity")
	check(stage.painting.snapshot_remains().size()>=stage.painting.paving.remains.size(),"Snapshot also records freshly falling fragments")
	var nearby:Array=demo._nearby()
	check(not nearby.is_empty() and nearby[2].get("id","")==id,"Ctrl interaction selects corpse through reachability and nearest-target checks")
	# Preserve a unique owned gear instance with a known low condition.
	var owned:String=body.condition.keys()[0]
	if not demo.inventory.owns(owned): demo.inventory.add_to_backpack(owned)
	demo.inventory.set_condition(owned,.81)
	var old_count:int=demo.inventory.backpack.count(owned)
	var expected:Dictionary={}
	for key:String in body.condition:
		if not demo.inventory.owns(key): expected[key]=body.condition[key]
	# Preview now opens on approach, beyond the former 22-unit standing-on range.
	var old_player:Vector2=stage.player
	var approach:Dictionary=demo.interaction_prompt()
	check(old_player.distance_to(body.position)>22. and old_player.distance_to(body.position)<=56. and approach.get("loot_at",Vector2.INF)==body.position,"Approaching a reachable exposed marker now previews loot beyond the old 22-unit range")
	var outside_player:Vector2=body.position-clear_axis*80.
	stage.player=outside_player
	check(not demo.interaction_prompt().has("loot"),"Loot outside expanded preview radius remains hidden")
	# Optional actual gameplay rendering proof, never a drawing/mock-up.
	if "preview" in args:
		var preview_player:Vector2=old_player
		for offset:Vector2 in [Vector2(-48,0),Vector2(48,0),Vector2(-48,16),Vector2(48,16)]:
			var test_at:Vector2=body.position+offset
			if stage._resolve_player(test_at).distance_to(test_at)<1. and stage._clear_path(test_at,body.position):
				stage.player=test_at
				if demo.interaction_prompt().get("loot_at",Vector2.INF)==body.position:
					preview_player=test_at
					break
		stage.player=preview_player
		demo.inventory.move("torch","left_arm")
		stage.set_physics_process(false)
		stage.direction=stage.player.direction_to(body.position)
		for frame in 15:
			if stage.paused and not demo.suspended: stage.resume_game()
			stage._process(.05)
			stage.hud._process(.05)
			await process_frame
			await RenderingServer.frame_post_draw
		check(stage.hud.loot_preview_active and stage.hud.loot_preview_progress>=.99,"Actual rendered preview opens on approach")
		var origin:Vector2i=Vector2i(stage.hud._native(body.position).floor())
		var gold:=Color("ddb65c")
		var seed:=HUD.loot_marker_seed(id,body.position)
		var start:float=(1.-HUD.loot_marker_phase(seed)+4./17.)/.82
		var matches:=0
		var visible_samples:=0
		var first:Image
		var changes:=0
		for frame in 4:
			stage.clock=start+float(frame)*.24
			stage._process(0.)
			stage.hud._process(0.)
			await process_frame
			await RenderingServer.frame_post_draw
			await process_frame
			await RenderingServer.frame_post_draw
			var lit:Image=stage.lit.get_texture().get_image()
			var tags:Image=stage.surface_buffer.get_texture().get_image()
			var screenshot:=OS.get_environment("TEMP").path_join("knightgame-loot-shimmer-%02d.png"%(frame+1))
			root.get_texture().get_image().save_png(screenshot)
			print("Saved finished gameplay shimmer frame: ",screenshot)
			stage.hud.loot_cues.hide()
			await process_frame
			await RenderingServer.frame_post_draw
			await process_frame
			await RenderingServer.frame_post_draw
			var base:Image=stage.lit.get_texture().get_image()
			stage.hud.loot_cues.show()
			var height:=roundi(lerpf(34.,37.,.5+.5*sin(stage.clock*3.4+TAU*HUD.loot_marker_phase(seed))))
			for y in range(3,height+1):
				var point:=origin-Vector2i(0,y)
				if not Rect2i(Vector2i.ZERO,lit.get_size()).has_point(point): continue
				var tag:=tags.get_pixelv(point).b
				if tag>.375 and tag<.475: continue # actual actor mask
				var alpha:=HUD.loot_marker_shimmer(Vector2i(0,-y),stage.clock,seed)
				var expected_pixel:=base.get_pixelv(point).lerp(gold,alpha)
				var pixel:=lit.get_pixelv(point)
				var error:=maxf(absf(pixel.r-expected_pixel.r),maxf(absf(pixel.g-expected_pixel.g),absf(pixel.b-expected_pixel.b)))
				if error<.045: matches+=1
				visible_samples+=1
				if first!=null and absf(first.get_pixelv(point).r-pixel.r)>.10: changes+=1
			if first==null: first=lit
		check(visible_samples>=100 and matches>=int(float(visible_samples)*.95),"Actual GPU shaft reaches native knight height and blends seed/time-varying pigment (%d/%d cells)"%[matches,visible_samples])
		check(changes>20,"Actual gameplay shimmer moves visibly across the shaft (%d changes)"%changes)
		print("Loot marker graphical audit failures ",failures)
		quit(failures)
		return
	stage.player=body.position
	var prompt:Dictionary=demo.interaction_prompt()
	check(prompt.get("text","")=="Ctrl to loot" and prompt.get("bottom_right",false),"Loot hint is solely the small bottom-right Ctrl to loot")
	check(prompt.get("loot",{})==demo.cache_rewards(body) and prompt.get("loot_at",Vector2.INF)==body.position,"Preview is anchored to the marker and shows exact saved contents")
	check(stage.hud.loot_cues.material is ShaderMaterial and stage.hud.loot_cues.material.shader.resource_path=="res://loot_marker_mask.gdshader" and stage.hud.loot_cues.material.get_shader_parameter("surfaces")==stage.surface_buffer.get_texture(),"Loot indicator is separately composed against the paired actual actor material pass")
	for position:Vector2 in [Vector2(14,14),Vector2(1268,706),Vector2(640,360)]:
		var geometry:Dictionary=stage.hud.loot_preview_geometry(position,6)
		check(Rect2(10,10,1260,700).encloses(geometry.rect) and geometry.anchor==position,"Tooltip bounds remain anchored and on screen")
	var geometry:Dictionary=stage.hud.loot_preview_geometry(Vector2(640,360),6)
	check(geometry.rect.position==Vector2(662,374) and not geometry.has("endpoint") and not geometry.has("margin"),"Larger bare slots sit a little farther beside/below the marker without wrapper or connector")
	var items:Array=[{"id":"sword"},{"id":"gold"},{"id":"torch"},{"id":"wooden_shield"},{"id":"oil"},{"id":"surcoat"}]
	var first:Rect2=stage.hud.loot_preview_cell(geometry,0)
	var second:Rect2=stage.hud.loot_preview_cell(geometry,1)
	var next_row:Rect2=stage.hud.loot_preview_cell(geometry,5)
	check(first.size==Vector2(72,73) and second.position.x-first.end.x==2. and next_row.position.y-first.end.y==2.,"Only individual slots occupy the compact grid with two-pixel gaps")
	check(stage.hud.loot_preview_hover(geometry,items,first.get_center())==Inventory.item_info("sword").label and stage.hud.loot_preview_hover(geometry,items,second.get_center())=="Gold","Hover returns actual equipment label and Gold")
	check(stage.hud.loot_preview_hover(geometry,items,Vector2(first.end.x+1.,first.get_center().y))=="" and stage.hud.loot_preview_hover(geometry,items,next_row.get_center()+Vector2(74.,0))=="","Hover excludes grid gaps and unoccupied cells")
	check(stage.hud.loot_preview_layer is Node2D,"Preview has no input-consuming Control")
	check(stage.get_node("/root/GamePointer").get_parent()==root and stage.get_node("/root/GamePointer").layer>30 and stage.get_node("/root/GamePointer").reticle is Node2D,"Pointer is a non-input-consuming foreground canvas above both the loot preview and common screen shader")
	check(stage.hud.action_hint_layer.get_parent()==stage.hud and stage.hud.action_hint_layer.get_index()>stage.hud.loot_preview_layer.get_index(),"Action hint gets a dedicated style-independent HUD layer")
	var motion:=InputEventMouseMotion.new()
	motion.position=second.get_center()
	root.push_input(motion,true)
	check(stage.pointer==motion.position and stage.hud.loot_preview_hover(geometry,items,stage.pointer)=="Gold","Actual root mouse motion is mapped into the preview's screen-space slot")
	for mouse:Vector2 in [Vector2(14,14),Vector2(1268,706)]:
		check(Rect2(10,10,1260,700).encloses(stage.hud.loot_hover_geometry("Heraldic tunic",mouse)),"Hover name remains inside viewport boundaries")
	# Drive the actual preview transition method with known time steps and
	# live interaction prompts to avoid depending on frame rate.
	stage.hud.set_process(false)
	stage.hud._clear_loot_preview()
	stage.hud.loot_prompt=prompt
	stage.hud._update_loot_preview(.045)
	check(stage.hud.loot_preview_active and is_equal_approx(stage.hud.loot_preview_progress,.25) and stage.hud.loot_preview_layer.modulate.a>0. and stage.hud.loot_preview_layer.modulate.a<1.,"Preview fades in gradually rather than snapping")
	stage.hud._update_loot_preview(.135)
	check(is_equal_approx(stage.hud.loot_preview_layer.modulate.a,1.),"Preview reaches full opacity at the end of the fade")
	stage.player=outside_player
	stage.hud.loot_prompt=demo.interaction_prompt()
	stage.hud._update_loot_preview(.045)
	check(not stage.hud.loot_preview_active and stage.hud.loot_preview_snapshot.loot_at==body.position and not stage.hud.loot_preview_items.is_empty() and stage.hud.loot_preview_layer.modulate.a>0. and stage.hud.loot_preview_layer.modulate.a<1.,"Leaving preview range preserves its world anchor/content during fade-out but disables hover")
	stage.player=body.position
	stage.hud.loot_prompt=demo.interaction_prompt()
	stage.hud._update_loot_preview(.045)
	check(stage.hud.loot_preview_active and is_equal_approx(stage.hud.loot_preview_layer.modulate.a,1.),"Quick re-entry reverses an in-progress fade without flicker")
	stage.player=outside_player
	stage.hud.loot_prompt=demo.interaction_prompt()
	stage.hud._update_loot_preview(.18)
	check(stage.hud.loot_preview_snapshot.is_empty() and stage.hud.loot_preview_items.is_empty() and stage.hud.loot_preview_layer.modulate.a==0.,"Fully faded preview clears cached loot")
	stage.player=body.position
	stage.hud.loot_prompt=demo.interaction_prompt()
	stage.hud._update_loot_preview(.18)
	# Physical Right Ctrl and old F cannot claim loot.
	var keypress:=InputEventKey.new()
	keypress.physical_keycode=KEY_F
	keypress.pressed=true
	root.push_input(keypress)
	keypress.physical_keycode=KEY_CTRL
	keypress.location=KEY_LOCATION_RIGHT
	root.push_input(keypress)
	keypress.pressed=false
	root.push_input(keypress)
	await process_frame
	check(not stage.floor_state.opened.has(id),"Right Ctrl and old F do not collect")
	# Chord cancellation: Ctrl+an unrelated key should not trigger action.
	keypress.location=KEY_LOCATION_LEFT
	keypress.pressed=true
	root.push_input(keypress)
	var other_key:=InputEventKey.new()
	other_key.physical_keycode=KEY_A
	other_key.pressed=true
	root.push_input(other_key)
	other_key.pressed=false
	root.push_input(other_key)
	keypress.pressed=false
	root.push_input(keypress)
	await process_frame
	check(not stage.floor_state.opened.has(id),"Ctrl chord does not accidentally loot")
	keypress.pressed=true
	root.push_input(keypress)
	keypress.pressed=false
	root.push_input(keypress)
	await process_frame
	check(stage.floor_state.opened.has(id) and is_equal_approx(demo.inventory.condition_of(owned),.81) and demo.inventory.backpack.count(owned)==old_count,"Real Left Ctrl search preserves previously owned gear and condition")
	check(demo.status=="" and not demo.interaction_prompt().has("loot"),"Successful loot shows no Found notice or stale preview")
	stage.hud.loot_prompt=demo.interaction_prompt()
	stage.hud._update_loot_preview(.045)
	check(not stage.hud.loot_preview_active and not stage.hud.loot_preview_snapshot.is_empty() and stage.hud.loot_preview_layer.modulate.a>0.,"Successful claim starts a visual fade-out, without stale hover or interaction")
	stage.hud._update_loot_preview(.18)
	check(stage.hud.loot_preview_snapshot.is_empty() and stage.hud.loot_preview_layer.modulate.a==0.,"Claimed preview disappears completely when fading ends")
	stage.hud.set_process(true)

	var collected:=true
	for item:String in expected:
		collected=collected and demo.inventory.owns(item) and is_equal_approx(demo.inventory.condition_of(item),expected[item])
	check(collected,"Newly collected gear retains exact seeded condition")
	check(not demo.open_cache(body) and not stage.dropped_loot().any(func(p):return p.id==id),"No second reward via stale body object")
	check(stage.visible_props(Rect2(body.position-Vector2(50,50),Vector2(100,100))).any(func(p):return p[1].kind=="corpse" and p[1].corpse.id==id),"Searched corpse still present")
	# Exercise the same standalone left Ctrl input for a reachable fixture.
	check(demo.inventory.move("torch","left_arm"),"Equip starter torch for actual lighting interaction")
	var lighting_spot:Dictionary={}
	for fixture:Dictionary in stage.plan.fixtures:
		if not lighting_spot.is_empty(): break
		for heading in range(8):
			var fixture_approach:Vector2=fixture.position+Vector2.from_angle(TAU*heading/8.)*36.
			if stage._resolve_player(fixture_approach).distance_to(fixture_approach)>1.: continue
			stage.player=fixture_approach
			var light_target:Array=demo._nearby()
			if not light_target.is_empty() and light_target[1]=="fixture" and light_target[2].id==fixture.id:
				lighting_spot=fixture
				break
	check(not lighting_spot.is_empty() and demo.interaction_prompt().get("text","")=="Ctrl to light" and demo.interaction_prompt().get("bottom_right",false),"Reachable unlit fixture shows bottom-right Ctrl lighting prompt")
	if not lighting_spot.is_empty():
		keypress.pressed=true
		root.push_input(keypress)
		keypress.pressed=false
		root.push_input(keypress)
		await process_frame
		check(stage.floor_state.lit_fixtures.has(lighting_spot.id) and demo.status=="","Actual Left Ctrl lights a fixture without an X lit notice")
	# Check actual stair and camp proximity prompts, not just style text.
	for target:Array in [["up",stage.plan.entry,"Ctrl to ascend"],["down",stage.plan.exit,"Ctrl to descend"],["camp",stage._fire_position(),"Ctrl to light campfire"]]:
		var expected_kind:String=target[0]
		var at:Vector2=target[1]
		var was_lit:bool=stage.floor_state.fire
		if expected_kind=="camp": stage.floor_state.fire=false
		var reached:=false
		for radius:float in [0.,16.,32.,48.]:
			if reached: break
			for heading in range(8):
				var point:=at+Vector2.from_angle(heading*TAU/8.)*radius
				if stage._resolve_player(point).distance_to(point)>1.: continue
				stage.player=point
				var actual:Dictionary=demo.interaction_prompt()
				if actual.get("kind","")!=expected_kind: continue
				reached=actual.get("text","")==target[2] and actual.get("bottom_right",false)
				if reached: break
		check(reached,"Actual "+expected_kind+" interaction hint is bottom-right")
		if expected_kind=="camp":
			stage.floor_state.fire=true
			var lit_hint:Dictionary=demo.interaction_prompt()
			check(lit_hint.get("kind","")=="camp" and lit_hint.get("text","")=="C to camp" and lit_hint.get("bottom_right",false),"Actual lit camp uses bottom-right C action")
			stage.floor_state.fire=was_lit
	stage.player=old_player
	# Debug-spawn and kill another foe (no new enemy designs), then switch
	# directly to another floor without an ordinary stair snapshot.
	stage.spawn_random("penitent")
	var debug_id:String="debug_foe_0"
	check(stage.actor_by_id.has(debug_id),"Existing admin enemy spawn receives a persistent ID")
	var other=stage.actor_by_id[debug_id]
	other.hp=0.
	other.mode="dead"
	stage._enemy_killed(other,Vector2.LEFT)
	var body2:Dictionary=stage.floor_state.corpses["corpse_"+debug_id].duplicate(true)
	var rubble:Dictionary=stage.plan.breakables[0]
	stage.break_rubble(rubble)
	var fixture:Dictionary=stage.plan.fixtures[0]
	stage.floor_state.lit_fixtures[fixture.id]=true
	stage.hp=64
	stage.stamina=67.
	var mark_count:int=stage.painting.snapshot_remains().size()
	demo._enter_floor(1)
	check(demo.stage.hp==64 and is_equal_approx(demo.stage.stamina,67.),"Direct floor entry snapshots previous HP and stamina (%s, %.3f)"%[demo.stage.hp,demo.stage.stamina])
	await process_frame
	_freeze(demo.stage)
	check(demo.run.floors[0].corpses[id]==body and demo.run.floors[0].corpses[body2.id]==body2 and demo.run.floors[0].marks.size()>=mark_count,"Direct transition persists both bodies and unsettled debris")
	demo.teleport("floor:1")
	var until:=Time.get_ticks_msec()+10000
	while demo.loading_floor and Time.get_ticks_msec()<until: await process_frame
	await process_frame
	stage=demo.stage
	_freeze(stage)
	check(demo.run.depth==0 and not stage.actor_by_id.has(source.id) and not stage.actor_by_id.has(debug_id),"Navigation returns to original floor without resurrecting either killed enemy")
	check(stage.floor_state.corpses[id]==body and stage.floor_state.corpses[body2.id]==body2 and stage.floor_state.opened.has(id),"Returning restores both unclaimed and claimed corpse ledgers exactly")
	check(stage.floor_state.broken.has(rubble.id) and stage.floor_state.lit_fixtures.has(fixture.id),"Destroyed rubble and lit fixture also restored")
	demo._enter_floor(8)
	_freeze(demo.stage)
	var demons:int=0
	var demon_before:int=demo.inventory.gold
	for src:Dictionary in demo.stage.plan.enemies:
		if src.kind!="demon": continue
		var d=demo.stage.actor_by_id[src.id]
		d.hp=0.
		d.mode="dead"
		demo.stage._enemy_killed(d,Vector2.UP)
		if not demo.stage.floor_state.corpses.has("corpse_"+src.id): demons+=1
	check(demons>0 and demo.inventory.gold==demon_before,"Generated deep demon deaths create neither corpses nor rewards")
	demo._enter_floor(0,"resume")
	stage=demo.stage
	_freeze(stage)
	check(demo.checkpoint(),"Full run saved successfully")
	# Migrate a legacy dead-enemy record that lacks the new corpse ledger.
	var saved:Dictionary=demo.store.load_slot(1)
	var old:Dictionary=saved.floors[0].corpses[id].duplicate(true)
	saved.floors[0].corpses.erase(id)
	# Prior saves did not track corpse opened IDs. Remove it as well;
	# migration must not grant any retroactive loot.
	saved.floors[0].opened.erase(id)
	check(demo.store.save_run(saved)==OK,"Created isolated legacy-style save")
	demo._resume_slot(1)
	await process_frame
	stage=demo.stage
	_freeze(stage)
	var migrated:Dictionary=stage.floor_state.corpses[id]
	check(migrated.loot.is_empty() and migrated.position==old.position and not stage.actor_by_id.has(source.id),"Legacy dead enemy receives visible body but no retroactive reward")
	# Restore the original exact valid save for fresh-process check.
	saved.floors[0].corpses[id]=old
	saved.floors[0].opened[id]=true
	demo.store.save_run(saved)
	print("Corpse loot audit failures ",failures)
	quit(failures)
