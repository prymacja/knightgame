extends SceneTree
# Shield bash exercises real input, native reticle pixel contact, both
# handednesses and actual arena/expedition physics. --preview renders
# actual launch scene hit and whiff with same authored Guard pose.
const DT:=1./60.
const SHIELDS:=["buckler","wooden_shield","plain_wooden_shield","shield","plain_shield","round_wooden_shield"]
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func frames()->void:
	await process_frame
	await process_frame
func click(g,down:bool,actual:=false)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_RIGHT
	event.pressed=down
	event.position=Vector2(850,360)
	event.global_position=event.position
	if actual: root.push_input(event,true)
	else: g._input(event)
func reset(g,item:String,left:bool,point:=Vector2(500,500))->void:
	g.pause_game()
	g.resume_game()
	g.set_process(false)
	g.set_physics_process(false)
	g.exploration=true
	g.phase=g.Phase.FIGHT
	g.settings.godmode=false
	g.mouse_in_window=false
	g.inventory.body.left_arm=item if left else "sword"
	g.inventory.body.right_arm="sword" if left else item
	if item in SHIELDS: g.inventory.set_condition(item,1.,false)
	g.inventory.accessories.clear()
	g.player=point
	g.velocity=Vector2.ZERO
	g.impulse=Vector2.ZERO
	g.direction=Vector2.RIGHT
	g.hp=100
	g.stamina=100.
	g.stamina_cap=100.
	g.swing=0.
	g.attack_linger_frames_left=0
	g.attack_pose_hold=false
	g.dodge=0.
	g.broken=0.
	g.barrier=g.guard_capacity()
	g.barrier_shown=g.barrier
	g.shield_lock=0.
	g.repair_wait=0.
	g.guard=false
	g.shieldless_aim=false
	g.parry=0.
	g.flash=0.
	g.injury=0.
	g.freeze=0.
	g.invulnerable=0.
	g.painting.sparks.clear()
	g.painting.touched.clear()
	g.painting.inner_touched.clear()
	g.painting.sword_touched.clear()
	g.painting.head_touched.clear()
	g.painting.traced_id=-1
	g.enemies.clear()
func tap(g,hold:=false,actual:=false)->void:
	click(g,true,actual)
	click(g,false,actual)
	click(g,true,actual)
	if not hold: click(g,false,actual)
func foe(g,at:Vector2):
	var d=g.Devil.new()
	d.pos=at
	d.hp=20.
	d.max_hp=20.
	d.radius=10.
	d.cooldown=20.
	d.mode="idle"
	g.enemies.append(d)
	return d
func oracle(g,item:String,point:Vector2,radius:float)->bool:
	# Pixel-square / circle overlap; not a rectangle, cone or reused helper.
	if point.dot(g.bash_direction)<=0.: return false
	var image:Image=g.guard_texture(item).get_image()
	var p:=point.rotated(PI*.5-g.bash_direction.angle())
	var origin:Vector2=g.guard_origin(item)
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x,y).a<=.5: continue
			var a:Vector2=(Vector2(x,y)-origin)*g.LIGHT_CELL
			var b:Vector2=a+Vector2.ONE*g.LIGHT_CELL
			if p.distance_to(p.clamp(a,b))<=radius+g.BASH_CONTACT_MARGIN+.00001: return true
	return false
