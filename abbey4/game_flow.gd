extends Node
const Bindings=preload("res://input_bindings.gd")

const DUNGEON_PATH:="res://abbey.tscn"
const Settings = preload("res://tuning.gd")
const Inventory = preload("res://equipment_data.gd")
const EXPEDITION_PATH:="res://expedition/expedition.gd"

var inventory := Inventory.new()
var tuning := Settings.new()
# The title must not load the Wardrobe/attack geometry graph or create
# a hidden inventory panel. Explicit access still returns the same live
# Equipment node for gameplay, tools and subsequent opens.
var _equipment:CanvasLayer
var equipment:CanvasLayer:
	get:
		if not is_instance_valid(_equipment):
			_equipment=load("res://equipment.gd").new()
			_equipment.hide()
			_equipment.closed.connect(_resume)
			add_child(_equipment)
			if is_instance_valid(screen_display):move_child(_equipment,screen_display.get_index())
			if is_instance_valid(_soundscape):_equipment.visibility_changed.connect(_soundscape._bag)
		return _equipment
var _soundscape:Node

func equipment_visible()->bool:
	return is_instance_valid(_equipment) and _equipment.visible
var screen_display := preload("res://screen_display.gd").new()
var active: Node
var destination := ""
var shared_weather: SubViewport
# Only the title Play action gets this read-only shell. Direct internal
# developer launches retain their established synchronous expedition API.
var play_slots:CanvasLayer

func _ready() -> void:
	_soundscape=preload("res://soundscape.gd").new()
	add_child(_soundscape)
	tuning.resume_requested.connect(_resume)
	tuning.launch_requested.connect(_queue_launch)
	tuning.navigate.connect(_queue_teleport)
	tuning.settings_closed.connect(_return_to_expedition_pause)
	add_child(tuning)
	add_child(screen_display)
	tuning.show_startup()
	if OS.has_environment("KNIGHTGAME_STARTUP_TRACE"):_record_first_menu.call_deferred()
	# Keep the initial menu limited to the menu renderer. The enormous
	# dungeon shaders and invariant weather page are only needed after a
	# real dungeon request, not while choosing Play, Codex or Settings.

# Only the wrapper opts into a local diagnostic. The real first frame
# gives the visible endpoint instead of mistaking process spawn for launch.
func _record_first_menu()->void:
	var path:=OS.get_environment("KNIGHTGAME_STARTUP_TRACE")
	if path.is_empty():return
	await get_tree().process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
	var output:=FileAccess.open(path,FileAccess.READ_WRITE)
	if output==null:return
	output.seek_end()
	output.store_line("%sZ unix_ms=%d engine_ms=%d game_menu_ready renderer=%s"%[Time.get_datetime_string_from_system(true),roundi(Time.get_unix_time_from_system()*1000.),Time.get_ticks_msec(),DisplayServer.get_name()])
	output.close()

func weather_texture_page() -> SubViewport:
	if not is_instance_valid(shared_weather):
		shared_weather=load("res://painting.gd").make_weather_page(self)
	return shared_weather

func prepare_dungeon_rendering()->void:
	if is_instance_valid(shared_weather):return
	# Render the unchanged shared weather texture during the ordinary floor
	# preparation panel. The actual floor compiles its own lighting/ink
	# materials; do not compile additional dummy shader variants at launch.
	weather_texture_page()
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw

func _queue_launch(target: String) -> void:
	if target=="expedition" and destination.is_empty() and not is_instance_valid(active):
		_open_play_slots.call_deferred()
	else:open_destination.call_deferred(target)

func _open_play_slots()->void:
	if is_instance_valid(play_slots) or is_instance_valid(active) or not destination.is_empty():return
	tuning.hide()
	play_slots=load("res://expedition/play_slots.gd").new()
	play_slots.store.directory=tuning.codex_store.directory
	play_slots.menu_requested.connect(func():open_destination.call_deferred(""))
	play_slots.slot_requested.connect(_launch_selected_slot.bind(play_slots))
	add_child(play_slots)

func _close_play_slots()->void:
	if not is_instance_valid(play_slots):return
	var shell:=play_slots
	play_slots=null
	shell.close()
	remove_child(shell)
	shell.queue_free()

func _launch_selected_slot(action:String,slot:int,shell:CanvasLayer)->void:
	if shell!=play_slots or shell.closed or not shell.submitted or shell.expedition_script==null:return
	var expedition=shell.expedition_script.new()
	expedition.store=shell.store
	expedition.initial_slot_action=action
	expedition.selected_slot=slot
	expedition.tuning=tuning
	expedition.exit_requested.connect(_queue_launch.bind(""))
	_close_play_slots()
	destination="expedition"
	active=expedition
	_soundscape.prepare_gameplay_audio()
	add_child(expedition)


func _queue_teleport(target: String) -> void:
	if destination == "expedition":
		active.teleport.call_deferred(target)

