extends SceneTree
const TorchFlame = preload("res://torch_flame.gd")
const CampFlame = preload("res://camp_flame.gd")
const Calendar=preload("res://expedition/run_calendar.gd")
const Roster=preload("res://expedition/follower_roster.gd")

var failures:=0
var checks:=0
# The graphical runner fixes simulation at 60 FPS. Count process frames,
# not wall time: software rendering may need more than four real seconds
# to process even a 1.15-second (69-frame) camp tween.
const TRANSITION_FRAME_LIMIT:=240

func check(ok:bool, words:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",words)
	if not ok: failures+=1

# Capture the actual floor render calls (native atlas/region/placement),
# apart from GPU drawing, to prove the native fire cells and sparks animate.
class FlameProbe:
	var draws:Array=[]
	var sparks:Array=[]
	func draw_prop_sprite(texture,dest,support,brightness,region,flame):
		draws.append({"texture":texture,"dest":dest,"region":region,"flame":flame})
	func draw_torch_spark(spark,support,lift):
		sparks.append(spark)

func _initialize()->void:
	call_deferred("_test")

func _press(keycode:int)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=keycode
	if keycode==KEY_CTRL:
		event.location=KEY_LOCATION_LEFT
		event.ctrl_pressed=true
	event.pressed=true
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	event.ctrl_pressed=false
	root.push_input(event,true)

func _wait(demo, opened:bool)->bool:
	for _frame in range(TRANSITION_FRAME_LIMIT):
		var exists:=is_instance_valid(demo.surface_camp)
		if opened and exists and not demo.surface_camp.transitioning: return true
		if not opened and not exists: return true
		await process_frame
	return false

func _wait_pose(stage, low:float, high:float)->bool:
	for _frame in range(TRANSITION_FRAME_LIMIT):
		if stage.camp_zoom_active and stage.camp_pose_amount>low and stage.camp_pose_amount<high: return true
		await process_frame
	return false

func _capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	var path:String=OS.get_cmdline_user_args()[0]
	root.get_texture().get_image().save_png(path.path_join(name))

func _audit_seated_fixture_light(stage)->void:
	if DisplayServer.get_name()=="headless": return
	# Compare the real post-light buffer with just the bonfire disabled.
	# Keep the same silhouette, camera, clock, other fixtures and all
	# material pixels. The visible camp art itself remains unchanged.
	var was_processing:bool=stage.is_processing()
	stage.set_process(false)
	await process_frame
	await RenderingServer.frame_post_draw
	var tags:Image=stage.surface_buffer.get_texture().get_image()
	var lit:Image=stage.lit.get_texture().get_image()
	var lamps:PackedVector4Array=stage.light.get_shader_parameter("fixtures")
	var camp_idx:int=stage.light.get_shader_parameter("campfire_fixture")
	var without:=lamps.duplicate()
	var disabled:Vector4=without[camp_idx]
	disabled.z=0.
	without[camp_idx]=disabled
	stage.light.set_shader_parameter("fixtures",without)
	await process_frame
	await RenderingServer.frame_post_draw
	var unlit:Image=stage.lit.get_texture().get_image()
	stage.light.set_shader_parameter("fixtures",lamps)
	await process_frame
	await RenderingServer.frame_post_draw
	stage.set_process(was_processing)
	var center:=Vector2i((stage.player+stage.painting.position)*.5)
	var area:=Rect2i(center-Vector2i(35,65),Vector2i(70,80)).intersection(Rect2i(Vector2i.ZERO,tags.get_size()))
	var count:=0
	var increased:=0
	var total:=0.
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var m:=tags.get_pixel(x,y)
			if m.b<=.375 or m.b>=.475 or (m.g<.08 and m.b>.429): continue
			var diff:=lit.get_pixel(x,y).get_luminance()-unlit.get_pixel(x,y).get_luminance()
			total+=diff
			count+=1
			if diff>1./255.: increased+=1
	var gain:=total/maxi(count,1)
	print("Seated fixture illumination: ",count," registered hero pixels, mean gain ",gain,", brighter ",increased)
	check(count>=35 and gain>.01 and increased>=count*.5,"Actual bonfire independently brightens the seated avatar's material-registered pixels")

func _audit_rendered_flame_seam(stage)->void:
	if DisplayServer.get_name()=="headless": return
	# Draw real native GPU pigment at each authored time step across the
	# formerly reversing bank 3 seam, not a standalone atlas preview.
	var was_processing:bool=stage.is_processing()
	var saved_clock:float=stage.camp_visual_clock
	stage.set_process(false)
	var foot:Vector2=stage._fire_position()
	var seed_value:=hash(Vector2i(foot))
	var epoch:=0
	while CampFlame.bank_at(epoch,seed_value)!=3: epoch+=1
	var capture_dir:=""
	var frame_count:=15
	var start_tick:=epoch*CampFlame.BANK_LENGTH+CampFlame.BANK_LENGTH-7
	if not OS.get_cmdline_user_args().is_empty():
		# Two complete consecutive live banks produce a 4.57s loop whose
		# first/last bank boundaries share the native combustion seam.
		capture_dir=OS.get_cmdline_user_args()[0].path_join("live-seam-frames")
		DirAccess.make_dir_recursive_absolute(capture_dir)
		start_tick=epoch*CampFlame.BANK_LENGTH
		frame_count=CampFlame.BANK_LENGTH*2
	var previous:Image
	var minimum:=CampFlame.CELL.x*CampFlame.CELL.y
	var maximum:=0
	var transitions:=0
	var exact_crop:=true
	for offset in range(frame_count):
		stage.camp_visual_clock=float(start_tick+offset)/CampFlame.FPS+.00001
		stage.light.set_shader_parameter("campfire_clock",stage.camp_visual_clock)
		stage.painting.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var pigment:Image=stage.world_buffer.get_texture().get_image()
		var top:=Vector2i(((foot-Vector2(CampFlame.HEARTH)*2.).snapped(Vector2(2,2))+stage.painting.position)*.5)
		var area:=Rect2i(top,CampFlame.CELL)
		if not Rect2i(Vector2i.ZERO,pigment.get_size()).encloses(area):
			exact_crop=false
			break
		var fresh:=pigment.get_region(area)
		if not capture_dir.is_empty():
			# The actual lit dungeon viewport, cropped around the fixed
			# hearth (before the final CRT filter), enlarged as a whole.
			var lit:Image=stage.lit.get_texture().get_image()
			var hearth:=top+CampFlame.HEARTH
			var scene_rect:=Rect2i(hearth-Vector2i(42,31),Vector2i(84,62))
			if Rect2i(Vector2i.ZERO,lit.get_size()).encloses(scene_rect):
				var shot:=lit.get_region(scene_rect)
				shot.resize(shot.get_width()*4,shot.get_height()*4,Image.INTERPOLATE_NEAREST)
				shot.save_png(capture_dir.path_join("frame-%03d.png"%offset))
			else: exact_crop=false
		if previous!=null:
			var changed_pixels:=0
			for y in CampFlame.CELL.y:
				for x in CampFlame.CELL.x:
					if fresh.get_pixel(x,y)!=previous.get_pixel(x,y): changed_pixels+=1
			minimum=mini(minimum,changed_pixels)
			maximum=maxi(maximum,changed_pixels)
			transitions+=1
		previous=fresh
	stage.camp_visual_clock=saved_clock
	stage.light.set_shader_parameter("campfire_clock",saved_clock)
	stage.painting.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	stage.set_process(was_processing)
	print("Actual GPU bonfire bank-3 seam: ",transitions," transitions, ",minimum,"-",maximum," visible changed texels")
	check(exact_crop and transitions==frame_count-1 and minimum>=75 and maximum<=220,"Real native dungeon renderer advances every tested flame step through the formerly jittering bank seam")

func _test()->void:
	var dark:=preload("res://art/dungeon_props/camp_unlit.png").get_image()
	var embers:=preload("res://art/dungeon_props/camp_lit.png").get_image()
	check(dark.get_size()==Vector2i(72,48) and embers.get_size()==dark.get_size(),"Both complete native decal states use same grid")
	var alpha_ok:=true
	var changed:=0
	for y in dark.get_height():
		for x in dark.get_width():
			var a:=dark.get_pixel(x,y)
			var b:=embers.get_pixel(x,y)
			if a.a!=b.a or a.a not in [0.,1.]: alpha_ok=false
			if a!=b: changed+=1
	check(alpha_ok and changed>30,"Unlit and lit fire share stable opaque ground, with energized ember pixels")
	var flame=CampFlame.ATLAS
	var pixels:=flame.get_image()
	var all_frames:Dictionary={}
	var frame_art_ok:=pixels.get_size()==Vector2i(36*16,30*12)
	for frame in range(CampFlame.BANKS*CampFlame.BANK_LENGTH):
		var cell:=pixels.get_region(CampFlame.rect_at(frame))
		var box:=cell.get_used_rect()
		var hot:=0
		var pale:=0
		var opaque:=0
		var perimeter:=0
		for y in range(cell.get_height()):
			for x in range(cell.get_width()):
				var c:=cell.get_pixel(x,y)
				if c.a not in [0.,1.]: frame_art_ok=false
				if c.a==0.: cell.set_pixel(x,y,Color(0,0,0,0))
				if c.a==1.:
					opaque+=1
					for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
						var q:Vector2i=Vector2i(x,y)+d
						if not Rect2i(Vector2i.ZERO,CampFlame.CELL).has_point(q) or cell.get_pixelv(q).a==0.:
							perimeter+=1
					if c.r>.92 and c.g>.65: hot+=1
					if c.r>.92 and c.g>.91: pale+=1
		frame_art_ok=frame_art_ok and box.size.x>=21 and box.size.x<=28 and box.size.y>=22 and box.size.y<=30 and hot>=110 and pale>=10 and pale<55 and opaque<box.size.x*box.size.y*.70 and float(perimeter)/maxi(1,opaque)>.30
		all_frames[cell.get_data()]=true
	check(frame_art_ok and all_frames.size()>=180,"192 native 36x30 cells, at least 180 distinct; ragged perimeter, volumetric silhouettes and bounded hot cores")
	var seam:=pixels.get_region(CampFlame.rect_at(0))
	var seam_ok:=true
	for bank in range(CampFlame.BANKS):
		var next_seam:=pixels.get_region(CampFlame.rect_at(bank*CampFlame.BANK_LENGTH))
		for y in range(CampFlame.CELL.y):
			for x in range(CampFlame.CELL.x):
				var a:=seam.get_pixel(x,y)
				var b:=next_seam.get_pixel(x,y)
				# Godot's alpha-border import may modify RGB under fully
				# transparent pixels; visible colors must match exactly.
				if a.a!=b.a or (a.a>0. and a!=b): seam_ok=false
	check(seam_ok,"Every flame bank shares the same coherent transition frame")
	var minimum_motion:=CampFlame.CELL.x*CampFlame.CELL.y
	var maximum_motion:=0
	for cell_index in CampFlame.BANKS*CampFlame.BANK_LENGTH:
		var next_index:=floori(float(cell_index)/CampFlame.BANK_LENGTH)*CampFlame.BANK_LENGTH+posmod(cell_index+1,CampFlame.BANK_LENGTH)
		var a_image:=pixels.get_region(CampFlame.rect_at(cell_index))
		var b_image:=pixels.get_region(CampFlame.rect_at(next_index))
		var changed_pixels:=0
		for y in CampFlame.CELL.y:
			for x in CampFlame.CELL.x:
				var a_color:=a_image.get_pixel(x,y)
				var b_color:=b_image.get_pixel(x,y)
				if a_color.a!=b_color.a or (a_color.a>0. and a_color!=b_color): changed_pixels+=1
		minimum_motion=mini(minimum_motion,changed_pixels)
		maximum_motion=maxi(maximum_motion,changed_pixels)
	print("Ragged Flare adjacent visible texel changes: ",minimum_motion,"-",maximum_motion," including bank seams")
	check(minimum_motion>=95 and maximum_motion<=190,"Every authored flame transition advances substantial smooth motion, including final seam frames")
	var clock_ok:=true
	var prev_tick:=-1
	var repeats:=0
	var longest:=0
	for sample in 600:
		var sample_time:=float(sample)/60.
		var live_tick:=CampFlame.tick_at(sample_time)
		if live_tick==prev_tick: repeats+=1
		else: repeats=1
		longest=maxi(longest,repeats)
		if live_tick<prev_tick or live_tick>prev_tick+1 or CampFlame.source_at(sample_time,42)!=CampFlame.source_for_tick(live_tick,42): clock_ok=false
		prev_tick=live_tick
	check(clock_ok and longest<=3 and prev_tick==209 and CampFlame.FPS==21.,"Regular 21fps native playback sampled at 60fps never skips, rewinds or holds beyond three render frames")
	var banks:Dictionary={}
	var never_repeated:=true
	var last:=-1
	for epoch in range(128):
		var next:=CampFlame.bank_at(epoch,42)
		never_repeated=never_repeated and next!=last
		banks[next]=true
		last=next
	check(banks.size()==CampFlame.BANKS and never_repeated,"Seeded playback chooses all four banks and never repeats adjacent banks")

	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	var demo=flow.active
	flow.tuning.values.godmode=false
	demo.store.directory="user://dungeon-camp-regression"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var floor_stage=demo.stage
	floor_stage.player=floor_stage.plan.camp
	floor_stage.set_physics_process(false)
	_press(KEY_C)
	await process_frame
	check(not is_instance_valid(demo.surface_camp),"C is not available before bonfire is lit")
	check(floor_stage.light.get_shader_parameter("campfire_fixture")==-1,"Unlit camp contributes no high-output fixture")
	# Use the actual interaction binding, not the low-level fixture helper.
	var starting_body:Dictionary=demo.inventory.body.duplicate(true)
	var starting_accessories:Array=demo.inventory.accessories.duplicate()
	demo.inventory.body.right_arm=""
	demo.inventory.body.left_arm=""
	demo.inventory.accessories.erase("lantern")
	check(not floor_stage.is_calm() and not demo.inventory.has_torch_equipped(),"Alert fixture with no equipped working light")
	_press(KEY_CTRL)
	await process_frame
	await process_frame
	check(not floor_stage.floor_state.fire and not is_instance_valid(demo.surface_camp),"No working light cannot ignite an Alert hearth")
	demo.inventory.body.right_arm="torch"
	demo.inventory.set_condition("torch",1.,false)
	check(demo.interaction_prompt().get("text")=="Ctrl to light campfire","Alert hearth offers the ignition prompt")
	await _capture("dungeon-camp-alert-unlit.png")
	_press(KEY_CTRL)
	await process_frame
	await process_frame
	check(floor_stage.floor_state.fire and not floor_stage.is_calm() and not is_instance_valid(demo.surface_camp) and demo.status.is_empty(),"Left Ctrl ignites the hearth on an Alert floor without opening camp or a misleading warning")
	var lit_save:Dictionary=demo.store.load_slot(1)
	check(lit_save.floors[0].fire and not lit_save.floors[0].anchor,"Alert ignition persists without unlocking a Calm anchor")
	check(demo.interaction_prompt().get("kind","")!="camp","Lit Alert hearth no longer offers the unavailable camp action")
	await _capture("dungeon-camp-alert-lit.png")
	_press(KEY_CTRL)
	await process_frame
	check(not is_instance_valid(demo.surface_camp) and demo.status.is_empty(),"Repeated Ctrl never starts a camp or adds a threat warning")
	demo.inventory.body.assign(starting_body)
	demo.inventory.accessories.assign(starting_accessories)
	# Exercise all real fixture bindings simultaneously, including the
	# strongest brazier and camp. The bonfire occupies exactly one slot.
	for fixture:Dictionary in floor_stage.plan.fixtures:
		floor_stage.light_fixture(fixture)
	var lamps:PackedVector4Array=floor_stage.light.get_shader_parameter("fixtures")
	var camp_index:int=floor_stage.light.get_shader_parameter("campfire_fixture")
	var count:int=floor_stage.light.get_shader_parameter("fixture_count")
	var power:float=floor_stage.light.get_shader_parameter("campfire_power")
	var brazier:Vector4
	for i in range(count):
		if lamps[i].z==floor_stage.FIXTURE_RADII.brazier: brazier=lamps[i]
	var bonfire:Vector4=lamps[camp_index]
	check(camp_index>=0 and camp_index<count and count<=8 and count==floor_stage.plan.fixtures.size()+1,"Every lit fixture and single camp emitter fit the fixed array")
	check(bonfire.z>=brazier.z*1.75 and bonfire.w>=28. and power>=1.5,"Actual bonfire radius and power exceed the brazier substantially")
	var mid_gap:=180.
	var camp_strength:=pow(1.-smoothstep(0.,bonfire.z,mid_gap),1.6)*power
	var brazier_strength:=pow(1.-smoothstep(0.,brazier.z,mid_gap),1.6)
	check(camp_strength>5.*brazier_strength and bonfire.z>300. and brazier.z<300.,"Shader attenuation supports brighter far-reaching illumination, not just brighter pixels")
	var probe:=FlameProbe.new()
	var old_clock:float=floor_stage.camp_visual_clock
	var foot:Vector2=floor_stage._fire_position()
	floor_stage.camp_visual_clock=0.
	floor_stage.draw_prop_flame(probe,foot,{"kind":"camp_flame"})
	floor_stage.camp_visual_clock=1./floor_stage.CAMP_FLAME_FPS+.001
	floor_stage.draw_prop_flame(probe,foot,{"kind":"camp_flame"})
	floor_stage.camp_visual_clock=old_clock
	check(probe.draws.size()==2 and probe.draws[0].texture==flame and probe.draws[0].flame and probe.draws[0].dest.size==Vector2(72,60) and probe.draws[0].region.size==Vector2(36,30) and probe.draws[0].dest.position==(foot-Vector2(36,52)).snapped(Vector2(2,2)) and probe.draws[0].region.position!=probe.draws[1].region.position,"Real floor advances compact self-emissive atlas at native pitch, exactly centered on hearth")
	var camp_sparks:=0
	var torch_sparks:=0
	for tick in range(1,151):
		floor_stage.camp_visual_clock=tick*.08
		probe=FlameProbe.new()
		floor_stage.draw_prop_flame(probe,foot,{"kind":"camp_flame"})
		camp_sparks+=probe.sparks.size()
		torch_sparks+=TorchFlame.mounted_sparks(floor_stage.camp_visual_clock,hash(Vector2i(foot)),foot).size()
		var repeat_probe:=FlameProbe.new()
		floor_stage.draw_prop_flame(repeat_probe,foot,{"kind":"camp_flame"})
		if repeat_probe.sparks!=probe.sparks: camp_sparks=-1000000
	floor_stage.camp_visual_clock=old_clock
	check(camp_sparks>torch_sparks*4 and torch_sparks>0,"Bonfire emits substantially more independently seeded sparks than torch; fixed-time draws keep world anchors")
	_press(KEY_C)
	await process_frame
	check(not is_instance_valid(demo.surface_camp),"C is unavailable while dungeon threats remain even if lit")
	for foe in floor_stage.enemies: foe.hp=0.
	demo._update_floor_status()
	check(demo.interaction_prompt().get("text")=="C to camp","Lit Calm hearth offers the separate camp action")
	_press(KEY_CTRL)
	await process_frame
	check(not is_instance_valid(demo.surface_camp),"Ctrl never opens the camp even after clearing threats")
	# Place reachable loot farther from the player than the closer lit
	# hearth; the latter cannot mask the Ctrl loot preview or steal input.
	var nearby_id:="corpse_debug_foe_camp_ignition_audit"
	var nearby_position:Vector2=floor_stage.player+Vector2(32,0)
	for offset:Vector2 in [Vector2(32,0),Vector2(-32,0),Vector2(0,32),Vector2(0,-32)]:
		var candidate:Vector2=floor_stage.player+offset
		if floor_stage.interaction_clear(candidate,nearby_id):
			nearby_position=candidate
			break
	floor_stage.floor_state.corpses[nearby_id]={"id":nearby_id,"kind":"bandit","source_enemy":nearby_id.trim_prefix("corpse_"),"sprite":"penitent","heading":2,"position":nearby_position,"loot":{"gold":3},"condition":{}}
	var gold_before:int=demo.inventory.gold
	var nearby_prompt:Dictionary=demo.interaction_prompt()
	check(nearby_prompt.get("loot_id","")==nearby_id and nearby_prompt.get("text")=="Ctrl to Loot All","Lit Calm hearth cannot mask the available Ctrl loot preview")
	_press(KEY_CTRL)
	await process_frame
	await process_frame
	check(demo.inventory.gold==gold_before+3 and floor_stage.floor_state.opened.has(nearby_id) and not is_instance_valid(demo.surface_camp),"Actual Ctrl loots beside the lit hearth, never opens camp")
	floor_stage.player=floor_stage.plan.entry
	_press(KEY_C)
	await process_frame
	check(not is_instance_valid(demo.surface_camp),"C cannot open camp from far away")
	floor_stage.player=floor_stage._fire_position()+Vector2(-56,16)
	floor_stage.direction=Vector2.RIGHT
	await process_frame
	var before:Vector2=floor_stage.view_size
	var before_pos:Vector2=floor_stage.player
	var before_setting:float=floor_stage.settings.distance
	var mins:float=demo.run.minutes
	# Actual held torch and shield exercise visual-only suppression of
	# hand-held parts and their self-light/physical emission.
	demo.inventory.body.right_arm="torch"
	demo.inventory.body.left_arm="shield"
	demo.inventory.accessories.erase("lantern")
	demo.inventory.set_condition("torch",.67,false)
	demo.inventory.set_condition("lantern",.74,false)
	var gear_before:Dictionary=demo.inventory.body.duplicate(true)
	var accessory_before:Array=demo.inventory.accessories.duplicate(true)
	var condition_before:Dictionary=demo.inventory.condition.duplicate(true)
	var direction_before:Vector2=floor_stage.direction
	var visual_before_enter:float=floor_stage.camp_visual_clock
	# Provide one unlocked and one locked destination in this disposable
	# run so the live dungeon camp has meaningful destination buttons.
	demo._state(1).anchor=true
	demo._state(2).anchor=false
	_press(KEY_C)
	await process_frame
	await process_frame
	check(is_instance_valid(demo.surface_camp) and demo.suspended and floor_stage.paused and demo.surface_camp.transitioning,"C starts gradual close-up and suspends the actual dungeon")
	check(await _wait_pose(floor_stage,.45,.72),"Real zoom tween passes intermediate seated phase")
	floor_stage.painting.trace_headless()
	var middle:int=floor_stage.painting.knight.j.frame
	check(floor_stage.painting.knight.j.clip=="SitDown" and middle>0 and middle<8,"Actual painting rig lowers the knight through an intermediate unarmed pose")
	await _capture("dungeon-camp-lowering.png")
	check(await _wait(demo,true),"Actual menu enters after slow zoom")
	var visual_after_enter:float=floor_stage.camp_visual_clock
	check(visual_after_enter>visual_before_enter and is_equal_approx(float(floor_stage.light.get_shader_parameter("campfire_clock")),visual_after_enter) and is_equal_approx(float(floor_stage.light.get_shader_parameter("clock")),float(floor_stage.clock)),"Camp entry preserves the monotonic bonfire clock and leaves other fixture time frozen")
	check(demo.stage==floor_stage and floor_stage.view_size.x<before.x and floor_stage.settings.distance==before_setting and floor_stage.player==before_pos,"Live scene zooms with no teleport or settings mutation")
	check(demo.surface_camp.dungeon_stage==floor_stage and not demo.surface_camp.scene_visible and demo.surface_camp.menu.visible and demo.surface_camp.date_hud.visible and demo.surface_camp.date_hud.text==Calendar.label(demo.run.minutes) and not demo.date_hud.visible and not demo.day_night_dial.visible and demo.floor_hud.visible,"Same field camp menu overlays real dungeon with one centered calendar and no globe")
	await process_frame
	var camp_rings:Array=floor_stage.hud.organ_layout().rings
	check(camp_rings[0].position.y==camp_rings[1].position.y and camp_rings[2].position.y==camp_rings[0].position.y and camp_rings[2].position.x>camp_rings[1].position.x and camp_rings[2].end.y<=180.,"Actual dungeon camp compacts the live native medallions into its upper-left row")
	var player_grid:GridContainer=demo.surface_camp.player_actions_grid
	var visible_actions:Array=player_grid.get_children().filter(func(node):return node.visible)
	var extent:Vector2=visible_actions[0].size
	var first:Vector2=visible_actions[0].position
	var packed:bool=visible_actions[0].text=="Leave" and visible_actions[1].text=="Sleep" and visible_actions[2].text=="Pray"
	for i in visible_actions.size():
		var action:Button=visible_actions[i]
		packed=packed and action.size==extent and action.position.distance_to(first+Vector2((i%3)*(extent.x+8),floori(i/3.)*(extent.y+8)))<.5
	var all_buttons:Array=demo.surface_camp.menu.find_children("*","Button",true,false)
	var destination_texts:Array=[]
	for node in all_buttons:
		if node.get_parent()!=player_grid:destination_texts.append(node.text)
	check(packed and not all_buttons.any(func(node):return node.text=="Follower actions" or "Anchor" in node.text) and destination_texts==["Town","Floor 2"],"Live dungeon menu keeps its uniform player actions and compact Town/Floor destination labels, with no Anchor or follower toggle")
	floor_stage.painting.trace_headless()
	floor_stage.painting._bind_lamps(floor_stage.player)
	check(floor_stage.camp_pose_amount>=.999 and floor_stage.painting.knight.j.clip in ["Sit","SitDown"] and floor_stage.camp_avatar_pose().clip=="Sit","Finished actual scene is seated, not a held combat pose")
	check(floor_stage.painting.knight.primary.is_empty() and floor_stage.painting.knight.secondary.is_empty() and floor_stage.painting.knight.torch_cores.is_empty() and floor_stage.painting.knight.self_light_cores.is_empty() and floor_stage.light.get_shader_parameter("hero_lamp_count")==0 and floor_stage.light.get_shader_parameter("hand_lamp")==Vector4.ZERO and floor_stage.light.get_shader_parameter("carried_torch")==0.,"Seated avatar suppresses held flame and separate hand-carried light")
	check(demo.inventory.body==gear_before and demo.inventory.accessories==accessory_before and demo.inventory.condition==condition_before and floor_stage.direction==direction_before,"Camp changes presentation only; gear, burn condition and aiming direction remain intact")
	await _audit_seated_fixture_light(floor_stage)
	await _audit_rendered_flame_seam(floor_stage)
	await _capture("dungeon-camp-seated-menu.png")
	# A real generated/recruited follower exposes the live left skills
	# sidebar; check its actual bounds against every compact organ.
	var saved_followers:Array=demo.run.followers.duplicate(true)
	var saved_serial:int=demo.run.follower_serial
	var offers:=Roster.make_offers(13)
	var woman:Dictionary=offers.filter(func(record):return record.role=="woman")[0]
	var recruit:Dictionary=Roster.recruit(demo.run,woman)
	var camp=demo.surface_camp
	camp._show_follower_actions()
	for i in 3:await process_frame
	var follower_panel:Control=camp.follower_overlay.find_child("FollowerSkills",true,false)
	var panel_clear:=not recruit.is_empty() and is_instance_valid(follower_panel)
	if panel_clear:
		for ring:Rect2 in camp_rings:panel_clear=panel_clear and not follower_panel.get_global_rect().intersects(ring)
		panel_clear=panel_clear and not follower_panel.get_global_rect().intersects(camp.menu.get_child(0).get_global_rect()) and follower_panel.get_global_rect().position.y>=camp_rings[0].end.y+8.
	check(panel_clear,"Real dungeon follower sidebar remains beneath native organs without covering them or the player actions")
	await _capture("dungeon-camp-organ-sidebar.png")
	camp._hide_follower_panel()
	demo.run.followers=saved_followers
	demo.run.follower_serial=saved_serial
	# Capture the same live finished scene unobscured by menu for auditing.
	if DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().is_empty():
		demo.surface_camp.menu.hide()
		demo.surface_camp.title_label.hide()
		await _capture("dungeon-camp-seated.png")
		demo.surface_camp.menu.show()
		demo.surface_camp.title_label.show()
	check(demo.run.minutes-mins<2. and not demo.surface_camp.menu.find_children("*","Label",true,false).any(func(label:Label):return label.visible and not label.text.is_empty()),"Dungeon camp transition freezes expedition clock; menu has no flavor text")
	var t:float=floor_stage.camp_visual_clock
	var gameplay_time:float=floor_stage.clock
	floor_stage._process(.09)
	var timed_probe:=FlameProbe.new()
	floor_stage.draw_prop_flame(timed_probe,foot,{"kind":"camp_flame"})
	check(is_equal_approx(floor_stage.camp_visual_clock,t+.09) and floor_stage.paused and floor_stage.clock==gameplay_time and timed_probe.draws[0].region==Rect2(CampFlame.source_at(floor_stage.camp_visual_clock,hash(Vector2i(foot)))) and timed_probe.sparks==CampFlame.sparks(floor_stage.camp_visual_clock,hash(Vector2i(foot)),foot),"Actual floor uses one real-delta monotonic clock for flame region, sparks and fixture during camp pause")
	demo.run.food=2
	demo.surface_camp.refresh_dungeon_buttons()
	demo.surface_camp.dungeon_buttons.eat.pressed.emit()
	check(demo.run.food==1,"Actual menu action retains dungeon meal mechanics")
	var visual_before_exit:float=floor_stage.camp_visual_clock
	demo.surface_camp.exit_button.pressed.emit()
	check(await _wait_pose(floor_stage,.36,.63),"Exit runs the same native seated sequence backwards while still paused")
	floor_stage.painting.trace_headless()
	check(floor_stage.painting.knight.j.clip=="SitDown" and int(floor_stage.painting.knight.j.frame)<8 and int(floor_stage.painting.knight.j.frame)>0 and floor_stage.paused,"Actual painting rig rises through intermediate frame before gameplay resumes")
	await _capture("dungeon-camp-rising.png")
	check(await _wait(demo,false) and demo.stage==floor_stage and not demo.suspended and floor_stage.view_size==before and not floor_stage.camp_zoom_active and floor_stage.player==before_pos and demo.date_hud.visible and not demo.day_night_dial.visible and demo.floor_hud.visible and demo.date_hud.text==Calendar.surface_label(demo.run.minutes),"Exit reverses zoom and resumes exact same scene, position, camera and dungeon clock")
	var combat_rings:Array=floor_stage.hud.organ_layout().rings
	check(combat_rings[0].position.x==combat_rings[1].position.x and combat_rings[2].position.x==combat_rings[0].position.x and combat_rings[2].position.y>combat_rings[1].position.y,"Leaving the actual dungeon camp restores the combat organ stack")
	var exit_probe:=FlameProbe.new()
	floor_stage.draw_prop_flame(exit_probe,foot,{"kind":"camp_flame"})
	check(floor_stage.camp_visual_clock>visual_before_exit and is_equal_approx(float(floor_stage.light.get_shader_parameter("campfire_clock")),floor_stage.camp_visual_clock) and exit_probe.draws[0].region==Rect2(CampFlame.source_at(floor_stage.camp_visual_clock,hash(Vector2i(foot)))) and exit_probe.sparks==CampFlame.sparks(floor_stage.camp_visual_clock,hash(Vector2i(foot)),foot),"Camp exit retains the uninterrupted live flame, sparks and physical fixture phase")
	floor_stage.painting.trace_headless()
	floor_stage.painting._bind_lamps(floor_stage.player)
	check(floor_stage.camp_pose_amount==0. and floor_stage.painting.knight.j.clip not in ["SitDown","Sit","StandUp"] and floor_stage.painting.knight.torch_cores.has(1) and floor_stage.light.get_shader_parameter("hero_lamp_count")>0 and demo.inventory.body==gear_before and demo.inventory.accessories==accessory_before,"Exit restores original loaded gear and lighting, no stranded rest phase")
	# A separately mounted lantern is not a hand-held item, so it remains
	# visually attached and lit while the hands stay empty.
	demo.inventory.accessories.append("lantern")
	# A second valid hearth approach gives the proof an alternate angle.
	var alternate:Vector2=floor_stage._fire_position()+Vector2(-40,-39)
	var previous:Vector2=floor_stage.player
	floor_stage.player=alternate
	if not floor_stage.camp_nearby(): floor_stage.player=previous
	floor_stage.hp=44
	floor_stage.stamina=17.
	demo.run.minutes=21.*60.
	_press(KEY_C)
	await process_frame
	check(await _wait(demo,true),"Dungeon C can be reused")
	floor_stage.painting.trace_headless()
	floor_stage.painting._bind_lamps(floor_stage.player)
	check(floor_stage.painting.knight.self_light_cores.has(0) and floor_stage.painting.knight.torch_cores.is_empty() and floor_stage.light.get_shader_parameter("hero_lamp_count")==1 and floor_stage.light.get_shader_parameter("carried_torch")==1. and demo.inventory.lantern_mounted(),"Mounted lantern stays attached and lit, independently of absent held torch")
	if DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().is_empty():
		demo.surface_camp.menu.hide()
		demo.surface_camp.title_label.hide()
		await _capture("dungeon-camp-seated-mounted-lantern.png")
		demo.surface_camp.menu.show()
		demo.surface_camp.title_label.show()
	# A failed rest save must return to the same seated menu at the old
	# time and exact stage physiology, rather than regenerate for free.
	var old_dir:String=demo.store.directory
	var old_time:float=demo.run.minutes
	var old_rest:float=demo.run.last_rest
	var old_hp:float=floor_stage.hp
	var old_stamina:float=floor_stage.stamina
	var old_cap:float=floor_stage.stamina_cap
	var expected_wake:float=demo.camp_sleep_plan().wake
	demo.store.directory=old_dir.path_join("run_1.cfg") # existing disposable file, not a writable directory
	demo.surface_camp.rest_button.pressed.emit()
	check(await _wait(demo,true) and demo.run.minutes==old_time and demo.run.last_rest==old_rest and floor_stage.hp==old_hp and floor_stage.stamina==old_stamina and floor_stage.stamina_cap==old_cap and demo.surface_camp.message.visible and floor_stage.camp_zoom_active,"Failed dawn checkpoint fades back into the same seated camp, restoring exact physiology and clock")
	demo.store.directory=old_dir
	demo.surface_camp.rest_button.pressed.emit()
	# Repeated exit/rest input is ignored during the blackout transaction.
	demo.surface_camp.request_rest()
	demo.surface_camp.request_exit()
	var fade_down:=false
	var pre_black:=false
	var restored_black:=false
	var fade_up:=false
	var invalid_change:=false
	var first_change:=false
	var checked_black:=false
	for _frame in range(TRANSITION_FRAME_LIMIT):
		if not is_instance_valid(demo.surface_camp):break
		var opacity:float=demo.surface_camp.fade.color.a
		var rest_changed:bool=demo.run.minutes!=old_time
		if not rest_changed and opacity>.05 and opacity<.95: fade_down=true
		if not rest_changed and opacity>=.999: pre_black=true
		if opacity>=.999 and not checked_black and DisplayServer.get_name()!="headless":
			checked_black=true
			await RenderingServer.frame_post_draw
			var shot:Image=root.get_texture().get_image()
			var mean:=0.
			var samples:=0
			for y in range(0,shot.get_height(),12):
				for x in range(0,shot.get_width(),12):
					mean+=shot.get_pixel(x,y).get_luminance()
					samples+=1
			check(mean/maxi(samples,1)<.01,"Actual dungeon rest blackout obscures the rendered scene and HUD")
			if not OS.get_cmdline_user_args().is_empty(): shot.save_png(OS.get_cmdline_user_args()[0].path_join("dungeon-rest-black.png"))
		if not rest_changed and (floor_stage.hp!=old_hp or floor_stage.stamina!=old_stamina): invalid_change=true
		if rest_changed and not first_change:
			first_change=true
			if opacity<.999: invalid_change=true
		if rest_changed and opacity>=.999: restored_black=true
		if rest_changed and opacity>.05 and opacity<.95: fade_up=true
		await process_frame
	check(fade_down and pre_black and restored_black and fade_up and not invalid_change,"Dungeon health, stamina and dawn advance only at full black between the two real fades")
	check(await _wait(demo,false) and demo.status.is_empty() and demo.notice_time==0. and not floor_stage.camp_zoom_active and not demo.suspended and demo.date_hud.visible and not demo.day_night_dial.visible and demo.date_hud.text==Calendar.surface_label(demo.run.minutes),"Rest until sunrise exits the same dungeon with the new date/hour and no globe or success popup")
	await _capture("dungeon-rest-dawn.png")
	var saved:Dictionary=demo.store.load_slot(1)
	check(saved.hp==100 and is_equal_approx(float(saved.stamina),100.) and saved.location=="floor" and saved.depth==0 and saved.floors[0].fire,"Rest persists real floor health and stamina with no hunger penalty and lit fire, without teleport")
	check(saved.minutes==expected_wake and saved.last_rest==saved.minutes,"Rest saves computed full recovery wake time")
	# Flat decals are rendered as paired ground art before actor sorting;
	# unlike a foreground standing object, the fireplace is still present
	# even when the player walks straight across it.
	floor_stage.player=floor_stage._fire_position()-Vector2(0,4)
	var props:Array=floor_stage.visible_props(Rect2(floor_stage.player-Vector2(100,100),Vector2(200,200)))
	check(props.any(func(p):return p[1].kind=="camp" and p[1].lit),"Lit camp remains in actual scene from its overlapping north edge")
	check(not floor_stage.prop_collision.any(func(box):return box.has_point(floor_stage._fire_position())),"Campfire has no standing-object collision footprint")
	print("Dungeon camp audit: %d checks; %d failures"%[checks,failures])
	quit(failures)
