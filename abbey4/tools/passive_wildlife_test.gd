extends SceneTree

const Kind=preload("res://enemy_kind.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
const Stage=preload("res://sprite_test_area.gd")
var checks:=0
var failures:=0
var game
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",what)
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual visible "+name)
func run()->void:
	var art_sheet:=Image.create_empty(8*96,6*96,false,Image.FORMAT_RGBA8)
	art_sheet.fill(Color("38352d"))
	for index in ["hare","doe","stag"].size():
		var id:String=["hare","doe","stag"][index]
		check(Kind.wildlife(id) and Kind.passive(id)==(id!="stag") and id in Kind.spawn_ids() and id in Rig.ids() and Kind.atlas_available(id),id+" known wildlife and registered on actual spawner / Studio")
		var base:="res://art/%s_turn"%id
		var metadata:Resource=load(base+".tres")
		var pigment:Image=(load(base+".png") as Texture2D).get_image()
		var relief:Image=(load(base+"_spec.png") as Texture2D).get_image()
		var native_mask:BitMap=load(base+"_hit_mask.res")
		var expected_clips:Array=["Idle","Run","Charge","Idle Paw","Fall"] if id=="stag" else ["Idle","Run","Idle Dig","Idle Alert","Fall"] if id=="hare" else ["Idle","Run","Idle Paw","Fall"]
		var expected_cells:=464 if id=="stag" else 400 if id=="hare" else 320
		check(metadata.get_meta("clips").keys()==expected_clips and metadata.get_meta("directions")==8 and metadata.get_meta("cells").size()==expected_cells,id+" exact native Idle/Run and optional Charge cells")
		var exact:=true
		var varied:=false
		for i in expected_cells:
			var rect:Rect2i=metadata.get_meta("cells")[i]
			var p:=pigment.get_region(rect)
			var m:=relief.get_region(rect)
			var box:=p.get_used_rect()
			exact=exact and box.has_area() and box.position.x>0 and box.position.y>0 and box.end.x<rect.size.x and box.end.y<rect.size.y
			for y in range(box.position.y,box.end.y):
				for x in range(box.position.x,box.end.x):
					exact=exact and p.get_pixel(x,y).a==m.get_pixel(x,y).a and native_mask.get_bitv(rect.position+Vector2i(x,y))==(p.get_pixel(x,y).a>0.)
			if i==0 or i in range(1,8) or i in range(72,80):
				var r:=index*2+int(i>=72)
				var pivot:Vector2=metadata.get_meta("anchors")[i]
				art_sheet.blit_rect_mask(p,p,Rect2i(Vector2i.ZERO,p.get_size()),Vector2i((i%8)*96,r*96)+Vector2i(48,72)-Vector2i(pivot))
			if i>=48 and p.get_data()!=pigment.get_region(metadata.get_meta("cells")[i%8]).get_data():varied=true
		check(exact and varied,id+" native opaque pigment, material, collision masks, unchanged ground registration and real locomotion")
		var studio_rig:=Rig.new()
		studio_rig.select_entity(id)
		check(studio_rig.motions().size()==expected_clips.size() and expected_clips.all(func(clip):return studio_rig.motions().has(clip)) and studio_rig.action()==("Charge" if id=="stag" else ""),id+" only implemented motions and attack action")
		var stage:=Stage.new()
		stage.configure_preview(studio_rig,id,{})
		root.add_child(stage)
		await process_frame
		stage.set_physics_process(false)
		var start:Vector2=stage.player
		for f in 20:stage.advance_enemy(1./60.,Vector2(1.,0.),true,id!="stag")
		check(stage.pose_clip=="Run" and stage.player.x>start.x and stage.enemy_action=="" and not stage.guard_held,id+" actual Test movement runs, guard and unsupported attacks ignored")
		await capture("passive-"+id+"-test.png")
		if id!="hare":
			var keep:Vector2=stage.player
			stage.player=stage._clamp_enemy_position(Vector2(99999.,keep.y))
			var old_clock:float=stage.enemy_move_clock
			stage.advance_enemy(.05,Vector2.RIGHT,false,false)
			check(stage.pose_clip=="Idle" and stage.enemy_move_clock==old_clock,id+" blocked Test edge does not slide hoof cycle")
			stage.player=keep
		stage.advance_enemy(.1,Vector2.ZERO,true,id!="stag")
		check(stage.pose_clip=="Idle",id+" stationary Test shows Idle")
		for motion:String in expected_clips:
			if not motion.begins_with("Idle "):continue
			var duration:float=2.4 if motion=="Idle Alert" else 1.8
			var button:Button=null
			for candidate:Button in stage.test_return_buttons:
				if candidate.text==motion.trim_prefix("Idle "):button=candidate;break
			check(button!=null,id+" Test has a selectable "+motion+" button")
			if button==null:continue
			button.pressed.emit()
			stage.advance_enemy(duration*.42,Vector2.ZERO,false,false)
			check(stage.pose_clip==motion and stage.pose_frame>=3 and stage.pose_frame<=5,id+" "+motion+" uses real Test clip and physical duration")
			await capture("passive-"+id+"-"+motion.replace(" ","-")+"-test.png")
			var planted:Vector2=stage.player
			stage.advance_enemy(duration*.70,Vector2.ZERO,false,false)
			check(stage.enemy_action=="" and stage.player==planted,id+" "+motion+" completes without translation")
			stage.advance_enemy(.01,Vector2.ZERO,false,false)
			check(stage.pose_clip=="Idle",id+" "+motion+" returns to native Idle")
			button.pressed.emit()
			stage.advance_enemy(.08,Vector2.RIGHT,false,false)
			check(stage.enemy_action=="" and stage.pose_clip=="Run",id+" "+motion+" cancels for movement")
		if id=="stag":
			start=stage.player
			stage.facing=Vector2.RIGHT
			stage.request_enemy_action("Charge")
			stage.advance_enemy(.15,Vector2.ZERO,false,false)
			check(stage.pose_clip=="Charge" and stage.player==start,"Stag Test telegraph stands still")
			stage.advance_enemy(.15,Vector2.ZERO,false,false)
			check(stage.pose_clip=="Charge" and stage.player.x>start.x,"Stag Test head-down charge actually moves")
			await capture("stag-charge-test.png")
			for i in 80:stage.advance_enemy(1./60.,Vector2.ZERO,false,false)
			check(stage.pose_clip=="Idle" and stage.enemy_action=="","Stag Test completes recovery and returns idle")
		stage.queue_free()
		await process_frame
	check(art_sheet.save_png(OS.get_temp_dir().path_join("passive-wildlife-native-sheet.png"))==OK,"Native exact turnaround")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	for id:String in ["hare","doe","stag"]:
		studio._set_body_type(id)
		var expected:Array=["Idle","Run","Charge","Idle Paw","Fall"] if id=="stag" else ["Idle","Run","Idle Dig","Idle Alert","Fall"] if id=="hare" else ["Idle","Run","Idle Paw","Fall"]
		check(studio.motion_values.size()==expected.size() and expected.all(func(clip):return clip in studio.motion_values),id+" Studio exposes only authored animation list")
		for motion:String in expected:
			if not motion.begins_with("Idle "):continue
			var pick:int=studio.motion_values.find(motion)
			studio.motion_picker.select(pick)
			studio.motion_picker.item_selected.emit(pick)
			studio.clock=4.0
			studio.direction.select(0)
			studio.direction.item_selected.emit(0)
			check(studio.clip==motion and studio.heading==0,id+" Studio accepts "+motion+" motion selection")
			studio._process(0.)
			await capture("passive-"+id+"-"+motion.replace(" ","-")+"-studio.png")
		studio._process(0.)
		await capture("passive-"+id+"-studio.png")
	studio.queue_free()
	await process_frame
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	current_scene.open_destination("dungeon")
	await process_frame
	game=current_scene.active
	game.set_process(false);game.set_physics_process(false)
	game.phase=game.Phase.FIGHT
	game.settings.godmode=false
	game.settings.enemy_speed=1.;game.settings.enemy_attack=1.;game.settings.enemy_recovery=1.
	game.settings.global_light=.8
	for slot in game.inventory.body:game.inventory.body[slot]=""
	game.inventory.body.under="tunic"
	game.inventory.body.left_arm="torch"
	game.inventory.set_condition("torch",1.,false)
	game.settings.brightness=1.
	game.enemies.clear()
	game.hp=100.
	var models:Dictionary=game.SHADOW_VOXELS.get_meta("models")
	var center:=Vector2.INF
	for y in range(130,400,12):
		for x in range(350,1400,12):
			var p:=Vector2(x,y)
			if game._actor_position_clear(p,25.) and game._actor_position_clear(p+Vector2(100,0),25.) and game._clear_path(p,p+Vector2(160,0),25.):
				center=p;break
		if center.is_finite():break
	check(center.is_finite(),"Actual world clear escape path available")
	if not center.is_finite():quit(1);return
	game.player=center
	for id:String in ["hare","doe","stag"]:
		game.enemies.clear()
		var d=game.Devil.new()
		d.pos=center+Vector2.RIGHT*(90. if id=="stag" else 64.)
		game._configure_enemy(d,id)
		game.enemies.append(d)
		check(models.has(id) and models[id].bounds.size()==(36 if id=="stag" else 18),id+" exact physical base shadow poses")
		check(models.has(id+"_idle") and models[id+"_idle"].bounds.size()==(20 if id=="hare" else 10),id+" independent authored idle shadow frames")
		check(models.has(id+"_fall") and models[id+"_fall"].bounds.size()==12,id+" independent native death shadow frames")
		var before:Vector2=d.pos
		for i in 30:game._devil(d,1./60.)
		check(d.pos.distance_to(center)>before.distance_to(center) and d.mode=="walk" and game.hp==100. and d.strike==Vector2.ZERO,id+" distant threat actually flees, no gratuitous attack")
		var shot:Dictionary=game.painting.enemy_shadow_pose(d)
		check(shot.frame>=6 and shot.frame<18,id+" shadow follows exact Run frame")
		game._process(0.)
		game.painting.queue_redraw()
		for i in 3:await process_frame
		await capture("passive-"+id+"-game.png")
	# Real stag defensive charge: warning does not slide, a contact hits
	# once, side-steps evade both its locked heading and physical horns.
	game.enemies.clear()
	var s=game.Devil.new()
	s.pos=center+Vector2.RIGHT*80.
	game._configure_enemy(s,"stag")
	s.cooldown=0.
	game.enemies.append(s)
	game.player=center
	game.hp=100.;game.invulnerable=0.;game.guard=false
	game._devil(s,1./60.)
	check(s.mode=="wind" and s.strike==Vector2.LEFT,"Close threat starts committed antler warning")
	var original:Vector2=s.pos
	for i in 8:game._devil(s,1./60.)
	check(s.pos==original and game.hp==100. and game.painting.creature_pose(s).clip=="Charge","Charge telegraph lowers head before driving")
	for i in 25:
		game._devil(s,1./60.)
		if s.mode=="recover":break
	check(s.pos.x<original.x-15. and game.hp<100. and s.mode=="recover","Actual horn contact hits once after a visible rush through the shared damage path")
	var hit_hp:float=game.hp
	for i in 10:game._devil(s,1./60.)
	check(game.hp==hit_hp and s.cooldown>0.,"No repeated hit during charge recovery")
	# Shared center separation also works if a player walks into the
	# recovering stag instead of waiting for its own drive to contact.
	game.player=s.pos+Vector2.RIGHT*3.
	game._devil(s,1./60.)
	check(s.pos.distance_to(game.player)>=s.radius+10.5,"Recovering stag retains ordinary body separation")
	game.player=center
	var hit_shadow:Dictionary=game.painting.enemy_shadow_pose(s)
	check(hit_shadow.frame>=18 and hit_shadow.frame<36 and hit_shadow.heading==4,"Charge shadow exact native clip and committed heading")
	game._process(0.);game.painting.queue_redraw()
	for i in 3:await process_frame
	await capture("stag-charge-game.png")
	# Re-enter a new attack from a new point, then sidestep well outside
	# the horn ray. A tracking charge would turn and still hit.
	s.pos=original;s.mode="idle";s.cooldown=0.;s.velocity=Vector2.ZERO
	game.player=center;game.hp=100.;game.invulnerable=0.
	game._devil(s,1./60.)
	game.player=center+Vector2.DOWN*70.
	for i in 43:game._devil(s,1./60.)
	check(game.hp==100. and s.strike==Vector2.LEFT and s.pos.x<original.x-20. and s.pos.y<original.y+10.,"Sidestep evades head-down charge; swept terrain may slide but never retargets")
	# Wounded stag may defend itself against a farther attacker rather
	# than presenting a long harmless escape; this is a real running rush.
	s.pos=center+Vector2.RIGHT*100.;s.mode="idle";s.cooldown=0.;s.velocity=Vector2.ZERO
	s.hp=s.max_hp-.5
	game.player=center;game.hp=100.;game.invulnerable=0.;game.guard=false
	game._devil(s,1./60.)
	check(s.mode=="wind","A wounded stag can answer a more distant threat")
	var far_start:Vector2=s.pos
	for i in 17:game._devil(s,1./60.)
	game.injury=0.
	game._process(0.);game.painting.queue_redraw()
	for i in 3:await process_frame
	await capture("stag-charge-rush.png")
	for i in 45:
		game._devil(s,1./60.)
		if s.mode!="wind":break
	check(s.pos.distance_to(far_start)>35. and s.mode=="recover" and game.hp<100.,"Injured stag covers real ground in the committed horn rush")
	# Shield blocks the very same antlers and cancels that contact.
	s.pos=original;s.mode="idle";s.cooldown=0.;s.velocity=Vector2.ZERO
	game.hp=100.;game.invulnerable=0.;game.guard=true;game.guard_age=.5;game.player=center;game.direction=Vector2.RIGHT
	game.inventory.body.left_arm="shield";game.inventory.set_condition("shield",1.,false)
	game.barrier=100.
	game._devil(s,1./60.)
	for i in 45:
		game._devil(s,1./60.)
		if s.mode=="stagger":break
	check(s.mode=="stagger" and game.hp==100. and game.barrier<100.,"Ordinary shield interception interrupts and blocks the stag charge")
	var barrier_after:float=game.barrier
	for i in 40:game._devil(s,1./60.)
	check(game.hp==100. and game.barrier==barrier_after,"Blocked charge has no duplicate contact")
	print("Passive wildlife audit ",checks," checks, ",failures," failures")
	quit(failures)
