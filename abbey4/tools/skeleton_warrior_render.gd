extends SceneTree
# Renderer-only audit: exercises the actual Abbey4 pigment, registered material,
# and lighting passes. Does not read/write expedition saves. Optional --preview
# exports the final actual rendered crops to the OS temp directory.
const TILE := Vector2i(144,144)
const MODES := ["idle","walk","wind","recover","guard","reanimate","reanimate"]
const WANTED := ["Idle","Walk","Strike","Strike","Guard","Reanimate","Reanimate"]
var failures:=0
var checks:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func _initialize()->void:
	run.call_deferred()

func settle(game)->void:
	game.paused=false
	game._process(0.)
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw

func run()->void:
	if DisplayServer.get_name()=="headless":
		push_error("A graphical renderer is required for this enemy art audit")
		quit(1)
		return
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.settings.global_light=.35
	game.settings.distance=40.
	game.zoom_distance=-1.
	game._set_distance(1.)
	game.settings.brightness=1.
	game.settings.godmode=true
	game.settings.highlight_enemies=false
	game.mouse_in_window=false
	game.phase=game.Phase.FIGHT
	game.enemies.clear()
	game.inventory.add_to_backpack("torch")
	game.inventory.set_condition("torch",1.)
	game.inventory.body.left_arm="torch"
	var out_dir:=OS.get_environment("TEMP").path_join("knightgame-skeleton-render")
	var export_preview:bool="--preview" in OS.get_cmdline_user_args()
	if export_preview: DirAccess.make_dir_recursive_absolute(out_dir)
	var kinds:Array=["skeleton"]
	for kind:String in kinds:
		game.enemies.clear()
		var profile=game.EnemyKind.profile(kind)
		var d=game.Devil.new()
		game._configure_enemy(d,kind)
		d.pos=Vector2(842,328)
		game.enemies.append(d)
		var sheet:=Image.create_empty(TILE.x*8,TILE.y*MODES.size(),false,Image.FORMAT_RGBA8)
		sheet.fill(Color("15120f"))
		for heading in range(8):
			var aim:=Vector2.from_angle(heading*TAU/8.)
			game.player=d.pos+aim*(68.)
			game.direction=-aim
			d.strike=aim
			d.facing=1. if aim.x>=0. else -1.
			for row in range(MODES.size()):
				d.hp=d.max_hp
				d.hurt=0.
				d.mode=MODES[row]
				d.timer=0.
				d.stride=1.5
				game.clock=.6
				match row:
					2: d.timer=profile.wind*.8
					3: d.timer=profile.recover
					4: d.timer=profile.guard*.5
					5: d.timer=profile.reanimate
					6:
						d.timer=profile.reanimate*.35
				await settle(game)
				var pose=game.painting.creature_pose(d)
				check(pose.clip==WANTED[row], "%s %s heading %d actual animation state" % [kind,MODES[row],heading])
				check(game.painting.enemy_poses.has(d),"%s %s registered in actual actor pass" % [kind,MODES[row]])
				if not game.painting.enemy_poses.has(d): continue
				var data:Array=game.painting.enemy_poses[d]
				check(String(data[1].resource_path).contains(kind+"_turn.png"),kind+" used its own atlas")
				var footprint:=Vector2i(((d.pos+game.painting.position)*.5).round())
				var rect:=Rect2i(footprint-Vector2i(TILE.x/2,104),TILE)
				var tags:Image=game.surface_buffer.get_texture().get_image()
				var lit:Image=game.lit.get_texture().get_image()
				check(Rect2i(Vector2i.ZERO,lit.get_size()).encloses(rect),"actual crop fits renderer")
				var actual:=tags.get_region(rect)
				var count:=0
				var bright:=0
								for y in range(TILE.y):
					for x in range(TILE.x):
						var tag:=actual.get_pixel(x,y).b
						if tag>.585 and tag<.617:
							count+=1
							var pigment:=lit.get_pixelv(rect.position+Vector2i(x,y))
							if pigment.get_luminance()>.025: bright+=1
											check(count>12 and bright>5,"%s %s material and lit silhouette: %d / %d" % [kind,MODES[row],count,bright])
								if export_preview:
					sheet.blit_rect(lit,rect,Vector2i(heading*TILE.x,row*TILE.y))
					if heading==2 and row in [0,4,5,6]:
						root.get_texture().get_image().save_png(out_dir.path_join("%s-in-game-%d.png"%[kind,row]))
		if export_preview:
			sheet.save_png(out_dir.path_join(kind+"-actual-render.png"))
	print("Skeleton warrior GPU render checks ",checks,"; failures ",failures)
	quit(failures)
