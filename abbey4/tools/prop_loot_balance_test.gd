extends SceneTree

const Art=preload("res://dungeon_prop_art.gd")
const Layout=preload("res://expedition/layout.gd")
const Inventory=preload("res://equipment_data.gd")
const Expedition=preload("res://expedition/expedition.gd")
const CorpseLoot=preload("res://expedition/corpse_loot.gd")
const ChestKeys=preload("res://expedition/chest_keys.gd")
const Icons=preload("res://item_icons.gd")
var failures:=0
func check(ok:bool,word:String)->void:
	print("PASS " if ok else "FAIL ",word)
	if not ok: failures+=1

func _initialize()->void:
	run.call_deferred()

# Optional real Compatibility render; headless CI covers data only.
func rendered_chest(stage,prop:Dictionary,slot:int)->void:
	stage.enemies.clear()
	stage.inventory.body.right_arm="torch"
	stage.inventory.body.left_arm=""
	stage.inventory.set_condition("torch",1.,false)
	stage.settings.brightness=1.
	stage.settings.global_light=0.
	var old_player:Vector2=stage.player
	var best:=0.
	var screenshot:Image
	var crop:Image
	for offset:Vector2 in [Vector2(0,58),Vector2(-55,18),Vector2(55,18),Vector2(0,-52)]:
		var pos:Vector2=prop.position+offset
		if stage._resolve_player(pos).distance_to(pos)>2.: continue
		stage.player=pos
		if not stage.prop_reachable(prop): continue
		stage.resume_game()
		stage.set_process(false)
		stage.set_physics_process(false)
		stage._process(0.)
		stage.light.set_shader_parameter("specular_strength",1.)
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		var full:Image=stage.lit.get_texture().get_image()
		var color:Image=stage.world_buffer.get_texture().get_image()
		var tags:Image=stage.surface_buffer.get_texture().get_image()
		var shot:Image=root.get_texture().get_image()
		stage.light.set_shader_parameter("specular_strength",0.)
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		var matte:Image=stage.lit.get_texture().get_image()
		var center:=Vector2i((Vector2(prop.position)+Vector2(stage.painting.position))*.5)
		var total:=0.
		var steel_pixels:=0
		for y in range(center.y-28,center.y+12):
			for x in range(center.x-18,center.x+19):
				var tag:=tags.get_pixel(x,y)
				var owner:=roundi(tag.b*255.)-20
				if owner<0 or owner>=24: continue
				owner+=24*floori(round(tag.g*255.)/128.)
				var pigment:=color.get_pixel(x,y)
				if owner!=slot or pigment.b<pigment.r*.94 or pigment.g<pigment.r*.99: continue
				steel_pixels+=1
				total+=absf(full.get_pixel(x,y).get_luminance()-matte.get_pixel(x,y).get_luminance())
		print("Locked chest light response at ",offset,": ",steel_pixels," steel texels, gloss difference=",total)
		if total>best:
			best=total
			screenshot=shot
			crop=full.get_region(Rect2i(center-Vector2i(44,40),Vector2i(88,64)))
	check(best>.02 and screenshot!=null,"Actual Compatibility render shows independently measurable locked iron specular response")
	if screenshot!=null:
		var destination:=OS.get_environment("TEMP")
		screenshot.save_png(destination.path_join("knightgame-locked-chest-render.png"))
		crop.resize(crop.get_width()*6,crop.get_height()*6,Image.INTERPOLATE_NEAREST)
		crop.save_png(destination.path_join("knightgame-locked-chest-close.png"))
	stage.player=old_player
	stage.light.set_shader_parameter("specular_strength",1.)
	stage._process(0.)

func potion_free(old:Dictionary)->Dictionary:
	var converted:=old.duplicate()
	if converted.has("potion"):
		converted.food=int(converted.get("food",0))+int(converted.potion)
		converted.erase("potion")
	return converted

