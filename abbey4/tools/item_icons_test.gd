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
	check(Art.ATLAS.get_size()==Vector2(Art.COLUMNS*Art.NATIVE_SIZE,ceili(float(Art.IDS.size())/Art.COLUMNS)*Art.NATIVE_SIZE),"fixed native atlas")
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
		var shadow:=0
		var ink:=0
		var highlights:=0
		for y in 32:
			for x in 32:
				var pigment:=image.get_pixel(x,y)
				var alpha:=pigment.a
				if alpha==1.0:
					opaque+=1
					var luma:=int((3*pigment.r8+6*pigment.g8+pigment.b8)/10.0)
					if luma<48: ink+=1
					if luma>=140: highlights+=1
				elif alpha==0.0: transparent+=1
				elif id=="incense" and pigment.a8==104:shadow+=1
				else: binary=false
		check(binary and opaque==int(record.opaque_pixels) and opaque>=100 and transparent>0 and shadow==int(record.get("shadow_texels",0)),id+" alpha, coverage and manifest")
		var bounds:=image.get_used_rect()
		check(bounds.position.x>=1 and bounds.position.y>=1 and bounds.end.x<=31 and bounds.end.y<=31,id+" transparent padding and no clipping")
		var pale_opaque:bool=id=="chalazia"
		check(ink==int(record.ink_texels) and ink>=opaque*(.06 if pale_opaque or id=="sealed_scroll" else .10),id+" dark engraved ink")
		var matte:bool=id in ["coral","heliotrope","jasper","thirsitis"]
		check(highlights==int(record.highlight_texels) and (highlights<=20 if matte else highlights>=10),id+" appropriate material highlights")
		var hasher:=HashingContext.new()
		hasher.start(HashingContext.HASH_SHA256)
		hasher.update(image.get_data())
		var hash:=hasher.finish().hex_encode()
		check(hash==record.sha256_rgba,id+" exact source digest")
		check(not unique.has(hash),id+" distinct artwork")
		unique[hash]=id
	# Incense is a raw resin heap. Its lone translucent palette entry
	# belongs only to the compact ground shadow, never the granule edges.
	var incense:=catalog.icon("incense").get_image()
	var pigments:Dictionary={}
	var resin:Dictionary={}
	var glints:=0
	var shadow_below:=true
	for y in 32:
		for x in 32:
			var p:=Vector2i(x,y)
			var c:=incense.get_pixelv(p)
			if c.a8==0:continue
			pigments[c.to_rgba32()]=true
			if c.a8==255:resin[p]=true
			else:shadow_below=shadow_below and c.a8==104 and y>=20 and y<=28
			if c==Color("f9e3b2"):glints+=1
	check(pigments.size()==12 and glints==3 and shadow_below,"Incense 12-color native pigment, three single-pixel glints and compact stepped shadow")
	var heap:Array[Vector2i]=[resin.keys()[0]]
	resin.erase(heap[0])
	while not heap.is_empty():
		var at:Vector2i=heap.pop_back()
		for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var p:Vector2i=at+delta
			if resin.erase(p):heap.append(p)
	check(resin.is_empty(),"Incense resin granules form one connected opaque heap without loose pixel artifacts")
	# The rolled parchment must be one cohesive four-connected silhouette
	# with no stray corner texels. Internal ink and fibers are not alpha.
	var scroll_art:=catalog.icon("sealed_scroll").get_image()
	var pixels:Dictionary={}
	for y in 32:
		for x in 32:
			if scroll_art.get_pixel(x,y).a>0.:pixels[Vector2i(x,y)]=true
	var seed:Vector2i=pixels.keys()[0]
	var queue:Array[Vector2i]=[seed]
	pixels.erase(seed)
	while not queue.is_empty():
		var at:Vector2i=queue.pop_back()
		for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q:Vector2i=at+delta
			if pixels.erase(q):queue.append(q)
	check(pixels.is_empty(),"Sealed scroll has no detached opaque pixels")
	var neat_edge:=true
	for y in range(19,30):
		for x in range(1,12):
			if scroll_art.get_pixel(x,y).a==0.:continue
			var neighbours:=0
			for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				if scroll_art.get_pixelv(Vector2i(x,y)+delta).a>0.:neighbours+=1
			if neighbours<2:neat_edge=false
	check(neat_edge,"Scroll foreground spiral has no isolated edge nubs")
	# Vellum is self-shaded without the global dark ink contour. Verify
	# that every exposed parchment perimeter cell remains visibly warm,
	# allowing only the naturally dark red wax to touch the silhouette.
	var dark_paper_edges:=0
	for y in range(2,30):
		for x in range(2,30):
			var c:=scroll_art.get_pixel(x,y)
			if c.a==0. or c.r8>c.g8*1.65:continue
			for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				if scroll_art.get_pixelv(Vector2i(x,y)+delta).a==0.:
					if c.get_luminance()<.10:dark_paper_edges+=1
					break
	check(dark_paper_edges==0,"Scroll parchment has no artificial black perimeter")
	var lit_edge:=true
	for x in range(5,19):
		var y:=23-x
		var c:=scroll_art.get_pixel(x,y)
		if c.a>0. and c.r8<c.g8*1.65 and c.r8<150:lit_edge=false
	check(lit_edge,"Scroll northwest diagonal edge is uninterrupted light vellum")
	var shaded_edge:=true
	for x in range(12,28):
		var y:=39-x
		var c:=scroll_art.get_pixel(x,y)
		if c.a>0. and c.r8>=190 and c.r8<c.g8*1.65:shaded_edge=false
	check(shaded_edge,"Scroll southeast edge continues shaded vellum with no contrasting beige stripe")
	# All bottle contents share the same physical glass-and-cork silhouette.
	# Raw and cooked meat use one body and bone, with distinct pigment.
	for pair in [["potion","water_bottle"],["potion","blood_bottle"],["potion","fuel"],["raw_meat","cooked_meat"]]:
		var a:=catalog.icon(pair[0]).get_image()
		var b:=catalog.icon(pair[1]).get_image()
		var aligned:=true
		var colors_differ:=false
		for y in 32:
			for x in 32:
				var p:=a.get_pixel(x,y)
				var q:=b.get_pixel(x,y)
				if p.a!=q.a: aligned=false
				if p!=q: colors_differ=true
		check(aligned and colors_differ,pair[0]+" and "+pair[1]+" share silhouette but distinct pigment")
	# Rations are three perforated hardtack cakes, dried fish and an apple.
	# Check ingredient-defining native witnesses, not the retired roast.
	var ration:=catalog.icon("food").get_image()
	var holes:=true
	for p in [Vector2i(7,6),Vector2i(11,5),Vector2i(14,5),Vector2i(9,8),Vector2i(13,7),Vector2i(16,7)]:
		holes=holes and ration.get_pixelv(p)==Color("503923") and ration.get_pixelv(p+Vector2i.RIGHT)==Color("a17c4d")
	var thin_rims:=true
	for y in [10,13,16]:
		thin_rims=thin_rims and ration.get_pixel(6,y)==Color("a17c4d") and ration.get_pixel(6,y+1).r8<=80
	check(holes and thin_rims and ration.get_pixel(6,12).r8>190 and ration.get_pixel(6,15).r8>190 and ration.get_pixel(4,10)==Color("503923") and ration.get_pixel(9,12)==Color("503923"),"Three separate one-texel hardtack rims, rotated under a perforated top face")
	check(ration.get_pixel(5,23)==Color("1b201a") and ration.get_pixel(5,22)==Color("c8b991") and ration.get_pixel(23,7).a==1. and ration.get_pixel(27,10).a==1. and ration.get_pixel(25,8).a==0. and ration.get_pixel(25,9).a==0.,"Dried fish has a distinct dark eye, dull skin and forked tail")
	check(ration.get_pixel(21,16)==Color("e7b276") and ration.get_pixel(27,18)==Color("944134") and ration.get_pixel(26,12)==Color("c09a64") and ration.get_pixel(25,13)==Color("986c42") and ration.get_pixel(24,14)==Color("67462d") and ration.get_pixel(24,15)==Color("352218") and ration.get_pixel(24,22).a==0.,"Rounded shaded apple has a distinct connected diagonal woody stalk and clear base")
	check(ration.get_pixel(27,13)==Color("849372") and ration.get_pixel(28,13)==Color("617657") and ration.get_pixel(26,13)==Color("394936") and ration.get_pixel(26,12)==Color("c09a64"),"Apple has a small attached sage leaf and brown stalk at the top")
	var ration_texels:Dictionary={}
	var count_corner:=true
	for y in 32:
		for x in 32:
			if ration.get_pixel(x,y).a>0.:
				ration_texels[Vector2i(x,y)]=true
				if x>=23 and y>=22:count_corner=false
	var ration_heap:Array[Vector2i]=[ration_texels.keys()[0]]
	ration_texels.erase(ration_heap[0])
	while not ration_heap.is_empty():
		var here:Vector2i=ration_heap.pop_back()
		for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var p:Vector2i=here+delta
			if ration_texels.erase(p):ration_heap.append(p)
	check(ration_texels.is_empty() and count_corner,"Rations form one connected opaque composite with a clear lower-right count corner")
	# The two meat icons retain their rough, weathered exposed bone.
	for id in ["raw_meat","cooked_meat"]:
		var food:=catalog.icon(id).get_image()
		var base_x:=4
		var bottom_y:=28
		var bottom:=0
		var support:=0
		var side_cap:=0
		var dim:=true
		for x in range(base_x,base_x+8):
			var pigment:=food.get_pixel(x,bottom_y)
			if pigment.a==1.:
				bottom+=1
				if food.get_pixel(x,bottom_y-1).a==1.: support+=1
				if pigment.get_luminance()>.5: dim=false
		for y in range(bottom_y-3,bottom_y-1):
			if food.get_pixel(base_x,y).a==1.: side_cap+=1
		var clear:=true
		for y in range(bottom_y-5,32):
			for x in range(3):
				if food.get_pixel(x,y).a>0.: clear=false
		for y in range(bottom_y+1,32):
			for x in range(13):
				if food.get_pixel(x,y).a>0.: clear=false
		check(bottom==3 and support==3 and side_cap==2 and dim and clear,id+" inset coarse bone, dim blunt end and clear margins")
	check(catalog.icon("gold")!=null and not Gear.ITEMS.has("gold") and not Gear.PROVISIONS.has("gold"),"gold coin-pile art is display-only, not an inventory item")
	# The old near-black underarm polygon covered much of the left cloth.
	# Require clean, readable interior drapery above and below the belt.
	var tunic:=catalog.icon("tunic").get_image()
	var dark_left_top:=0
	var dark_left_bottom:=0
	for x in range(10,14):
		for y in range(10,16):
			var c:=tunic.get_pixel(x,y)
			if c.a<1. or c.get_luminance()<.18: dark_left_top+=1
		for y in range(19,26):
			var c:=tunic.get_pixel(x,y)
			if c.a<1. or c.get_luminance()<.18: dark_left_bottom+=1
	check(dark_left_top==0 and dark_left_bottom<=2,"tunic left fabric has no contiguous black stain")
	# Mace and axe have matched, slightly lengthened shafts; the spear
	# remains unmistakably longer on the same native 45-degree grid.
	var mace:=catalog.icon("mace").get_image()
	var axe:=catalog.icon("battle_axe").get_image()
	var spans:Array[int]=[]
	for im in [mace,axe,catalog.icon("spear").get_image()]:
		var lo:=100
		var hi:=-100
		for y in range(32):
			for x in range(32):
				if im.get_pixel(x,y).a>0.:
					lo=mini(lo,x-y)
					hi=maxi(hi,x-y)
		spans.append(hi-lo)
	check(absi(spans[0]-spans[1])<=2,"Mace and axe have matching diagonal native length: "+str(spans))
	check(spans[0]>=35 and spans[1]>=35 and spans[2]>=maxi(spans[0],spans[1])+10,"Lengthened mace and axe remain shorter than spear: "+str(spans))
	check(mace.get_pixel(4,27).a==1. and mace.get_pixel(18,13).a==1. and axe.get_pixel(4,27).a==1.,"Extended hafts retain their connected heads")
	var head_edges:=true
	for i in range(6):
		if mace.get_pixel(13+i,14-i).a==0. or mace.get_pixel(18+i,17-i).a==0.:head_edges=false
	check(head_edges,"Long macehead sides remain parallel to the native 45-degree haft")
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
		# Retired entries remain readable in historical saves. Folded cowl
		# is now the same physical item, not an additional stock grant.
		if id in ["greatsword","copper_ring","hood_down","cloak_up"] and not gear.owns(id): continue
		check(displayed.has(id),id+" displayed in actual Equipment")
	check(displayed.has("hood_up") and not displayed.has("hood_down"),"One new stock cowl appears in the live menu")
	var raised_art:Texture2D=equipment.item_art.icon("hood_up")
	check(gear.toggle_cowl("hood_up"),"Existing cowl toggles into folded state")
	await process_frame
	await process_frame
	var folded_cells:Array=equipment.grid_cells.filter(func(cell):return cell.item_id=="hood_down")
	check(folded_cells.size()==1 and folded_cells[0].icon==raised_art and equipment.item_art.icon("hood_down")==raised_art,"Folded cowl displays the identical dyed raised icon in the real menu")
	check(displayed.has("cloak_down") and not displayed.has("cloak_up"),"One canonical lowered cloak appears in live menu")
	var cloak_folded:Texture2D=equipment.item_art.icon("cloak_down")
	check(gear.toggle_cloak("cloak_down"),"Canonical cloak raises into attached hood state")
	await process_frame
	await process_frame
	var raised_cloaks:Array=equipment.grid_cells.filter(func(cell):return cell.item_id=="cloak_up")
	check(raised_cloaks.size()==1 and raised_cloaks[0].icon==equipment.item_art.icon("cloak_up") and raised_cloaks[0].icon.get_image().get_data()!=cloak_folded.get_image().get_data(),"Raised cloak uses distinct correct dyed icon in actual Equipment")
	equipment.close()
	equipment.queue_free()
	await process_frame
	# Real inventory cells with 1 and multiple items, and actual count
	# positions. Every quantity is now pure white and bottom-right.
	var food_gear:=Gear.new()
	food_gear.add_to_backpack("raw_meat",2)
	food_gear.add_to_backpack("cooked_meat",1)
	food_gear.add_to_backpack("tunic")
	var food_menu=preload("res://equipment.gd").new()
	root.add_child(food_menu)
	food_menu.open(food_gear,false,{"food":3})
	await process_frame
	var food_counts:=0
	for cell in food_menu.grid_cells:
		if cell.item_id not in ["food","raw_meat","cooked_meat"]: continue
		var expected:int={"raw_meat":2,"cooked_meat":1,"food":3}[cell.item_id]
		check(cell.quantity==expected,cell.item_id+" real counted stack")
		var font:Font=cell.get_theme_default_font()
		var width:=font.get_string_size(str(cell.quantity),HORIZONTAL_ALIGNMENT_LEFT,-1,cell.quantity_font_size()).x
		var right_gap:float=cell.size.x-cell.quantity_origin().x-width
		check(right_gap>=4. and right_gap<6. and cell.quantity_origin().y>=cell.size.y-10. and cell.quantity_origin().y<=cell.size.y-8.,cell.item_id+" quantity bottom-right with native padding")
		check(cell.quantity_origin().x>=0. and cell.quantity_font_size()==14,cell.item_id+" quantity fits within the actual slot")
		check(cell.condition_fraction<0.,cell.item_id+" no condition bar on food")
		food_counts+=1
	check(food_counts==3,"all three food stacks shown in Equipment")
	var menu_theme=preload("res://menu_theme.gd")
	check(menu_theme.SLOT_QUANTITY_COLOR==Color.WHITE,"Shared quantity glyph is pure white")
	for n in ["1","42","1234"]:
		var slot:=Rect2(Vector2(18,620),Vector2(72,73))
		var pos:Vector2=menu_theme.slot_quantity_origin(slot,menu_theme.FONT,n)
		var width:float=menu_theme.FONT.get_string_size(n,HORIZONTAL_ALIGNMENT_LEFT,-1,menu_theme.SLOT_QUANTITY_SIZE).x
		check(pos.x>=slot.position.x and slot.end.x-pos.x-width>=4. and slot.end.x-pos.x-width<6. and pos.y>=slot.end.y-10. and pos.y<=slot.end.y-8.,"Loot quantity fits lower-right: "+n)
	if "--food-preview" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var screenshot:=root.get_texture().get_image()
		var path:=OS.get_environment("TEMP").path_join("food-icons-equipment.png")
		check(screenshot.save_png(path)==OK,"finished Equipment food screenshot")
		print("FOOD EQUIPMENT CAPTURE ",path)
	food_menu.close()
	food_menu.queue_free()
	await process_frame
	if "--icon-revision-preview" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		var sample:=Gear.new()
		for slot in sample.body:sample.body[slot]=""
		sample.body.under="tunic"
		for id in ["sword","spear","mace","halberd","battle_axe","torch","sealed_scroll","ring_gold","ring_silver","ring_bronze","ring_gold_ruby","ring_silver_sapphire","ring_bronze_heliotrope","cross_gold","cross_silver","cross_bronze","pendant_gold","pendant_silver","pendant_bronze_amber"]:
			sample.add_to_backpack(id)
		var art_menu=preload("res://equipment.gd").new()
		root.add_child(art_menu)
		art_menu.open(sample,false,{})
		await process_frame
		await process_frame
		var art_screenshot:=root.get_texture()
		await RenderingServer.frame_post_draw
		var screen_path:=OS.get_temp_dir().path_join("knightgame-revised-icons-eq.png")
		check(art_screenshot.get_image().save_png(screen_path)==OK,"Finished icon-comparison Equipment screenshot")
		art_menu.close()
		art_menu.queue_free()
		await process_frame
	print("Inventory art audit: ",checks," checks; ",failures," failures")
	quit(failures)
