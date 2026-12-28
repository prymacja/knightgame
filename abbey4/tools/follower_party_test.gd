extends SceneTree
# Real expedition floor, native autonomous hits, waiting/pathfinding,
# enemy commitment, actual death/loot and material receiver proof.
const Party=preload("res://expedition/follower_party.gd")
const Rig=preload("res://wardrobe.gd")
const DT:=1./60.
var checks:=0
var failures:=0
var out:=""
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func _initialize()->void:
	run.call_deferred()
func frames()->void:
	await process_frame
	await process_frame
func snap(name:String)->void:
	if out.is_empty():return
	await frames()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
func person(id:String,role:String,body:String,combat:bool,look:Dictionary)->Dictionary:
	return {"id":id,"name":id,"role":role,"body":body,"combat":combat,"hp":100.,"price":5,"look":look}
func records()->Array:
	var armor:=Rig.DEFAULT.duplicate()
	armor.head="nasal"
	armor.chest="mail"
	armor.tunic=true
	armor.surcoat=true
	armor.cloth=Color("4e617b")
	armor.right_arm="sword"
	armor.left_arm="plain_wooden_shield"
	var monk:=Rig.DEFAULT.duplicate()
	monk.head=""
	monk.chest=""
	monk.tunic=true
	monk.garment="habit_brown"
	monk.hood="hood_up"
	monk.right_arm=""
	monk.left_arm=""
	var priest:=monk.duplicate()
	priest.garment="cassock"
	priest.hood=""
	return [person("Sir Albert","knight","male",true,armor),
		person("Anna","woman","female",false,{"skin":0,"dress":Color("793b46")}),
		person("Old Conrad","elder","elder",false,{"skin":0,"cloth":Color("67684a")}),
		person("Brother Leo","monk","male",false,monk),
		person("Father Peter","priest","male",false,priest)]
func clear_room(g)->Vector2:
	for room:Vector2 in g.plan.rooms:
		if g._resolve(room,13.).distance_to(room)>.2:continue
		if g._resolve(room+Vector2.RIGHT*60.,13.).distance_to(room+Vector2.RIGHT*60.)>.2:continue
		if g._resolve(room-Vector2.RIGHT*48.,13.).distance_to(room-Vector2.RIGHT*48.)>.2:continue
		if g._clear_path(room-Vector2.RIGHT*48.,room+Vector2.RIGHT*60.,10.):return room
	return Vector2.INF
func render(g,name:String)->void:
	g._process(.01)
	g.hud._process(.016)
	g.painting.queue_redraw()
	await snap(name)
