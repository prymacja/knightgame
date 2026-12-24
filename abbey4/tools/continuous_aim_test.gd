extends SceneTree

const Rig=preload("res://wardrobe.gd")
const Cut=preload("res://blade.gd")
class NativeAudit extends "res://wardrobe.gd":
	var clipped:=0
	func pixel(p:Vector2,code:String)->void:
		var at:=origin+Vector2i(p.round())
		if not Rect2i(Vector2i.ZERO,sheet.get_size()).has_point(at):
			clipped+=1
			return
		super(p,code)

var checks:=0
var failures:=0
var aimed_page:RefCounted
var aimed_bounded:=true
var aimed_peak_bytes:=0

# The recycled exact-angle page may grow to fit a larger weapon pose,
# but it must never retain another angle or enter either shared bank.
# Small initial atlas pages are intentional; do not require old 256x256 allocation.
func audit_aimed_cache(r:Rig)->void:
	var page=r.aimed_part
	if page==null:return
	if aimed_page==null:aimed_page=page
	var size:Vector2i=page.ink.get_size()
	aimed_peak_bytes=maxi(aimed_peak_bytes,page.byte_size())
	aimed_bounded=aimed_bounded and is_same(page,aimed_page) and page.frames.size()==1 and not page.shared and size.x==256 and size.y<=256 and page.map.get_size()==size and page.byte_size()<=256*256*8
	var alias_count:=r.sheets.size()+r.alternate_sheets.size()
	aimed_bounded=aimed_bounded and alias_count<=48 and Rig.shared_pages.size()<=Rig.SHARED_PAGE_LIMIT and Rig.shared_bytes<=Rig.SHARED_BYTE_LIMIT
	for bank in [r.sheets,r.alternate_sheets]:
		for cached in bank.values():
			if is_same(page,cached):aimed_bounded=false

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=24: push_error(what)

func cell(r:Rig,p:Vector2)->Vector2i:
	var result:=r.ANCHOR+Vector2i(p.round())
	if r.mirror: result.x=r.pixels.get_width()-1-result.x
	return result

