extends SceneTree

const Rig=preload("res://wardrobe.gd")
const Visual=preload("res://expedition/follower_visual_rig.gd")
const Body=preload("res://bandit_body_rig.gd")
const Contact=preload("res://expedition/follower_contact_rig.gd")
const Party=preload("res://expedition/follower_party.gd")
const DT:=1./60.
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(msg)
func _initialize()->void:run.call_deferred()

# A body-only rendered follower (or enemy-contact body probe) must not
# seed or read the real attacker cache using an omitted ribbon raster.
# Previously the inherited builder polluted it with an empty image.
func audit_shared_head_frames()->void:
	var visible:=Visual.new()
	var body:=Body.new()
	var full:=Rig.new()
	var contact_rig:=Contact.new()
	for weapon in ["mace","halberd","battle_axe","spear","torch"]:
		for left in [false,true]:
			for heading in [0,3,7]:
				var aim:=Vector2.from_angle(heading*TAU/8.)
				var offhand:="plain_wooden_shield"
				for model in [visible,body,full]:
					model.look.left_arm=weapon if left else offhand
					model.look.right_arm=offhand if left else weapon
					model.set_sword_tattering(.36)
					model.last=[]
				Rig.head_frame_cache.clear()
				full.render("Across",9,heading,0.,aim)
				var expected:=full.spark.get_data()
				var expected_ink:=full.sweep_pigments.get_data()
				var expected_samples:=full.mace_samples.duplicate()
				check(full.spark.get_used_rect().has_area(),"Actual sweep contains native contact")
				Rig.head_frame_cache.clear()
				visible.render("Across",9,heading,0.,aim)
				body.render("Across",9,heading,0.,aim)
				check(Rig.head_frame_cache.is_empty(),"Visual-only and bandit-body rigs cannot cache absent attack art")
				full.last=[]
				full.render("Across",9,heading,0.,aim)
				check(full.spark.get_data()==expected and full.sweep_pigments.get_data()==expected_ink and full.mace_samples==expected_samples,"True player head contact unaffected by omitted follower trail")
				if weapon in ["mace","halberd","battle_axe"]:
					contact_rig.clear_contact_cache()
					contact_rig.set_sword_tattering(.36)
					contact_rig.build(weapon,offhand,left,9,aim)
					check(contact_rig.spark.get_data()==expected and contact_rig.sweep_pigments.get_data()==expected_ink and contact_rig.mace_samples==expected_samples,"Actual follower shares exact player head frame and chronological samples")
					var saved:=contact_rig.spark.get_data()
					full.last=[]
					full.render("Across",8,heading,0.,aim)
					check(contact_rig.spark.get_data()==saved,"Shared canonical head frame retains independent reflected contact images")

func audit_cache()->void:
	var c:=Contact.new()
	var exact:=Rig.new()
	var cases:Array=[]
	for weapon in ["sword","spear","mace","halberd","battle_axe"]:
		for left in [false,true]:
			for heading in [0,5,7]:
				cases.append([weapon,"plain_wooden_shield",left,6,Vector2.from_angle(heading*TAU/8.+.11)])
	# Revisit the hot entries in reverse order after unrelated poses.
	for trial in 2:
		var order:=cases.duplicate()
		if trial==1:order.reverse()
		for case in order:
			var weapon:String=case[0]
			var offhand:String=case[1]
			var left:bool=case[2]
			var frame:int=case[3]
			var aim:Vector2=case[4]
			var heading:=posmod(roundi(aim.angle()*8./TAU),8)
			exact.look.right_arm=offhand if left else weapon
			exact.look.left_arm=weapon if left else offhand
			exact.render("Jab" if weapon=="spear" else "Across",frame,heading,0.,aim)
			c.build(weapon,offhand,left,frame,aim)
			check(c.spark.get_data()==exact.spark.get_data() and (weapon!="sword" or c.sword_regions.get_data()==exact.sword_regions.get_data()),"Cached contact identical to full authored pose")
			check(c.sweep_pigments.get_data()==exact.sweep_pigments.get_data(),"Cached ribbon identical to real Wardrobe art")
	check(c.cache_hits>=cases.size() and c.cache_misses==cases.size(),"Every non-consecutive repeated signature hits bounded LRU")
	# Independent exact angle in the same eight-heading bucket cannot reuse
	# another thrust's contact raster or overwrite its immutable texture.
	c.clear_contact_cache()
	var aim_a:=Vector2.from_angle(.031)
	var aim_b:=Vector2.from_angle(.081)
	c.build("spear","plain_wooden_shield",false,6,aim_a)
	var saved:Image=c.spark
	var saved_pixels:=saved.get_data()
	var saved_texture:=c.contact_texture()
	var old_tip:=c.strike_tip
	c.build("spear","plain_wooden_shield",false,6,aim_b)
	check(c.cache_misses==2 and c.strike_tip.distance_to(old_tip)>.5,"Exact continuous aim splits same-heading spear signatures")
	check(saved.get_data()==saved_pixels,"Building another thrust cannot mutate previously cached raster")
	c.build("spear","plain_wooden_shield",false,6,aim_a)
	check(c.spark==saved and c.contact_texture()==saved_texture,"Repeated non-consecutive aim reuses immutable image and uploaded texture")
	var misses:=c.cache_misses
	c.build("spear","buckler",false,6,aim_a)
	c.build("spear","plain_wooden_shield",true,6,aim_a)
	c.build("spear","plain_wooden_shield",false,7,aim_a)
	c.build("spear","plain_wooden_shield",false,6,Vector2.UP)
	c.sword_tatter_percent=25
	c.build("sword","plain_wooden_shield",false,6,aim_a)
	c.sword_tatter_percent=50
	c.build("sword","plain_wooden_shield",false,6,aim_a)
	check(c.cache_misses==misses+6,"Offhand, hand, frame, heading, weapon and wear separate geometry")
	for i in Contact.CONTACT_CACHE_LIMIT+12:
		c.build("spear","plain_wooden_shield",false,6,Vector2.from_angle(-.31+float(i)*.005))
	check(c.contact_cache.size()==Contact.CONTACT_CACHE_LIMIT and c.cache_evictions>0 and c.cache_bytes<24*1024*1024,"Unique-angle history is bounded and evicts old masks")
	check(saved.get_data()==saved_pixels,"Even eviction cannot mutate a retained actor's image")

