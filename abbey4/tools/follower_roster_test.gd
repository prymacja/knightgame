extends SceneTree
# Actual Tavern recruitment, payment, deterministic role appearance, run save,
# village access and party continuity. No live save slots are touched.
const Roster=preload("res://expedition/follower_roster.gd")
const Store=preload("res://expedition/run_store.gd")
const Gear=preload("res://equipment_data.gd")
const Hair=preload("res://long_hair_art.gd")
const Elder=preload("res://elderly_studio_rig.gd")
const SurfaceParty=preload("res://surface_party.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func press(node:Node,words:String)->bool:
	if node is Button and node.text==words and not node.disabled:
		node.pressed.emit()
		return true
	for child in node.get_children():
		if press(child,words):return true
	return false
func point(at:Vector2)->void:
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	root.push_input(motion,true)
func click(at:Vector2)->void:
	point(at)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=at
		event.global_position=at
		event.pressed=down
		root.push_input(event,true)
func button_for(demo,offer:Dictionary)->Button:
	for child in demo.content.get_children():
		if child is Button and child.text.begins_with(Roster.label(offer)+"   |"):
			return child
	return null
# Container geometry is deferred. Check all real rows, including the
# separately offered dog and Back, after an actual frame layout pass.
func rows_fit(demo)->bool:
	var buttons:Array=demo.content.get_children().filter(func(child):return child is Button)
	var expected:int=demo.hire_offers.size()+1+int(not demo.dog_hire_offer.is_empty())
	if buttons.size()!=expected:return false
	var previous_end:=-INF
	for button:Button in buttons:
		var box:=button.get_global_rect()
		if not button.is_visible_in_tree() or not box.has_area() or box.position.y<previous_end-.01 or not root.get_visible_rect().encloses(box):return false
		previous_end=box.end.y
	return true

func frames(n:=2)->void:
	for i in n:await process_frame
func snap(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await frames()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))
func run()->void:
	var samples:=true
	var colors:Dictionary={}
	var title_samples:Dictionary={}
	var bard_titles:Dictionary={}
	var bard_dyes:Dictionary={}
	var names_ok:=true
	var sampled_male:Dictionary={}
	var sampled_female:Dictionary={}
	var town_burghers:=0
	var village_looks_ok:=true
	var elder_sexes:Dictionary={}
	var male_pool:Array=Roster.name_pool(false)
	var female_pool:Array=Roster.name_pool(true)
	check(male_pool.size()>=1300 and female_pool.size()>=290 and "John" in male_pool and "Agnes" in female_pool and "Carpus" not in female_pool,"Full historical Saint-status pre-1500 pools, with reviewed female misattribution excluded")
	var clean_name:=RegEx.new()
	clean_name.compile("^[\\p{L}\\p{M}]+$")
	check("Zachary" in male_pool and "Zachary2" not in male_pool and (male_pool+female_pool).all(func(n):return clean_name.search(n)!=null),"All source names are letters only; numeric disambiguation removed")
	for seed_value in range(100):
		var offers:=Roster.make_offers(seed_value)
		var unique:Dictionary={}
		var roles:Dictionary={}
		var fees:Array=[]
		var session_titles:Dictionary={}
		var session_names:Dictionary={}
		for offer in offers:
			samples=samples and Roster.validate(offer) and offer.look.skin==0
			roles[offer.role]=roles.get(offer.role,0)+1
			unique[offer.id]=true
			var shown:=Roster.label(offer)
			var female:=Roster.female_name_role(offer.role,offer.look)
			names_ok=names_ok and offer.name in (female_pool if female else male_pool) and not session_names.has(offer.name)
			session_names[offer.name]=true
			if female:sampled_female[offer.name]=true
			else:sampled_male[offer.name]=true
			if offer.combat:
				names_ok=names_ok and shown=="Sir %s %s"%[offer.name,offer.cognomen] and not str(offer.cognomen).is_empty()
				session_titles[offer.cognomen]=true
				title_samples[offer.cognomen]=true
				fees.append(offer.price)
				var arms=[offer.look.right_arm,offer.look.left_arm]
				samples=samples and offer.look.tunic and arms.any(func(item):return item in ["sword","spear","mace"]) and arms.any(func(item):return item in Gear.SHIELDS)
			elif offer.role=="elder":
				names_ok=names_ok and shown==offer.name
				samples=samples and (Hair.STYLES.has(offer.look.hairstyle) or Elder.MALE_HAIRSTYLES.has(offer.look.hairstyle))
				elder_sexes[female]=true
			elif offer.role=="woman":
				names_ok=names_ok and shown==offer.name
				colors[offer.look.cloth]=true
				if offer.look.get("wardrobe_set","")=="burgher_woman":town_burghers+=1
			elif offer.role=="nun":
				names_ok=names_ok and shown=="Sister "+offer.name
				samples=samples and offer.look.apron and offer.look.veil and (offer.look.hood=="" if offer.look.cape=="cloak_down" else offer.look.hood=="hood_up")
			elif offer.role=="monk":names_ok=names_ok and shown=="Brother "+offer.name
			elif offer.role=="priest":names_ok=names_ok and shown=="Father "+offer.name
			elif offer.role=="bard":
				bard_titles[offer.cognomen]=true
				bard_dyes[offer.look.cloth]=true
				names_ok=names_ok and shown=="%s %s"%[offer.name,offer.cognomen] and offer.cognomen in Roster.BARD_TITLES
				samples=samples and offer.body=="male" and not offer.combat and offer.skills==["Music"] and offer.look.head=="bycocket" and offer.look.garment=="fine_tunic" and offer.look.hood==""
		names_ok=names_ok and session_titles.size()==1
		samples=samples and offers.size()==7 and unique.size()==7 and roles.size()==7 and roles.bard==1 and roles.knight==1 and fees.size()==1 and fees[0]>=12 and fees[0]<=26
		for offer:Dictionary in Roster.make_offers(seed_value,false):
			village_looks_ok=village_looks_ok and offer.role not in ["knight","bishop","bard"] and (offer.role!="woman" or offer.look.wardrobe_set=="peasant_woman")
	check(town_burghers>=70 and town_burghers<=95 and village_looks_ok,"Hiring uses the same weighted urban/village wardrobes without offering resident bishops or visitor knights")
	var prior_offer:=Roster.make_offers(17)[0]
	prior_offer.erase("cognomen")
	check(Roster.validate(prior_offer) and Roster.label(prior_offer)=="Sir "+prior_offer.name,"Legacy follower without title retains valid name and prefix")
	check(bard_titles.size()==Roster.BARD_TITLES.size() and bard_dyes.size()==4,"All six Bard titles and rich cloth dyes occur")
	check(names_ok and title_samples.size()>10,"All seven role labels use unique historically eligible gender-matched names, seeded knight titles and proper prefixes")
	check(sampled_male.size()>220 and sampled_female.size()>120 and elder_sexes.size()==2,"Recruitment samples both large name pools and both elderly hairstyles across 100 visit seeds")
	check(samples and colors.size()>5,"100 offers sessions retain all role, fee and clothing constraints with varied dyes")
	check(Roster.skills_of({"skills":["Bard"]})==["Music"],"Legacy Bard skill renders as Music")
	var skill_variation:Dictionary={}
	for seed_value in range(32):
		for offer in Roster.make_offers(seed_value):
			check(offer.skills==Roster.skills_of(offer) and (offer.role!="knight" or offer.skills==["Combat"]),"Seeded skill set and knight combat")
			skill_variation[str(offer.skills)]=true
	check(skill_variation.size()>6,"Civilian skills vary across visit seeds")
	check(Roster.make_offers(124)==Roster.make_offers(124) and Roster.make_offers(124)!=Roster.make_offers(125),"Independent seed determinism and varied recruitment")
	var legacy_clergy_ok:=true
	for role:String in ["priest","monk","nun","bard","knight"]:
		var old:Dictionary={"id":"old","role":role,"hp":42.,"skills":["Healing"],"look":{"hair":false,"beard":true,"tonsure":false,"very_long_hair":true,"head":"skullcap","cloth":Color.RED}}
		var expected:=old.duplicate(true)
		if role in ["priest","monk"]:expected.look.merge({"hair":true,"beard":false,"tonsure":true,"very_long_hair":false},true)
		Roster.restore_clergy_hair(old)
		legacy_clergy_ok=legacy_clergy_ok and old==expected
	check(legacy_clergy_ok,"Legacy male hired clergy migration changes only prescribed hair fields")
	var test_run=Store.new().new_run(1,42,{"name":"John","cognomen":"The Brave"})
	check(test_run.followers.is_empty() and test_run.follower_serial==0,"New run begins with no paid followers")
	for offer in Roster.make_offers(42)+Roster.make_offers(43).slice(0,2): Roster.recruit(test_run,offer)
	check(test_run.followers.size()==8 and Roster.recruit(test_run,Roster.make_offers(44)[0]).is_empty(),"Party capped at eight without excess recruits")
	test_run.followers[0].hp=0.
	var replaced:=Roster.recruit(test_run,Roster.make_offers(44)[0])
	check(not replaced.is_empty() and Roster.living(test_run.followers).size()==8 and test_run.followers.size()==8 and replaced.id=="follower-8","Defeated member can be replaced without exceeding capacity or reusing ID")
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://follower-roster-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	check(demo.run.location=="town" and demo.run.followers.is_empty(),"Actual Game Demo starts in Town with empty party")
	demo.inventory.gold=100
	demo._show_tavern()
	var town_offer_snapshot:Array=demo.hire_offers.duplicate(true)
	var matches:=true
	for offer:Dictionary in town_offer_snapshot:
		if offer.role!="knight":continue
		var actors:Array=demo.stage.inhabitants.actors.filter(func(actor):return actor.get("offer_id","")==offer.id)
		matches=matches and actors.size()==1 and actors[0].look==offer.look and actors[0].name==offer.name and actors[0].cognomen==offer.cognomen
	var bard_offer:Dictionary=demo.hire_offers.filter(func(offer):return offer.role=="bard")[0]
	var bard_actors:Array=demo.stage.inhabitants.actors.filter(func(actor):return actor.role=="bard")
	check(bard_actors.size()==1 and bard_actors[0].offer_id==bard_offer.id and bard_actors[0].name==bard_offer.name and bard_actors[0].look==bard_offer.look,"One hireable bard matches wandering burgher exactly")
	check(matches and demo.stage.inhabitants.actors.filter(func(actor):return actor.role=="knight").size()==5 and demo.stage.inhabitants.actors.filter(func(actor):return actor.role=="knight" and actor.has("offer_id")).size()==1,"Exactly one of five wandering knights is hireable with identical name, equipment and crest")
	demo.resume_stage()
	demo._show_tavern()
	check(town_offer_snapshot==demo.hire_offers,"Reopening Tavern within same town visit does not reroll knights")
	await frames()
	check(press(demo.dialog,"Hire followers"),"Actual Tavern Hire followers button opens recruitment")
	await frames()
	var initial:Array=demo.hire_offers.duplicate(true)
	check(initial.size()==7 and demo.surface_service=="hire","All seven roles including one knight visible in Tavern")
	var preview=demo.dialog.find_child("HirePreview",true,false)
	var one:Dictionary=initial[0]
	var knight_button:=button_for(demo,one)
	check(knight_button!=null and preview!=null,"Simplified roster row and dedicated preview pane exist")
	var row_rect:=knight_button.get_global_rect()
	point(row_rect.get_center())
	await frames()
	check(preview.visible and preview.displayed_id==one.id and preview.portrait.texture!=null and preview.skills_label.text=="Skills: Combat","Actual pointer hover opens knight native portrait and skill list")
	var expected:Array[String]=[]
	for field in ["head","coif_layer","hood","chest","mail_layer","padding_layer","right_arm","left_arm"]:
		if not str(one.look.get(field,"")).is_empty():expected.append(str(one.look[field]))
	if one.look.tunic:expected.append("tunic")
	if one.look.surcoat:expected.append("surcoat")
	expected.sort()
	var shown:Array[String]=preview.displayed_gear.duplicate()
	shown.sort()
	check(shown==expected,"Knight panel shows only actual equipment including armor layers and both arms")
	check(preview.get_global_rect().position.x>row_rect.end.x and root.get_visible_rect().encloses(preview.get_global_rect()),"Hover panel is immediately to the right and within the viewport")
	await snap("knight-tavern-recruitment")
	var woman_button:=button_for(demo,initial[1])
	point(woman_button.get_global_rect().get_center())
	await frames()
	check(preview.visible and preview.displayed_id==initial[1].id and preview.portrait.texture!=null and preview.displayed_gear.is_empty() and preview.gear_root.get_child_count()==0,"Actual woman hover shows only portrait with no equipment descriptor")
	check(knight_button.get_global_rect()==row_rect,"Row geometry remains fixed when preview changes")
	check(preview.skills_label.text=="Skills: "+", ".join(initial[1].skills) and preview.skills_label.get_combined_minimum_size().y<=preview.skills_label.size.y and preview.get_global_rect().grow(-8.).encloses(preview.skills_label.get_global_rect()),"Civilian preview lists actual skills with room for wrapping")
	check(preview.size==preview.CIVIL_EXTENT and absf(preview.get_global_rect().get_center().y-woman_button.get_global_rect().get_center().y)<2.,"Civilian portrait is a compact row-centered window")
	check(preview.get_global_rect().encloses(preview.portrait.get_global_rect()),"Civilian portrait keeps its full silhouette")
	await snap("knight-tavern-woman")
	var all_previews:=true
	var poses_match:=true
	var reference_rigs:=SurfaceParty.new()
	for offer:Dictionary in initial:
		var row:=button_for(demo,offer)
		point(row.get_global_rect().get_center())
		await frames()
		all_previews=all_previews and preview.visible and preview.displayed_id==offer.id and preview.portrait.texture!=null
		var pose:=reference_rigs.pixels_for(offer,"AtEase" if offer.combat else "Idle",0,2)
		var expected_image:Image=pose.image.get_region(pose.used)
		poses_match=poses_match and preview.portrait.texture.get_image().get_data()==expected_image.get_data()
		if offer.combat:
			for slot in preview.gear_root.get_children():
				var clear:bool=preview.get_global_rect().encloses(slot.get_global_rect()) and not preview.portrait.get_global_rect().intersects(slot.get_global_rect())
				if not clear:print("Overlap ",offer.name," ",slot.name," portrait=",preview.portrait.get_global_rect()," slot=",slot.get_global_rect())
				all_previews=all_previews and clear
		else:
			all_previews=all_previews and preview.displayed_gear.is_empty()
	check(all_previews and rows_fit(demo),"Every knight gear cell, noncombat portrait and real hire row (including dog and Back) fits without clipping")
	check(poses_match,"All real hire portraits exactly match south-facing pose rasters: AtEase knights and Idle civilians")
	point(Vector2(8,8))
	await frames()
	check(not preview.visible and preview.displayed_id.is_empty() and knight_button.get_global_rect()==row_rect,"Pointer leaving person hides preview without moving list")
	knight_button.release_focus()
	knight_button.grab_focus()
	await frames()
	check(preview.displayed_id==one.id and preview.visible,"Keyboard focus can inspect knight")
	if DisplayServer.get_name()!="headless":
		var previous_size:=root.size
		root.size=Vector2i(1024,576)
		await frames(4)
		check(root.get_visible_rect().encloses(preview.get_global_rect()) and root.get_visible_rect().encloses(knight_button.get_global_rect()) and rows_fit(demo),"Smaller window preserves right-hand preview and every hire row within viewport")
		root.size=previous_size
		await frames(4)

	var bard_button:=button_for(demo,bard_offer)
	point(bard_button.get_global_rect().get_center())
	await frames()
	check(preview.displayed_id==bard_offer.id and preview.skills_label.text=="Skills: Music" and preview.displayed_gear.is_empty(),"Actual Bard hover shows only Music and native portrait")
	await snap("knight-tavern-bard")
	var before:int=demo.inventory.gold
	click(knight_button.get_global_rect().get_center())
	await frames()
	check(demo.run.followers.size()==1,"Actual row click hires the first available knight")
	check(demo.stage.inhabitants.actors.filter(func(actor):return actor.get("offer_id","")==one.id).is_empty() and demo.stage.inhabitants.actors.filter(func(actor):return actor.role=="knight").size()==4 and demo.hire_offers.all(func(offer):return offer.role!="knight"),"Only hireable knight leaves population; four others stay and no more knights are offered")
	var arms:=preload("res://heraldry.gd")
	var fingerprint:int=hash(arms.design(one.look.crest).shield.get_data())
	var restored:=one.duplicate(true)
	arms._cache.erase(one.look.crest)
	Roster.restore_crest(restored)
	check(restored.look.crest==one.look.crest and hash(arms.design(restored.look.crest).shield.get_data())==fingerprint,"Recruited random crest reconstructs exactly after a fresh process")
	check(demo.inventory.gold==before-int(one.price) and demo.run.followers.size()==1 and demo.run.followers[0].look==one.look,"One upfront payment and unchanged recruited appearance")
	check(not demo._hire_offer(one.id) and demo.run.followers.size()==1,"Repeated click cannot hire the same offer or charge twice")
	var woman:Dictionary=initial[1]
	var saved_gold:int=demo.inventory.gold
	demo.inventory.gold=0
	check(not demo._hire_offer(woman.id) and demo.inventory.gold==0 and demo.run.followers.size()==1,"Insufficient gold cannot recruit")
	demo._show_hire_menu()
	await frames()
	var unaffordable:=button_for(demo,woman)
	var poor_preview=demo.dialog.find_child("HirePreview",true,false)
	point(unaffordable.get_global_rect().get_center())
	await frames()
	check(unaffordable.disabled and poor_preview.displayed_id==woman.id and poor_preview.visible,"Unaffordable disabled row remains inspectable on mouse hover")
	demo.inventory.gold=saved_gold
	# A private temporary filename, deliberately not a directory, forces
	# the save transaction to fail without touching any real run data.
	var old_directory:String=demo.store.directory
	var blocked_path:=old_directory.path_join("not-a-directory")
	var disposable:=FileAccess.open(blocked_path,FileAccess.WRITE)
	if disposable!=null:disposable.store_8(1);disposable.close()
	demo.store.directory=blocked_path
	check(not demo._hire_offer(woman.id) and demo.inventory.gold==saved_gold and demo.run.followers.size()==1 and demo.stage.party.size()==1,"Failed checkpoint rolls back both coins and party roster")
	demo.store.directory=old_directory
	check(demo._hire_offer(woman.id),"Recruit noncombat woman alongside knight")
	check(demo.run.followers.size()==2 and demo.run.followers[0].combat and not demo.run.followers[1].combat,"Party persists combat and noncombat roles")
	var before_bard_gold:int=demo.inventory.gold
	# Successful hiring rebuilds the actual menu. Wait for deferred Godot
	# Container sorting just as a user sees the next rendered input frame,
	# rather than clicking a brand-new Button's pre-layout global rect.
	await frames(3)
	var hire_bard_button:=button_for(demo,bard_offer)
	var usable:=is_instance_valid(hire_bard_button) and not hire_bard_button.disabled and rows_fit(demo)
	var bard_hovered:=false
	if usable:
		var target:=hire_bard_button.get_global_rect().get_center()
		point(target)
		await frames()
		var current_preview=demo.dialog.find_child("HirePreview",true,false)
		bard_hovered=is_instance_valid(current_preview) and current_preview.visible and current_preview.displayed_id==bard_offer.id
		click(target)
		await frames()
	check(usable and bard_hovered and demo.run.followers.size()==3 and demo.run.followers[2].role=="bard" and demo.run.followers[2].look==bard_offer.look and demo.inventory.gold==before_bard_gold-int(bard_offer.price),"Bard visible laid-out row receives actual pointer hover/click, recruits exact appearance and one charge")
	check(demo.stage.inhabitants.actors.filter(func(actor):return actor.role=="bard").is_empty() and not demo._hire_offer(bard_offer.id),"Bard leaves wandering population and cannot be charged twice")
	check(demo.checkpoint(),"Checkpoint recruitments")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.followers==demo.run.followers and saved.inventory.gold==demo.inventory.gold and saved.follower_serial==3,"Saved exact looks, roles, IDs and gold")
	demo._show_tavern(false)
	check(press(demo.dialog,"Back"),"Return from Tavern resumes Town")
	await frames()
	await snap("knight-tavern-party-town")
	var retained:Array=demo.run.followers.duplicate(true)
	demo._open_surface("world")
	await frames()
	check(demo.run.followers==retained and demo.stage.party==retained,"World stage has exact persistent party")
	demo._start_surface_camp()
	await frames(60)
	var camp=demo.surface_camp
	check(is_instance_valid(camp),"Actual world camp opens with hired Bard")
	if is_instance_valid(camp):
		camp.render_native_frame(0.)
		var bards:Array=camp.party_layers.filter(func(layer):return layer.has("frames"))
		check(bards.size()==1 and bards[0].frames.size()==8,"Bard seated lute has eight lit cached frames")
		if bards.size()==1:
			var layer:Dictionary=bards[0]
			var feet:Vector2i=layer.feet
			var before_image:PackedByteArray=layer.image.get_data()
			camp.render_native_frame(.55)
			check(layer.feet==feet and layer.image.get_data()!=before_image and layer.frame==3,"Bard really animates with unchanged seat anchor")
			check(camp.party_layers.all(func(other):return is_same(other,layer) or not camp._seats_overlap(layer,other)),"Bard playing frame avoids adjacent seated silhouettes")
		await snap("knight-bard-field-camp")
		demo._exit_surface_camp()
		await frames(10)
	demo.run.village_id="village_west"
	demo._open_surface("village")
	await frames()
	check(demo.stage.landmarks.any(func(site):return site.destination=="tavern"),"Village has a reachable Tavern marker")
	demo._travel("tavern")
	await frames()
	check(demo.run.location=="village" and press(demo.dialog,"Hire followers"),"Village Tavern opens same recruitment menu in-place")
	check(demo.run.followers==retained,"Village recruitment preserves previously hired members")
	check(demo.hire_offers.size()==5 and demo.hire_offers.all(func(offer):return offer.role not in ["knight","bard"]),"Village list contains no recruitable knights")
	await snap("knight-village-tavern")
	# Enter an actual generated expedition floor and light its real camp.
	demo.resume_stage()
	demo._enter_floor(0)
	var deadline:=Time.get_ticks_msec()+30000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	check(demo._in_floor(),"Actual dungeon loaded with Bard party")
	if demo._in_floor():
		var g=demo.stage
		g.enemies.clear()
		g.player=g._fire_position()+Vector2(0,30)
		g.light_camp()
		demo._start_dungeon_camp()
		await frames(60)
		check(is_instance_valid(demo.surface_camp) and g.camp_zoom_active,"Actual dungeon camping view")
		var party=g.follower_party
		var bards:Array=party.render_entries().filter(func(entry):return entry.actor.record.role=="bard")
		check(bards.size()==1 and bards[0].camp and bards[0].rig.j.clip=="SitLute","Dungeon Bard uses dedicated native seated lute pose")
		if bards.size()==1:
			var entry:Dictionary=bards[0]
			var bard_rig=entry.rig
			var pose:PackedByteArray=bard_rig.pixels.get_data()
			var old_clock:float=g.camp_visual_clock
			g.camp_visual_clock=old_clock+.53
			party.render_entries()
			check(bard_rig.pixels.get_data()!=pose and entry.actor.rig!=bard_rig and entry.actor.record.look==bard_offer.look,"Paused dungeon visual clock animates the lute without mutating persistent gear")
		await snap("knight-bard-dungeon-camp")
	print("Follower roster audit: ",checks," checks, failures ",failures)
	quit(failures)
