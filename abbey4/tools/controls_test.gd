extends SceneTree
# Actual menus, physical event routing, and deterministic reachable loot.
const Bindings=preload("res://input_bindings.gd")
const Layout=preload("res://expedition/layout.gd")
var checks:=0
var failures:=0
var flow
var tuning
var out_dir:=""
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok: failures+=1
func frames()->void:
	await process_frame
	await process_frame
func key(code:Key,down:bool,ctrl:=false,loc:=KEY_LOCATION_UNSPECIFIED)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.location=loc
	e.ctrl_pressed=ctrl
	e.pressed=down
	root.push_input(e,true)
func tap(code:Key)->void:
	key(code,true)
	key(code,false)
func mouse(code:MouseButton,down:bool,at:=Vector2(640,350))->void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=code
	e.pressed=down
	root.push_input(e,true)
func click(at:Vector2)->void:
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	root.push_input(motion,true)
	mouse(MOUSE_BUTTON_LEFT,true,at)
	mouse(MOUSE_BUTTON_LEFT,false,at)
func bind_button(id:String,slot:int)->void:
	var button:Button=tuning.control_buttons[id][slot]
	var scroll:ScrollContainer=button.get_parent().get_parent().get_parent()
	scroll.ensure_control_visible(button)
	await frames()
	click(button.get_global_rect().get_center())
	await frames()
func screenshot(name:String)->void:
	if out_dir.is_empty() or DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name+".png"))
func _initialize()->void:
	run_test.call_deferred()

func _setup_drop(stage,demo,id:String,position:Vector2,coins:int)->Dictionary:
	var drop:={"id":id,"kind":"bandit","source_enemy":id.trim_prefix("corpse_"),"sprite":"penitent","heading":2,"position":position,"loot":{"gold":coins},"condition":{}}
	stage.floor_state.corpses[id]=drop
	return drop

func _safe_point(stage,demo)->Vector2:
	for room:Vector2 in stage.plan.rooms:
		for offset:Vector2 in [Vector2(20,10),Vector2(-20,-10),Vector2(35,0),Vector2.ZERO]:
			var p:=room+offset
			if stage._resolve_player(p).distance_to(p)>1.: continue
			stage.player=p
			if demo._nearby().is_empty(): return p
	return Vector2.INF

