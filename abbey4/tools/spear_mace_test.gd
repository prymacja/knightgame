extends SceneTree

const Rig=preload("res://wardrobe.gd")
const Cut=preload("res://blade.gd")
const Gear=preload("res://equipment_data.gd")

class NativeAudit extends "res://wardrobe.gd":
	var clipped:=0
	var clips:Dictionary={}
	func pixel(p:Vector2,code:String)->void:
		var at:=origin+Vector2i(p.round())
		if not Rect2i(Vector2i.ZERO,sheet.get_size()).has_point(at):
			clipped+=1
			var id: String="%s %s %s %s %s"%[primary,j.get("clip",""),j.get("frame",0),j.get("side",0),at]
			clips[id]=true
			return
		super(p,code)

var failures:=0
var checks:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=25: push_error(what)

func _initialize()->void:
	run.call_deferred()

func mask_cell(r:Rig,p:Vector2)->Vector2i:
	var cell:=r.ANCHOR+Vector2i(p.round())
	if r.mirror: cell.x=r.spark.get_width()-1-cell.x
	return cell

func run()->void:
	# Clean-launch CI runs the real input, contact and dungeon-recoil
	# probes on every push. The full native pose matrix remains available.
	if "--live-only" in OS.get_cmdline_user_args():
		await live()
		await floor_recoil()
		print("Spear/mace live-only checks ",checks,"; failures ",failures)
		quit(failures)
		return
	var r:=NativeAudit.new()
	var old:=Rig.new()
	var tested:=0
	var leading:=0
	var longest:=0.
	var shortest:=INF
	var proof:=Image.create_empty(8*144,6*140,false,Image.FORMAT_RGBA8)
	proof.fill(Color("27241f"))
	for reflected in [false,true]:
		for shield in ["shield","wooden_shield","buckler",""]:
			r.look.right_arm=shield if reflected else "spear"
			r.look.left_arm="spear" if reflected else shield
			for heading in 8:
				for clip in r.CLIPS:
					for frame in r.CLIPS[clip]:
						r.render(clip,frame,heading,.12)
						tested+=1
						check(r.primary=="spear","Spear primary reflection failed")
						if r.j.cut and frame>=4 and frame<=9:
							var length:=r.strike_grip.distance_to(r.strike_tip)
							old.look.right_arm=shield if reflected else "sword"
							old.look.left_arm="sword" if reflected else shield
							old.render(clip,frame,heading,.12)
							var sword_length:=old.strike_grip.distance_to(old.strike_tip)
							check(length>sword_length and length+Rig.POLE_BUTT_LENGTH>(sword_length+3.)*1.3,"Spear retains greater real forward reach and substantially greater total physical length despite its forward grip")
							longest=maxf(longest,length)
							shortest=minf(shortest,length)
							var local:=mask_cell(r,r.strike_tip)
							check(Rect2i(Vector2i.ZERO,r.spark.get_size()).has_point(local),"Spear tip clipped by rig canvas")
							if r.j.clip=="Jab":
								check(r.spark.get_pixelv(local).a>.13,"Spear thrust misses its painted point")
								check(not r.tip_only_sweep and not r.split_sword_sweep,"Spear thrust wrongly uses sweeping zones")
								var line:=r.strike_grip.direction_to(r.strike_tip)
								var side:=line.orthogonal()
								var off:=mask_cell(r,r.strike_grip.lerp(r.strike_tip,.55)+side*6.)
								if Rect2i(Vector2i.ZERO,r.spark.get_size()).has_point(off): check(r.spark.get_pixelv(off).a<=.13,"Spear thrust is not narrow and straight")
							else:
								check(r.tip_only_sweep and not r.split_sword_sweep,"Spear sweep does not use independent head-only path")
								var motion:=r.tip_motion_regions(3,frame)
								check(motion.get_pixelv(local).r>0. and r.spark.get_pixelv(local).a>.83,"Leading spear point lost physical/visible sweep")
								var shaft:=mask_cell(r,r.strike_grip.lerp(r.strike_tip,.35))
								check(motion.get_pixelv(shaft).r==0.,"Spear shaft produced sweeping contact")
								leading+=1
						if not reflected and shield=="shield" and (clip in ["Idle","Guard"] and frame==0 or clip in ["Jab","Across"] and frame==9):
							var row:=["Idle","Guard","Jab","Across"].find(clip)
							var area:=Rect2i(0,0,144,140)
							var at:=Vector2i(heading*144,row*140)
							if clip in ["Jab","Across"]: proof.blend_rect(r.sweep_pigments,area,at)
							proof.blit_rect_mask(r.pixels,r.pixels,area,at)
	check(r.clipped==0,"Spear raster clipped %d pixels across %d poses: %s"%[r.clipped,tested,str(r.clips.keys().slice(0,6))])
	print("Spear native audit ",tested," poses, ",leading," live sweep head/shaft checks; native projected length ",shortest,"..",longest,"; clipped ",r.clipped)
	var m:=Rig.new()
	for reflected in [false,true]:
		m.look.right_arm="shield" if reflected else "mace"
		m.look.left_arm="mace" if reflected else "shield"
		for heading in 8:
			for clip in Cut.CLIPS:
				for f in [4,6,9,12]:
					var baseline:PackedByteArray
					var prior:=0
					for strength in [0.,.5,1.]:
						m.set_sword_tattering(strength)
						m.render(clip,f,heading,.12)
						var motion:=m.tip_motion_regions(3,f)
						var data:=motion.get_data()
						if strength==0.: baseline=data
						else: check(data==baseline,"Mace wear altered real swept head")
						var count:=0
						for y in range(m.spark.get_used_rect().position.y,m.spark.get_used_rect().end.y):
							for x in range(m.spark.get_used_rect().position.x,m.spark.get_used_rect().end.x):
								var p:=Vector2i(x,y)
								if m.spark.get_pixelv(p).a>.13:
									count+=1
									check(motion.get_pixelv(p).r>0.,"Mace ink extended outside physical head")
						if strength>0.: check(count<=prior,"Mace weathering increased previous ink")
						prior=count
						if f<=9:
							var mid:=mask_cell(m,m.strike_grip.lerp(m.strike_tip,.33))
							var tip:=mask_cell(m,m.strike_tip)
							check(motion.get_pixelv(mid).r==0. and motion.get_pixelv(tip).r>0.,"Mace shaft hit or real head missed")
						if not reflected and f==9 and strength==0. and clip in ["Across","FallCut"]:
							var area:=Rect2i(0,0,144,140)
							var at:=Vector2i(heading*144,(4+["Across","FallCut"].find(clip))*140)
							proof.blend_rect(m.sweep_pigments,area,at)
							proof.blit_rect_mask(m.pixels,m.pixels,area,at)
	var worn:=Rig.new()
	worn.look.right_arm="spear"
	worn.look.left_arm="shield"
	var spear_retired:=0
	for heading in 8:
		worn.set_sword_tattering(0.)
		worn.render("Across",9,heading)
		var full:=worn.tip_motion_regions(3,9).get_data()
		var pristine:=worn.mace_samples.size()
		worn.set_sword_tattering(1.)
		worn.render("Across",9,heading)
		check(worn.tip_motion_regions(3,9).get_data()==full,"Spear wear eroded real moving head")
		check(worn.mace_samples.size()<=pristine,"Spear wear increased old visible ribbon")
		spear_retired+=pristine-worn.mace_samples.size()
	check(spear_retired>0,"Spear wear didn't weather old ink")
	proof.resize(proof.get_width()*2,proof.get_height()*2,Image.INTERPOLATE_NEAREST)
	proof.save_png(OS.get_temp_dir().path_join("spear-mace-native.png"))
	await live()
	await floor_recoil()
	print("Spear/mace checks ",checks,"; failures ",failures)
	quit(failures)

