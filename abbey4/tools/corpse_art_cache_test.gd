extends SceneTree

# Actual terminal poses on the crowded arena; the prior cache made ordinary
# animal crops evict every custom outfit once the 64-entry budget filled.
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func frames()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func sample(g,actors:Array)->Array:
	var result:Array=[]
	for d in actors:
		result.append(g.painting._final_body_art(d))
	return result
func pixels(art:Dictionary)->PackedByteArray:
	return art.texture.get_image().get_region(Rect2i(art.region)).get_data()
func digest(poses:Array)->String:
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256)
	var images:Dictionary={}
	for a:Dictionary in poses:
		if not images.has(a.texture):images[a.texture]=a.texture.get_image()
		var image:Image=images[a.texture]
		ctx.update(image.get_region(Rect2i(a.region)).get_data())
		ctx.update(var_to_bytes([a.region,a.pivot,a.scale]))
	return ctx.finish().hex_encode()
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames();current_scene.open_destination("dungeon");await frames()
	var g=current_scene.active
	g.set_process(false);g.set_physics_process(false);g.resume_game();g.enemies.clear();g.phase=g.Phase.FIGHT;g.mouse_in_window=false
	g.player=Vector2(824,328);g.settings.global_light=.8;g.settings.distance=16.;g.zoom_distance=-1.;g._set_distance(1.)
	# The HUD marker has its own process clock inside the lit viewport.
	# Keep it fully visible and fixed for full-buffer comparisons.
	g.hud.set_process(false)
	g.hud.sword_alpha=1.;g.hud.guard_alpha=0.;g.hud.reticle.modulate.a=0.
	g.hud.markers.queue_redraw();g.hud.reticle.queue_redraw()
	seed(4273)
	var actors:Array=[]
	for i in 74:
		var d=g.Devil.new()
		var species:String="bandit" if i==0 else "skeleton" if i==1 else "giant_rat" if i%2==0 else "wolf"
		g._configure_enemy(d,species,1234+i,4,2,false)
		d.pos=g.player+Vector2(-90.+(i%12)*15.,-40.+floorf(i/12.)*18.)
		d.mode="idle";d.turn_heading=i%8;d.tactic_facing=Vector2.from_angle((i%8)*TAU/8.)
		g._finish_enemy_death(d,d.tactic_facing);g._devil(d,d.timer+.01)
		actors.append(d)
	check(g.painting.fallen_bodies.size()==74,"Actual death registry retains all 74 bodies")
	var first:=sample(g,actors)
	var first_digest:=digest(first)
	print("Crowded corpse exact art digest ",first_digest)
	check(first.size()==74 and first.all(func(a):return not a.is_empty()),"All terminal art resolves, including both unique outfits")
	var original:Dictionary={}
	for i in [0,1,2,3,72,73]:original[i]=pixels(first[i])
	var repeats:Array[int]=[];var exact:=true;var stable:=true
	for round_no in range(9):
		var t:=Time.get_ticks_usec()
		var next:=sample(g,actors)
		var elapsed:=Time.get_ticks_usec()-t
		if round_no>1:repeats.append(elapsed)
		for i in [0,1,2,3,72,73]:
			exact=exact and pixels(next[i])==original[i] and next[i].region==first[i].region and next[i].pivot==first[i].pivot
			stable=stable and next[i].texture==first[i].texture
	repeats.sort()
	print("Crowded corpse art: 74 corpses, repeated full draw-art lookup median us ",repeats[3]," custom entries ",g.painting.fallen_body_art.size())
	check(exact and digest(sample(g,actors))==first_digest,"All 74 native terminal pixels, regions and pivots stay exact")
	var baseline:bool="--baseline" in OS.get_cmdline_user_args()
	if not baseline:
		check(stable and g.painting.fallen_body_art.size()==2,"Atlas-backed bodies never evict or regenerate the two unique outfit textures")
		check(actors.slice(2).all(func(d):return not d.terminal_atlas_art.is_empty()),"Atlas crops remain lightweight descriptors, not generated body textures")
	if DisplayServer.get_name()!="headless":
		g.clock=2.;g._process(0.);await frames()
		var dir:=OS.get_environment("CORPSE_ART_CAPTURE_DIR")
		if not dir.is_empty():
			DirAccess.make_dir_recursive_absolute(dir)
			for pair:Array in [["pigment",g.world_buffer],["material",g.surface_buffer],["lit",g.lit]]:
				pair[1].get_texture().get_image().save_png(dir.path_join(pair[0]+".png"))
		var raw:PackedByteArray=g.world_buffer.get_texture().get_image().get_data();var material:PackedByteArray=g.surface_buffer.get_texture().get_image().get_data();var lit:PackedByteArray=g.lit.get_texture().get_image().get_data()
		g.painting.fallen_bodies.clear();g.painting.queue_redraw();await frames()
		check(raw!=g.world_buffer.get_texture().get_image().get_data() and material!=g.surface_buffer.get_texture().get_image().get_data(),"All terminal bodies actually draw to paired native buffers")
		g.painting.fallen_bodies.assign(actors);g.painting.queue_redraw();await frames()
		check(raw==g.world_buffer.get_texture().get_image().get_data() and material==g.surface_buffer.get_texture().get_image().get_data() and lit==g.lit.get_texture().get_image().get_data(),"Crowded body redraw is pixel-identical and retains order")
		if not baseline:
			# Retire old draw commands before deliberately clearing the
			# texture cache: rebuild same physical and material output.
			g.painting.fallen_bodies.clear();g.painting.queue_redraw();await frames()
			g.painting.fallen_body_art.clear()
			for d in actors:d.terminal_atlas_art.clear()
			g.painting.fallen_bodies.assign(actors);g.painting.queue_redraw();await frames()
			check(raw==g.world_buffer.get_texture().get_image().get_data() and material==g.surface_buffer.get_texture().get_image().get_data() and lit==g.lit.get_texture().get_image().get_data(),"Cold rebuilt crop and unique outfit textures match all warm buffers exactly")
	if not baseline:
		# More than 64 unique custom textures must remain alive while
		# submitted, then drop back to the normal bounded cache offscreen.
		g.painting.fallen_bodies.clear()
		var custom:Array=[]
		for i in 66:
			var d=g.Devil.new();g._configure_enemy(d,"bandit",9500+i,4,2,false)
			d.pos=g.player+Vector2(-80.+(i%11)*16.,-34.+floorf(i/11.)*14.)
			d.mode="dead";d.hp=0.;d.timer=0.;d.recoil_facing=Vector2.from_angle((i%8)*TAU/8.)
			g.painting.remember_fallen_body(d);custom.append(d)
		var first_custom:=sample(g,custom)
		if DisplayServer.get_name()!="headless":
			g.painting.queue_redraw();await frames()
			var crowded:PackedByteArray=g.world_buffer.get_texture().get_image().get_data()
			var crowded_material:PackedByteArray=g.surface_buffer.get_texture().get_image().get_data()
			g.painting.queue_redraw();await frames()
			check(crowded==g.world_buffer.get_texture().get_image().get_data() and crowded_material==g.surface_buffer.get_texture().get_image().get_data(),"66 visible unique outfit textures survive two actual draw submissions")
		else:
			var visible:Dictionary={}
			for d in custom:visible[d]=true
			g.painting._trim_fallen_art(g.painting.fallen_body_art,visible)
		check(g.painting.fallen_body_art.size()==66 and custom.all(func(d):return g.painting.fallen_body_art.has(d)),"Visible working set can exceed 64 without eviction")
		var same:bool=true
		for i in custom.size():same=same and g.painting._final_body_art(custom[i]).texture==first_custom[i].texture
		check(same,"All unique textures reused, no repeated regeneration")
		g.painting.fallen_bodies.clear();g.painting.queue_redraw();await frames()
		if DisplayServer.get_name()=="headless":g.painting._trim_fallen_art(g.painting.fallen_body_art,{})
		check(g.painting.fallen_body_art.size()==64,"When bodies leave view, custom cache returns to its normal bound")
	print("Corpse art cache audit: ",checks," checks, ",failures," failures")
	quit(failures)
