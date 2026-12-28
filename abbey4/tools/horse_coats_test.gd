extends SceneTree

const Art=preload("res://horse_art.gd")
const Preview=preload("res://horse_studio_rig.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0

func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1

func _initialize()->void:run.call_deferred()

func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	var path:=OS.get_temp_dir().path_join(name)
	root.get_texture().get_image().save_png(path)
	print("Actual horse Studio capture: ",path)

func run()->void:
	check(Art.normalize_coat(null)=="brown" and Art.normalize_coat("not-a-coat")=="brown","Legacy or invalid coat defaults to original brown")
	var palettes:Array=[]
	for coat:String in Art.COATS:
		var all_registered:=true
		var rig:=Preview.new()
		rig.look.coat=coat
		for clip:String in Preview.MOTIONS:
			var grazing:=clip in ["Walk","Graze"]
			var atlas:=Art.fall_texture() if clip=="Fall" else Art.action_texture() if Art.ACTION_ROWS.has(clip) else Art.GRAZING if grazing else Art.COLOR
			var base:=atlas.get_image()
			var row_count:int=Preview.MOTIONS[clip]
			var offset:=int(Art.ACTION_ROWS[clip]) if Art.ACTION_ROWS.has(clip) else Art.GRAZE_FRAMES if clip=="Walk" else Art.IDLE_FRAMES if clip=="Run" else 0
			for h in 8:
				for frame in row_count:
					rig.render(clip,frame,h,0.)
					var region:=Rect2i(h*Art.CELL.x,(offset+frame)*Art.CELL.y,Art.CELL.x,Art.CELL.y)
					var original:=base.get_region(region)
					all_registered=all_registered and rig.fine_pixels().get_size()==Art.CELL and rig.fine_pixels().get_used_rect()==original.get_used_rect()
					if frame==0:
						var before:=original.get_data()
						var after:=rig.fine_pixels().get_data()
						for i in range(3,before.size(),4):
							all_registered=all_registered and before[i]==after[i]
		check(all_registered,"All native standing, locomotion and action poses preserve original registration and sampled alpha: "+coat)
		var sample:=Art.texture_for(coat,"horse_turn").get_image().get_region(Rect2i(0,0,Art.CELL.x,Art.CELL.y))
		var data:=sample.get_data()
		check(not palettes.has(data),"Coat pigment visibly distinct: "+coat)
		palettes.append(data)
		var mounted:=Art.pose(Vector2.DOWN,false,0.,0.,coat)
		var parked:=Art.grazing_pose(Vector2.DOWN,0.,coat)
		check(mounted.texture==Art.texture_for(coat,"horse_turn") and mounted.foreground==Art.texture_for(coat,"horse_turn_fore") and parked.texture==Art.texture_for(coat,"horse_grazing") and parked.material==Art.GRAZING_MATERIAL,"Matching mounted foreground and parked native variant: "+coat)
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://horse-studio-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo.pause_stage()
	check(demo.checkpoint(),"Actual original run checkpoint")
	var saved:Dictionary=demo.run.duplicate(true)
	var save_path:String=demo.store._path(demo.run.slot)
	var bytes:=FileAccess.get_file_as_bytes(save_path)
	demo._open_settings(true)
	var menu=flow.tuning
	menu.open_studio()
	await process_frame
	var studio=menu.studio
	studio.set_process(false)
	studio.body_picker.select(3)
	studio.body_picker.item_selected.emit(3)
	studio.playing=false
	check(studio.body_type=="horse" and studio.active_preview_model()==studio.horse_model and studio.horse_figure.visible and not studio.male_figure.visible and studio.coat_picker.item_count==5,"Actual Studio Horse body and five-swatch color selector")
	for i in Art.COATS.size():
		studio.coat_picker.select(i)
		studio.coat_picker.item_selected.emit(i)
		studio._process(0.)
		check(studio.horse_model.look.coat==Art.COATS[i] and studio.image.texture.get_size()==Vector2(Art.CELL) and studio.image.size==Vector2(Art.CELL) and studio.image.scale==Vector2(4,4),"Native horse preview uses curated color selection "+Art.COATS[i])
	studio.coat_picker.select(2)
	studio.coat_picker.item_selected.emit(2)
	studio.motion_picker.select(0)
	studio.motion_picker.item_selected.emit(0)
	studio.direction.select(0)
	studio.direction.item_selected.emit(0)
	studio._process(0.)
	await capture("horse-studio-white.png")
	# Inspect pixels from the rendered Studio viewport as well as native
	# geometry: a stale TextureRect minimum size once clipped the horse
	# completely even though all art-page assertions passed.
	if DisplayServer.get_name()!="headless":
		var screen:=root.get_texture().get_image()
		var extent:=Vector2(screen.get_size())
		var region:=Rect2i(Vector2i(extent*Vector2(.42,.30)),Vector2i(extent*Vector2(.21,.30)))
		var bright:=0
		for y in range(region.position.y,region.end.y,2):
			for x in range(region.position.x,region.end.x,2):
				var c:=screen.get_pixel(x,y)
				if c.r>.46 and c.g>.42 and c.b>.38:bright+=1
		check(bright>100,"Actual rendered white horse is visible, not clipped by the Studio preview")
	studio.motion_picker.select(3)
	studio.motion_picker.item_selected.emit(3)
	studio.direction.select(3)
	studio.direction.item_selected.emit(3)
	studio._process(0.)
	await capture("horse-studio-grazing.png")
	menu.open_studio_test()
	await process_frame
	var area=menu.studio_test
	area.set_physics_process(false)
	var start:Vector2=area.player
	for i in 12:area.advance_preview(1./60.,Vector2.RIGHT,false,false)
	check(area.horse_preview and area.preview_model!=studio.horse_model and area.preview_model.look.coat=="white" and area.player.x>start.x and area.pose_clip=="Run","Detached test area animates selected horse without modifying original run")
	await capture("horse-studio-test-white.png")
	menu.close_studio_test()
	studio.set_process(false)
	studio._set_body_type("male")
	studio._process(0.)
	check(studio.image.texture.get_size()==Vector2(studio.model.fine_pixels().get_size()) and studio.male_figure.visible and not studio.horse_figure.visible,"Switch from native horse page back to Wardrobe page")
	check(demo.run==saved and FileAccess.get_file_as_bytes(save_path)==bytes,"Color preview and detached horse test never change saved expedition")
	print("Horse coats audit ",checks," checks, ",failures," failures")
	quit(failures)