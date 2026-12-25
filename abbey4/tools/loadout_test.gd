extends SceneTree
const PickerInput=preload("res://tools/encounter_picker_input.gd")
# Data, real root EQ keyboard input, both demo stages, and saved-run tests.
const Gear=preload("res://equipment_data.gd")
const Presets=preload("res://quick_loadouts.gd")
const Store=preload("res://expedition/run_store.gd")
const Bindings=preload("res://input_bindings.gd")
const Burn=preload("res://burn_status.gd")
var checks:=0
var failures:=0
var out_dir:=""
var input_completed:=false

func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok:
		failures+=1
		push_error(what)

func full_state(g)->Dictionary:
	return Store.export_inventory(g).duplicate(true)

func counts(g)->Dictionary:
	var result:Dictionary={}
	for id:String in g.body.values()+g.accessories+g.backpack:
		if id!="": result[id]=int(result.get(id,0))+1
	return result

func active_matches(g,index:int)->bool:
	var body:Dictionary=g.loadouts[index].body
	var accessories:Array[String]=g.accessories.duplicate()
	while not accessories.is_empty() and accessories.back()=="": accessories.pop_back()
	return body==g.body and accessories==g.loadouts[index].accessories

func add_items(g,ids:Array)->void:
	for id:String in ids:g.add_to_backpack(id)

func equip(g,id:String,area:String,index:=-1)->void:
	check(g.move_to(id,area,index),"Place "+id+" in "+area+(" "+str(index) if index>=0 else ""))

