extends SceneTree
# Real settlement population, exact offer identities, native cursor hit
# testing and gold shop text, including both scrolled settlement maps.
const Travel=preload("res://travel_view.gd")
const Village=preload("res://village_view.gd")
const World=preload("res://world_view.gd")
const Roster=preload("res://expedition/follower_roster.gd")
const Names=preload("res://settlement_names.gd")
const Shops=preload("res://expedition/town_shop_catalog.gd")
const Menu=preload("res://menu_theme.gd")
var checks:=0
var failures:=0
var demo
var pointer
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func audit_population(stage:Travel,label:String)->void:
	var names:Dictionary={}
	var valid:=true
	for actor:Dictionary in stage.inhabitants.actors:
		var name:String=actor.name
		var female:=Names.female_name_role(actor.role,actor.look)
		valid=valid and name in Roster.name_pool(female) and not names.has(name) and actor.display_name==Roster.label(actor)
		names[name]=true
		match str(actor.role):
			"knight":valid=valid and actor.display_name.begins_with("Sir ") and actor.cognomen in Names.knight_titles()
			"bard":valid=valid and actor.cognomen in Names.BARD_TITLES
			"priest","monk","nun","bishop":valid=valid and actor.display_name.begins_with(Names.PREFIXES[actor.role]+" ")
			_:valid=valid and actor.display_name==name
	check(valid and names.size()==stage.inhabitants.actors.size(),label+" every resident uses a unique historical name and correct role title")
	var exact:=true
	for offer:Dictionary in demo.hire_offers:
		var found:Array=stage.inhabitants.actors.filter(func(a):return a.get("offer_id","")==offer.id)
		exact=exact and found.size()==1
		if found.size()==1:
			var actor:Dictionary=found[0]
			exact=exact and actor.role==offer.role and actor.body==offer.body and actor.look==offer.look and actor.name==offer.name and actor.cognomen==offer.cognomen and actor.display_name==Roster.label(offer)
	check(exact and stage.inhabitants.actors.filter(func(a):return a.has("offer_id")).size()==demo.hire_offers.size(),label+" every hire row corresponds to exactly one resident with identical appearance and name")
func point_at(stage:Travel,world:Vector2)->void:
	pointer.pointer_position=stage.get_global_transform_with_canvas()*((world-stage.camera_offset)*stage.size/Travel.MAP_SIZE)
	pointer.reticle.hide()
	stage.queue_redraw()
func witness(stage:Travel,actor:Dictionary,solid:bool)->Vector2:
	var pose:Dictionary=actor.pose
	var foot:Vector2=Vector2(actor.position).snapped(Vector2(2,2))
	var start:=foot+Vector2(pose.offset)
	var mask:BitMap=pose.hover_mask
	for y in range(mask.get_size().y):
		for x in range(mask.get_size().x):
			if mask.get_bit(x,y)!=solid:continue
			var at:=start+Vector2(x,y)*2.+Vector2.ONE
			var hit:=stage.hovered_npc(at)
			if (solid and is_same(hit,actor)) or (not solid and hit.is_empty()):return at
	return Vector2.INF
