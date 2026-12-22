extends SceneTree

const Art := preload("res://item_icons.gd")
const Gear := preload("res://equipment_data.gd")
var failures := 0
var checks := 0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",msg)

func _initialize()->void:
	call_deferred("test")

func test()->void:
	var catalog := Art.new()
	var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://art/item_icons/manifest.json"))
	var ids:Array=manifest.items.map(func(record):return record.id)
	check(ids==Art.IDS,"manifest and runtime order")
	check(Art.ATLAS.get_size()==Vector2(256,192),"fixed native atlas")
	var source:=Art.ATLAS.get_image()
	var unique:Dictionary={}
	for record:Dictionary in manifest.items:
		var id:String=record.id
		var tex:Texture2D=catalog.icon(id)
		check(tex!=null and tex.get_size()==Vector2(32,32),id+" native dimensions")
		if tex==null: continue
		check(tex==catalog.icon(id),id+" stable cache")
		var rect:=Rect2i(record.rect[0],record.rect[1],record.rect[2],record.rect[3])
		check(tex.region==Rect2(rect),id+" exact source rectangle")
		check(tex.filter_clip,id+" clips atlas neighbors")
		var image:=source.get_region(rect)
		var opaque:=0
		var transparent:=0
		var binary:=true
		for y in 32:
			for x in 32:
				var alpha:=image.get_pixel(x,y).a
				if alpha==1.0: opaque+=1
				elif alpha==0.0: transparent+=1
				else: binary=false
		check(binary and opaque==int(record.opaque_pixels) and opaque>=100 and transparent>0,id+" alpha, coverage and manifest")
		var hasher:=HashingContext.new()
		hasher.start(HashingContext.HASH_SHA256)
		hasher.update(image.get_data())
		var hash:=hasher.finish().hex_encode()
		check(hash==record.sha256_rgba,id+" exact source digest")
		check(not unique.has(hash),id+" distinct artwork")
		unique[hash]=id
	for id in Gear.ITEMS.keys()+Gear.PROVISIONS:
		check(catalog.icon(id)!=null,id+" registered coverage")
	# New material keys are independently checked even in an isolated checkout
	# not yet merged with the expanded inventory catalogue.
	for id in ["toadstool","chanterelle","brown_mushroom","yarrow","chamomile","sage","incense","grimoire","sealed_scroll","bandage","water_bottle","blood_bottle","ointment","ceramic_bowl","diamond","amethyst","ruby","emerald","amber","raw_meat","cooked_meat"]:
		check(catalog.icon(id)!=null,id+" material coverage")
	check(catalog.icon("oil")==catalog.icon("fuel"),"legacy oil alias")
	check(catalog.icon("rations")==catalog.icon("food"),"rations alias")
	check(catalog.icon("")==null and catalog.icon("unknown_item")==null,"empty and unknown return null")
	catalog.configure({})
	check(catalog.icon("sword").get_size()==Vector2(32,32),"fixed icons survive configuration")
	# Exercise real Equipment cells, including scrollable backpack and dragged
	# icons. The control itself uses exactly the catalogue texture and nearest.
	var gear:=Gear.new()
	for id in Gear.ITEMS:
		if not gear.owns(id): gear.add_to_backpack(id)
	var equipment=preload("res://equipment.gd").new()
	root.add_child(equipment)
	equipment.open(gear,false,{"food":2,"fuel":1,"potion":1})
	await process_frame
	var displayed:Dictionary={}
	var cells:Array=equipment.grid_cells.duplicate()
	cells.append_array(equipment.body_cells.values())
	for cell in cells:
		if cell.item_id.is_empty(): continue
		displayed[cell.item_id]=true
		check(cell.icon==equipment.item_art.icon(cell.item_id) and cell.icon.get_size()==Vector2(32,32),cell.item_id+" uses real atlas in Equipment")
		check(cell.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,cell.item_id+" nearest Equipment filter")
	for id in Gear.ITEMS.keys()+Gear.PROVISIONS:
		check(displayed.has(id),id+" displayed in actual Equipment")
	equipment.close()
	equipment.queue_free()
	await process_frame
	print("Inventory art audit: ",checks," checks; ",failures," failures")
	quit(failures)
