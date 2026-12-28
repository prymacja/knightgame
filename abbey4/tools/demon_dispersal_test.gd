extends SceneTree
# Real combat stages and save ledger, plus all directional native cloud frames.
const Kind=preload("res://enemy_kind.gd")
const Mist=preload("res://demon_dispersal.gd")
const Rig=preload("res://wardrobe.gd")
const StudioRig=preload("res://enemy_studio_rig.gd")
const SPECIES:=["penitent","cantor","small_demon"]
var checks:=0
var failures:=0
var graphical:=false
var preview:=false
var output:=OS.get_temp_dir().path_join("knightgame-demon-dispersal")

func _initialize()->void:run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func frames()->void:
	await process_frame
	await process_frame
	if graphical:await RenderingServer.frame_post_draw

func settle(game)->void:
	game._process(0.)
	game.painting.queue_redraw()
	await frames()

func capture(label:String)->void:
	if preview:root.get_texture().get_image().save_png(output.path_join(label+".png"))

func alpha_sum(img:Image)->float:
	var sum:=0.
	var data:=img.get_data()
	for c in range(3,data.size(),4):sum+=float(data[c])/255.
	return sum

func alpha_center(img:Image)->Vector2:
	var raw:=img.get_data()
	var centroid:=Vector2.ZERO
	var mass:=0.
	for i in range(3,raw.size(),4):
		var alpha:=float(raw[i])/255.
		if alpha<=0.:continue
		var index:=(i-3)/4
		centroid+=Vector2(index%img.get_width(),index/img.get_width())*alpha
		mass+=alpha
	return centroid/maxf(.001,mass)

func native_frames()->void:
	for species:String in SPECIES:
		var root_path:="res://art/%s_turn"%species
		var meta:Resource=load(root_path+".tres")
		var source:=Image.load_from_file(ProjectSettings.globalize_path(root_path+".png"))
		var dirs:int=meta.get_meta("directions",16)
		var clip:Vector2i=meta.get_meta("clips")["Idle"]
		for heading in 8:
			var i:=clip.x*dirs+heading*dirs/8
			var rect:Rect2i=meta.get_meta("cells")[i]
			var origin:Vector2=meta.get_meta("anchors")[i]
			var cloud:=Mist.prepare(source.get_region(rect),origin,8841+heading,species)
			var start:=Mist.frame(cloud,0.)
			var middle:=Mist.frame(cloud,.46)
			var late:=Mist.frame(cloud,.84)
			var end:=Mist.frame(cloud,1.)
			var initial:=alpha_sum(start)
			var mass:=alpha_sum(middle)
			var finale:=alpha_sum(late)
			check(start.get_used_rect().has_area() and middle.get_used_rect().has_area() and late.get_used_rect().has_area() and not end.get_used_rect().has_area() and initial>0. and mass>0. and finale<mass, species+" heading %d gives a finite rising cloud"%heading)
			check(middle.get_data()==Mist.frame(cloud,.46).get_data() and cloud.anchor==origin+Vector2.ONE*Mist.PAD, species+" heading %d seed and physical ground anchor stable"%heading)
			var early:=Mist.frame(cloud,.19)
			var first_crop:=start.get_region(Rect2i(Vector2i.ONE*Mist.PAD,rect.size))
			check(first_crop.get_data()==source.get_region(rect).get_data(),species+" heading %d preserves complete fatal cell byte-exact"%heading)
			var first_bounds:=start.get_used_rect()
			var early_bounds:=early.get_used_rect()
			var mid_bounds:=middle.get_used_rect()
			check(mid_bounds.position.x>0 and mid_bounds.end.x<middle.get_width() and mid_bounds.position.y>0 and mid_bounds.end.y<middle.get_height(),species+" heading %d expands without clipping"%heading)
			var first_center:=alpha_center(start)
			var early_center:=alpha_center(early)
			var middle_center:=alpha_center(middle)
			match species:
				"small_demon":
					check(early_center.y>first_center.y+2. and early_bounds.size.y<first_bounds.size.y*.86,species+" heading %d visibly compresses before sputtering"%heading)
					check(middle_center.y>=first_center.y-3.,species+" heading %d sputters close to its original ground anchor"%heading)
				"cantor":
					check(early_center.y<first_center.y-2. and early_bounds.position.y<first_bounds.position.y,species+" heading %d stretches up through a trailing hem"%heading)
					check(middle_center.y<first_center.y-9.,species+" heading %d produces a sustained elevated narrow plume"%heading)
				_:
					check(early_center.y>first_center.y+2. and early_bounds.size.x>=first_bounds.size.x,species+" heading %d crumples while limbs stretch laterally"%heading)
					check(mid_bounds.size.x>=first_bounds.size.x,species+" heading %d disperses sideways beyond the corpse silhouette"%heading)
			var model:=StudioRig.new();model.look.entity=species
			model.render("Idle",0,heading)
			model.render("Fall",9,heading)
			check(int(model.motions().Fall)==Mist.FRAMES and is_equal_approx(model.fps("Fall"),float(Mist.FRAMES)/Mist.DURATION) and model.display_pixels().get_used_rect().has_area(),species+" heading %d Studio uses the same native timed vapor"%heading)
			model.render("Fall",Mist.FRAMES-1,heading)
			check(not model.display_pixels().get_used_rect().has_area(),species+" heading %d Studio ends fully dispersed"%heading)
			model.render("Idle",0,heading)
			check(model.display_pixels().get_used_rect().has_area(),species+" heading %d Studio can restore the untouched living sprite"%heading)
			if preview:
				for phase:float in [0.,.10,.19,.29,.46,.60,.70,.84]:
					Mist.frame(cloud,phase).save_png(output.path_join("native-%s-%d-%02d.png"%[species,heading,int(phase*100.)]))