func audit_transactions()->void:
	var g:=Gear.new()
	add_items(g,["tunic","gambeson","mail","surcoat","hood_up","coif","lantern","ring_bronze","cross_silver","pendant_gold","mitre","bishop_vestments","spear","amethyst"])
	g.add_to_backpack("torch",3)
	g.add_to_backpack("amethyst",9)
	g.sync_provisions({"food":4,"fuel":2,"potion":1})
	g.gold=71
	g.appearance={"cloth":Color("69503a"),"hair":"short"}
	for pair:Array in [["tunic","under"],["gambeson","padding"],["mail","mail_layer"],["surcoat","outer"],["hood_up","hood"],["coif","coif_layer"],["lantern","accessories",10],["ring_bronze","accessories",0],["cross_silver","accessories",13]]:
		equip(g,pair[0],pair[1],pair[2] if pair.size()==3 else -1)
	g.set_condition("shield",.28,false)
	g.set_condition("spear",.42,false)
	g.set_condition("lantern",.21,false)
	g.set_condition("torch",.35,false)
	g.toggle_lantern(false)
	check(g.save_loadout(0),"Save full layered armor, hands and exact accessory cells to zero")
	var set_a:Dictionary=g.loadouts[0].duplicate(true)
	check(set_a.keys().size()==2 and set_a.accessories.size()==14 and set_a.accessories[9]=="" and set_a.accessories[10]=="lantern" and set_a.accessories[13]=="cross_silver","Preset contains only physical equipped locations and preserves accessory gaps")
	check(not g.save_loadout(-1) and not g.save_loadout(10),"Only digits zero through nine are valid")
	# Equip a fully different legal set, including exclusive armor and
	# a reversed-handed weapon/torch pair. All displaced gear is retained.
	check(g.move("lantern","backpack"),"Stow mounted lantern")
	check(g.move("sword","backpack") and g.move("shield","backpack"),"Stow both old hand items")
	equip(g,"spear","left_arm")
	equip(g,"torch","right_arm")
	equip(g,"mitre","head")
	equip(g,"bishop_vestments","under")
	equip(g,"ring_bronze","accessories",7)
	check(g.move("cross_silver","backpack"),"Stow displaced pendant")
	equip(g,"pendant_gold","accessories",0)
	check(g.save_loadout(9) and g.loadouts[0]==set_a,"Save separate exclusive set to nine without sharing arrays with zero")
	var set_b:Dictionary=g.loadouts[9].duplicate(true)
	var owned:=counts(g)
	var state:=full_state(g)
	var before_events:=0
	var events:=[0]
	g.changed.connect(func():events[0]+=1)
	check(g.apply_loadout(0) and active_matches(g,0) and events[0]==before_events+1,"One atomic change restores exact original set, emits a single changed signal")
	check(g.legal_loadout() and counts(g)==owned,"Exclusive clothing, stacked armor, reversed hands and mounted light swap with no item loss or duplication")
	check(g.condition==state.condition and g.torch_reserve==state.torch_reserve and g.materials==state.materials and g.gold==state.gold and g.appearance==state.appearance and g.lantern_enabled==state.lantern_enabled,"Switch preserves every condition, stack, gold, appearance and wick state")
	check(g.apply_loadout(9) and active_matches(g,9) and g.loadouts[9]==set_b and counts(g)==owned and g.legal_loadout(),"Swap back with identical ownership and legal lantern/torch restrictions")
	# No equipment can be repaired, refilled or re-granted by restoring.
	g.set_condition("shield",0.,false)
	g.set_condition("lantern",0.,false)
	check(g.apply_loadout(0) and g.condition_of("shield")==0. and g.condition_of("lantern")==0. and not g.can_guard() and not g.is_lit("lantern"),"Broken shield and dry lamp stay depleted after hauling restored IDs")
	# Cowl has a stateful catalogue ID, but only one physical garment.
	check(g.toggle_cowl("hood_up",false) and g.body.hood=="hood_down","Lower the saved cowl after capture")
	check(g.apply_loadout(0) and g.body.hood=="hood_up" and not g.owns("hood_down"),"Preset restores the same now-raised physical cowl, not a duplicate")
	# Legacy saves may contain both physical cowl IDs; exact owned ID wins.
	g.backpack.append("hood_down")
	var legacy_count:=counts(g)
	check(g.apply_loadout(0) and counts(g)==legacy_count and g.owns("hood_down"),"Legacy two-cowl ownership survives exact-state preset")
	var stable:=full_state(g)
	# A malformed duplicate presently equipped ID must not replace a
	# valid preset with ambiguous references.
	var original_zero:Dictionary=g.loadouts[0].duplicate(true)
	g.backpack.append(g.body.right_arm)
	check(not g.save_loadout(0) and g.loadouts[0]==original_zero,"Ambiguous physical ownership cannot overwrite an existing preset")
	g.backpack.pop_back()
	check(g.condition==stable.condition and counts(g)==legacy_count,"Malformed capture refusal leaves remaining ownership unchanged")
	# Malformed imported data never creates invalid combinations.
	var invalid:Dictionary=set_a.duplicate(true)
	invalid.body.left_arm=invalid.body.right_arm
	g.loadouts[1]=invalid
	check(not g.can_apply_loadout(1) and not g.apply_loadout(1) and counts(g)==legacy_count and g.body==stable.body and g.backpack==stable.backpack,"Duplicate desired hand ID is refused atomically")
	var over:Dictionary=set_a.duplicate(true)
	over.accessories.resize(21)
	over.accessories[14]="pendant_gold"
	# An imported row may contain legitimate gear at index 14; only the
	# vacant trailing cells are normalized. Bad IDs/duplicates remain bad.
	var valid_over:Dictionary=over.duplicate(true)
	valid_over.accessories.resize(15)
	var overflow_duplicate:Dictionary=over.duplicate(true)
	overflow_duplicate.accessories[20]="cross_silver"
	var overflow_unknown:Dictionary=over.duplicate(true)
	overflow_unknown.accessories[20]="not_an_item"
	var oversized:Dictionary=over.duplicate(true)
	oversized.accessories.resize(Presets.MAX_ACCESSORY_CELLS+1)
	oversized.accessories[-1]="cross_gold"
	var bound:Dictionary=over.duplicate(true)
	bound.accessories.resize(Presets.MAX_ACCESSORY_CELLS)
	bound.accessories[-1]="cross_gold"
	check(Presets.validate(g,bound).accessories.size()==Presets.MAX_ACCESSORY_CELLS,"Legacy sparse position at compatibility bound is retained")
	check(Presets.validate(g,oversized).is_empty(),"Overlong imported preset is rejected before iterating its unbounded cells")
	oversized.accessories[-1]=""
	check(Presets.validate(g,oversized).is_empty(),"Oversized vacant tails are bounded too")
	var exclusive:Dictionary=set_a.duplicate(true)
	exclusive.body.head="mitre"
	var ring_over:Dictionary=set_a.duplicate(true)
	ring_over.accessories=["ring_bronze","ring_silver","ring_gold","ring_bronze_diamond","ring_silver_diamond","ring_gold_diamond","ring_bronze_ruby","ring_silver_ruby","ring_gold_ruby","ring_bronze_emerald","","","","","ring_silver_emerald"]
	var wrong:Dictionary=set_a.duplicate(true)
	wrong.body.head="torch"
	g.restore_loadouts({0:set_a,1:invalid,2:over,3:exclusive,4:ring_over,5:wrong,6:{"body":{},"accessories":[]},7:overflow_duplicate,8:overflow_unknown,11:set_b,"9":set_b})
	check(g.loadouts.keys()==[0,2,9] and g.loadouts[0]==set_a and g.loadouts[2]==valid_over and g.loadouts[9]==set_b,"Restore preserves legal legacy overflow but rejects malformed slots, overflow duplicates/unknowns and the eleventh ring in overflow")
	check(g.apply_loadout(2) and active_matches(g,2) and g.accessories[14]=="pendant_gold" and counts(g)==legacy_count,"Imported overflow preset re-equips its actual owned pendant at the exact legacy index")
	check(g.apply_loadout(0) and g.accessories.size()==14 and g.backpack.has("pendant_gold") and counts(g)==legacy_count,"Switching away stows the imported overflow item without loss or duplicate")
	g.restore_loadouts(null)
	check(g.loadouts.is_empty(),"Missing/legacy preset data defaults safely to no saved shortcuts")
	check(g.save_loadout(0) and g.apply_loadout(0),"Saving the current set is safe and reusable")
	for i in range(1,10):
		check(g.save_loadout(i),"Each digit has an independently replaceable preset "+str(i))
	var copied:Dictionary=g.loadouts[6].duplicate(true)
	check(g.apply_loadout(6) and g.legal_loadout(),"Any saved digit applies a valid complete set")
	check(g.move("lantern","backpack"),"Change equipment after storing multiple presets")
	check(g.save_loadout(7) and g.loadouts[6]==copied and g.loadouts[7]!=copied,"Overwriting one digit never changes the other nine")
	# Capacity remains the normal 14 visible cells and scrollable bag;
	# legacy accessory overflow is retained without increasing that default.
	var full:=Gear.new()
	for id:String in Gear.registered_ids():
		if not Gear.stackable(id): full.add_to_backpack(id)
	for id:String in full.body.values():
		if id!="":check(full.move(id,"backpack"),"Stow "+id+" in a full scrollable backpack")
	check(full.save_loadout(0),"Save the intentionally empty set")
	var fourteen:=["ring_bronze","ring_silver","ring_gold","ring_bronze_ruby","ring_silver_ruby","ring_gold_ruby","ring_bronze_diamond","ring_silver_diamond","ring_gold_diamond","ring_bronze_emerald","cross_bronze","pendant_gold","cross_gold","lantern"]
	for i in fourteen.size(): equip(full,fourteen[i],"accessories",i)
	equip(full,"sword","right_arm")
	equip(full,"shield","left_arm")
	check(full.save_loadout(1) and full.loadouts[1].accessories==fourteen,"Capture all fourteen legal accessory positions with ten rings")
	var full_owned:=counts(full)
	check(full.apply_loadout(0) and full.accessories.is_empty() and full.backpack.size()>48 and counts(full)==full_owned,"Stow every item safely in the ordinary full/overflowing backpack")
	check(full.apply_loadout(1) and active_matches(full,1) and counts(full)==full_owned,"Restore the full accessory grid, including a mounted lamp")
	equip(full,"cross_silver","accessories",14)
	equip(full,"pendant_silver","accessories",20)
	full.accessories.resize(28) # old UI may retain trailing vacant cells
	check(full.save_loadout(2) and full.loadouts[2].accessories.size()==21 and full.loadouts[2].accessories[14]=="cross_silver" and full.loadouts[2].accessories[15]=="" and full.loadouts[2].accessories[20]=="pendant_silver","Capture a full array with overflow cells, exact gaps, and pruned empty tail")
	check(full.apply_loadout(1) and full.accessories.size()==14 and full.backpack.has("cross_silver") and full.backpack.has("pendant_silver") and counts(full)==full_owned,"Switch away from populated legacy accessory rows without deleting anything")
	check(full.apply_loadout(2) and active_matches(full,2) and counts(full)==full_owned and full.legal_loadout(),"Restore the legacy rows with ten rings and intact ownership")
	var duplicate_legacy:Dictionary=full.loadouts[2].duplicate(true)
	duplicate_legacy.accessories[18]="cross_silver"
	full.loadouts[3]=duplicate_legacy
	var stable_overflow:=full_state(full)
	check(not full.apply_loadout(3) and full_state(full)==stable_overflow,"Duplicate overflow accessory cannot partially activate the preset")
	# Real torch lifetime can invalidate a previously stored item reference.
	var lost:=Gear.new()
	lost.add_to_backpack("torch")
	check(lost.move("sword","backpack") and lost.move("torch","right_arm") and lost.save_loadout(3),"Store an actual torch and shield")
	lost.burn_lights(lost.TORCH_SECONDS)
	check(not lost.owns("torch") and lost.move("sword","right_arm"),"Consumed torch disappears; current sword stays owned")
	var unchanged:=full_state(lost)
	check(not lost.apply_loadout(3) and full_state(lost)==unchanged,"Missing preset torch refuses the entire transaction without mutating current inventory")
	lost.add_to_backpack("torch")
	check(lost.apply_loadout(3) and lost.condition_of("torch")==1. and counts(lost).torch==1,"Reacquired torch permits old preset with only current item")
	# The normal packed run format preserves preset dictionaries and old
	# saved runs lacking the key do not inherit another run's shortcuts.
	var store:=Store.new()
	store.directory="user://loadout-transaction-audit"
	var run:=store.new_run(1,42,{})
	run.inventory=full_state(g)
	check(store.save_run(run)==OK,"Save presets in the native run format")
	var from_disk:=store.load_slot(1)
	var restored:=Gear.new()
	Store.restore_inventory(restored,from_disk.inventory)
	check(restored.loadouts==g.loadouts and restored.condition==g.condition and restored.torch_reserve==g.torch_reserve,"Disk reload preserves independent presets and live condition")
	check(restored.apply_loadout(6) and active_matches(restored,6),"Use restored shortcut after actual disk read")
	var old:Dictionary=from_disk.inventory.duplicate(true)
	old.erase("loadouts")
	Store.restore_inventory(restored,old)
	check(restored.loadouts.is_empty(),"Legacy restore clears shortcuts rather than inheriting another run")

