extends SceneTree
# Actual Game Demo generated floor, input/physics and production GL buffers.
const Bindings=preload("res://input_bindings.gd")
var checks:=0
var failures:=0
var game
var demo
var graphical:=false
var output:String
var reference_probe:SubViewport
var reference_material:ShaderMaterial
var parity_cases:=0
var parity_mismatch:=0
var full_contact_seen:=false
var blocked_probe_material:ShaderMaterial
var blocked_reference_material:ShaderMaterial

func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func _initialize()->void:
	run.call_deferred()

func setup_reference()->void:
	reference_probe=SubViewport.new();reference_probe.size=Vector2i.ONE
	reference_probe.disable_3d=true;reference_probe.render_target_update_mode=SubViewport.UPDATE_DISABLED
	var cell:=ColorRect.new();cell.size=Vector2.ONE
	reference_material=ShaderMaterial.new();reference_material.shader=preload("res://tools/touch_probe_reference.gdshader")
	cell.material=reference_material;reference_probe.add_child(cell);root.add_child(reference_probe)
func prepare_reference()->void:
	if not graphical or not game.touch_sense.overlay.visible:return
	var candidate:ShaderMaterial=game.touch_sense.probe_material
	for entry:Dictionary in reference_material.shader.get_shader_uniform_list():
		var key:String=entry.name
		var value:Variant=candidate.get_shader_parameter(key)
		if value!=null:reference_material.set_shader_parameter(key,value)
	reference_probe.render_target_update_mode=SubViewport.UPDATE_ONCE
func compare_probe()->void:
	if not graphical or not game.touch_sense.overlay.visible:return
	var candidate:ShaderMaterial=game.touch_sense.probe_material
	parity_cases+=1
	if int(candidate.get_shader_parameter("contact_count"))==52:full_contact_seen=true
	if reference_probe.get_texture().get_image().get_data()!=game.touch_sense.probe.get_texture().get_image().get_data():
		parity_mismatch+=1
		print("Touch probe parity mismatch on contact count ",candidate.get_shader_parameter("contact_count"))
func settle()->void:
	game._process(0.)
	game.painting.queue_redraw()
	for i in 3:
		if i==2 and graphical:prepare_reference()
		await process_frame
	if graphical:
		await RenderingServer.frame_post_draw
		compare_probe()

func probe()->float:
	return game.touch_sense.probe.get_texture().get_image().get_pixel(0,0).r

func capture(name:String)->void:
	if not graphical:return
	root.get_texture().get_image().save_png(output.path_join(name+".png"))
	game.frame.get_texture().get_image().save_png(output.path_join(name+"-frame.png"))
	game.lit.get_texture().get_image().save_png(output.path_join(name+"-lit.png"))

func press_ctrl()->void:
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_CTRL
	event.keycode=KEY_CTRL
	event.location=KEY_LOCATION_LEFT
	event.pressed=true
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event,true)

func fixture_site()->Dictionary:
	for fixture:Dictionary in game.plan.fixtures:
		for radius:float in [20.,28.,38.,48.]:
			for i in 8:
				var p:Vector2=game._resolve_player(fixture.position+Vector2.from_angle(i*TAU/8.)*radius)
				game.player=p
				var near:Array=demo._nearby()
				if not near.is_empty() and near[1]=="fixture" and near[2].id==fixture.id:
					return {"fixture":fixture,"point":p}
	return {}

func dark_pixels(a:Image,b:Image)->Dictionary:
	var changed:=0
	var gray:=0
	var bright:=0
	var total:=0
	# Audit every actual fragment inside the shader's native contact oval;
	# the untouched outside frame retains independently animated world cues.
	var foot:Vector2=game.touch_sense.overlay_material.get_shader_parameter("foot")
	var span:float=game.touch_sense.overlay_material.get_shader_parameter("span")
	var grid:=Vector2(game.world_buffer.size)
	for y in a.get_height():
		for x in a.get_width():
			var uv:Vector2=(Vector2(x,y)+Vector2(.5,.5))/Vector2(a.get_size())
			var p:Vector2=(((uv-Vector2(.5,.5))*span+Vector2(.5,.5))*grid).floor()
			if ((p+Vector2(.5,.5)-foot+Vector2(0.,13.))/Vector2(43.,39.)).length()>=1.:continue
			total+=1
			var on:=a.get_pixel(x,y)
			if on!=b.get_pixel(x,y):changed+=1
			if absf(on.r-on.g)<.005 and absf(on.r-on.b)<.005 and (on.r<.005 or absf(on.r-.64)<.005):
				gray+=1
				if on.r>.60:bright+=1
	return {"total":total,"changed":changed,"gray":gray,"bright":bright}

