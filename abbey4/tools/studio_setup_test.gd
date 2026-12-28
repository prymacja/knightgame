extends SceneTree
# Real editor controls, all authored leper variants, detached movement,
# and the actual Game Flow -> Tuning -> Studio exit/re-entry path.
const Studio=preload("res://sprite_studio.gd")
const Leper=preload("res://leper_art.gd")
const Area=preload("res://sprite_test_area.gd")
const Enemy=preload("res://enemy_studio_rig.gd")
var checks:=0
var failures:=0
var graphical:=false

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1

func frames()->void:
	await process_frame
	await process_frame
	if graphical:await RenderingServer.frame_post_draw

func choose(picker:OptionButton,index:int)->void:
	picker.select(index)
	picker.item_selected.emit(index)

func press(node:Node,caption:String)->bool:
	for item in node.find_children("*","Button",true,false):
		if item.text==caption and item.is_visible_in_tree():
			item.pressed.emit()
			return true
	return false

func framebuffer_matches(screen:Image,art:Image,origin:Vector2,pitch:float)->bool:
	var rect:=art.get_used_rect()
	for y:int in range(rect.position.y,rect.end.y):
		for x:int in range(rect.position.x,rect.end.x):
			var c:=art.get_pixel(x,y)
			if c.a<.99:continue
			var point:=Vector2i((origin+Vector2(x+.5,y+.5)*pitch).floor())
			if not Rect2i(Vector2i.ZERO,screen.get_size()).has_point(point):return false
			var actual:=screen.get_pixelv(point)
			if absf(c.r-actual.r)>.012 or absf(c.g-actual.g)>.012 or absf(c.b-actual.b)>.012:return false
	return true