func hover_audit(stage:Travel,label:String)->void:
	stage.set_process(false)
	var chosen:Dictionary={}
	var point:=Vector2.INF
	# Pick a genuinely visible, distant recruit, so the real camera scroll is
	# exercised rather than testing only a sprite at the initial origin.
	for actor:Dictionary in stage.inhabitants.actors:
		if not actor.has("offer_id") or (actor.position.x<700. and actor.position.y<440.):continue
		stage.player=Vector2(actor.position)+Vector2(70.,35.)
		stage._update_camera()
		var candidate:=witness(stage,actor,true)
		var feet:Vector2=actor.position-stage.camera_offset
		if candidate.is_finite() and feet.y>75. and feet.y<660. and Rect2(Vector2.ZERO,Travel.MAP_SIZE).has_point(candidate-stage.camera_offset):
			chosen=actor;point=candidate;break
	check(not chosen.is_empty() and stage.camera_offset.length_squared()>0.,label+" actual resident visible in scrolled view")
	if chosen.is_empty():return
	point_at(stage,point)
	check(is_same(stage.pointer_npc(),chosen),label+" virtual pointer and native pixel select exact resident")
	var plate:=stage.npc_nameplate(chosen)
	var foot:Vector2=Vector2(chosen.position).snapped(Vector2(2,2))-stage.camera_offset
	check(plate.label==chosen.display_name and plate.rect.position.y>foot.y and Rect2(Vector2.ZERO,Travel.MAP_SIZE).encloses(plate.rect),label+" nameplate anchors beneath feet in screen bounds")
	var empty:=witness(stage,chosen,false)
	check(empty.is_finite() and stage.hovered_npc(empty).is_empty(),label+" transparent parts do not select a resident")
	if DisplayServer.get_name()!="headless":
		await frames()
		await RenderingServer.frame_post_draw
		var hovered:=root.get_texture().get_image()
		check(hovered.save_png(OS.get_temp_dir().path_join("settlement-npc-"+label.to_lower()+".png"))==OK,label+" actual nameplate capture")
		point_at(stage,empty)
		await frames()
		await RenderingServer.frame_post_draw
		var clear:=root.get_texture().get_image()
		var diff:=0
		# Compare the actual rendered plate region, independent of reticle.
		var screen_size:=Vector2(hovered.get_size())
		var region:Rect2=Rect2(plate.rect.position*screen_size/Travel.MAP_SIZE,plate.rect.size*screen_size/Travel.MAP_SIZE)
		for y in range(int(region.position.y),int(region.end.y)):
			for x in range(int(region.position.x),int(region.end.x)):
				if hovered.get_pixel(x,y)!=clear.get_pixel(x,y):diff+=1
		check(diff>70,label+" dark box and text appear in actual framebuffer only on hover")
	pointer.mouse_inside=false
	check(stage.pointer_npc().is_empty(),label+" mouse leaving window hides the nameplate")
	pointer.mouse_inside=true
	point_at(stage,point)
	demo.pause_stage()
	check(stage.pointer_npc().is_empty(),label+" paused menu suppresses resident nameplate")
	demo.resume_stage()
	stage.set_process(false)
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	demo=current_scene.active
	demo.store.directory="user://npc-nameplate-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	demo.set_process(false)
	demo.run.minutes=720.
	demo._update_hud()
	pointer=root.get_node("GamePointer");pointer.set_process(false);pointer.mouse_inside=true
	var town:Travel=demo.stage
	audit_population(town,"Town")
	await hover_audit(town,"Town")
	demo.inventory.gold=10000
	var gold_ok:=true
	for id:String in Shops.MERCHANTS:
		demo._show_shop(id)
		gold_ok=gold_ok and demo.armorer_gold_label.text=="Gold %d"%demo.inventory.gold and demo.armorer_gold_label.get_theme_color("font_color")==Menu.GOLD
		if id=="shop" and DisplayServer.get_name()!="headless":
			await frames()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("settlement-gold-balance.png"))
		demo._leave_supplies()
	check(gold_ok,"All nine shops show the live player Gold balance in gold-colored text")
	demo._show_tavern();demo._show_hire_menu()
	var woman:Dictionary=demo.hire_offers.filter(func(o):return o.role=="woman")[0]
	var before:=town.inhabitants.actors.size()
	check(demo._hire_offer(woman.id) and town.inhabitants.actors.size()==before-1 and town.inhabitants.actors.all(func(a):return a.get("offer_id","")!=woman.id) and Roster.label(demo.run.followers[0])==Roster.label(woman),"Hiring civilian removes exactly her walking resident and retains her real identity")
	demo.resume_stage()
	demo.run.village_id="village_west"
	demo._open_surface("village",Village.entry_position("village_west"));await frames()
	var village:Travel=demo.stage
	audit_population(village,"Village")
	await hover_audit(village,"Village")
	demo._show_shop("supplies")
	check(demo.armorer_gold_label.get_theme_color("font_color")==Menu.GOLD,"Village Provisioner uses the gold balance tint too")
	demo._leave_supplies()
	demo.run.village_id=Village.LEPER_TEST_ID
	demo._open_surface("village",Village.entry_position(Village.LEPER_TEST_ID));await frames()
	audit_population(demo.stage,"Village D")
	check(demo.hire_offers.is_empty() and demo.stage.inhabitants.actors.size()==20,"Leper test retains all twenty named nonhireable residents")
	print("Settlement nameplates audit: ",checks," checks, ",failures," failures")
	quit(failures)
