extends SceneTree

const Herbs=preload("res://herb_art.gd")
const Art=preload("res://item_icons.gd")
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const Equipment=preload("res://equipment.gd")
const Menu=preload("res://menu_theme.gd")
var checks:=0
var failures:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",what)

func _initialize()->void:
	call_deferred("test")

func digest(image:Image)->String:
	var hasher:=HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(image.get_data())
	return hasher.finish().hex_encode()

func components(image:Image)->Array[int]:
	var occupied:Dictionary={}
	for y in 32:
		for x in 32:
			if image.get_pixel(x,y).a>0.:occupied[Vector2i(x,y)]=true
	var sizes:Array[int]=[]
	while not occupied.is_empty():
		var start:Vector2i=occupied.keys()[0]
		occupied.erase(start)
		var queue:Array[Vector2i]=[start]
		var visited:=0
		while not queue.is_empty():
			var at:Vector2i=queue.pop_back()
			visited+=1
			for dy in range(-1,2):
				for dx in range(-1,2):
					var next:=at+Vector2i(dx,dy)
					if occupied.erase(next):queue.append(next)
		sizes.append(visited)
	sizes.sort()
	sizes.reverse()
	return sizes

func _opaque_white(c:Color)->bool:
	return c.r>.98 and c.g>.98 and c.b>.98 and c.a>.98

func _opaque_black(c:Color)->bool:
	return c.r<.025 and c.g<.025 and c.b<.025 and c.a>.98

func _outline_render_audit()->void:
	# Real ItemCell::_draw into a bright solid atlas fixture: black pixels in
	# this field can only come from the amount-glyph outline. Test all white
	# perimeter neighbours, not just the constant or a hard-coded screenshot.
	var vp:=SubViewport.new()
	vp.size=Vector2i(68,68)
	vp.disable_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cell:=Equipment.ItemCell.new()
	var theme:=Theme.new()
	theme.default_font=Menu.FONT
	cell.theme=theme
	cell.size=Vector2(68,68)
	cell.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var pale:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	pale.fill(Color("b8a57c"))
	cell.icon=ImageTexture.create_from_image(pale)
	vp.add_child(cell)
	cell.show_item("mugwort","",888)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var ink:Image=vp.get_texture().get_image()
	var white_count:=0
	var black_count:=0
	var complete:=true
	var interior:=true
	for y in range(40,66):
		for x in range(2,66):
			var p:=Vector2i(x,y)
			var c:=ink.get_pixelv(p)
			if _opaque_black(c):black_count+=1
			if not _opaque_white(c):continue
			white_count+=1
			for dy in range(-1,2):
				for dx in range(-1,2):
					if dx==0 and dy==0:continue
					var q:=ink.get_pixelv(p+Vector2i(dx,dy))
					complete=complete and (_opaque_white(q) or _opaque_black(q))
					interior=interior and p.x+dx>1 and p.x+dx<66 and p.y+dy<63
	check(white_count>40 and black_count>40,"Real item slot has both pure white numerals and black outline on a pale icon")
	check(complete and interior,"Every rendered quantity glyph edge has continuous black native outline, safely inset above the condition strip")
	cell.show_item("mugwort","",0)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var cleared:Image=vp.get_texture().get_image()
	var isolated:=true
	for y in range(40,63):
		for x in range(2,66):
			isolated=isolated and not _opaque_black(cleared.get_pixel(x,y)) and not _opaque_white(cleared.get_pixel(x,y))
	check(isolated,"Zero quantity leaves no residual text or outline in the real slot")
	print("Quantity framebuffer: ",white_count," white and ",black_count," black texels on pale material")
	if "--preview" in OS.get_cmdline_user_args():
		var preview:=ink.duplicate() as Image
		preview.resize(272,272,Image.INTERPOLATE_NEAREST)
		var path:=OS.get_environment("TEMP").path_join("herb-quantity-outline.png")
		check(preview.save_png(path)==OK,"Saved actual item slot outline verification crop")
		print("QUANTITY CAPTURE ",path)
	vp.queue_free()
	await process_frame

