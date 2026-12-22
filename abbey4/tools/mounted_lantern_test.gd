extends SceneTree

# Actual equipment, rig and expedition entry points. Run after the hand-pair
# validation changes, which permit lantern equipment in the accessory grid.
const Rig=preload("res://wardrobe.gd")
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
var failures:=0

func check(ok:bool, words:String)->void:
	print("PASS " if ok else "FAIL ",words)
	if not ok: failures+=1

func hot_count(rig:Rig)->int:
	var count:=0
	var box:Rect2i=rig.relief.get_used_rect()
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var color:Color=rig.relief.get_pixel(x,y)
			if color.a>.5 and color.b>.99 and color.g<.08: count+=1
	return count

func write_preview(rig:Rig)->void:
	# Four rows: idle, guard, strike, extinguished idle. Heading E to NE.
	var image:=Image.create_empty(8*72,4*72,false,Image.FORMAT_RGBA8)
	image.fill(Color("241f1a"))
	var crop:=Rect2i(Rig.ANCHOR-Vector2i(36,64),Vector2i(72,72))
	rig.look=Rig.DEFAULT.duplicate()
	rig.lantern_mounted=true
	for row in 4:
		rig.lantern_lit=row!=3
		for heading in 8:
			rig.render(["Idle","Guard","Across","Idle"][row],[0,0,6,0][row],heading)
			image.blit_rect_mask(rig.pixels,rig.pixels,crop,Vector2i(heading*72,row*72))
	image.resize(image.get_width()*4,image.get_height()*4,Image.INTERPOLATE_NEAREST)
	image.save_png(OS.get_temp_dir().path_join("mounted-lantern-preview.png"))

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var gear:=Gear.new()
	gear.add_to_backpack("lantern")
	gear.set_condition("lantern",.8,false)
	gear.burn_lights(Gear.LANTERN_SECONDS*.2)
	check(is_equal_approx(gear.condition_of("lantern"),.8),"A packed lantern consumes no oil")
	check(gear.move("lantern","accessories") and gear.lantern_mounted() and gear.body.right_arm=="sword" and gear.body.left_arm=="shield","Mount the lantern through the actual accessory transaction without occupying either hand")
	gear.burn_lights(Gear.LANTERN_SECONDS*.25)
	check(is_equal_approx(gear.condition_of("lantern"),.55) and gear.has_torch_equipped() and not gear.light_in_hands(),"Worn lantern consumes exactly the common oil rate and provides light")
	gear.move("shield","backpack")
	check(not gear.has_weak_guard() and gear.can_attack(),"Back mount does not create a nonexistent off-hand guard")
	gear.move("shield","left_arm")
	gear.burn_lights(Gear.LANTERN_SECONDS)
	check(gear.lantern_mounted() and gear.condition_of("lantern")==0. and not gear.has_torch_equipped(),"An empty mounted lantern retains its accessory slot and extinguishes")
	check(gear.refill_lantern() and gear.has_torch_equipped(),"Refilling the mounted lantern restores emission")
	gear.set_condition("lantern",.5,false)
	var restored:=Gear.new()
	Store.restore_inventory(restored,Store.export_inventory(gear))
	check(restored.lantern_mounted() and restored.location("lantern")=="accessories" and restored.body==gear.body and is_equal_approx(restored.condition_of("lantern"),.5),"Mounted slot and remaining oil survive inventory serialization")
	check(restored.move("lantern","backpack") and not restored.lantern_mounted() and not restored.has_torch_equipped(),"Returning the lamp to the backpack removes the backpost and light")
	check(restored.move("lantern","left_arm") and restored.light_in_hands() and not restored.lantern_mounted(),"Handheld variant still equips normally on the same unique item")
	# The overhead fixture uses one native 144x162 actor plane. Its glow has
	# the exact hot material code consumed by the ordinary hero light shader.
	var rig:=Rig.new()
	var pose_count:=0
	var failure_count:=0
	var visible_mounted:=0
	var occluded_mount:=0
	var geometry_failures:=0
	for mirror_arms in [false,true]:
		rig.look=Rig.DEFAULT.duplicate()
		rig.look.right_arm="shield" if mirror_arms else "sword"
		rig.look.left_arm="sword" if mirror_arms else "shield"
		rig.lantern_mounted=true
		rig.lantern_lit=true
		for heading in 8:
			for clip:String in Rig.CLIPS:
				# Every active native frame, including aerial/recovery/fall.
				for frame in int(Rig.CLIPS[clip]):
					rig.render(clip,frame,heading)
					pose_count+=1
					var hot:=hot_count(rig)
					var points:=rig.mounted_post_points()
					if clip!="Fall":
						# Every active pose projects one perfectly straight native
						# vertical post, not a hook or displaced hanging cage.
						if points[0].x!=points[1].x or points[1].x!=points[2].x: geometry_failures+=1
						if points[2].y!=roundf(rig.j.neck.y-10.) or points[0].y<=points[1].y or points[1].y<=points[2].y: geometry_failures+=1
					elif rig.j.fallen>0.:
						# The dead pose retains a single rigid collinear object.
						if absf((points[1]-points[0]).cross(points[2]-points[0]))>.01: geometry_failures+=1
					if clip in ["Idle","Guard"]:
						# The cage and post must have a continuous painted center
						# line up to the skull; the final reflected texture keeps
						# the exact native pixel centers of the canonical pose.
						var x:=int(points[2].x)
						if rig.mirror: x=-x-1
						for y in range(int(points[2].y)-3,roundi(rig.j.neck.y)-4):
							if rig.pixels.get_pixelv(Rig.ANCHOR+Vector2i(x,y)).a==0.: geometry_failures+=1
					if hot>3 or rig.pixels.get_size()!=Vector2i(144,162): failure_count+=1
					if rig.mounted_wick.is_finite():
						visible_mounted+=1
						if hot<1: failure_count+=1
					else:
						# A crossing weapon can genuinely cover a wick pixel.
						occluded_mount+=1
					if clip in ["Idle","Guard"] and (hot!=3 or not rig.mounted_wick.is_finite()): failure_count+=1
			# A rendered mount must not leave ANY emissive material behind
			# when fuel is exhausted, or carry over into an unequipped pose.
			rig.render("Idle",0,heading)
			rig.lantern_lit=false
			rig.render("Idle",0,heading)
			if hot_count(rig)!=0 or rig.mounted_wick.is_finite(): failure_count+=1
			rig.lantern_mounted=false
			rig.render("Idle",0,heading)
			var original:=Rig.new()
			original.look=rig.look.duplicate(true)
			original.render("Idle",0,heading)
			if rig.pixels.get_data()!=original.pixels.get_data() or rig.relief.get_data()!=original.relief.get_data(): failure_count+=1
			rig.lantern_lit=true
			rig.lantern_mounted=true
	check(failure_count==0,"All native poses and both handedness modes keep correct lit/unlit material and unequip without residue")
	check(geometry_failures==0,"All native poses retain straight collinear lamp posts with their cage directly atop; standing/guard silhouettes remain connected")
	print("Mount pose samples: ",pose_count,", visible wick ",visible_mounted,", physically occluded wick ",occluded_mount,", geometry failures ",geometry_failures)
	# Every helmet/portrait type and several clothing layers: hold the cage
	# above the skull; the attached mount never replaces a garment pixel when
	# viewed from the front. It is intentionally visible across a rear coat.
	var outfit_failures:=0
	for helmet in ["","cap","nasal","coif","helmet","reinforced_helm"]:
		for chest in ["","gambeson","mail","chestplate","reinforced_cuirass"]:
			rig.look=Rig.DEFAULT.duplicate()
			rig.look.head=helmet
			rig.look.chest=chest
			rig.look.tunic=true
			rig.look.surcoat=true
			for heading in 8:
				rig.render("Idle",0,heading)
				if hot_count(rig)!=3: outfit_failures+=1
	check(outfit_failures==0,"All 240 helmet/armor/surcoat directional variants show an unobstructed overhead lantern")
	write_preview(rig)
	# Use the actual host, save, town/world and dungeon pipelines. An
	# accessory's bright visual may move with the heading, while the actual
	# synchronized eight-sample light remains centered on the actor.
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://mounted-lantern-regression"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo.set_process(false)
	var inventory=demo.inventory
	inventory.add_to_backpack("lantern")
	check(inventory.move("lantern","accessories"),"Real expedition accepts the lantern in its accessory area")
	# Equipment UI composes the actual equipped figure, including mount.
	flow.equipment.open(inventory)
	check(flow.equipment.knight.lantern_mounted and flow.equipment.knight.mounted_wick.is_finite(),"Equipment preview reflects the worn lantern and lit wick")
	flow.equipment.close()
	# The town and world views share TravelView's equipped actor rig.
	demo.stage.queue_redraw()
	await process_frame
	await process_frame
	check(demo.stage.knight.lantern_mounted and demo.stage.knight.mounted_wick.is_finite(),"Town draws the mounted lantern above the same equipped actor")
	demo._open_surface("world")
	demo.stage.queue_redraw()
	await process_frame
	await process_frame
	check(demo.stage.knight.lantern_mounted and demo.stage.knight.mounted_wick.is_finite(),"World Map draws the mounted actor and preserves the accessory")
	inventory.set_condition("lantern",.4,false)
	for i in 180: demo._process(.1)
	check(inventory.condition_of("lantern")<.4,"Surface travel consumes mounted lantern oil during active play")
	demo._enter_floor(0)
	var until:=Time.get_ticks_msec()+10000
	while not demo._in_floor() and Time.get_ticks_msec()<until: await process_frame
	check(demo._in_floor(),"Real dungeon descent retains equipped accessories")
	if not demo._in_floor(): quit(failures+1); return
	var dungeon=demo.stage
	dungeon.set_process(false)
	dungeon.set_physics_process(false)
	dungeon.enemies.clear()
	inventory.set_condition("lantern",.4,false)
	check(dungeon.inventory==inventory and dungeon.inventory.lantern_mounted(),"Dungeon receives the shared mount and oil data")
	var bindings_ok:=true
	for position in [dungeon.plan.entry,dungeon.plan.arches[0].get_center(),dungeon.plan.arches[-1].get_center()]:
		dungeon.player=position
		var projected:Vector2=position.snapped(Vector2(2,2))-Vector2(0,39.)
		var expected:=Vector4(projected.x,projected.y,position.x,position.y)
		for heading in 8:
			var direction=Vector2.from_angle(heading*TAU/8.)
			dungeon.direction=direction
			dungeon.hold_direction=direction
			dungeon.painting.trace_headless()
			dungeon.painting._bind_lamps(position)
			if not dungeon.painting.knight.lantern_mounted or dungeon.light.get_shader_parameter("hand_lamp")!=expected or dungeon.light.get_shader_parameter("held_torch") or dungeon.light.get_shader_parameter("extra_count")!=0: bindings_ok=false
	check(bindings_ok,"24 real actor bindings retain centered height-39 light across headings and doorway positions without duplicate lights")
	dungeon.inventory.set_condition("lantern",.00001,false)
	dungeon.phase=dungeon.Phase.READY
	dungeon.paused=false
	dungeon._physics_process(.02)
	dungeon.painting.trace_headless()
	dungeon.painting._bind_lamps(dungeon.player)
	dungeon._lantern()
	check(dungeon.inventory.lantern_mounted() and dungeon.inventory.condition_of("lantern")==0. and dungeon.light.get_shader_parameter("hand_lamp")==Vector4.ZERO and dungeon.light.get_shader_parameter("carried_torch")==0. and hot_count(dungeon.painting.knight)==0,"Actual dungeon physics extinguishes depleted mounted lantern and area light")
	var oil_id: String="oil" if Store.SUPPLIES.has("oil") else "fuel"
	demo.buy_supply(oil_id)
	check(demo.refill_lantern() and dungeon.inventory.condition_of("lantern")==1.,"Real expedition uses oil to refill a mounted lantern without changing equipment")
	dungeon.painting.trace_headless()
	dungeon.painting._bind_lamps(dungeon.player)
	check(dungeon.light.get_shader_parameter("hand_lamp")!=Vector4.ZERO and hot_count(dungeon.painting.knight)>0,"Refill relights the scene and native lantern glows")
	dungeon.inventory.set_condition("lantern",.37,false)
	check(demo.checkpoint() and demo.store.load_slot(demo.run.slot).inventory.accessories.has("lantern"),"Checkpoint persists the equipped accessory in the real save")
	var slot:int=demo.run.slot
	demo._show_slots()
	demo._resume_slot(slot)
	until=Time.get_ticks_msec()+10000
	while not demo._in_floor() and Time.get_ticks_msec()<until: await process_frame
	check(demo._in_floor() and demo.inventory.lantern_mounted() and is_equal_approx(demo.inventory.condition_of("lantern"),.37),"Reload restores worn lantern orientation-independent rig, both hands and exact oil")
	print("Mounted lantern failures ",failures)
	quit(failures)
