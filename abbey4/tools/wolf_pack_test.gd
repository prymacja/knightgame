extends SceneTree
const Pack=preload("res://wolf_pack.gd")
var checks:=0
var failures:=0
var game
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",what)
func make_wolf(id:String,at:Vector2):
	var d=game.Devil.new();d.pos=at;game._configure_enemy(d,id);d.cooldown=0.;game.enemies.append(d);return d
func frame()->void:
	game.wolf_pack.prepare(game,1./60.)
	for d in game.enemies:game._devil(d,1./60.)
	game.invulnerable=maxf(0.,game.invulnerable-1./60.)
func spread()->float:
	var angles:Array[float]=[]
	for d in game.enemies:
		if d.hp>0. and Pack.is_wolf(d):angles.append((Vector2(d.pos)-Vector2(game.player)).angle())
	angles.sort()
	var gap:=0.
	for i in angles.size():gap=maxf(gap,fposmod(angles[(i+1)%angles.size()]-angles[i],TAU))
	return TAU-gap
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	current_scene.open_destination("dungeon")
	await process_frame
	game=current_scene.active
	game.set_process(false);game.set_physics_process(false)
	game.phase=game.Phase.FIGHT;game.settings.godmode=true
	game.settings.enemy_speed=1.;game.settings.enemy_attack=1.;game.settings.enemy_recovery=1.
	game.enemies.clear()
	# Choose a real navigable arena room for unobstructed group maneuvers.
	var center:=Vector2.INF
	for y in range(120,400,12):
		for x in range(340,1480,12):
			var c:=Vector2(x,y)
			var open:=true
			for h in 16:
				var p:=c+Vector2.from_angle(h*TAU/16.)*78.
				if not game._actor_position_clear(p,13.) or not game._clear_path(p,c,13.):open=false;break
			if open:center=c;break
		if center.is_finite():break
	check(center.is_finite(),"Find clear real arena ring")
	if not center.is_finite():quit(1);return
	game.player=center;game.direction=Vector2.RIGHT
	var lone=make_wolf("wolf",center+Vector2.RIGHT*55.)
	frame()
	check(lone.mode=="idle" and lone.canid_pose=="Bow" and not game.wolf_pack.has_group(lone),"Lone wolf warns instead of lunging without a telegraph")
	for i in 100:
		frame()
		if lone.mode=="wind":break
	check(lone.mode=="wind" and lone.canid_leap,"Lone wolf commits its first leaping bite after warning")
	game.enemies.clear()
	var dog=make_wolf("dog",center+Vector2.RIGHT*42.)
	var w=make_wolf("wolf",center+Vector2.LEFT*53.)
	frame()
	check(not game.wolf_pack.has_group(dog) and not game.wolf_pack.has_group(w) and dog.canid_pose in ["Bow","Play"] and w.canid_pose=="Bow","Dogs warn or play independently, never pack members")
	game.enemies.clear()
	var pack:Array=[]
	for i in 4:
		var at:=center+Vector2.from_angle(-.75+float(i)*.50)*76.
		pack.append(make_wolf(["wolf","wolf_brown","wolf_black","wolf_white"][i],at))
	game.wolf_pack.prepare(game,1./60.)
	check(game.wolf_pack.groups.size()==1 and pack.all(func(d):return game.wolf_pack.has_group(d)),"All four living fur variants coordinate together")
	var slots:Dictionary=game.wolf_pack.groups[0].slots
	check(slots.size()==4 and slots.values().all(func(a):return is_finite(float(a))),"Four separate non-overlapping ring assignments")
	var strikes:Dictionary={};var starts:Array[int]=[];var legal:=true;var simultaneous:=false;var stalk:=false;var ground_bite:=false
	for tick in 900:
		var old:Array=pack.map(func(d):return d.mode)
		frame()
		var attacking:=0
		for i in pack.size():
			var d=pack[i]
			if not game._actor_position_clear(d.pos,d.radius):legal=false
			if d.canid_pose in ["StalkLeft","StalkRight"]:stalk=true
			if d.mode=="wind":
				if not d.canid_leap:ground_bite=true
				attacking+=1
				if old[i]!="wind":strikes[d]=int(strikes.get(d,0))+1;starts.append(tick)
		if attacking>1:simultaneous=true
	check(legal,"Fifteen seconds of pack movement retains collision clearance")
	check(not simultaneous,"No synchronized stacked windups")
	check(stalk and ground_bite,"Actual pack members stalk with turned heads and follow pounces with grounded bites")
	check(starts.size()>=4 and strikes.size()>=3,"Alternating real attack windups from at least three wolves")
	var gap_ok:=true
	for i in range(1,starts.size()):
		if starts[i]-starts[i-1]<floori(Pack.BITE_GAP*60.)-1:gap_ok=false
	check(gap_ok,"Attack pressure is staggered, not simultaneous")
	check(spread()>PI,"Wolves occupy both sides of their prey instead of stacking")
	print("Wolf bite starts: ",starts," distinct ",strikes.size()," angular spread ",spread())
	# A dead or stunned lead cannot hold the pack's attack permission.
	for d in pack:d.mode="idle";d.cooldown=0.;d.hit_stun=0.
	game.wolf_pack.prepare(game,2.)
	var lead=game.wolf_pack.groups[0].lead
	check(lead!=null,"Pack elects ready lead after prior attacks")
	if lead!=null:
		lead.hp=0.
		game.wolf_pack.prepare(game,1./60.)
		check(not game.wolf_pack.has_group(lead) and game.wolf_pack.groups[0].lead!=lead,"Dead packmate immediately releases the lead and ring slot")
		game.enemies.erase(lead)
		pack.erase(lead)
	var next=game.wolf_pack.groups[0].lead
	if next!=null:
		next.hit_stun=1.
		game.wolf_pack.prepare(game,1./60.)
		check(game.wolf_pack.groups[0].lead!=next,"Hit-stunned packmate releases attack turn")
		for d in pack:d.hit_stun=0.
	else:check(false,"Find next packmate for stun test")
	# Losing all nearby companions and reforming a pack cannot reset the
	# most recent bite time. This also covers a lone wolf joining a pack.
	game.enemies.clear()
	var first=make_wolf("wolf",center+Vector2.RIGHT*76.)
	var second=make_wolf("wolf_black",center+Vector2.LEFT*76.)
	game.wolf_pack.prepare(game,.01);game.wolf_pack.note_bite(first)
	var before_split:Vector2=second.pos
	second.pos=center+Vector2(500.,0.)
	game.wolf_pack.prepare(game,.29)
	check(not game.wolf_pack.has_group(first),"Separated wolves lose temporary pack membership")
	second.pos=before_split;game.wolf_pack.prepare(game,.29)
	check(game.wolf_pack.has_group(first) and game.wolf_pack.groups[0].lead==null and float(game.wolf_pack.groups[0].next_bite)>game.wolf_pack.clock,"Reformed pack preserves original bite interval")
	# Actual contact and guard were already validated for each lone variant;
	# a pack survives the same native contact/recovery path unchanged.
	game.enemies.clear()
	var shield_wolf=make_wolf("wolf",center+Vector2.RIGHT*54.)
	make_wolf("wolf_white",center+Vector2.LEFT*76.)
	game.inventory.body.left_arm="shield";game.inventory.body.right_arm="sword"
	game.inventory.set_condition("shield",1.,false)
	game.guard=true;game.guard_age=.40;game.direction=Vector2.RIGHT;game.hp=100
	game.barrier=game.guard_capacity("shield")
	var barrier:float=game.barrier
	# Check committed attack even if the group loses its initial lead.
	shield_wolf.mode="wind";shield_wolf.timer=.001;shield_wolf.strike=Vector2.LEFT
	frame()
	check(game.barrier<barrier and game.hp==100 and shield_wolf.mode=="stagger","Real pack bite uses ordinary shield block and recoil")
	if DisplayServer.get_name()!="headless":
		game.guard=false;game.enemies.clear();game.inventory.body.left_arm="";game.inventory.body.right_arm="torch"
		# Ordinary debug global light makes the four distinct coat variants
		# and spatial formation readable in the actual game capture.
		game.settings.global_light=.62;game.settings.brightness=1.
		for i in 4:make_wolf(["wolf","wolf_brown","wolf_black","wolf_white"][i],center+Vector2.from_angle(float(i)*TAU/4.)*76.)
		# Capture a moving stalk instead of only the initial warning.
		for i in 155:
			frame()
			if game.enemies.filter(func(e):return e.canid_pose in ["StalkLeft","StalkRight"]).size()>=2:break
		game._process(0.);game.painting.queue_redraw()
		for i in 4:await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("wolf-pack-game.png"))==OK,"Actual in-game pack capture")
	# Use actual seeded expedition alert sensing; a companion can copy a
	# live packmate's deadline but never generate perpetual alert or pull dogs.
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://wolf-pack-audit"
	demo.seed_text="42";demo._start_run();demo._enter_floor(0)
	game=demo.stage;game.set_physics_process(false);game.set_process(false)
	await process_frame
	game.enemies.clear();game.alerted_until.clear()
	var room:=Vector2.INF
	for c:Vector2 in game.plan.rooms:
		if c.distance_to(game.player)>290. and game._actor_position_clear(c,16.) and game._actor_position_clear(c+Vector2.RIGHT*34.,16.) and game._clear_path(c,c+Vector2.RIGHT*34.):room=c;break
	check(room.is_finite(),"Find distant clear room on real generated floor")
	if room.is_finite():
		var a=make_wolf("wolf_brown",room)
		var b=make_wolf("wolf_white",room+Vector2.RIGHT*34.)
		var dog2=make_wolf("dog",room+Vector2.LEFT*32.)
		var distant:Vector2=game.player
		var near:=Vector2.INF
		for h in 16:
			var q:=room+Vector2.from_angle(h*TAU/16.)*72.
			if game._actor_position_clear(q,13.) and game._clear_path(q,a.pos) and game._clear_path(q,b.pos):near=q;break
		check(near.is_finite(),"Find a legal nearby player light witness for both wolves")
		if not near.is_finite():quit(failures+1);return
		# Discover one wolf by a real carried torch, then hide the light before
		# its packmate has seen it. A mere shared alert cannot discover that
		# second wolf nor let it occupy a turn in the first wolf's pack.
		game.player=near
		game.inventory.body.left_arm="";game.inventory.body.right_arm="torch"
		game.inventory.set_condition("torch",1.)
		game.settings.brightness=1.
		game._devil(a,1./60.)
		check(a.flight_lit and game.alerted_until.get(a,0.)>game.clock,"Actual light discovers first wolf")
		game.inventory.body.right_arm=""
		game._devil(b,1./60.)
		game.wolf_pack.prepare(game,1./60.)
		check(not b.flight_lit and b.flight_state=="dark" and not game.alerted_until.has(b) and not game.wolf_pack.has_group(b),"Unlit wolf flees and cannot reserve a lit packmate's turn")
		game.inventory.body.right_arm="torch"
		b.light_probe_wait=0.
		game._devil(b,1./60.)
		game.wolf_pack.prepare(game,1./60.)
		check(b.flight_lit and b.flight_state=="" and game.wolf_pack.has_group(a) and game.wolf_pack.has_group(b),"Real light discovers the second wolf, allowing the two to form a combat pack")
		# Once individually discovered, wolves remember their combat state.
		# Move the player beyond sensing range; share exactly a finite deadline.
		game.player=distant
		for d in [a,b]:d.mode="idle";d.velocity=Vector2.ZERO;d.tactic=""
		game.alerted_until.clear()
		game.alerted_until[a]=game.clock+2.1
		# An untouched wolf without LOS still has its initial neutral tactic,
		# unlike the already fleeing witness. It must not get a pack slot
		# or extend combat by supplying any stale alert record.
		var hidden=make_wolf("wolf_black",room+Vector2.RIGHT*34.)
		for h in 16:
			var p:=room+Vector2.from_angle(h*TAU/16.)*56.
			if game._actor_position_clear(p,13.) and game._clear_path(p,a.pos) and p.distance_to(distant)>230.:
				hidden.pos=p;break
		game.alerted_until[hidden]=game.clock+20.
		game.wolf_pack.prepare(game,1./60.)
		check(game.wolf_pack.has_group(a) and game.wolf_pack.has_group(b) and not game.wolf_pack.has_group(hidden),"Undiscovered neutral wolf cannot occupy a combat slot")
		game._devil(b,1./60.)
		check(game.alerted_until.has(b) and is_equal_approx(float(game.alerted_until.get(b,0.)),float(game.alerted_until[a])),"Nearby illuminated expedition wolf shares finite packmate alert deadline")
		game._devil(dog2,1./60.)
		check(not game.alerted_until.has(dog2) and not game.wolf_pack.has_group(dog2),"Wolf alert never spreads to dogs")
		a.hp=0.;game.clock+=2.2
		b.mode="idle";b.velocity=Vector2.ZERO
		game._devil(b,1./60.)
		check(b.mode=="idle" and game.clock>=float(game.alerted_until.get(b,0.)),"Expired memory is not indefinitely regenerated by packmates")
	print("Wolf pack audit: %d checks, %d failures"%[checks,failures]);quit(1 if failures>0 else 0)
