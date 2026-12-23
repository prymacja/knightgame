extends SceneTree

const Pop=preload("res://settlement_population.gd")
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const Arms=preload("res://heraldry.gd")
const Garments=preload("res://garment_art.gd")
const Hair=preload("res://long_hair_art.gd")
const Elder=preload("res://elderly_studio_rig.gd")
var checks:=0
var failures:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func _initialize()->void: run.call_deferred()

func capture(path:String)->void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	var file:=OS.get_temp_dir().path_join(path)
	root.get_texture().get_image().save_png(file)
	print("Actual settlement screenshot: ",file)

func audit_looks()->void:
	var pop:=Pop.new()
	pop.rng.seed=17795
	const N:=2400
	var hats:Dictionary={"":0,"cap":0,"hood_up":0,"hood_down":0}
	var women:Dictionary={"":0,"hood_up":0,"hood_down":0,"apron":0}
	var habits:=0
	var elder_female:=0
	var valid:=true
	for i in N:
		var man:=pop._look_for("man")
		hats[man.hood]+=1
		valid=valid and man.skin==0 and man.tunic and man.garment=="" and man.head=="" and man.chest=="" and man.right_arm=="" and man.left_arm=="" and man.cloth in Pop.NATURAL_DYES.map(func(c):return Color(c))
		var woman:=pop._look_for("woman")
		women[woman.hood]+=1
		if woman.apron: women.apron+=1
		valid=valid and woman.skin==0 and woman.garment=="medieval_dress" and (woman.hood=="hood_up") == woman.veil
		if woman.hood=="hood_up": valid=valid and woman.hood_color==Pop.WHITE_COWL
		var monk:=pop._look_for("monk")
		if monk.hood=="hood_down": habits+=1
		valid=valid and monk.skin==0 and Garments.habit(monk.garment) and monk.head=="" and monk.hood in ["hood_up","hood_down"] and monk.hood_color==Garments.shade(monk.garment,2)
		var nun:=pop._look_for("nun")
		valid=valid and nun.skin==0 and nun.apron and nun.hood=="hood_up" and nun.hood_color==Pop.WHITE_COWL and nun.veil and nun.veil_color==Garments.shade(nun.garment.trim_prefix("nun_"),2)
		var elder:=pop._look_for("elder")
		if Hair.STYLES.has(elder.hairstyle): elder_female+=1
		else: valid=valid and Elder.MALE_HAIRSTYLES.has(elder.hairstyle)
		valid=valid and elder.skin==0
	check(valid,"All generated outfits maintain Pale skin and their exact role constraints")
	for name in hats: check(absf(float(hats[name])/N-.25)<.035,"Male headwear distribution: "+name)
	check(absf(float(women[""])/N-.5)<.035 and absf(float(women.hood_up)/N-.25)<.035 and absf(float(women.hood_down)/N-.25)<.035,"Female bare/hood-up/hood-down distribution")
	check(absf(float(women.apron)/N-.5)<.035,"Female apron independent 50% distribution")
	check(absf(float(habits)/N-.5)<.035 and absf(float(elder_female)/N-.5)<.035,"Monk cowls and elderly haircut families near 50/50")
	print("Sampled outfit distributions (",N," per type): men ",hats," women ",women," monk down ",habits," elder female hairstyle ",elder_female)

func signatures(pop)->Array:
	var result:Array=[]
	for actor:Dictionary in pop.actors: result.append([actor.role,actor.look.duplicate(true),actor.position])
	return result

func crest_fingerprints(pop)->Dictionary:
	var result:Dictionary={}
	for actor:Dictionary in pop.actors:
		if actor.role=="knight": result[actor.look.crest]=hash(Arms.design(actor.look.crest).shield.get_data())
	return result