func records()->Array:
	var result:Array=[]
	var weapons:=["sword","sword","spear","spear","spear","mace","halberd","battle_axe"]
	for i in weapons.size():
		var look:=Rig.DEFAULT.duplicate(true)
		look.tunic=true;look.head="nasal";look.chest="mail"
		look.right_arm="plain_wooden_shield" if i%2 else weapons[i]
		look.left_arm=weapons[i] if i%2 else "plain_wooden_shield"
		result.append({"id":"cache-knight-%d"%i,"name":"Test knight %d"%i,"role":"knight","body":"male","combat":true,"hp":100.,"price":5,"look":look})
	return result

# The original rectangular query, intentionally retained only in this test
# as an independent oracle for BODY/TIP precedence and contact point.
func reference_hit(scene,model,foot:Vector2,enemy)->Array:
	var had:bool=scene.enemy_poses.has(enemy)
	var prior:Variant=scene.enemy_poses.get(enemy)
	var old:bool=scene.mask_only
	scene.mask_only=true
	if not enemy.creature.is_empty():scene._draw_creature(enemy)
	elif enemy.dragon:scene._draw_dragon(enemy)
	else:scene._draw_turning_enemy(enemy)
	scene.mask_only=old
	var data:Array=scene.enemy_poses.get(enemy,[])
	if had:scene.enemy_poses[enemy]=prior
	else:scene.enemy_poses.erase(enemy)
	if data.is_empty():return [0,Vector2.INF]
	var top:=foot.snapped(Vector2(2,2))-Vector2(model.ANCHOR)*2.
	var bounds:Rect2i=model.spark.get_used_rect()
	var box:=Rect2(top+Vector2(bounds.position)*2.,Vector2(bounds.size)*2.)
	var overlap:=box.intersection(data[0])
	if not overlap.has_area():return [0,Vector2.INF]
	var body:BitMap=scene._mask(data[1])
	var inv:Transform2D=data[2]
	var region:Rect2=data[3]
	var zone:=0
	var contact:=Vector2.INF
	for y in range(floori(overlap.position.y/2.),ceili(overlap.end.y/2.)):
		for x in range(floori(overlap.position.x/2.),ceili(overlap.end.x/2.)):
			var pixel:=Vector2(x*2+1,y*2+1)
			if not box.has_point(pixel):continue
			var local:=Vector2i((pixel-top)*.5)
			var hit:int=model.sword_zone_at(local) if model.split_sword_sweep else (Rig.SwordZone.BODY if model.spark.get_pixelv(local).a>.13 else 0)
			if hit==0:continue
			var sample:Vector2=inv*pixel-data[4]+region.position
			if region.has_point(sample) and body.get_bitv(Vector2i(sample)):
				contact=pixel
				if hit==Rig.SwordZone.BODY:return [hit,contact]
				zone=hit
	return [zone,contact]

