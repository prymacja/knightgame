extends SceneTree

const Art=preload("res://item_icons.gd")
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const NEW=["agate","bezoar","chalazia","coral","emery","eumetis","fire_stones","haematite","heliotrope","jasper","nusae","onyx","pontica","pyrites","sapphire","sarcophagus","sard","sardonyx","sideritis","thirsitis","topaz","turquoise"]
const EXISTING=["amber","amethyst","diamond","emerald","ruby"]
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(msg)
func _initialize()->void:run.call_deferred()
func run()->void:
	var gear=Gear.new()
	var icons=Art.new()
	check(NEW.size()==22 and not Gear.MATERIALS.has("magnet") and not Art.IDS.has("magnet"),"Exactly 22 new gems; Magnet absent")
	for id in NEW+EXISTING:
		check(Gear.MATERIALS.has(id) and id in Gear.registered_ids() and icons.icon(id)!=null and icons.icon(id).get_size()==Vector2(32,32),id+" registered native material and spawner icon")
		gear.add_to_backpack(id,1)
		check(gear.material_count(id)==1,id+" acquisition")
	var names:Dictionary={"bezoar":"Bezoar Stone","chalazia":"Chalazia Stone","emery":"Emery Stone","eumetis":"Eumetis Stone","haematite":"Hematite Stone","heliotrope":"Heliotrope Stone","nusae":"Nusae Stone","pontica":"Pontica Stone","pyrites":"Pyrite Stone","sarcophagus":"Sarcophagus Stone","sard":"Sard Stone","sardonyx":"Sardonyx Stone","sideritis":"Sideritis Stone","thirsitis":"Thirsitis Stone"}
	check(names.keys().all(func(id):return Gear.item_info(id).label==names[id]),"Lesser-known stones have explicit names without changing inventory IDs")
	var restored=Gear.new()
	Store.restore_inventory(restored,Store.export_inventory(gear))
	check(restored.materials==gear.materials,"All 27 gems round-trip through real inventory saves")
	var panel=preload("res://equipment.gd").new()
	root.add_child(panel)
	panel.open(restored,false,{})
	await process_frame
	await process_frame
	for id in NEW+EXISTING:
		var cells:Array=panel.grid_cells.filter(func(c):return c.item_id==id)
		check(cells.size()==1 and cells[0].icon==panel.item_art.icon(id) and cells[0].texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,id+" real Equipment icon")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var path:=OS.get_temp_dir().path_join("knightgame-gems-eq.png")
		check(root.get_texture().get_image().save_png(path)==OK,"Actual EQ screenshot")
	panel.close()
	panel.queue_free()
	await process_frame
	print("Gem inventory audit: ",checks," checks, failures ",failures)
	quit(failures)
