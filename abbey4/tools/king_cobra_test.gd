extends SceneTree
# King cobra uses the exact native serpentine pose and contact machinery.
const Kind=preload("res://enemy_kind.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Area=preload("res://sprite_test_area.gd")
const ID="king_cobra"
const STEM="res://art/king_cobra_turn"
var checks:=0
var failures:=0
var game
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",msg)
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	game._process(0.)
	game.painting.queue_redraw()
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual Game Flow screenshot "+name)
func image_rgba(path:String)->Image:
	var result:Image=(load(path) as Texture2D).get_image()
	if result.is_compressed():result.decompress()
	result.convert(Image.FORMAT_RGBA8)
	return result
func run()->void:
	check(Kind.known(ID) and ID in Kind.spawn_ids() and ID in Rig.ids() and Kind.family(ID)==ID,"Independent registered creature ID and native palette")
	var ink:=image_rgba(STEM+".png")
	var mat:=image_rgba(STEM+"_spec.png")
	var palette:=image_rgba(STEM+"_palette.png")
	var atlas:Resource=load(STEM+".tres")
	var cells:Array=atlas.get_meta("cells")
	var anchors:PackedVector2Array=atlas.get_meta("anchors")
	var spans:Dictionary=atlas.get_meta("clips")
	check(atlas.get_meta("directions")==8 and cells.size()==400 and anchors.size()==400 and spans=={"Idle":Vector2i(0,8),"Walk":Vector2i(8,12),"Strike":Vector2i(20,16),"Recoil":Vector2i(36,6),"Fall":Vector2i(42,8)},"Complete eight-heading authored phases")
	check(ink.get_size()==mat.get_size() and ink.get_size()==palette.get_size(),"Registered native pigment/material/palette dimensions")
	var ai:=ink.get_data();var am:=mat.get_data();var ap:=palette.get_data()
	var match_alpha:=true
	for i in range(3,ai.size(),4):
		if ai[i]!=am[i] or ai[i]!=ap[i]:match_alpha=false;break
	check(match_alpha,"All three native pages use identical coverage")
	var padded:=true
	for i in cells.size():
		var crop:=ink.get_region(cells[i]).get_used_rect()
		if crop.position!=Vector2i(2,2) or crop.end!=cells[i].size-Vector2i(2,2) or not anchors[i].is_finite():padded=false;break
	check(padded,"All 400 cells preserve exact native padding and pivots")
	var expected:=BitMap.new();expected.create_from_image_alpha(ink,.13)
	var mask:BitMap=load(STEM+"_hit_mask.res")
	check(mask.convert_to_image().get_data()==expected.convert_to_image().get_data(),"Native contact mask equals real sprite alpha")
	var preview:Resource=load(STEM+"_preview.res")
	check(preview!=null and preview.get_meta("cells").size()==64,"All Idle spawner thumbnails exist")
	# Compare the frontal hood span, excluding the posterior. Ground pivot
	# geometry is unchanged; the striking hood spans 18 native texels.
	for h in 8:
		var idle:Image=ink.get_region(cells[h]);var wind:Image=ink.get_region(cells[(20+5)*8+h]);var bite:Image=ink.get_region(cells[(20+8)*8+h])
		check(wind.get_data()!=idle.get_data() and bite.get_data()!=wind.get_data(),"Separate folded, raised hood and bite / heading "+str(h))
	var rig:=Rig.new();rig.select_entity(ID)
	check(rig.motions().has("Strike") and rig.action()=="Strike" and absf(rig.action_time()-1.15)<.001,"Detached Studio timing uses the real bite")
	var area:=Area.new();area.configure_preview(rig,ID,{})
	root.add_child(area);await process_frame
	area.set_physics_process(false)
	var start:Vector2=area.player
	for tick in 12:area.advance_preview(1./60.,Vector2.RIGHT,false,false)
	check(area.pose_clip=="Walk" and area.player.x>start.x,"King cobra actually playable in Sprite Studio Test")
	area.request_enemy_action(rig.action())
	for tick in 10:area.advance_preview(1./60.,Vector2.ZERO,false,false)
	check(area.pose_clip=="Strike","Test action uses the hood spread clip")
	area.queue_free();await process_frame
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	current_scene.open_destination("dungeon")
	await process_frame
	game=current_scene.active
	game.set_process(false);game.set_physics_process(false)
	game.player=Vector2(842,328);game.phase=game.Phase.FIGHT
	game.enemies.clear()
	game.settings.godmode=false;game.settings.global_light=0.;game.settings.brightness=1.
	game.settings.enemy_attack=1.;game.settings.enemy_recovery=1.;game.settings.enemy_speed=1.
	game.mouse_in_window=false
	var outfit:Dictionary=game.inventory.body.duplicate(true)
	var accessories:Array=game.inventory.accessories.duplicate()
	for slot in game.inventory.body:game.inventory.body[slot]=""
	game.inventory.accessories.clear()
	var d=game.Devil.new();game._configure_enemy(d,ID)
	game.enemies.append(d)
	var profile:=Kind.profile(ID)
	var contact:Vector2=game.player+Vector2(0,-57.75)
	check(game._actor_position_clear(contact,d.radius) and game._clear_path(contact,game.player),"Clear frontal combat site")
	d.pos=contact;d.strike=d.pos.direction_to(game.player);d.mode="idle";d.cooldown=0.
	game.guard=false;game.hp=100;game.invulnerable=0.;game.impulse=Vector2.ZERO
	game._devil(d,1./60.)
	check(d.mode=="wind","Real AI starts native strike")
	var expected_damage:=roundi(float(profile.damage)*game.inventory.damage_multiplier())
	for tick in ceili((float(profile.wind)+.12)*60.):
		if d.mode!="wind":break
		game._devil(d,1./60.)
	check(d.mode=="recover" and game.hp==100-expected_damage,"Real strike contact resolves exact ordinary damage once")
	var hp_after:int=game.hp;game._devil(d,1./60.)
	check(game.hp==hp_after,"Recovery cannot repeat damage")
	d.hp=d.max_hp;d.mode="wind";d.timer=float(profile.wind)*.29
	game._bind_actor_shadows()
	var pose:Dictionary=game.painting.enemy_shadow_pose(d)
	var model:Dictionary=game.SHADOW_VOXELS.get_meta("models").get(ID,{})
	var slots:PackedInt32Array=game.light.get_shader_parameter("actor_shadow_pose")
	check(not model.is_empty() and model.bounds.size()==50 and slots[0]==int(model.first)+int(pose.frame)+1,"Exact flared native geometry shadow binding")
	if DisplayServer.get_name()!="headless":
		# Fresh actual game scene, not an isolated drawing or art mockup.
		current_scene.open_destination("dungeon")
		await process_frame;await process_frame
		game=current_scene.active
		game.set_process(false);game.set_physics_process(false)
		# Use the existing Global Light visual control for the review shots:
		# the real renderer and lantern remain active, without silhouettes
		# self-darkening beyond recognition in this narrow corridor.
		game.settings.godmode=false;game.settings.global_light=.65;game.settings.brightness=1.
		game.settings.distance=16.;game.zoom_distance=-1.;game._set_distance(1.)
		game.player=Vector2(742,310);game.phase=game.Phase.FIGHT
		game.inventory.body.assign(outfit);game.inventory.accessories.assign(accessories)
		game.inventory.body.right_arm="sword"
		if not "lantern" in game.inventory.accessories:game.inventory.accessories.append("lantern")
		game.inventory.set_condition("lantern",1.,false)
		game.mouse_in_window=false;game.enemies.clear()
		d=game.Devil.new();game._configure_enemy(d,ID);game.enemies.append(d)
		d.pos=Vector2(842,270);d.strike=Vector2.DOWN;d.mode="idle"
		game.direction=Vector2.RIGHT
		await capture("kg-king-cobra-idle.png")
		d.mode="wind";d.timer=float(profile.wind)*.29
		await capture("kg-king-cobra-hood-front.png")
		d.strike=Vector2.UP
		game.direction=Vector2.RIGHT
		await capture("kg-king-cobra-hood-back.png")
	print("King cobra audit: ",checks," checks, ",failures," failures")
	quit(failures)
