extends SceneTree

const Arms=preload("res://heraldry.gd")
const Studio=preload("res://heraldry_studio.gd")
const Gear=preload("res://equipment_data.gd")
const Rig=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const Cape=preload("res://cape_art.gd")
const Icons=preload("res://item_icons.gd")
const Store=preload("res://expedition/run_store.gd")
const Equipment=preload("res://equipment.gd")
var checks:=0
var failures:=0
var out:=""

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func _initialize()->void:
	run.call_deferred()

func copy_frame(sheet:Image,rig,column:int,row:int)->void:
	var rect:=Rect2i(rig.ANCHOR-Vector2i(23,43),Vector2i(46,49))
	sheet.blit_rect_mask(rig.pixels,rig.pixels,rect,Vector2i(column*46,row*49))

func matching_material(rig)->bool:
	var bounds:Rect2i=rig.pixels.get_used_rect().merge(rig.relief.get_used_rect())
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			if (rig.pixels.get_pixel(x,y).a>.5)!=(rig.relief.get_pixel(x,y).a>.5):return false
	return true

func cape_count(rig)->int:
	var count:=0
	var bounds:Rect2i=rig.relief.get_used_rect()
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var m:Color=rig.relief.get_pixel(x,y)
			if m.a>.5 and absf(m.b-Cape.FABRIC.b)<.0025 and absf(m.g-Cape.FABRIC.g)<.005:count+=1
	return count

func frame_audit()->void:
	var rig:=Rig.new()
	var female:=Female.new()
	var sheet:=Image.create_empty(8*46,8*49,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("24251e"))
	rig.look.merge({"tunic":true,"padding_layer":"gambeson","mail_layer":"mail","surcoat":true,"plain_surcoat":true,"cloth":Color("445667"),"crest":"cross","cape":"heraldic_cape"},true)
	for h in 8:
		for i in 4:
			var clip:String=["Idle","Walk","Across","Sit"][i]
			var frame:int=[0,2,6,0][i]
			check(rig.render(clip,frame,h),"Eight-direction cape frame generated "+clip+str(h))
			check(matching_material(rig) and cape_count(rig)>12,"Native cape pigment and material coverage "+clip+str(h))
			copy_frame(sheet,rig,h,i)
		female.look.merge({"cape":"cape","cape_color":Color("575e41"),"cloth":Color("7a3731")},true)
		for i in 4:
			var clip:String=["Idle","Walk","Pray","Sit"][i]
			var frame:int=[0,2,0,0][i]
			check(female.render(clip,frame,h) and matching_material(female) and cape_count(female)>8,"Female cape follows native dress joints "+clip+str(h))
			copy_frame(sheet,female,h,4+i)
	female.render("Sit",0,6)
	var heel_fabric:=0
	for y in range(Female.ANCHOR.y,Female.ANCHOR.y+5):
		for x in range(Female.ANCHOR.x-8,Female.ANCHOR.x+9):
			var m:Color=female.relief.get_pixel(x,y)
			if m.a>.5 and absf(m.b-Cape.FABRIC.b)<.0025 and absf(m.g-Cape.FABRIC.g)<.005:heel_fabric+=1
	check(heel_fabric>=4 and female.pixels.get_used_rect().end.y<=Female.ANCHOR.y+6,"Rear seated cape pools at the heel plane rather than shrinking to a cowl")
	# Plain color dyes native, not resampling. A heraldic cape really has a
	# new back image when the house changes; a plain cape ignores the crest.
	var unique:Dictionary={}
	var art:=Icons.new()
	for dye in Rig.BASIC_SWATCHES.cape_color:
		art.configure({"cape_color":Color(dye),"crest":"cross"})
		var icon:Texture2D=art.icon("cape")
		check(icon.get_size()==Vector2(32,32) and icon.get_image().get_used_rect().size.y>=25,"Native plain icon "+dye)
		unique[hash(icon.get_image().get_data())]=true
	check(unique.size()==8,"Eight distinct natural cape colors")
	art.configure({"crest":"cross"})
	var a:=art.icon("heraldic_cape").get_image().get_data()
	art.configure({"crest":"moon"})
	check(a!=art.icon("heraldic_cape").get_image().get_data(),"Heraldic cape icon tracks actual crest")
	rig.look.surcoat=false
	rig.look.cape="heraldic_cape"
	rig.render("Idle",0,6)
	var back:=rig.pixels.get_data()
	rig.look.crest="moon"
	rig.render("Idle",0,6)
	check(back!=rig.pixels.get_data(),"Heraldic cape back uses its own crest reduction")
	rig.look.cape="cape"
	rig.render("Walk",0,6)
	var idle_mask:PackedByteArray=rig.relief.get_data()
	rig.render("Walk",2,6)
	check(idle_mask!=rig.relief.get_data(),"Walking cape shape follows the gait")
	if not out.is_empty():
		sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
		sheet.save_png(out.path_join("native-turnarounds.png"))
		var icons:=Image.create_empty(32*11,32,false,Image.FORMAT_RGBA8)
		for i in Rig.BASIC_SWATCHES.cape_color.size():
			art.configure({"cape_color":Color(Rig.BASIC_SWATCHES.cape_color[i])})
			icons.blit_rect(art.icon("cape").get_image(),Rect2i(0,0,32,32),Vector2i(i*32,0))
		for i in 3:
			art.configure({"crest":["cross","keep","moon"][i]})
			icons.blit_rect(art.icon("heraldic_cape").get_image(),Rect2i(0,0,32,32),Vector2i((8+i)*32,0))
		icons.resize(icons.get_width()*3,icons.get_height()*3,Image.INTERPOLATE_NEAREST)
		icons.save_png(out.path_join("cape-icons.png"))

