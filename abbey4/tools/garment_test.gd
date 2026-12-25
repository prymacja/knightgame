extends SceneTree

const Gear=preload("res://equipment_data.gd")
const Rig=preload("res://wardrobe.gd")
const Arts=preload("res://garment_art.gd")
const Icons=preload("res://item_icons.gd")
const Store=preload("res://expedition/run_store.gd")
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

func mitre_projection()->void:
	# Two foreshortened posterior bands must follow the rearward neck
	# plane instead of hanging from the two screen-side cap edges.
	var center:=Vector2i(16,16)
	for heading in range(8):
		var fore:=Vector2.from_angle(heading*TAU/8.)
		var ink:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
		var relief:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
		Arts.headcover(ink,relief,center,{"neck":Vector2.ZERO,"fore":fore},"mitre")
		var aligned:=true
		for y in range(32):
			for x in range(32):
				aligned=aligned and ink.get_pixel(x,y).a==relief.get_pixel(x,y).a
		check(aligned,"Mitre native pigment/material registration in heading %d"%heading)
		if heading in [5,7]:
			var back:=int(-signf(fore.x))
			check(ink.get_pixelv(center+Vector2i(back*2,7)).a==1. and ink.get_pixelv(center+Vector2i(back*3,7)).a==1. and ink.get_pixelv(center+Vector2i(-back*2,7)).a==0.,"Near lappet falls along posterior shoulder, not the front, heading %d"%heading)
			check(ink.get_pixelv(center+Vector2i(0,6)).a==1. and ink.get_pixelv(center+Vector2i(0,7)).a==0.,"Far lappet foreshortens independently, heading %d"%heading)
			var old:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
			var old_mat:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
			Arts.headcover(old,old_mat,center,{"neck":Vector2.ZERO,"fore":fore,"shoulder":Vector2(back*3,6)},"mitre")
			check(old.get_pixelv(center+Vector2i(back*4,9)).a==1. and old.get_pixelv(center+Vector2i(back*5,9)).a==1.,"Elder lappet follows stooped shoulder and then falls down the back, heading %d"%heading)
		elif heading==6:
			check(ink.get_pixelv(center+Vector2i(-2,7)).a==1. and ink.get_pixelv(center+Vector2i(2,7)).a==1.,"Pure north keeps both vertical lappets")
		else:
			check(ink.get_used_rect().end.y<=center.y,"Existing frontal and profile cap retained, heading %d"%heading)

func bishop_alb_sides()->void:
	var center:=Vector2i(16,12)
	for heading in range(8):
		var fore:=Vector2.from_angle(heading*TAU/8.)
		var ink:=Image.create_empty(40,40,false,Image.FORMAT_RGBA8)
		var relief:=Image.create_empty(40,40,false,Image.FORMAT_RGBA8)
		Arts.body(ink,relief,center,{"torso":Vector2.ZERO,"fore":fore},"bishop_vestments")
		var w:=Arts.width_at("bishop_vestments",8,absf(fore.x)>.95)+1
		var left:=center+Vector2i(-w,4)
		var right:=center+Vector2i(w,4)
		check(ink.get_pixelv(left).to_html()==Arts.ALB.to_html() and ink.get_pixelv(right).to_html()==Arts.ALB_SHADOW.to_html() and relief.get_pixelv(left).a==1. and relief.get_pixelv(right).a==1.,"Bishop alb widens both waist edges by one native texel in heading %d"%heading)
		var shoulder_w:=Arts.width_at("bishop_vestments",2,absf(fore.x)>.95)
		check(ink.get_pixelv(center+Vector2i(-shoulder_w-1,-2)).a==0. and ink.get_pixelv(center+Vector2i(shoulder_w+1,-2)).a==0.,"Bishop does not widen shoulder cut in heading %d"%heading)