func section_titles(studio:Studio)->bool:
	var sections:Dictionary={"male":["Figure","Motion","Clothing and armor","Hands"],"female":["Figure","Motion","Clothing"],"elderly":["Figure","Motion","Clothing"],"penitent":["Figure","Motion","Palette"],"horse":["Figure","Motion"],"leper":["Figure","Motion"]}
	var numbered:=RegEx.create_from_string("^[IV]+\\s*/")
	for entity in sections:
		choose(studio.body_picker,studio.entity_values.find(entity))
		var visible:Array[String]=[]
		for title:Label in studio.find_children("*","Label",true,false):
			if numbered.search(title.text)!=null:return false
			if title.is_visible_in_tree():visible.append(title.text)
		for caption in sections[entity]:
			if not caption in visible:return false
	return true

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	var studio:=Studio.new()
	root.add_child(studio)
	await frames()
	studio.set_process(false)
	studio.playing=false
	if graphical:
		root.warp_mouse(Vector2(30,40)) # keep the foreground reticle off sampled pigment
		await frames()
	check(section_titles(studio),"All six representative entity views use plain section headings with no Roman numeral markers")
	choose(studio.body_picker,studio.entity_values.find("leper"))
	check(studio.entity_values.count("leper")==1 and studio.leper_figure.visible and not studio.variant_row.visible and studio.leper_type_picker.item_count==9 and studio.motion_values==["Idle","Walk","Fall"],"One Leper entry; nine distinct authored types and native Idle, Walk and Fall")
	var native_ok:=true
	var visual_ok:=true
	for variant in 9:
		choose(studio.leper_type_picker,variant)
		native_ok=native_ok and studio.leper_side_row.visible==(variant<6)
		for side:int in ([-1,1] if variant<6 else [1]):
			choose(studio.leper_side_picker,0 if side==-1 else 1)
			for clip:String in Leper.MOTIONS:
				choose(studio.motion_picker,studio.motion_values.find(clip))
				for heading in 8:
					choose(studio.direction,heading)
					studio.clock=float(Leper.MOTIONS[clip]-1)
					studio._process(0.)
					var rig=studio.leper_model
					var cell:=Leper.atlas_cell(variant,side,clip,Leper.MOTIONS[clip]-1,heading)
					var crop:=Rect2i(Leper.ANCHOR-Leper.FALL_PIVOT,Leper.FALL_CELL) if clip=="Fall" else Rect2i(Leper.ANCHOR-Leper.PIVOT,Leper.CELL)
					var pigment:=Leper.fall_pigment_atlas if clip=="Fall" else Leper.pigment_atlas
					var material:=Leper.fall_material_atlas if clip=="Fall" else Leper.material_atlas
					native_ok=native_ok and rig.look.variant==variant and (variant>=6 or rig.look.missing_side==side) and rig.pixels.get_region(crop).get_data()==pigment.get_region(cell).get_data() and rig.relief.get_region(crop).get_data()==material.get_region(cell).get_data() and studio.image.texture==rig.art and studio.image.scale==Vector2.ONE*4.
				if graphical:
					await frames()
					visual_ok=visual_ok and framebuffer_matches(root.get_texture().get_image(),studio.leper_model.pixels,studio.image.get_global_rect().position,4.)
					if variant in [0,3,6] and side==1 and clip=="Walk":
						choose(studio.direction,2)
						studio._process(0.)
						await frames()
						root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("studio-leper-type-%d.png"%variant))
	check(native_ok,"All fifteen appearance-side combinations render the exact original settlement and separate Fall pigment and material cells, all headings")
	if graphical:check(visual_ok,"Actual Studio framebuffer matches native pixels at the standard pitch")

	choose(studio.leper_type_picker,2)
	choose(studio.leper_side_picker,1)
	var area:=Area.new()
	area.configure_preview(studio.active_preview_model(),"leper",{})
	root.add_child(area)
	await frames()
	area.set_physics_process(false)
	var initial:Vector2=area.player
	area.advance_preview(.5,Vector2.RIGHT,true,true)
	check(area.civilian and area.leper and area.preview_model!=studio.leper_model and area.preview_model.look==studio.leper_model.look and area.pose_clip=="Walk" and area.player.x>initial.x and area.player.x-initial.x<12.,"Detached one-legged walk copies exact art and moves at resident-like speed, ignoring attack/guard")
	choose(studio.leper_type_picker,7)
	check(area.preview_model.look.variant==2,"Editing Studio cannot change its detached Test copy")
	area._attack_press()
	area.request_enemy_action("Strike")
	area.advance_preview(.2,Vector2.ZERO,true,true)
	check(area.pose_clip=="Idle" and area.attack_left==0. and area.enemy_action.is_empty(),"No unsupported combat or prayer motion is triggered in Leper Test")
	if graphical:
		await frames()
		var origin:Vector2=(area.player.snapped(Vector2.ONE*2.)-Vector2(Leper.ANCHOR)*2.)*area.size/area.TEST_EXTENT
		check(framebuffer_matches(root.get_texture().get_image(),area.preview_model.pixels,origin,4.),"Actual Leper Test renders the exact native sheet at 4px pitch")
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("studio-leper-test.png"))
	area.queue_free()
	studio.queue_free()
	await frames()

	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var menu=current_scene.tuning
	menu.open_studio()
	await frames()
	var editor=menu.studio
	editor.set_process(false)
	editor.playing=false
	# Ordinary layer choices, arbitrary dyes, selected enemy coat and a
	# custom pigment edit all survive even if not the last active entity.
	editor.layer_selectors.male_body.select_layer("garment","fine_tunic")
	editor.layer_selectors.male_body.select_dye("cloth",Color("394d71"))
	choose(editor.options.right_arm,editor.option_values.right_arm.find("mace"))
	var male_look:Dictionary=editor.model.look.duplicate(true)
	choose(editor.body_picker,editor.entity_values.find("female"))
	editor.layer_selectors.female_body.select_layer("garment","fine_dress")
	editor.layer_selectors.female_body.select_dye("cloth",Color("662e70"))
	var female_look:Dictionary=editor.female_model.look.duplicate(true)
	choose(editor.body_picker,editor.entity_values.find("elderly"))
	editor.elderly_model.look.beard_length="long"
	editor.elderly_model.look.cloth=Color("4c5c58")
	var elderly_look:Dictionary=editor.elderly_model.look.duplicate(true)
	choose(editor.body_picker,editor.entity_values.find("horse"))
	choose(editor.coat_picker,2)
	var horse_look:Dictionary=editor.horse_model.look.duplicate(true)
	choose(editor.body_picker,editor.entity_values.find("leper"))
	choose(editor.leper_type_picker,4)
	choose(editor.leper_side_picker,1)
	var leper_look:Dictionary=editor.leper_model.look.duplicate(true)
	choose(editor.body_picker,editor.entity_values.find("wolf"))
	choose(editor.variant_picker,editor.variant_values.find("wolf_black"))
	editor.palette_pickers.Fur.color_changed.emit(Color("6e352f"))
	editor.palette_name.text="Unsaved experimental coat"
	var enemy_look:Dictionary=editor.enemy_model.look.duplicate(true)
	choose(editor.motion_picker,editor.motion_values.find("Strike"))
	choose(editor.direction,6)
	editor.clock=5.
	editor.playing=false
	editor._process(0.)
	var saved:Dictionary=editor.detached_setup()
	var prior_id:int=editor.get_instance_id()
	check(press(editor,"Back to Navigation"),"Real Back to Navigation closes the editor")
	await frames()
	check(menu.studio==null and not is_instance_valid(editor),"Closed Studio frees the original controls and renderer")
	menu.open_studio()
	await frames()
	editor=menu.studio
	editor.set_process(false)
	check(editor.get_instance_id()!=prior_id and editor.body_type=="wolf_black" and editor.enemy_model.look==enemy_look and editor.palette_name.text=="Unsaved experimental coat" and editor.variant_picker.selected==editor.variant_values.find("wolf_black") and editor.body_picker.selected==editor.entity_values.find("wolf"),"Reopening creates a new editor with exact coat, unsaved palette and selector labels")
	check(editor.clip=="Strike" and editor.heading==6 and int(editor.clock)==5 and not editor.playing and editor.motion_picker.selected==editor.motion_values.find("Strike") and editor.direction.selected==6,"Reopening preserves paused pose, direction, frame and motion control")
	choose(editor.body_picker,editor.entity_values.find("male"))
	check(editor.model.look==male_look and editor.layer_selectors.male_body.dyers.cloth.color==male_look.cloth and editor.options.right_arm.selected==editor.option_values.right_arm.find("mace"),"Male look, garment, dye chips and hand controls restored")
	choose(editor.body_picker,editor.entity_values.find("female"))
	check(editor.female_model.look==female_look and editor.layer_selectors.female_body.dyers.cloth.color==female_look.cloth,"Female independent garment and dye restored")
	choose(editor.body_picker,editor.entity_values.find("elderly"))
	check(editor.elderly_model.look==elderly_look,"Elderly independent figure and color restored")
	choose(editor.body_picker,editor.entity_values.find("horse"))
	check(editor.horse_model.look==horse_look and editor.coat_picker.selected==2,"Horse independent coat and picker restored")
	choose(editor.body_picker,editor.entity_values.find("leper"))
	check(editor.leper_model.look==leper_look and editor.leper_type_picker.selected==4 and editor.leper_side_picker.selected==1,"Leper type and anatomical side restored")
	choose(editor.body_picker,editor.entity_values.find("wolf"))
	check(editor.enemy_model.look==enemy_look and editor.body_type=="wolf_black","Enemy exact variant and edited palette retained after visiting other entities")
	choose(editor.body_picker,editor.entity_values.find("leper"))
	check(press(editor,"Test"),"Actual Test button launches selected Leper")
	await frames()
	check(menu.studio_test.leper and menu.studio_test.preview_model.look==leper_look,"Actual Tuning Test opens the same independently assembled Leper")
	menu.studio_test.preview_model.look.variant=8
	check(press(menu.studio_test,"Return to game"),"Real Return to game from Test")
	await frames()
	menu.open_studio()
	await frames()
	check(menu.studio.body_type=="leper" and menu.studio.leper_model.look==leper_look,"Re-enter from game retains the last Studio setup, not mutations made only in Test")
	check(saved.enemy_look==enemy_look,"Snapshot contains values rather than renderer/resource state")
	print("Studio setup audit: ",checks," checks, ",failures," failures")
	quit(failures)
