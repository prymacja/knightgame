extends Node

const Dungeon = preload("res://abbey.tscn")
const Settings = preload("res://tuning.gd")
const Inventory = preload("res://equipment_data.gd")
const EquipmentView = preload("res://equipment.gd")
const Creator = preload("res://character_creator.gd")
const Expedition = preload("res://expedition/expedition.gd")
const TravelView = preload("res://travel_view.gd")

var inventory := Inventory.new()
var tuning := Settings.new()
var equipment := EquipmentView.new()
var active: Node
var destination := ""
var character_profile: Dictionary = {}

func _ready() -> void:
	tuning.resume_requested.connect(_resume)
	tuning.navigate.connect(_queue_navigation)
	add_child(tuning)
	equipment.closed.connect(_resume)
	add_child(equipment)
	equipment.hide()
	tuning.show_startup()

func _queue_navigation(target: String) -> void:
	open_destination.call_deferred(target)

func open_destination(target: String, duel := false, endless := false) -> void:
	if target not in ["", "dungeon", "creator", "world", "town", "shop", "expedition"]:
		return
	if destination == "expedition" and is_instance_valid(active) and not active.checkpoint():
		return
	tuning.game = null
	tuning.hide()
	equipment.hide()
	if is_instance_valid(active):
		remove_child(active)
		active.queue_free()
		active = null
	destination = target
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	match target:
		"":
			tuning.show_startup()
			return
		"dungeon":
			var dungeon = Dungeon.instantiate()
			dungeon.flow = self
			dungeon.inventory = inventory
			dungeon.limitless = endless
			active = dungeon
			tuning.game = dungeon
			add_child(dungeon)
			if duel:
				dungeon.painting._start_duel()
			return
		"expedition":
			var expedition := Expedition.new()
			expedition.tuning = tuning
			expedition.selected_profile = character_profile.duplicate(true)
			expedition.exit_requested.connect(_queue_navigation.bind(""))
			active = expedition
		"creator":
			var creator := Creator.new()
			creator.profile = character_profile.duplicate(true)
			creator.back_requested.connect(_queue_navigation.bind(""))
			creator.character_confirmed.connect(func(profile: Dictionary):
				character_profile = profile.duplicate(true)
			)
			active = creator
		_:
			var travel := TravelView.new()
			travel.configure(target, inventory)
			travel.navigate.connect(_queue_navigation)
			active = travel
	add_child(active)

func restart_dungeon(duel := false) -> void:
	open_destination.call_deferred("dungeon", duel, not duel and active.limitless)

func _resume() -> void:
	tuning.hide()
	if not is_instance_valid(active):
		return
	if destination == "expedition":
		active.resume_stage()
	elif destination == "dungeon":
		active.resume_game()
	else:
		active.process_mode = Node.PROCESS_MODE_INHERIT

func _suspend() -> void:
	if destination == "expedition":
		active._pause_stage()
	elif destination == "dungeon":
		active.pause_game()
	else:
		active.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode
	if key == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if equipment.visible:
			equipment.close()
		elif tuning.visible:
			tuning.escape()
		elif destination == "expedition":
			active.escape()
		elif is_instance_valid(active):
			if active.has_method("dismiss_prompt") and active.dismiss_prompt():
				return
			_suspend()
			tuning.show_pause()
	elif key == KEY_E and destination in ["dungeon", "world", "town", "shop"] and not tuning.visible:
		get_viewport().set_input_as_handled()
		if equipment.visible:
			equipment.close()
		else:
			_suspend()
			equipment.open(inventory)

	elif key == KEY_E and destination == "expedition" and not tuning.visible:
		get_viewport().set_input_as_handled()
		if equipment.visible:
			equipment.close()
		elif active.equipment_allowed():
			_suspend()
			equipment.open(active.inventory)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and destination == "expedition" and is_instance_valid(active):
		active.checkpoint()