func frames()->void:
	await process_frame
	await process_frame

func key(code:Key,down:bool,ctrl:=false,loc:=KEY_LOCATION_UNSPECIFIED,shift:=false,echo:=false)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.location=loc
	event.pressed=down
	event.ctrl_pressed=ctrl
	event.shift_pressed=shift
	event.echo=echo
	root.push_input(event,true)

func tap(code:Key)->void:
	key(code,true)
	key(code,false)

func chord(code:Key)->void:
	key(KEY_CTRL,true,true,KEY_LOCATION_LEFT)
	key(code,true,true)
	key(code,false,true)
	key(KEY_CTRL,false,false,KEY_LOCATION_LEFT)

func mouse(which:MouseButton,down:bool)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=which
	event.pressed=down
	event.position=Vector2(640,350)
	event.global_position=event.position
	root.push_input(event,true)

func ticks(stage,amount:int)->void:
	for i in amount:stage._physics_process(1./60.)

func reset_actions(stage)->void:
	stage.attack_queue=0.
	stage.attack_held=false
	stage.attack_bindings_down.clear()
	stage.guard_bindings_down.clear()
	stage.dodge_queue=0.
	stage.dodge=0.
	stage.guard=false
	stage.shieldless_aim=false
	stage.bash_rmb_held=false
	stage.bash_queued=false
	stage.bash_tap_left=0.
	stage.bash_remaining=0.
	stage.swing=0.
	stage.attack_pose_hold=false
	stage.attack_linger_frames_left=0
	stage.broken=0.
	stage.freeze=0.
	stage.mace_hit_cooldown=0.

