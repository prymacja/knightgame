extends SceneTree
# Real Abbey stage: native contact margin, lodged thrust, airborne immunity,
# revised wound ledger and production pigment/material registration.
const Cut=preload("res://blade.gd")
const Kind=preload("res://enemy_kind.gd")
const Rig=preload("res://wardrobe.gd")
const Bandit=preload("res://bandit_enemy.gd")
var g
var paint
var checks:=0
var failures:=0
var dot_texture:Texture2D
var out:=OS.get_temp_dir().path_join("knightgame-combat-refinements")
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func clear_contacts()->void:
	paint.touched.clear();paint.sword_touched.clear();paint.inner_touched.clear()
	paint.clear_head_contacts();paint.traced_id=-1;paint.sword_motion=null;paint.sword_motion_id=-1
func prepare(weapon:String,thrust:bool,left:=false,heading:=Vector2.RIGHT)->void:
	g.enemies.clear()
	g.player=Vector2(824,-850)
	g.direction=heading;g.hold_direction=heading
	g.hp=100;g.stamina=100.;g.stamina_cap=100.;g.invulnerable=0.
	g.velocity=Vector2.ZERO;g.impulse=Vector2.ZERO
	g.dodge=0.;g.dodge_queue=0.;g.jump_prepare=0.;g.jump_landing=0.;g.broken=0.
	g.guard=false;g.attack_held=false;g.attack_queue=0.;g.attack_linger_frames_left=0
	g.mace_recoil_swing=-1;g.mace_hit_cooldown=0.;g.stab_lodged_swing=-1;g.stab_hold_left=0.
	g.swing_id+=1;g.strike_condition_id=g.swing_id;g.strike_condition_factor=1.
	g.strike_condition_weapon=weapon;g.cut=Cut.THRUST if thrust else 0
	g.swing_alt=thrust if weapon!="spear" else not thrust
	g.swing_duration=Cut.attack_duration(weapon,g.swing_alt)
	g.swing=Cut.release_time(weapon)*.64
	g.attack_pose_hold=true
	g.inventory.body.right_arm="shield" if left else weapon
	g.inventory.body.left_arm=weapon if left else "shield"
	g.inventory.set_condition(weapon,1.,false)
	g.inventory.set_condition("shield",1.,false)
	clear_contacts()
	paint.trace_headless()
func probe(cell:Vector2i,at:Vector2):
	var d=g.Devil.new();d.hp=8.;d.max_hp=8.;d.pos=at
	var corner:Vector2=paint.trace_top+Vector2(cell)*2.
	paint.enemy_poses[d]=[Rect2(corner,Vector2(2,2)),dot_texture,Transform2D(0.,Vector2(.5,.5),0.,-corner*.5),Rect2(0,0,1,1),Vector2.ZERO]
	g.enemies.append(d)
	return d
func exact_cells()->Dictionary:
	var cells:Dictionary={}
	var image:Image=paint.knight.spark
	var raw:=image.get_data()
	var size:=image.get_size()
	for y in range(size.y):
		for x in range(size.x):
			if raw[(y*size.x+x)*4+3]>33:cells[Vector2i(x,y)]=true
	if paint.sword_motion!=null:
		var motion:PackedByteArray=paint.sword_motion.get_data()
		for i in motion.size():
			if motion[i]>0:cells[Vector2i(i%size.x,i/size.x)]=true
	return cells
func nearest(p:Vector2i,occupied:Dictionary,max_distance:int)->bool:
	for y in range(-max_distance,max_distance+1):
		for x in range(-max_distance,max_distance+1):
			if x*x+y*y<=max_distance*max_distance and occupied.has(p+Vector2i(x,y)):return true
	return false
func margin_matrix()->void:
	for weapon:String in ["sword","spear","halberd","battle_axe","mace","torch"]:
		for left in [false,true]:
			var thrust:=weapon=="torch"
			prepare(weapon,thrust,left)
			var original:PackedByteArray=paint.knight.spark.get_data()
			var occupied:=exact_cells()
			var radius:=3 if weapon=="spear" else 2
			var near:=Vector2i(-1,-1);var far:=near
			var bounds:=Rect2i(Vector2i.ZERO,paint.knight.spark.get_size())
			for q:Vector2i in occupied:
				for axis in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					var a:Vector2i=q+axis*radius
					var b:Vector2i=q+axis*(radius+1)
					if not bounds.has_point(b) or nearest(a,occupied,radius-1) or nearest(b,occupied,radius):continue
					near=a;far=b;break
				if near.x>=0:break
			check(near.x>=0,"Native margin witness "+weapon+" "+str(left))
			if near.x<0:continue
			paint.enemy_poses.clear()
			var n=probe(near,g.player+Vector2(55,0))
			var f=probe(far,g.player+Vector2(65,0))
			paint._trace_trail()
			check(paint.touched.get(n,-1)==g.swing_id and paint.touched.get(f,-1)!=g.swing_id,weapon+" extends exact mask only by requested native cells")
			check(paint.knight.spark.get_data()==original,"Invisible leniency never edits weapon/trail image")
