extends SceneTree

const Jewel=preload("res://jewelry_art.gd")
const Gear=preload("res://equipment_data.gd")
const Art=preload("res://item_icons.gd")
const Rig=preload("res://wardrobe.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
var panel
var inv

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func alpha_hash(im:Image)->int:
	var alpha:=PackedByteArray()
	for y in im.get_height():
		for x in im.get_width():alpha.append(im.get_pixel(x,y).a8)
	return hash(alpha)

# Four-connected silhouette; intentional surface grain is internal pigment,
# and unsupported opaque specks cannot silently enter the baked atlas.
func connected_opaque(im:Image)->bool:
	var remaining:Dictionary={}
	for y in range(im.get_height()):
		for x in range(im.get_width()):
			if im.get_pixel(x,y).a>0.:remaining[Vector2i(x,y)]=true
	if remaining.is_empty():return false
	var seed:Vector2i=remaining.keys()[0]
	var queue:Array[Vector2i]=[seed]
	remaining.erase(seed)
	while not queue.is_empty():
		var at:Vector2i=queue.pop_back()
		for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q:Vector2i=at+delta
			if remaining.erase(q):queue.append(q)
	return remaining.is_empty()

func digest(im:Image)->String:
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(im.get_data())
	return h.finish().hex_encode()

func point(cell:Control)->Vector2:
	return cell.get_global_transform_with_canvas()*(cell.size*.5)

func mouse(at:Vector2,down:bool)->void:
	var button:=InputEventMouseButton.new()
	button.position=at
	button.global_position=at
	button.button_index=MOUSE_BUTTON_LEFT
	button.pressed=down
	root.push_input(button,true)

func mouse_move(at:Vector2)->void:
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)

func frames()->void:
	await process_frame
	await process_frame

func drag(id:String,index:int)->void:
	var source=panel.grid_cells.filter(func(c):return c.item_id==id)[0]
	var target=panel.grid_cells.filter(func(c):return c.destination=="accessories" and c.slot_index==index)
	# ItemCell exposes slot/index in current Equipment; fallback to the
	# deterministic accessory grid iteration if its control name changes.
	if target.is_empty():
		target=panel.grid_cells.filter(func(c):return c.destination=="accessories")
		target=[target[index]]
	var cell=target[0]
	source.get_parent().get_parent().ensure_control_visible(source)
	await frames()
	mouse(point(source),true)
	mouse_move(point(cell))
	check(is_instance_valid(panel.preview),"Actual drag started: "+id)
	mouse(point(cell),false)
	await frames()