func audit(g)->void:
	# Only change geometry in isolated arena, not generated saves.
	var walls:Array=g.walls.duplicate()
	var rocks:Array=g.rocks.duplicate()
	var obstacles:Array=g.obstacles.duplicate()
	var voids:Array=g.voids.duplicate()
	var bounds:Rect2=g.dungeon_bounds
	var regent:bool=g.has_regent
	g.has_regent=false
	g.walls=[]
	g.voids=[]
	g.obstacles.clear()
	g.dungeon_bounds=Rect2(0,0,1000,1000)
	var measured:Dictionary={}
	for item in SHIELDS:
		for left in [false,true]:
			reset(g,item,left)
			click(g,true,true)
			check(g.bash_tap_left==g.DOUBLE_TAP/maxf(1.,g.settings.attack_speed) and not g.bash_queued,"First RMB primes same speed-adjusted timing as LMB")
			click(g,true,true)
			check(not g.bash_queued,"Holding or repeated pressed events do not trigger bash")
			click(g,false,true)
			click(g,true,true)
			click(g,false,true)
			check(g.bash_queued,"%s hand %s real double RMB queued"%[item,left])
			g._knight(DT,Vector2.ZERO,false)
			check(g.shield_pose() and not g.guard and g.bash_remaining>0. and g.stamina==70. and g.swing==0.,"%s uses paid grounded shield pose"%item)
			var near=foe(g,g.player+Vector2.RIGHT*45.)
			var behind=foe(g,g.player-Vector2.RIGHT*40.)
			var far=foe(g,g.player+Vector2.RIGHT*160.)
			var flank=foe(g,g.player+Vector2(0.,110.))
			var origin:Vector2=g.player
			var early_alpha:float=g.bash_reticle_alpha()
			for i in 6: g._knight(DT,Vector2.ZERO,false)
			check(g.bash_reticle_alpha()>.95 and early_alpha<.6,"Reticle rapidly fades in")
			check(near.mode=="stagger" and near.hp==20. and near.velocity.x>0. and g.parry>1. and g.painting.sparks.size()==38,"Hit pushes without damage, stronger block particles emitted exactly once")
			check(g.painting.sparks.all(func(s):return s.gold and s.color.r>s.color.g and s.color.g>s.color.b*1.6),"Bash emits orange, never white, contact sparks")
			check(behind.mode=="idle" and far.mode=="idle" and flank.mode=="idle" and behind.velocity==Vector2.ZERO and far.velocity==Vector2.ZERO and flank.velocity==Vector2.ZERO,"No AoE, distant, flanking or rear hits")
			check(is_equal_approx(g.inventory.condition_of(item),1.) and is_equal_approx(g.barrier,g.guard_capacity()),"Bash uses stamina rather than permanent shield wear")
			var speed:float=near.velocity.length()
			for i in 7: g._knight(DT,Vector2.ZERO,false)
			check(g.bash_remaining>0. and g.bash_reticle_alpha()<=.05 and g.painting.sparks.size()==38,"Reticle fades before completion; repeated contact has no extra flash")
			while g.bash_remaining>0.: g._knight(DT,Vector2.ZERO,false)
			check(is_equal_approx(g.stamina,70.) and g.player.distance_to(origin)>32. and g.player.distance_to(origin)<35. and g.dodge==0.,"Fixed short directional step, no jump and one 30-point cost")
			check(not g.shield_pose(),"Release ends bash pose")
			check(is_equal_approx(speed,g.bash_push_speed(item)),"Uses configured shield-class impulse")
			var old_pos:Vector2=near.pos
			g.enemies.assign([near])
			for i in 55: g._devil(near,DT)
			var displacement:float=near.pos.distance_to(old_pos)
			if not measured.has(item): measured[item]=displacement
			check(near.hp==20. and displacement>20.,"Actual enemy movement produces knockback without modifying health")
	check(measured.buckler<measured.wooden_shield and measured.wooden_shield<measured.shield,"Measured physical pushback increases buckler < wood < metal: "+str(measured))
	check(is_equal_approx(measured.wooden_shield,measured.plain_wooden_shield) and is_equal_approx(measured.shield,measured.plain_shield) and is_equal_approx(measured.wooden_shield,measured.round_wooden_shield),"Plain and heraldic versions identical physics")
	# Native contact oracle across all eight directions and shield types.
	for item in SHIELDS:
		reset(g,item,true)
		g._begin_bash()
		for h in 8:
			g.bash_direction=Vector2.from_angle(h*TAU/8.)
			for x in [-65.,-25.,0.,25.,65.]:
				for y in [-12.,15.,32.,50.,75.]:
					var offset:=Vector2(x,y).rotated(g.bash_direction.angle()-PI*.5)
					var d=foe(g,g.player+offset)
					check(not g._bash_contact(d).is_empty()==oracle(g,item,offset,d.radius),"Native circle vs mask %s direction %d local [%s,%s]"%[item,h,x,y])
					g.enemies.clear()
		g._cancel_bash()
	reset(g,"shield",true)
	tap(g,false)
	check(g.bash_queued,"Second tap queued without relying on held second press")
	for i in 15: g._knight(DT,Vector2.ZERO,false)
	check(g.bash_remaining==0. and g.parry==0. and g.flash==0. and g.painting.sparks.is_empty() and is_equal_approx(g.stamina,70.),"Whiff costs stamina but never flashes or emits sparks")
	reset(g,"buckler",true)
	tap(g,true)
	for i in 15: g._knight(DT,Vector2.ZERO,true)
	click(g,false)
	g._knight(DT,Vector2.ZERO,true)
	check(g.guard and g.shield_pose() and g.bash_remaining==0.,"Holding second tap returns to ordinary guard")
	reset(g,"shield",true)
	click(g,true)
	click(g,false)
	for i in 30: g._physics_process(DT)
	click(g,true)
	check(not g.bash_queued,"Late single clicks do not bash")
	click(g,false)
	reset(g,"shield",true)
	g.stamina=15.
	tap(g)
	g._knight(DT,Vector2.ZERO,false)
	check(g.bash_remaining>0. and g.stamina==0. and g.bash_effort_rate<1.,"Low stamina accepts bash at a slower grounded windup, with clamped cost")
	reset(g,"shield",true)
	g.settings.godmode=true
	g.stamina=12.
	tap(g)
	g._knight(DT,Vector2.ZERO,false)
	check(g.bash_remaining>0. and g.stamina==100.,"God mode retains full stamina on bash")
	reset(g,"",true)
	tap(g)
	g._knight(DT,Vector2.ZERO,false)
	check(g.bash_remaining==0. and g.stamina==100.,"No shield cannot bash")
	reset(g,"torch",true)
	tap(g)
	g._knight(DT,Vector2.ZERO,false)
	check(g.bash_remaining==0. and g.painting.sparks.is_empty(),"Weak sword/torch guard cannot bash")
	reset(g,"shield",true)
	g.inventory.set_condition("shield",0.,false)
	tap(g)
	g._knight(DT,Vector2.ZERO,false)
	check(g.bash_remaining==0.,"Broken shield cannot bash")
	reset(g,"shield",true)
	tap(g)
	g._knight(DT,Vector2.ZERO,false)
	var attacker=foe(g,g.player+Vector2.RIGHT*12.)
	g.invulnerable=0.
	g._receive(attacker)
	check(g.bash_remaining==0. and g.hp<100 and g.impulse.x<0.,"Damaging hit interrupts bash while preserving ordinary knockback")
	reset(g,"shield",true)
	g.walls=[Rect2(512,420,12,160)]
	var across=foe(g,Vector2(552,500))
	tap(g)
	for i in 15: g._knight(DT,Vector2.ZERO,false)
	check(g.player.x<=501.1 and across.velocity==Vector2.ZERO and g.painting.sparks.is_empty(),"Bash stays on this side of wall and cannot hit through it")
	g.walls=walls
	g.rocks=rocks
	g.obstacles.assign(obstacles)
	g.voids=voids
	g.dungeon_bounds=bounds
	g.has_regent=regent
