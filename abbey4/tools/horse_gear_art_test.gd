extends SceneTree
const Art=preload("res://horse_art.gd")
const Gear=preload("res://horse_gear_art.gd")
const Rig=preload("res://horse_studio_rig.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
const Icons=preload("res://item_icons.gd")
const CrestStudio=preload("res://heraldry_studio.gd")
var checks:=0;var failures:=0;var out:=""
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func settle()->void:
	await process_frame;await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func capture(label:String)->void:
	if DisplayServer.get_name()=="headless":return
	await settle();root.get_texture().get_image().save_png(out.path_join(label+".png"))
func frame_pose(clip:String,f:int,h:int,coat:="brown")->Dictionary:
	var axis:=Vector2.from_angle(h*TAU/8.)
	if Art.ACTION_ROWS.has(clip):return Art.action_pose(axis,clip,f,coat)
	if clip in ["Walk","Graze"]:return Art.unmounted_pose(axis,clip=="Walk",(float(f)+.1)/Art.WALK_FRAMES,(float(f)+.1)/2.4,coat)
	return Art.pose(axis,clip=="Run",(float(f)+.1)/Art.RUN_FRAMES,(float(f)+.1)/2.,coat)
func pixels(state:Dictionary,source:="texture")->Image:
	return state[source].get_image().get_region(Rect2i(state.get("fore_region",state.region) if source in ["foreground","fore_material"] else state.get("shadow_region",state.region) if source=="shadow_sheet" else state.region))
func audit_alpha(a:Image,b:Image)->bool:
	var aa:=a.get_data();var bb:=b.get_data()
	if aa.size()!=bb.size():return false
	for i in range(3,aa.size(),4):
		if aa[i]!=bb[i]:return false
	return true
func run()->void:
	out=OS.get_temp_dir().path_join("knight-horse-gear");DirAccess.make_dir_recursive_absolute(out)
	check(Gear._maps.is_empty() and Gear._shadows.is_empty(),"Unused horse gear atlases remain lazy")
	var full:={"caparison":"heraldic_caparison","armor":"horse_armor"};var appearance:={"horse_caparison_color":Color("575e41"),"crest":"keep"}
	var counts:={"Idle":4,"Run":12,"Graze":4,"Walk":8,"Paw":16,"Head shake":12,"Tail flick":10,"Raise":7}
	var total:=0;var valid:=true;var front_ok:=true;var changed:=true
	var hood_ok:=true;var hood_visible:=0;var eye_ok:=true;var muzzle_total:=0;var muzzle_uncovered:=0;var profile_ok:=true
	for clip:String in counts:
		for f in counts[clip]:
			for h in 8:
				var naked:=frame_pose(clip,f,h)
				var same:=Art.equipped_pose(naked,{},appearance)
				valid=valid and same==naked
				var gear:=Art.equipped_pose(naked,full,appearance)
				var color:=pixels(gear);var mat:=pixels(gear,"material");var shadow:=pixels(gear,"shadow_sheet")
				var baseline:=pixels(naked)
				valid=valid and gear.region==Rect2(0,0,88,76) and color.get_size()==Art.CELL and color.get_used_rect()==shadow.get_used_rect() and audit_alpha(color,mat) and audit_alpha(color,shadow)
				changed=changed and color.get_data()!=baseline.get_data() and color.get_used_rect().encloses(baseline.get_used_rect())
				if naked.tall_neck:
					var fore:=pixels(gear,"foreground");var fm:=pixels(gear,"fore_material")
					front_ok=front_ok and gear.rider==naked.rider and gear.stirrups==naked.stirrups and audit_alpha(fore,fm)
					var fdata:=fore.get_data();var cdata:=color.get_data()
					for i in range(0,fdata.size(),4):
						if fdata[i+3]==0:continue
						if fdata[i]!=cdata[i] or fdata[i+1]!=cdata[i+1] or fdata[i+2]!=cdata[i+2]:front_ok=false
				# Every actual native hood cell uses the same fabric material,
				# and its mounted near-head foreground owns exactly the hood
				# color. Test all gestures with lowered/turned skull geometry.
				var cloth:=Art.equipped_pose(naked,{"caparison":"horse_caparison"},appearance)
				var clothed:=pixels(cloth);var cloth_mat:=pixels(cloth,"material")
				var cloth_fore:Image=pixels(cloth,"foreground") if naked.tall_neck else null
				var old_mat:=pixels(naked,"material")
				var row:int=int(Gear.PAGE_OFFSETS[naked.page])+int(naked.region.position.y)/Art.CELL.y
				var uv:=Gear._map("cloth").get_region(Rect2i(Vector2i(h*Gear.CLOTH_CROP.size.x,row*Gear.CLOTH_CROP.size.y),Gear.CLOTH_CROP.size))
				var hood_count:=0;var eye_count:=0;var eye_free:=0
				var profile:PackedVector2Array=cloth.get("profile_hood",PackedVector2Array())
				for y in uv.get_height():
					for x in uv.get_width():
						var pixel:=uv.get_pixel(x,y);var at:=Vector2i(x,y)+Gear.CLOTH_CROP.position
						var original:=old_mat.get_pixelv(at);var code:=roundi(pixel.a*255.)-128
						var is_hood:=pixel.a>0. and (code&1)!=0
						if original==Color8(11,65,12):eye_count+=1;eye_free+=0 if is_hood else 1
						if original==Color8(7,68,10):muzzle_total+=1;muzzle_uncovered+=0 if is_hood else 1
						if not is_hood:continue
						hood_count+=1
						hood_ok=hood_ok and cloth_mat.get_pixelv(at)==Gear.FABRIC and clothed.get_pixelv(at).a>.99 and ((code&2)!=0)==(h in [1,2,3])
						if cloth_fore!=null:hood_ok=hood_ok and cloth_fore.get_pixelv(at)==clothed.get_pixelv(at)
						if h in [0,4]:profile_ok=profile_ok and profile.has(Vector2(at))
				if hood_count>0:hood_visible+=1
				if h in [0,4]:profile_ok=profile_ok and profile.size()==hood_count and cloth.profile_gear==1 and gear.profile_gear==3
				eye_ok=eye_ok and (eye_count==0 or eye_free>0)
				total+=1
	check(hood_ok and hood_visible>=583 and profile_ok,"Fitted head/neck hood follows all 584 poses, opaque fabric and actual foreground/profile ownership; only naturally occluded rear frame may be hidden")
	check(eye_ok and muzzle_total>1000 and float(muzzle_uncovered)/float(muzzle_total)>.90,"Every visible eye retains an aperture and the soft muzzle remains open across all animations")
	check(valid and changed and total==584,"584 combined native poses match exact material and silhouette coverage; naked untouched")
	check(front_ok,"Mounted active foreground pigment/material matches actual gear surface, original rider and stirrups")
	var alternatives:Dictionary={}
	for coat:String in Art.COATS:
		var success:=true
		for h in 8:
			var naked:=frame_pose("Idle",0,h,coat)
			var a:=Art.equipped_pose(naked,{"caparison":"horse_caparison"},appearance)
			var b:=Art.equipped_pose(naked,{"armor":"horse_armor"},appearance)
			success=success and audit_alpha(pixels(a),pixels(a,"material")) and audit_alpha(pixels(b),pixels(b,"material")) and audit_alpha(pixels(a),pixels(a,"shadow_sheet")) and audit_alpha(pixels(b),pixels(b,"shadow_sheet"))
			if h==0:alternatives[coat]=hash(pixels(a).get_data())
		check(success,coat+" cloth-only and armor-only use exact native registered coverage")
	check(alternatives.values().size()==5 and alternatives.values().all(func(v):return alternatives.values().count(v)==1),"All five coat variants remain distinct under cloth")
	var colors:Dictionary={}
	var naked:=frame_pose("Idle",0,0)
	for c:String in Gear.Natural.SWATCHES:
		var pose:=Art.equipped_pose(naked,{"caparison":"horse_caparison"},{"horse_caparison_color":Color(c)})
		colors[hash(pixels(pose).get_data())]=true
	check(colors.size()==8,"Eight natural cloth dyes give distinct registered caparisons")
	var crest_colors:Dictionary={}
	for crest:String in ["cross","keep","moon"]:
		var pose:=Art.equipped_pose(naked,{"caparison":"heraldic_caparison"},{"crest":crest})
		crest_colors[hash(pixels(pose).get_data())]=true
	check(crest_colors.size()==3,"Three different registered heraldic fabric fields are distinct")
	var patterns:Dictionary={};var pattern_ok:=true;var no_charge:=true
	for pattern in ["perpale","chequy","ih-pattern-per-chevron"]:
		var design={"version":2,"name":"Horse cloth audit "+pattern,"pattern":pattern,"charge":"","colors":{"field":"#aa3839","pattern":"#345f9a","third":"#527c35","charge":"#e9d8a0","outline":"#31231b"}}
		var uncharged:=Gear.Heraldry.register(CrestStudio.render_arms(design))
		design.charge="latin-cross"
		patterns[pattern]=Gear.Heraldry.register(CrestStudio.render_arms(design))
		var field:Image=Gear.Heraldry.design(uncharged).cape_field
		var i1:=Gear.icon_image("heraldic_caparison",Gear.DEFAULT_DYE,uncharged)
		var i2:=Gear.icon_image("heraldic_caparison",Gear.DEFAULT_DYE,patterns[pattern])
		no_charge=no_charge and i1.get_data()==i2.get_data()
		for h in 8:
			var state:=Art.equipped_pose(frame_pose("Idle",0,h),{"caparison":"heraldic_caparison"},{"crest":uncharged})
			var color:=pixels(state)
			var marked:=Art.equipped_pose(frame_pose("Idle",0,h),{"caparison":"heraldic_caparison"},{"crest":patterns[pattern]})
			no_charge=no_charge and color.get_data()==pixels(marked).get_data()
			var uv:=Gear._map("cloth").get_region(Rect2i(Vector2i(h*Gear.CLOTH_CROP.size.x,0),Gear.CLOTH_CROP.size))
			for y in uv.get_height():
				for x in uv.get_width():
					var p:=uv.get_pixel(x,y)
					if p.a<=0.:continue
					var ink:=field.get_pixel(clampi(floori(p.g*field.get_width()),0,field.get_width()-1),clampi(floori(p.b*field.get_height()),0,field.get_height()-1))
					var expected:=Color(clampf(ink.r*p.r*1.6,0.,1.),clampf(ink.g*p.r*1.6,0.,1.),clampf(ink.b*p.r*1.6,0.,1.))
					var actual:=color.get_pixelv(Vector2i(x,y)+Gear.CLOTH_CROP.position)
					pattern_ok=pattern_ok and absf(actual.r-expected.r)<.006 and absf(actual.g-expected.g)<.006 and absf(actual.b-expected.b)<.006
	check(pattern_ok,"Every per-pale, checker and chevron body/hood cloth texel samples the full correct crest field in eight headings")
	check(no_charge,"Charged and uncharged versions of the same field render byte-identical caparison and EQ icon; no charge is drawn")
	var icons:=Icons.new();icons.configure(appearance)
	var icon_hash:Dictionary={};var icon_ok:=true
	for item:String in Gear.ITEMS:
		var im:Image=icons.icon(item).get_image();icon_hash[hash(im.get_data())]=true
		icon_ok=icon_ok and im.get_size()==Vector2i(32,32) and im.get_used_rect().has_area()
		if DisplayServer.get_name()!="headless":im.save_png(out.path_join(item+"-icon.png"))
	check(icon_ok and icon_hash.size()==3,"Distinct 32px EQ icons for natural/heraldic caparison and steel barding")
	var start:=Time.get_ticks_usec()
	for i in 200:Art.equipped_pose(naked,full,appearance)
	print("Warm equipped pose cache mean us ",float(Time.get_ticks_usec()-start)/200.)
	change_scene_to_file("res://game_flow.tscn");await settle()
	current_scene.open_destination("expedition");await settle()
	var flow=current_scene;var demo=flow.active
	demo.store.directory="user://horse-gear-art-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await settle()
	demo.pause_stage();demo.checkpoint();var saved:Dictionary=demo.run.duplicate(true)
	demo._open_settings(true);var menu=flow.tuning;menu.open_studio();await settle()
	var studio=menu.studio;studio.set_process(false);studio._set_body_type("horse");studio.playing=false
	var cap:OptionButton=studio.find_child("HorseCaparison",true,false);var dye:OptionButton=studio.find_child("HorseCaparisonDye",true,false);var armor:CheckBox=studio.find_child("HorseBarding",true,false)
	check(cap!=null and cap.item_count==3 and dye.item_count==8 and armor!=null,"Actual Studio horse garment, natural dye and armor selectors")
	studio.coat_picker.select(2);studio.coat_picker.item_selected.emit(2)
	cap.select(1);cap.item_selected.emit(1);dye.select(4);dye.item_selected.emit(4);studio._process(0.);await capture("studio-plain")
	cap.select(2);cap.item_selected.emit(2);studio.horse_model.look.crest=patterns.perpale;studio._process(0.);await capture("studio-heraldic-field-hood")
	armor.button_pressed=true;studio._process(0.);await capture("studio-heraldic-armor")
	menu.open_studio_test();await settle();var area=menu.studio_test;area.set_physics_process(false);area.aim_valid=false;area.facing=Vector2.RIGHT
	area.advance_preview(.15,Vector2.RIGHT,false,false);await capture("test-running-heraldic-armor")
	area._trigger_pose_button("Paw");area.advance_preview(.3,Vector2.ZERO,false,false);await capture("test-paw-heraldic-armor")
	check(area.preview_model.look.caparison=="heraldic_caparison" and area.preview_model.look.armor=="horse_armor" and area.pose_clip=="Paw","Actual Test retains detached mounted-cloth/armor choices through gestures")
	menu.close_studio_test();check(demo.run==saved,"Studio gear experiments do not mutate saved character")
	menu.return_studio_game();await settle()
	demo.run.horse_owned=true;demo.run.horse_coat="grey";demo.run.minutes=720.
	# Actual inventory model comes from the same feature pass. This test
	# uses its persisted slots directly, not a mocked render selection.
	demo.inventory.horse_gear.assign({"caparison":"heraldic_caparison","armor":"horse_armor"});demo.inventory.appearance.crest=patterns.chequy
	var encounter={"seed":42,"terrain":"plains","approach":Vector2.RIGHT,"wildlife_pool_v2":true,"state":Land.state(),"return_position":Vector2(640,320),"return_zoom":1}
	demo._enter_wilderness(encounter,"entry");await settle();var stage=demo.stage;stage.set_physics_process(false);stage.set_process(false)
	stage.settings.distance=16.;stage.zoom_distance=-1.;stage._set_distance(1.);stage.mouse_in_window=false
	stage.inventory.horse_gear.armor=""
	check(stage.horse_pose().shadow_sheet==Gear._shadow("cloth") and not stage.horse_pose().get("profile_hood",PackedVector2Array()).is_empty(),"Actual mounted arena reads equipped patterned head hood and its registered shadow")
	stage._process(0.);stage.painting.queue_redraw();await capture("arena-mounted-heraldic-field-hood")
	stage.inventory.horse_gear.armor="horse_armor"
	check(stage.horse_pose().shadow_sheet==Gear._shadow("both"),"Actual mounted arena reads equipped armor and registered shadow")
	stage._process(0.);stage.painting.queue_redraw();await capture("arena-mounted-heraldic-barding")
	stage.player=stage._safe_mount_entry(stage.player);stage.horse_drive.stop();check(stage.toggle_mount(),"Actual dismount with barding")
	stage.parked_graze_delay=0.;stage.parked_idle.begin("Paw",false);stage.parked_idle.advance(.3,false,false)
	stage.player=stage.parked_position+Vector2(0,62);stage._process(0.);stage.painting.queue_redraw();await capture("arena-parked-heraldic-barding")
	check(stage.parked_pose().shadow_sheet==Gear._shadow("both") and stage.parked_pose().action=="Paw","Actual parked horse retains coverings and gesture-specific shadow")
	if DisplayServer.get_name()!="headless":check(stage.painting.outdoor_shadow_records.any(func(r):return str(r.key).contains(str(Gear._shadow("both").get_instance_id()))),"Real renderer submits equipped native solar silhouette")
	demo._open_surface("town",Vector2(650,520));await settle()
	var town=demo.stage;town.set_process(false);town.facing=Vector2.RIGHT;town.queue_redraw();await capture("town-mounted-checkered-barding")
	check(town.uses_horse() and Art.inventory_pose(frame_pose("Idle",0,0),town.inventory).shadow_sheet==Gear._shadow("both"),"Actual settlement mounts the same equipped coat and barding")
	print("Horse gear art audit: ",checks," checks, ",failures," failures")
	quit(failures)