func pattern(division:String,charge:="") -> String:
	return Arms.register(Studio.render_arms({"version":2,"name":"Cape test","pattern":division,"charge":charge,"colors":{"field":"#aa3839","pattern":"#345f9a","third":"#527c35","charge":"#e9d8a0","outline":"#31231b"}}))

func pattern_audit()->void:
	var ids:Array[String]=[]
	var rig:=Rig.new()
	rig.look.merge({"tunic":true,"cape":"heraldic_cape","surcoat":true,"right_arm":"sword","left_arm":"shield"},true)
	var contact:=Image.create_empty(8*46,4*49,false,Image.FORMAT_RGBA8)
	contact.fill(Color("24251e"))
	for division in ["perpale","perfess","chequy","ih-pattern-per-chevron"]:
		var id:=pattern(division)
		var record:=Arms.design(id)
		var field:Image=record.cape_field
		check(field.get_used_rect()==Rect2i(0,0,32,40),"Full opaque rectangular field "+division)
		check(record.cape.get_used_rect().size==Vector2i.ZERO,"No charge or shield-shaped field stamp "+division)
		var distinct:Dictionary={}
		for y in 40:
			for x in 32:distinct[field.get_pixel(x,y)]=true
		check(distinct.size()>=2,"Field retains actual distinct tinctures "+division)
		if division=="perpale":check(field.get_pixel(1,1)==field.get_pixel(1,39) and field.get_pixel(30,1)==field.get_pixel(30,39) and field.get_pixel(1,39)!=field.get_pixel(30,39),"Vertical split extends intact to hem")
		if division=="perfess":check(field.get_pixel(1,1)==field.get_pixel(30,1) and field.get_pixel(1,39)==field.get_pixel(30,39) and field.get_pixel(1,39)!=field.get_pixel(1,1),"Horizontal split extends intact to edges")
		var charged:=pattern(division,"latin-cross")
		ids.append(charged)
		check(record.cape_field.get_data()==Arms.design(charged).cape_field.get_data(),"Adding a charge cannot alter full field "+division)
		rig.look.crest=charged
		for h in 8:
			rig.render("Idle",0,h)
			check(matching_material(rig) and cape_count(rig)>12,"Patterned cape native material/occlusion "+division+str(h))
			copy_frame(contact,rig,h,ids.size()-1)
	# Compare visible cloth motion with the same base pose; horse gait cannot
	# be simply inherited from the rider's attack/idle animation frame.
	var wind_idle:=Cape.wind_level({"gait":0.})
	var wind_walk:=Cape.wind_level({"gait":.8,"walk":true})
	var wind_jump:=Cape.wind_level({"jump":true})
	var wind_ride:=Cape.wind_level({"mount_cape_frame":7},true)
	check(wind_idle<wind_walk and wind_walk<wind_jump and wind_jump<wind_ride,"Four increasing cape blowback levels")
	for h in 8:
		rig.render("Jump",0,h)
		check(cape_count(rig)>12 and matching_material(rig),"Air pose retains anchored cape "+str(h))
		rig.mounted_heading=h
		rig.mount_cape_frame=0
		rig.render("Idle",0,h)
		var still:=rig.pixels.get_data()
		rig.mount_cape_frame=7
		rig.render("Idle",0,h)
		check(still!=rig.pixels.get_data() and matching_material(rig) and cape_count(rig)>12,"Mounted idle and gallop cape differ "+str(h))
		rig.mounted_heading=-1
		rig.mount_cape_frame=-1
	if not out.is_empty():
		contact.resize(contact.get_width()*4,contact.get_height()*4,Image.INTERPOLATE_NEAREST)
		contact.save_png(out.path_join("pattern-turnarounds.png"))
