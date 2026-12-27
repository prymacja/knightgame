extends SceneTree

const Art=preload("res://bascinet_art.gd")
const Gear=preload("res://equipment_data.gd")
const Rig=preload("res://wardrobe.gd")
const Elder=preload("res://elderly_studio_rig.gd")
const Arms=preload("res://heraldry.gd")
const Icons=preload("res://item_icons.gd")
const Shops=preload("res://expedition/town_shop_catalog.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
var folder:=OS.get_temp_dir().path_join("knightgame-bascinet")
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames()->void:
	for i in 3:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func shot(name:String)->void:
	if DisplayServer.get_name()!="headless":
		await frames()
		check(root.get_texture().get_image().save_png(folder.path_join(name+".png"))==OK,"Actual frame "+name)
func alpha_equal(a:Image,b:Image)->bool:
	if a.get_used_rect()!=b.get_used_rect():return false
	var bounds:=a.get_used_rect()
	if not bounds.has_area() or bounds.position.x<1 or bounds.position.y<1 or bounds.end.x>=a.get_width() or bounds.end.y>=a.get_height():return false
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var alpha:=a.get_pixel(x,y).a
			if alpha!=b.get_pixel(x,y).a or (alpha!=0. and alpha!=1.):return false
	return true

func click(c:Control,which:=MOUSE_BUTTON_LEFT,shift:=false)->void:
	var at:Vector2=c.get_global_transform_with_canvas()*(c.size*.5)
	var m:=InputEventMouseMotion.new();m.position=at;m.global_position=at;root.push_input(m,true)
	for held in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=at;e.global_position=at;e.button_index=which;e.pressed=held;e.shift_pressed=shift
		root.push_input(e,true)

func native_finishes()->void:
	var contact:=Image.create_empty(8*44,8*57,false,Image.FORMAT_RGBA8)
	contact.fill(Color("282922"))
	var r:=Rig.new()
	r.look.merge({"tunic":true,"coif_layer":"coif","chest":"chestplate","right_arm":"","left_arm":"","crest":"cross"},true)
	var elder:=Elder.new()
	elder.look.crest="cross"
	for i:int in Art.IDS.size():
		var id:String=Art.IDS[i]
		var swatches:=Gear.Dyes.choices(id)
		check(swatches.map(func(d):return str(d.value.to_html(false)))==Rig.BASIC_SWATCHES.steel,"Exact shared plate finish swatches "+id)
		var icons:=Icons.new();icons.configure({"crest":"cross"})
		var standard_icon:=Art.icon_image(id,"cross")
		var icon_colors:Dictionary={}
		for f:int in swatches.size():
			var finish:Color=swatches[f].value
			var icon:=icons.icon_variant(id,finish).get_image()
			icon_colors[icon.get_data()]=true
			var plume_same:=true
			if id=="plumed_bascinet":
				for y in range(10):
					for x in 32:
						if icon.get_pixel(x,y)!=standard_icon.get_pixel(x,y):plume_same=false
			check(alpha_equal(icon,standard_icon) and plume_same and icon.get_data()==Art.icon_image(id,"cross",finish).get_data(),"Physical icon and plume retained "+str([id,f]))
			for h in 8:
				var fore:=Vector2.from_angle(h*TAU/8.)
				var old:=Image.create_empty(40,40,false,Image.FORMAT_RGBA8)
				var om:Image=old.duplicate();var ink:Image=old.duplicate();var im:Image=old.duplicate()
				Art.paint(old,om,Vector2i(16,24),Vector2.ZERO,fore,id,"cross")
				Art.paint(ink,im,Vector2i(16,24),Vector2.ZERO,fore,id,"cross",false,false,finish)
				var exact:=true
				for y in 40:
					for x in 40:
						var c:=old.get_pixel(x,y)
						var material:=om.get_pixel(x,y)
						var expected:=Art.finish_color(c,finish) if c.a>0. and material.to_rgba32()!=Art.FEATHER.to_rgba32() else c
						var actual:=ink.get_pixel(x,y)
						# Quantization of the old source is exact eight-bit,
						# allowing only the final one-cell channel rounding.
						if absf(expected.r-actual.r)>1.1/255. or absf(expected.g-actual.g)>1.1/255. or absf(expected.b-actual.b)>1.1/255. or expected.a!=actual.a:exact=false
				check(alpha_equal(old,ink) and om.get_data()==im.get_data() and exact and ((old.get_data()==ink.get_data())==(finish==Art.DEFAULT_FINISH)),"Exact metal-only native pigment/raster/material "+str([id,f,h]))
				r.look.head=id;r.look.steel=finish;r.look.bascinet_finish=finish
				r.render("Idle",0,h)
				check(alpha_equal(r.pixels,r.relief),"Matched plate and helmet native rig "+str([id,f,h]))
				var rect:=Rect2i(Rig.ANCHOR-Vector2i(22,51),Vector2i(44,57))
				contact.blit_rect_mask(r.pixels,r.pixels,rect,Vector2i(h*44,(i*4+f)*57))
				elder.look.head=id;elder.look.bascinet_finish=finish
				elder.render("Idle",0,h)
				check(alpha_equal(elder.pixels,elder.relief),"Elder metal variant native grid "+str([id,f,h]))
		check(icon_colors.size()==swatches.size(),"All inventory finishes differ "+id)
		# Switching global look fallback to a saved independent finish
		# invalidates the wardrobe and does not tint the remaining body.
		icons.configure({"steel":Color("393c3f"),"crest":"cross"})
		check(icons.icon(id).get_image().get_data()==Art.icon_image(id,"cross",Color("393c3f")).get_data(),"Legacy global steel fallback "+id)
		icons.configure({"steel":Color("393c3f"),"crest":"cross","bascinet_finish":Color("c5c6c1")})
		check(icons.icon(id).get_image().get_data()==Art.icon_image(id,"cross",Color("c5c6c1")).get_data(),"Independent explicit metal cache "+id)
	contact.resize(contact.get_width()*3,contact.get_height()*3,Image.INTERPOLATE_NEAREST)
	check(contact.save_png(folder.path_join("finish-turnaround.png"))==OK,"All eight directional metal finishes contact sheet")

func native()->void:
	var contact:=Image.create_empty(8*44,6*57,false,Image.FORMAT_RGBA8)
	contact.fill(Color("282922"))
	var r:=Rig.new()
	r.look.merge({"tunic":true,"head":"bascinet","hood":"hood_up","coif_layer":"coif","chest":"chestplate","right_arm":"sword","left_arm":"shield","crest":"cross"},true)
	var elder:=Elder.new()
	var plates:=[]
	for h in 8:
		var front:=Vector2.from_angle(h*TAU/8.)
		var plain:=Image.create_empty(40,40,false,Image.FORMAT_RGBA8)
		var pm:=Image.create_empty(40,40,false,Image.FORMAT_RGBA8)
		var red:=plain.duplicate();var rm:=plain.duplicate()
		var blue:=plain.duplicate();var bm:=plain.duplicate()
		var hidden:=plain.duplicate();var hm:=plain.duplicate()
		Art.paint(plain,pm,Vector2i(16,24),Vector2.ZERO,front,"bascinet","cross")
		Art.paint(red,rm,Vector2i(16,24),Vector2.ZERO,front,"plumed_bascinet","cross")
		Art.paint(blue,bm,Vector2i(16,24),Vector2.ZERO,front,"plumed_bascinet","moon")
		Art.paint(hidden,hm,Vector2i(16,24),Vector2.ZERO,front,"plumed_bascinet","cross",false,true)
		var changed:=0;var metal_identity:=true
		var slit:=0
		for y in 40:
			for x in 40:
				var p:=plain.get_pixel(x,y)
				if p.a>0.:
					if p.to_html()==Art.CAVITY.to_html():slit+=1
					if red.get_pixel(x,y)!=blue.get_pixel(x,y):metal_identity=false
				elif red.get_pixel(x,y)!=blue.get_pixel(x,y):changed+=1
		check(alpha_equal(plain,pm) and alpha_equal(red,rm) and alpha_equal(blue,bm) and alpha_equal(red,blue),"Eight-direction native alpha and material "+str(h))
		check(metal_identity and changed>=9 and red.get_used_rect().position.y<plain.get_used_rect().position.y-6,"Large plume changes only feather pigments "+str(h))
		check(hidden.get_data()==plain.get_data() and hm.get_data()==pm.get_data(),"Raised cloak hides plume without transparent metal gaps "+str(h))
		check(slit>0 if h in [0,1,2,3,4] else slit==0,"Visor apertures only on front, quarter and profile "+str(h))
		if h==0:check(plain.get_used_rect().end.x>=23,"Profile beak projects forward beyond skull")
		for i in 2:
			r.look.head=Art.IDS[i]
			for motion:Array in [["Idle",0],["Walk",3],["Jab",7],["Jump",0],["AirGuard",0],["AtEase",0],["Fall",7]]:
				r.render(motion[0],motion[1],h)
				check(alpha_equal(r.pixels,r.relief),"Paired unclipped live rig "+str([r.look.head,h,motion]))
			r.render("Idle",0,h)
			var rect:=Rect2i(Rig.ANCHOR-Vector2i(22,51),Vector2i(44,57))
			contact.blit_rect_mask(r.pixels,r.pixels,rect,Vector2i(h*44,i*57))
			elder.look.head=Art.IDS[i]
			elder.look.crest="moon"
			elder.look.coif_layer="coif"
			for motion:Array in [["Idle",0],["Walk",3],["Sit",0]]:
				elder.render(motion[0],motion[1],h)
				check(alpha_equal(elder.pixels,elder.relief),"Elder head and cane "+str([elder.look.head,h,motion]))
			elder.render("Idle",0,h)
			contact.blit_rect_mask(elder.pixels,elder.pixels,rect,Vector2i(h*44,(i+2)*57))
		r.look.head="plumed_bascinet"
		r.look.cape="cloak_up";r.render("Idle",0,h)
		check(alpha_equal(r.pixels,r.relief),"Actual raised cloak and closed visor "+str(h))
		contact.blit_rect_mask(r.pixels,r.pixels,Rect2i(Rig.ANCHOR-Vector2i(22,51),Vector2i(44,57)),Vector2i(h*44,4*57))
		r.look.cape=""
	for i in 2:
		var icon:=Art.icon_image(Art.IDS[i],"keep")
		contact.blit_rect_mask(icon,icon,Rect2i(Vector2i.ZERO,Vector2i(32,32)),Vector2i(i*44,5*57+10))
		check(icon.get_used_rect().size.x>=20 and icon.get_used_rect().size.y>=20,"Distinct independently native 32px item plate "+Art.IDS[i])
	contact.resize(contact.get_width()*3,contact.get_height()*3,Image.INTERPOLATE_NEAREST)
	check(contact.save_png(folder.path_join("native-turnaround.png"))==OK,"Native contact sheet")

func run()->void:
	DirAccess.make_dir_recursive_absolute(folder)
	# Exact primary tincture, not the charge or the larger field in a split.
	check(Art.plume_color("cross")==Arms.FIELDS.cross and Art.plume_color("moon")==Arms.FIELDS.moon and Art.plume_color("")==Art.DEFAULT_PLUME,"Built-in plume follows crest base with unmarked fallback")
	var source:=Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
	source.fill(Color("365f8c"))
	var project:={"version":2,"name":"Plume test","pattern":"perpale","charge":"","colors":{"field":"#9b3934","pattern":"#365f8c","charge":"#ded0a0","outline":"#362818"}}
	var crest:=Arms.register({"png":Marshalls.raw_to_base64(source.save_png_to_buffer()),"project":project})
	check(not crest.is_empty() and Art.plume_color(crest)==Arms._subdued(Color("9b3934")),"Custom patterned shield uses the explicit primary field, not the charge or visible PNG")
	var icons:=Icons.new()
	icons.configure({"crest":"cross"})
	var previous:=icons.icon("plumed_bascinet")
	var bare:=icons.icon("bascinet").get_image().get_data()
	icons.configure({"crest":"moon"})
	check(previous.get_image().get_data()!=icons.icon("plumed_bascinet").get_image().get_data() and bare==icons.icon("bascinet").get_image().get_data(),"Shared inventory icon cache follows crest identity and only plume color")
	for id:String in Art.IDS:
		var g:=Gear.new();g.gold=100
		check(Gear.spawnable_id(id) and id in Shops.stock("shop") and g.buy(id),"Real Armorer and spawner stock "+id)
		g.add_to_backpack("coif");g.add_to_backpack("hood_up");g.add_to_backpack("cloak_down")
		check(g.quick_equip("hood_up") and g.quick_equip("coif") and g.quick_equip(id) and g.body.head==id and g.legal_loadout(),"Legal raised cowl, coif and outer plate "+id)
		check(Gear.ITEMS[id].protection>.20 and g.damage_multiplier()<1.5-Gear.ITEMS.helmet.protection,"Real armored head protection "+id)
		g.body.chest="";g.body.coif_layer="";g.body.hood=""
		g.set_condition(id,.8,false);g.wear_armor(10.)
		check(g.condition_of(id)<.8 and Gear.armor_wear_cost(id,10.)<Gear.armor_wear_cost("helmet",10.),"Bascinet actually consumes normalized durability "+id)
		var restored:=Gear.new();Store.restore_inventory(restored,Store.export_inventory(g))
		check(restored.body.head==id and is_equal_approx(g.condition_of(id),restored.condition_of(id)),"Independent physical save ID and wear "+id)
	native()
	native_finishes()
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://bascinet-test-"+str(Time.get_ticks_usec());demo.seed_text="42"
	demo._start_run();await frames()
	var gear=demo.inventory
	gear.appearance.crest="cross"
	demo.pause_stage();demo._open_settings(true)
	var tuning=flow.tuning
	tuning.open_item_spawner();await frames()
	for id:String in Art.IDS:
		var button:Button=tuning.spawn_cells[id]
		check(button.icon!=null and button.icon.get_size()==Vector2(32,32) and not button.disabled,"Actual visual spawner button "+id)
		button.pressed.emit();await frames()
		check(gear.owns(id),"Actual spawn button grants "+id)
		button.get_parent().get_parent().ensure_control_visible(button);await frames()
		var swatches:=Gear.Dyes.choices(id)
		var original_count:int=gear.gear_copy_count(id)
		for f:int in swatches.size():
			click(button,MOUSE_BUTTON_RIGHT);await frames()
			check(tuning.spawn_dye_panel.visible and tuning.spawn_dye_id==id and tuning.spawn_dye_grid.get_child_count()==4,"Actual four finish swatches "+str([id,f]))
			click(tuning.spawn_dye_grid.get_child(f));await frames()
			check(tuning.spawn_dye_value==swatches[f].value,"Actual finish selection "+str([id,f]))
			if f==3:await shot("spawner-"+id)
			click(tuning.spawn_dye_add);await frames()
			check(not tuning.spawn_dye_panel.visible and gear.gear_copy_count(id)==original_count+f+1,"Actual grant one physical finish "+str([id,f]))
			var copies:Array=gear.gear_reserves.keys().filter(func(alias):return Gear.catalog_id(alias)==id and gear.item_color(alias)==swatches[f].value)
			check(not copies.is_empty(),"Spawner preserves chosen metal independently "+str([id,f]))
	tuning.hide();demo.resume_stage()
	var event:=InputEventKey.new();event.physical_keycode=KEY_E;event.pressed=true;root.push_input(event,true);await frames()
	event=event.duplicate();event.pressed=false;root.push_input(event,true);await frames()
	var eq=flow.equipment
	check(eq.visible,"Actual EQ opens")
	check(gear.quick_equip("plumed_bascinet"),"Actual equipment change")
	await frames()
	check(eq.body_cells.head.item_id=="plumed_bascinet" and eq.body_cells.head.icon!=null,"EQ shows plumed physical icon")
	var old_steel:Variant=gear.appearance.get("steel",Art.DEFAULT_FINISH)
	click(eq.body_cells.head,MOUSE_BUTTON_RIGHT,true);await frames()
	check(eq.cape_palette.visible and eq.cape_palette.get_child(0).get_child_count()==4,"Actual EQ exposes four plate-style finishes without unequipping")
	if eq.cape_palette.visible:
		click(eq.cape_palette.get_child(0).get_child(3));await frames()
	check(gear.body.head=="plumed_bascinet" and gear.item_color("plumed_bascinet")==Color("393c3f") and gear.appearance.get("steel",Art.DEFAULT_FINISH)==old_steel,"EQ dark finish does not recolor the plate or remove helmet")
	check(demo.run.inventory.item_colors.get("plumed_bascinet")==Color("393c3f"),"EQ physical finish transaction checkpoints independently")
	await shot("equipment")
	event=InputEventKey.new();event.physical_keycode=KEY_E;event.pressed=true;root.push_input(event,true);await frames()
	event=event.duplicate();event.pressed=false;root.push_input(event,true);await frames()
	demo.pause_stage();demo._open_settings(true);tuning.open_studio();await frames()
	var studio=tuning.studio
	for body_type:String in ["male","skeleton","bandit","angel","elderly"]:
		studio._set_body_type(body_type);await frames()
		var selector=studio.layer_selectors["elderly_head" if body_type=="elderly" else "male_head"]
		check(Art.IDS.all(func(id):return selector.values_for("head").count(id)==1),"Studio exposes both helmet IDs once: "+body_type)
		selector.select_layer("head","plumed_bascinet")
		var active=studio.active_preview_model()
		check(active.look.head=="plumed_bascinet","Studio selection uses real art: "+body_type)
		check(selector.dyers.bascinet_finish.get_parent().visible and selector.quick_dyers.bascinet_finish.visible,"Studio metal finish controls "+body_type)
		selector.select_dye("bascinet_finish",Color("c5c6c1"))
		check(active.look.bascinet_finish==Color("c5c6c1"),"Studio independently selects polished finish "+body_type)
		if body_type=="male":
			studio.playing=false;studio.turning=false
			studio.heading=0;studio.direction.select(0);studio._process(0.)
			await shot("studio-profile")
			studio.heading=2;studio.direction.select(2);studio._process(0.)
			await shot("studio-south")
			tuning.open_studio_test();await frames()
			check(is_instance_valid(tuning.studio_test) and tuning.studio_test.preview_model.look.head=="plumed_bascinet" and tuning.studio_test.preview_model.look.bascinet_finish==Color("c5c6c1"),"Detached Test retains selected plumed helmet and finish")
			await shot("studio-test")
			tuning.close_studio_test();await frames()
	check(gear.body.head=="plumed_bascinet" and gear.item_color("plumed_bascinet")==Color("393c3f"),"Studio preserves active run equipment and finish")
	tuning.close_studio();tuning.hide();demo.resume_stage();await frames()
	demo._enter_floor(0);await frames()
	var deadline:=Time.get_ticks_msec()+40000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	var stage=demo.stage
	stage.set_physics_process(false);stage.set_process(false);stage.enemies.clear()
	gear.add_to_backpack("torch");gear.move("torch","left_arm");gear.set_condition("torch",1.)
	stage.player=stage.plan.entry+Vector2.DOWN*60.
	stage.settings.distance=16.
	stage.zoom_distance=-1.
	stage._set_distance(1.)
	for direction:Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		stage.direction=direction
		stage._process(0.)
		await frames()
		check(stage.painting.knight.look.head=="plumed_bascinet" and stage.painting.knight.look.bascinet_finish==Color("393c3f"),"Actual floor equipped renderer "+str(direction))
		await shot("dungeon-"+str(direction).replace(" ",""))
	print("Bascinet audit: ",checks," checks, failures ",failures)
	quit(failures)