func mouse(game,pressed:bool)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=pressed
	game._input(event)

func tap(game)->void:
	mouse(game,true)
	mouse(game,false)

func prep(game,item:String)->void:
	game.player=Vector2(824,-850)
	game.direction=Vector2.RIGHT
	game.hold_direction=game.direction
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
	game.swing_alt=false
	game.slash_index=0
	game.enemies.clear()
	game.inventory.body.right_arm=item
	game.inventory.body.left_arm="shield"
	game.inventory.set_condition(item,1.,false)
	game.painting.touched.clear()
	game.painting.inner_touched.clear()
	game.painting.head_touched.clear()
	game.painting.sword_touched.clear()
	game.painting.traced_id=-1
	game.painting.sword_motion=null

func click_timing(game,item:String,alternate:bool,late:bool)->int:
	prep(game,item)
	tap(game)
	var ticks:=0
	if alternate:
		if late:
			for i in 4:
				game._knight(1./60.,Vector2.ZERO,false)
				ticks+=1
		tap(game)
	if not late:
		game._knight(1./60.,Vector2.ZERO,false)
		ticks+=1
	check(game.cut==Cut.attack_cut(item,alternate,0),"Wrong mouse gesture attack for %s alt=%s late=%s"%[item,alternate,late])
	check(game.swing_alt==alternate,"Alternate input flag lost")
	check(is_equal_approx(game.stamina,100.-Cut.attack_cost(item,alternate)),"Wrong stamina payment for mouse gesture")
	while game.swing>0. and ticks<100:
		game._knight(1./60.,Vector2.ZERO,false)
		ticks+=1
	check(ticks<100,"Attack never completed")
	check(game.mace_hit_cooldown==0.,"Whiff does not trigger enemy-hit cooldown")
	return ticks

