extends SceneTree

const Rig=preload("res://wardrobe.gd")
const Cut=preload("res://blade.gd")
var checks:=0
var failures:=0
var screenshots:=false

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=20: push_error(message)

func _initialize()->void:
	screenshots="--screenshots" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
	run.call_deferred()

func count(img:Image)->int:
	var area:=img.get_used_rect()
	var n:=0
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			n+=int(img.get_pixel(x,y).a>.13)
	return n

func native_audit()->void:
	var r:=Rig.new()
	for left:bool in [false,true]:
		r.look.right_arm="shield" if left else "mace"
		r.look.left_arm="mace" if left else "shield"
		for heading in 8:
			for charged:bool in [false,true]:
				var clip:="FallCut" if charged else "Across"
				r.charged_mace=charged
				for wear:float in [0.,1.]:
					r.set_sword_tattering(wear)
					r.render(clip,9,heading)
					var full:=count(r.sweep_pigments)
					var before:=r.spark.get_data()
					var pigments:=r.sweep_pigments.get_data()
					var motion:=r.tip_motion_regions(3,9).get_data()
					for sample:int in [0,32,71,112]:
						var stop:=r.mace_impact_ink(sample)
						check(stop!=null and count(stop)>0 and count(stop)<full,"Cap must retain only part of the full swing: %s %s %s %s"%[left,heading,charged,sample])
						check(r.spark.get_data()==before and r.sweep_pigments.get_data()==pigments and r.tip_motion_regions(3,9).get_data()==motion,"Visual cutoff mutated a real motion/contact mask")
						if not charged:
							# Every drawn cell must belong to a genuine native
							# head sample up to the exact impact (not the next
							# baked body frame or full visual extension).
							var used:=stop.get_used_rect()
							var union:Dictionary={}
							for i in sample+1:
								for index:int in r._head_sample(i):
									var p:=Vector2i(index%stop.get_width(),index/stop.get_width())
									if r.mirror: p.x=stop.get_width()-1-p.x
									union[p]=true
							var no_future:=true
							for y in range(used.position.y,used.end.y):
								for x in range(used.position.x,used.end.x):
									if stop.get_pixel(x,y).a>.13 and not union.has(Vector2i(x,y)): no_future=false
							check(no_future,"Impact shows ink from a future head sample")

func prepare(game,charged:bool,heading:=Vector2.RIGHT)->void:
	game.player=Vector2(806,328)
	game.direction=heading
	game.hold_direction=heading
	game.velocity=Vector2.ZERO
	game.impulse=Vector2.ZERO
	game.dodge=0.
	game.dodge_queue=0.
	game.broken=0.
	game.stamina=100.
	game.swing=0.
	game.mace_hit_cooldown=0.
	game.swing_id+=1
	game.strike_condition_id=-1
	game.attack_linger_frames_left=0
	game.attack_pose_hold=false
	game.attack_queue=0.
	game.attack_held=false
	game.tap_left=0.
	game.released_after_tap=false
	game.queued_stab=false
	game.swing_alt=charged
	game.slash_index=0
	game.enemies.clear()
	game.inventory.body.right_arm="mace"
	game.inventory.body.left_arm="shield"
	game.inventory.set_condition("mace",1.,false)
	game.painting.touched.clear()
	game.painting.inner_touched.clear()
	game.painting.sword_touched.clear()
	game.painting.head_touched.clear()
	game.painting.traced_id=-1
	game.painting.sword_motion=null

func tap(game)->void:
	for pressing in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressing
		game._input(event)

func select_actual_enemy(game,charged:bool):
	# Locate an actual native Penitent pose touched before midstroke.
	# This is positioning only; it uses the standard enemy sprite mask.
	prepare(game,charged)
	game.cut=4 if charged else 0
	game.swing_duration=Cut.attack_duration("mace",charged)
	game.swing=Cut.release_time("mace")*.64
	game.attack_pose_hold=true
	game.strike_condition_id=game.swing_id
	game.strike_condition_weapon="mace"
	var scene=game.painting
	var d=game.Devil.new()
	d.hp=8.
	d.max_hp=8.
	d.radius=13.
	var selected:=Vector2.INF
	var best_gap:=999
	for radius:float in [45.,55.,65.,75.,85.]:
		for side in range(-4,5):
			d.pos=game.player+Vector2.from_angle(side*PI/12.)*radius
			if not game._clear_path(game.player,d.pos): continue
			game.enemies.assign([d])
			scene.touched.clear()
			scene.inner_touched.clear()
			scene.head_touched.clear()
			scene.sword_motion_id=-1
			scene.sword_motion_frame=3
			scene.sword_motion=null
			scene.trace_headless()
			var rank:int=game._head_hit_rank(d)
			if rank<2147483647 and posmod(rank,1024)<145:
				var gap:=absi(posmod(rank,1024)-85)
				if gap<best_gap:
					best_gap=gap
					selected=d.pos
	return selected

