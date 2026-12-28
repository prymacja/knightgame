extends SceneTree

const Jewel=preload("res://jewelry_art.gd")
const Gear=preload("res://equipment_data.gd")
const Rig=preload("res://wardrobe.gd")
const Store=preload("res://expedition/run_store.gd")
const Wilderness=preload("res://expedition/wilderness_layout.gd")
var checks:=0
var failures:=0
var output:=""
func _initialize()->void:
	run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func digest(im:Image)->int:
	return hash(im.get_data())

func silhouette_equal(a:Image,b:Image)->bool:
	var rect:=a.get_used_rect().merge(b.get_used_rect())
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if a.get_pixel(x,y).a8!=b.get_pixel(x,y).a8:return false
	return true

func paired(a:Image,b:Image)->bool:
	return silhouette_equal(a,b)

func gem_pixels(im:Image,color:Color)->int:
	var count:=0
	var rect:=im.get_used_rect()
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if im.get_pixel(x,y).to_rgba32()==color.to_rgba32():count+=1
	return count

func frames()->void:
	await process_frame
	await process_frame

func capture(name:String)->void:
	await frames()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK,"Actual framebuffer: "+name)

func run()->void:
	output=OS.get_temp_dir().path_join("knightgame-gem-pendant")
	DirAccess.make_dir_recursive_absolute(output)
	var gear:=Gear.new()
	for slot in gear.body:gear.body[slot]=""
	gear.body.under="tunic"
	var rig:=Rig.new()
	var swatches:Dictionary={}
	var gemstone_ids:Array[String]=[]
	for gem:String in Jewel.STONES:
		var color:=Color(Jewel.WORLD_GEMS[gem])
		var baked:=Jewel.icon("pendant_gold_"+gem).get_image()
		var source_found:=false
		for y in range(19,28):
			for x in range(6,16):
				if Vector2((x-10.5)/4.3,(y-23.)/4.3).length_squared()<=.8 and baked.get_pixel(x,y).to_rgba32()==color.to_rgba32():source_found=true
		check(source_found and not swatches.has(color.to_rgba32()),"Distinct representative polished stone source: "+gem)
		swatches[color.to_rgba32()]=true
		for mount:String in Jewel.METALS+["rope"]:
			var id:="pendant_"+mount+"_"+gem
			gemstone_ids.append(id)
			check(Jewel.is_gem_pendant(id) and Gear.item_info(id).slot=="accessories","Catalog and native world painter: "+id)
			var box:=Vector2i(16,16)
			for heading in range(8):
				var ink:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
				var surface:=ink.duplicate()
				var fore:=Vector2.from_angle(heading*TAU/8.)
				var j:Dictionary={"fore":fore,"torso":Vector2.ZERO,"neck":Vector2(fore.x,-5.)}
				Jewel.draw_gem(ink,surface,box,j,id)
				var hidden:=fore.y<-.3
				check(ink.get_used_rect().has_area()!=hidden and paired(ink,surface) and gem_pixels(ink,color)==(0 if hidden else 1),"Direction, exact core and material alpha %s %d"%[id,heading])
				if hidden:continue
				var center:=box+Vector2i(roundi(fore.x*1.5) if absf(fore.x)<=.95 else roundi(signf(fore.x)*3.),1)
				check(ink.get_pixelv(center).to_rgba32()==color.to_rgba32() and surface.get_pixelv(center).to_rgba32()==Jewel.GEM_MAT.to_rgba32(),"Native face and non-emissive material %s %d"%[id,heading])
				check(ink.get_pixelv(center+Vector2i.UP).a==1. and ink.get_pixelv(center+Vector2i.DOWN).a==1. and (absf(fore.x)>.95 or ink.get_pixelv(center+Vector2i.LEFT).a==1. and ink.get_pixelv(center+Vector2i.RIGHT).a==1.),"Profile edge or four-cell setting "+id)
				if mount=="rope":
					var metal_free:=true
					for y in range(ink.get_used_rect().position.y,ink.get_used_rect().end.y):
						for x in range(ink.get_used_rect().position.x,ink.get_used_rect().end.x):
							if surface.get_pixel(x,y).a>0. and surface.get_pixel(x,y).to_rgba32()==Jewel.MAT.to_rgba32():metal_free=false
					check(metal_free,"Cord retains bare gem, no metal "+id)
			# Actual modular rig: all catalog variants must render the exact
			# single source color in the exposed chest, at native pixel pitch.
			rig.equip(gear.body,[id])
			rig.render("Idle",0,2)
			check(rig.look.get("gem_pendant","")==id and rig.gem_visible() and gem_pixels(rig.pixels,color)>0 and paired(rig.pixels,rig.relief), "Production Wardrobe "+id)
	check(gemstone_ids.size()==108 and swatches.size()==27,"27 polished stones x 4 mountings")
	var normal:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	var mirrored:=normal.duplicate()
	var normals_mat:=normal.duplicate()
	var mirrored_mat:=normal.duplicate()
	var anchor:=Vector2i(16,16)
	var joints:Dictionary={"fore":Vector2.DOWN,"torso":Vector2.ZERO,"neck":Vector2.UP*5.}
	Jewel.draw_gem(normal,normals_mat,anchor,joints,"pendant_gold_ruby")
	Jewel.draw_gem(mirrored,mirrored_mat,anchor,joints,"pendant_gold_ruby",true)
	check(normal.get_pixelv(anchor+Vector2i(-1,1)).get_luminance()>normal.get_pixelv(anchor+Vector2i(1,1)).get_luminance() and mirrored.get_pixelv(anchor+Vector2i(1,1)).to_rgba32()==normal.get_pixelv(anchor+Vector2i(-1,1)).to_rgba32(),"Reflected-handed rig retains upper-left setting lighting")
	# Equip actual physical catalog items and round-trip saved state, including
	# the four mounts and price order independent of the accessory cells.
	var accessory_slot:=0
	for id in ["cross_gold","cross_silver","pendant_silver_ruby","pendant_gold_emerald","pendant_rope_diamond"]:
		gear.add_to_backpack(id)
		check(gear.move_to(id,"accessories",accessory_slot),"Physical inventory equip "+id)
		accessory_slot+=1
	var restored:=Gear.new()
	Store.restore_inventory(restored,Store.export_inventory(gear))
	check(restored.accessories==gear.accessories,"Saved necklace loadout unchanged")
	for acc in [restored.accessories,restored.accessories.duplicate()]:
		acc.reverse()
		rig.equip(restored.body,acc)
		check(rig.look.get("gem_pendant","")=="pendant_gold_emerald" and not rig.look.has("cross_pendant"),"Only highest-price necklace independent of cell order")
	rig.equip(gear.body,["cross_gold","pendant_silver_ruby","pendant_rope_diamond"])
	check(rig.look.get("cross_pendant","")=="gold" and not rig.look.has("gem_pendant"),"More valuable cross wins")
	rig.equip(gear.body,["cross_silver","cross_bronze","pendant_bronze_ruby"])
	check(rig.look.get("gem_pendant","")=="pendant_bronze_ruby","Higher gem price wins over cheaper metal-cross")
	for acc in [["cross_silver","pendant_bronze_amber"],["pendant_bronze_amber","cross_silver"]]:
		rig.equip(gear.body,acc)
		check(rig.look.get("cross_pendant","")=="silver","Cross retained when competing with lower-price gem")
	rig.equip(gear.body,["cross_silver","pendant_bronze_ruby","pendant_silver_amber"])
	check(rig.look.get("gem_pendant","")=="pendant_bronze_ruby","Tied gems use stable catalog order")
	rig.equip(gear.body,["cross_gold","pendant_gold"])
	check(rig.look.get("cross_pendant","")=="gold","Existing plain disk and cross behavior unchanged")
	rig.equip(gear.body,[])
	check(not rig.look.has("cross_pendant") and not rig.look.has("gem_pendant"),"Unequip clears all visible accessory state")
	# Single native decorative plate over all currently equippable body types
	# and base garments; armor and headgear retain prior cross occlusion.
	for body_type in ["human","cynocephalus","skeleton"]:
		rig.look=Rig.DEFAULT.duplicate()
		if body_type=="cynocephalus":rig.look.cynocephalus=true
		elif body_type=="skeleton":rig.look.skeleton=true
		for garment in ["","tunic","tattered_robes","habit_black","habit_brown","habit_white","cassock","bishop_vestments","habit"]:
			for slot in gear.body:gear.body[slot]=""
			gear.body.under=garment
			for heading in range(8):
				rig.equip(gear.body,[])
				rig.render("Idle",0,heading)
				var bare:=rig.pixels.duplicate()
				var bare_digest:=digest(bare)
				rig.equip(gear.body,["pendant_gold_ruby"])
				rig.render("Idle",0,heading)
				var rear:=Vector2.from_angle(heading*TAU/8.).y<-.3
				var outline_ok:bool=bare.get_used_rect()==rig.pixels.get_used_rect() if rig.bare_bones() else silhouette_equal(bare,rig.pixels)
				check(paired(rig.pixels,rig.relief) and outline_ok and (digest(rig.pixels)==bare_digest if rear else digest(rig.pixels)!=bare_digest),"%s %s heading %d chest layer and unchanged outline"%[body_type,garment,heading])
	# Skeleton assembly uses the same canonical idle part page. Rendering
	# the scattered heap first must not poison its later assembled cache.
	var skeleton_a:=Rig.new()
	var skeleton_b:=Rig.new()
	skeleton_a.share_parts=false
	skeleton_b.share_parts=false
	skeleton_a.look.skeleton=true
	skeleton_b.look.skeleton=true
	for slot in gear.body:gear.body[slot]=""
	gear.body.under="tunic"
	skeleton_a.equip(gear.body,["pendant_gold_ruby"])
	skeleton_b.equip(gear.body,["pendant_gold_ruby"])
	for heading in range(8):
		skeleton_a.render("Idle",0,heading)
		skeleton_b.render("Reanimate",0,heading)
		skeleton_b.render("Idle",0,heading)
		check(digest(skeleton_a.pixels)==digest(skeleton_b.pixels) and digest(skeleton_a.relief)==digest(skeleton_b.relief),"Assembled skeleton necklace cache independent of first pose "+str(heading))
	rig.look=Rig.DEFAULT.duplicate()
	for worn in [{"padding":"gambeson"},{"mail_layer":"mail"},{"chest":"chestplate"},{"chest":"reinforced_cuirass"},{"head":"helmet"},{"hood":"cap"},{"coif_layer":"coif"},{"outer":"surcoat"}]:
		for slot in gear.body:gear.body[slot]=""
		gear.body.under="tunic"
		for slot in worn:gear.body[slot]=worn[slot]
		for heading in range(8):
			rig.equip(gear.body,[])
			rig.render("Idle",0,heading)
			var before:=digest(rig.pixels)
			var relief_before:=digest(rig.relief)
			rig.equip(gear.body,["pendant_gold_ruby"])
			rig.render("Idle",0,heading)
			check(not rig.gem_visible() and before==digest(rig.pixels) and relief_before==digest(rig.relief),"Concealed by %s heading %d"%[str(worn),heading])
	for slot in gear.body:gear.body[slot]=""
	gear.body.under="tunic"
	for clip in ["Walk","Guard","Jab","AtEase","Pray","Sit","Fall","ThrowRight","ThrowLeft"]:
		var frame_count:int=Rig.HUMAN_FALL_FRAMES if clip=="Fall" else Rig.REST_CLIPS.get(clip,Rig.CLIPS.get(clip,8))
		for heading in range(8):
			for frame in (range(frame_count) if clip=="Fall" else [0,maxi(0,frame_count/2),maxi(0,frame_count-1)]):
				gear.body.right_arm="sword" if clip in ["Guard","Jab","AtEase"] else ""
				gear.body.left_arm="shield" if clip=="Guard" else ""
				rig.equip(gear.body,[])
				rig.render(clip,frame,heading)
				var before:=rig.pixels.duplicate()
				rig.equip(gear.body,["pendant_gold_ruby"])
				rig.render(clip,frame,heading)
				check(paired(rig.pixels,rig.relief) and silhouette_equal(before,rig.pixels),"Moving neckline never adds a silhouette spike, %s %d %d"%[clip,frame,heading])
	# Real playable entry point and final rendered views, not a mockup.
	if DisplayServer.get_name()!="headless":
		change_scene_to_file("res://game_flow.tscn")
		await frames()
		var flow=current_scene
		flow.open_destination("expedition")
		await frames()
		var demo=flow.active
		demo.store.directory="user://gem-pendant-dungeon-audit"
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
		game.settings.distance=6.
		game.zoom_distance=-1.
		game._set_distance(1.)
		root.warp_mouse(root.size*.8)
		game.ease.reset()
		game.aimed=true
		game.direction=Vector2.DOWN
		game.mouse_in_window=false
		game.clock=2.2
		for slot in game.inventory.body:game.inventory.body[slot]=""
		game.inventory.body.under="tunic"
		game.inventory.set_condition("lantern",1.,false)
		for row in [["pendant_gold_ruby","tunic",Vector2.DOWN],["pendant_silver_sapphire","cassock",Vector2.DOWN],["pendant_bronze_emerald","habit_white",Vector2(1,1).normalized()],["pendant_rope_amber","tattered_robes",Vector2.DOWN]]:
			var id:String=row[0]
			game.inventory.body.under=row[1]
			game.direction=row[2]
			game.inventory.accessories.assign(["lantern",id])
			game._process(0.)
			game.painting.queue_redraw()
			await frames()
			check(game.painting.knight.look.get("gem_pendant","")==id and game.painting.knight.gem_visible(),"Live dungeon equip "+id)
			await capture(id+"-dungeon")
			var pose:Image=game.painting.knight.pixels
			pose.get_region(pose.get_used_rect()).save_png(output.path_join(id+"-native.png"))
		game.inventory.body.under="tunic"
		game.inventory.body.padding="gambeson"
		game.inventory.accessories.assign(["lantern","pendant_gold_ruby"])
		game._process(0.)
		game.painting.queue_redraw()
		await frames()
		check(not game.painting.knight.gem_visible(),"Live armor hides gem")
		await capture("pendant-hidden-under-armor")
		# Repeat the representative exposed materials under the actual noon
		# sun renderer, with no lantern and no CRT or shader modification.
		demo.run.minutes=720.
		demo._enter_wilderness({"seed":42,"terrain":"plains","approach":Vector2.RIGHT,"wildlife_pool_v2":true,"outdoor_props_v3":true,"state":Wilderness.state(),"return_position":Vector2.ZERO,"return_zoom":1},"entry")
		await frames()
		game=demo.stage
		game.set_process(false)
		game.set_physics_process(false)
		game.enemies.clear()
		game.ease.reset()
		game.settings.distance=6.
		game.zoom_distance=-1.
		game._set_distance(1.)
		game.aimed=true
		game.mouse_in_window=false
		root.warp_mouse(root.size*.8)
		for slot in game.inventory.body:game.inventory.body[slot]=""
		for row in [["pendant_gold_ruby","tunic",Vector2.DOWN],["pendant_silver_sapphire","cassock",Vector2.DOWN],["pendant_bronze_emerald","habit_white",Vector2(1,1).normalized()],["pendant_rope_amber","tattered_robes",Vector2.DOWN]]:
			var id:String=row[0]
			game.inventory.body.under=row[1]
			game.direction=row[2]
			game.inventory.accessories.assign([id])
			game._process(0.)
			game.painting.queue_redraw()
			await frames()
			check(game.painting.knight.look.get("gem_pendant","")==id and game.painting.knight.gem_visible(),"Live outdoor equip "+id)
			await capture(id+"-outdoors")
	print("Gem pendant audit: ",checks," checks, ",failures," failures")
	quit(failures)
