extends SceneTree

const Rig=preload("res://wardrobe.gd")
const Gear=preload("res://equipment_data.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=20: push_error(what)

func _initialize()->void:
	run.call_deferred()

func count_mask(img:Image)->int:
	var count:=0
	var used:=img.get_used_rect()
	for y in range(used.position.y,used.end.y):
		for x in range(used.position.x,used.end.x):
			count+=int(img.get_pixel(x,y).a>.13)
	return count

func wood_count(img:Image)->int:
	var count:=0
	for y in img.get_height():
		for x in img.get_width():
			var c:=img.get_pixel(x,y)
			if c.a<=0. :continue
			for hex:String in Rig.WOOD_RAMP.values():
				if c.is_equal_approx(Color(hex)):
					count+=1
					break
	return count

func native_audit()->void:
	var r:=Rig.new()
	var proof:=Image.create_empty(8*100,4*96,false,Image.FORMAT_RGBA8)
	proof.fill(Color("27241f"))
	var fronts:=0
	var poses:=0
	var charged_big:=0
	for reflected in [false,true]:
		r.look.right_arm="wooden_shield" if reflected else "mace"
		r.look.left_arm="mace" if reflected else "wooden_shield"
		for heading in 8:
			for clip in ["Idle","Guard","Across","FallCut","AirFallCut"]:
				for frame in ([0,3] if clip in ["Idle","Guard"] else [4,6,9,12]):
					r.look.crest=""
					r.look.plain_wooden_shield=false
					r.charged_mace=false
					r.render(clip,frame,heading)
					var wood:=wood_count(r.pixels)
					var blank:=r.pixels.get_data()
					var spec:PackedByteArray=r.relief.get_data()
					check(r.visible_stamps.is_empty(),"Plain shield leaked heraldry")
					r.look.crest="cross"
					r.look.plain_wooden_shield=true
					r.render(clip,frame,heading)
					check(r.pixels.get_data()==blank and r.relief.get_data()==spec and r.visible_stamps.is_empty(),"Bandit plain shield differs from blank player crest")
					r.look.crest="invalid-crest-id"
					r.look.plain_wooden_shield=false
					r.render(clip,frame,heading)
					check(r.pixels.get_data()==blank and r.visible_stamps.is_empty(),"Invalid crest didn't fall back to wood")
					r.look.crest="cross"
					r.render(clip,frame,heading)
					if not r.visible_stamps.is_empty():
						fronts+=1
						check(wood>0 and r.pixels.get_data()!=blank,"Crest front or plain wooden boards weren't visible")
					poses+=1
			# Test exact physical head masks with enlarged visual wake;
			# all headings, both hands, ground and aerial charge.
			r.look.crest=""
			for clip in ["FallCut","AirFallCut"]:
				r.set_sword_tattering(0.)
				r.charged_mace=false
				r.render(clip,9,heading)
				var baseline:PackedByteArray=r.spark.get_data()
				var motion:=r.tip_motion_regions(3,9).get_data()
				var normal:=count_mask(r.sweep_pigments)
				if not reflected and clip=="FallCut":
					var area:=Rect2i(22,16,100,96)
					proof.blend_rect(r.sweep_pigments,area,Vector2i(heading*100,2*96))
					proof.blit_rect_mask(r.pixels,r.pixels,area,Vector2i(heading*100,2*96))
				r.charged_mace=true
				r.render(clip,9,heading)
				check(r.spark.get_data()==baseline and r.tip_motion_regions(3,9).get_data()==motion,"Charge visual fringe changed physical head contact")
				var charged:=count_mask(r.sweep_pigments)
				check(charged>normal*2,"Charge trail not substantially bigger")
				charged_big+=int(charged>normal*2)
				if not reflected and clip=="FallCut":
					var area:=Rect2i(22,16,100,96)
					proof.blend_rect(r.sweep_pigments,area,Vector2i(heading*100,3*96))
					proof.blit_rect_mask(r.pixels,r.pixels,area,Vector2i(heading*100,3*96))
				r.set_sword_tattering(1.)
				r.render(clip,9,heading)
				check(count_mask(r.sweep_pigments)<charged and r.tip_motion_regions(3,9).get_data()==motion,"Charge durability didn't tatter wake or altered real motion")
			if not reflected:
				r.set_sword_tattering(0.)
				r.charged_mace=false
				r.render("Idle",0,heading)
				var area:=Rect2i(22,16,100,96)
				proof.blit_rect_mask(r.pixels,r.pixels,area,Vector2i(heading*100,0))
				r.render("Guard",0,heading)
				proof.blit_rect_mask(r.pixels,r.pixels,area,Vector2i(heading*100,96))
	check(fronts>0,"No crest/front overlap poses were audited")
	print("Native shield and charge: ",poses," shield poses, ",fronts," visible crest faces, ",charged_big," enlarged charge wakes")
	# The verifier performs the same raster checks without exporting files.
	# Optional native preview uses the portable writable data directory.
	if "--preview" in OS.get_cmdline_user_args():
		proof.resize(proof.get_width()*2,proof.get_height()*2,Image.INTERPOLATE_NEAREST)
		check(proof.save_png("user://combat-polish-native.png")==OK,"Could not export native combat preview")

func run()->void:
	native_audit()
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.exploration=true
	game.phase=game.Phase.FIGHT
	game.settings.godmode=false
	game.enemies.clear()
	game.direction=Vector2.RIGHT
	game.player=Vector2(824,-850)
	var gear:Gear=game.inventory
	for elite in [false,true]:
		game.hp=100
		game.broken=0.
		game.shield_lock=0.
		game.invulnerable=0.
		game.swing=0.
		game.attack_pose_hold=false
		game.attack_linger_frames_left=0
		gear.body.right_arm="mace"
		gear.body.left_arm="torch"
		gear.body.chest="chestplate"
		gear.set_condition("chestplate",1.,false)
		gear.set_condition("shield",.83,false)
		gear.set_condition("torch",1.,false)
		game.barrier=100.
		game._knight(1./60.,Vector2.ZERO,true)
		var d=game.Devil.new()
		d.elite=elite
		d.pos=game.player+Vector2(30,0)
		var raw:=28. if elite else 16.
		var leakage:=roundi(raw*.25*gear.damage_multiplier())
		check(game.guard and not game.shield_pose(),"Weapon + held light should enter established weak guard")
		game._receive(d)
		check(game.hp==100-leakage and is_equal_approx(gear.condition_of("chestplate"),1.-raw*.25*.005),"Weak block didn't apply armor-reduced quarter damage and armor wear")
		check(game.barrier==100. and gear.condition_of("shield")==.83 and game.shield_lock>4.9 and not game.guard,"Weak block changed physical shield or lost cooldown")
		check(game.injury==1. and game.invulnerable>0.,"Quarter damage omitted real hit feedback")
	for item in ["shield","wooden_shield","buckler"]:
		game.hp=100
		game.broken=0.
		game.shield_lock=0.
		game.invulnerable=0.
		game.direction=Vector2.RIGHT
		gear.body.left_arm=item
		gear.set_condition(item,1.,false)
		gear.set_condition("chestplate",1.,false)
		game.barrier=game.guard_capacity(item)
		game._knight(1./60.,Vector2.ZERO,true)
		var d=game.Devil.new()
		d.pos=game.player+Vector2(30,0)
		game._receive(d)
		check(game.hp==100 and gear.condition_of("chestplate")==1. and gear.condition_of(item)<1.,"Real shield behavior changed")
	game.hp=100
	game.broken=0.
	game.shield_lock=0.
	game.invulnerable=0.
	gear.body.left_arm=""
	game._knight(1./60.,Vector2.ZERO,true)
	check(not game.guard and game.shieldless_aim,"Empty off-hand must retain existing aim-only behavior")
	print("Combat polish audit: ",checks," checks, ",failures," failures")
	quit(failures)