func held_trace(game,item:String,cut:int,alternate:bool,reflected:=false)->void:
	prep(game,item)
	if reflected:
		game.inventory.body.right_arm="shield"
		game.inventory.body.left_arm=item
	game.cut=cut
	game.swing_alt=alternate
	game.swing_duration=Cut.attack_duration(item,alternate)
	game.swing=Cut.release_time(item)*.64
	game.attack_pose_hold=true
	game.strike_condition_id=game.swing_id
	game.strike_condition_weapon=item
	game.strike_condition_factor=game.inventory.weapon_multiplier(item)
	game.painting.trace_headless()
	check(game.painting.tracing,"Held attack did not render contact")
	var scene=game.painting
	scene.sword_motion_frame=3
	scene.sword_motion_id=game.swing_id
	scene.sword_motion_is_mace=item in ["spear","mace","halberd","battle_axe","torch"] and cut!=Cut.THRUST
	scene.sword_motion=null

func contact_probe(game,scene,tex:Texture2D,cell:Vector2i,pos:Vector2):
	var enemy=game.Devil.new()
	enemy.hp=8.
	enemy.max_hp=8.
	enemy.pos=pos
	var corner:Vector2=scene.trace_top+Vector2(cell)*2.
	scene.enemy_poses[enemy]=[Rect2(corner,Vector2(2,2)),tex,Transform2D(0.,Vector2(.5,.5),0.,-corner*.5),Rect2(0,0,1,1),Vector2.ZERO]
	return enemy

func head_pair(motion:Image)->Array[Vector2i]:
	var first:=Vector2i(-1,-1)
	var last:=first
	var early:=255
	var late:=0
	for y in motion.get_height():
		for x in motion.get_width():
			var p:=Vector2i(x,y)
			var rank:=roundi(motion.get_pixelv(p).r*255.)
			if rank==0: continue
			if rank<early: early=rank;first=p
			if rank>late: late=rank;last=p
	return [first,last]

