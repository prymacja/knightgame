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
	for index in Kind.PASSIVE_IDS.size():
		var id:String=Kind.PASSIVE_IDS[index]
		check(Kind.passive(id) and id in Kind.spawn_ids() and id in Rig.ids() and Kind.atlas_available(id),id+" known passive and registered on actual spawner / Studio")
		var base:="res://art/%s_turn"%id
		var metadata:Resource=load(base+".tres")
		var pigment:Image=(load(base+".png") as Texture2D).get_image()
		var relief:Image=(load(base+"_spec.png") as Texture2D).get_image()
		var native_mask:BitMap=load(base+"_hit_mask.res")
		check(metadata.get_meta("clips").keys()==["Idle","Run"] and metadata.get_meta("directions")==8 and metadata.get_meta("cells").size()==144,id+" exactly 144 real Idle and Run cells")
		var exact:=true
		var varied:=false
		for i in 144:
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
		check(studio_rig.motions().keys()==["Idle","Run"] and studio_rig.action()=="",id+" no unimplemented attack action")
		var stage:=Stage.new()
		stage.configure_preview(studio_rig,id,{})
		root.add_child(stage)
		await process_frame
		stage.set_physics_process(false)
		var start:Vector2=stage.player
		for f in 20:stage.advance_enemy(1./60.,Vector2(1.,0.),true,true)
		check(stage.pose_clip=="Run" and stage.player.x>start.x and stage.enemy_action=="" and not stage.guard_held,id+" actual Test movement runs, attack/guard ignored")
		await capture("passive-"+id+"-test.png")
		stage.advance_enemy(.1,Vector2.ZERO,true,true)
		check(stage.pose_clip=="Idle",id+" stationary Test shows Idle")
		stage.queue_free()
		await process_frame
	check(art_sheet.save_png(OS.get_temp_dir().path_join("passive-wildlife-native-sheet.png"))==OK,"Native exact turnaround")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	for id:String in Kind.PASSIVE_IDS:
		studio._set_body_type(id)
		check(studio.motion_values==["Idle","Run"],id+" Studio exposes only authored animation list")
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
	game.settings.enemy_speed=1.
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
	for id:String in Kind.PASSIVE_IDS:
		game.enemies.clear()
		var d=game.Devil.new()
		d.pos=center+Vector2.RIGHT*64.
		game._configure_enemy(d,id)
		game.enemies.append(d)
		check(models.has(id) and models[id].bounds.size()==18,id+" 18 exact physical shadow poses")
		var before:Vector2=d.pos
		for i in 30:game._devil(d,1./60.)
		check(d.pos.distance_to(center)>before.distance_to(center) and d.mode=="walk" and game.hp==100. and d.strike==Vector2.ZERO,id+" passive enemy actually flees, never attacks in game")
		var shot:Dictionary=game.painting.enemy_shadow_pose(d)
		check(shot.frame>=6 and shot.frame<18,id+" shadow follows exact Run frame")
		game._process(0.)
		game.painting.queue_redraw()
		for i in 3:await process_frame
		await capture("passive-"+id+"-game.png")
	print("Passive wildlife audit ",checks," checks, ",failures," failures")
	quit(failures)