func warning_energy(a:Image,b:Image,rect:Rect2i)->Vector2:
	var changed:=0
	var energy:=0.
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var p:=a.get_pixel(x,y)
			var q:=b.get_pixel(x,y)
			if p!=q:changed+=1
			energy+=absf(p.get_luminance()-q.get_luminance())
	return Vector2(changed,energy)

func warning_frame()->Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return game.frame.get_texture().get_image()

func probe_frame()->float:
	prepare_reference()
	await process_frame
	await RenderingServer.frame_post_draw
	compare_probe()
	return probe()

func edge_overlap()->void:
	# Use an actual existing candle and a clear point that is strictly
	# beyond its radius at the player's feet/torso. Only the contact oval
	# can see it here, so the former two-point probe must remain dark.
	var candle:Dictionary={}
	for fixture:Dictionary in game.plan.fixtures:
		if fixture.kind=="candle":
			candle=fixture
			break
	check(not candle.is_empty(),"A real candle is available for footprint-overlap audit")
	if candle.is_empty():return
	game.floor_state.lit_fixtures[candle.id]=true
	game._sync_fixtures()
	var ground:Vector2=game._fixture_ground(candle)
	var found:=false
	for distance in [104.,116.,92.,128.]:
		for i in 12:
			var p:=ground+Vector2.from_angle(i*TAU/12.)*float(distance)
			if game._resolve_player(p).distance_to(p)>1. or not game._walls_clear(p,ground):continue
			game.player=p
			await settle()
			if probe()<.995:continue
			var count:int=game.touch_sense.probe_values.contact_count
			game.touch_sense.probe_material.set_shader_parameter("contact_count",2)
			var center_only:=await probe_frame()
			game.touch_sense.probe_material.set_shader_parameter("contact_count",count)
			var complete:=await probe_frame()
			if center_only>.01 or complete<.995:continue
			found=true
			break
		if found:break
	check(found,"Contact perimeter exits nightvision before the actual player's foot/torso reaches candlelight")
	if found:
		# The exposure texture and composed frame are separate viewports.
		# Wait for the restored full-footprint probe to propagate into
		# the actual rendered overlay before capturing its equality.
		await settle()
		var frame:Image=game.frame.get_texture().get_image()
		capture("03c-first-contact-overlap")
		game.touch_sense.overlay.hide()
		game.touch_sense.warning.hide()
		var plain:Image=await warning_frame()
		check(frame.get_data()==plain.get_data(),"Edge overlap restores the complete normal frame and hides warning exactly")
		game.touch_sense.overlay.show()
		game.touch_sense.warning.show()
		var old_clock:float=game.clock
		var stable:=true
		for clock in [.0,.2,.4,.6,.8]:
			game.clock=old_clock+clock
			await settle()
			stable=stable and probe()>=.995
		game.clock=old_clock
		check(stable,"Overlap mode stays stable across real wick-flicker phases")
	game.floor_state.lit_fixtures.clear()
	game._sync_fixtures()

func profile_pair(view:SubViewport,cell:ColorRect,label:String,prior:ShaderMaterial,actual:ShaderMaterial)->void:
	var before:Array[float]=[];var after:Array[float]=[]
	for index in 4:
		var old:=index==0 or index==3
		cell.material=prior if old else actual
		view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		for i in 3:await process_frame;await RenderingServer.frame_post_draw
		var witness:=view.get_texture().get_image().get_pixel(0,0).r
		for i in 20:
			var begin:=Time.get_ticks_usec()
			await process_frame;await RenderingServer.frame_post_draw
			view.get_texture().get_image()
			var elapsed:=float(Time.get_ticks_usec()-begin)*.001
			if old:before.append(elapsed)
			else:after.append(elapsed)
		print("Touch profile ",label," prior ",old," actual contacts ",cell.material.get_shader_parameter("contact_count")," exposure ",witness)
	before.sort();after.sort()
	print("Touch profile ",label," prior/new median ",before[20],"/",after[20],"ms p95 ",before[37],"/",after[37],"ms")
