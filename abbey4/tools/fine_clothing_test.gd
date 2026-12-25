extends SceneTree
const Gear=preload("res://equipment_data.gd")
const Rig=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const Fine=preload("res://fine_cloth_art.gd")
const Store=preload("res://expedition/run_store.gd")
const Icons=preload("res://item_icons.gd")
var checks:=0
var failures:=0
var out:=OS.get_temp_dir().path_join("kg-fine-refinement")
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func frames()->void:
	await process_frame
	await process_frame
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await frames()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
func press(node:Node,caption:String)->bool:
	if node is Button and node.text==caption:
		node.pressed.emit()
		return true
	for child in node.get_children():
		if press(child,caption):return true
	return false
func alpha_equal(a:Image,b:Image)->bool:
	var rect:=a.get_used_rect().merge(b.get_used_rect())
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if a.get_pixel(x,y).a!=b.get_pixel(x,y).a:return false
	return true
func precise_trim_delta(ordinary:Image,r)->bool:
	var rect:=ordinary.get_used_rect().merge(r.pixels.get_used_rect())
	var added:=0
	var removed:=0
	var belt_y:=roundi(Vector2(r.j.torso).y+6.)+Rig.ANCHOR.y
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var old:=ordinary.get_pixel(x,y).a
			var new:float=r.pixels.get_pixel(x,y).a
			if old==new:continue
			if new>old:
				added+=1
				# Exactly the gold hem extension, horizontally adjacent to
				# occupied ordinary cloth; never detached edge pixels.
				var connected:=ordinary.get_pixel(x-1,y).a>0. or ordinary.get_pixel(x+1,y).a>0.
				if not connected or not trim_pixels(r).has(Vector2i(x,y)):return false
			else:
				removed+=1
				if abs(y-belt_y)>1:return false
	return added<=2 and removed<=14

func trim_pixels(r)->Array[Vector2i]:
	var result:Array[Vector2i]=[]
	var rect:Rect2i=r.relief.get_used_rect()
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var color:Color=r.pixels.get_pixel(x,y)
			for gold:Color in Fine.GOLD:
				if absf(color.r-gold.r)<.004 and absf(color.g-gold.g)<.004 and absf(color.b-gold.b)<.004 and color.a>.99:
					result.append(Vector2i(x,y))
					break
	return result
