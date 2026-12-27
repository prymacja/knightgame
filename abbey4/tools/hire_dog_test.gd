extends SceneTree
# Real Tavern -> naming -> save -> physical follower -> dungeon combat.
const Roster=preload("res://expedition/follower_roster.gd")
const Rig=preload("res://expedition/dog_follower_rig.gd")
const Surface=preload("res://surface_party.gd")
const Kind=preload("res://enemy_kind.gd")
const Camp=preload("res://expedition/camp_rules.gd")
const DT:=1./60.
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func snap(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await frames()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("hire-dog-"+name+".png"))
func row(demo,label:String)->Button:
	for child in demo.content.get_children():
		if child is Button and child.text.begins_with(label):return child
	return null
func click(b:Button)->void:
	var at:=b.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=at;motion.global_position=at
	root.push_input(motion,true)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=at;event.global_position=at;event.pressed=down
		root.push_input(event,true)
func clear_room(g)->Vector2:
	for room:Vector2 in g.plan.rooms:
		if g._resolve(room-Vector2.RIGHT*45.,13.).distance_to(room-Vector2.RIGHT*45.)>.2:continue
		if g._resolve(room+Vector2.RIGHT*72.,13.).distance_to(room+Vector2.RIGHT*72.)>.2:continue
		if g._clear_path(room-Vector2.RIGHT*45.,room+Vector2.RIGHT*72.,12.):return room
	return Vector2.INF