func run()->void:
	mitre_projection()
	bishop_alb_sides()
	var inventory:=Gear.new()
	inventory.gold=100
	inventory.body.head=""
	inventory.body.chest=""
	inventory.body.left_arm=""
	inventory.body.right_arm=""
	var icons:=Icons.new()
	var hashes:Dictionary={}
	var poses:Dictionary={}
	var rig:=Rig.new()
	var sheet:=Image.create_empty(8*50,Gear.GARMENTS.size()*62,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("1d1b19"))
	for i in Gear.GARMENTS.size():
		var id:String=Gear.GARMENTS[i]
		check(id in Gear.registered_ids() and id in Gear.SHOP_STOCK and Gear.ITEMS[id].slot=="under",id+" registered clothing")
		check(inventory.buy(id) and inventory.move(id,"under"),id+" shop purchase and equip")
		var icon:=icons.icon(id)
		check(icon!=null and icon.get_size()==Vector2(32,32) and icon==icons.icon(id),id+" actual EQ icon dimensions/cache")
		var raw:=Arts.icon_image(id)
		var bounds:=raw.get_used_rect()
		check(bounds.position.x>=1 and bounds.position.y>=1 and bounds.end.x<=31 and bounds.end.y<=31 and bounds.size.x>18 and bounds.size.y>20,id+" unscaled icon and transparent border")
		var native:=Arts.TUNIC_ATLAS.get_image().get_region(Arts.TUNIC_CELL)
		var exact_alpha:=true
		for y in 32:
			for x in 32:
				if raw.get_pixel(x,y).a!=native.get_pixel(x,y).a and not (id=="fine_tunic" and y==28 and x in [11,21] and raw.get_pixel(x,y).a==1.): exact_alpha=false
		check(exact_alpha,id+" native tunic item silhouette (Fine hem extends one texel each end)")
		var digest:=hash(raw.get_data())
		check(not hashes.has(digest),id+" distinct artwork")
		hashes[digest]=true
		rig.equip(inventory.body)
		check(rig.look.tunic and rig.look.garment==id,id+" attached to player look")
		var restored:=Gear.new()
		Store.restore_inventory(restored,Store.export_inventory(inventory))
		check(restored.body.under==id,id+" actual run serialization")
		check(restored.equip_studio(rig.look) and restored.body.under==id,id+" studio save retains garment instead of generic tunic")
		for heading in range(8):
			for pair in [["Idle",0],["Walk",3],["Guard",1],["Across",7],["Fall",3]]:
				rig.render(pair[0],pair[1],heading)
				var rect:=rig.pixels.get_used_rect()
				check(rect.has_area() and rect.position.x>=1 and rect.position.y>=1 and rect.end.x<144 and rect.end.y<162,id+" "+pair[0]+" "+str(heading)+" no clipping")
				var matching:=true
				for y in range(rect.position.y,rect.end.y):
					for x in range(rect.position.x,rect.end.x):
						if (rig.pixels.get_pixel(x,y).a>0.)!=(rig.relief.get_pixel(x,y).a>0.): matching=false
				check(matching,id+" "+pair[0]+" "+str(heading)+" pigment and material coverage aligned")
			rig.render("Idle",0,heading)
			if heading in [2,6]:
				var shoulder_ok:=true
				for shoulder:Vector2 in [rig.j.hand,rig.j.off]:
					for step in range(1,5):
						var p:=Vector2i(Rig.ANCHOR)+Vector2i(shoulder.lerp(rig.j.torso,float(step)/5.).round())
						var c:=rig.pixels.get_pixelv(p)
						if c.a<.99 or c.get_luminance()<.07: shoulder_ok=false
				check(shoulder_ok,id+" shoulder seam continuous, not a black gap")
			var crop:=Rect2i(Vector2i(Rig.ANCHOR)-Vector2i(25,49),Vector2i(50,62))
			sheet.blit_rect_mask(rig.pixels,rig.pixels,crop,Vector2i(heading*50,i*62))
			if heading==2:
				var p_digest:=hash(rig.pixels.get_data())
				check(not poses.has(p_digest),id+" distinct southern in-world sprite")
				poses[p_digest]=true
		# Ordinary robes retain armor layers; ceremonial bishop vestments
		# intentionally cannot be stacked with combat armor/surcoat.
		if id!="bishop_vestments":
			inventory.body.head="helmet"
			inventory.body.padding="gambeson"
			inventory.body.outer="surcoat"
			rig.equip(inventory.body)
			rig.render("Walk",3,6)
			check(rig.look.garment==id and rig.look.head=="helmet" and rig.look.padding_layer=="gambeson" and rig.look.surcoat,id+" armor layers retained")
		inventory.body.head=""
		inventory.body.chest=""
		inventory.body.padding=""
		inventory.body.outer=""
	check("mitre" in Gear.registered_ids() and "mitre" in Gear.SHOP_STOCK and Gear.ITEMS["mitre"].slot=="head","Mitre registered as separate headgear")
	check(inventory.buy("mitre") and inventory.move("mitre","head"),"Mitre shop purchase/equip")
	check(icons.icon("mitre")!=null and icons.icon("mitre").get_size()==Vector2(32,32),"Mitre standalone native EQ icon")
	for id in ["habit_black","habit_brown","habit_white"]:
		inventory.body.under=id
		inventory.body.head=""
		rig.equip(inventory.body)
		rig.render("Idle",0,6)
		var original:=hash(rig.pixels.get_data())
		var legacy:String=id+"_down"
		inventory.body.under=legacy
		rig.equip(inventory.body)
		rig.render("Idle",0,6)
		check(original==hash(rig.pixels.get_data()),id+" legacy hood-down alias retains same hoodless robe art")
		check(legacy not in Gear.registered_ids() and legacy not in Gear.SHOP_STOCK and Gear.ITEMS.has(legacy),legacy+" saved alias retained, retired from new stock")
		var saved_alias:=Gear.new()
		Store.restore_inventory(saved_alias,Store.export_inventory(inventory))
		check(saved_alias.body.under==legacy,legacy+" legacy equipped item preserved")
	inventory.body.under="bishop_vestments"
	inventory.body.head=""
	rig.equip(inventory.body)
	rig.render("Idle",0,2)
	var bare_bishop:=rig.pixels.get_used_rect()
	inventory.body.head="mitre"
	rig.equip(inventory.body)
	rig.render("Idle",0,2)
	check(rig.pixels.get_used_rect().position.y<bare_bishop.position.y,"Mitre adds independent head silhouette")
	inventory.body.under="tunic"
	rig.equip(inventory.body)
	rig.render("Idle",0,2)
	check(rig.look.head=="mitre" and rig.look.garment=="","Mitre may be worn with ordinary tunic")
	var mitre_save:=Gear.new()
	Store.restore_inventory(mitre_save,Store.export_inventory(inventory))
	check(mitre_save.body.head=="mitre" and mitre_save.body.under=="tunic","Mitre persists independently")
	# Choice selector uses same IDs, legacy boolean callers still work.
	var studio:=preload("res://sprite_studio.gd").new()
	root.add_child(studio)
	await process_frame
	var head=studio.layer_selectors["male_head"]
	var body_layer=studio.layer_selectors["male_body"]
	# Decorative hats may extend the outer-head group without changing
	# the independent mitre, coif and hood contract.
	check("mitre" in head.values_for("head") and head.values_for("coif_layer").size()==2 and head.values_for("hood").size()==4,"Studio head groups include independent mitre")
	body_layer.select_layer("garment","tunic")
	head.select_layer("head","mitre")
	check(studio.model.look.head=="mitre" and studio.model.look.garment=="" and studio.model.look.tunic,"Studio mitre remains independently selectable with ordinary tunic")
	head.select_layer("head","")
	check(body_layer.values_for("garment").size()==Gear.GARMENTS.size()+2,"Studio includes all garments and legacy tunic/loincloth")
	for i in Gear.GARMENTS.size():
		body_layer.select_layer("garment",Gear.GARMENTS[i])
		check(studio.model.look.garment==Gear.GARMENTS[i] and studio.model.look.tunic,"Studio selects "+Gear.GARMENTS[i])
	body_layer.select_layer("garment","tunic")
	check(studio.model.look.garment=="" and studio.model.look.tunic,"Studio legacy tunic")
	body_layer.select_layer("garment","")
	check(studio.model.look.garment=="" and not studio.model.look.tunic,"Studio loincloth")
	studio.queue_free()
	await process_frame
	var out:=OS.get_environment("TEMP").path_join("knightgame-garments")
	if "--preview" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(out)
		sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
		sheet.save_png(out.path_join("native-garment-contact.png"))
		var icon_sheet:=Image.create_empty(32*(Gear.GARMENTS.size()+1),32,false,Image.FORMAT_RGBA8)
		for i in Gear.GARMENTS.size():
			var a:=Arts.icon_image(Gear.GARMENTS[i])
			icon_sheet.blit_rect(a,Rect2i(0,0,32,32),Vector2i(i*32,0))
		var hat:=Arts.icon_image("mitre")
		icon_sheet.blit_rect(hat,Rect2i(0,0,32,32),Vector2i(Gear.GARMENTS.size()*32,0))
		icon_sheet.resize(32*(Gear.GARMENTS.size()+1)*4,32*4,Image.INTERPOLATE_NEAREST)
		icon_sheet.save_png(out.path_join("native-garment-items.png"))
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
		game.inventory.set_condition("torch",1.)
		game.player=Vector2(842,328)
		game.direction=Vector2.DOWN
		game.clock=.6
		var native_size:=Vector2i(76,84)
		var real_sheet:=Image.create_empty(native_size.x*3,native_size.y*ceili(Gear.GARMENTS.size()/3.),false,Image.FORMAT_RGBA8)
		for i in Gear.GARMENTS.size():
			var id:String=Gear.GARMENTS[i]
			game.inventory.body.under=id
			await settle(game)
			check(game.painting.knight.look.garment==id,id+" through actual Abbey4 actor compositing")
			if "--preview" in OS.get_cmdline_user_args():
				root.get_texture().get_image().save_png(out.path_join(id+"-game.png"))
				var foot:=Vector2i(((game.player+game.painting.position)*.5).round())
				var rect:=Rect2i(foot-Vector2i(38,60),native_size)
				var lit:Image=game.lit.get_texture().get_image()
				if Rect2i(Vector2i.ZERO,lit.get_size()).encloses(rect):
					real_sheet.blit_rect(lit,rect,Vector2i(i%3*native_size.x,i/3*native_size.y))
		if "--preview" in OS.get_cmdline_user_args():
			real_sheet.resize(real_sheet.get_width()*4,real_sheet.get_height()*4,Image.INTERPOLATE_NEAREST)
			real_sheet.save_png(out.path_join("all-garments-actual-lighting.png"))
			game.inventory.body.under="bishop_vestments"
			game.inventory.body.head="mitre"
			await settle(game)
			root.get_texture().get_image().save_png(out.path_join("bishop-with-mitre-game.png"))
			for h:int in [5,7]:
				game.direction=Vector2.from_angle(h*TAU/8.)
				await settle(game)
				root.get_texture().get_image().save_png(out.path_join("bishop-with-mitre-game-%d.png"%h))
			for id in Gear.GARMENTS:
				if not game.inventory.owns(id): game.inventory.add_to_backpack(id)
			var equipment:=preload("res://equipment.gd").new()
			root.add_child(equipment)
			equipment.open(game.inventory,false,{"food":2,"fuel":1,"potion":1})
			await process_frame
			await RenderingServer.frame_post_draw
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("garments-equipment-game.png"))
			equipment.close()
			equipment.queue_free()
	print("Garment audit: ",checks," checks, failures ",failures)
	quit(failures)