func run_test()->void:
	if "--preview" in OS.get_cmdline_user_args():
		out_dir=OS.get_environment("TEMP").path_join("knightgame-controls-menu")
		DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	flow=current_scene
	tuning=flow.tuning
	var original:Dictionary=Bindings.bindings().duplicate(true)
	var real_settings_path:String=tuning.path
	tuning.path="user://controls-audit-settings.json"
	Bindings.reset()
	tuning.values.bindings=Bindings.bindings().duplicate(true)
	tuning._refresh_controls()
	check(Bindings.bindings().size()==Bindings.ACTIONS.size() and Bindings.bindings().pickup==[[KEY_F,0],[KEY_Q,0]],"All actions load with F and Q as default pickup alternatives")
	check(Bindings.bindings().dismount==[[KEY_Q,0],[]] and Bindings.conflict("dismount",0,[KEY_Q,0]).is_empty(),"Contextual Q can be shared by dismount and pickup without an ordinary conflict")
	var old_controls:=Bindings.bindings().duplicate(true)
	old_controls.erase("dismount")
	old_controls.pickup=[[KEY_F,0],[]]
	old_controls.attack=[[KEY_Q,0],[]]
	Bindings.load_saved(old_controls)
	check(Bindings.bindings().dismount==[[],[]] and Bindings.bindings().attack==[[KEY_Q,0],[]],"Legacy Q remap is retained; new optional horse binding clears only its conflicting default")
	Bindings.reset()

	flow.open_destination("dungeon")
	await frames()
	var dungeon=flow.active
	dungeon.pause_game()
	tuning.show_settings()
	tuning.tabs.current_tab=tuning.controls_tab_index
	await frames()
	check(tuning.tabs.get_tab_title(tuning.controls_tab_index)=="Controls" and tuning.control_buttons.size()==Bindings.ACTIONS.size(),"Real Pause Settings Controls tab lists every gameplay action")
	var bar:TabBar=tuning.tabs.get_tab_bar()
	var fitted:=true
	for i in tuning.tabs.get_tab_count():
		if tuning.tabs.is_tab_hidden(i): continue
		var r:=bar.get_tab_rect(i)
		fitted=fitted and r.position.x>=0. and r.end.x<=bar.size.x+1.
	check(fitted,"Controls joins the existing tab bar without clipped/overflow navigation")
	await screenshot("controls-default")
	await bind_button("attack",0)
	check(tuning.binding_action=="attack","Clicking actual primary binding captures an input")
	tap(KEY_E)
	check(tuning.binding_action=="attack" and tuning.control_hint.text.contains("Equipment") and Bindings.bindings().attack[0]==[-MOUSE_BUTTON_LEFT,0],"A conflicting Equipment key is rejected inline, old attack binding retained")
	tap(KEY_J)
	check(tuning.binding_action.is_empty() and Bindings.bindings().attack[0]==[KEY_J,0],"Actual capture remaps primary attack from mouse to J")
	await bind_button("attack",1)
	mouse(MOUSE_BUTTON_MIDDLE,true)
	mouse(MOUSE_BUTTON_MIDDLE,false)
	check(Bindings.bindings().attack[1]==[-MOUSE_BUTTON_MIDDLE,0],"Actual alternate capture accepts mouse middle button")
	await bind_button("attack",1)
	tap(KEY_BACKSPACE)
	check(Bindings.bindings().attack[1].is_empty(),"Backspace clears the optional alternative in the actual capture menu")
	await bind_button("attack",1)
	mouse(MOUSE_BUTTON_MIDDLE,true)
	mouse(MOUSE_BUTTON_MIDDLE,false)
	await bind_button("attack",0)
	tap(KEY_ESCAPE)
	check(tuning.binding_action.is_empty() and Bindings.bindings().attack[0]==[KEY_J,0] and tuning.visible,"Escape cancels capture rather than closing menu")
	await bind_button("pause",1)
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	check(tuning.binding_action=="pause" and tuning.control_hint.text.contains("reserved"),"Native menu mouse buttons cannot hijack global Pause")
	tap(KEY_ESCAPE)
	check(Bindings.set_slot("guard",1,[KEY_K,0]).is_empty() and Bindings.set_slot("move_up",0,[KEY_I,0]).is_empty(),"Non-conflicting alternate guard and movement bindings are accepted")
	tuning.values.bindings=Bindings.bindings().duplicate(true)
	tuning._save()
	var saved=JSON.parse_string(FileAccess.get_file_as_string(tuning.path))
	Bindings.reset()
	Bindings.load_saved(saved.bindings)
	check(Bindings.bindings().attack==[[KEY_J,0],[-MOUSE_BUTTON_MIDDLE,0]] and Bindings.bindings().move_up[0]==[KEY_I,0],"Normal Save and reload round-trip key and mouse remaps")
	tuning._refresh_controls()
	await screenshot("controls-remapped")
	tuning.hide()
	dungeon.resume_game()
	dungeon.set_process(false)
	dungeon.set_physics_process(false)
	mouse(MOUSE_BUTTON_LEFT,true)
	check(not dungeon.attack_held,"Old left mouse no longer attacks when remapped")
	mouse(MOUSE_BUTTON_LEFT,false)
	key(KEY_J,true)
	check(dungeon.attack_held,"Real remapped J press attacks")
	mouse(MOUSE_BUTTON_MIDDLE,true)
	check(dungeon.attack_held and not dungeon.queued_stab,"Pressing second attack alternate while first held does not prime special")
	key(KEY_J,false)
	check(dungeon.attack_held and not dungeon.released_after_tap,"Releasing one attack binding while alternate held does not release logical attack")
	mouse(MOUSE_BUTTON_MIDDLE,false)
	check(not dungeon.attack_held and dungeon.released_after_tap,"Only last physical release completes attack tap")
	mouse(MOUSE_BUTTON_RIGHT,true)
	key(KEY_K,true)
	mouse(MOUSE_BUTTON_RIGHT,false)
	check(dungeon.bash_rmb_held and not dungeon.bash_released,"Releasing one guard binding preserves other held guard")
	key(KEY_K,false)
	check(not dungeon.bash_rmb_held and dungeon.bash_released,"Only final guard release completes bash tap")
	var hold:=InputEventKey.new()
	hold.physical_keycode=KEY_I
	hold.pressed=true
	Input.parse_input_event(hold)
	Input.flush_buffered_events()
	check(dungeon._move_vector().y<-.9,"Actual held remapped I key produces north movement")
	var release:=hold.duplicate() as InputEventKey
	release.pressed=false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	Bindings.reset()
	tuning.values.bindings=Bindings.bindings().duplicate(true)
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://controls-audit-run"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await frames()
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	stage.hud.set_process(false)
	stage.resume_game()
	stage.enemies.clear()
	var p:=_safe_point(stage,demo)
	check(p.is_finite(),"Find a reachable unoccupied location on genuine generated dungeon floor")
	if not p.is_finite(): quit(1);return
	var id:="corpse_debug_foe_controls_F"
	var drop:=_setup_drop(stage,demo,id,p,4)
	check(demo.interaction_prompt().get("text")=="Ctrl to Loot All","F/Q alternatives never change printed default Ctrl pickup prompt")
	var gold:int=demo.inventory.gold
	tap(KEY_F)
	await frames()
	check(stage.floor_state.opened.has(id) and demo.inventory.gold==gold+4 and demo.status.is_empty(),"Real F picks up loose loot exactly once, silently")
	id="corpse_debug_foe_controls_Q"
	drop=_setup_drop(stage,demo,id,p,5)
	# Put an unlit fixture nearer than the loose pile (at the player). F/Q
	# still search specifically for reachable loot, not the generic prompt.
	var fixture:Dictionary=stage.plan.fixtures[0].duplicate(true)
	fixture.id="controls_audit_fixture"
	fixture.position=p
	stage.plan.fixtures.append(fixture)
	drop.position=p+Vector2(8,0)
	if not stage.interaction_clear(drop.position,id): drop.position=p
	check(not demo._nearby().is_empty() and demo._nearby()[1]=="fixture" and not demo._nearby(true).is_empty() and demo._nearby(true)[1]=="loot","Quick pickup finds reachable loot even when fixture wins generic interaction priority")
	tap(KEY_Q)
	await frames()
	check(stage.floor_state.opened.has(id) and demo.inventory.gold==gold+9 and not stage.floor_state.lit_fixtures.has(fixture.id),"Real Q picks up loose loot, never lights adjacent fixture")
	stage.plan.fixtures.erase(fixture)
	# An unopened real generated chest remains searchable with F/Q even
	# when a nearby fixture would win the generic interaction selection.
	var chest:Dictionary={}
	for candidate:Dictionary in stage.plan.containers:
		if candidate.get("locked",false): continue
		for i in 8:
			var at:Vector2=candidate.position+Vector2.from_angle(i*TAU/8.)*36.
			if stage._resolve_player(at).distance_to(at)>1.: continue
			stage.player=at
			var nearby:Array=demo._nearby(true)
			if not nearby.is_empty() and nearby[2].id==candidate.id:
				chest=candidate
				break
		if not chest.is_empty(): break
	check(not chest.is_empty(),"Find a reachable actual closed unlocked chest")
	if not chest.is_empty():
		fixture.position=stage.player
		stage.plan.fixtures.append(fixture)
		check(demo._nearby()[1]=="fixture" and demo._nearby(true)[2].id==chest.id,"Nearby fixture takes generic priority but loot-only search selects closed chest")
		tap(KEY_F)
		await frames()
		check(stage.floor_state.opened.has(chest.id) and not stage.floor_state.lit_fixtures.has(fixture.id),"F loots intact chest beside unlit fixture, without operating fixture")
		stage.plan.fixtures.erase(fixture)
	stage.player=p
	id="corpse_debug_foe_controls_rebind"
	drop=_setup_drop(stage,demo,id,p,6)
	check(Bindings.set_slot("pickup",0,[KEY_V,0]).is_empty() and Bindings.set_slot("interact",0,[KEY_H,0]).is_empty(),"Quick pickup and primary interaction can be remapped independently")
	check(demo.interaction_prompt().get("text")=="H to Loot All","Hint reflects only primary remap, not F/Q alternatives")
	tap(KEY_F)
	await frames()
	check(not stage.floor_state.opened.has(id),"Old F no longer collects after remap")
	tap(KEY_V)
	await frames()
	check(stage.floor_state.opened.has(id),"Real remapped V collects loot")
	id="corpse_debug_foe_controls_primary"
	drop=_setup_drop(stage,demo,id,p,2)
	key(KEY_CTRL,true,true,KEY_LOCATION_LEFT)
	key(KEY_CTRL,false,false,KEY_LOCATION_LEFT)
	await frames()
	check(not stage.floor_state.opened.has(id),"Old primary Ctrl no longer picks up after primary remap")
	tap(KEY_H)
	await frames()
	check(stage.floor_state.opened.has(id),"Remapped primary H still uses the original transactional tap pickup")
	stage.player=stage.plan.entry
	tap(KEY_Q)
	await frames()
	check(demo._in_floor() and demo.stage==stage,"Q never triggers a stair or leaves current floor when no loot is present")
	Bindings.load_saved(original)
	tuning.values.bindings=Bindings.bindings().duplicate(true)
	tuning.path=real_settings_path
	print("Controls audit failures ",failures," (",checks," checks)")
	quit(failures)