func run()->void:
	var model:=Roster.dog_offer(42)
	check(model==Roster.dog_offer(42) and Roster.label(model)=="Dog" and Roster.skills_of(model)==["Combat"],"Independent deterministic dog offer, exact label and skill")
	check(Roster.make_offers(42).size()==7 and Roster.make_offers(42,false).size()==5,"Human offer quotas unchanged")
	check(Roster.recruit({"followers":[]},model).is_empty() and Roster.name_dog(model,"  ").is_empty() and Roster.name_dog(model,"bad\nname").is_empty() and Roster.name_dog(model,"x".repeat(25)).is_empty(),"Unnamed, blank, control and overlong names cannot purchase")
	check(Roster.name_dog(model," Łatek ").name=="Łatek","Trimmed Unicode name preserved")
	check(["follower_cook","mend","heal","sing","confess"].all(func(action):return not Camp.follower_can(model,action)),"Dog has no human-only camp action")
	var full:Dictionary={"followers":[]}
	for i in 8:Roster.recruit(full,Roster.name_dog(Roster.dog_offer(i),"Dog "+str(i)))
	check(full.followers.size()==8 and Roster.recruit(full,Roster.name_dog(model,"Ninth")).is_empty(),"Dog shares original eight-member party cap")
	var variants:Dictionary={}
	for i in 100:variants[Roster.dog_offer(i).look.entity]=true
	check(variants.size()==5,"All five native coats available across visits")
	var rig:=Rig.new()
	var normal:Image=load("res://art/dog_turn_spec.png").get_image()
	normal.convert(Image.FORMAT_RGBA8)
	for id:String in Rig.IDS:
		var atlas:Resource=load("res://art/%s_turn.tres"%id)
		var original:Image=load("res://art/%s_turn.png"%id).get_image()
		original.convert(Image.FORMAT_RGBA8)
		rig.look={"entity":id}
		for clip:String in ["Idle","Walk","Strike","Leap"]:
			var span:Vector2i=atlas.get_meta("clips")[clip]
			for heading in 8:
				var frame:=span.y/2
				rig.render(clip,frame,heading)
				var rect:Rect2i=atlas.get_meta("cells")[(span.x+frame)*8+heading]
				check(rig.pixels.get_data()==original.get_region(rect).get_data() and rig.relief.get_data()==normal.get_region(rect).get_data(),"Native paired %s %s %s"%[id,clip,heading])
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	current_scene.open_destination("expedition")
	await frames()
	var demo=current_scene.active
	demo.store.directory="user://hire-dog-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo.inventory.gold=100
	demo._show_tavern()
	await frames()
	click(row(demo,"Hire followers"))
	await frames()
	var offer:Dictionary=demo.dog_hire_offer.duplicate(true)
	var dog_row:=row(demo,"Dog   |")
	check(dog_row!=null and dog_row.text=="Dog   |   6 gold" and root.get_visible_rect().encloses(dog_row.get_global_rect()),"Actual dog row visible in Tavern Hire list")
	var preview=demo.dialog.find_child("HirePreview",true,false)
	dog_row.grab_focus()
	await frames()
	var portrait:=Surface.new().pixels_for(offer,"Idle",0,2)
	check(preview.visible and preview.displayed_id==offer.id and preview.skills_label.text=="Skills: Combat" and preview.displayed_gear.is_empty() and preview.portrait.texture.get_image().get_data()==portrait.image.get_region(portrait.used).get_data(),"Actual native dog hover/focus portrait, no human gear")
	await snap("offer")
	click(dog_row)
	await frames()
	var field:LineEdit=demo.dialog.find_child("DogName",true,false)
	var buy:Button=demo.dialog.find_child("BuyDog",true,false)
	check(demo.surface_service=="name_dog" and field.has_focus() and buy.disabled and demo.inventory.gold==100 and demo.run.followers.is_empty(),"Name prompt focused; blank disabled; no early charge")
	await snap("name")
	click(row(demo,"Back"))
	await frames()
	check(demo.surface_service=="hire" and demo.dog_hire_offer==offer and demo.inventory.gold==100,"Cancel preserves offer and gold")
	click(row(demo,"Dog   |"))
	await frames()
	field=demo.dialog.find_child("DogName",true,false)
	buy=demo.dialog.find_child("BuyDog",true,false)
	field.text="Rufus";field.text_changed.emit(field.text)
	var old_dir:String=demo.store.directory
	var blocker:="user://hire-dog-blocker-"+str(Time.get_ticks_usec())
	var file:=FileAccess.open(blocker,FileAccess.WRITE)
	file.store_string("block");file.close()
	demo.store.directory=blocker
	check(not demo._confirm_dog_name(offer.id,"Rufus") and demo.inventory.gold==100 and demo.run.followers.is_empty() and demo.dog_hire_offer==offer and demo.run.follower_serial==0,"Failed save leaves price, ID, offer and party unchanged")
	demo.store.directory=old_dir
	DirAccess.remove_absolute(ProjectSettings.globalize_path(blocker))
	await frames()
	click(buy)
	await frames()
	check(demo.run.followers.size()==1 and demo.inventory.gold==94 and demo.dog_hire_offer.is_empty() and row(demo,"Dog   |")==null,"One successful purchase removes stock and charges once")
	if demo.run.followers.is_empty():quit(failures+1);return
	var member:Dictionary=demo.run.followers[0]
	check(member.name=="Rufus" and member.look==offer.look and member.role=="dog" and member.body=="dog" and member.combat and member.skills==["Combat"] and not member.has("name_pending"),"Named persistent Combat-only dog, exact coat")
	check(not demo._confirm_dog_name(offer.id,"Duplicate") and demo.inventory.gold==94,"Repeated purchase cannot charge twice")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.followers[0].name=="Rufus" and saved.followers[0].look==member.look,"Saved exact dog and coat")
	var surface=demo.stage.followers
	check(surface.actors.size()==1 and surface.actors[0].record.name=="Rufus" and surface.actors[0].pose.texture!=null,"Actual Town party native dog actor")
	demo.resume_stage()
	await snap("town")
	demo.run.village_id="village_west"
	demo._open_surface("village")
	await frames()
	demo._show_tavern()
	await frames()
	click(row(demo,"Hire followers"))
	await frames()
	check(demo.run.location=="village" and demo.hire_offers.size()==5 and row(demo,"Dog   |")!=null and demo.stage.followers.actors.size()==1,"Ordinary Village offers dog separately while keeping named Town-acquired follower")
	demo.resume_stage()
	demo._enter_floor(0)
	var deadline:=Time.get_ticks_msec()+30000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	check(demo._in_floor(),"Actual dungeon loaded")
	if not demo._in_floor():quit(failures+1);return
	var g=demo.stage
	g.set_process(false);g.set_physics_process(false);g.resume_game()
	g.settings.global_light=.38
	g.settings.godmode=false
	g.mouse_in_window=false
	var party=g.follower_party
	check(party.actors.size()==1 and party.actors[0].rig is Rig and party.actors[0].combat() and not party.actors[0].waiting and party.actors[0].weapon=="dog_bite","Actual physical native dog follower")
	var a=party.actors[0]
	var center:=clear_room(g)
	check(center.is_finite(),"Real clear dungeon room")
	if not center.is_finite():quit(failures+1);return
	g.enemies.clear()
	g.player=center-Vector2.RIGHT*45.
	g.direction=Vector2.RIGHT
	a.pos=center
	a.facing=Vector2.RIGHT
	g.spawn_random("penitent",true)
	var d=g.enemies[-1]
	d.pos=center+Vector2.RIGHT*25.
	d.hp=2.;d.max_hp=2.;d.cooldown=100.
	var initial_hp:float=d.hp
	var misses:int=party.contact.cache_misses
	var bite:=false
	for tick in 60:
		party.advance(DT)
		bite=bite or a.clip=="Strike"
		if d.hp<initial_hp:break
	check(bite and d.hp<initial_hp and a.hit.size()==1 and a.trail_texture==null and party.contact.cache_misses==misses,"Native bite damages once without human weapon geometry")
	var after:float=d.hp
	var end:float=Kind.canine_attack_profile(offer.look.entity,false).wind+Kind.canine_attack_profile(offer.look.entity,false).recover
	while a.attack_time>=0. and a.attack_time<=end:
		party.advance(DT)
	check(d.hp==after,"Bite recovery cannot deal duplicate damage")
	a.pos=center;a.attack_time=-1.;a.recovery=0.;a.dog_leap_ready=true
	d.pos=center+Vector2.RIGHT*70.;d.hp=2.;d.mode="idle"
	var leap:=false
	var start:Vector2=a.pos
	for tick in 60:
		party.advance(DT)
		leap=leap or a.clip=="Leap"
		if d.hp<2.:break
	check(leap and a.pos.distance_to(start)>10. and d.hp<2. and a.hit.size()==1,"Native committed leap advances and bites once")
	g._process(.01);g.painting.queue_redraw()
	await snap("dungeon")
	if DisplayServer.get_name()!="headless":
		var tags:Image=g.surface_buffer.get_texture().get_image()
		var count:=0
		for y in tags.get_height():
			for x in tags.get_width():
				if roundi(tags.get_pixel(x,y).b*255.)==58:count+=1
		print("Dog receiver tag pixels: ",count,"; mask ",g.light.get_shader_parameter("follower_dogs"))
		check(count>40 and g.light.get_shader_parameter("follower_dogs")==1,"Actual GL dog receiver uses isolated unique material tag")
	g.enemies.clear()
	var attacker=g.Devil.new()
	g._configure_enemy(attacker,"small_demon")
	attacker.pos=a.pos+Vector2.RIGHT*23.
	g.enemies.append(attacker)
	a.invulnerable=0.
	var player_hp:float=g.hp
	check(party.target_for_enemy(attacker)==a,"Enemy sees nearby dog as combat target")
	party.receive(attacker,a)
	check(a.hp<100. and g.hp==player_hp,"Dog receives independent enemy damage")
	g.enemies.clear()
	g.player=g.plan.camp
	g.begin_camp_view()
	var entries:Array=party.render_entries()
	check(entries.size()==1 and entries[0].camp and entries[0].rig is Rig,"Camp uses native canine hearth pose")
	g.light_camp();g.painting.queue_redraw()
	await snap("camp")
	g.end_camp_view()
	g.snapshot()
	var injured:float=a.hp
	check(demo.checkpoint(),"Actual injured dog checkpoint succeeds")
	saved=demo.store.load_slot(demo.run.slot)
	check(saved.followers[0].name=="Rufus" and saved.followers[0].hp==injured and saved.followers[0].look==offer.look,"Dog name, coat and HP preserved across checkpoint")
	a.record.hp=0.
	check(party.render_entries().is_empty() and party.target_for_enemy(attacker)==null,"Dead dog omitted from draw and enemy targets")
	print("Dog hire audit: ",checks," checks, failures ",failures)
	quit(failures)