func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await frames()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))==OK,"Actual framebuffer "+name)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var icons:=Art.new()
	var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://art/item_icons/jewelry_manifest.json"))
	var records:Array=manifest.items
	check(records.size()==198 and Jewel.STONES.size()==27,"Three metals, complete existing gem and stone inventory")
	var unique:Dictionary={}
	var alphas:Dictionary={}
	var owned:=Gear.new()
	for i in records.size():
		var rec:Dictionary=records[i]
		var id:String=rec.id
		var icon:=icons.icon(id)
		check(Jewel.index_of(id)==i and icon!=null and icon==icons.icon(id) and icon.get_size()==Vector2(32,32),"Runtime native icon and cache: "+id)
		if icon==null:continue
		var im:=icon.get_image()
		var rect:=im.get_used_rect()
		check(rect.position.x>=2 and rect.position.y>=2 and rect.end.x<=30 and rect.end.y<=30,"Native padded silhouette: "+id)
		check(connected_opaque(im),"No detached silhouette pixels: "+id)
		if Jewel.is_ring(id):
			var no_nubs:=true
			for y in range(2,30):
				for x in range(2,30):
					if im.get_pixel(x,y).a==0.:continue
					var neighbours:=0
					for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
						if im.get_pixelv(Vector2i(x,y)+delta).a>0.:neighbours+=1
					if neighbours<2:no_nubs=false
			check(no_nubs,"Rounded ring and thin shoulders have no lone edge tangents: "+id)
		var d:=digest(im)
		check(d==rec.rgba_sha256 and not unique.has(d),"Exact independent authored raster: "+id)
		unique[d]=true
		var shape:String=id.split("_")[0]
		if shape=="ring" and id.split("_",false,2).size()==3:shape="cabochon_ring"
		var a:=alpha_hash(im)
		if id.begins_with("pendant_rope_"):shape="rope_pendant"
		if not alphas.has(shape):alphas[shape]=a
		check(a==alphas[shape],"Same silhouette regardless of stone or metal: "+id)
		check(Gear.item_info(id).label==rec.label and Gear.item_info(id).slot=="accessories" and id in Gear.registered_ids() and not Gear.stackable(id),"Unique accessory catalog: "+id)
		owned.add_to_backpack(id)
	for metal in Jewel.METALS:
		var plain:=icons.icon("ring_"+metal).get_image()
		var mounted:=icons.icon("ring_"+metal+"_ruby").get_image()
		check(plain.get_pixel(16,15).a==0. and plain.get_pixel(15,4).a==0. and mounted.get_pixel(15,4).a==1.,"Plain wedding band has open aperture and no gem crown: "+metal)
		check(plain.get_pixel(20,23).get_luminance()>plain.get_pixel(15,26).get_luminance()+.1 and mounted.get_pixel(20,25).get_luminance()>mounted.get_pixel(15,28).get_luminance()+.1,"Both ring types show the same reflected far-side inner wall: "+metal)
		for pendant in ["pendant_"+metal,"pendant_"+metal+"_ruby","cross_"+metal]:
			var im:=icons.icon(pendant).get_image()
			check(im.get_pixel(15,2).a==1. and im.get_pixel(13,2).a==0. and im.get_pixel(20,2).a==0. and im.get_pixel(16,8).a==1. and im.get_pixel(25,23).a==1. and im.get_pixel(17,12).a==0. and im.get_pixel(24,17).a==0.,"Floppy closed chain follows reference outer and inner arcs: "+pendant)
		var cross:=icons.icon("cross_"+metal).get_image()
		check(cross.get_pixel(10,18).a==1. and cross.get_pixel(6,22).a==1. and cross.get_pixel(14,22).a==1. and cross.get_pixel(5,22).a==0. and cross.get_pixel(15,22).a==0. and cross.get_pixel(10,29).a==1. and cross.get_pixel(7,26).a==0.,"Latin cross has three equal 4px arms and elongated 7px lower arm: "+metal)
	for gem in Jewel.STONES:
		var id:String="pendant_rope_"+gem
		var cord:=icons.icon(id).get_image()
		check(not Jewel.is_ring(id) and cord.get_pixel(15,2).a==1. and cord.get_pixel(13,2).a==0. and cord.get_pixel(20,2).a==0. and cord.get_pixel(16,8).a==1. and cord.get_pixel(25,23).a==1. and cord.get_pixel(17,12).a==0. and cord.get_pixel(9,17).a==1.,"Rope pendant has asymmetric chain loop and physical knot: "+id)
	# For both jewellery styles the lower-left pendant occupies the
	# smaller native 12px-wide region; polished unmounted stones share
	# their round silhouette and never acquire a metal embedding.
	var metal_disk:=icons.icon("pendant_gold").get_image()
	var bare_disk:=icons.icon("pendant_rope_ruby").get_image()
	var metal_width:=0
	var bare_width:=0
	for x in range(20):
		metal_width+=int(metal_disk.get_pixel(x,23).a>0.)
		bare_width+=int(bare_disk.get_pixel(x,23).a>0.)
	check(metal_width<=14 and metal_width>=11 and bare_width<=12 and bare_width>=10,"Reduced metal face and oval unmounted specimen width")
	var same_loop:=true
	for y in range(2,16):
		for x in range(32):
			if metal_disk.get_pixel(x,y).a!=bare_disk.get_pixel(x,y).a:same_loop=false
	check(same_loop,"Textile and metal use identical reference path")
	var cord_loadout:=Gear.new()
	for i in range(Jewel.STONES.size()):
		if i>=14:break
		var id:String="pendant_rope_"+Jewel.STONES[i]
		cord_loadout.add_to_backpack(id)
		check(cord_loadout.move_to(id,"accessories",i),"Cord pendants have no type cap: "+id)
	check(cord_loadout.legal_loadout(),"Fourteen cord pendants are a legal loadout")
	check(owned.backpack.size()==198 and Jewel.is_ring("copper_ring") and not Jewel.is_ring("ring_gold_fake"),"Legacy ring recognized; no invalid IDs")
	var saved:=Gear.new()
	Store.restore_inventory(saved,Store.export_inventory(owned))
	check(saved.backpack==owned.backpack,"All 198 owned jewelry IDs round-trip")
	for id in Jewel.STONES:check(Gear.MATERIALS.has(id),"Existing specimen preserved: "+id)
	# Real EQ scroll and all items/caches. Existing non-jewelry registry
	# precedes jewelry in the item-spawner grid.
	check(Gear.registered_ids().find("ruby")<Gear.registered_ids().find("ring_bronze"),"Original picker order retained ahead of jewelry")
	panel=preload("res://equipment.gd").new()
	root.add_child(panel)
	for slot in saved.body:saved.body[slot]=""
	saved.body.under="tunic"
	panel.open(saved,false,{})
	await frames()
	var cells:Array=panel.grid_cells.filter(func(c):return Jewel.index_of(c.item_id)>=0)
	check(cells.size()==198 and cells.all(func(c):return c.icon==panel.item_art.icon(c.item_id) and c.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST),"All real Equipment cells use native jewelry images")
	var scroll:ScrollContainer=panel.backpack_area.get_child(0)
	check(scroll.get_v_scroll_bar().max_value>scroll.get_v_scroll_bar().page,"Expanded backpack remains scrollable")
	panel.close()
	panel.queue_free()
	await frames()
	# Exercise real input and transactional cap on representative IDs.
	inv=Gear.new()
	for slot in inv.body:inv.body[slot]=""
	inv.body.under="tunic"
	var rings:Array[String]=[]
	for rec in records:
		if Jewel.is_ring(rec.id):rings.append(rec.id)
	for k in range(12):inv.add_to_backpack(rings[k])
	for pendant in ["cross_bronze","cross_silver","cross_gold","pendant_bronze","pendant_gold","pendant_silver"]:
		inv.add_to_backpack(pendant)
	for k in 10:check(inv.move_to(rings[k],"accessories",k),"Equip ring %d"%(k+1))
	check(inv.legal_loadout(),"Ten rings legal")
	var prior:=Store.export_inventory(inv)
	check(not inv.can_move_to(rings[10],"accessories",10) and not inv.move_to(rings[10],"accessories",10) and Store.export_inventory(inv)==prior,"Eleventh ring rejected without any mutation")
	panel=preload("res://equipment.gd").new()
	root.add_child(panel)
	panel.open(inv,false,{})
	await frames()
	await drag(rings[10],10)
	check(Store.export_inventory(inv)==prior,"Real UI drag cannot equip eleventh ring")
	await drag(rings[10],0)
	check(Jewel.ring_count(inv.accessories)==10 and inv.accessories[0]==rings[10] and inv.location(rings[0])=="backpack","A ring replacing another ring is allowed")
	check(inv.move_to("cross_bronze","accessories",10) and inv.move_to("cross_silver","accessories",11) and inv.move_to("cross_gold","accessories",12) and inv.move_to("pendant_gold","accessories",13),"Four pendants coexist with ten rings")
	check(Jewel.equipped_cross(inv.accessories)=="gold","Highest-value gold cross wins actual worn loadout")
	for ordering in [["cross_bronze","cross_silver","cross_gold"],["cross_gold","cross_bronze","cross_silver"],["cross_silver","cross_gold","cross_bronze"]]:
		check(Jewel.equipped_cross(ordering)=="gold","Gold wins independent of attachment ordering")
	check(Jewel.equipped_cross(["cross_bronze","cross_silver"])=="silver" and Jewel.equipped_cross(["cross_silver","cross_bronze"])=="silver","Silver wins against bronze in either order")
	check(Jewel.equipped_cross(["pendant_gold","cross_bronze"])=="bronze","Only worn Latin crosses participate")
	await frames()
	await capture("knightgame-jewelry-eq")
	var loaded:=Gear.new()
	Store.restore_inventory(loaded,Store.export_inventory(inv))
	check(loaded.accessories==inv.accessories and loaded.backpack==inv.backpack,"Worn ring and pendant slots round-trip")
	# Imported accidental over-cap data must preserve the extra item, while
	# preventing a permanently illegal loadout.
	var invalid:=Store.export_inventory(inv)
	var acc:Array=invalid.accessories
	acc.append(rings[11])
	invalid.accessories=acc
	var repaired:=Gear.new()
	Store.restore_inventory(repaired,invalid)
	check(Jewel.ring_count(repaired.accessories)==10 and repaired.location(rings[11])=="backpack","Legacy over-cap import stows instead of deleting the extra ring")
	panel.close()
	panel.queue_free()
	await frames()
	if DisplayServer.get_name()!="headless":
		# Present a varied finished set, rather than a repetitive cap-test
		# loadout. This is the actual game Equipment window at native pitch.
		var sample:=Gear.new()
		for slot in sample.body:sample.body[slot]=""
		sample.body.under="tunic"
		var chosen:=["ring_gold_ruby","ring_silver_diamond","ring_bronze_emerald","ring_gold_onyx","ring_silver_amethyst","ring_bronze_agate","ring_gold_amber","ring_silver_haematite","ring_bronze_pontica","ring_gold_sardonyx","cross_gold","cross_silver","cross_bronze","pendant_silver_heliotrope"]
		for i in chosen.size():
			sample.add_to_backpack(chosen[i])
			sample.move_to(chosen[i],"accessories",i)
		for gem in ["diamond","sapphire","heliotrope","coral","agate","bezoar","haematite"]:
			sample.add_to_backpack("pendant_rope_"+gem)
		for r in records:
			if str(r.id).begins_with("pendant_silver") or str(r.id) in ["ring_bronze","ring_silver","ring_gold","pendant_bronze","pendant_gold","pendant_gold_turquoise","pendant_bronze_jasper","pendant_gold_topaz"]:
				sample.add_to_backpack(r.id)
		panel=preload("res://equipment.gd").new()
		root.add_child(panel)
		panel.open(sample,false,{})
		await frames()
		var move:=InputEventMouseMotion.new()
		move.position=Vector2(50,50)
		move.global_position=move.position
		root.push_input(move,true)
		panel.tooltip.hide()
		await capture("knightgame-jewelry-eq-gallery")
		panel.close()
		panel.queue_free()
		await frames()
	# Audit per-pose actual shared Wardrobe rendering (native pigment and
	# metallic relief), including armor occlusion and handedness symmetry.
	var rig:=Rig.new()
	var gear:=Gear.new()
	for slot in gear.body:gear.body[slot]=""
	var metal_digests:Dictionary={}
	for garment in ["","tunic"]:
		gear.body.under=garment
		for heading in range(8):
			for clip in ["Idle","Walk","Guard","Jab","AtEase","Pray","Sit"]:
				for frame in ([0,3] if clip=="Walk" else [0]):
					gear.body.right_arm="sword" if clip=="AtEase" or clip=="Jab" else ""
					rig.look=Rig.DEFAULT.duplicate()
					rig.equip(gear.body,[])
					rig.render(clip,frame,heading)
					var bare:Image=rig.pixels.duplicate()
					for metal in Jewel.METALS:
						rig.equip(gear.body,["cross_"+metal])
						rig.render(clip,frame,heading)
						var changed:=0
						var metal_response:=true
						var silhouette:=true
						var box:Rect2i=bare.get_used_rect().merge(rig.pixels.get_used_rect())
						for y in range(box.position.y,box.end.y):
							for x in range(box.position.x,box.end.x):
								var px:=rig.pixels.get_pixel(x,y)
								var old:Color=bare.get_pixel(x,y)
								if old.a!=px.a:silhouette=false
								if px!=old:
									changed+=1
									metal_response=metal_response and rig.relief.get_pixel(x,y).r>.12
						# Exactly rear-facing headings do not show hanging jewelry.
						var rear:bool=Vector2.from_angle(heading*TAU/8.).y<-.3
						var allowed_hidden:bool=clip in ["Guard","Pray","Jab","AtEase"]
						check(silhouette and metal_response and (changed==0 if rear else changed>0 or allowed_hidden),"%s %s %d %d %s native cross depth and material"%[garment,clip,heading,frame,metal])
						if heading==2 and clip=="Idle":metal_digests[metal]=digest(rig.pixels)
	# All exposed base clothing receives the equipped pendant; religious
	# embroidery is still present, but a personal cassock cross replaces
	# rather than duplicates the built-in decoration.
	for garment in ["tattered_robes","habit_black","habit_brown","habit_white","cassock","bishop_vestments"]:
		for heading in range(8):
			gear.body.under=garment
			gear.body.right_arm=""
			rig.equip(gear.body,[])
			rig.render("Idle",0,heading)
			var baseline:Image=rig.pixels.duplicate()
			rig.equip(gear.body,["cross_silver"])
			rig.render("Idle",0,heading)
			var altered:=0
			var metallic:=0
			var bounds:=rig.pixels.get_used_rect().merge(baseline.get_used_rect())
			for y in range(bounds.position.y,bounds.end.y):
				for x in range(bounds.position.x,bounds.end.x):
					if rig.pixels.get_pixel(x,y)!=baseline.get_pixel(x,y):
						altered+=1
						if rig.relief.get_pixel(x,y).r>.12:metallic+=1
			var rear:bool=Vector2.from_angle(heading*TAU/8.).y<-.3
			check(rig.pixels.get_used_rect()==baseline.get_used_rect() and (altered==0 if rear else metallic>0),"Exposed base %s shows equipped cross in heading %d"%[garment,heading])
	check(metal_digests.values().size()==3 and metal_digests.silver!=metal_digests.gold and metal_digests.bronze!=metal_digests.gold and metal_digests.bronze!=metal_digests.silver,"Distinct visible world cross pigments")
	for worn in [{"padding":"gambeson"},{"mail_layer":"mail"},{"chest":"chestplate"},{"head":"helmet"},{"hood":"cap"},{"coif_layer":"coif"},{"outer":"surcoat"}]:
		for slot in gear.body:gear.body[slot]=""
		gear.body.under="tunic"
		for slot in worn:gear.body[slot]=worn[slot]
		rig.equip(gear.body,[])
		rig.render("Idle",0,2)
		var before:=digest(rig.pixels)
		rig.equip(gear.body,["cross_gold"])
		rig.render("Idle",0,2)
		check(before==digest(rig.pixels),"Cross hidden under "+str(worn))
	if DisplayServer.get_name()!="headless":
		change_scene_to_file("res://game_flow.tscn")
		await frames()
		var flow=current_scene
		flow.open_destination("expedition")
		await frames()
		var demo=flow.active
		demo.store.directory="user://jewelry-dungeon-audit"
		demo.seed_text="42"
		demo._start_run()
		demo._enter_floor(0)
		await frames()
		var game=demo.stage
		game.set_process(false)
		game.set_physics_process(false)
		game.enemies.clear()
		game.impulse=Vector2.ZERO
		game.player=game._resolve_player(game.plan.camp+Vector2(62,24))
		game.settings.global_light=.15
		game.ease.reset()
		game.aimed=true
		game.direction=Vector2.DOWN
		game.mouse_in_window=false
		game.clock=2.2
		for slot in game.inventory.body:game.inventory.body[slot]=""
		game.inventory.body.under="tunic"
		game.inventory.set_condition("lantern",1.,false)
		var stage_hash:Dictionary={}
		for metal in Jewel.METALS:
			game.inventory.accessories.assign(["lantern","cross_"+metal])
			game._process(0.)
			game.painting.queue_redraw()
			await frames()
			check(game.painting.knight.look.get("cross_pendant","")==metal,"Actual dungeon equipment snapshot "+metal)
			stage_hash[metal]=digest(game.painting.knight.pixels)
			await capture("knightgame-cross-"+metal+"-dungeon")
		game.inventory.accessories.assign(["lantern","cross_bronze","cross_silver","cross_gold"])
		game._process(0.)
		game.painting.queue_redraw()
		await frames()
		check(game.painting.knight.look.get("cross_pendant","")=="gold" and digest(game.painting.knight.pixels)==stage_hash.gold,"Actual multi-cross dungeon render matches highest value gold")
		check(stage_hash.bronze!=stage_hash.silver and stage_hash.silver!=stage_hash.gold,"Actual dungeon raster distinguishes metals")
		for garment in ["tattered_robes","habit_black","bishop_vestments","cassock"]:
			game.inventory.body.under=garment
			game.inventory.accessories.assign(["lantern","cross_silver"])
			game._process(0.)
			game.painting.queue_redraw()
			await frames()
			check(game.painting.knight.cross_visible(),"Actual visible base garment pendant "+garment)
			await capture("knightgame-cross-silver-"+garment+"-dungeon")
	print("Jewelry audit: ",checks," checks, failures ",failures)
	quit(failures)