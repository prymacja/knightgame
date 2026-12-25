extends SceneTree

const Rig=preload("res://wardrobe.gd")
const Horse=preload("res://horse_art.gd")
const Land=preload("res://expedition/wilderness_floor.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1
func settle()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func run()->void:
	var r:=Rig.new()
	var foreground:=Horse.FORE.get_image()
	var covers:=true
	var overlaps:=[0,0]
	var other:=true
	for left_shield:bool in [true,false]:
		var h:=3 if left_shield else 1
		var axis:=Vector2.from_angle(h*TAU/8.)
		for shield:String in Rig.SHIELDS:
			r.look.merge({"tunic":true,"chest":"chestplate","head":"helmet","right_arm":"sword" if left_shield else shield,"left_arm":shield if left_shield else "sword","crest":"cross"},true)
			for i in 16:
				var pose:=Horse.pose(axis,i>=4,(i-4+.5)/12.,(i+.25)/2.)
				r.mounted_heading=h
				r.mount_stirrups=pose.stirrups
				r.render("Idle",0,h)
				if not r.mounted_shield_box.has_area():covers=false;continue
				var ink:Image=r.mounted_shield_pixels
				var mat:Image=r.mounted_shield_material
				var count:=0
				for y in ink.get_height():
					for x in ink.get_width():
						var p:=Vector2i(x,y)+r.mounted_shield_box.position
						var canonical:=Vector2i(r.pixels.get_width()-1-p.x,p.y) if r.mirror else p
						var visible:=ink.get_pixel(x,y).a>.99
						covers=covers and visible==r.shield_face_pixels.has(canonical) and (mat.get_pixel(x,y).a>.99)==visible
						if not visible:continue
						count+=1
						covers=covers and ink.get_pixel(x,y)==r.pixels.get_pixelv(p) and mat.get_pixel(x,y)==r.relief.get_pixelv(p)
						var q:=Vector2i(p-Rig.ANCHOR+Horse.ANCHOR)+Vector2i(Vector2(pose.rider)*.5)
						if Rect2i(Vector2i.ZERO,Horse.CELL).has_point(q) and foreground.get_pixelv(Vector2i(pose.region.position)+q).a>.99:overlaps[0 if left_shield else 1]+=1
				covers=covers and count==r.shield_face_pixels.size()
			for other_heading:int in [-1,0,2,4,5,6,7,1 if left_shield else 3]:
				r.mounted_heading=other_heading
				r.render("Idle",0,maxi(0,other_heading))
				other=other and not r.mounted_shield_box.has_area()
	check(covers and overlaps[0]>0 and overlaps[1]>0,"Every native mounted shield variant retains exact final visible face and material; actual horse-head overlaps %s"%[overlaps])
	check(other,"No extra shield layer on foot, on other headings or on the opposite hand")
	change_scene_to_file("res://game_flow.tscn")
	await settle()
	var flow=current_scene
	flow.open_destination("expedition")
	await settle()
	var demo=flow.active
	demo.store.directory="user://mounted-shield-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await settle()
	demo.run.horse_owned=true
	demo.run.horse_coat="brown"
	demo._travel("world")
	await settle()
	var world=demo.stage
	var encounter:Dictionary={"seed":421,"terrain":"plains","approach":Vector2.RIGHT,"return_position":world.player,"return_zoom":world.zoom,"bandit_pool_v1":true,"state":Land.new_state()}
	demo._enter_wilderness(encounter,"entry")
	await settle()
	var stage=demo.stage
	stage.set_process(false);stage.set_physics_process(false);demo.set_process(false)
	stage.enemies.clear()
	if stage.follower_party!=null:stage.follower_party.actors.clear()
	demo.run.minutes=720.
	var out:=OS.get_temp_dir().path_join("mounted-shield-audit")
	DirAccess.make_dir_recursive_absolute(out)
	for left_shield:bool in [true,false]:
		var h:=3 if left_shield else 1
		var axis:=Vector2.from_angle(h*TAU/8.)
		stage.horse_drive.reset(axis)
		stage.direction=axis
		stage.velocity=Vector2.ZERO
		stage.inventory.body.left_arm="shield" if left_shield else "sword"
		stage.inventory.body.right_arm="sword" if left_shield else "shield"
		stage._process(0.)
		stage.painting.queue_redraw()
		await settle()
		var knight=stage.painting.knight
		check(knight.mounted_shield_box.has_area(),"Actual mounted combat draws %s-hand shield above horse"%["left" if left_shield else "right"])
		if DisplayServer.get_name()!="headless":
			var color:Image=stage.world_buffer.get_texture().get_image()
			var material:Image=stage.surface_buffer.get_texture().get_image()
			root.get_texture().get_image().save_png(out.path_join("mounted-shield-%s.png"%["left" if left_shield else "right"]))
			# Disable only the tiny second pass for one deterministic render;
			# all poses and horse sheets remain identical.
			var rect:Rect2i=knight.mounted_shield_box
			knight.mounted_shield_box=Rect2i()
			stage.painting.queue_redraw()
			await settle()
			var old_color:Image=stage.world_buffer.get_texture().get_image()
			var old_material:Image=stage.surface_buffer.get_texture().get_image()
			knight.mounted_shield_box=rect
			stage.painting.queue_redraw()
			await settle()
			check(color.get_data()!=old_color.get_data() and material.get_data()!=old_material.get_data(),"Real horse-head foreground pixels change in both pigment and material: %s"%left_shield)
	print("Mounted shield foreground: ",checks," checks, ",failures," failures")
	quit(failures)