func axis_world(r:Rig)->Vector2:
	var v:Vector2=r.strike_tip-r.strike_grip
	if r.mirror: v.x=-v.x
	return v.normalized()

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var r:=NativeAudit.new()
	var proof:=Image.create_empty(8*144,4*162,false,Image.FORMAT_RGBA8)
	proof.fill(Color("27241f"))
	for left in [false,true]:
		for weapon in ["sword","spear"]:
			for heading in range(8):
				r.look.right_arm="shield" if left else weapon
				r.look.left_arm=weapon if left else "shield"
				var length:float=r.SWORD_STAB_LENGTH if weapon=="sword" else r.SPEAR_STAB_LENGTH
				var previous:PackedByteArray
				var previous_ink:PackedByteArray
				var same_grip:=Vector2.ZERO
				for offset in [-21.,-12.,7.,21.]:
					var aim:=Vector2.from_angle(heading*TAU/8.+deg_to_rad(offset))
					for variant in ["Jab","AirJab"]:
						for f in range(14):
							r.render(variant,f,heading,.12,aim)
							audit_aimed_cache(r)
							check(absf(r.strike_tip.distance_to(r.strike_grip)-length)<.01,"Weapon changed length across continuous aim")
							if f>=4 and f<=12:
								check(axis_world(r).dot(aim)>.999999,"Active weapon aim snapped to an eight-way heading")
								var tip:=cell(r,r.strike_tip)
								check(r.spark.get_pixelv(tip).a>.13 and r.pixels.get_pixelv(tip).a>.5,"Real weapon art and contact point disagree")
								check(r.sweep_pigments.get_data()==r.spark.get_data(),"Trace pigment differs from physical mask")
							if f==13:
								check(r.spark.get_used_rect().size==Vector2i.ZERO,"Reoriented idle carry left a live stab mask")
								var rest_direction:=axis_world(r)
								r.render(variant,13,heading,.12,aim,.5)
								audit_aimed_cache(r)
								var settle_axis:=axis_world(r)
								check(absf(wrapf(settle_axis.angle()-rest_direction.angle(),-PI,PI))<=absf(wrapf(aim.angle()-rest_direction.angle(),-PI,PI))*.51+.001 and r.spark.get_used_rect().size==Vector2i.ZERO,"Final fractional settle failed contact-free interpolation")
							if variant=="Jab" and f==9:
								if offset==-21.:
									previous=r.pixels.get_data()
									previous_ink=r.spark.get_data()
									same_grip=r.strike_grip
								else:
									check(previous!=r.pixels.get_data() and previous_ink!=r.spark.get_data(),"Changing aim inside one heading reused stale art or trace")
									check(same_grip.distance_to(r.strike_grip)<.01,"Continuous point steering unexpectedly changed the authored arm grip")
								if offset==7. and "--preview" in OS.get_cmdline_user_args():
									var row:=int(left)*2+int(weapon=="spear")
									var dest:=Vector2i(heading*144,row*162)
									var rect:=Rect2i(0,0,144,162)
									proof.blend_rect(r.spark,rect,dest)
									proof.blit_rect_mask(r.pixels,r.pixels,rect,dest)
	check(r.clipped==0,"Continuous angle raster escaped native canvas")
	check(aimed_page!=null and aimed_bounded,"Arbitrary aim caused unbounded sprite cache growth")
	print("Recycled private aim page peak bytes: ",aimed_peak_bytes,"; shared cache: ",Rig.part_cache_metrics())
	# The east-facing left-hand heater has a true metal rim on its
	# torso-side edge, not a crest field or torso pixels.
	r.look.right_arm="sword"
	r.look.crest="cross"
	for shield in ["shield","wooden_shield","plain_shield","plain_wooden_shield"]:
		r.look.left_arm=shield
		for clip in ["Idle","Walk","Guard","Jab","AirJab","Across"]:
			for f in r.CLIPS[clip]:
				r.render(clip,f,0,.12,Vector2.from_angle(.16))
				var center:=cell(r,r.j.shield)
				var intact:=0
				for y in [2,3,6,9,13,16]:
					var half:=roundi(float((r.SHIELD[y].length()-1-r.SHIELD[y].count("."))/2)*4./6.)
					var rim:=center+Vector2i(-half,y-9)
					if r.strike_depth and r.strike_ink.has(rim): continue
					var ink:=r.detail.get_pixelv(rim*2)
					check(ink.a==0. and r.pixels.get_pixelv(rim).v>=.55,"East left shield rim obscured by torso or crest")
					intact+=1
				check(intact>=2,"Too much of east left shield rim was obscured")
	if "--preview" in OS.get_cmdline_user_args(): proof.save_png("user://continuous-thrust-proof.png")
	await live()
	print("Continuous aim checks ",checks,"; failures ",failures)
	quit(failures)

func tap(game,pos:Vector2)->void:
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		event.position=pos
		game._input(event)

func probe(game,scene,tex:Texture2D,p:Vector2i,world:Vector2):
	var enemy=game.Devil.new()
	enemy.hp=8.
	enemy.max_hp=8.
	enemy.pos=world
	var corner:Vector2=scene.trace_top+Vector2(p)*2.
	scene.enemy_poses[enemy]=[Rect2(corner,Vector2(2,2)),tex,Transform2D(0.,Vector2(.5,.5),0.,-corner*.5),Rect2(0,0,1,1),Vector2.ZERO]
	return enemy

