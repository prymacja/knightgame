extends SceneTree
const Gear=preload("res://equipment_data.gd")
const Rig=preload("res://wardrobe.gd")
const Art=preload("res://item_icons.gd")
const Store=preload("res://expedition/run_store.gd")
const Expedition=preload("res://expedition/expedition.gd")
const Corpses=preload("res://expedition/corpse_loot.gd")
var failures:=0
var checks:=0

func check(ok:bool, label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func _initialize()->void:
	call_deferred("run")

func same_alpha(a:Image,b:Image)->bool:
	for y in 32:
		for x in 32:
			if a.get_pixel(x,y).a!=b.get_pixel(x,y).a: return false
	return true

func run()->void:
	var gear:=Gear.new()
	gear.gold=100
	gear.appearance={"crest":"cross","cloth":Color("68735b")}
	for id in ["plain_shield","plain_wooden_shield","plain_surcoat"]:
		check(gear.buy(id) and gear.owns(id),"Shop purchase "+id)
	check(gear.move("plain_wooden_shield","left_arm"),"equip wood left")
	check(gear.move("plain_surcoat","outer"),"equip plain coat")
	gear.set_condition("plain_wooden_shield",.37,false)
	gear.set_condition("shield",.83,false)
	check(gear.shield_type(gear.shield_item())=="wooden_shield","canonical guard")
	var rig:=Rig.new()
	rig.look.merge(gear.appearance,true)
	rig.equip(gear.body,gear.accessories)
	check(gear.equip_studio(rig.look),"studio can save unchanged outfit")
	check(gear.body.outer=="plain_surcoat" and gear.body.left_arm=="plain_wooden_shield","studio preserves plain IDs")
	check(is_equal_approx(gear.condition_of("plain_wooden_shield"),.37),"studio preserves condition")
	var restored:=Gear.new()
	Store.restore_inventory(restored,Store.export_inventory(gear))
	check(restored.body==gear.body and restored.condition==gear.condition,"round trip plain and legacy gear")
	for mirrored in [false,true]:
		for id in ["plain_wooden_shield","plain_shield","wooden_shield","shield"]:
			rig.look.right_arm=id if mirrored else "sword"
			rig.look.left_arm="sword" if mirrored else id
			rig.look.surcoat=false
			rig.look.crest="cross"
			for heading in 8:
				for clip in ["Idle","Guard"]:
					check(rig.render(clip,0,heading),"render "+id+clip)
					var first:=rig.fine_pixels().get_data()
					rig.look.crest="moon"
					rig.render(clip,0,heading)
					if id.begins_with("plain_"):
						check(first==rig.fine_pixels().get_data(),"plain shield ignores crest "+id+str(heading))
					rig.look.crest="cross"
	rig.look.left_arm=""
	rig.look.right_arm="sword"
	rig.look.surcoat=true
	rig.look.plain_surcoat=true
	rig.look.crest="cross"
	for heading in 8:
		rig.render("Idle",0,heading)
		var first:=rig.fine_pixels().get_data()
		rig.look.crest="moon"
		rig.render("Idle",0,heading)
		check(first==rig.fine_pixels().get_data(),"plain surcoat ignores crest "+str(heading))
		rig.look.crest="cross"
	var art:=Art.new()
	var base:=Art.new()
	var ids:=["shield","wooden_shield","surcoat","plain_shield","plain_wooden_shield","plain_surcoat"]
	var preview:=Image.create_empty(32*6,32*3,false,Image.FORMAT_RGBA8)
	preview.fill(Color("252627"))
	var previous:={}
	for j in 3:
		art.configure({"crest":["cross","moon","keep"][j],"cloth":Color("68735b")})
		for i in ids.size():
			var id:String=ids[i]
			var icon:=art.icon(id)
			var image:=icon.get_image()
			check(image.get_size()==Vector2i(32,32) and same_alpha(image,base.icon(id).get_image()),id+" native silhouette")
			check(icon==art.icon(id),id+" stable texture cache")
			if j>0:
				check((image.get_data()==previous[id])==id.begins_with("plain_"),id+" updates only if heraldic")
			previous[id]=image.get_data()
			preview.blend_rect(image,Rect2i(0,0,32,32),Vector2i(i*32,j*32))
	art.configure({"crest":"keep","cloth":Color("7a3731")})
	check(previous.plain_surcoat!=art.icon("plain_surcoat").get_image().get_data(),"plain coat follows cloth dye")
	var equipment=preload("res://equipment.gd").new()
	root.add_child(equipment)
	equipment.open(restored,false)
	await process_frame
	check(equipment.body_cells.outer.icon==equipment.item_art.icon("plain_surcoat"),"EQ equipped plain coat")
	check(equipment.body_cells.left_arm.icon==equipment.item_art.icon("plain_wooden_shield"),"EQ equipped plain wood")
	var drops:={}
	for seed_value in 200:
		var newer:=Expedition.cache_bonus(seed_value,0,"cache_test",true)
		var older:=Expedition.cache_bonus(seed_value,0,"cache_test",true,false)
		for id in newer: drops[id]=true
		for id in older: check(not id.begins_with("plain_"),"legacy rewards unchanged pool")
		var corpse:=Corpses.record({"kind":"bandit","id":"bandit"},Vector2.ZERO,Vector2.RIGHT,seed_value,0)
		check(not corpse.loot.has("shield") and not corpse.loot.has("wooden_shield"),"bandit plain gear")
	for id in ["plain_shield","plain_wooden_shield","plain_surcoat"]:
		check(drops.has(id),"new chest drops "+id)
	if "--preview" in OS.get_cmdline_user_args():
		preview.resize(768,384,Image.INTERPOLATE_NEAREST)
		preview.save_png("res://../documentation/heraldic-inventory-native.png")
	print("Heraldic inventory: ",checks," checks, ",failures," failures")
	quit(failures)