func sample_tick(g,party,enemy,frame:int,compare:bool)->int:
	var hits:=0
	for a in party.actors:
		party._contact_at(a,frame)
		g.painting.contact_margin_enabled=false # verify exact cached base path
		var result:int=g.painting.follower_hit_zone(party.contact,a.pos,enemy)
		g.painting.contact_margin_enabled=true
		if result>0:hits+=1
		if compare:
			var expected:=reference_hit(g.painting,party.contact,a.pos,enemy)
			check(result==expected[0] and (result==0 or g.painting.follower_contact_point==expected[1]),"Indexed hit returns same exact native zone and point as legacy rectangular scan")
	return hits

func profile(g,party,enemy,use_cache:bool)->Dictionary:
	party.contact.clear_contact_cache()
	party.contact.cache_enabled=use_cache
	# First synchronized swing warms identical trajectories and masks;
	# compare three subsequent actual six-frame party swings.
	for frame in range(4,10):sample_tick(g,party,enemy,frame,false)
	var warm:Array[float]=[]
	var hits:=0
	for repetition in 3:
		for frame in range(4,10):
			var started:=Time.get_ticks_usec()
			hits+=sample_tick(g,party,enemy,frame,false)
			warm.append(float(Time.get_ticks_usec()-started)/1000.)
	warm.sort()
	return {"median_ms":warm[warm.size()/2],"p95_ms":warm[floori(warm.size()*.95)],"max_ms":warm[-1],"hits":hits,"cache_hits":party.contact.cache_hits,"misses":party.contact.cache_misses,"textures":party.contact.texture_builds,"bytes":party.contact.cache_bytes}

func cold_attack_trial(g,party,center:Vector2,prewarm:bool)->Dictionary:
	party.contact.clear_contact_cache()
	party.contact.cache_enabled=true
	party.prewarm_enabled=prewarm
	party.prewarm_builds=0;party.prewarm_usec=0
	g.enemies.clear()
	g.painting.sparks.clear();g.painting.chunks.clear()
	var enemy=g.Devil.new()
	g._configure_enemy(enemy,"penitent")
	enemy.pos=center;enemy.hp=1000.;enemy.max_hp=1000.;enemy.cooldown=100.;enemy.mode="idle"
	g.enemies.append(enemy)
	g.player=center-Vector2(70,0)
	for i in party.actors.size():
		var a=party.actors[i]
		var aim:=Vector2.from_angle(.045+float(i%3)*.035)
		a.pos=center-aim*(40.+float(i%2)*4.)
		a.facing=aim;a.waiting=false;a.attack_time=0.;a.hit.clear();a.recovery=0.
		a.hit_stun=0.;a.invulnerable=0.;a.velocity=Vector2.ZERO;a.target=enemy
		a.trail_frame=-1;a.trail_signature=[];party._pose(a,"Jab" if a.weapon=="spear" else "Across",0,aim)
	var values:Array[float]=[]
	var trace:Array=[]
	for tick in ceili(Party.CONTACT_TIME/DT):
		var begun:=Time.get_ticks_usec()
		party.advance(DT)
		values.append(float(Time.get_ticks_usec()-begun)/1000.)
		trace.append([enemy.hp,party.actors.map(func(a):return [a.clip,a.frame,a.attack_time,a.hit.size()])])
	return {"values":values,"trace":trace,"prewarmed":party.prewarm_builds,"prewarm_ms":float(party.prewarm_usec)/1000.,"misses":party.contact.cache_misses}

func cold_stats(values:Array[float])->Dictionary:
	var avg:=0.
	var sorted:=values.duplicate();sorted.sort()
	for value in sorted:avg+=value
	return {"mean_ms":avg/sorted.size(),"p95_ms":sorted[floori(sorted.size()*.95)],"max_ms":sorted[-1]}

