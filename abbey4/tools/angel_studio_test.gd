extends SceneTree
# Actual Navigation/Studio/Test wiring; the companion native art audit
# checks anatomy, eight headings and all material planes separately.
const Angel=preload("res://angel_art.gd")
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const D=preload("res://devotional_pose.gd")
const Lute=preload("res://lute_art.gd")
var checks:=0
var failures:=0
var out:=""
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func snap(name:String)->void:
	if out.is_empty():return
	await frames();await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
func find_button(node:Node,words:String)->Button:
	if node is Button and node.text==words and node.is_visible_in_tree():return node
	for child in node.get_children():
		var found:=find_button(child,words)
		if found!=null:return found
	return null
func click(c:Control)->void:
	if not is_instance_valid(c):return
	var at:Vector2=c.get_global_transform_with_canvas()*(c.size*.5)
	var m:=InputEventMouseMotion.new();m.position=at;m.global_position=at;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=at;e.global_position=at;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func choose(picker:OptionButton,index:int)->void:
	picker.select(index)
	picker.item_selected.emit(index)
func press(node:Node,words:String)->void:
	var button:=find_button(node,words)
	check(button!=null,"Actual button: "+words)
	click(button)
func advance(area,seconds:float,motion:=Vector2.ZERO,guard:=false,attack:=false)->void:
	var n:=ceili(seconds*60.)
	for i in n:area.advance_preview(1./60.,motion,guard,attack)