func run()->void:
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		out=OS.get_environment("TEMP").path_join("knightgame-followers")
		DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://follower-test"
	demo.seed_text="42"
	demo._start_run()
	demo.run.followers=records()
	demo._enter_floor(0)
	var deadline:=Time.get_ticks_msec()+20000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	check(demo._in_floor(),"Actual generated expedition floor loaded")
	if not demo._in_floor():quit(failures+1);return
	var g=demo.stage
	g.set_process(false)
	g.set_physics_process(false)
	g.resume_game()
	g.settings.godmode=false
	g.settings.global_light=.38
	g.inventory.accessories.assign(["lantern"])
	g.inventory.set_condition("lantern",1.,false)
	g.inventory.lantern_enabled=true
	g.settings.brightness=1.
	g.settings.distance=16.
	g.mouse_in_window=false
	g.zoom_distance=-1.
	g._set_distance(1.)
	check(g.follower_party!=null and g.follower_party.actors.size()==5,"Host configures actual stage party")
	if g.follower_party==null or g.follower_party.actors.size()!=5:quit(failures+1);return
	var party=g.follower_party
	var a=party.actors[0]
	check(a.combat() and a.rig is Rig,"Knight uses actual native Wardrobe")
	var waited:Array[Vector2]=[]
	for i in range(1,party.actors.size()):
		var member=party.actors[i]
		waited.append(member.pos)
		check(member.waiting and not member.combat() and member.pos.distance_to(g.plan.entry)<145.,"Noncombat begins safely at entry")
		check(g._resolve(member.pos,Party.RADIUS).distance_to(member.pos)<.5,"Entry formation avoids walls/props")
	g._physics_process(DT)
	for i in range(1,party.actors.size()):
		check(party.actors[i].pos==waited[i-1] and party.actors[i].waiting,"Noncombat stays at entry until actual Calm")
	# Move to a real open room and make registered enemy itself the target.
	var center:=clear_room(g)
	check(center.is_finite(),"Found real walkable clear combat room")
	if not center.is_finite():quit(failures+1);return
	g.enemies.clear()
	g.player=center-Vector2.RIGHT*45.
	g.direction=Vector2.RIGHT
	a.pos=center
	a.facing=Vector2.RIGHT
	g.spawn_random("penitent",true)
	check(not g.enemies.is_empty(),"Existing real debug spawn records enemy")
	if g.enemies.is_empty():quit(failures+1);return
	var d=g.enemies[-1]
	d.pos=center+Vector2.RIGHT*38.
	d.cooldown=100.
	d.hp=2.
	d.max_hp=2.
	var id:=""
	for key:String in g.actor_by_id:
		if g.actor_by_id[key]==d:id=key
	check(id!="","Actual debug enemy ledger identity")
	var before_gold:int=demo.inventory.gold
	var before_hp:float=g.hp
	var swing:int=g.swing_id
	var first_hp:float=d.hp
	var attacked:=false
	for tick in 240:
		party.advance(DT)
		if a.attack_time>=0.:attacked=true
		if d.hp<first_hp and not out.is_empty():
			await render(g,"combat-hit")
			pass # retain other screenshot paths
			break
		if d.hp<=0.:break
	check(attacked and d.hp<first_hp,"Knight autonomously starts native weapon attack and intersects real enemy atlas")
	# Continue only the same autonomous physics, no direct enemy damage.
	for tick in 360:
		party.advance(DT)
		if d.hp<=0.:break
	check(d.hp<=0. and d.mode=="dead" and g.floor_state.corpses.has("corpse_"+id),"Autonomous kill uses actual gore/death/loot ledger")
	check(g.swing_id==swing and g.hp==before_hp and demo.inventory.gold==before_gold,"Follower attacks never alter player swing, HP, or grant duplicate kill gold")
	# Enemy selects closer knight and commits even if player moves closer.
	g.enemies.clear()
	var attacker=g.Devil.new()
	g._configure_enemy(attacker,"small_demon")
	attacker.pos=center+Vector2.RIGHT*28.
	attacker.cooldown=0.
	attacker.mode="idle"
	g.enemies.append(attacker)
	a.pos=center
	a.record.hp=100.
	a.invulnerable=0.
	a.attack_time=-1.
	a.recovery=0.
	g.player=center-Vector2.RIGHT*45.
	g.alerted_until[attacker]=g.clock+100.
	g._devil(attacker,DT)
	check(attacker.ally_target==a and attacker.mode=="wind","Enemy commits to closest visible combat follower")
	g.player=center+Vector2(28,26)
	var hp_before:float=g.hp
	for tick in 24:
		g._devil(attacker,DT)
		if float(a.record.hp)<100.:break
	check(float(a.record.hp)<100. and g.hp==hp_before,"Committed actual enemy attack damages follower rather than player")
	check(attacker.ally_target==a,"Enemy does not switch target mid-attack")
	var injured:float=a.record.hp
	a.invulnerable=0.
	a.record.hp=.1
	g._receive_enemy_target(attacker)
	check(not a.alive() and a.clip=="Fall" and party.render_entries().any(func(e):return e.actor==a) and party.target_for_enemy(attacker)==null and a.attack_time<0.,"Dead follower cannot attack or be targeted while its collapse plays")
	party.advance_deaths(a.death_remaining-.05)
	check(a.frame==preload("res://human_fall_motion.gd").FRAMES-1 and party.render_entries().any(func(e):return e.actor==a),"Follower reaches final grounded pose")
	party.advance_deaths(.06)
	check(not party.render_entries().any(func(e):return e.actor==a) and g.floor_state.follower_bodies.has(a.record.id),"Follower retires from active draw but its body remains at the death site")
	# Restore living HP for screenshot and save proof.
	a.record.hp=injured
	a.invulnerable=0.
	a.hit_stun=0.
	g.enemies.clear()
	g.player=center
	# Find a room separated from a waiting follower by masonry. Real
	# AStar paths are reused; verify arrival, not a teleport or direct LOS.
	var npc=party.actors[1]
	npc.pos=waited[0]
	var remote:=Vector2.INF
	for room:Vector2 in g.plan.rooms:
		if room.distance_to(npc.pos)>120. and room.distance_to(npc.pos)<550. and not g._clear_path(npc.pos,room,10.) and g._resolve_player(room).distance_to(room)<1.:
			remote=room
			break
	check(remote.is_finite(),"Found real room behind a corner")
	if remote.is_finite():
		g.player=remote
		var initial:Vector2=npc.pos
		for tick in 600:
			party.advance(.1)
			if npc.pos.distance_to(remote)<75.:break
		check(not npc.waiting and npc.pos.distance_to(remote)<75. and initial.distance_to(npc.pos)>40.,"After Calm noncombat follower routes around real corners to player")
		check(g._resolve(npc.pos,Party.RADIUS).distance_to(npc.pos)<.5,"Follower arrival avoids solid terrain")
	# All followers share actual lit shader material and y-sorted pass.
	g.player=center
	var placed:Array[Vector2]=[g.player]
	for member in party.actors:
		member.pos=party._safe_place(center,member.index,placed)
		member.waiting=false
		member.attack_time=-1.
		party._pose(member,"Idle",0,member.pos.direction_to(g.player))
		placed.append(member.pos)
	if not out.is_empty():
		await render(g,"party-calm")
		var tags:Image=g.surface_buffer.get_texture().get_image()
		var matches:=0
		for y in range(tags.get_height()):
			for x in range(tags.get_width()):
				var code:=roundi(tags.get_pixel(x,y).b*255.)
				if code>=58 and code<=66 and code!=60:matches+=1
		check(matches>40 and g.light.get_shader_parameter("follower_count")==5,"Actual GL framebuffer uses independent follower receiver tags")
	g.player=g.plan.camp
	g.begin_camp_view()
	g.set_camp_zoom(1.)
	var camp_positions:Array=[]
	for member in party.actors:
		check(member.camp_position.is_finite() and g._resolve(member.camp_position,Party.RADIUS).distance_to(member.camp_position)<.5,"Camp places each follower in safe separate ring")
		check(not camp_positions.any(func(p):return p.distance_to(member.camp_position)<20.),"Camp follower spacing avoids overlap")
		camp_positions.append(member.camp_position)
	for entry in party.render_entries():
		check(entry.camp,"Seated camp uses dedicated display pose")
		if entry.rig is Rig:
			check(entry.rig.j.clip=="Sit" and entry.rig.look.right_arm=="" and entry.rig.look.left_arm=="","Male follower sits unarmed around camp")
	check(a.rig.look.right_arm=="sword","Camp preserves equipped follower gear")
	if not out.is_empty():
		g.light_camp()
		g.painting.queue_redraw()
		await snap("party-camp")
	g.end_camp_view()
	g.snapshot()
	check(demo.checkpoint(),"Actual party checkpoint succeeds")
	var data:Dictionary=demo.store.load_slot(demo.run.slot)
	check(data.followers.size()==5 and is_equal_approx(float(data.followers[0].hp),injured),"Actual saved follower HP and roster persist")
	check(not data.followers[0].has("rig") and not data.followers[0].has("pos"),"No runtime texture/pose/Node in save record")
	print("Follower party audit: ",checks," checks, failures ",failures)
	quit(failures)