func live()->void:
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
	game.settings.slash_push=1.
	game.settings.stab_push=1.
	var timings:Dictionary={}
	for weapon in ["sword","spear","mace","torch"]:
		for alt in [false,true]:
			timings[weapon+str(alt)]=click_timing(game,weapon,alt,false)
			if alt: click_timing(game,weapon,true,true)
	check(timings.macefalse<timings.swordfalse and timings.macetrue>=70 and timings.macetrue>timings.swordfalse,"Mace charge must have a genuinely longer windup")
	check(timings.spearfalse==42 and timings.speartrue==40 and timings.swordfalse==42 and timings.swordtrue==29,"Spear or sword timing incorrect with the longer primary windup")
	check(timings.torchfalse==timings.swordfalse and timings.torchtrue==timings.swordtrue,"Sword or torch timing changed")
	print("Actual mouse timing ticks at 60Hz: ",timings)
	var shop:=Gear.new()
	shop.gold=10
	check(shop.buy("spear") and shop.move("spear","right_arm") and shop.has_weapon() and shop.can_attack(),"Spear not fully unlocked through real purchase/equip")
	var scene=game.painting
	var dot:=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	var tex:=ImageTexture.create_from_image(dot)
	var bits:=BitMap.new()
	bits.create_from_image_alpha(dot)
	scene.masks[tex]=bits
	for case in [[false,false],[true,false],[false,true],[true,true]]:
		var charged:bool=case[0]
		held_trace(game,"mace",4 if charged else 0,charged,case[1])
		var cells:=head_pair(scene.knight.tip_motion_regions(3,9))
		check(cells[0].x>=0 and cells[1].x>=0 and cells[0]!=cells[1],"Mace path sample order unavailable")
		scene.enemy_poses.clear()
		# Deliberately reverse distance and enemy-list ordering.
		var first=contact_probe(game,scene,tex,cells[0],game.player+Vector2(60,0))
		var second=contact_probe(game,scene,tex,cells[1],game.player+Vector2(35,0))
		game.enemies.assign([second,first])
		scene._trace_trail()
		check(scene.head_touched.has(first) and scene.head_touched.has(second) and game._head_hit_rank(first)<game._head_hit_rank(second),"Mace rank is not chronological across skipped frames")
		var prior_gold:int=scene.sparks.filter(func(p):return p.gold).size()
		game.parry=0.
		game.flash=0.
		game._sweep()
		check(scene.sparks.filter(func(p):return p.gold).size()==prior_gold+9 and game.parry>0. and game.flash>0.,"Mace first impact must produce nine contact sparks and flash once")
		check(scene.knight.charged_mace==charged,"Actual game pose didn't receive charged-attack gesture flag")
		var damage:=Cut.MACE_CHARGE_DAMAGE if charged else Cut.MACE_DAMAGE
		var force:=Cut.MACE_CHARGE_PUSH if charged else Cut.MACE_PUSH
		check(is_equal_approx(first.hp,8.-damage) and second.hp==8.,"Mace did not stop on first physical target")
		check(is_equal_approx(first.velocity.length(),force),"Mace knockback incorrect")
		check(game._mace_recoiling() and game.mace_recoil_swing==game.swing_id and not scene.tracing and scene.traced_id==-1 and scene.sword_motion==null and scene.mace_impact_swing==game.swing_id and scene.mace_impact_texture==game.light.get_shader_parameter("trail_sheet") and float(game.light.get_shader_parameter("trail_alpha"))>0.,"Mace recoil did not clear damaging arc and retain only the visual impact ribbon")
		check(is_equal_approx(game.inventory.condition_of("mace"),.99),"Mace wear treated multiple contacts as multiple strikes")
		game._sweep()
		var impact_phase:float=game.swing_phase()
		game._knight(1./60.,Vector2.ZERO,false)
		check(game.swing_phase()<impact_phase and second.hp==8.,"Mace recoil advanced the swing or struck another target")
		while game.swing>0.: game._knight(1./60.,Vector2.ZERO,false)
		game._sweep()
		check(second.hp==8. and is_equal_approx(first.hp,8.-damage),"Mace attacked again after recoil")
		check(is_equal_approx(game.mace_hit_cooldown,game.MACE_HIT_COOLDOWN),"Enemy hit cooldown starts after exact recoil")
		var hit_id:int=game.swing_id
		game.enemies.clear()
		tap(game)
		for tick in 9:
			game._knight(1./60.,Vector2.ZERO,false)
			check(game.swing_id==hit_id and game.swing==0.,"Repeated mace input can't skip hit cooldown")
		for tick in 4: game._knight(1./60.,Vector2.ZERO,false)
		check(game.swing_id==hit_id+1 and game.swing>0.,"Buffered attack resumes after short cooldown")
		# An independent melee weapon isn't locked by a recent mace hit.
		prep(game,"sword")
		game.mace_hit_cooldown=.18
		tap(game)
		game._knight(1./60.,Vector2.ZERO,false)
		check(game.swing>0. and game._strike_weapon()=="sword","Mace hit cooldown does not affect sword")
	for case in [[false,false],[true,false],[false,true],[true,true]]:
		var thrust:bool=case[0]
		held_trace(game,"spear",Cut.THRUST if thrust else 0,not thrust,case[1])
		var rig:Rig=scene.knight
		var cells:Array[Vector2i]
		if thrust:
			cells=[mask_cell(rig,rig.strike_tip),mask_cell(rig,rig.strike_grip.lerp(rig.strike_tip,.55))]
		else: cells=head_pair(rig.tip_motion_regions(3,9))
		scene.enemy_poses.clear()
		var a=contact_probe(game,scene,tex,cells[0],game.player+Vector2(65,0))
		var b=contact_probe(game,scene,tex,cells[1],game.player+Vector2(50,0))
		game.enemies.assign([a,b])
		scene._trace_trail()
		game._sweep()
		var damage:=Cut.SPEAR_THRUST_DAMAGE if thrust else Cut.SPEAR_SWEEP_DAMAGE
		var push:=Cut.SPEAR_THRUST_PUSH if thrust else Cut.SPEAR_SWEEP_PUSH
		if thrust:
			check(a.hp==8. and is_equal_approx(b.hp,8.-damage) and game._stab_lodged(),"Straight spear is lodged at nearest actual body contact, not multiple foes")
			check(is_equal_approx(b.velocity.length(),0.) and is_equal_approx(game.stab_pending_velocity.length(),push),"Original spear thrust force is delayed until extraction")
			game._sweep()
			check(a.hp==8. and is_equal_approx(b.hp,8.-damage),"Lodged spear cannot strike a second body or repeat")
			var pending_id:int=game.swing_id
			while game._stab_lodged():game._knight(1./60.,Vector2.ZERO,false)
			check(game.swing_id==pending_id and is_equal_approx(b.velocity.length(),push),"Withdrawal applies unchanged spear thrust force")
		else:
			check(is_equal_approx(a.hp,8.-damage) and is_equal_approx(b.hp,8.-damage),"Spear sweep retains multi-target physical contact")
			check(is_equal_approx(a.velocity.length(),push) and is_equal_approx(b.velocity.length(),push),"Spear sweep knockback incorrect")
			game._sweep()
			check(is_equal_approx(a.hp,8.-damage) and is_equal_approx(b.hp,8.-damage),"Spear repeated same target damage")
		check(is_equal_approx(game.inventory.condition_of("spear"),.98) and not game._mace_recoiling(),"Spear spends one sharpness tick and never recoils like mace")
	# The older one-cell spear special grows by two more native texels.
	# Price is deliberate invisible leniency, not a longer shaft/trail.
	var margin_ok:=true
	for reflected in [false,true]:
		held_trace(game,"spear",0,true,reflected)
		scene._advance_sword_motion()
		var exact:Dictionary={}
		var width:int=scene.knight.spark.get_width()
		for index:int in scene.knight.tip_motion_cells:exact[Vector2i(index%width,index/width)]=true
		for cell:Vector2i in scene.knight.mace_samples:
			exact[Vector2i(width-1-cell.x,cell.y) if scene.knight.mirror else cell]=true
		var one:=Vector2i(-1,-1)
		var two:=Vector2i(-1,-1)
		var bounds:=Rect2i(Vector2i.ZERO,scene.knight.spark.get_size())
		for q:Vector2i in exact:
			for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var near:Vector2i=q+delta*3
				var far:Vector2i=q+delta*4
				if not bounds.has_point(far):continue
				var neighbor:=false
				for y in range(-3,4):
					for x in range(-3,4):
						if x*x+y*y<=9 and exact.has(far+Vector2i(x,y)):neighbor=true
				if neighbor:continue
				one=near;two=far;break
			if one.x>=0:break
		if one.x<0:
			margin_ok=false
			continue
		scene.enemy_poses.clear()
		var near_enemy=contact_probe(game,scene,tex,one,game.player+Vector2(70,0))
		var far_enemy=contact_probe(game,scene,tex,two,game.player+Vector2(75,0))
		game.enemies.assign([near_enemy,far_enemy])
		scene._trace_trail()
		game._sweep()
		margin_ok=margin_ok and near_enemy.hp<8. and far_enemy.hp==8.
	check(margin_ok,"Spear special retains previous one-cell forgiveness plus two new native texels, not four")
	check(Cut.SPEAR_THRUST_PUSH<=20. and Cut.SPEAR_SWEEP_PUSH<=20. and Cut.HALBERD_THRUST_PUSH==400. and Cut.MOUNTED_POLEARM_PUSH==400.,"Foot spear has minimal force while halberd and mounted charge keep original impact")
	held_trace(game,"mace",0,false)
	var cells:=head_pair(scene.knight.tip_motion_regions(3,9))
	scene.enemy_poses.clear()
	var blocked=contact_probe(game,scene,tex,cells[0],game.player+Vector2(60,0))
	game.enemies.assign([blocked])
	var old_walls:Array=game.walls
	game.walls=old_walls.duplicate()
	game.walls.append(Rect2(game.player+Vector2(20,-15),Vector2(10,30)))
	scene._trace_trail()
	game._sweep()
	check(blocked.hp==8. and not game._mace_recoiling(),"Mace recoils or damages through wall")
	game.walls=old_walls
	# The new weapon participates in the existing sharpness contract,
	# including a blunt spear that still attacks at half strength.
	held_trace(game,"spear",Cut.THRUST,false,true)
	game.inventory.set_condition("spear",0.,false)
	game.strike_condition_factor=game.inventory.weapon_multiplier("spear")
	scene.enemy_poses.clear()
	var blunt=contact_probe(game,scene,tex,mask_cell(scene.knight,scene.knight.strike_tip),game.player+Vector2(65,0))
	game.enemies.assign([blunt])
	scene._trace_trail()
	game._sweep()
	check(is_equal_approx(blunt.hp,8.-Cut.SPEAR_THRUST_DAMAGE*.5) and game.inventory.condition_of("spear")==0.,"Blunt spear did not preserve sharpness multiplier")
	prep(game,"mace")
	game.inventory.set_condition("mace",0.,false)
	tap(game)
	game._knight(1./60.,Vector2.ZERO,false)
	check(game.swing==0.,"Exhausted mace started an attack")