func live()->void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	g.set_process(false)
	g.set_physics_process(false)
	g.paused=false
	g.settings.godmode=true
	g.exploration=true
	g.phase=g.Phase.FIGHT
	g.settings.attack_speed=1.
	g.settings.attack_linger_frames=6.
	var scene=g.painting
	var dot:=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	var tex:=ImageTexture.create_from_image(dot)
	var bits:=BitMap.new()
	bits.create_from_image_alpha(dot)
	scene.masks[tex]=bits
	for left in [false,true]:
		for weapon in ["sword","spear"]:
			for angle in [-24.,-20.,20.,24.,159.,164.]:
				g.player=Vector2(824,-850)
				g.enemies.clear()
				g.swing=0.
				g.freeze=0.
				g.attack_queue=0.
				g.attack_held=false
				g.queued_stab=false
				g.tap_left=0.
				g.released_after_tap=false
				g.attack_pose_hold=false
				g.attack_linger_frames_left=0
				g.dodge=0.
				g.dodge_queue=0.
				g.velocity=Vector2.ZERO
				g.impulse=Vector2.ZERO
				g.inventory.body.right_arm="shield" if left else weapon
				g.inventory.body.left_arm=weapon if left else "shield"
				g.inventory.set_condition(weapon,1.,false)
				g.mouse_in_window=true
				g.aimed=true
				var aim:=Vector2.from_angle(deg_to_rad(angle))
				var pointer:Vector2=(Vector2.ONE*.5+aim*110./g.view_size)*g.VIEW*2.
				tap(g,pointer)
				if weapon=="sword": tap(g,pointer)
				g._physics_process(1./60.)
				check(g.cut==Cut.THRUST and g.direction.dot(aim)>.999999,"Actual mouse gesture did not select exact thrust direction")
				# Grounded stab retains its actual initial aim even if the
				# mouse moves during the released attack.
				var motion:=InputEventMouseMotion.new()
				motion.position=g.VIEW-aim*160.
				g._input(motion)
				for k in range(60):
					g._physics_process(1./60.)
					if g.attack_pose_hold: break
				check(g.attack_pose_hold and g.hold_direction.dot(aim)>.999999,"Grounded hold changed exact target")
				scene.trace_headless()
				var rig:Rig=scene.knight
				check(scene.tracing and axis_world(rig).dot(aim)>.999999,"Real painting path discarded exact aim")
				var tip:=cell(rig,rig.strike_tip)
				var exact=probe(g,scene,tex,tip,g.player+aim*40.)
				var old_axis:Vector2=rig.j.fore
				var old_tip:=cell(rig,rig.strike_grip+old_axis*(rig.strike_grip.distance_to(rig.strike_tip)+6.))
				check(rig.spark.get_pixelv(old_tip).a<=.13,"Old snapped endpoint still has physical contact")
				var miss=probe(g,scene,tex,old_tip,g.player+aim.rotated(.23)*40.)
				g.enemies.assign([exact,miss])
				scene._trace_trail()
				check(scene.touched.get(exact,-1)==g.swing_id and scene.touched.get(miss,-1)!=g.swing_id,"Actual mask failed precise off-heading contact")
				# Clear path from the launch room is independent of sprite-space
				# sampling; consume the exact registered result through combat.
				g._sweep()
				var damage:float=1.5 if weapon=="sword" else Cut.SPEAR_THRUST_DAMAGE
				check(is_equal_approx(exact.hp,8.-damage) and miss.hp==8.,"Precise thrust did not apply damage exclusively to registered contact")
				g.enemies.clear()
				scene.touched.clear()
				scene.inner_touched.clear()

	# Airborne aim follows the same input rule as existing attacks: when
	# Space opens a jump in an active thrust, the current pointer steers
	# the weapon continuously rather than snapping it to the body pose.
	for weapon in ["sword","spear"]:
		g.player=Vector2(824,-850)
		g.enemies.clear()
		g.swing=0.
		g.attack_queue=0.
		g.attack_held=false
		g.queued_stab=false
		g.tap_left=0.
		g.released_after_tap=false
		g.attack_pose_hold=false
		g.attack_linger_frames_left=0
		g.velocity=Vector2.ZERO
		g.impulse=Vector2.ZERO
		g.dodge=0.
		g.dodge_queue=0.
		g.inventory.body.right_arm=weapon
		g.inventory.body.left_arm="shield"
		var initial:=Vector2.from_angle(.15)
		var pointer:Vector2=(Vector2.ONE*.5+initial*110./g.view_size)*g.VIEW*2.
		tap(g,pointer)
		if weapon=="sword": tap(g,pointer)
		for k in range(60):
			g._physics_process(1./60.)
			if g.swing_phase()>=4./14.: break
		var new_aim:=Vector2.from_angle(-.24)
		var motion:=InputEventMouseMotion.new()
		motion.position=(Vector2.ONE*.5+new_aim*110./g.view_size)*g.VIEW*2.
		g._input(motion)
		var jump:=InputEventKey.new()
		jump.physical_keycode=KEY_SPACE
		jump.pressed=true
		g._input(jump)
		g._physics_process(1./60.)
		scene.trace_headless()
		check(scene.knight.j.jump and scene.tracing and axis_world(scene.knight).dot(new_aim)>.999999,"AirJab actual jump input failed continuous retarget")