func run()->void:
	DirAccess.make_dir_recursive_absolute(out)
	var g:=Gear.new()
	g.gold=100
	check(Fine.TUNIC in Gear.SHOP_STOCK and Fine.TUNIC in Gear.spawn_ids() and g.buy(Fine.TUNIC),"Fine tunic in actual shop and spawner stock")
	for slot in g.body:g.body[slot]=""
	g.add_to_backpack("tunic")
	check(g.move("tunic","body") and g.move(Fine.TUNIC,"body") and g.location("tunic")=="backpack","Fine tunic replaces ordinary garment, keeps displaced item")
	check(g.save_loadout(0) and g.can_apply_loadout(0),"Fine tunic in loadout")
	var restored:=Gear.new()
	Store.restore_inventory(restored,Store.export_inventory(g))
	check(restored.body.under==Fine.TUNIC and restored.location("tunic")=="backpack","Save migration preserves both garments")
	var icons:=Icons.new()
	icons.configure({"cloth":Color("793b46")})
	var red:=icons.icon(Fine.TUNIC).get_image()
	icons.configure({"cloth":Color("68735b")})
	var green:=icons.icon(Fine.TUNIC).get_image()
	check(red.get_size()==Vector2i(32,32) and alpha_equal(red,green) and red.get_data()!=green.get_data(),"Native fine icon dye, fixed silhouette")
	var base:=Rig.new()
	var female:=Female.new()
	base.look=base.DEFAULT.duplicate(true)
	base.look.hair=false
	base.look.beard=false
	base.look.tunic=true
	base.look.head=""
	base.look.chest=""
	base.look.right_arm=""
	base.look.left_arm=""
	female.look.hair=false
	var mosaic:=Image.create_empty(8*36,6*44,false,Image.FORMAT_RGBA8)
	mosaic.fill(Color("252721"))
	for is_female in [false,true]:
		var r= female if is_female else base
		var motions:=[["Idle",0],["Walk",3],["Pray",0],["Sit",0]]
		if not is_female:motions+=[["Across",7],["Guard",1],["Jump",3],["AtEase",0],["Fall",3],["ThrowRight",3]]
		var prior_id:="medieval_dress" if is_female else ""
		var fine_id:=Fine.DRESS if is_female else Fine.TUNIC
		for heading in range(8):
			for pair in motions:
				r.look.garment=prior_id
				r.render(pair[0],pair[1],heading)
				var ordinary:Image=r.pixels.duplicate()
				r.look.garment=fine_id
				r.render(pair[0],pair[1],heading)
				check((alpha_equal(ordinary,r.pixels) if is_female else precise_trim_delta(ordinary,r)) and alpha_equal(r.pixels,r.relief),"Only intended hem/belt delta; registered native material "+fine_id+str(pair)+str(heading))
				check(trim_pixels(r).size()>=5,"Visible trim "+fine_id+str(pair)+str(heading))
				if pair[0] in ["Idle","Walk","Pray"]:
					var row:=["Idle","Walk","Pray"].find(pair[0])+int(is_female)*3
					var rect:=Rect2i(Vector2i(Rig.ANCHOR)-Vector2i(18,39),Vector2i(36,44))
					mosaic.blit_rect_mask(r.pixels,r.pixels,rect,Vector2i(heading*36,row*44))
		# A return to ordinary fabric reproduces the cached original, with
		# exact unchanged dyes, not a lingering gold belt or hem.
		r.look.garment=prior_id
		r.render("Idle",0,2)
		var ordinary:Image=r.pixels.duplicate()
		r.look.garment=fine_id
		r.render("Idle",0,2)
		check(r.pixels.get_data()!=ordinary.get_data(),"Gold trim changes ordinary garment")
		if not is_female:
			var belt_y:=roundi(Vector2(r.j.torso).y+6.)+Rig.ANCHOR.y
			var center_x:=roundi(Vector2(r.j.torso).x)+Rig.ANCHOR.x
			var belt_width:=0
			var extra_rows:=0
			for p in trim_pixels(r):
				if abs(p.x-center_x)<=4:
					if p.y==belt_y:belt_width+=1
					elif abs(p.y-belt_y)==1:extra_rows+=1
			check(belt_width==7 and extra_rows==0,"Exact seven-pixel, one-row frontal belt")
			var hem_y:=roundi(Vector2(r.j.torso).y+14.)+Rig.ANCHOR.y
			var hem_pixels:=trim_pixels(r)
			check(hem_pixels.has(Vector2i(center_x-5,hem_y)) and hem_pixels.has(Vector2i(center_x+5,hem_y)) and ordinary.get_pixel(center_x-5,hem_y).a==0. and ordinary.get_pixel(center_x+5,hem_y).a==0.,"Exactly one extra connected hem texel at each end of frontal pose")
			# Direct narrow cuff witness on an opaque test sleeve: three
			# native rows of cloth but only one/two central gold texels.
			var sleeve:=Image.create_empty(11,11,false,Image.FORMAT_RGBA8)
			sleeve.fill(Color.WHITE)
			Fine.cuff(sleeve,null,Vector2i.ZERO,Vector2(5,2),Vector2(5,8),false,false,1.35,true)
			var tight_count:=0
			for y in range(11):
				for x in range(11):
					if sleeve.get_pixel(x,y)!=Color.WHITE:tight_count+=1
			check(tight_count>=1 and tight_count<=2,"Female cuff uses slim ribbon without broad gold block")
		r.look.garment=prior_id
		r.render("Idle",0,2)
		check(r.pixels.get_data()==ordinary.get_data(),"Ordinary cloth remains unchanged after cycling")
	# Every visible ordinary linen sleeve texel maps to the corresponding
	# dye shade (or the retained gold cuff) on the Fine dress, not generic
	# flat color; this also checks non-default dyes and animated poses.
	var dye_audit:=Female.new()
	dye_audit.look.hair=false
	var linen_ids:Dictionary={}
	for i in Female.LINEN.size():linen_ids[Female.LINEN[i].to_rgba32()]=i
	var gold_ids:Dictionary={}
	for c:Color in Fine.GOLD:gold_ids[c.to_rgba32()]=true
	for dye in Female.DRESS_SWATCHES:
		dye_audit.look.cloth=Color(dye)
		var dye_ids:Dictionary={}
		for i in range(5):
			# Quantize the palette to Image RGBA8 before comparison.
			var sample:=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
			sample.set_pixel(0,0,dye_audit.tinted(preload("res://natural_cloth.gd").finish(Color(dye),true),i))
			dye_ids[i]=sample.get_pixel(0,0).to_rgba32()
		var visible:=0
		var correct:=true
		for h in range(8):
			for motion in ["Idle","Walk","Pray","Sit"]:
				for frame in Female.MOTIONS[motion]:
					dye_audit.look.garment="medieval_dress"
					dye_audit.render(motion,frame,h)
					var old:Image=dye_audit.pixels.duplicate()
					var material:Image=dye_audit.relief.duplicate()
					dye_audit.look.garment=Fine.DRESS
					dye_audit.render(motion,frame,h)
					var bounds:=old.get_used_rect()
					for y in range(bounds.position.y,bounds.end.y):
						for x in range(bounds.position.x,bounds.end.x):
							var id:=old.get_pixel(x,y).to_rgba32()
							if not linen_ids.has(id) or material.get_pixel(x,y).to_rgba32()!=dye_audit.relief.get_pixel(x,y).to_rgba32():continue
							var actual:=dye_audit.pixels.get_pixel(x,y).to_rgba32()
							visible+=1
							correct=correct and (actual==dye_ids[linen_ids[id]] or gold_ids.has(actual))
					correct=correct and alpha_equal(old,dye_audit.pixels) and alpha_equal(dye_audit.pixels,dye_audit.relief)
		check(correct and visible>200,"Fine sleeves follow every dye shade; ordinary linens retained: "+str(dye))
	mosaic.resize(mosaic.get_width()*4,mosaic.get_height()*4,Image.INTERPOLATE_NEAREST)
	mosaic.save_png(out.path_join("native-turnaround.png"))
	# Actual production Studio and detached Test in a saved expedition.
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://fine-clothing-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	check(demo.inventory.add_gear_copy(Fine.TUNIC) and demo.inventory.move(Fine.TUNIC,"body"),"Real active expedition equips fine tunic")
	demo.inventory.appearance.cloth=Color("68735b")
	demo.inventory.body.outer=""
	demo.inventory.body.mail_layer=""
	demo.inventory.body.head=""
	demo.inventory.body.coif_layer=""
	demo.inventory.body.right_arm=""
	demo.inventory.body.left_arm=""
	# Use the actual EQ menu through the game flow; no isolated fake panel.
	flow.equipment.open(demo.inventory,false,{"food":2,"fuel":1,"potion":1})
	await frames()
	check(flow.equipment.knight.look.garment==Fine.TUNIC,"Actual Equipment preview resolves fine garment")
	await capture("equipment-fine-tunic")
	flow.equipment.close()
	await frames()
	demo._enter_floor(0)
	await frames()
	var live=demo.stage
	live.crt=false
	live.settings.godmode=true
	live.settings.global_light=.6
	live._process(0.)
	await capture("dungeon-fine-tunic")
	check(live.painting.knight.look.garment==Fine.TUNIC,"Actual dungeon resolves equipped garment")
	demo.pause_stage()
	var old_profile:Dictionary=Store.export_inventory(demo.inventory).duplicate(true)
	demo._open_settings(true)
	var menu=flow.tuning
	menu.open_studio()
	await frames()
	var studio=menu.studio
	studio._set_body_type("female")
	studio.playing=false
	studio.heading=2
	studio.direction.select(2)
	studio.layer_selectors["female_body"].select_layer("garment",Fine.DRESS)
	studio.female_model.look.apron=false
	studio.female_model.look.hood=""
	studio.female_model.look.veil=false
	studio.female_model.look.headwear=""
	studio.female_model.look.cape=""
	studio.female_model.look.hair=true
	studio._process(0.)
	check(studio.female_model.look.garment==Fine.DRESS,"Actual female Studio choice")
	await capture("studio-fine-dress")
	check(press(studio,"Test"),"Actual Test button")
	await frames()
	var area=menu.studio_test
	area.set_physics_process(false)
	check(area.preview_model.look.garment==Fine.DRESS,"Detached Test copies selected fine dress")
	area.advance_preview(.5,Vector2.ZERO,false,false)
	await capture("test-fine-dress")
	check(Store.export_inventory(demo.inventory)==old_profile,"Studio isolated from active inventory")
	check(press(area,"Return to Studio"),"Return to Studio button")
	await frames()
	studio._set_body_type("male")
	studio.layer_selectors["male_body"].select_layer("garment",Fine.TUNIC)
	studio.model.look.head=""
	studio.model.look.hood=""
	studio.model.look.coif_layer=""
	studio.model.look.chest=""
	studio.model.look.mail_layer=""
	studio.model.look.padding_layer=""
	studio.model.look.surcoat=false
	studio.model.look.cape=""
	studio.model.look.right_arm=""
	studio.model.look.left_arm=""
	studio._process(0.)
	check(studio.model.look.garment==Fine.TUNIC,"Actual male Studio fine tunic choice")
	await capture("studio-fine-tunic")
	check(press(studio,"Test"),"Male Test button")
	await frames()
	area=menu.studio_test
	area.set_physics_process(false)
	check(area.preview_model.look.garment==Fine.TUNIC,"Detached Test copies selected fine tunic")
	await capture("test-fine-tunic")
	print("Fine clothing audit: ",checks," checks, ",failures," failures")
	quit(failures)