func open_destination(target: String, duel := false, endless := false) -> void:
	if target not in ["", "dungeon", "expedition"]:
		return
	if destination == "expedition" and is_instance_valid(active) and not active.checkpoint():
		return
	_close_play_slots()
	if target == "dungeon" and destination != "dungeon":
		inventory = Inventory.new()
	tuning.game = null
	tuning.show_teleports(false)
	tuning.hide()
	if is_instance_valid(_equipment):_equipment.hide()
	if is_instance_valid(active):
		remove_child(active)
		active.queue_free()
		active = null
	destination = target
	if not target.is_empty():_soundscape.prepare_gameplay_audio()
	match target:
		"":
			tuning.show_startup()
		"dungeon":
			var dungeon = load(DUNGEON_PATH).instantiate()
			dungeon.flow = self
			dungeon.external_display = true
			dungeon.inventory = inventory
			dungeon.limitless = endless
			active = dungeon
			tuning.game = dungeon
			add_child(dungeon)
			if duel:
				dungeon.painting._start_duel()
		"expedition":
			var expedition = load(EXPEDITION_PATH).new()
			expedition.tuning = tuning
			expedition.exit_requested.connect(_queue_launch.bind(""))
			active = expedition
			add_child(active)

func restart_dungeon(duel := false) -> void:
	open_destination.call_deferred("dungeon", duel, not duel and active.limitless)

func _return_to_expedition_pause() -> void:
	if destination == "expedition":
		active._show_pause()

func _resume() -> void:
	tuning.hide()
	if destination == "expedition":
		active.resume_stage()
	elif destination == "dungeon":
		active.resume_game()

func _input(event: InputEvent) -> void:
	if tuning.visible and not tuning.binding_action.is_empty(): return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT] and (tuning.visible or equipment_visible()): return
	if not event.is_pressed() or event.is_echo():
		return
	var action:=Bindings.action_for(event,["debug","pause","inventory","fullscreen"])
	if is_instance_valid(play_slots) and (action=="pause" or (event is InputEventKey and Bindings.token(event)==[KEY_ESCAPE,0])):
		play_slots.escape()
		get_viewport().set_input_as_handled()
		return
	# The camp's transient EQ selector is not the global equipment instance.
	# Keep physical Escape as an unambiguous menu-back even with remapped pause.
	var camp_open:bool=destination=="expedition" and is_instance_valid(active) and is_instance_valid(active.surface_camp)
	var editor_open:bool=destination=="expedition" and is_instance_valid(active) and is_instance_valid(active.settlement_editor)
	if editor_open:
		# Escape always dismisses editor state, even with remapped pause.
		if event is InputEventKey and Bindings.token(event)==[KEY_ESCAPE,0]:
			active.escape()
			get_viewport().set_input_as_handled()
			return
		if action!="fullscreen":return
	if event is InputEventKey and Bindings.token(event)==[KEY_ESCAPE,0] and (tuning.visible or equipment_visible() or camp_open): action="pause"
	match action:
		"debug":
			if destination == "expedition" and not tuning.visible:
				active.toggle_readouts()
				get_viewport().set_input_as_handled()
		"pause":
			get_viewport().set_input_as_handled()
			if equipment_visible():
				equipment.close()
			elif tuning.visible:
				tuning.escape()
			elif destination == "expedition":
				active.escape()
			elif destination == "dungeon":
				active.pause_game()
				tuning.show_pause()
		"fullscreen":
			var full:=DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
			get_viewport().set_input_as_handled()
		"inventory":
			if tuning.visible:
				return
			if camp_open:
				# Inventory toggle closes only the camp-local EQ, just as it
				# closes ordinary Equipment. Never open a second EQ over camp.
				if active.surface_camp.has_inventory_picker():active.surface_camp.dismiss_overlay()
				get_viewport().set_input_as_handled()
				return
			if equipment_visible():
				equipment.close()
			elif destination == "dungeon":
				active.pause_game()
				equipment.open(inventory)
			elif destination == "expedition" and active.equipment_allowed():
				active.pause_stage()
				equipment.open(active.inventory, false, active.supplies(), {"refill":active.refill_lantern,"lantern_toggle":active.toggle_lantern,"censer_change":active.change_censer,"cloak_change":active.change_cloak,"potion":active.drink_potion,"ration":active.eat,"counts":active.supplies,"loadout_save":active.save_quick_loadout,"ground_drop":active.drop_inventory_item,"surface_discard":active.discard_surface_inventory_item},bool(active.run.get("horse_owned",false)))
			else:
				return
			get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if is_instance_valid(tuning.studio_test):
		screen_display.present(false,tuning.values,false)
		return
	var floor_scene: Node
	if destination == "dungeon":
		floor_scene = active
	elif destination == "expedition" and active._in_floor():
		floor_scene = active.stage
	var crt: bool = not is_instance_valid(floor_scene) or floor_scene.crt
	var menu:=not is_instance_valid(floor_scene) or tuning.visible or equipment_visible() or bool(floor_scene.paused)
	screen_display.present(crt,tuning.values,menu)

func _notification(what: int) -> void:
	if is_instance_valid(play_slots) and what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_FOCUS_IN]:
		play_slots.focus_changed(what==NOTIFICATION_APPLICATION_FOCUS_IN)
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(active):
		# Never toggle an open modal or resume on focus regain. Embedded
		# dropdowns retain their own ordinary focus behavior.
		if not tuning.visible and not equipment_visible():
			if destination=="expedition":
				active.pause_on_focus_loss()
			elif destination=="dungeon" and not active.paused and active.phase not in [active.Phase.WON,active.Phase.DEAD]:
				active.pause_game()
				tuning.show_pause()
		# A tab-out may suspend rendering immediately; freeze ambience now,
		# without waiting for the next game-loop frame.
		if is_instance_valid(_soundscape):_soundscape._update_ambient_pause(self)
	if what == NOTIFICATION_WM_CLOSE_REQUEST and destination == "expedition" and is_instance_valid(active):
		active.checkpoint()
