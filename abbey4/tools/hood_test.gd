extends SceneTree
# Independent hood layer regression: catalog, actual drag receiver,
# save normalization, arbitrary dyes, all eight native headings and
# actual Godot frame captures (optional graphical --preview).
const Gear:=preload("res://equipment_data.gd")
const Rig:=preload("res://wardrobe.gd")
const Art:=preload("res://garment_art.gd")
const Icons:=preload("res://item_icons.gd")
const Store:=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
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
	var gear:=Gear.new()
	gear.gold=100
	gear.body.head=""
	gear.body.right_arm=""
	gear.body.left_arm=""
	gear.body.chest=""
	gear.body.under="tunic"
	check("hood_up" in Gear.registered_ids() and "hood_up" in Gear.SHOP_STOCK and Gear.ITEMS["hood_up"].slot=="hood","Single cowl registered")
	check("hood_down" not in Gear.registered_ids() and "hood_down" not in Gear.SHOP_STOCK and Gear.ITEMS["hood_down"].slot=="hood","Folded cowl is a state, not independent stock")
	check(gear.buy("hood_up") and not gear.buy("hood_down"),"Purchase one cowl")
	gear.add_to_backpack("cap")
	gear.add_to_backpack("coif")
	gear.add_to_backpack("helmet")
	gear.add_to_backpack("nasal")
	check(gear.move("hood_up","hood") and gear.body.hood=="hood_up","Raised hood equips into Hood")
	check(gear.move("cap","head") and gear.location("hood_up")=="backpack" and gear.body.hood=="cap","Cap replaces the shared base without loss")
	check(gear.move("hood_up","hood") and gear.location("cap")=="backpack","Raised cowl replaces cap in either direction")
	check(gear.move("coif","head") and gear.legal_loadout(),"Mail coif allowed beneath raised fabric hood")
	check(gear.move("helmet","head") and gear.legal_loadout(),"Bucket helmet allowed")
	check(gear.move("nasal","head") and gear.legal_loadout(),"Nasal helmet allowed")
	check(gear.toggle_cowl("hood_up") and gear.body.hood=="hood_down" and not gear.owns("hood_up"),"Folded hood toggles one physical item in place")
	check(gear.move("cap","head") and gear.location("hood_down")=="backpack","Cap replaces folded cowl")
	check(gear.toggle_cowl("hood_down") and gear.move("hood_up","hood") and gear.location("cap")=="backpack","Cowl toggles in backpack then replaces cap")
	check(gear.move("nasal","backpack") and gear.body.coif_layer=="coif" and gear.body.hood=="hood_up","Remove top helmet while preserving valid layered cowl and coif")
	gear.appearance.hood_color=Color("4e617b")
	var restored:=Gear.new()
	Store.restore_inventory(restored,Store.export_inventory(gear))
	check(restored.body.hood=="hood_up" and restored.body.coif_layer=="coif" and restored.body.head=="" and restored.appearance.hood_color==Color("4e617b"),"Raised hood, head armor and arbitrary dye serialize")
	var invalid:=Store.export_inventory(gear)
	invalid.body.head="cap"
	Store.restore_inventory(restored,invalid)
	check(restored.body.hood=="hood_up" and restored.body.head=="" and restored.owns("cap"),"Malformed cap+hood save safely stows cap")
	var old:=Store.export_inventory(gear)
	old.body.erase("hood")
	Store.restore_inventory(restored,old)
	check(restored.body.has("hood") and restored.body.hood=="","Old save adds empty Hood slot")
	var rig:=Rig.new()
	rig.equip(gear.body)
	rig.look.hood_color=Color("7d3540")
	check(gear.equip_studio(rig.look) and gear.appearance.hood_color==Color("7d3540") and gear.body.hood=="hood_up" and gear.body.coif_layer=="coif" and gear.body.head=="","Studio save carries hood and dye")
	rig.look.head="cap"
	check(not gear.equip_studio(rig.look) and gear.body.coif_layer=="coif" and gear.body.head=="","Studio rejects illegal combination intact")
	# The actual inventory UI accepts the hood cell and shows correct dye.
	var equipment:=preload("res://equipment.gd").new()
	root.add_child(equipment)
	equipment.open(gear,false,{"food":2,"fuel":1,"potion":1})
	await process_frame
	check(equipment.body_cells.has("hood") and equipment.body_cells["hood"].item_id=="hood_up","Actual Hood equipment cell")
	check(equipment.body_cells["coif_layer"].item_id=="coif" and equipment.body_cells["coif_layer"].visible,"Actual separate coif layer in Head column")
	check(equipment.body_cells["hood"].icon==equipment.item_art.icon("hood_up"),"Actual Hood slot uses dyed catalogue texture")
	equipment.close()
	equipment.queue_free()
	await process_frame
	var studio:=preload("res://sprite_studio.gd").new()
	studio.model.equip(gear.body)
	studio.model.look.merge(gear.appearance,true)
	root.add_child(studio)
	await process_frame
	var selector=studio.layer_selectors["male_head"]
	check(selector.values_for("hood")==["","hood_up","hood_down","cap"] and selector.current_value("hood")=="hood_up" and selector.current_value("coif_layer")=="coif","Actual Studio grouped base and coif choices and equipped selection")
	selector.select_layer("hood","cap")
	check(studio.model.look.hood=="cap" and studio.model.look.coif_layer=="coif","Studio cap replaces hood, preserves independent coif")
	selector.select_layer("hood","hood_down")
	check(studio.model.look.hood=="hood_down" and studio.model.look.coif_layer=="coif","Studio hood choice replaces cap, preserves independent coif")
	selector.select_layer("head","mitre")
	check(studio.model.look.head=="mitre" and studio.model.look.hood=="" and studio.model.look.coif_layer=="","Studio mitre choice excludes other head layers")
	check(studio.model.look.hood_color==gear.appearance.hood_color,"Studio displays active dye")
	studio.queue_free()
	await process_frame
	var icons:=Icons.new()
	var hashes:Dictionary={}
	for tint:Color in [Color("292824"),Color("625040"),Color("b8af97"),Color("4e617b")]:
		icons.configure({"hood_color":tint})
		check(icons.icon("hood_up")==icons.icon("hood_down"),"Both cowl states share the exact raised icon texture")
		for id in Gear.HOODS:
			var tex:=icons.icon(id)
			check(tex!=null and tex.get_size()==Vector2(32,32) and tex==icons.icon(id),id+" native dyed icon")
			var preview:=Art.hood_icon(tint,id=="hood_down")
			var h:=hash(preview.get_data())
			check(not hashes.has(h),id+" dye/shape different")
			hashes[h]=true
			var box:=preview.get_used_rect()
			check(box.position.x>0 and box.position.y>0 and box.end.x<32 and box.end.y<32,id+" unclipped icon")
	# Native continuous shape and helmet independence. No shield in this pass.
	gear.body.under="tunic"
	gear.body.right_arm=""
	gear.body.left_arm=""
	gear.body.head=""
	gear.body.coif_layer=""
	gear.body.chest=""
	var colors:=[Color("292824"),Color("625040"),Color("b8af97"),Color("4e617b")]
	var native:=Image.create_empty(8*50,8*62,false,Image.FORMAT_RGBA8)
	native.fill(Color("1d1b19"))
	for c in colors.size():
		for v in Gear.HOODS.size():
			var hood:String=Gear.HOODS[v]
			rig.look.hood_color=colors[c]
			gear.body.hood=hood
			rig.equip(gear.body)
			for heading in range(8):
				for pair in [["Idle",0],["Walk",3],["Guard",1],["Across",7],["Fall",3]]:
					rig.render(pair[0],pair[1],heading)
					var box:=rig.pixels.get_used_rect()
					var aligned:=true
					for y in range(box.position.y,box.end.y):
						for x in range(box.position.x,box.end.x):
							if (rig.pixels.get_pixel(x,y).a>0.)!=(rig.relief.get_pixel(x,y).a>0.): aligned=false
					check(aligned and box.position.x>0 and box.position.y>0 and box.end.x<144 and box.end.y<162,hood+" native directional material/clipping")
				rig.render("Idle",0,heading)
				var crop:=Rect2i(Vector2i(Rig.ANCHOR)-Vector2i(25,49),Vector2i(50,62))
				native.blit_rect_mask(rig.pixels,rig.pixels,crop,Vector2i(heading*50,(c*2+v)*62))
				if heading in [2,6]:
					var neck:=Vector2i(Rig.ANCHOR)+Vector2i(rig.j.neck.round())
					check(rig.pixels.get_pixelv(neck+Vector2i(0,-5)).a>0. if hood=="hood_up" else rig.pixels.get_pixelv(neck+Vector2i(0,-6)).a==0.,"Raised versus folded hood only covers head when raised")
					var chest:=Vector2i(Rig.ANCHOR)+Vector2i(rig.j.torso.round())
					check(rig.pixels.get_pixelv(chest+Vector2i(-5,1)).a>0. and rig.pixels.get_pixelv(chest+Vector2i(5,1)).a>0.,"Continuous broad shoulder cape")
	# Both coif and helmets retain their visible identity in the face window.
	rig.look.hood_color=Color("625040")
	for helmet in ["coif","nasal","helmet","reinforced_helm","mitre"]:
		for heading in range(8):
			gear.body.head=helmet if helmet!="coif" else ""
			gear.body.coif_layer="coif" if helmet=="coif" else ""
			gear.body.hood=""
			rig.equip(gear.body)
			rig.render("Idle",0,heading)
			var before:=rig.pixels.duplicate() as Image
			gear.body.hood="hood_up"
			rig.equip(gear.body)
			rig.render("Idle",0,heading)
			var n:=Vector2i(Rig.ANCHOR)+Vector2i(rig.j.neck.round())
			var equal:=true
			for y in range(-9,4):
				for x in range(-6,7):
					var p:=n+Vector2i(x,y)
					if before.get_pixelv(p)!=rig.pixels.get_pixelv(p): equal=false
			check(equal,helmet+" fully hides hood shell in heading "+str(heading))
			check(rig.look.hood=="hood_up","Layered "+helmet+" and hood remain selected")
	var out:=OS.get_environment("TEMP").path_join("knightgame-hoods")
	if "--preview" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(out)
		native.resize(native.get_width()*3,native.get_height()*3,Image.INTERPOLATE_NEAREST)
		native.save_png(out.path_join("native-hood-poses.png"))
	if DisplayServer.get_name()!="headless":
		change_scene_to_file("res://abbey.tscn")
		await process_frame
		await process_frame
		var game=current_scene
		game.set_process(false)
		game.set_physics_process(false)
		game.settings.global_light=.6
		game.settings.distance=16.
		game.zoom_distance=-1.
		game._set_distance(1.)
		game.settings.brightness=1.
		game.settings.godmode=true
		game.mouse_in_window=false
		game.phase=game.Phase.FIGHT
		game.enemies.clear()
		game.inventory.body.head=""
		game.inventory.body.chest=""
		game.inventory.body.outer=""
		game.inventory.body.right_arm=""
		game.inventory.body.left_arm="torch"
		game.inventory.body.under="tunic"
		game.inventory.set_condition("torch",1.)
		game.player=Vector2(842,328)
		game.direction=Vector2.DOWN
		game.clock=.6
		var native_size:=Vector2i(76,84)
		var proof:=Image.create_empty(native_size.x*3,native_size.y*2,false,Image.FORMAT_RGBA8)
		var cases:=[["hood_up","",Color("292824")],["hood_up","coif",Color("625040")],["hood_up","helmet",Color("b8af97")],["hood_down","",Color("292824")],["hood_down","coif",Color("625040")],["hood_down","nasal",Color("4e617b")]]
		for i in cases.size():
			var spec:Array=cases[i]
			game.inventory.body.hood=spec[0]
			game.inventory.body.head=spec[1] if spec[1]!="coif" else ""
			game.inventory.body.coif_layer="coif" if spec[1]=="coif" else ""
			game.inventory.appearance.hood_color=spec[2]
			await settle(game)
			check(game.painting.knight.look.hood==spec[0] and (game.painting.knight.look.head==spec[1] or game.painting.knight.look.get("coif_layer","")==spec[1]) and game.painting.knight.look.hood_color==spec[2],"Actual Abbey4 hood layering case "+str(i))
			if "--preview" in OS.get_cmdline_user_args():
				root.get_texture().get_image().save_png(out.path_join("hood-case-%d-game.png"%i))
				var foot:=Vector2i(((game.player+game.painting.position)*.5).round())
				var rect:=Rect2i(foot-Vector2i(38,60),native_size)
				var lit:Image=game.lit.get_texture().get_image()
				if Rect2i(Vector2i.ZERO,lit.get_size()).encloses(rect):
					proof.blit_rect(lit,rect,Vector2i(i%3*native_size.x,i/3*native_size.y))
		if "--preview" in OS.get_cmdline_user_args():
			proof.resize(proof.get_width()*4,proof.get_height()*4,Image.INTERPOLATE_NEAREST)
			proof.save_png(out.path_join("actual-hood-layering.png"))
			game.inventory.body.hood="hood_up"
			game.inventory.body.head=""
			game.inventory.body.coif_layer="coif"
			game.inventory.appearance.hood_color=Color("625040")
			game.inventory.add_to_backpack("hood_down")
			var panel:=preload("res://equipment.gd").new()
			root.add_child(panel)
			panel.open(game.inventory,false,{"food":2,"fuel":1,"potion":1})
			await process_frame
			await RenderingServer.frame_post_draw
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("actual-hood-equipment.png"))
			panel.close()
			panel.queue_free()
	print("Independent hood audit: ",checks," checks, failures ",failures)
	quit(failures)