func capture(name:String)->void:
	if out_dir.is_empty() or DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name+".png"))

func audit_input()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	var original:Dictionary=Bindings.bindings().duplicate(true)
	Bindings.reset()
	flow.open_destination("dungeon")
	await frames()
	var stage=flow.active
	stage.set_physics_process(false)
	stage.set_process(false)
	stage.hud.set_process(false)
	stage.settings.godmode=false
	var g:Gear=flow.inventory
	g.add_to_backpack("mace")
	g.add_to_backpack("wooden_shield")
	g.add_to_backpack("torch")
	g.set_condition("wooden_shield",.26,false)
	tap(KEY_E)
	await frames()
	check(flow.equipment.visible and stage.paused,"Actual E opens and pauses Equipment")
	chord(KEY_0)
	check(g.loadouts.has(0) and active_matches(g,0),"Actual EQ Ctrl+0 captures the real worn equipment")
	await capture("loadout-zero-equipment")
	check(g.move("mace","right_arm") and g.move("wooden_shield","left_arm"),"Configure second practical combat set")
	await frames()
	chord(KEY_KP_9)
	check(g.loadouts.has(9) and active_matches(g,9),"Actual EQ Ctrl+numpad 9 stores another complete set")
	await capture("loadout-nine-equipment")
	tap(KEY_1)
	check(not g.loadouts.has(1) and flow.equipment.visible,"Bare digit inside EQ neither saves nor switches")
	check(Bindings.set_slot("inventory",1,[KEY_2,0]).is_empty(),"Old remap can use a digit voluntarily")
	chord(KEY_2)
	check(flow.equipment.visible and g.loadouts.has(2),"Save chord takes priority over remapped EQ close")
	var cell:Control=flow.equipment.body_cells.right_arm
	flow.equipment.pressed_cell=cell
	chord(KEY_3)
	check(flow.equipment.pressed_cell==cell and not g.loadouts.has(3),"Active drag cannot save a transient view")
	flow.equipment._reset_drag()
	flow.equipment.view_only=true
	chord(KEY_4)
	check(not g.loadouts.has(4),"Read-only EQ does not save shortcuts")
	flow.equipment.view_only=false
	tap(KEY_E)
	check(not flow.equipment.visible and not stage.paused,"Actual E closes EQ and resumes stage")
	Bindings.reset()
	chord(KEY_0)
	check(stage.pending_loadout<0 and active_matches(g,9),"Ctrl+digit during combat does not switch")
	tap(KEY_3)
	check(stage.pending_loadout<0 and active_matches(g,9),"Unsaved digit is a safe no-op")
	stage.barrier=47.
	tap(KEY_0)
	check(stage.pending_loadout==0 and active_matches(g,9),"Bare 0 queues but does not immediately equip")
	ticks(stage,29)
	check(stage.pending_loadout==0 and active_matches(g,9),"No switch before thirty fixed physics steps")
	key(KEY_0,true,false,KEY_LOCATION_UNSPECIFIED,false,true)
	check(stage.loadout_remaining<.02,"Keyboard repeat never restarts the deliberate delay")
	ticks(stage,1)
	check(stage.pending_loadout<0 and active_matches(g,0) and stage.barrier==47.,"At exactly 0.5 seconds committed loadout never refills existing barrier")
	stage.barrier=87.
	stage.barrier_shown=90.
	tap(KEY_KP_9)
	ticks(stage,30)
	check(active_matches(g,9) and is_equal_approx(stage.barrier,65.) and stage.barrier_shown<=65. and is_equal_approx(g.condition_of("wooden_shield"),.26),"Switching to wooden shield clamps shared barrier without repairing the item")
	if DisplayServer.get_name()!="headless":
		stage._process(0.)
		stage.painting.queue_redraw()
		await frames()
		await RenderingServer.frame_post_draw
		check(stage.painting.knight.look.right_arm=="mace" and stage.painting.knight.look.left_arm=="wooden_shield","Actual rendered knight rig swaps its arm layers")
		await capture("loadout-nine-combat")
	tap(KEY_0)
	ticks(stage,15)
	tap(KEY_9)
	check(stage.pending_loadout==9 and is_equal_approx(stage.loadout_remaining,.5),"Changing the requested digit starts a fresh full delay")
	ticks(stage,30)
	check(active_matches(g,9),"Last selection determines completed target")
	tap(KEY_0)
	mouse(MOUSE_BUTTON_LEFT,true)
	check(stage.pending_loadout<0 and stage.attack_held,"Actual LMB cancels pending shortcut and still latches attack")
	mouse(MOUSE_BUTTON_LEFT,false)
	reset_actions(stage)
	ticks(stage,31)
	check(active_matches(g,9),"Canceled attack leaves the whole old set equipped")
	tap(KEY_0)
	mouse(MOUSE_BUTTON_RIGHT,true)
	check(stage.pending_loadout<0,"Guard press interrupts pending change")
	tap(KEY_0)
	check(stage.pending_loadout<0,"Changing gear while physically holding guard is refused")
	mouse(MOUSE_BUTTON_RIGHT,false)
	reset_actions(stage)
	tap(KEY_0)
	tap(KEY_SPACE)
	check(stage.pending_loadout<0 and stage.dodge_queue>0.,"Actual dodge input cancels instead of interrupting movement")
	reset_actions(stage)
	tap(KEY_0)
	stage.hp-=1
	ticks(stage,1)
	check(stage.pending_loadout<0 and active_matches(g,9),"Taking damage interrupts the pending loadout")
	# Exercise the real physics ordering rather than calling burn/swap
	# helpers in an optimistic order. Both timers expire on tick 30.
	var phase_before:int=stage.phase
	stage.phase=stage.Phase.READY
	stage.hp=100
	stage.health_recovery.reset()
	Burn.restore(stage,2.,.5)
	tap(KEY_0)
	ticks(stage,29)
	check(stage.hp==100 and stage.pending_loadout==0 and active_matches(g,9) and stage.burn_tick>0.,"Real burn and loadout both remain pending at the penultimate physics tick")
	ticks(stage,1)
	check(stage.hp==100-Burn.PLAYER_DAMAGE and stage.pending_loadout<0 and active_matches(g,9),"Same-tick burn pulse cancels the 0.5-second switch before any gear commits")
	Burn.clear(stage)
	stage.hp=100
	# Also cancel an action/hitstop that was already active at tick start,
	# even if its own timer would be cleared during the physics body.
	tap(KEY_0)
	ticks(stage,29)
	stage.freeze=.005
	ticks(stage,1)
	check(stage.pending_loadout<0 and active_matches(g,9) and stage.freeze<=0.,"Hitstop finishing on the maturity tick cannot permit a stale swap")
	reset_actions(stage)
	# Build a materially different target set and a real enemy exact-time
	# telegraph. A Cantor's committed chant deals damage in _devil.
	var chest_id:String=g.body.chest
	check(g.move(chest_id,"backpack") and g.save_loadout(6) and g.apply_loadout(9),"Prepare same-tick enemy hit fixture with distinct worn and target armor")
	var ownership_before:=counts(g)
	var protection_before:float=g.damage_multiplier()
	var armor_before:float=g.condition_of(chest_id)
	var enemies_before:Array=stage.enemies.duplicate()
	var player_before:Vector2=stage.player
	var exploration_before:bool=stage.exploration
	var attack_speed_before:float=stage.settings.enemy_attack
	stage.enemies.clear()
	stage.exploration=true
	stage.phase=stage.Phase.FIGHT
	stage.player=Vector2(820,340)
	stage.velocity=Vector2.ZERO
	stage.impulse=Vector2.ZERO
	stage.invulnerable=0.
	stage.settings.enemy_attack=1.
	stage.health_recovery.reset()
	var timed_enemy=stage.Devil.new()
	stage._configure_enemy(timed_enemy,"cantor")
	timed_enemy.pos=stage.player+Vector2(75,0)
	timed_enemy.mode="chant"
	timed_enemy.mark=stage.player
	timed_enemy.timer=29.5/60.
	stage.enemies.append(timed_enemy)
	var hit:float=stage._enemy_attack_damage(timed_enemy)
	check(stage._clear_path(timed_enemy.mark,stage.player),"Committed real enemy telegraph has an unobstructed impact point")
	tap(KEY_6)
	ticks(stage,29)
	check(stage.hp==100 and stage.pending_loadout==6 and timed_enemy.mode=="chant" and active_matches(g,9),"Enemy telegraph and alternate armored set both pending at tick 29")
	ticks(stage,1)
	check(timed_enemy.mode=="recover" and stage.hp==100-roundi(hit*protection_before) and stage.pending_loadout<0 and active_matches(g,9),"Actual enemy impact on tick 30 cancels the switch and uses the previously worn armor protection")
	check(g.condition_of(chest_id)<armor_before and counts(g)==ownership_before,"Same-tick attack wears the original armor without dropping or copying gear")
	stage.enemies.assign(enemies_before)
	stage.player=player_before
	stage.exploration=exploration_before
	stage.settings.enemy_attack=attack_speed_before
	stage.phase=phase_before
	stage.hp=100
	stage.invulnerable=0.
	stage.injury=0.
	stage.impulse=Vector2.ZERO
	stage.velocity=Vector2.ZERO
	stage.health_recovery.reset()
	reset_actions(stage)
	tap(KEY_0)
	tap(KEY_E)
	check(stage.pending_loadout<0 and stage.paused,"Pause/Equipment cancels queued switch")
	tap(KEY_E)
	ticks(stage,35)
	check(active_matches(g,9),"Unpausing cannot execute a stale delayed switch")
	stage.swing=.2
	tap(KEY_0)
	check(stage.pending_loadout<0,"Committed attack does not start a switch")
	reset_actions(stage)
	stage.bash_remaining=.12
	tap(KEY_0)
	check(stage.pending_loadout<0,"Committed shield bash cannot be interrupted by a loadout")
	reset_actions(stage)
	stage.broken=.2
	tap(KEY_0)
	check(stage.pending_loadout<0,"Hit stun cannot be canceled with a loadout")
	reset_actions(stage)
	check(g.save_loadout(5) and Bindings.set_slot("dodge",1,[KEY_5,0]).is_empty(),"Configure remapped special number and saved preset simultaneously")
	tap(KEY_5)
	check(stage.pending_loadout<0 and stage.dodge_queue>0.,"Existing intentional floor number remap wins over preset")
	reset_actions(stage)
	Bindings.reset()
	var field:=LineEdit.new()
	stage.add_child(field)
	field.grab_focus()
	tap(KEY_0)
	check(stage.pending_loadout<0,"Typing focus is never intercepted as loadout selection")
	field.release_focus()
	stage.remove_child(field)
	field.free()
	# The target is valid at press time. In the next ticks the active
	# torch burns out, so the final all-or-nothing transaction must fail.
	check(g.move("mace","backpack") and g.move("torch","right_arm") and g.save_loadout(7),"Save a torch set to exercise mid-delay depletion")
	check(g.move_to("wooden_shield","right_arm",-1),"Reverse the current torch/shield hands")
	# Exhaustion is deliberately simultaneous with the final swap tick.
	g.set_condition("torch",(29.5/60.)/g.TORCH_SECONDS,false)
	tap(KEY_7)
	ticks(stage,29)
	check(g.owns("torch") and g.body.left_arm=="torch" and stage.pending_loadout==7,"Live equipped torch and gear-change timer both survive until tick 29")
	ticks(stage,1)
	check(not g.owns("torch") and g.body.right_arm=="wooden_shield" and g.body.left_arm=="" and stage.pending_loadout<0,"Torch exhausting on the exact maturity tick cannot produce a partial switch or phantom replacement")
	# Expedition owns independent saved presets, even if Dungeon Demo has
	# the same digits. Actual EQ save chord checkpoints immediately.
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://loadout-expedition-input-audit"
	demo.seed_text="42"
	demo._start_run()
	await frames()
	var inv:Gear=demo.inventory
	check(inv.loadouts.is_empty(),"New expedition does not inherit arena presets")
	inv.add_to_backpack("mace")
	inv.add_to_backpack("shield")
	inv.add_to_backpack("cross_gold")
	equip(inv,"cross_gold","accessories",14)
	var original_ownership:=counts(inv)
	tap(KEY_E)
	await frames()
	var overflow_cell:Control=null
	var accessory_count:=0
	for candidate in flow.equipment.grid_cells:
		if candidate.destination=="accessories":
			accessory_count+=1
			if candidate.slot_index==14: overflow_cell=candidate
	check(accessory_count==21 and overflow_cell!=null and overflow_cell.item_id=="cross_gold","Actual EQ scroll grid exposes the imported fifteenth accessory, without changing its two visible rows")
	if overflow_cell!=null:
		var accessory_scroll:=flow.equipment.accessories_area.get_child(0) as ScrollContainer
		accessory_scroll.ensure_control_visible(overflow_cell)
		await frames()
		check(accessory_scroll.scroll_vertical>0,"Real EQ overflow accessory is scrollable and accessible")
	var previous_status:String=demo.status
	chord(KEY_0)
	var original_saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(flow.equipment.visible and inv.loadouts.has(0) and active_matches(inv,0) and original_saved.inventory.loadouts[0].accessories[14]=="cross_gold" and demo.suspended,"Actual Town EQ Ctrl+0 captures and checkpoints the real imported overflow item without entering/picking up anything")
	await capture("loadout-zero-legacy-accessory")
	check(demo.status==previous_status,"Successful explicit EQ shortcut adds no status popup or flavor text")
	check(inv.move("mace","right_arm") and inv.move("shield","left_arm") and inv.move("cross_gold","backpack"),"Prepare expedition alternate equipment and stow overflow pendant")
	await frames()
	chord(KEY_8)
	check(inv.loadouts.has(8) and demo.store.load_slot(demo.run.slot).inventory.loadouts==inv.loadouts,"Second chord checkpoints both numbered sets immediately")
	# Use an actual existing file as the prospective save directory, so
	# the native store's creation/write fails without touching the old save.
	var actual_folder:String=demo.store.directory
	var blocker:="user://loadout-blocked-save-dir"
	var blocking_file:=FileAccess.open(blocker,FileAccess.WRITE)
	check(blocking_file!=null,"Create isolated blocked-checkpoint fixture")
	if blocking_file!=null:
		blocking_file.store_string("fixture")
		blocking_file.close()
		var saved_sets:Dictionary=inv.loadouts.duplicate(true)
		var current_body:Dictionary=inv.body.duplicate()
		demo.store.directory=blocker
		chord(KEY_6)
		check(inv.loadouts==saved_sets and inv.body==current_body and demo.run.inventory.loadouts==saved_sets,"Failed explicit EQ checkpoint rolls back only the attempted preset")
		demo.store.directory=actual_folder
		check(demo.store.load_slot(demo.run.slot).inventory.loadouts==saved_sets,"Blocked checkpoint never replaces the existing durable save")
	tap(KEY_E)
	demo._enter_floor(0)
	await frames()
	stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	stage.hud.set_process(false)
	stage.phase=stage.Phase.READY # no unrelated enemy hit during timed fixture
	tap(KEY_0)
	check(stage.pending_loadout==0 and active_matches(inv,8),"Real expedition floor receives the same combat shortcut, without menu")
	ticks(stage,30)
	check(active_matches(inv,0) and inv.accessories[14]=="cross_gold" and counts(inv)==original_ownership,"Expedition physical tick restores the imported accessory at its exact index after the half-second interval")
	tap(KEY_8)
	ticks(stage,30)
	check(active_matches(inv,8) and inv.accessories.is_empty() and inv.backpack.has("cross_gold") and counts(inv)==original_ownership,"Actual combat hotkey switches away from overflow with no loss of ownership")
	tap(KEY_0)
	ticks(stage,30)
	check(active_matches(inv,0) and inv.accessories[14]=="cross_gold" and counts(inv)==original_ownership,"Actual combat hotkey switches back into overflow with no duplication")
	check(demo.checkpoint(),"Checkpoint completed loadout with ordinary floor state")
	var slot:int=demo.run.slot
	demo._resume_slot(slot)
	await frames()
	check(demo.inventory.loadouts.has(0) and demo.inventory.loadouts.has(8) and active_matches(demo.inventory,0) and demo.inventory.accessories[14]=="cross_gold" and demo.inventory.loadouts[0].accessories[14]=="cross_gold" and counts(demo.inventory)==original_ownership,"Actual disk roundtrip retains both sets and the overflow accessory at its original index")
	demo._travel("world")
	await frames()
	inv=demo.inventory
	tap(KEY_8)
	check(active_matches(inv,0),"Bare number never swaps equipment during World Map travel")
	tap(KEY_V)
	await frames()
	PickerInput.click(root,demo)
	await PickerInput.wait_for_encounter(demo)
	await frames()
	check(demo._in_encounter(),"Actual world input enters a wilderness arena")
	if demo._in_encounter():
		stage=demo.stage
		stage.set_process(false)
		stage.set_physics_process(false)
		stage.hud.set_process(false)
		# A controlled open combat field with no hostile contact makes a
		# physical moving switch reproducible, without using the clock stub.
		stage.phase=stage.Phase.FIGHT
		stage.exploration=true
		stage.enemies.clear()
		stage.settings.godmode=false
		var start:Vector2=stage.player
		var movement:=InputEventKey.new()
		movement.physical_keycode=KEY_D
		movement.keycode=KEY_D
		movement.pressed=true
		Input.parse_input_event(movement)
		Input.flush_buffered_events()
		tap(KEY_8)
		check(stage.pending_loadout==8,"While physically moving in an active wilderness arena, digit queues the saved alternate set")
		ticks(stage,29)
		check(active_matches(inv,0),"Moving combat knight still has the old set at 29 ticks")
		ticks(stage,1)
		var release:=movement.duplicate() as InputEventKey
		release.pressed=false
		Input.parse_input_event(release)
		Input.flush_buffered_events()
		check(active_matches(inv,8) and stage.player.distance_to(start)>1. and stage.phase==stage.Phase.FIGHT,"Moving wilderness combat uses the same full delay and atomically equips the alternate set")
		stage.painting.queue_redraw()
		await capture("loadout-eight-wilderness")
	Bindings.load_saved(original)
	input_completed=true

func _initialize()->void:
	run_test.call_deferred()

func run_test()->void:
	if "--preview" in OS.get_cmdline_user_args():
		out_dir=OS.get_environment("TEMP").path_join("knightgame-loadouts")
		DirAccess.make_dir_recursive_absolute(out_dir)
	audit_transactions()
	if "--data-only" not in OS.get_cmdline_user_args():
		await audit_input()
		check(input_completed,"Actual input and run-stage audit completed end to end")
	print("Loadout audit: ",checks," checks, failures ",failures)
	quit(failures)