func actual_capture(g)->void:
	if DisplayServer.get_name()=="headless" or not "--preview" in OS.get_cmdline_user_args(): return
	var origin:=Vector2(824,328)
	var axis:=Vector2.RIGHT
	reset(g,"shield",true,origin)
	g.inventory.accessories.assign(["lantern"])
	g.inventory.set_condition("lantern",1.,false)
	g.settings.distance=16.
	g.settings.global_light=.38
	g.settings.brightness=1.
	g.direction=axis
	g.mouse_in_window=false
	g.zoom_distance=-1.
	g._set_distance(1.)
	# Real curated arena map, not diagnostic flat geometry.
	var d=foe(g,origin+axis*61.)
	tap(g)
	for i in 8:
		g._knight(DT,Vector2.ZERO,false)
		if d.mode=="stagger": g._devil(d,DT)
		g.painting.advance(DT)
	g.paused=false
	g._process(.01)
	g.hud._process(.016)
	g.painting.queue_redraw()
	await frames()
	await RenderingServer.frame_post_draw
	check(g.painting.knight.j.clip=="Guard" and g.bash_remaining>0.,"Rendered bash uses existing directional Guard animation")
	check(d.mode=="stagger" and g.parry>1. and g.hud.guard_alpha>.9,"Actual GPU scene has contact and live shield reticle")
	var out:=OS.get_environment("TEMP").path_join("knightgame-shield-bash")
	DirAccess.make_dir_recursive_absolute(out)
	root.get_texture().get_image().save_png(out.path_join("shield-bash-hit.png"))
	# Miss uses the same pose without impact light or particles.
	reset(g,"shield",true,origin)
	g.inventory.accessories.assign(["lantern"])
	g.inventory.set_condition("lantern",1.,false)
	tap(g)
	for i in 6: g._knight(DT,Vector2.ZERO,false)
	g._process(.01)
	g.hud._process(.016)
	g.painting.queue_redraw()
	await frames()
	await RenderingServer.frame_post_draw
	check(g.parry==0. and g.painting.sparks.is_empty() and g.hud.guard_alpha>.9,"Actual whiff frame includes reticle but no impact effect")
	root.get_texture().get_image().save_png(out.path_join("shield-bash-whiff.png"))
func _initialize()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("dungeon")
	await frames()
	var g=flow.active
	audit(g)
	await actual_capture(g)
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://shield-bash-audit"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	var deadline:=Time.get_ticks_msec()+20000
	while demo.loading_floor and Time.get_ticks_msec()<deadline: await process_frame
	check(demo._in_floor(),"Real Game Demo floor loaded")
	if demo._in_floor():
		g=demo.stage
		g.set_process(false)
		g.set_physics_process(false)
		# Find an actual walkable room approach in the generated dungeon.
		var valid:=false
		for center:Vector2 in g.plan.rooms:
			for h in 8:
				var axis:=Vector2.from_angle(h*TAU/8.)
				if g._resolve_player(center).distance_to(center)<.05 and g._resolve_player(center+axis*34.).distance_to(center+axis*34.)<.05 and g._resolve(center+axis*60.,10.).distance_to(center+axis*60.)<.05 and g._clear_path(center,center+axis*65.,10.5):
					reset(g,"shield",false,center)
					g.direction=axis
					var d=foe(g,center+axis*60.)
					tap(g,false,true)
					for i in 8: g._knight(DT,Vector2.ZERO,false)
					check(d.mode=="stagger" and d.hp==20. and g.stamina==70. and g.shield_pose(),"Real Game Demo right-hand shield bash reuses actual floor collision and no damage")
					valid=true
					break
			if valid: break
		check(valid,"Located clear generated floor contact scenario")
	print("Shield bash audit: ",checks," checks, failures ",failures)
	quit(failures)