func test()->void:
	var catalog:=Art.new()
	var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://art/item_icons/herbs_manifest.json"))
	var ids:Array=manifest.items.map(func(record):return record.id)
	check(ids==Herbs.IDS and ids.size()==36,"Every reviewed literal botanical reference has one stable native atlas ID")
	check(Herbs.ATLAS.get_size()==Vector2(256,160) and manifest.native_size==32 and manifest.columns==8,"Independent 32x32 botanical atlas layout")
	var pixels:=Herbs.ATLAS.get_image()
	var unique:Dictionary={}
	var live_seen:Array=[]
	var archive_seen:Array=[]
	var gear:=Gear.new()
	var expected_counts:Dictionary={}
	for rec:Dictionary in manifest.items:
		var id:String=rec.id
		var tex:Texture2D=catalog.icon(id)
		check(tex!=null and tex.get_size()==Vector2(32,32) and tex==catalog.icon(id),id+" stable native cache")
		if tex==null:continue
		var rect:=Rect2i(rec.rect[0],rec.rect[1],rec.rect[2],rec.rect[3])
		check(tex is AtlasTexture and tex.region==Rect2(rect) and tex.atlas==Herbs.ATLAS and tex.filter_clip,id+" exact source rectangle and clipped filtering")
		var image:=pixels.get_region(rect)
		var opaque:=0
		var binary:=true
		var colors:Dictionary={}
		for y in 32:
			for x in 32:
				var c:=image.get_pixel(x,y)
				if c.a==1.:
					opaque+=1
					colors[c.to_html(false)]=true
				elif c.a!=0.:binary=false
		var bounds:=image.get_used_rect()
		check(binary and opaque==int(rec.opaque_pixels) and opaque>=100 and opaque<700,id+" true native binary alpha and calibrated coverage")
		check(bounds.position.x>=1 and bounds.position.y>=1 and bounds.end.x<=31 and bounds.end.y<=31,id+" safe transparent margin")
		check(colors.size()>=8 and components(image)==[opaque],id+" multiple material tones, one coherent harvested silhouette, no detached pixels")
		var hash:=digest(image)
		check(hash==rec.sha256_rgba and not unique.has(hash),id+" imported lossless content and distinct sprite")
		unique[hash]=true
		if rec.live:
			live_seen.append(id)
			check(Gear.MATERIALS.has(id) and id in Gear.registered_ids() and Gear.stackable(id) and Gear.item_info(id).label==rec.label and id not in Gear.SHOP_STOCK,id+" retained stackable inert material, not sold as armor")
			var amount:int=live_seen.size()*2
			gear.add_to_backpack(id,amount-1)
			gear.add_to_backpack(id,1)
			expected_counts[id]=amount
			check(gear.material_count(id)==amount and gear.backpack.count(id)==1 and gear._accepts(id,"backpack") and not gear._accepts(id,"right_arm") and not gear._accepts(id,"accessories"),id+" one backpack stack; cannot be worn or wielded")
		else:
			archive_seen.append(id)
			check(not Gear.MATERIALS.has(id) and id not in Gear.registered_ids() and not Gear.stackable(id) and Gear.item_info(id).is_empty(),id+" rejected reference available as art only")
	check(live_seen==Herbs.LIVE_IDS and archive_seen==Herbs.ARCHIVE_IDS,"Workbook V2 retained and excluded rows remain separate")
	# Accepted existing yarrow and sage, chamomile and mushrooms unchanged.
	var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://art/item_icons/manifest.json"))
	for id in ["yarrow","sage","chamomile","toadstool","chanterelle","brown_mushroom"]:
		var found:Dictionary={}
		for record in old.items:
			if record.id==id:found=record;break
		var tex:AtlasTexture=catalog.icon(id)
		check(tex.atlas==Art.ATLAS and not found.is_empty() and digest(tex.get_image())==found.sha256_rgba,id+" accepted old pixels unchanged")
		gear.add_to_backpack(id,1)
	gear.sync_materials()
	# Round-trip through the actual run-save inventory serializer, including
	# all retained botanicals and the existing accepted material items.
	var restored:=Gear.new()
	var record:=Store.export_inventory(gear)
	Store.restore_inventory(restored,record)
	check(restored.materials==gear.materials and restored.backpack==gear.backpack,"All old and new counted materials survive real save-restore inventory serialization")
	gear=restored
	var menu=Equipment.new()
	root.add_child(menu)
	menu.open(gear,false,{"food":3})
	await process_frame
	await process_frame
	var visible:=0
	for cell in menu.grid_cells:
		if cell.item_id not in Herbs.LIVE_IDS:continue
		visible+=1
		var count:int=expected_counts[cell.item_id]
		check(cell.icon==menu.item_art.icon(cell.item_id) and cell.icon.atlas==Herbs.ATLAS and cell.quantity==count and cell.condition_fraction<0.,cell.item_id+" actual Equipment icon and stack quantity")
		var font:Font=cell.get_theme_default_font()
		var width:=font.get_string_size(str(count),HORIZONTAL_ALIGNMENT_LEFT,-1,cell.quantity_font_size()).x
		var pos:Vector2=cell.quantity_origin()
		check(pos.x>=2. and pos.x==floorf(pos.x/2.)*2. and pos.y==floorf(pos.y/2.)*2. and cell.size.x-pos.x-width>=4. and cell.size.y-pos.y>=8.,cell.item_id+" native bottom-right outline-safe padding")
	check(visible==Herbs.LIVE_IDS.size(),"All twelve retained new species appear in real Equipment cells together")
	check(Menu.SLOT_QUANTITY_COLOR==Color.WHITE and Menu.SLOT_QUANTITY_OUTLINE==Color.BLACK,"Shared quantity palette is pure white with thin black outline")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		if "--preview" in OS.get_cmdline_user_args():
			var path:=OS.get_environment("TEMP").path_join("herb-inventory-final.png")
			check(root.get_texture().get_image().save_png(path)==OK,"Saved finished in-game Equipment capture")
			print("HERB EQUIPMENT CAPTURE ",path)
		await _outline_render_audit()
	menu.close()
	menu.queue_free()
	await process_frame
	print("Botanical inventory audit: ",checks," checks; ",failures," failures")
	quit(failures)