func audit_stage(stage,town:bool)->void:
	var pop=stage.inhabitants
	check(pop!=null and pop.actors.size()==(23 if town else 20),"Correct actual settlement resident count")
	if pop==null: return
	var counts:Dictionary={}
	var quarters:Dictionary={}
	var valid:=true
	var nearest:=INF
	for actor:Dictionary in pop.actors:
		counts[actor.role]=counts.get(actor.role,0)+1
		quarters[Vector2i(int(actor.position.x>=640),int(actor.position.y>=382))]=true
		valid=valid and actor.look.skin==0 and not pop._blocked(actor.position) and not actor.pose.is_empty()
		for other:Dictionary in pop.actors:
			if not is_same(actor,other): nearest=minf(nearest,actor.position.distance_to(other.position))
		if actor.role=="knight":
			var arms:Array=[actor.look.right_arm,actor.look.left_arm]
			valid=valid and actor.look.tunic and actor.look.surcoat and actor.look.crest.begins_with("town-knight-") and arms.any(func(item):return item in ["sword","mace","spear"]) and arms.any(func(item):return item in Gear.SHIELDS)
		var pose:Dictionary=actor.pose
		valid=valid and pose.size==Vector2(pose.texture.get_size())*float(pose.pitch) and pose.pitch==(1. if actor.role=="knight" else 2.)
	check(valid,"All initial actors have pale skin, safe feet, real cropped native art and valid knight equipment")
	check(counts.get("priest",0)>=1 and counts.get("monk",0)>=1 and counts.get("nun",0)>=1 and counts.get("elder",0)==2 and counts.get("man",0)>0 and counts.get("woman",0)>0 and counts.get("knight",0)==(3 if town else 0),"Guaranteed clergy and elders, common men/women and Town-only soldiers")
	check(quarters.size()==4 and nearest>=35.,"Residents distributed across four quarters with separation")
	var starts:Dictionary={}
	for i in pop.actors.size(): starts[i]=pop.actors[i].position
	var start:=Time.get_ticks_usec()
	var worst_usec:=0
	var max_builds:=0
	var samples:Array[float]=[]
	var valid_walk:=true
	for frame in 360:
		var t:=Time.get_ticks_usec()
		pop.advance(1./60.,stage.player)
		var cost:=Time.get_ticks_usec()-t
		samples.append(float(cost)/1000.)
		worst_usec=maxi(worst_usec,cost)
		max_builds=maxi(max_builds,pop.last_build_count)
		for actor:Dictionary in pop.actors:
			valid_walk=valid_walk and not pop._blocked(actor.position) and actor.cache.size()<=Pop.CACHE_LIMIT
	var moved:=0
	var cache_entries:=0
	for i in pop.actors.size():
		var actor:Dictionary=pop.actors[i]
		if actor.position.distance_to(starts[i])>12.: moved+=1
		cache_entries+=actor.cache.size()
	check(valid_walk and max_builds<=Pop.FRAME_BUDGET,"Wandering stays outside obstacles, cache and per-frame build budget bounded")
	check(moved>=int(pop.actors.size()*.8),"Most residents genuinely walk across the map and vary poses")
	samples.sort()
	print("Settlement ","Town" if town else "Village",": ",pop.actors.size()," NPCs, cache entries ",cache_entries,", pose builds ",pop.total_builds,", p50 ms ",samples[180],", p95 ms ",samples[342],", worst ms ",float(worst_usec)/1000.,", build max ",max_builds,", 360 sim frames ms ",float(Time.get_ticks_usec()-start)/1000.)
	print("Population initial ms: ",pop.initial_ms)
	for role in pop.pose_costs:
		var costs:Array=pop.pose_costs[role]
		costs.sort()
		print("Pose cost ",role,": median ",costs[costs.size()/2]," max ",costs[-1]," of ",costs.size())
	stage.queue_redraw()

func rendered_cost(stage,label:String,animate:=true)->void:
	if DisplayServer.get_name()=="headless": return
	var samples:Array[float]=[]
	for i in 36:
		var start:=Time.get_ticks_usec()
		if animate: stage._process(1./60.)
		else: stage.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image()
		samples.append(float(Time.get_ticks_usec()-start)/1000.)
	samples.sort()
	print("Completed rendered ",label," frames ","with NPC updates" if animate else "with static NPC poses"," p50 ms ",samples[18],", p95 ms ",samples[34],", max ms ",samples[-1])

func run()->void:
	audit_looks()
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://settlement-population-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	var start:=Time.get_ticks_usec()
	demo._start_run()
	await process_frame
	print("Fresh Town entry ms (including checkpoint): ",float(Time.get_ticks_usec()-start)/1000.)
	var town=demo.stage
	town.set_process(false)
	demo.set_process(false)
	var before_inventory:=Store.export_inventory(demo.inventory).duplicate(true)
	var original_player:Vector2=town.player
	var original_profile:Dictionary=demo.run.profile.duplicate(true)
	audit_stage(town,true)
	check(town.player==original_player and Store.export_inventory(demo.inventory)==before_inventory,"Decorative movement does not modify player or gear")
	await rendered_cost(town,"Town",false)
	await rendered_cost(town,"Town")
	await capture("knight-settlement-town.png")
	var previous:Array=signatures(town.inhabitants)
	var crests:=crest_fingerprints(town.inhabitants)
	demo._open_surface("town",original_player)
	await process_frame
	town=demo.stage
	town.set_process(false)
	check(signatures(town.inhabitants)!=previous and crest_fingerprints(town.inhabitants)!=crests,"Town entry rerolls residents and transient heraldic pigments")
	demo.run.village_id=""
	demo._open_surface("village")
	await process_frame
	var village=demo.stage
	village.set_process(false)
	audit_stage(village,false)
	await rendered_cost(village,"Village",false)
	await rendered_cost(village,"Village")
	await capture("knight-settlement-village.png")
	previous=signatures(village.inhabitants)
	demo._open_surface("village")
	await process_frame
	village=demo.stage
	village.set_process(false)
	check(signatures(village.inhabitants)!=previous,"Village entry rerolls roles, outfits and positions")
	check(demo.run.profile==original_profile and Store.export_inventory(demo.inventory)==before_inventory,"Repeated settlement entries never modify the live character")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(not saved.has("inhabitants") and saved.inventory==before_inventory and saved.profile==original_profile,"Population and heraldry never modify saved character or layout")
	demo._open_surface("world")
	await process_frame
	check(demo.stage.inhabitants==null,"Overland World Map has no local residents")
	demo._open_surface("shop")
	await process_frame
	check(demo.stage.mode=="town" and demo.stage.inhabitants!=null and demo.suspended and demo.surface_service=="armorer","Armorer is a modal over the same paused town residents")
	# Studio playground inherits Town's view, but is deliberately not a town.
	var test_area=preload("res://sprite_test_area.gd").new()
	var rig=preload("res://wardrobe.gd").new()
	test_area.configure_preview(rig,"male",{})
	root.add_child(test_area)
	await process_frame
	check(test_area.inhabitants==null,"Isolated Studio Test never spawns inhabitants")
	test_area.queue_free()
	print("Settlement population audit ",checks," checks; failures ",failures)
	quit(failures)