func potion_pool_audit()->void:
	var valid:=true
	var removed:=0
	var rng:=RandomNumberGenerator.new()
	var old_rng:=RandomNumberGenerator.new()
	for depth in range(Layout.FLOOR_COUNT):
		for kind:String in Layout.PROP_KINDS+Layout.DEPTH_KINDS:
			for i in 200:
				var seed_value:=hash(Vector3i(depth,hash(kind),i))
				rng.seed=seed_value
				old_rng.seed=seed_value
				var locked:bool=kind=="chest" and i%2==0
				var revised:=Layout.revised_prop_loot(kind,depth,rng,locked,i%3==0,i%5==0)
				var old:=Layout.revised_prop_loot(kind,depth,old_rng,locked,i%3==0,i%5==0,true)
				removed+=int(old.has("potion"))
				valid=valid and revised==potion_free(old) and rng.state==old_rng.state
				if not valid:break
			if not valid:break
		if not valid:break
	check(valid and removed>0,"All depth/kind rolls change only old potion to ration, exact RNG state; %d substitutions"%removed)
	var bonus_ok:=true
	var bonus_removed:=0
	for i in 2000:
		for chest:bool in [true,false]:
			var id:="cache_%d"%i
			var old:=Expedition.cache_bonus(42,i%10,id,chest,i%2==0,true)
			bonus_removed+=int(old.has("potion"))
			bonus_ok=bonus_ok and Expedition.cache_bonus(42,i%10,id,chest,i%2==0)==potion_free(old)
	check(bonus_ok and bonus_removed>0,"All 4,000 fallback bonus rolls retain gear, quantity and chance; %d potion replacements"%bonus_removed)
	# Boss-1 has fixed geometry, so search the real authored plan's actual
	# chest and urn records, not an artificial reward-table fixture.
	var boss_seed:=0
	var old_boss:Dictionary={}
	var chest_id:=""
	var urn_id:=""
	for seed_value in range(1,500):
		var candidate:=Layout.generate(seed_value,Layout.BOSS_FLOOR)
		Layout.apply_loot_rules(candidate,{"loot_rules_v2":true},seed_value,Layout.BOSS_FLOOR,false)
		var chests:Array=candidate.containers.filter(func(c):return c.loot.has("potion"))
		var urns:Array=candidate.props.filter(func(p):return p.kind=="urn" and p.loot.has("potion"))
		if not chests.is_empty() and not urns.is_empty():
			boss_seed=seed_value;old_boss=candidate;chest_id=chests[0].id;urn_id=urns[0].id;break
	check(boss_seed>0,"Found genuine old Boss-1 potion chest and urn")
	if boss_seed>0:
		var before:Dictionary={}
		for prop:Dictionary in old_boss.props:before[prop.id]=prop.loot.duplicate()
		var state:Dictionary={"loot_rules_v2":true,"broken":{urn_id:true},"loot_taken":{urn_id:{"gold":1}}}
		var boss:=Layout.generate(boss_seed,Layout.BOSS_FLOOR)
		Layout.apply_loot_rules(boss,state,boss_seed,Layout.BOSS_FLOOR)
		var same_geometry:=true
		var current:Dictionary={}
		for prop:Dictionary in boss.props:
			current[prop.id]=prop.loot.duplicate()
			var old:Dictionary=old_boss.props.filter(func(p):return p.id==prop.id)[0]
			var stripped:=prop.duplicate(true);stripped.erase("loot")
			var original:=old.duplicate(true);original.erase("loot")
			same_geometry=same_geometry and stripped==original
		check(same_geometry and current[urn_id]==before[urn_id] and current[chest_id]==potion_free(before[chest_id]),"Old exposed urn retains its potion; unexposed chest substitutes a ration without geometry change")
		state.broken[chest_id]=true
		var restored:=Layout.generate(boss_seed,Layout.BOSS_FLOOR)
		Layout.apply_loot_rules(restored,state,boss_seed,Layout.BOSS_FLOOR)
		check(restored==boss and not state.potion_legacy_ids.has(chest_id),"Newly broken chest never reverts to previous potion pool after save/reload")
	# All ordinary real generation branches, for resident / authored floors.
	var all_clean:=true
	var plan_count:=0
	for d in range(Layout.FLOOR_COUNT):
		for seed_value in range(1,4):
			var generated:=Layout.generate(seed_value,d,true,false,true,true,true,true,d<3,true,true)
			if generated.is_empty():all_clean=false;continue
			Layout.apply_loot_rules(generated,{"loot_rules_v2":true,"rare_chests_v2":true,"round_shield_loot_v1":true,"polearm_loot_v1":true},seed_value,d)
			all_clean=all_clean and generated.props.all(func(p):return not p.loot.has("potion")) and generated.containers.all(func(c):return not c.loot.has("potion"))
			for source:Dictionary in generated.enemies:
				var body:=CorpseLoot.record(source,source.position,Vector2.RIGHT,seed_value,d)
				all_clean=all_clean and not body.get("loot",{}).has("potion")
			plan_count+=1
	check(all_clean and plan_count==Layout.FLOOR_COUNT*3,"All genuine procedural and authored floors plus corpse rolls contain no new generic potion")
	var stored:Dictionary={"id":"stored_urn","kind":"urn","loot":{"potion":1,"gold":7},"loot_v2":true}
	var fake_plan:Dictionary={"containers":[],"props":[stored.duplicate(true)]}
	Layout.apply_loot_rules(fake_plan,{"loot_rules_v2":true,"spawned_props":[stored]},1,0)
	check(fake_plan.props[0]==stored,"Existing serialized admin prop reward remains byte-equivalent")

