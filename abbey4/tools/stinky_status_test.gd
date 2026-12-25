extends SceneTree
const Stink=preload("res://stinky_status.gd")
const Pop=preload("res://settlement_population.gd")
const Village=preload("res://village_view.gd")
const Store=preload("res://expedition/run_store.gd")
const Icons=preload("res://status_icons.gd")
var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frame()->void:
	await process_frame
	await process_frame
	if graphical:await RenderingServer.frame_post_draw
func capture(label:String)->void:
	if graphical:root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("stinky-"+label+".png"))
func flies(actor:Dictionary)->Array[Vector2]:
	var result:Array[Vector2]=[]
	var body:=Rect2(Vector2(actor.position).snapped(Vector2.ONE*Pop.NATIVE_PITCH)+Vector2(actor.pose.offset),actor.pose.size)
	for i in Stink.COUNT:result.append(Stink.fly_position(Stink.state(actor),body,i))
	return result
func marked(pop)->bool:
	for a:Dictionary in pop.actors:
		if Stink.active(a)!=(a.role=="leper"):return false
	return true

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	var dictionary:Dictionary={}
	var reference:=RefCounted.new()
	var node:=Node.new()
	for actor in [dictionary,reference,node]:
		check(not Stink.active(actor),"Status absent by default")
		Stink.apply(actor,761);Stink.advance(actor,.25);Stink.apply(actor,1)
		check(Stink.active(actor) and Stink.state(actor).seed==761 and Stink.state(actor).elapsed==.25,"Apply is idempotent and preserves isolated seed/time")
		Stink.clear(actor)
		check(not Stink.active(actor),"Clear removes cosmetic state")
	node.free()
	check(not "stinky" in Icons.ORDER and Stink.COUNT==4 and Stink.PITCH==2.,"No Stinky HUD slot; exactly four native flies")
	change_scene_to_file("res://game_flow.tscn")
	await frame()
	current_scene.open_destination("expedition")
	await frame()
	var demo=current_scene.active
	demo.store.directory="user://stinky-test-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run()
	await frame()
	demo.set_process(false);demo.run.minutes=720.
	var town=demo.stage
	town.set_process(false)
	town._populate_settlement(6427)
	check(town.inhabitants.actors.size()==23 and marked(town.inhabitants),"Actual Town has exactly one Stinky leper; no ordinary residents affected")
	var lone:Dictionary=town.inhabitants.actors.filter(func(a):return a.role=="leper")[0]
	var before_rng:int=town.inhabitants.rng.state
	var initial:=flies(lone)
	Stink.advance(lone,.33)
	var moved:=flies(lone)
	check(initial!=moved and town.inhabitants.rng.state==before_rng and moved.all(func(p):return p==p.snapped(Vector2.ONE*2.)),"Independent moving flies snap to native grid without consuming resident RNG")
	town.queue_redraw();await frame();capture("town")
	# Opening a real modal stops settlement advance, hence no fly clock
	# movement while paused. Directly prove disabled stage frames freeze.
	var time_before:float=Stink.state(lone).elapsed
	await frame()
	check(Stink.state(lone).elapsed==time_before and flies(lone)==moved,"Paused surface frames leave fly phases frozen")
	demo.teleport("village:east")
	await frame()
	var village=demo.stage
	village.set_process(false)
	village._populate_settlement(6427,true)
	var pop=village.inhabitants
	check(village is Village and village.is_leper_testing() and pop.actors.size()==20 and marked(pop),"Actual Village D has twenty distinct Stinky lepers")
	var seeds:Dictionary={}
	var all_variants:Dictionary={}
	var noncontact:=true
	var inv:=Store.export_inventory(demo.inventory).duplicate(true)
	var disease:bool=demo.run.get("diseased",false)
	for a:Dictionary in pop.actors:
		seeds[Stink.state(a).seed]=true
		all_variants[a.look.variant]=true
		noncontact=noncontact and pop._resident_player_gap(a,a.position,village.player)>pop.player_contact_radius+pop._player_resident_radius(a)
	check(seeds.size()==20 and all_variants.size()==9 and noncontact,"Twenty independently seeded flies include all crawl/hobble/walk family poses; never proximity infection")
	# Move real approaching residents without creating contacts; verify
	# the clock advances and the orbit follows the snapped actual actor.
	var actor:Dictionary=pop.actors.filter(func(a):return int(a.look.variant)>=6)[0]
	var at:Vector2=actor.position
	for n in 12:pop.advance(1./60.,village.player)
	check(actor.position!=at and Stink.state(actor).elapsed>.19 and flies(actor).all(func(p):return p.distance_to(actor.position)<100.),"Moving crawler keeps local native flies attached to actual body")
	check(Store.export_inventory(demo.inventory)==inv and demo.run.get("diseased",false)==disease,"Cosmetic state does not change inventory, disease or collision")
	village.queue_redraw();await frame();capture("village-d")
	# Exact screen difference with status removed and restored. Game scene,
	# camera and actor poses are all frozen; only cosmetic fly ink changes.
	if graphical:
		# Compare before CRT jitter/time-based effects, without changing
		# the real surface canvas or the earlier normal-game screenshots.
		current_scene.set_process(false);current_scene.screen_display.hide();await frame()
		var on:=root.get_texture().get_image()
		capture("village-d-native")
		var states:Array[Dictionary]=[]
		for a in pop.actors:states.append(Stink.state(a).duplicate());Stink.clear(a)
		village.queue_redraw();await frame()
		var off:=root.get_texture().get_image()
		for i in pop.actors.size():pop.actors[i][Stink.KEY]=states[i]
		village.queue_redraw();await frame()
		var restored:=root.get_texture().get_image()
		var changed:=0
		var black_ink:=0
		for y in range(110,640):
			for x in range(30,1250):
				if on.get_pixel(x,y)!=off.get_pixel(x,y):
					changed+=1
					if on.get_pixel(x,y).is_equal_approx(Stink.INK):black_ink+=1
		check(changed>40 and changed<2000 and black_ink>40 and on.get_data()==restored.get_data(),"Actual framebuffer changes only sparse native fly pixels and restores exactly")
	print("Stinky status audit: ",checks," checks, ",failures," failures")
	quit(failures)