func actual_stab()->void:
	for weapon:String in ["sword","spear","halberd"]:
		prepare(weapon,true)
		var occupied:=exact_cells()
		var points:Array=occupied.keys()
		if points.size()<2:
			check(false,"Real native stab mask missing");continue
		paint.enemy_poses.clear()
		var first=probe(points[0],g.player+Vector2(45,0))
		var second=probe(points.back(),g.player+Vector2(75,0))
		paint._trace_trail()
		g._sweep()
		check(first.hp<8. and second.hp==8. and g._stab_lodged() and g._stab_contact_closed(),weapon+" lodged on first actual body contact only")
		var hp_after:float=first.hp;var id:int=g.swing_id
		var held_phase:float=g.swing_phase()
		check(float(g.light.get_shader_parameter("trail_alpha"))==0.,weapon+" renders no Jab trail even before a hit")
		g._sweep()
		check(first.hp==hp_after and second.hp==8.,"Lodged attack cannot hit again")
		for i in range(10):
			g.attack_held=true
			g._knight(1./60.,Vector2.RIGHT,false)
			check(g.swing_id==id and is_equal_approx(g.swing_phase(),held_phase),"Held thrust cannot spam/advance before withdrawal")
		check(first.velocity.is_zero_approx(),"Target remains at thrust during grounded hold")
		for i in range(30):
			g.attack_held=false
			g._knight(1./60.,Vector2.ZERO,false)
			if g.swing<=0.:break
		check(g.swing<=0. and not g._stab_lodged() and g.swing_id==id,"Pull-out completes and releases original attack clock")
func single_hit(d,zone:=Rig.SwordZone.BODY)->void:
	g.enemies.assign([d]);g.swing_id+=1
	g.strike_condition_id=g.swing_id;g.strike_condition_weapon="sword";g.strike_condition_factor=1.
	g.cut=0;g.swing=.04;g.stab_lodged_swing=-1;g.attack_pose_hold=false
	paint.touched.clear();paint.sword_touched.clear()
	paint.touched[d]=g.swing_id
	paint.sword_touched[d]=Vector2i(g.swing_id,zone)
	g._sweep()
func health_balance()->void:
	prepare("sword",false)
	var bandit=g.Devil.new();g._configure_enemy(bandit,"bandit",1,0);bandit.pos=g.player+Vector2(45,0)
	bandit.bandit_data.gear=[];bandit.bandit_data.look.left_arm="";bandit.bandit_data.look.right_arm=""
	for i in range(2):single_hit(bandit)
	check(bandit.hp>0. and bandit.hp<=bandit.max_hp*.25,"Two fresh sword cuts leave an unarmored bandit near death")
	single_hit(bandit)
	check(bandit.hp<=0.,"Third fresh sword cut kills unarmored bandit")
	for kind:String in ["wolf","dog","giant_snake","king_cobra","boar","giant_toad","stag","doe","giant_rat","giant_rat_white","hare","bear"]:
		var d=g.Devil.new();g._configure_enemy(d,kind);d.pos=g.player+Vector2(45,0)
		var count:=0
		while d.hp>0. and count<12:
			single_hit(d,Rig.SwordZone.TIP if Kind.family(kind)=="giant_rat" or kind=="hare" else Rig.SwordZone.BODY);count+=1
		var expected:=count==1 if Kind.family(kind)=="giant_rat" or kind=="hare" else count>=6 if kind=="bear" else count>=2 and count<=3
		check(expected,kind+" real damage ledger needs "+str(count)+" sword strikes")
	check(is_equal_approx(Kind.restored_health("bandit",{"hp":61.},35.,1.),35.*.61),"Legacy bandit preserves wound proportion")
	check(is_equal_approx(Kind.restored_health("wolf",{"hp":1.55},2.4,1.),1.2),"Legacy wolf preserves wound proportion")
	check(is_equal_approx(Kind.restored_health("bandit",{"hp":18.,"balance_max_hp":35.},35.,1.),18.),"Current save does not repeatedly shrink health")
	var helpless=g.Devil.new();g._configure_enemy(helpless,"bandit",2,3);helpless.pos=g.player+Vector2(45,0);helpless.mode="helpless"
	single_hit(helpless,Rig.SwordZone.TIP)
	check(helpless.hp<=0.,"Helpless surrender is one successful physical strike even wearing armor")