func run()->void:
	potion_pool_audit()
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	var rates:Dictionary={}
	var valid:=true
	for kind in Layout.PROP_KINDS+Layout.DEPTH_KINDS:
		var hits:=0
		for i in 2000:
			var loot:=Layout.revised_prop_loot(kind,3,rng)
			if not loot.is_empty(): hits+=1
			for item in loot:
				valid=valid and int(loot[item])>0 and (item=="gold" or Inventory.ITEMS.has(item) or Inventory.PROVISIONS.has(item) or Inventory.MATERIALS.has(item))
				if kind=="wardrobe_side": valid=valid and (item=="gold" or item in Layout.WARDROBE_CLOTHING)
				if kind=="mineral_deposit": valid=valid and (item=="gold" or item in Layout.GEMS)
			if kind=="chest": valid=valid and loot.size()>=3 and Layout.CHEST_GEAR.any(func(item):return loot.has(item))
		rates[kind]=hits
		if kind=="chest" or kind=="explorer_remains":
			valid=valid and hits==2000
		elif kind in ["crate","barrel","barrel_side","barrel_stack","barrel_stack_three","urn","sarcophagus","upright_sarcophagus","wardrobe_side","mineral_deposit"] or kind.begins_with("crate_stack"):
			valid=valid and hits>=420 and hits<=580
		else:
			valid=valid and hits==0
	check(valid,"All 26 prop families use exact supported loot pools and expected rates: "+str(rates))

	check(Art.load_atlases(),"Locked chest albedo and normal/height atlas imports")
	var valid_shapes:=true
	var distinct:Dictionary={}
	for heading in range(8):
		var locked:Dictionary={"kind":"chest","heading":heading,"position":Vector2.ZERO,"locked":true}
		var closed:Dictionary={"kind":"chest","heading":heading,"position":Vector2.ZERO}
		var cell:=Art.cell(locked)
		var art:=Art.atlas_image(locked).get_region(cell)
		var normal:=Art.atlas_image(locked,true).get_region(cell)
		distinct[art.get_data().hex_encode()]=true
		var steel:=0
		for y in range(cell.size.y):
			for x in range(cell.size.x):
				var color:=art.get_pixel(x,y)
				valid_shapes=valid_shapes and color.a==normal.get_pixel(x,y).a
				if color.a>.5 and color.b>=color.r*.94 and color.g>=color.r*.99: steel+=1
		valid_shapes=valid_shapes and Art.dest(closed)==Art.dest(locked) and Art.shape_index(locked)==Art.LOCKED_CHEST_SHAPE and steel>=20
	check(valid_shapes and distinct.size()==8,"Eight genuine native locked orientations, matched alpha/registered normals and visible neutral steel")

	var seed_value:=1
	var predicted:Dictionary={}
	for candidate in range(1,25):
		var plan:=Layout.generate(candidate,0,true,false,true,true)
		if plan.is_empty(): continue
		Layout.apply_loot_rules(plan,{"loot_rules_v2":true,"rare_chests_v2":true},candidate,0)
		if plan.containers.size()==2:
			seed_value=candidate
			predicted=plan
			break
	check(not predicted.is_empty() and predicted.containers.filter(func(c):return not c.get("locked",false)).size()==1,"Actual seeded upper plan has one accessible chest and one optional locked chest")
	if predicted.is_empty(): quit(failures+1);return
	for depth:int in [3,6]:
		var plan:=Layout.generate(seed_value,depth,true,false,true,true)
		Layout.apply_loot_rules(plan,{"loot_rules_v2":true,"rare_chests_v2":true},seed_value,depth)
		check(not plan.is_empty() and plan.containers.is_empty(),"Existing thematic floor %d still has no inappropriate wood chests"%(depth+1))

	var preserved:=Layout.generate(42,0)
	var legacy_count:int=preserved.containers.size()
	var legacy_prop:Dictionary={}
	for p:Dictionary in preserved.props:
		if p.kind=="crate": legacy_prop=p.duplicate(true);break
	var previous_cache:Dictionary=preserved.containers[0].duplicate(true)
	var old_state:Dictionary={"broken":{legacy_prop.id:true},"opened":{},"loot_taken":{previous_cache.id:{"gold":true}}}
	Layout.apply_loot_rules(preserved,old_state,42,0)
	check(preserved.containers.size()==legacy_count and preserved.containers[0]==previous_cache and preserved.props.any(func(p):return p==legacy_prop),"Old save preserves all chest coordinates, prior exposed prop and partial chest reward")

	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://prop-loot-balance-regression"
	demo.selected_profile={"name":"Test","cognomen":"The Brave"}
	demo.seed_text=str(seed_value)
	demo._start_run()
	await process_frame
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	var locked:Dictionary={}
	var unlocked:Dictionary={}
	for c:Dictionary in stage.plan.containers:
		if c.get("locked",false): locked=c
		else: unlocked=c
	check(not locked.is_empty() and not unlocked.is_empty(),"Production floor reproduces predicted rare locked and normal chest")
	if locked.is_empty() or unlocked.is_empty(): quit(failures+1);return
	var locked_prop:Dictionary=stage.prop_for_id(locked.id)
	var shadow_slot:int=stage.prop_slots[locked_prop.id]
	var kinds:PackedInt32Array=stage.light.get_shader_parameter("solid_prop_kinds")
	check(not locked_prop.breakable and kinds[shadow_slot]==Art.LOCKED_CHEST_SHAPE and not stage.break_prop(locked_prop) and not demo.open_cache(locked),"Locked chest stays solid, casts iron chest shadow and cannot be smashed or looted")
	var grid:AStarGrid2D=stage.player_grid()
	var approach:=Layout.prop_approach(grid,stage._cell(stage.player,grid),locked_prop,stage.plan)
	if approach.is_finite(): stage.player=approach
	check(demo.interaction_prompt().get("text","")=="Locked chest" and not demo.interaction_prompt().has("loot"),"Only existing bottom-right Locked chest prompt, no reward preview")
	if DisplayServer.get_name()!="headless":
		await rendered_chest(stage,locked_prop,shadow_slot)
	var good:Dictionary=demo.cache_rewards(unlocked)
	check(good.size()>=3 and not good.has("potion") and demo.open_cache(unlocked) and not demo.open_cache(unlocked),"Normal rare chest always supplies good gear, gold and provisions without a generic potion, exactly once")

	var empty:Dictionary={}
	var with_loot:Dictionary={}
	for p:Dictionary in stage.plan.props:
		if p.kind=="chest" or not p.breakable or p.loot.has("key"): continue
		if p.loot.is_empty() and empty.is_empty(): empty=p
		elif not p.loot.is_empty() and with_loot.is_empty(): with_loot=p
	check(not empty.is_empty() and stage.break_prop(empty) and not stage.dropped_loot().any(func(p):return p.id==empty.id) and not demo.open_cache(empty),"Empty breakable creates no pickup or marker")
	check(not with_loot.is_empty() and stage.break_prop(with_loot) and stage.dropped_loot().any(func(p):return p.id==with_loot.id) and demo.open_cache(with_loot),"Nonempty breakable remains a real collectible drop")
	check(demo.checkpoint(),"New floor revision and loot claims saved")
	demo._resume_slot(demo.run.slot)
	await process_frame
	stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	var saved_locked:Dictionary=stage.prop_for_id(locked.id)
	check(saved_locked.get("locked",false) and saved_locked.position==locked_prop.position and saved_locked.heading==locked_prop.heading and not demo.open_cache(locked),"Reload preserves locked chest location, orientation and inaccessible reward")
	check(stage.floor_state.opened.has(unlocked.id) and stage.floor_state.opened.has(with_loot.id) and stage.dropped_loot().all(func(p):return p.id not in [empty.id,with_loot.id]),"Collected and empty drops do not reappear")
	# Key is a genuine ordinary backpack material, including native art.
	var key_icon:=Icons.new().icon("key")
	var pixels:=key_icon.get_image()
	var b:=pixels.get_used_rect()
	var shades:Dictionary={}
	for y in 32:
		for x in 32:
			var c:=pixels.get_pixel(x,y)
			if c.a>0.:shades[c.to_rgba32()]=true
	check(Inventory.stackable("key") and Inventory.MATERIALS.has("key") and not Inventory.ITEMS.has("key") and key_icon.get_size()==Vector2(32,32) and b.position.x>=2 and b.position.y>=2 and b.end.x<=30 and b.end.y<=30 and shades.size()>=6,"Registered stackable Key has an ornate, padded native inventory cell")
	var holder_record:Dictionary=stage.floor_state.get(ChestKeys.RECORD,{})
	var holder:Dictionary=stage.prop_for_id(holder_record.get("holder",""))
	var route:=Layout.prop_approach(stage.player_grid(),stage._cell(stage.plan.entry,stage.player_grid()),holder,stage.plan) if not holder.is_empty() else Vector2.INF
	check(not holder.is_empty() and holder.breakable and holder.loot.get("key",0)==1 and route.is_finite(),"One actual reachable breakable storage object carries the guaranteed Key")
	if holder.is_empty() or not route.is_finite():quit(failures+1);return
	var repeat_plan:Dictionary=stage.plan.duplicate(true)
	var repeat_state:Dictionary=stage.floor_state.duplicate(true)
	var before_holder:Dictionary=holder.duplicate(true)
	ChestKeys.prepare(repeat_plan,repeat_state,seed_value,stage.depth)
	check(repeat_state[ChestKeys.RECORD]==holder_record and repeat_plan.props.filter(func(p):return p.id==holder.id)[0]==before_holder,"Reapplying the deterministic key assignment cannot multiply its quantity")
	stage.player=route
	check(stage.break_prop(holder) and stage.dropped_loot().any(func(p):return p.id==holder.id and p.loot.get("key",0)==1),"Breaking the actual key-bearing prop reveals a persistent loot marker")
	check(demo.open_cache(holder,"key") and not demo.open_cache(holder,"key") and demo.inventory.material_count("key")==1,"Selective Key pickup grants one unit and can't duplicate it")
	demo.inventory.add_to_backpack("key",2)
	check(demo.inventory.material_count("key")==3 and demo.inventory.backpack.count("key")==1,"Extra universal keys stack in one backpack cell")
	# Production direct interaction and persistence, with a forced atomic
	# save failure before the successful action.
	stage.player=stage.plan.entry
	check(not demo.open_cache(saved_locked) and demo.inventory.material_count("key")==3,"A key cannot unlock the chest remotely")
	var locked_approach:=Layout.prop_approach(stage.player_grid(),stage._cell(stage.player,stage.player_grid()),saved_locked,stage.plan)
	stage.player=locked_approach
	var unlock_prompt:Dictionary=demo.interaction_prompt()
	check(locked_approach.is_finite() and unlock_prompt.get("text","").ends_with("to unlock chest") and not unlock_prompt.has("loot"),"Reachable closed iron chest offers only the existing unlock interaction with a Key")
	var save_dir:String=demo.store.directory
	var blocker:="user://blocked-key-save-"+str(Time.get_ticks_usec())
	var blocked:=FileAccess.open(blocker,FileAccess.WRITE)
	blocked.store_string("fixture");blocked.close()
	demo.store.directory=blocker
	check(not demo.open_cache(saved_locked) and demo.inventory.material_count("key")==3 and ChestKeys.locked(stage.floor_state,saved_locked),"Failed unlock checkpoint rolls back both the key and lock")
	demo.store.directory=save_dir
	# _interact() is the actual action dispatched by Ctrl in the live demo.
	demo._interact()
	# Saving on unlock must precede the visual/shadow state and retain
	# every unopened generated reward; no silent or forced item pickup.
	check(demo.inventory.material_count("key")==2 and not ChestKeys.locked(stage.floor_state,saved_locked) and not stage.floor_state.opened.has(saved_locked.id) and demo.cache_rewards(saved_locked).size()>=3,"Actual unlock interaction consumes exactly one key and exposes the original intact premium rewards")
	var original_reward:Dictionary=demo.cache_rewards(saved_locked)
	check(Art.is_open_chest(stage.prop_visual(saved_locked)) and stage.light.get_shader_parameter("solid_prop_kinds")[stage.prop_slots[saved_locked.id]]==Art.OPEN_CHEST_SHAPE and stage.loot_marker_records().any(func(p):return p.id==saved_locked.id),"Unlocked chest has an open lid, matching shadow shape and real selectable loot marker")
	if DisplayServer.get_name()!="headless":
		stage._process(0.)
		for i in 4:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("key-unlocked-chest.png"))
	flow.equipment.open(demo.inventory,false,demo.supplies())
	for i in 3:await process_frame
	var eq_cells:Array=flow.equipment.grid_cells.filter(func(cell):return cell.item_id=="key")
	check(eq_cells.size()==1 and eq_cells[0].quantity==2 and eq_cells[0].icon!=null and eq_cells[0].icon.get_size()==Vector2(32,32) and "Key" in eq_cells[0].details,"Actual Equipment shows the remaining two Keys in one native icon cell")
	if DisplayServer.get_name()!="headless":
		if not eq_cells.is_empty():eq_cells[0].get_parent().get_parent().ensure_control_visible(eq_cells[0])
		for i in 3:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("key-inventory.png"))
	flow.equipment.hide()
	check(demo.checkpoint(),"Unlocked chest and remaining key stack checkpoint")
	demo._resume_slot(demo.run.slot)
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	var resumed:Dictionary=stage.prop_for_id(saved_locked.id)
	check(not ChestKeys.locked(stage.floor_state,resumed) and demo.inventory.material_count("key")==2 and demo.cache_rewards(resumed)==original_reward and stage.floor_state[ChestKeys.RECORD]==holder_record,"Unlock, exact rewards, holder identity and spare keys survive a real save/resume")
	check(demo.open_cache(resumed) and not demo.open_cache(resumed) and demo.inventory.material_count("key")==2,"Collecting an already unlocked chest never spends another key or duplicates rewards")
	# Migration: only a fully destroyed/claimed legacy storage object is
	# left. The recovered key gets a distinct marker and does not rewrite
	# any already-opened or partially claimed original record.
	var old_prop:Dictionary={"id":"old_box","kind":"crate","position":Vector2(12,40),"breakable":true,"loot":{"gold":3}}
	var old_plan:Dictionary={"entry":Vector2.ZERO,"props":[old_prop],"containers":[{"id":"old_locked","locked":true}]}
	var old_state_keys:Dictionary={"broken":{"old_box":true},"opened":{"old_box":true},"loot_taken":{}}
	ChestKeys.prepare(old_plan,old_state_keys,42,0)
	var recovery:=ChestKeys.recovery_drop(old_state_keys)
	check(not recovery.is_empty() and recovery.loot=={"key":1} and recovery.position==old_prop.position and old_prop.loot=={"gold":3} and old_state_keys.opened.has(old_prop.id),"Legacy exhausted breakables expose one separate recovery key without reopening old rewards")
	old_state_keys.opened[recovery.id]=true
	check(ChestKeys.recovery_drop(old_state_keys).is_empty(),"Legacy recovery marker remains claimed")
	print("Prop loot balance audit failures ",failures)
	quit(failures)