func audit_cold_prewarm(g,party,center:Vector2)->void:
	var before:Array[float]=[]
	var after:Array[float]=[]
	var warms:=0
	var warm_cost:=0.
	for i in 3:
		var baseline:Dictionary
		var improved:Dictionary
		# Alternate order to avoid a simple warm-machine bias; underlying
		# canonical trajectory art was already warmed in the prior audit.
		if i%2==0:
			baseline=cold_attack_trial(g,party,center,false)
			improved=cold_attack_trial(g,party,center,true)
		else:
			improved=cold_attack_trial(g,party,center,true)
			baseline=cold_attack_trial(g,party,center,false)
		before.append_array(baseline.values);after.append_array(improved.values)
		warms+=int(improved.prewarmed);warm_cost+=float(improved.prewarm_ms)
		check(baseline.trace==improved.trace,"Speculative mask preparation preserves exact attack clock, poses and damage each tick")
		check(improved.prewarmed>0 and improved.prewarmed<=ceili(Party.CONTACT_TIME/DT),"At most one committed future mask per quiet tick")
	print("Eight-follower cold actual party physics (3 paired synchronized attacks): no prewarm ",cold_stats(before),"; prewarm ",cold_stats(after),"; note ",warms," masks moved into spare attack ticks, total ",warm_cost," ms")
	g.enemies.clear()
	for a in party.actors:a.attack_time=-1.;a.recovery=0.;a.target=null
	var warm_count:int=party.prewarm_builds
	var miss_count:int=party.contact.cache_misses
	for tick in 8:party.advance(DT)
	check(party.prewarm_builds==warm_count and party.contact.cache_misses==miss_count,"Idle/walking with no committed target never builds hypothetical contact masks")

func run()->void:
	audit_shared_head_frames()
	audit_cache()
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame;await process_frame
	var demo=flow.active
	demo.store.directory="user://follower-contact-cache-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	demo.run.followers=records()
	demo._enter_floor(0)
	var deadline:=Time.get_ticks_msec()+20000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	check(demo._in_floor(),"Real expedition floor loaded for synchronized followers")
	if not demo._in_floor():quit(failures+1);return
	var g=demo.stage
	g.set_process(false);g.set_physics_process(false);demo.set_process(false)
	var party=g.follower_party
	check(party!=null and party.actors.size()==8,"Eight actual combat follower rigs")
	if party==null or party.actors.size()!=8:quit(failures+1);return
	party.initialize()
	var center:=Vector2.INF
	for room:Vector2 in g.plan.rooms:
		if g._resolve(room,13.).distance_to(room)<.2 and g._clear_path(room-Vector2(50,0),room+Vector2(50,0),10.):center=room;break
	check(center.is_finite(),"Open room with real enemy atlas available")
	if not center.is_finite():quit(failures+1);return
	g.enemies.clear()
	var enemy=g.Devil.new()
	g._configure_enemy(enemy,"penitent")
	enemy.pos=center;enemy.hp=1000.;enemy.max_hp=1000.;enemy.cooldown=100.;enemy.mode="idle"
	g.enemies.append(enemy)
	for i in party.actors.size():
		var a=party.actors[i]
		# Four distinct exact spear/weapon angles and multiple handedness;
		# all land their same native contact frames on a single real enemy.
		var aim:=Vector2.from_angle(.045+float(i%3)*.035)
		a.pos=center-aim*(40.+float(i%2)*4.)
		a.facing=aim
		a.waiting=false
		a.attack_time=0.
	var compared:=0
	party.contact.cache_enabled=true
	for iteration in 2:
		for frame in range(4,10):compared+=sample_tick(g,party,enemy,frame,true)
	check(compared>0,"Actual atlas intersections occur during synchronized follower swings")
	var baseline:=profile(g,party,enemy,false)
	var cached:=profile(g,party,enemy,true)
	print("Eight-follower native contact timing (6 synchronized frames, three warm swings): uncached ",baseline,"; cached ",cached)
	check(baseline.hits==cached.hits and cached.hits>0,"Caching preserves all actual hit results across the eight synced attacks")
	check(cached.misses<baseline.misses and cached.cache_hits>cached.misses and cached.textures<baseline.textures,"Repeated synchronized attacks skip raster generation and redundant GPU texture uploads")
	# Actual state machine still executes each crossed frame, hits only once
	# per actor/target and preserves player swing/health. Damage need not kill
	# the high-HP fixture for timing validation.
	var initial_hp:float=enemy.hp
	var player_hp:float=g.hp
	var swing:int=g.swing_id
	for a in party.actors:
		a.attack_time=0.;a.hit.clear();a.recovery=0.
	for tick in ceili(Party.CONTACT_TIME/DT)+2:
		for a in party.actors:
			if a.attack_time>=0.:party._attack(a,DT)
	check(enemy.hp<initial_hp and party.actors.all(func(a):return a.attack_time<0.),"Real attack state machine deals damage and completes on its original clock")
	check(g.hp==player_hp and g.swing_id==swing,"Follower contacts do not modify player attack state")
	audit_cold_prewarm(g,party,center)
	print("Follower contact cache audit ",checks," checks; failures ",failures)
	quit(failures)