func jump_immunity()->void:
	prepare("sword",false)
	g.swing=0.;g.attack_pose_hold=false
	var enemy=g.Devil.new();g._configure_enemy(enemy,"wolf");enemy.pos=g.player+Vector2(30,0)
	g.jump_queued_direction=Vector2.RIGHT
	g._launch_jump()
	var ticks:=0
	var condition:float=g.inventory.condition_of("shield")
	while g.dodge>0. and ticks<80:
		g.guard=true
		g._receive(enemy,Vector2(0,0))
		g._apply_hit_damage(12.,Vector2.RIGHT,enemy)
		check(g.hp==100 and is_equal_approx(g.inventory.condition_of("shield"),condition),"Airborne physical contact carries no damage or guard wear")
		g._knight(1./60.,Vector2.ZERO,false)
		ticks+=1
	check(ticks>11 and g.dodge<=0.,"Immunity persists beyond old 0.19s without delaying landing")
	g._knight(1./60.,Vector2.ZERO,false)
	g.guard=false;g.invulnerable=0.;enemy.pos=g.player+Vector2(30,0)
	g._receive(enemy)
	check(g.hp<100,"Ordinary damage resumes on landing")
func settle()->void:
	g._process(0.);paint.queue_redraw()
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
func pigment_test()->void:
	if DisplayServer.get_name()=="headless":return
	prepare("sword",false)
	g.swing=0.;g.attack_pose_hold=false;g.settings.global_light=.58;g.settings.distance=16.
	g.direction=Vector2.RIGHT
	var d=g.Devil.new();g._configure_enemy(d,"wolf",147,0)
	d.pos=g.player+Vector2(80,0);d.mode="idle";d.cooldown=100.
	g.enemies.assign([d]);g.clock=2.3
	await settle()
	var full:Image=g.world_buffer.get_texture().get_image()
	var material:PackedByteArray=g.surface_buffer.get_texture().get_image().get_data()
	var baseline:=full.get_data()
	full.save_png(out.path_join("wolf-pigment-full.png"))
	var first_count:=0
	for ratio:float in [.75,.45,.12]:
		d.hp=d.max_hp*ratio
		await settle()
		var now:PackedByteArray=g.world_buffer.get_texture().get_image().get_data()
		var changed:=0
		for i in range(0,now.size(),4):
			if now[i]!=baseline[i] or now[i+1]!=baseline[i+1] or now[i+2]!=baseline[i+2]:changed+=1
		check(changed>first_count and g.surface_buffer.get_texture().get_image().get_data()==material,"Blood stain coverage increases at %.2f HP; material buffer remains exact"%ratio)
		first_count=changed
		root.get_texture().get_image().save_png(out.path_join("wolf-wound-"+str(ratio)+".png"))
		g.world_buffer.get_texture().get_image().save_png(out.path_join("wolf-pigment-"+str(ratio)+".png"))
		var stable:=now
		await settle()
		check(g.world_buffer.get_texture().get_image().get_data()==stable,"Stationary wound does not flicker")
func run()->void:
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	current_scene.open_destination("dungeon")
	await process_frame;await process_frame
	g=current_scene.active;paint=g.painting
	g.set_process(false);g.set_physics_process(false)
	g.phase=g.Phase.FIGHT;g.exploration=true;g.mouse_in_window=false
	g.settings.godmode=false;g.settings.attack_speed=1.;g.settings.attack_linger_frames=0.
	var dot:=Image.create_empty(1,1,false,Image.FORMAT_RGBA8);dot.fill(Color.WHITE)
	dot_texture=ImageTexture.create_from_image(dot)
	var mask:=BitMap.new();mask.create_from_image_alpha(dot)
	paint.masks[dot_texture]=mask
	margin_matrix()
	actual_stab()
	health_balance()
	jump_immunity()
	await pigment_test()
	print("Combat refinements audit: ",checks," checks, ",failures," failures")
	quit(failures)