func settle()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

func run()->void:
	if "--preview" in OS.get_cmdline_user_args():
		out=OS.get_environment("TEMP").path_join("knightgame-cape-proof")
		DirAccess.make_dir_recursive_absolute(out)
	var gear:=Gear.new()
	gear.gold=100
	gear.appearance.crest="cross"
	for id in ["tunic","gambeson","mail","surcoat","cape","heraldic_cape","cap","coif"]:
		check(gear.buy(id) and gear.owns(id),"Armorer stock "+id)
	for id in ["tunic","gambeson","mail","surcoat"]:check(gear.move(id,"body"),"Equip inner layer "+id)
	check(gear.move("cap","head") and gear.move("coif","head"),"Complete Head stack remains independently equippable")
	var protection:=gear.damage_multiplier()
	check(gear.move("cape","body") and gear.column_layers("body")==Gear.BODY_LAYERS,"Plain cape is sixth, outermost body layer")
	check(gear.damage_multiplier()==protection and not Gear.CONDITION_KIND.has("cape"),"Cape is decorative, no protective or wear stats")
	gear.appearance.cape_color=Color("575e41")
	check(gear.save_loadout(0),"Preset captures actual cape")
	check(gear.move("heraldic_cape","body") and gear.location("cape")=="backpack" and gear.body.cape=="heraldic_cape", "Heraldic replaces plain, keeps original physical item")
	check(gear.apply_loadout(0) and gear.body.cape=="cape","Quickloadout restores cape without creating copies")
	var saved:=Store.export_inventory(gear)
	var restored:=Gear.new()
	Store.restore_inventory(restored,saved)
	check(Store.export_inventory(restored)==saved,"Save roundtrip retains cape dye and item placement")
	var old:=saved.duplicate(true)
	old.body.erase("cape")
	old.loadouts[0].body.erase("cape")
	Store.restore_inventory(restored,old)
	check(restored.body.cape=="" and restored.loadouts[0].body.cape=="","Pre-cape saves and quickloadouts migrate safely")
	frame_audit()
	pattern_audit()
	var studio:=preload("res://sprite_studio.gd").new()
	root.add_child(studio)
	await settle()
	studio.layer_selectors.male_body.select_layer("cape","heraldic_cape")
	studio.layer_selectors.female_body.select_layer("cape","cape")
	check(studio.model.look.cape=="heraldic_cape" and studio.female_model.look.cape=="cape","Both Studio body dropdowns select cape")
	studio.layer_selectors.female_body.select_dye("cape_color",Color("d4c8ae"))
	check(studio.female_model.look.cape_color==Color("d4c8ae"),"Female natural dye selector changes cape")
	studio.queue_free()
	await settle()
	var eq:=Equipment.new()
	root.add_child(eq)
	await settle()
	eq.open(gear,false)
	await settle()
	var top:Control=eq.body_cells.cape
	var sixth:Control=eq.body_cells.under
	check(top.visible and sixth.visible and sixth.position.y-top.position.y==5*68,"Six Body squares touch; uniform 68 logical px")
	var low:float=sixth.get_global_rect().end.y
	var high:float=eq.gold_label.get_global_rect().position.y
	var access_top:float=eq.grid_cells.filter(func(cell):return cell.destination=="accessories" and cell.slot_index==0)[0].get_global_rect().position.y
	var lower_gap:float=access_top-eq.gold_label.get_global_rect().end.y
	check(low<high and lower_gap>0. and absf((high-low)-lower_gap)<=1.,"Gold heading centered between sixth Body square and Accessories")
	var action:=InputEventMouseButton.new()
	action.button_index=MOUSE_BUTTON_RIGHT
	action.pressed=true
	action.position=top.get_global_rect().get_center()
	action.global_position=action.position
	root.push_input(action,true)
	action.pressed=false
	root.push_input(action,true)
	await create_timer(eq.RIGHT_ACTION_WINDOW+.05,true).timeout
	await settle()
	check(eq.cape_palette.visible and eq.cape_palette.get_child(0).get_child_count()==8,"Right-click cape shows eight natural swatches")
	var swatch:Control=eq.cape_palette.get_child(0).get_child(2)
	var dye_point:Vector2=swatch.get_global_transform_with_canvas()*(swatch.size*.5)
	var motion:=InputEventMouseMotion.new()
	motion.position=dye_point
	motion.global_position=dye_point
	root.push_input(motion,true)
	await process_frame
	for down in [true,false]:
		var dye_click:=InputEventMouseButton.new()
		dye_click.button_index=MOUSE_BUTTON_LEFT
		dye_click.pressed=down
		dye_click.position=dye_point
		dye_click.global_position=dye_click.position
		root.push_input(dye_click,true)
		await process_frame
	await settle()
	check(gear.appearance.cape_color==Color("d4c8ae") and not eq.cape_palette.visible,"Choose cape dye and rebuild actual paper doll")
	eq.pointer=Vector2(1160,40)
	eq.tooltip.hide()
	await settle()
	if DisplayServer.get_name()!="headless" and not out.is_empty():root.get_texture().get_image().save_png(out.path_join("equipment-six-layers.png"))
	eq.queue_free()
	await settle()
	if DisplayServer.get_name()!="headless":
		change_scene_to_file("res://abbey.tscn")
		await settle()
		var game=current_scene
		game.settings.global_light=.38
		game.settings.godmode=true
		game.enemies.clear()
		game.player=Vector2(918,328)
		game.mouse_in_window=false
		game.set_physics_process(false)
		game.phase=game.Phase.FIGHT
		game.inventory.body.assign(gear.body)
		game.inventory.body.left_arm="torch"
		game.inventory.body.cape="heraldic_cape"
		game.inventory.appearance={"crest":"cross","cloth":Color("445667"),"cape_color":Color("7a3731")}
		for h in [2,0,6,5]:
			game.mouse_in_window=false
			game.direction=Vector2.from_angle(h*TAU/8.)
			game._process(0.)
			await settle()
			check(game.painting.knight.look.cape=="heraldic_cape" and game.painting.knight.key.z==h and cape_count(game.painting.knight)>12,"Actual lit hero cape heading "+str(h))
			if not out.is_empty():root.get_texture().get_image().save_png(out.path_join("actual-dungeon-%d.png"%h))
		for division in ["perpale","perfess","chequy","ih-pattern-per-chevron"]:
			game.inventory.appearance.crest=pattern(division,"latin-cross")
			game.direction=Vector2.UP
			game._process(0.)
			await settle()
			check(game.painting.knight.look.crest==game.inventory.appearance.crest and cape_count(game.painting.knight)>12,"Actual full patterned dungeon cape "+division)
			if not out.is_empty():root.get_texture().get_image().save_png(out.path_join("actual-pattern-"+division+".png"))
	print("Cape audit: ",checks," checks, failures ",failures)
	quit(failures)
