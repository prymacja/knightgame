extends SceneTree
# Test native art/registered materials for each swing in both hands and
# exercise the actual expedition's strike path without a graphical driver.
const Rig = preload("res://wardrobe.gd")
const Flame = preload("res://torch_flame.gd")
var failures := 0

func check(ok:bool, message:String) -> void:
	if not ok:
		failures+=1
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var shape_set:Dictionary={}
	for heading in 8:
		for tick in Flame.FRAME_COUNT:
			var shape:=Flame.strike_pixels(Vector2.from_angle(heading*TAU/8.),6,tick)
			check(shape.get(Vector2i.ZERO)=="W","Attack cell lost its fixed pale core")
			check(shape.size()>=26 and shape.size()<85,"Flame head not a compact native-pixel shape")
			shape_set[hash(shape)]=true
	check(shape_set.size()>=32,"Attack trajectories lack directional/clock variants")
	var rig:=Rig.new()
	var poses:=0
	var tagged:=0
	var previews:=Image.create_empty(14*76,4*78,false,Image.FORMAT_RGBA8)
	previews.fill(Color("27241f"))
	for row in 4:
		rig.look.right_arm="torch" if row<2 else "shield"
		rig.look.left_arm="shield" if row<2 else "torch"
		for frame in 14:
			rig.render("Across" if row%2==0 else "Rise",frame,0 if row<2 else 4,float(frame)/14.)
			var box:=Rect2i(34,28,76,78)
			previews.blit_rect_mask(rig.pixels,rig.pixels,box,Vector2i(frame*76,row*78))
	previews.resize(previews.get_width()*2,previews.get_height()*2,Image.INTERPOLATE_NEAREST)
	previews.save_png(OS.get_temp_dir().path_join("torch-attack-native.png"))
	for right in [true,false]:
		rig.look.right_arm="torch" if right else "shield"
		rig.look.left_arm="shield" if right else "torch"
		for heading in 8:
			for clip in rig.CLIPS:
				if rig.CLIPS[clip]!=14: continue
				for frame in [4,6,9,12]:
					rig.render(clip,frame,heading,.12)
					var collision:=rig.spark.get_data()
					rig.render(clip,frame,heading,.32)
					check(collision==rig.spark.get_data(),"Flame tick mutated the collision sweep")
					check(not rig.spark.is_invisible(),"Active/recovery collision sweep disappeared")
					for y in range(rig.pixels.get_used_rect().position.y,rig.pixels.get_used_rect().end.y):
						for x in range(rig.pixels.get_used_rect().position.x,rig.pixels.get_used_rect().end.x):
							var material:Color=rig.relief.get_pixel(x,y)
							if material.a==0. or material.g>=.08 or material.b<=.65: continue
							tagged+=1
							check(rig.pixels.get_pixel(x,y).a==1.,"Unregistered flame emissive pixel")
					poses+=1
	check(tagged>1000,"Strike sprites did not use the emissive material channel")
	# Only visible flames may use the reserved hero material subtype.
	# In particular the lantern metal frame is not luminous.
	for item in ["sword","mace","lantern","torch"]:
		rig.look.right_arm=item
		rig.look.left_arm="shield"
		for heading in 8:
			rig.render("Idle",0,heading,0.)
			var box:Rect2i=rig.relief.get_used_rect()
			var hot:=0
			for y in range(box.position.y,box.end.y):
				for x in range(box.position.x,box.end.x):
					var c:Color=rig.relief.get_pixel(x,y)
					if c.a>0. and c.g<.08 and c.b>.8:
						hot+=1
						check(item in ["torch","lantern"],"Normal equipment overlaps flame subtag")
			if item=="lantern":
				check(hot>0 and hot<=3,"Lantern frame incorrectly marked emissive")
			elif item=="torch":
				check(hot>10,"Standing torch flame not independently emissive")
			else:
				check(hot==0,"Non-light equipment marked emissive")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://torch-attack-test"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var game=demo.stage
	game.set_physics_process(false)
	game.set_process(false)
	game.enemies.clear()
	game.direction=Vector2.RIGHT
	game.hold_direction=Vector2.RIGHT
	game.attack_pose_hold=true
	game.swing=.1
	game.cut=0
	for item in ["torch","sword"]:
		var look:Dictionary=rig.DEFAULT.duplicate()
		look.right_arm=item
		# Torch-only remains a valid improvised attack; light+shield is
		# now deliberately prohibited by the actual hand transaction.
		look.left_arm="" if item=="torch" else "shield"
		check(demo.inventory.equip_studio(look),"Failed to equip "+item)
		game.painting.trace_headless()
		var model=game.painting.knight
		check(model.primary==item and model.j.frame==9,"Real attack did not use requested held weapon")
		check(game.painting.tracing and not model.spark.is_invisible(),"Combat contact mask stopped tracing")
		var alpha:float=game.light.get_shader_parameter("trail_alpha")
		if item=="torch":
			check(alpha==0.,"White slash still visible for torch")
		else:
			check(alpha>.9,"Ordinary sword slash disappeared")
	print("Torch attack: ",poses," native pose/clock cases, ",tagged," tagged flame pixels, failures ",failures)
	quit(failures)