func run()->void:
	if "--preview" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		out=OS.get_temp_dir().path_join("knight-angel-studio")
		DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://angel-studio-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	var before:=Store.export_inventory(demo.inventory)
	demo.pause_stage();demo._open_settings(true)
	var tuning=flow.tuning
	tuning.open_studio();await frames()
	var studio=tuning.studio
	var human_before:Dictionary=studio.model.look.duplicate(true)
	var human_motions:Array=studio.motion_values.duplicate()
	var head=studio.layer_selectors.male_head
	var body=studio.layer_selectors.male_body
	var original_hats:Array=head.values_for("head").duplicate()
	var original_clothing:Array=body.values_for("garment").duplicate()
	var index:int=studio.entity_values.find("angel")
	check(index>=0 and studio.entity_values.count("angel")==1 and studio.body_picker.get_item_text(index)=="Angel","One named Angel entry in actual entity picker")
	choose(studio.body_picker,index);await frames()
	check(studio.body_type=="angel" and studio.model.look.angel and not studio.model.look.cynocephalus and not studio.model.look.skeleton,"Independent Angel body, not an enemy or another human type")
	check(studio.model.look.skin==0 and studio.model.look.hair and studio.model.look.very_long_hair and not studio.model.look.beard and not studio.model.look.wing_open,"Pale, very long hair, clean shaven and folded default")
	check(studio.model.look.hair_color==Color(Angel.HAIR_SWATCHES[0]),"White hair default")
	check(studio.angel_hair_row.visible and studio.angel_color_row.visible and studio.angel_color_buttons.size()==3 and not studio.options.hair.get_parent().visible and not studio.options.beard.get_parent().visible and not studio.male_dye_pickers.hair_color.get_parent().visible and not studio.male_dye_pickers.beard_color.get_parent().visible,"Only Very long hair, three finite natural swatches and no incompatible beard/custom picker")
	check(head.visible and body.visible and head.values_for("head")==original_hats and body.values_for("garment")==original_clothing and studio.male_clothes.visible,"All existing male wardrobe selectors available")
	# The white dress is the permanent base; its dye is independent
	# from the optional male tunic. Use the actual Studio controls.
	check(not studio.model.look.tunic and body.current_value("garment")=="" and body.controls.garment.tunic.text=="Tunic over white robe","White robe is the default Angel body garment; normal tunic is optional")
	studio.heading=2;studio.direction.select(2)
	choose(studio.motion_picker,studio.motion_values.find("WingOpen"))
	studio.playing=false;studio.turning=false;studio.clock=0.
	studio._process(0.);await snap("angel-white-robe")
	var robe_only:PackedByteArray=studio.model.pixels.get_data()
	body.select_layer("garment","tunic")
	body.select_dye("cloth",Color("90342e"))
	studio._process(0.);await snap("angel-robe-red-tunic")
	check(studio.model.look.tunic and studio.model.look.cloth==Color("90342e") and studio.model.pixels.get_data()!=robe_only,"Selecting a colored tunic changes the real visible outfit")
	body.select_layer("garment","")
	studio._process(0.)
	check(studio.model.pixels.get_data()==robe_only,"Stowing the tunic returns exact white robe, independent of stored dye")
	check(human_motions.all(func(m):return m in studio.motion_values) and Angel.CLIPS.keys().all(func(m):return m in studio.motion_values),"Every male action plus all registered native wing motions")
	for i in Angel.HAIR_SWATCHES.size():
		click(studio.angel_color_buttons[i]);await frames()
		check(studio.model.look.hair_color==Color(Angel.HAIR_SWATCHES[i]) and studio.angel_color_buttons[i].button_pressed and studio.angel_color_buttons[i].tooltip_text==Angel.HAIR_NAMES[i],"Actual Angel hair swatch "+Angel.HAIR_NAMES[i])
	choose(studio.options.skin,2);check(studio.model.look.skin==2,"Angel skin selector keeps normal range")
	choose(studio.options.skin,0)
	# Fully clothed Angel: all male armor and both combat hands retained.
	body.select_layer("garment","fine_tunic")
	body.select_layer("padding_layer","gambeson")
	body.select_layer("mail_layer","mail")
	body.select_layer("chest","chestplate")
	head.select_layer("hood","hood_down")
	head.select_layer("coif_layer","coif")
	head.select_layer("head","nasal")
	choose(studio.options.right_arm,studio.option_values.right_arm.find("sword"))
	choose(studio.options.left_arm,studio.option_values.left_arm.find("wooden_shield"))
	check(studio.model.look.garment=="fine_tunic" and studio.model.look.chest=="chestplate" and studio.model.look.head=="nasal" and studio.model.look.right_arm=="sword" and studio.model.look.left_arm=="wooden_shield","Male protected outfit and both weapons equipped on Angel")
	for id:String in Angel.CLIPS:
		choose(studio.motion_picker,studio.motion_values.find(id))
		studio.playing=false
		studio.turning=false
		studio.heading=2;studio.direction.select(2)
		for frame:int in [0,Angel.CLIPS[id]-1]:
			studio.clock=float(frame);studio._process(0.)
			check(studio.clip==id and studio.scrub.max_value==Angel.CLIPS[id]-1 and int(studio.scrub.value)==frame,"Actual scrub native frame "+id+" "+str(frame))
		if id=="WingOpen":await snap("armored-wings-open")
	# Wing playback reaches endpoints instead of looping spread/fold snaps.
	choose(studio.motion_picker,studio.motion_values.find("WingSpread"))
	studio.playing=true;studio._process(4.)
	check(int(studio.clock)==Angel.CLIPS.WingSpread-1,"Spread plays once and holds endpoint")
	choose(studio.motion_picker,studio.motion_values.find("WingFold"));studio._process(4.)
	check(int(studio.clock)==Angel.CLIPS.WingFold-1,"Fold plays once and holds endpoint")
	choose(studio.motion_picker,studio.motion_values.find("WingFlap"));studio._process(1.7)
	check(studio.clock<Angel.CLIPS.WingFlap,"Flapping loops at native cycle")
	studio.playing=false
	# Remove headwear so the forced orange hair is actually visible.
	head.select_layer("head","");head.select_layer("coif_layer","");head.select_layer("hood","")
	body.select_layer("chest","");body.select_layer("mail_layer","");body.select_layer("padding_layer","")
	# Verify exact native endpoint registrations in front and rear while
	# using the same actual selected body and equipped physical hands.
	for heading:int in [2,6]:
		var data:Dictionary={}
		var halo_visible:=true
		for pose:Array in [["Idle",0],["WingSpread",0],["WingSpread",11],["WingOpen",0],["WingFlap",0],["WingFlap",15],["WingFold",0],["WingFold",11]]:
			var k:=""+str(pose[0])+str(pose[1])
			studio.model.render(pose[0],pose[1],heading,0.)
			data[k]=[studio.model.pixels.get_data(),studio.model.relief.get_data()]
			if pose[0] in ["Idle","WingOpen"]:
				var halo:=0
				for y:int in studio.model.pixels.get_height():
					for x:int in studio.model.pixels.get_width():
						var mat:Color=studio.model.relief.get_pixel(x,y)
						if mat.a>.5 and absf(mat.r-Angel.HALO_MAT.r)<.004 and absf(mat.g-Angel.HALO_MAT.g)<.004 and absf(mat.b-Angel.HALO_MAT.b)<.004:
							halo+=1
							halo_visible=halo_visible and studio.model.pixels.get_pixel(x,y).a>.5
				halo_visible=halo_visible and halo>0
		check(data.Idle0==data.WingSpread0 and data.Idle0==data.WingFold11 and data.Idle0!=data.WingOpen0,"Folded endpoints match exact pigment and material: heading "+str(heading))
		check(data.WingOpen0==data.WingSpread11 and data.WingOpen0==data.WingFold0 and data.WingOpen0==data.WingFlap0 and data.WingOpen0==data.WingFlap15,"Spread, fold and flap share exact open endpoint: heading "+str(heading))
		check(halo_visible,"Native halo material has visible matching alpha, folded and open: heading "+str(heading))
		studio.heading=heading;studio.direction.select(heading)
		choose(studio.motion_picker,studio.motion_values.find("Idle"));studio.model.last=[];studio._process(0.);await snap("angel-folded-"+str(heading))
		choose(studio.motion_picker,studio.motion_values.find("WingOpen"));studio.model.last=[];studio._process(0.);await snap("angel-open-"+str(heading))
	studio.heading=2;studio.direction.select(2)
	choose(studio.motion_picker,studio.motion_values.find("WingOpen"));studio._process(0.)
	await snap("angel-natural-open")
	# The stage is wider at the original 4-logical-pixel native pitch.
	# Check every animated heading and phase, not just the two holds.
	await frames()
	var wide_stage_ok:bool=studio.preview_stage.size.x>=500. and studio.get_global_rect().end.x<=1280.1
	for heading in range(8):
		studio.heading=heading;studio.direction.select(heading)
		for motion:String in Angel.CLIPS:
			choose(studio.motion_picker,studio.motion_values.find(motion))
			for frame in range(Angel.CLIPS[motion]):
				studio.clock=float(frame);studio._process(0.)
				var bounds:Rect2i=studio.model.pixels.get_used_rect()
				var left_edge:Vector2=studio.image.position+Vector2(bounds.position)*4.
				var right_edge:Vector2=studio.image.position+Vector2(bounds.end)*4.
				wide_stage_ok=wide_stage_ok and studio.image.scale==Vector2(2,2) and left_edge.x>=0. and left_edge.y>=0. and right_edge.x<=studio.preview_stage.size.x and right_edge.y<=studio.preview_stage.size.y
	check(wide_stage_ok,"Every angel wing phase fits the actual Studio stage and panel at unchanged native texel pitch")
	studio.heading=2;studio.direction.select(2)
	choose(studio.motion_picker,studio.motion_values.find("WingOpen"));studio._process(0.)
	check(studio.motion_values.has("Lute") and studio.motion_values.has("SitLute"),"New male lute clips are also selectable for Angel")
	var angel_look:Dictionary=studio.model.look.duplicate(true)
	choose(studio.body_picker,studio.entity_values.find("male"));await frames()
	check(not studio.model.look.angel and studio.model.look.skin==human_before.skin and studio.model.look.hair_color==human_before.hair_color and not studio.angel_hair_row.visible and studio.options.hair.get_parent().visible,"Normal male appearance and controls restored without Angel leakage")
	choose(studio.body_picker,index);await frames()
	check(studio.model.look==angel_look,"Switching body returns exact separately remembered Angel look")
	choose(studio.motion_picker,studio.motion_values.find("WingOpen"))
	tuning.close_studio();await frames()
	tuning.open_studio();await frames()
	studio=tuning.studio
	check(studio.body_type=="angel" and studio.model.look==angel_look and studio.clip=="WingOpen" and studio.angel_color_buttons[2].button_pressed,"Closing/reopening editor keeps Angel outfit, color, motion")
	press(studio,"Test");await frames()
	var area=tuning.studio_test
	check(is_instance_valid(area),"Actual Test stage opens")
	if not is_instance_valid(area):quit(failures+1);return
	area.set_physics_process(false)
	check(area.angel_preview and area.devotional_male and not area.enemy_preview and not area.civilian and area.preview_model!=studio.model and area.preview_model.look==studio.model.look,"Detached Test copies actual Angel outfit and supports normal male combat/Devotion")
	check(area.pose_clip=="Idle" and not area.preview_model.look.wing_open,"Test begins with folded wings regardless of studio preview")
	await snap("test-wing-folded")
	press(area,Angel.label("WingSpread"));advance(area,.3)
	check(area.pose_clip=="WingSpread" and area.pose_frame>0 and area.attack_left==0.,"Spread button starts registered motion, not combat input")
	advance(area,1.0);check(area.pose_clip=="WingOpen" and area.posed_rest=="WingOpen","Spread holds open wing endpoint")
	await snap("test-wing-open")
	press(area,Angel.label("WingFold"));advance(area,.3)
	check(area.pose_clip=="WingFold" and area.pose_frame>0,"Fold button plays from open state")
	advance(area,1.);check(area.pose_clip=="Idle" and area.posed_rest=="","Fold returns to closed ordinary Idle")
	press(area,Angel.label("WingFlap"));advance(area,.3)
	check(area.pose_clip=="WingSpread" and area.pending_wing_action=="WingFlap","Flap from folded first extends wings")
	advance(area,.9);check(area.pose_clip=="WingFlap" and area.pose_frame>0,"Flap then uses native registered motion")
	await snap("test-wing-flap")
	press(area,Angel.label("WingFold"))
	check(area.pose_clip=="WingFlap" and area.pending_wing_action=="WingFold","Fold requested mid-flap waits for open endpoint")
	advance(area,1.5);check(area.pose_clip=="WingFold","Queued fold follows the flapping endpoint")
	advance(area,1.);check(area.pose_clip=="Idle","Queued fold finishes normally")
	press(area,Angel.label("WingFlap"));advance(area,2.6)
	check(area.pose_clip=="WingOpen","Ordinary flap lands on stable open endpoint")
	var previous:Vector2=area.player
	advance(area,.2,Vector2.RIGHT)
	check(area.pose_clip=="Walk" and area.player.x>previous.x and area.posed_rest.is_empty(),"Walk cancels wing pose and moves with standard male locomotion")
	press(area,Angel.label("WingSpread"));advance(area,1.1);advance(area,.05,Vector2.ZERO,true)
	check(area.pose_clip=="Guard" and area.posed_rest.is_empty(),"Guard supersedes wing pose")
	press(area,Angel.label("WingSpread"));advance(area,1.1)
	area._begin_attack(false);advance(area,.1)
	check(area.posed_rest.is_empty() and area.attack_left>0. and area.pose_clip in area.ATTACK_CLIPS,"Standard sword attack supersedes wings")
	advance(area,2.)
	press(area,Angel.label("WingSpread"));advance(area,1.1)
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=KEY_SPACE;e.keycode=KEY_SPACE;e.pressed=down;root.push_input(e,true)
	advance(area,.1)
	check(area.pose_clip=="Jump" and area.jump_left>0. and area.posed_rest.is_empty(),"Actual Space jump cancels open wings instead of re-triggering focused button")
	advance(area,1.)
	press(area,D.label(D.SIGN));advance(area,.5)
	check(area.pose_clip==D.SIGN,"Angel supports ordinary male devotional action")
	advance(area,3.)
	press(area,Lute.label("Lute"));advance(area,.3)
	area.preview_model.render(area.pose_clip,area.pose_frame,posmod(roundi(area.facing.angle()*8./TAU),8))
	var joints:Dictionary=area.preview_model.j
	check(area.pose_clip=="Lute" and joints.has("lute") and joints.lute==Lute.pose(joints) and joints.rest_arms[1].wrist==joints.lute.right_hand and joints.rest_arms[-1].wrist==joints.lute.left_hand,"Standing Angel lute and hands follow taller solved torso")
	press(area,Lute.label("SitLute"));advance(area,.3)
	area.preview_model.render(area.pose_clip,area.pose_frame,posmod(roundi(area.facing.angle()*8./TAU),8))
	joints=area.preview_model.j
	check(area.pose_clip=="SitLute" and joints.has("lute") and joints.lute==Lute.pose(joints),"Seated Angel lute performance uses the same solved joints")
	advance(area,.1,Vector2.RIGHT)
	check(area.pose_clip=="Walk" and area.posed_rest.is_empty(),"Moving cancels seated or standing lute performance")
	press(area,"Return to Studio");await frames()
	check(not is_instance_valid(tuning.studio_test) and tuning.studio.model.look==angel_look,"Return from detached Test does not change Angel setup")
	# Verify both versions in the real luminous, detached world scene.
	studio=tuning.studio
	body=studio.layer_selectors.male_body
	studio.model.look.right_arm=""
	studio.model.look.left_arm=""
	body.select_layer("garment","")
	for overlay in [false,true]:
		if overlay:
			body.select_layer("garment","tunic")
			body.select_dye("cloth",Color("90342e"))
		press(studio,"Test");await frames()
		area=tuning.studio_test
		check(is_instance_valid(area) and area.preview_model.look.tunic==overlay and area.preview_model.look.angel,"Actual Test preserves the robe and optional overlay: "+str(overlay))
		if not is_instance_valid(area):quit(failures+1);return
		area.set_physics_process(false)
		press(area,Angel.label("WingSpread"));advance(area,1.1)
		await snap("test-red-tunic" if overlay else "test-white-robe")
		press(area,"Return to Studio");await frames()
		studio=tuning.studio
		body=studio.layer_selectors.male_body
	check(Store.export_inventory(demo.inventory)==before,"No Angel or Test settings leak into live campaign")
	print("Angel Studio audit: ",checks," checks, failures ",failures)
	quit(failures)
