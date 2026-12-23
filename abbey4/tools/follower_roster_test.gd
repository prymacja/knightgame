extends SceneTree
# Actual Tavern recruitment, payment, deterministic role appearance, run save,
# village access and party continuity. No live save slots are touched.
const Roster=preload("res://expedition/follower_roster.gd")
const Store=preload("res://expedition/run_store.gd")
const Gear=preload("res://equipment_data.gd")
const Hair=preload("res://long_hair_art.gd")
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
	for seed_value in range(100):
		var offers:=Roster.make_offers(seed_value)
		var unique:Dictionary={}
		var roles:Dictionary={}
		var fees:Array=[]
		for offer in offers:
			samples=samples and Roster.validate(offer) and offer.look.skin==0
			roles[offer.role]=roles.get(offer.role,0)+1
			unique[offer.id]=true
			if offer.combat:
				fees.append(offer.price)
				var arms=[offer.look.right_arm,offer.look.left_arm]
				samples=samples and offer.look.tunic and arms.any(func(item):return item in ["sword","spear","mace"]) and arms.any(func(item):return item in Gear.SHIELDS)
			elif offer.role=="elder":
				samples=samples and Hair.STYLES.has(offer.look.hairstyle)
			elif offer.role=="woman":colors[offer.look.cloth]=true
			elif offer.role=="nun":samples=samples and offer.look.apron and offer.look.veil and offer.look.hood=="hood_up"
		samples=samples and offers.size()==8 and unique.size()==8 and roles.size()==6 and roles.knight==3 and fees[0]<fees[1] and fees[1]<fees[2]
	check(samples and colors.size()>5,"100 offers sessions retain all role, fee and clothing constraints with varied dyes")
	check(Roster.make_offers(124)==Roster.make_offers(124) and Roster.make_offers(124)!=Roster.make_offers(125),"Independent seed determinism and varied recruitment")
	var test_run=Store.new().new_run(1,42,{"name":"John","cognomen":"The Brave"})
	check(test_run.followers.is_empty() and test_run.follower_serial==0,"New run begins with no paid followers")
	for offer in Roster.make_offers(42): Roster.recruit(test_run,offer)
	check(test_run.followers.size()==8 and Roster.recruit(test_run,Roster.make_offers(43)[0]).is_empty(),"Party capped at eight without excess recruits")
	test_run.followers[0].hp=0.
	var replaced:=Roster.recruit(test_run,Roster.make_offers(43)[0])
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
	await frames()
	check(press(demo.dialog,"Hire followers"),"Actual Tavern Hire followers button opens recruitment")
	await frames()
	var initial:Array=demo.hire_offers.duplicate(true)
	check(initial.size()==8 and demo.surface_service=="hire","All six roles including three knights visible in Tavern")
	await snap("knight-tavern-recruitment")
	var one:Dictionary=initial[0]
	var before:int=demo.inventory.gold
	check(demo._hire_offer(one.id),"Hire the first available knight")
	check(demo.inventory.gold==before-int(one.price) and demo.run.followers.size()==1 and demo.run.followers[0].look==one.look,"One upfront payment and unchanged recruited appearance")
	check(not demo._hire_offer(one.id) and demo.run.followers.size()==1,"Repeated click cannot hire the same offer or charge twice")
	var woman:Dictionary=initial[3]
	var saved_gold:int=demo.inventory.gold
	demo.inventory.gold=0
	check(not demo._hire_offer(woman.id) and demo.inventory.gold==0 and demo.run.followers.size()==1,"Insufficient gold cannot recruit")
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
	check(demo.checkpoint(),"Checkpoint recruitments")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.followers==demo.run.followers and saved.inventory.gold==demo.inventory.gold and saved.follower_serial==2,"Saved exact looks, roles, IDs and gold")
	demo._show_tavern(false)
	check(press(demo.dialog,"Back"),"Return from Tavern resumes Town")
	await frames()
	await snap("knight-tavern-party-town")
	var retained:Array=demo.run.followers.duplicate(true)
	demo._open_surface("world")
	await frames()
	check(demo.run.followers==retained and demo.stage.party==retained,"World stage has exact persistent party")
	demo.run.village_id="village_west"
	demo._open_surface("village")
	await frames()
	check(demo.stage.landmarks.any(func(site):return site.destination=="tavern"),"Village has a reachable Tavern marker")
	demo._travel("tavern")
	await frames()
	check(demo.run.location=="village" and press(demo.dialog,"Hire followers"),"Village Tavern opens same recruitment menu in-place")
	check(demo.run.followers==retained,"Village recruitment preserves previously hired members")
	await snap("knight-village-tavern")
	print("Follower roster audit: ",checks," checks, failures ",failures)
	quit(failures)