func photo(game,name:String)->void:
	if not screenshots: return
	game._process(0.)
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var filename:=OS.get_temp_dir().path_join(name)
	check(root.get_texture().get_image().save_png(filename)==OK,"Screenshot export failed")
	print("Mace screenshot ",filename)

func live(game)->void:
	for charged:bool in [false,true]:
		# A real click/double click with no enemy must still show full arc.
		prepare(game,charged)
		tap(game)
		if charged: tap(game)
		var full:=0
		var reached:=false
		for i in 100:
			game._knight(1./60.,Vector2.ZERO,false)
			if game.attack_pose_hold and not reached:
				game.painting.trace_headless()
				full=count(game.painting.knight.sweep_pigments)
				reached=true
				check(not game._mace_recoiling() and game.painting.mace_impact_swing!=game.swing_id and full>0,"Whiff was cut off or used stale impact")
				await photo(game,"mace-"+("charged-" if charged else "normal-")+"whiff.png")
			if game.swing<=0.: break
		check(reached,"Whiff never reached complete held pose")
		var pos:Vector2=select_actual_enemy(game,charged)
		check(pos.is_finite(),"No actual enemy position found for early head contact")
		if not pos.is_finite(): continue
		prepare(game,charged)
		var enemy=game.Devil.new()
		enemy.hp=8.
		enemy.max_hp=8.
		enemy.pos=pos
		enemy.radius=13.
		game.enemies.assign([enemy])
		tap(game)
		if charged: tap(game)
		var stopped:=false
		for i in 100:
			game._knight(1./60.,Vector2.ZERO,false)
			if game._mace_recoiling():
				stopped=true
				break
			if game.swing<=0.: break
		check(stopped,"Live enemy was not interrupted before presentation")
		if not stopped: continue
		var scene=game.painting
		var frozen:Image=scene.mace_impact_texture.get_image()
		var displayed:=count(frozen)
		check(scene.mace_impact_sample<192 and displayed>0 and displayed<full,"Early contact did not shorten real displayed trail")
		check(game.light.get_shader_parameter("trail_sheet")==scene.mace_impact_texture and game.light.get_shader_parameter("trail_alpha")>0.,"Actual lighting shader did not bind capped impact texture")
		check(scene.traced_id==-1 and scene.sword_motion==null and not scene.tracing,"Capped visual wake remained harmful")
		var original:=frozen.get_data()
		var corner:Vector2=scene.mace_impact_corner
		var hp:float=enemy.hp
		await photo(game,"mace-"+("charged-" if charged else "normal-")+"hit.png")
		game._knight(1./60.,Vector2.ZERO,false)
		game.painting.trace_headless()
		check(scene.mace_impact_texture.get_image().get_data()==original and scene.mace_impact_corner==corner,"Recoil regenerated or dragged the hit ribbon with the player")
		check(game.light.get_shader_parameter("trail_alpha")<1. and game.light.get_shader_parameter("trail_alpha")>0.,"Recoil did not fade impact ink")
		check(enemy.hp==hp,"Recoil inflicted additional damage")
		print("Live mace ",("charged" if charged else "normal")," cut at sample ",scene.mace_impact_sample,", ",displayed," / ",full," native visible texels")

func run()->void:
	native_audit()
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.phase=game.Phase.FIGHT
	game.exploration=true
	game.mouse_in_window=false
	game.settings.attack_speed=1.
	game.settings.attack_linger_frames=6.
	game.settings.godmode=false
	game.settings.global_light=true
	game.crt=false
	await live(game)
	print("Mace impact trail audit ",checks," checks; failures ",failures)
	quit(failures)
