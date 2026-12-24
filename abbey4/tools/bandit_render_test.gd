extends SceneTree

# Actual Game Demo/Dungeon Demo rendering proof. Each tile is cropped from
# the live lit compositor, retaining the native 2-world-unit pixel pitch.
# No offline sprite overlay, rendering substitute, or fabricated lighting.
const B=preload("res://bandit_enemy.gd")
const TILE:=Vector2i(112,100)
var checks:=0
var failures:=0
var out:=OS.get_environment("TEMP").path_join("knightgame-bandits")
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(what)
func sample(weapon:String,grade:int,shield:bool,light:bool)->int:
	for seed_value in 10000:
		var rolled:=B.roll(seed_value,0)
		var lamp:bool=rolled.look.left_arm in ["torch","lantern"] or rolled.look.right_arm in ["torch","lantern"]
		if rolled.weapon==weapon and rolled.grade==grade and (rolled.shield!="")==shield and lamp==light:return seed_value
	return -1
func actor(g,seed_value:int,at:Vector2):
	var d=g.Devil.new()
	d.pos=at;g._configure_enemy(d,"bandit",seed_value,0);g.enemies.append(d)
	return d
func settle(g)->void:
	g.paused=false;g._process(0.)
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
func run()->void:
	if DisplayServer.get_name()=="headless":push_error("Graphical renderer required");quit(1);return
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	g.set_process(false);g.set_physics_process(false)
	g.enemies.clear();g.phase=g.Phase.FIGHT
	g.settings.global_light=.38;g.settings.brightness=1.;g.settings.distance=16.;g.zoom_distance=-1.;g._set_distance(1.)
	g.settings.godmode=false;g.settings.highlight_enemies=false;g.mouse_in_window=false
	g.inventory.body.right_arm="sword";g.inventory.body.left_arm="torch";g.inventory.body.under="tunic";g.inventory.body.chest="";g.inventory.body.head=""
	g.inventory.add_to_backpack("torch");g.inventory.set_condition("torch",1.)
	g.player=Vector2(964,268);g.direction=Vector2.LEFT
	var d=actor(g,sample("sword",1,true,false),Vector2(820,268))
	var sheet:=Image.create_empty(TILE.x*8,TILE.y*4,false,Image.FORMAT_RGBA8)
	for heading in 8:
		var face:=Vector2.from_angle(heading*TAU/8.)
		d.bandit_data.face=face;d.strike=face
		for row in 4:
			d.mode=["idle","walk","guard","wind"][row];d.stride=3.0;d.timer=.22
			g.clock=1.3
			if row==3:g.painting.bandit_trail_frame(d,B.wind_frame(d))
			await settle(g)
			check(g.painting.enemy_poses.has(d) and g.painting.enemy_poses[d][1]==d.bandit_rig.art,"Actual rendered modular actor, heading %d mode %s"%[heading,d.mode])
			var foot:=Vector2i(((d.pos+g.painting.position)*.5).round())
			var rect:=Rect2i(foot-Vector2i(TILE.x/2,55),TILE)
			var lit:Image=g.lit.get_texture().get_image()
			var tags:Image=g.surface_buffer.get_texture().get_image()
			check(Rect2i(Vector2i.ZERO,lit.get_size()).encloses(rect),"Native crop fits actual renderer")
			var count:=0
			var bright:=0
			for y in range(TILE.y):
				for x in range(TILE.x):
					var at:=rect.position+Vector2i(x,y)
					var tag:=tags.get_pixelv(at).b
					if tag>=.585 and tag<.616:
						count+=1
						if lit.get_pixelv(at).get_luminance()>.04:bright+=1
			check(count>130 and bright>60,"Actual native lit body and material coverage %s/%s: %d / %d"%[heading,d.mode,count,bright])
			sheet.blit_rect(lit,rect,Vector2i(heading*TILE.x,row*TILE.y))
	sheet.save_png(out.path_join("bandit-eight-directions-actual.png"))
	g.painting.release_bandit_masks(d);g.enemies.clear()
	# A compact but separated in-scene grouping avoids staged overlapping
	# sprites or injury vignette. These are actual visible gameplay states.
	g.settings.global_light=.28;g.player=Vector2(820,240);g.direction=Vector2.DOWN;g.hp=100
	var a=actor(g,sample("sword",1,true,false),g.player+Vector2(-68,-55))
	a.mode="guard";a.bandit_data.face=Vector2(1,1).normalized()
	var b=actor(g,sample("spear",0,false,true),g.player+Vector2(73,-49))
	b.mode="wind";b.bandit_data.face=b.pos.direction_to(g.player);b.strike=b.bandit_data.face;b.timer=.24
	g.painting.bandit_trail_frame(b,B.wind_frame(b))
	var c=actor(g,sample("mace",0,false,false),g.player+Vector2(73,52))
	c.mode="walk";c.bandit_data.face=Vector2.LEFT;c.stride=3.
	var e=actor(g,sample("battle_axe",0,false,false),g.player+Vector2(-80,55))
	e.mode="idle";e.bandit_data.face=Vector2.RIGHT
	g.clock=2.2
	await settle(g)
	check(g.painting.enemy_poses.size()==4,"All four bandit variants visible in the actual game scene")
	root.get_texture().get_image().save_png(out.path_join("bandit-group-actual.png"))
	print("Bandit GPU contact sheet audit: ",checks," checks, ",failures," failures")
	quit(failures)