func clean_arena(game)->void:
	game.enemies.clear()
	game.painting.paving.remains.clear()
	game.painting.paving.queue_redraw()
	game.painting.chunks.clear()
	game.painting.sparks.clear()

func real_combat(game)->void:
	game.set_process(false);game.set_physics_process(false)
	game.resume_game()
	game.phase=game.Phase.FIGHT;game.exploration=true
	game.player=Vector2(824,328);game.mouse_in_window=false
	game.settings.global_light=.38;game.settings.brightness=1.
	game.inventory.accessories.assign(["lantern"])
	game.inventory.set_condition("lantern",1.,false)
	game.zoom_distance=-1.;game.settings.distance=16.;game._set_distance(1.)
	for species:String in SPECIES:
		clean_arena(game)
		var d=game.Devil.new()
		game._configure_enemy(d,species)
		d.pos=game.player+Vector2(64.,0.)
		d.mode="idle";d.cooldown=100.
		game.enemies.append(d)
		check(Kind.demon_actor(d) and not Kind.bleeds(d),species+" uses bloodless apparition classification")
		if graphical:
			game.clock=2.
			await settle(game)
			var original:Image=game.world_buffer.get_texture().get_image()
			var relief:PackedByteArray=game.surface_buffer.get_texture().get_image().get_data()
			d.hp=d.max_hp*.2
			await settle(game)
			check(game.world_buffer.get_texture().get_image().get_data()==original.get_data() and game.surface_buffer.get_texture().get_image().get_data()==relief,species+" hurt sprite pigment and material are byte-identical to healthy pose")
			d.hp=d.max_hp
		# Use an actual existing damage entry point without imposing a
		# particular authored weapon timing.
		d.hp=100.;d.max_hp=100.
		game.apply_follower_hit(d,game.player,Vector2.RIGHT,"sword",Rig.SwordZone.BODY)
		game._enemy_bleed_move(d,d.pos-Vector2(150.,0.))
		check(d.hp<100. and d.hp>0. and game.painting.paving.remains.is_empty() and game.painting.sparks.is_empty(),species+" damage and movement create neither blood nor spray")
		d.hp=0.
		var gold:int=game.inventory.gold
		game._finish_enemy_death(d,Vector2.RIGHT)
		check(d.mode=="dead" and d.timer==Mist.DURATION and not d.demon_disperse.is_empty() and d.demon_disperse.species==species and d.velocity.is_zero_approx(),species+" captures final actual live cell and starts death cloud")
		check(game.inventory.gold>gold and game.painting.snapshot_remains().is_empty() and game.painting.chunks.is_empty(),species+" once-only ordinary arena reward without blood or fragments")
		var paid:int=game.inventory.gold
		game._finish_enemy_death(d,Vector2.LEFT)
		check(game.inventory.gold==paid and d.timer==Mist.DURATION,species+" duplicate finish cannot replay cloud or reward")
		if graphical:
			game._bind_actor_shadows()
			check(int(game.light.get_shader_parameter("actor_shadow_count"))==0,species+" dying cloud casts no solid silhouette")
			await settle(game)
			capture(species+"-start")
		for i in ceili(Mist.DURATION*60.):
			game._devil(d,1./60.)
			game.painting.advance(1./60.)
			if graphical and i in [5,11,16,22,28,34,40,46,51,58,65,70]:
				await settle(game);capture(species+"-%02d"%i)
		game._devil(d,1./60.)
		check(d.timer<=0. and game.painting.chunks.is_empty() and game.painting.snapshot_remains().is_empty(),species+" finite cloud leaves no ground marks")
		if graphical:
			await settle(game);capture(species+"-clear")
		# The base finish must reject repeat hits after disposal too.
		game._finish_enemy_death(d,Vector2.RIGHT)
		check(d.timer==0. and game.inventory.gold==paid,species+" fully dispersed never returns")
	clean_arena(game)
	var dragon=game.Devil.new();game._configure_enemy(dragon,"dragon")
	var bandit=game.Devil.new();game._configure_enemy(bandit,"bandit")
	check(not Kind.demon_actor(dragon) and not Kind.demon_actor(bandit) and Kind.bleeds(dragon) and Kind.bleeds(bandit),"Corporeal dragon and human remain blood-bearing")