func profile_probe()->void:
	var actual:ShaderMaterial=game.touch_sense.probe_material.duplicate()
	var prior:ShaderMaterial=reference_material.duplicate()
	var view:=SubViewport.new();view.size=Vector2i.ONE;view.disable_3d=true;view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	var cell:=ColorRect.new();cell.size=Vector2.ONE;view.add_child(cell);root.add_child(view)
	current_scene.queue_free()
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED);Engine.max_fps=0
	reference_probe.render_target_update_mode=SubViewport.UPDATE_DISABLED
	await profile_pair(view,cell,"real mixed scene",prior,actual)
	await profile_pair(view,cell,"real cross-wall scene",blocked_reference_material,blocked_probe_material)
	# Out-of-range stress diagnostic, not representative gameplay:
	# force all contacts to execute even through eight nearby torches.
	for material:ShaderMaterial in [prior,actual]:material.set_shader_parameter("brightness",.00001)
	await profile_pair(view,cell,"forced sub-threshold",prior,actual)
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	output=OS.get_temp_dir().path_join("knightgame-darkness")
	if graphical:
		DirAccess.make_dir_recursive_absolute(output)
		setup_reference()
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	await process_frame
	demo=current_scene.active
	demo.store.directory="user://darkness-navigation-audit"
	demo.seed_text="42"
	demo._start_run()
	# The original fixture/topology oracle intentionally exercises a visited legacy floor.
	demo._state(0).dungeon_lights_camps_v1=false
	demo._enter_floor(0)
	game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	demo.set_process(false)
	game.enemies.clear()
	game.inventory.body.right_arm="sword"
	game.inventory.body.left_arm=""
	game.inventory.accessories.clear()
	game.settings.distance=16.
	game.settings.global_light=0.
	game.settings.brightness=1.
	game.settings.style="Default"
	game.settings.show_exit_path=false
	game.mouse_in_window=false
	game.zoom_distance=-1.
	game._set_distance(1.)
	game.floor_state.fire=false
	game.floor_state.lit_fixtures.clear()
	game._sync_fixtures()
	demo.run.minutes=0.
	game.player=game._resolve_player(game.plan.entry+Vector2(0.,35.))
	await settle()
	check(game.touch_sense!=null and game.touch_sense.overlay.visible and game.flame_power==0.,"Generated dungeon without equipment enables touch sense and removes fictitious candle")
	check(game.light.get_shader_parameter("dungeon_touch_enabled") and game.light.get_shader_parameter("hand_lamp")==Vector4.ZERO,"No physical carried emitter remains")
	var warning:Node2D=game.touch_sense.warning
	check(warning.visible and game.touch_sense.WARNING_TEXT=="You need a light source to explore deeper.","Exact warning shown during active contact navigation")
	check(absf(warning.position.x+game.touch_sense.warning_width*.5-float(game.frame.size.x)*.5)<=1. and warning.position.y==690.,"Native warning centered at bottom, separate from corner HUD")
	# A wide set of possible loot icons must never be covered by the cue.
	game.hud.loot_preview_snapshot={"loot_id":"audit"}
	game.hud.loot_preview_progress=1.
	game.hud.loot_preview_items.resize(12)
	game.touch_sense._sync_warning(game,true)
	var loot:Rect2=game.hud._loot_preview_layout().rect
	check(warning.position.y<loot.position.y,"Warning moves just above overlapping loot rows")
	game.hud.loot_preview_snapshot.clear()
	game.hud.loot_preview_items.clear()
	game.hud.loot_preview_progress=0.
	game.touch_sense._sync_warning(game,true)
	if graphical:
		check(probe()<.01,"Actual GPU probe sees no real light in dark dungeon")
		var warning_box:=Rect2i(Vector2i(warning.position)-Vector2i(4,24),Vector2i(int(game.touch_sense.warning_width)+8,30))
		game.touch_sense.warning_material.set_shader_parameter("pulse_clock",0.)
		var dim:Image=await warning_frame()
		game.touch_sense.warning_material.set_shader_parameter("pulse_clock",2.5)
		var bright:Image=await warning_frame()
		capture("01-warning-peak")
		warning.hide()
		var absent:Image=await warning_frame()
		var low:Vector2=warning_energy(dim,absent,warning_box)
		var high:Vector2=warning_energy(bright,absent,warning_box)
		print("Warning actual dim/bright native pixel counts and energy ",low," / ",high)
		check(high.x>150 and high.y>maxf(low.y*4.,20.),"Actual glyphs pulse from subdued to bright on the native rendered frame")
		warning.show()
		capture("01-unlit-navigation")
		# The actual HUD reticle can blend colored pixels over the
		# binary field. Audit the scene before this unrelated layer.
		game.hud.hide()
		game.hud.markers.hide()
		game.hud.reticle.hide()
		game.hud.loot_cues.hide()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var sensed:Image=game.frame.get_texture().get_image()
		game.touch_sense.overlay.hide()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var plain:Image=game.frame.get_texture().get_image()
		var counts:=dark_pixels(sensed,plain)
		print("Darkness native frame changed/gray/bright: ",counts)
		check(counts.changed>500 and counts.gray==counts.total and counts.bright>300,"Touch field uses actual two-tone grayscale and reveals usable silhouettes")
		game.touch_sense.overlay.show()
		game.hud.show()
		game.hud.markers.show()
		game.hud.reticle.show()
		game.hud.loot_cues.show()
	# Actual attack latch and movement physics remain independent of view.
	var attack:=InputEventMouseButton.new()
	attack.button_index=MOUSE_BUTTON_LEFT
	attack.pressed=true
	attack.position=Vector2(700,360)
	game._input(attack)
	check(game.attack_queue>0.,"Unlit knight still accepts normal weapon attack")
	if graphical:
		# An actual combat flash/trail is not an environmental lamp.
		game.flash=.9
		game.parry=.7
		await settle()
		check(probe()<.01,"Combat flash and parry cannot suppress sense without a physical source")
		game.flash=0.
		game.parry=0.
	attack=attack.duplicate()
	attack.pressed=false
	game._input(attack)
	game.attack_queue=0.
	var start:Vector2=game.player
	for i in 10:game._knight(1./60.,Vector2.RIGHT,false)
	check(game.player.distance_to(start)>1.,"Unlit knight still traverses actual collision-aware dungeon")
	var location:=fixture_site()
	check(not location.is_empty(),"A real reachable unlit dungeon fixture is available")
	if location.is_empty():
		quit(failures+1)
		return
	game.player=location.point
	await settle()
	if graphical:capture("01b-near-unlit-fixture")
	var prompt:Dictionary=demo.interaction_prompt()
	check(prompt.get("text","")=="Ctrl to light","Normal tactile fixture interaction is offered without a torch")
	press_ctrl()
	await process_frame
	await process_frame
	await settle()
	check(game.floor_state.lit_fixtures.has(location.fixture.id),"Actual left Ctrl lights fixture without a carried wick")
	if graphical:
		var exposure:=probe()
		print("Actual fixture exposure ",exposure)
		check(exposure>=.995,"Approaching a real illuminated fixture disables sensed grayscale")
		var visible:Image=game.frame.get_texture().get_image()
		capture("02-actual-fixture")
		game.touch_sense.overlay.hide()
		game.touch_sense.warning.hide()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		check(visible.get_data()==game.frame.get_texture().get_image().get_data(),"Real fixture normal frame is pixel-identical with overlay and warning hidden")
	# Remain unlit, move outside real light reach, and verify fallback returns.
	game.player=start
	await settle()
	if graphical:
		check(probe()<.01,"Walking back into darkness re-enables contact impression")
		capture("03-return-to-darkness")
	# A placed normal torch and roof daylight use the real shadowed buffer.
	game.placed_lights.append(game.player+Vector2(16.,12.))
	await settle()
	if graphical:check(probe()>=.995,"Real placed torch suppresses contact view")
	game.placed_lights.clear()
	game.floor_state.lit_fixtures.clear()
	game._sync_fixtures()
	if graphical:await edge_overlap()
	# A nearby source on the other side of a real wall must not turn
	# night vision off merely because its radius reaches the player.
	var across_wall:=false
	for wall:Rect2 in game.walls:
		if not wall.has_area():continue
		var axis:=Vector2.DOWN if wall.size.x>=wall.size.y else Vector2.RIGHT
		var half:=wall.size.y*.5 if axis==Vector2.DOWN else wall.size.x*.5
		var a:=wall.get_center()+axis*(half+20.)
		var b:=wall.get_center()-axis*(half+20.)
		if game._resolve_player(a).distance_to(a)>2. or game._resolve_player(b).distance_to(b)>2. or game._walls_clear(a,b):continue
		game.player=a
		game.placed_lights.append(b)
		await settle()
		across_wall=true
		if graphical:
			check(probe()<.01,"A close source occluded by actual masonry cannot disable contact view")
			capture("03b-wall-blocked-lamp")
			blocked_probe_material=game.touch_sense.probe_material.duplicate()
			blocked_reference_material=reference_material.duplicate()
		game.placed_lights.clear()
		break
	check(across_wall,"Actual generated wall supplies a valid cross-wall exposure test")
	game.player=start
	await settle()
	game.throwables._shatter("flame_flask",game.player+Vector2(24.,12.))
	await settle()
	if graphical:check(probe()>=.995,"Actual fire-flask zone suppresses contact view")
	game.throwables.zones.clear()
	game.throwables.images.clear()
	game.settings.global_light=.2
	await settle()
	check(not game.touch_sense.overlay.visible and not game.touch_sense.warning.visible,"Explicit global/debug lighting bypasses contact view and warning")
	game.settings.global_light=0.
	if not game.roof_fissures.is_empty():
		game.player=game._resolve_player(game.roof_fissures[0].position+Vector2(20.,32.))
		demo.run.minutes=720.
		await settle()
		if graphical:
			check(probe()>=.995,"Real skylight suppresses contact view")
			capture("04-roof-daylight")
	demo.run.minutes=0.
	game.inventory.set_condition("torch",1.)
	game.inventory.body.left_arm="torch"
	await settle()
	check(not game.touch_sense.overlay.visible and not game.touch_sense.warning.visible and game.touch_sense.probe.render_target_update_mode==SubViewport.UPDATE_DISABLED,"Equipped lit torch entirely bypasses touch rendering")
	if graphical:
		var normal:Image=game.lit.get_texture().get_image()
		var frame:Image=game.frame.get_texture().get_image()
		capture("05-equipped-torch")
		game.light.set_shader_parameter("dungeon_touch_enabled",false)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		check(normal.get_data()==game.lit.get_texture().get_image().get_data() and frame.get_data()==game.frame.get_texture().get_image().get_data(),"Equipped torch normal raw and visible frames are exactly unchanged by darkness feature")
		game.light.set_shader_parameter("dungeon_touch_enabled",true)
	# A depleted or switched-off light activates the fallback again.
	game.inventory.set_condition("torch",0.)
	game.inventory.body.left_arm=""
	game.player=start
	await settle()
	check(game.touch_sense.overlay.visible,"Depleted torch returns to touch view")
	if graphical:
		capture("06-final-darkness")
		# A real foe in the small sensed field must have a readable chalk
		# silhouette. Also verify the selected visual style is not altered.
		var foe=game.Devil.new()
		game._configure_enemy(foe,"small_demon")
		foe.mode="idle"
		foe.pos=game._resolve(game.player+Vector2(42.,0.),foe.radius)
		game.enemies.append(foe)
		game.settings.style="Age of Harvest"
		await settle()
		check(probe()<.01 and game.touch_sense.overlay.visible,"Dark vision remains local with enemy present and Age of Harvest style")
		capture("07-dark-foe")
		game.settings.distance=36.
		game.zoom_distance=-1.
		game._set_distance(1.)
		await settle()
		check(is_equal_approx(float(game.touch_sense.overlay_material.get_shader_parameter("span")),game.view_size.x/(game.VIEW.x*4.)),"Contact field remains on the same native grid at wider zoom")
		capture("08-dark-wide")
		game.settings.distance=16.
		game.zoom_distance=-1.
		game._set_distance(1.)
		game.placed_lights.append(game.player+Vector2(-16.,20.))
		await settle()
		check(probe()>=.995,"External light returns to the selected normal Age of Harvest style")
	if graphical:
		# Place an actual extra emitter outside its finite range in the
		# broadest open room. Its presence enables the 52 native contacts
		# without allowing an early illuminated sample to skip the rest.
		game.placed_lights=PackedVector2Array([Vector2(-9999.,-9999.)])
		for room:Vector2 in game.plan.rooms:
			game.player=game._resolve_player(room)
			await settle()
			if full_contact_seen:break
		check(full_contact_seen and probe()<.01,"Actual open-room 52-contact probe stays dark outside a physical source's reach")
		# Simultaneously exercise direct fixture, roof and mobile flame
		# branches, plus placed lamps in the same 52-contact field.
		game.placed_lights=PackedVector2Array()
		for i in 8:game.placed_lights.append(game.player+Vector2.from_angle(float(i)*TAU/8.)*float(32+16*i))
		game.floor_state.lit_fixtures[location.fixture.id]=true
		game._sync_fixtures()
		game.throwables._shatter("flame_flask",game.player+Vector2(12.,16.))
		game.enemies[0].pos=game._resolve(game.player+Vector2(42.,0.),game.enemies[0].radius)
		game.ignite_enemy(game.enemies[0])
		demo.run.minutes=720.
		await settle()
		var sources:Dictionary=game.touch_sense.probe_values
		check(int(sources.fixture_count)>0 and int(sources.extra_count)==8 and int(sources.throwable_fire_count)>0 and int(sources.dynamic_fixture_count)>0 and probe()>=.995,"Mixed real fixed, placed, flask and burning-actor sources reach actual field")

		check(parity_cases>=15 and parity_mismatch==0,"Original independent shader matches every real probe (including 52 contacts, center-only and perimeter toggles): %d/%d"%[parity_cases-parity_mismatch,parity_cases])
	if graphical and "--profile" in OS.get_cmdline_user_args():await profile_probe()
	print("Darkness navigation audit: ",checks," checks, failures ",failures)
	quit(failures)
