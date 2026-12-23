extends SceneTree
# Tattered marker: deterministic masks, upward pulse, independent base glint,
# actual spawned-floor scene and GPU pigment from the production compositor.
const HUD=preload("res://overlay.gd")
const Wardrobe=preload("res://wardrobe.gd")
const Layout=preload("res://expedition/layout.gd")
var checks:=0
var failures:=0
func check(ok:bool,description:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",description)
	if not ok: failures+=1
func _initialize()->void:
	run_test.call_deferred()

func _test_standing_height()->void:
	# Measure opaque body pixels, not padding, weapons, flames or mounted
	# lights; this exact render uses the same native pitch as gameplay.
	var model:=Wardrobe.new()
	var tallest:=0
	for outfit:Dictionary in [{"head":"helmet","chest":"chestplate"},{"under":"tunic"}]:
		model.equip(outfit,[])
		for heading in 8:
			for frame in 4:
				model.render("Idle",frame,heading)
				tallest=maxi(tallest,model.pixels.get_used_rect().size.y)
	check(HUD.LOOT_SHAFT_HEIGHT==tallest,"Shaft height equals actual maximum standing body: %d native pixels"%tallest)
	var seed:=HUD.loot_marker_seed("measured_head",Vector2(12,48))
	var peak_offset:float=(float(tallest)+HUD.LOOT_PULSE_HALF_WIDTH)/(float(tallest)+2.*HUD.LOOT_PULSE_HALF_WIDTH)
	var start:=HUD.LOOT_PULSE_SECONDS*(1.-HUD.loot_marker_phase(seed))
	var visible:=true
	for cycle in 16:
		var peak:=start+HUD.LOOT_PULSE_SECONDS*(float(cycle)+peak_offset)
		visible=visible and HUD.loot_marker_shimmer(Vector2i(0,-tallest),peak,seed)>.8
	check(visible,"Every tattering pattern visibly reaches the measured head height at its pulse peak")
func _test_math()->void:
	var seed:=HUD.loot_marker_seed("test_loot",Vector2(120,264))
	var offset:=HUD.loot_marker_phase(seed)*HUD.LOOT_PULSE_SECONDS
	var start:=HUD.LOOT_PULSE_SECONDS-offset
	var duration:=HUD.LOOT_PULSE_SECONDS
	check(is_equal_approx(duration,7.) and 2.*HUD.LOOT_PULSE_HALF_WIDTH>17.,"Pulse is slightly quicker at exactly seven seconds while preserving its broad length")
	var patterns:Dictionary={}
	var bottom:=0
	var middle:=0
	var top:=0
	var same:=true
	var full_absence:=true
	for cycle in 16:
		var t:=start+(cycle+.30)*duration
		var signature:=""
		for y in range(0,HUD.LOOT_SHAFT_HEIGHT+1):
			for x in range(-1,2):
				var cell:=Vector2i(x,-y)
				var present:=HUD.loot_marker_has_pixel(cell,t,seed)
				signature+="1" if present else "0"
				same=same and present==HUD.loot_marker_has_pixel(cell,t+.4*duration,seed)
				if y in range(0,8) and present: bottom+=1
				if y in range(14,22) and present: middle+=1
				if y in range(30,38) and present: top+=1
				if y>=18 and not present:
					full_absence=full_absence and HUD.loot_marker_shimmer(cell,t,seed)==0.
		patterns[signature]=true
	check(patterns.size()==16 and same and HUD.loot_marker_pattern(start+.3*duration,seed)==HUD.loot_marker_pattern(start+16.3*duration,seed),"All sixteen distinct masks remain fixed for one pulse, then loop")
	check(bottom>middle and middle>top and top<bottom*.45,"Tattering increasingly removes upper pixels (%d/%d/%d present)"%[bottom,middle,top])
	check(full_absence,"Missing upper cells stay completely transparent regardless of pulse")
	var indices:Dictionary={}
	for i in 64:
		var s:=HUD.loot_marker_seed("test_"+str(i),Vector2(i*21.,-15.))
		indices[HUD.loot_marker_pattern(0.,s)]=true
	check(indices.size()>=12,"Marker seeds spread the starting pattern across the sixteen positions")
	var travel:=float(HUD.LOOT_SHAFT_HEIGHT)+2.*HUD.LOOT_PULSE_HALF_WIDTH
	var speed:=travel/duration
	var peaks:=true
	for y:float in [2.,14.,28.,35.]:
		var expected:=start+(y+HUD.LOOT_PULSE_HALF_WIDTH)/speed
		var c:=Vector2i(0,-int(y))
		peaks=peaks and HUD.loot_marker_pulse(c,expected,seed)>.999 and HUD.loot_marker_pulse(c,expected-duration*.30,seed)<.01
	check(speed<10. and peaks,"Pulse crest climbs at %.2f native pixels/sec instead of repeating in place"%speed)
	var base_low:=1.
	var base_high:=0.
	var circle_min:=1.
	var circle_max:=0.
	var feathered:=true
	var continuity:=true
	for i in 560:
		var time:=start+float(i)/60.
		var a:=HUD.loot_marker_shimmer(Vector2i(0,0),time,seed)
		var b:=HUD.loot_marker_shimmer(Vector2i(4,0),time,seed)
		base_low=minf(base_low,a)
		base_high=maxf(base_high,a)
		circle_min=minf(circle_min,b)
		circle_max=maxf(circle_max,b)
		feathered=feathered and HUD.loot_marker_base(Vector2i(0,-18),time,seed)==0. and HUD.loot_marker_base(Vector2i(0,-16),time,seed)<.10
		continuity=continuity and absf(b-HUD.loot_marker_shimmer(Vector2i(4,0),time+1./60.,seed))<.04
	check(base_low>.40 and base_high-base_low>.10 and circle_min>.40 and circle_max-circle_min>.10,"Ground center and circle shimmer continuously, never losing their base brightness")
	check(feathered and continuity,"Base illumination feathers upward and circle glints never snap")

func frames()->void:
	await process_frame
	await process_frame

func run_test()->void:
	_test_math()
	_test_standing_height()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.tuning.values.godmode=false
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://tattered-loot-marker-test"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await frames()
	var stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	stage.hud.set_process(false)
	stage.resume_game()
	stage.enemies.clear()
	demo.inventory.move("torch","left_arm")
	var chest:Dictionary={}
	for cache:Dictionary in stage.plan.containers:
		var candidate:Dictionary=stage.prop_for_id(cache.id)
		if candidate.is_empty() or demo.cache_rewards(candidate).is_empty(): continue
		if candidate.get("locked",false): continue
		if stage.break_prop(candidate):
			chest=candidate
			break
	check(not chest.is_empty(),"An actual generated chest can be smashed to reveal a loot marker")
	if chest.is_empty(): quit(1);return
	stage.direction=stage.player.direction_to(chest.position)
	var reachable:=false
	for radius:float in [26.,36.,44.,16.,0.]:
		if reachable: break
		for i in 8:
			var pos:Vector2=chest.position+Vector2.from_angle(i*TAU/8.)*radius
			if stage._resolve_player(pos).distance_to(pos)>1.: continue
			stage.player=pos
			if demo.interaction_prompt().get("loot_id","")==chest.id: reachable=true;break
	check(reachable and demo.interaction_prompt().get("text")=="Ctrl to Loot All","An exposed marker uses exact bottom-right Ctrl to Loot All")
	if not reachable: quit(1);return
	var marker:Dictionary={}
	for m:Dictionary in stage.loot_markers(Layout.BOUNDS):
		if m.id==chest.id: marker=m;break
	check(not marker.is_empty() and marker.opacity==1.,"Production marker still reports full unobstructed opacity")
	if marker.is_empty(): quit(1);return
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		for i in 15:
			stage._process(.05)
			stage.hud._process(.05)
			await process_frame
			await RenderingServer.frame_post_draw
		var seed:=HUD.loot_marker_seed(marker.id,marker.position)
		var start:=HUD.LOOT_PULSE_SECONDS*(1.-HUD.loot_marker_phase(seed))
		var pigment:=Color("d96245") if marker.rare else Color("ddb65c")
		var origin:=Vector2i(stage.hud._native(marker.position).floor())
		var matches:=0
		var samples:=0
		var visibly_lit:=0
		var visibly_missing:=0
		var dir:=OS.get_environment("TEMP").path_join("knightgame-fixed-loot-row")
		DirAccess.make_dir_recursive_absolute(dir)
		var top_phase:float=(float(HUD.LOOT_SHAFT_HEIGHT)+HUD.LOOT_PULSE_HALF_WIDTH)/(float(HUD.LOOT_SHAFT_HEIGHT)+2.*HUD.LOOT_PULSE_HALF_WIDTH)
		var sample_phases:Array[float]=[.08,.32,.54,top_phase,1.+top_phase]
		for frame in sample_phases.size():
			stage.clock=start+sample_phases[frame]*HUD.LOOT_PULSE_SECONDS
			stage._process(0.)
			stage.hud._process(0.)
			await process_frame
			await RenderingServer.frame_post_draw
			await process_frame
			await RenderingServer.frame_post_draw
			var lit:Image=stage.lit.get_texture().get_image()
			var tags:Image=stage.surface_buffer.get_texture().get_image()
			root.get_texture().get_image().save_png(dir.path_join("pulse_%02d.png"%frame))
			stage.hud.loot_cues.hide()
			await process_frame
			await RenderingServer.frame_post_draw
			await process_frame
			await RenderingServer.frame_post_draw
			var base:Image=stage.lit.get_texture().get_image()
			stage.hud.loot_cues.show()
			for y in range(3,HUD.LOOT_SHAFT_HEIGHT+1):
				var cell:=Vector2i(0,-y)
				var point:=origin+cell
				if not Rect2i(Vector2i.ZERO,lit.get_size()).has_point(point): continue
				var tag:=tags.get_pixelv(point).b
				if tag>.375 and tag<.475: continue
				var alpha:=HUD.loot_marker_shimmer(cell,stage.clock,seed)
				var expect:=base.get_pixelv(point).lerp(pigment,alpha)
				var actual:=lit.get_pixelv(point)
				var error:=maxf(absf(actual.r-expect.r),maxf(absf(actual.g-expect.g),absf(actual.b-expect.b)))
				matches+=int(error<.05)
				samples+=1
				if error<.05 and alpha>.45: visibly_lit+=1
				if error<.05 and y>18 and alpha==0.: visibly_missing+=1
		check(samples>=100 and matches>=int(float(samples)*.94),"Actual GPU marker compositing matches native pigment (%d/%d)"%[matches,samples])
		check(visibly_lit>15 and visibly_missing>30,"Actual shaft shows both bright pulse cells and genuinely absent upper cells")
		print("Saved actual gameplay frames in ",dir)
	print("Tattered loot marker audit: ",checks," checks; failures ",failures)
	quit(failures)
