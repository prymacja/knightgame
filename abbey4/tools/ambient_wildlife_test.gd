extends SceneTree
# Seeded overlay, actual expedition entry, passive/hostile distinction,
# independent loot, permanent setpiece marks and saved encounter restore.
const Pool=preload("res://expedition/wildlife_pool.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
const Kind=preload("res://enemy_kind.gd")
const Roster=preload("res://expedition/follower_roster.gd")
const Blade=preload("res://blade.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func data(seed_value:int,terrain:="forest",theme:="bear")->Dictionary:
	return {"seed":seed_value,"terrain":terrain,"approach":Vector2.RIGHT,"return_position":Vector2(812,512),"return_zoom":1,"regional_encounter_v5":true,"regional_props_v6":true,"wide_arena_v7":true,"ambient_wildlife_v8":true,"regional_theme":theme,"difficulty":Pool.REGIONAL_MODES[theme],"wildlife_pool_v2":true,"wildlife_coats_v3":true,"outdoor_hives_v1":true,"state":Land.state()}
func candidates(seed_value:int,terrain:="forest")->Array:
	var center:=Land.WIDE_BOUNDS.get_center()
	var theme:="bear" if terrain!="plains" else "wolves"
	var primary:=Pool.place(Pool.generate_regional(seed_value,terrain,theme,true),center+Vector2(110,0),Vector2.RIGHT,seed_value)
	return Pool.place_incidental(seed_value,terrain,primary,center-Vector2(300,0),Land.clear_middle(Land.WIDE_BOUNDS))
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false)
func capture(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage.settings.distance=16.;stage.zoom_distance=-1.;stage._set_distance(1.)
	stage.direction=Vector2.RIGHT;stage.mouse_in_window=false
	stage._process(0.)
	stage.painting.queue_redraw()
	await frames()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))==OK,"Actual capture "+name)
# Use actual native contact masks on the naturally spawned hare, without
# moving or reducing its real health. Vary only the attacking position
# and authored swing phase until actual weapon/animal pigment intersects.
func hunt(stage,foe)->bool:
	stage.inventory.body.right_arm="sword"
	stage.inventory.body.left_arm=""
	stage.inventory.set_condition("sword",1.,false)
	stage.guard=false
	for h in 8:
		var axis:=Vector2.from_angle(h*TAU/8.)
		for distance:float in [24.,30.,42.,54.,66.,78.,90.]:
			var origin:Vector2=foe.pos-axis*distance
			if not stage._actor_position_clear(origin,11.) or not stage._clear_path(origin,foe.pos):continue
			stage.player=origin
			stage.direction=axis;stage.hold_direction=axis
			for phase:float in [.85,.7,.58,.46,.32,.20]:
				stage.swing_id+=1
				stage.swing_duration=Blade.attack_duration("sword",false)
				stage.swing=Blade.release_time("sword")*phase
				stage.attack_pose_hold=true;stage.swing_alt=false;stage.cut=0
				stage.strike_condition_id=stage.swing_id
				stage.strike_condition_weapon="sword"
				stage.strike_condition_factor=stage.inventory.weapon_multiplier("sword")
				stage.painting.trace_headless()
				if stage.painting.touched.get(foe,-1)!=stage.swing_id:continue
				stage._sweep()
				if foe.hp<=0.:
					stage.swing=0.;stage.attack_pose_hold=false;return true
	stage.swing=0.;stage.attack_pose_hold=false;return false