# Floor's subclass handles props AFTER Abbey resolves enemy contact. An
# enemy impact must retire all pending samples before that secondary pass.
func floor_recoil()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://spear-mace-floor-regression"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	stage.enemies.clear()
	stage.inventory.body.right_arm="mace"
	stage.inventory.body.left_arm="shield"
	stage.inventory.set_condition("mace",1.,false)
	stage.cut=0
	stage.swing_alt=false
	stage.swing_duration=Cut.MACE_SWING_SECONDS
	stage.swing=Cut.release_time("mace")*.64
	stage.attack_pose_hold=true
	stage.swing_id+=1
	stage.strike_condition_id=stage.swing_id
	stage.strike_condition_weapon="mace"
	stage.strike_condition_factor=1.
	var scene=stage.painting
	var target:Dictionary={}
	for prop:Dictionary in stage.plan.props:
		if not prop.breakable or not stage.prop_active(prop): continue
		for heading in 8:
			var dir:=Vector2.from_angle(heading*PI/4.)
			for distance in [38.,48.,58.,68.,80.]:
				var desired:Vector2=(prop.position-dir*distance).snapped(Vector2(2,2))
				if stage._resolve_player(desired).distance_to(desired)>1.:continue
				stage.player=desired
				stage.direction=dir
				stage.hold_direction=dir
				if not stage.prop_reachable(prop): continue
				stage.swing_id+=1
				stage.strike_condition_id=stage.swing_id
				scene.trace_headless()
				if scene.overlaps_prop(stage.prop_visual(prop)):
					target=prop
					break
			if not target.is_empty():break
		if not target.is_empty():break
	check(not target.is_empty(),"No real destructible/head brush overlap available")
	if target.is_empty():return
	var hits:int=stage.prop_remaining_hits(target)
	var cell:=head_pair(scene.knight.tip_motion_regions(3,9))[0]
	var dot:=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	var tex:=ImageTexture.create_from_image(dot)
	var bits:=BitMap.new()
	bits.create_from_image_alpha(dot)
	scene.masks[tex]=bits
	scene.enemy_poses.clear()
	scene.sword_motion_id=stage.swing_id
	scene.sword_motion_is_mace=true
	scene.sword_motion_frame=3
	scene.sword_motion=null
	var enemy=contact_probe(stage,scene,tex,cell,stage.player)
	stage.enemies.assign([enemy])
	scene._trace_trail()
	check(scene.overlaps_prop(stage.prop_visual(target)) and scene.touched.get(enemy,-1)==stage.swing_id,"Competing live floor impact was not registered")
	stage._sweep()
	check(stage._mace_recoiling() and is_equal_approx(enemy.hp,8.-Cut.MACE_DAMAGE),"Expedition floor didn't inherit mace interruption")
	check(stage.prop_remaining_hits(target)==hits and stage.prop_active(target),"Stopped mace strike still damaged prop in floor pass")
	stage._sweep()
	check(stage.prop_remaining_hits(target)==hits,"Expired mace arc damaged prop during recoil")