func save_ledger()->void:
	current_scene.open_destination("expedition")
	await frames()
	var demo=current_scene.active
	demo.store.directory="user://demon-dispersal-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run()
	await frames()
	demo._enter_floor(0,"entry")
	await frames()
	var floor=demo.stage
	floor.set_physics_process(false);floor.set_process(false)
	var ids:Array[String]=[]
	for species:String in SPECIES:
		var before:int=floor.enemies.size()
		floor.spawn_random(species,true)
		if floor.enemies.size()==before:
			check(false,species+" live debug spawn on floor");continue
		var d=floor.enemies[-1]
		var id:String=floor.actor_by_id.find_key(d)
		ids.append(id)
		d.hp=0.
		floor._finish_enemy_death(d,Vector2.RIGHT)
		check(not floor.corpse_sites.has(id),species+" upper floor registers no physical death site")
		check(not floor.visible_props(Rect2(d.pos-Vector2.ONE*30.,Vector2.ONE*60.)).any(func(p):return p[0]==d.pos and p[1].kind in ["corpse_site","corpse_flies"]),species+" no death trace or flies")
	check(ids.size()==SPECIES.size() and demo.checkpoint(),"All three defeated demon actors are checkpointed during dispersal")
	demo._resume_slot(demo.run.slot)
	await frames()
	floor=demo.stage
	floor.set_physics_process(false);floor.set_process(false)
	for id:String in ids:
		check(not floor.actor_by_id.has(id) and not floor.corpse_sites.has(id),id+" restore neither resurrects apparition nor generates scent")
	print("Mid-disperse save did not create a persistent visual cloud.")

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	preview=graphical and "--preview" in OS.get_cmdline_user_args()
	if preview:DirAccess.make_dir_recursive_absolute(output)
	native_frames()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	current_scene.open_destination("dungeon")
	await frames()
	await real_combat(current_scene.active)
	await save_ledger()
	print("Demon dispersal audit: ",checks," checks, ",failures," failures")
	quit(failures)