func run()->void:
	var normal_seed:=-1
	var killer_seed:=-1
	var doe_seed:=-1
	var counts:Dictionary={}
	for terrain:String in ["road","plains","forest"]:
		var occupied:=0
		var hare_draws:=0
		var killers:=0
		var species:Dictionary={}
		for seed_value in range(40000):
			var roster:=candidates(seed_value,terrain)
			if not roster.is_empty():occupied+=1
			for source:Dictionary in roster:
				species[source.sprite]=int(species.get(source.sprite,0))+1
				if source.sprite in ["hare","killer_hare"]:hare_draws+=1
				if terrain=="forest" and source.sprite=="doe" and doe_seed<0:doe_seed=seed_value
				if source.sprite=="killer_hare":
					killers+=1
					if terrain=="forest" and killer_seed<0:killer_seed=seed_value
			if terrain=="forest" and normal_seed<0 and roster.size()==2 and roster.any(func(r):return r.sprite=="stag") and roster.any(func(r):return r.sprite=="hare"):normal_seed=seed_value
		counts[terrain]={"occupied":occupied,"hare_draws":hare_draws,"killers":killers,"species":species}
		check(absf(float(occupied)/40000.-float(Pool.AMBIENT_CHANCE[terrain])/100.)<.012 and species.has("doe") and species.has("stag") and species.has("hare"),terrain+" independent optional wildlife frequencies")
		check(killers>0 and absf(float(killers)/float(hare_draws)-.01)<.004,terrain+" 1% conditional hare replacement (not global encounter chance)")
	print("Ambient frequencies ",counts," normal seed ",normal_seed," killer seed ",killer_seed," doe seed ",doe_seed)
	check(normal_seed>=0 and killer_seed>=0 and doe_seed>=0,"Deterministic actual witness seeds")
	var cap_ok:=true
	var stable:=true
	var same_primary:=true
	for seed_value in range(80):
		for terrain:String in ["road","plains","forest"]:
			var theme:="rats" if terrain!="forest" else "wolves"
			var next:=data(seed_value,terrain,theme)
			var old:=next.duplicate(true);old.erase("ambient_wildlife_v8")
			var before:=Land.generate(old)
			var after:=Land.generate(next)
			same_primary=same_primary and Pool.primary_foes(after)==before.enemies and after.trees==before.trees and after.rocks==before.rocks and after.props==before.props and after.scenery==before.scenery
			stable=stable and after==Land.generate(next)
			cap_ok=cap_ok and after.enemies.size()+after.hives.size()<=12 and (before.enemies.size()!=12 or after.enemies==before.enemies)
			for foe:Dictionary in after.enemies:
				if not Pool.is_incidental_source(foe):continue
				cap_ok=cap_ok and Land.clear_middle(after.bounds).grow(-60.).has_point(foe.position) and foe.position.distance_to(after.entry)>=180.
	check(stable and same_primary,"240 new/old plans preserve exact hostile roster, region props, terrain and ordinary RNG")
	check(cap_ok,"Incidental animals and hive reservations never exceed the original 12 actor registry")
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	var demo=current_scene.active
	demo.store.directory="user://ambient-wildlife-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	demo.inventory.gold=100
	Roster.recruit(demo.run,Roster.make_offers(41)[0])
	# Actual noncombatant wildlife and one primary bear in a new arena.
	var normal:=data(normal_seed)
	demo._enter_wilderness(normal,"entry");await frames()
	var stage=demo.stage;freeze(stage)
	var incidental:Array=stage.enemies.filter(func(e):return e.incidental_wildlife)
	check(incidental.size()==2 and stage.enemies.size()==3 and not stage.is_calm(),"Actual seed includes hostile bear and huntable stag/hare")
	var hare=incidental.filter(func(e):return e.creature=="hare")[0]
	var stag=incidental.filter(func(e):return e.creature=="stag")[0]
	stage.player=stag.pos-Vector2(58,0)
	stag.cooldown=0.
	var before_pos:Vector2=stag.pos
	for i in 12:stage._devil(stag,1./60.)
	check(stag.mode!="wind" and stag.pos.distance_to(before_pos)>4. and stag.pos.distance_to(stage.player)>58.,"Unwounded ambient stag flees a nearby player, rather than charging")
	stage.player=hare.pos-Vector2(65,0)
	before_pos=hare.pos
	for i in 50:stage._devil(hare,1./60.)
	check(hare.pos.distance_to(before_pos)>10. and hare.mode in ["idle","walk"],"Actual ambient hare flees by hops and never begins an attack")
	for foe in stage.enemies:
		if not foe.incidental_wildlife:
			foe.hp=0.;stage._finish_enemy_death(foe,Vector2.RIGHT)
	check(stage.is_calm() and stage.exit_reachable() and demo.interaction_prompt().has("camp_hint") and hare.hp>0. and stag.hp>0.,"Living wildlife does not prevent Calm, exit or the actual camp prompt")
	var ally=stage.follower_party.actors[0]
	ally.pos=hare.pos-Vector2(12,0)
	check(stage.follower_party._combat_target(ally)==null and stage.follower_party._alive_enemies().is_empty(),"Actual knight follower never selects passive wildlife as an enemy")
	demo._start_surface_camp();await frames(10)
	check(is_instance_valid(demo.surface_camp),"Actual Calm camp opens while living wildlife remains")
	demo._exit_surface_camp();await frames()
	stage=demo.stage;freeze(stage)
	var hare_source:Dictionary=stage.plan.enemies.filter(func(f):return f.sprite=="hare")[0]
	var stag_source:Dictionary=stage.plan.enemies.filter(func(f):return f.sprite=="stag")[0]
	stage.player=hare.pos-Vector2(10,0)
	await capture(stage,"ambient-hare-actual")
	check(hunt(stage,hare),"Actual native sword contact hunts the naturally generated hare")
	var hare_corpse:String="corpse_"+hare_source.id
	check(stage.floor_state.corpses.has(hare_corpse) and stage.floor_state.corpses[hare_corpse].loot.get("raw_meat",0)>0 and stage.is_calm(),"Hunt death yields an ordinary persistent raw-meat loot marker")
	var saved_stag:Vector2=stag.pos
	check(demo.checkpoint(),"Checkpoint completed hostiles and partially hunted wildlife")
	demo._resume_slot(demo.run.slot);await frames()
	stage=demo.stage;freeze(stage)
	check(stage.is_calm() and stage.enemies.size()==1 and stage.actor_by_id.has(stag_source.id) and not stage.actor_by_id.has(hare_source.id) and stage.actor_by_id[stag_source.id].pos==saved_stag and stage.actor_by_id[stag_source.id].incidental_wildlife and stage.floor_state.corpses.has(hare_corpse),"Resume preserves surviving wildlife and killed hare loot without duplication")
	demo._leave_wilderness();await frames()
	check(not demo._in_encounter(),"Actual exit with living stag")
	# Doe uses the same incidental role, real spawn and flee path.
	demo._enter_wilderness(data(doe_seed),"entry");await frames()
	stage=demo.stage;freeze(stage)
	var doe=stage.enemies.filter(func(e):return e.creature=="doe")[0]
	stage.player=doe.pos-Vector2(65,0);before_pos=doe.pos
	for i in 12:stage._devil(doe,1./60.)
	check(doe.incidental_wildlife and doe.pos.distance_to(before_pos)>4. and doe.mode=="walk","Actual incidental doe spawns and flees through its gallop movement")
	# Rare deterministic seed is a hostile surprise, not a passive actor.
	var rare:=data(killer_seed)
	demo._enter_wilderness(rare,"entry");await frames()
	stage=demo.stage;freeze(stage)
	var murders:Array=stage.plan.enemies.filter(func(f):return f.sprite=="killer_hare")
	check(murders.size()==1 and stage.plan.has("ambush_marks"),"Actual rare seed spawns one killer and the nearby authored bone/blood marks")
	var source:Dictionary=murders[0]
	var killer=stage.actor_by_id[source.id]
	stage.player=source.ambush_site-Vector2(70,0)
	await capture(stage,"ambient-killer-hare-actual")
	check(not killer.incidental_wildlife and killer.max_hp>Kind.profile("hare").hp*5. and Kind.profile("killer_hare").damage>=30.,"Killer is a dangerous ordinary hostile despite small native body")
	for foe in stage.enemies:
		if foe!=killer and not foe.incidental_wildlife:
			foe.hp=0.;stage._finish_enemy_death(foe,Vector2.RIGHT)
	check(not stage.is_calm() and not stage.exit_reachable() and not demo.interaction_prompt().has("camp_hint"),"Surviving killer remains Alert and blocks exit/camp")
	ally=stage.follower_party.actors[0];ally.pos=killer.pos+Vector2(28,0)
	stage.player=killer.pos+Vector2(50,0)
	check(stage.follower_party._combat_target(ally)==killer,"Knight follower recognizes killer as a real hostile")
	ally.pos=stage.plan.entry;ally.waiting=true
	stage.settings.godmode=false;stage.inventory.body.left_arm="";stage.inventory.body.right_arm=""
	stage.hp=100.;stage.player=killer.pos+Vector2(52,0);killer.cooldown=0.
	var hp_before:float=stage.hp
	before_pos=killer.pos
	for i in 60:
		stage._devil(killer,1./60.)
		if stage.hp<hp_before:break
	check(stage.hp<hp_before and killer.pos.distance_to(before_pos)>4.,"Actual committed killer-hare spring and bite inflict damage")
	killer.mode="idle";killer.cooldown=0.;stage.invulnerable=0.
	stage.player=killer.pos+Vector2(52,0);stage._devil(killer,1./60.)
	var locked:Vector2=killer.strike
	stage.player=killer.pos+Vector2(0,90)
	hp_before=stage.hp
	for i in 28:stage._devil(killer,1./60.)
	check(stage.hp==hp_before and killer.strike==locked,"Sidestep evades the committed killer-hare bite without homing")
	var marks:Array=stage.plan.ambush_marks.duplicate(true)
	var permanent:Array=stage.painting.paving.permanent_remains.duplicate(true)
	check(marks==permanent and not marks.is_empty() and marks.any(func(m):return m.get("decorative",false)) and marks.any(func(m):return m.color.a<.99),"Paired native permanent bone and blood ground marks installed")
	# Reconstruct the dedicated static asset exactly from the decorative marks.
	var bone:Image=load(Pool.BONE_PILE_PATH).get_image()
	var raster:=Image.create_empty(bone.get_width(),bone.get_height(),false,Image.FORMAT_RGBA8)
	var origin:Vector2=source.ambush_site-Vector2(bone.get_width()/2,bone.get_height()/2)*2.
	var blood_cells:Dictionary={}
	for mark:Dictionary in marks:
		var rect:Rect2=mark.rect
		for x in range(int(rect.position.x),int(rect.end.x),2):
			var pixel:=Vector2i(x,int(rect.position.y))
			if mark.get("decorative",false):
				raster.set_pixelv(Vector2i((Vector2(pixel)-origin)/2.),mark.color)
			else:blood_cells[pixel]=true
	# Godot's texture importer can expand hidden RGB beyond alpha; compare
	# every visible pigment and the entire alpha footprint instead.
	var exact:=true
	var bone_texels:=0
	var pale_texels:=0
	var bone_luminance:=0.
	for y in bone.get_height():
		for x in bone.get_width():
			var expected:=bone.get_pixel(x,y)
			var actual:=raster.get_pixel(x,y)
			exact=exact and expected.a==actual.a and (expected.a==0. or expected==actual)
			if expected.a>0.:
				var luminance:=expected.r*.299+expected.g*.587+expected.b*.114
				bone_texels+=1
				bone_luminance+=luminance
				if luminance>160./255.:pale_texels+=1
	check(exact and bone.get_width()==36 and bone.get_height()==26 and bone_texels>300 and bone_luminance/float(bone_texels)<.48 and pale_texels<bone_texels*.04,"Weathered bone-pile pigment, restrained pale highlights and exact native alpha pitch")
	var components:Array[int]=[]
	var pending:=blood_cells.duplicate()
	while not pending.is_empty():
		var queue:Array=[pending.keys()[0]]
		pending.erase(queue[0])
		var count:=0
		while not queue.is_empty():
			var here:Vector2i=queue.pop_back()
			count+=1
			for delta:Vector2i in [Vector2i(2,0),Vector2i(-2,0),Vector2i(0,2),Vector2i(0,-2)]:
				if pending.erase(here+delta):queue.append(here+delta)
		components.append(count)
	check(components.size()==3 and components.min()>=100 and blood_cells.size()>350 and marks.all(func(m):return Land.clear_middle(stage.plan.bounds).encloses(m.rect)),"Three distinct broad irregular blood footprints, not small round drops")
	var wet:=false
	for mark:Dictionary in marks:
		if mark.color.a<.99 and stage.painting.paving.wet_blood_at(mark.rect.get_center()):wet=true;break
	check(wet,"Setpiece larger pools participate in existing wet blood material")
	stage.player=source.ambush_site-Vector2(28,0)
	var saved_killer_pos:Vector2=killer.pos
	check(demo.checkpoint(),"Actual live killer encounter saves")
	demo._resume_slot(demo.run.slot);await frames()
	stage=demo.stage;freeze(stage)
	check(stage.actor_by_id.has(source.id) and stage.actor_by_id[source.id].pos==saved_killer_pos and not stage.is_calm() and stage.painting.paving.permanent_remains==marks,"Rare encounter resumes exact killer and one immutable setpiece")
	killer=stage.actor_by_id[source.id]
	killer.hp=0.;stage._finish_enemy_death(killer,Vector2.RIGHT)
	check(stage.is_calm() and stage.exit_reachable() and stage.floor_state.corpses.has("corpse_"+source.id),"Killer death now allows Calm and independent loot")
	check(demo.checkpoint(),"Rare completed encounter checkpoint")
	demo._resume_slot(demo.run.slot);await frames()
	stage=demo.stage;freeze(stage)
	check(stage.is_calm() and not stage.actor_by_id.has(source.id) and stage.painting.paving.permanent_remains==marks and not stage.floor_state.marks.any(func(m):return m in marks),"Death and immutable setpiece survive resume without copied dynamic marks")
	print("Ambient wildlife audit: ",checks," checks, ",failures," failures")
	quit(failures)
