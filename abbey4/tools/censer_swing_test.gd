extends SceneTree
const Art=preload("res://censer_swing_art.gd")
const Rig=preload("res://wardrobe.gd")
const Swing=preload("res://censer_swing.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
var checks:=0
var failures:=0
var emissions:Array=[]
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL "+msg)
func click(g,button:int,pressed:bool)->void:
	var e:=InputEventMouseButton.new()
	e.button_index=button;e.pressed=pressed;e.position=Vector2(840,360)
	g._input(e)
func tick(g,n:int)->void:
	for i in n:g.censer_swing.advance(Art.FRAME_TIME)
func run()->void:
	check(Art.FRAME_TIME>.066 and Art.FRAMES*Art.FRAME_TIME>1., "Slower continuous transverse attack")
	var depth_witness:=0
	check(preload("res://clerical_hand_art.gd").sway(.4)==1 and preload("res://clerical_hand_art.gd").sway(1.1)==2,"Slower passive pendulum reaches extreme at 1.1 seconds")
	var sheet:=Image.create_empty(8*88,Art.FRAMES*2*78,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("#302e27"))
	for hand in ["right_arm","left_arm"]:
		var r:=Rig.new()
		r.look.right_arm="censer" if hand=="right_arm" else "shield"
		r.look.left_arm="censer" if hand=="left_arm" else "shield"
		for h in 8:
			for f in Art.FRAMES:
				r.render(Art.clip(hand),f,h)
				var rect:=r.pixels.get_used_rect()
				var key:=1 if hand=="right_arm" else -1
				check(r.censer_cores.has(key) and r.relief.get_used_rect()==rect and not r.j.cut,"Native arm/material registration %s %d %d"%[hand,h,f])
				# The exact authored bowl/chain pixels crossing a visible shield
				# must survive the final shield-mask resolver.
				if f>=Art.ACTIVE_FIRST and f<=Art.ACTIVE_LAST:
					check(r.strike_depth,"Dedicated shield overlap resolve")
					var forward:=Vector2.from_angle(h*TAU/8.)
					var lift:=19.-Art.CHAIN_LENGTH*cos(float(Art.TILT[f]))
					var expected_lid:Vector2=Art.ground_world(forward,hand,f)*.5+Vector2.UP*(lift+3.)
					check(Vector2(r.censer_cores[key].position).distance_to(expected_lid)<2.,"Native bowl and world strike aligned")
					for at:Vector2i in r.shield_visible:
						if not r.strike_ink.has(at):continue
						var expected:Array=r.strike_ink[at]
						var q:=Vector2i(143-at.x,at.y) if r.mirror else at
						check(r.pixels.get_pixelv(q)==expected[0] and r.relief.get_pixelv(q)==expected[1],"Exact near strike pigment/material across shield")
						depth_witness+=1
				var crop:=Rect2i(Rig.ANCHOR-Vector2i(44,55),Vector2i(88,78))
				sheet.blend_rect(r.pixels,crop,Vector2i(h*88,(f+(0 if hand=="right_arm" else Art.FRAMES))*78))
	check(depth_witness>20,"Actual shield overlap witnessed")
	for h in 8:
		var forward:=Vector2.from_angle(h*TAU/8.)
		var side:=Vector2(-forward.y,forward.x)
		for hand in ["right_arm","left_arm"]:
			var start:=Art.ground_world(forward,hand,Art.ACTIVE_FIRST)/Vector2(1.,.51)
			var finish:=Art.ground_world(forward,hand,Art.ACTIVE_LAST)/Vector2(1.,.51)
			var sign:=1. if hand=="right_arm" else -1.
			check(start.dot(side)*sign>25. and finish.dot(side)*sign < -25.,"Strike traverses both flanks")
	check(sheet.save_png(OS.get_temp_dir().path_join("censer-lateral-sheet.png"))==OK,"Native censer contact sheet saved in platform temp")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	for pair in [["right_arm","censer"],["left_arm","shield"]]:
		var picker:OptionButton=studio.options[pair[0]]
		var i:int=studio.option_values[pair[0]].find(pair[1])
		picker.select(i);picker.item_selected.emit(i)
	check(Art.CLIPS[0] in studio.motion_values and Art.CLIPS[1] not in studio.motion_values,"Studio exposes only equipped handed swing")
	studio.motion_picker.select(studio.motion_values.find(Art.CLIPS[0]))
	studio.motion_picker.item_selected.emit(studio.motion_values.find(Art.CLIPS[0]))
	studio._process(.1)
	var area:=Area.new()
	area.configure_preview(studio.model,"male",{})
	root.add_child(area);area.set_physics_process(false)
	area._attack_press();area.advance_preview(.45,Vector2.ZERO,false,false)
	check(area.pose_clip==Art.CLIPS[0] and area.pose_frame>=3,"Actual detached test LMB animation")
	if DisplayServer.get_name()!="headless":
		area.queue_redraw()
		await process_frame;await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("censer-lateral-test-area.png"))==OK,"Actual detached test screenshot")
	area.queue_free();studio.queue_free()
	await process_frame
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://censer-swing-test-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await process_frame
	demo.set_process(false)
	var gear=demo.inventory
	for id in ["censer","sword","shield"]:
		if not gear.owns(id):gear.add_to_backpack(id)
	gear.add_to_backpack("incense",3);gear.load_censer("censer","incense")
	demo._enter_floor(0,"entry");await process_frame
	var g=demo.stage
	g.set_process(false);g.set_physics_process(false);g.resume_game()
	g.exploration=true;g.phase=g.Phase.FIGHT;g.settings.godmode=false
	g.mouse_in_window=false;g.direction=Vector2.RIGHT
	g.enemies.clear()
	for region:Rect2 in g.plan.floor_regions:
		var center:=region.get_center()
		if [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP].all(func(a):return g._clear_path(center,center+a*65.)):
			g.player=center;break
	check(g._clear_path(g.player,g.player+Vector2.RIGHT*60.),"Actual open floor region")
	g.censer_swing_emitted.connect(func(pos,fuel):emissions.append([pos,fuel]))
	gear.body.left_arm="shield";gear.body.right_arm="censer"
	g.stamina=100.;g.stamina_cap=100.
	var d=g.Devil.new();d.pos=g.player+Art.ground_world(Vector2.RIGHT,"right_arm",Art.RELEASE_FRAME);d.hp=20.;d.radius=10.;d.mode="idle"
	g.enemies.append(d)
	var flank:Array=[]
	for f in [Art.ACTIVE_FIRST,Art.ACTIVE_LAST]:
		var foe=g.Devil.new();foe.pos=g.player+Art.ground_world(Vector2.RIGHT,"right_arm",f);foe.hp=20.;foe.radius=6.;foe.mode="idle"
		g.enemies.append(foe);flank.append(foe)
	gear.toggle_censer()
	click(g,MOUSE_BUTTON_LEFT,true);click(g,MOUSE_BUTTON_LEFT,false)
	check(g.censer_swing.active() and g.censer_swing.hand=="right_arm" and g.swing==0. and g.stamina<100.,"Shield+censer LMB starts dedicated action")
	tick(g,Art.FRAMES+4)
	check(emissions.size()==1 and emissions[0][0]==g.player+Art.ground_world(Vector2.RIGHT,"right_arm",Art.RELEASE_FRAME) and emissions[0][1]=="incense","Exactly one actual world release")
	check(is_equal_approx(d.hp,20.-Swing.DAMAGE) and d.velocity.length()>0.,"One damage and push per swing")
	for foe in flank:check(is_equal_approx(foe.hp,20.-Swing.DAMAGE),"Actual strike hits both flanks exactly once")
	gear.toggle_censer();click(g,MOUSE_BUTTON_LEFT,true);click(g,MOUSE_BUTTON_LEFT,false);tick(g,Art.FRAMES+4)
	check(emissions.size()==1,"Unlit swing no emission")
	gear.body.left_arm="censer";gear.body.right_arm="sword"
	gear.toggle_censer()
	click(g,MOUSE_BUTTON_RIGHT,true);click(g,MOUSE_BUTTON_RIGHT,false)
	check(g.censer_swing.active() and g.censer_swing.hand=="left_arm","Weapon+censer RMB, anatomical left")
	tick(g,Art.FRAMES+4)
	check(emissions.size()==2 and emissions[1][0]==g.player+Art.ground_world(Vector2.RIGHT,"left_arm",Art.RELEASE_FRAME),"Opposite hand release")
	click(g,MOUSE_BUTTON_LEFT,true);click(g,MOUSE_BUTTON_LEFT,false)
	check(not g.censer_swing.active() and g.attack_queue>0.,"Weapon LMB unchanged")
	g.attack_queue=0.;g.attack_held=false;g.attack_bindings_down.clear()
	gear.empty_censer("censer");click(g,MOUSE_BUTTON_RIGHT,true);click(g,MOUSE_BUTTON_RIGHT,false);tick(g,Art.FRAMES+4)
	check(emissions.size()==2,"Empty censer never emits")
	gear.load_censer("censer","incense");gear.toggle_censer()
	g.stamina=0.
	click(g,MOUSE_BUTTON_RIGHT,true);click(g,MOUSE_BUTTON_RIGHT,false);tick(g,3)
	check(g.censer_swing.active() and g.censer_swing.last_frame<Art.ACTIVE_FIRST,"Exhaustion slows windup, not attack eligibility")
	g.censer_swing.clear();g.stamina=100.
	click(g,MOUSE_BUTTON_RIGHT,true);click(g,MOUSE_BUTTON_RIGHT,false);gear.body.left_arm="";tick(g,Art.FRAMES+4)
	check(emissions.size()==2 and not g.censer_swing.active(),"Stowed mid-windup does not emit")
	if DisplayServer.get_name()!="headless":
		g.enemies.clear()
		gear.body.left_arm="shield";gear.body.right_arm="censer"
		g.stamina=100.
		g.direction=Vector2.DOWN;g.mouse_in_window=false
		click(g,MOUSE_BUTTON_LEFT,true);click(g,MOUSE_BUTTON_LEFT,false);tick(g,Art.ACTIVE_LAST)
		g.settings.global_light=.6;g._process(0.);g.painting.queue_redraw()
		await process_frame;await RenderingServer.frame_post_draw
		check(g.lit.get_texture().get_image().save_png(OS.get_temp_dir().path_join("censer-lateral-actual.png"))==OK,"Actual dungeon swing capture")
	print("Censer swing: ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
