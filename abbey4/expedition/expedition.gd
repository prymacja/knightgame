extends Node
const Bindings=preload("res://input_bindings.gd")

signal exit_requested

const Layout = preload("res://expedition/layout.gd")
const ChestKeys=preload("res://expedition/chest_keys.gd")
const WildlifePool = preload("res://expedition/wildlife_pool.gd")
const PlanCache = preload("res://expedition/floor_plan_cache.gd")
const Store = preload("res://expedition/run_store.gd")
const SlotPanel=preload("res://expedition/slot_panel.gd")
const TownShops=preload("res://expedition/town_shop_catalog.gd")
const CampRules=preload("res://expedition/camp_rules.gd")
const Roster=preload("res://expedition/follower_roster.gd")
const FLOOR_SCENE_PATH:="res://expedition/floor.tscn"
var floor_scene:PackedScene
const EncounterPreparation=preload("res://expedition/wilderness_preparation.gd")
const EncounterBounds=preload("res://expedition/wilderness_bounds.gd")
var encounter_preparation:=EncounterPreparation.new()
var pending_encounter_choice:Variant=null
var encounter_preview:Dictionary={}
var encounter_preview_extent:=Rect2()
var encounter_idle_preview:Dictionary={}
var encounter_idle_since:=0
const ENCOUNTER_IDLE_PREPARE_MSEC:=250
# Headless direct-input suites retain their deterministic immediate API,
# while the dedicated audit exercises the real queued picker in headless.
var force_async_encounter_picker:=false
const Travel = preload("res://travel_view.gd")
const World = preload("res://world_view.gd")
const Village = preload("res://village_view.gd")
const MenuTheme=preload("res://menu_theme.gd")
const Calendar = preload("res://expedition/run_calendar.gd")
const DayNightDial=preload("res://expedition/day_night_dial.gd")
const BurnStatus=preload("res://burn_status.gd")
const PoisonStatus=preload("res://poison_status.gd")
const DiseaseStatus=preload("res://disease_status.gd")
const Creator = preload("res://character_creator.gd")
const Inventory = preload("res://equipment_data.gd")
const HealthRecovery = preload("res://health_recovery.gd")
const HorseDrive=preload("res://horse_drive.gd")
const HorseArt=preload("res://horse_art.gd")
const PARCHMENT := Color("ded3bb")
const STARTER := {"name": "John", "cognomen": "The Brave"}
# Temporary testing escape hatch; disable this to restore immediate
# permanent death and the original Codex/slot behavior.
const TEMPORARY_REVIVE_ENABLED:=true
const STAMINA_RESTED_HOURS:=14.

var store := Store.new()
var inventory := Inventory.new()
var tuning
var run: Dictionary = {}
var selected_profile: Dictionary
var selected_slot := 1
# Only an explicitly chosen title slot skips the now-redundant list build.
var initial_slot_action:=""
var seed_text := ""
var stage: Node
var map_editor: World
# Loaded only when Navigation opens it, never during title or expedition startup.
const SETTLEMENT_EDITOR_PATH:="res://settlement_editor.gd"
var settlement_editor:Control
var settlement_editor_mode:=""
var ui := CanvasLayer.new()
var dialog: CenterContainer
var content: VBoxContainer
var face := MenuTheme.FONT
var hud: Label
var date_hud: Label
var floor_hud: Label
var day_night_dial:Control
var surface_camp:Node
var field_camp_script:Script
var hire_preview_script:Script
var dialog_rest_fade:ColorRect
var dialog_rest_tween:Tween
var dialog_rest_buttons:Dictionary={}
var camp_after_exit:=Callable()
var hint: Label
var notice: Label
var notice_time := 0.
var status := "":
	set(value):
		status = value
		notice_time = 4. if not value.is_empty() else 0.
var surface_service := ""
var armorer_buttons:Dictionary={}
var armorer_gold_label:Label
var hire_offers:Array[Dictionary]=[]
var dog_hire_offer:Dictionary={}
var show_readouts := false
var error_label: Label
var suspended := false
var death_choice_active:=false
var death_finalized:=false
var death_revive_button:Button
var death_exit_button:Button
# Arm the standalone left Ctrl tap on press and act on release. Other
# keyboard commands while it is held cancel the interaction.
var interaction_ctrl_stage: Node
var save_elapsed := 0.
var hud_elapsed := 0.
var plan_cache := PlanCache.new()
var room_assets:=preload("res://expedition/floor_room_assets.gd").new()
var loading_floor := false
var surface_recovery := HealthRecovery.new()
var surface_recovery_run := ""

func _ready() -> void:

	ui.layer = 3
	add_child(ui)
	hud = Label.new()
	_style_label(hud)
	hud.position = Vector2(26, 96)
	hud.add_theme_color_override("font_shadow_color", Color.BLACK)
	hud.add_theme_constant_override("shadow_offset_x", 2)
	hud.add_theme_constant_override("shadow_offset_y", 2)
	ui.add_child(hud)
	date_hud=Label.new()
	_style_label(date_hud)
	date_hud.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	date_hud.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	date_hud.add_theme_font_size_override("font_size",20)
	date_hud.add_theme_color_override("font_shadow_color",Color.BLACK)
	date_hud.add_theme_constant_override("shadow_offset_y",2)
	date_hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.add_child(date_hud)
	date_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	date_hud.offset_left=-442.
	date_hud.offset_right=-112.
	date_hud.offset_top=12.
	date_hud.offset_bottom=88.
	date_hud.hide()
	floor_hud=Label.new()
	_style_label(floor_hud)
	floor_hud.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	floor_hud.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	floor_hud.add_theme_font_size_override("font_size",17)
	floor_hud.add_theme_color_override("font_shadow_color",Color.BLACK)
	floor_hud.add_theme_constant_override("shadow_offset_y",2)
	floor_hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.add_child(floor_hud)
	floor_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	floor_hud.offset_left=-350.
	floor_hud.offset_right=-40.
	floor_hud.offset_top=74.
	floor_hud.offset_bottom=106.
	floor_hud.hide()
	day_night_dial=DayNightDial.new()
	ui.add_child(day_night_dial)
	day_night_dial.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	day_night_dial.offset_left=-100.
	day_night_dial.offset_right=-20.
	day_night_dial.offset_top=10.
	day_night_dial.offset_bottom=90.
	day_night_dial.hide()
	hint = Label.new()
	_style_label(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -64
	hint.offset_bottom = -18
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_shadow_color", Color.BLACK)
	hint.add_theme_constant_override("shadow_offset_y", 2)
	ui.add_child(hint)
	notice = Label.new()
	_style_label(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	notice.offset_top = 114
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_color_override("font_shadow_color", Color.BLACK)
	notice.add_theme_constant_override("shadow_offset_y", 2)
	ui.add_child(notice)
	var initial:=initial_slot_action
	initial_slot_action=""
	if not initial.is_empty():_show_slots(false)
	match initial:
		"new":_choose_knight(selected_slot)
		"resume":_resume_slot(selected_slot,true)
		_:_show_slots()

func _show_slots(show_menu:=true) -> void:
	suspended = false
	status = ""
	_clear_stage()
	run = {}
	Roster.release_offers(hire_offers)
	hire_offers.clear()
	dog_hire_offer.clear()
	plan_cache.clear()
	hud.hide()
	date_hud.hide()
	floor_hud.hide()
	day_night_dial.hide()
	hint.hide()
	notice.hide()
	if not show_menu:return
	_panel("Play")
	SlotPanel.rows(content,store,_choose_knight,func(slot:int):_resume_slot(slot,true),func():exit_requested.emit())

func _choose_knight(slot: int) -> void:
	selected_slot = slot
	_hide_panel()
	var creator := Creator.new()
	creator.profile = selected_profile.duplicate(true)
	creator.expedition_setup = true
	creator.seed_override = seed_text
	creator.back_requested.connect(_show_slots.call_deferred)
	creator.character_confirmed.connect(func(profile: Dictionary):
		selected_profile = profile.duplicate(true)
		seed_text = creator.seed_override
		_start_run.call_deferred()
	)
	stage = creator
	add_child(creator)

func _start_run() -> void:
	var requested := seed_text.strip_edges()
	var number := requested.to_int()
	if not requested.is_empty() and (not requested.is_valid_int() or number < -2147483648 or number > 2147483647):
		_message("Enter a whole number between −2147483648 and 2147483647.")
		return
	var seed_value := (randi() & 0x7fffffff) if requested.is_empty() else number
	inventory = Inventory.new()
	run = store.new_run(selected_slot, seed_value, selected_profile if not selected_profile.is_empty() else STARTER)
	Store.restore_inventory(inventory, run.inventory)
	Creator.apply_features(inventory.appearance,run.profile.get("appearance",{}))
	_sync_crest()
	if not checkpoint():
		run = {}
		return
	plan_cache.reset(seed_value,_progression_mask(),_legacy_coffin_mask(),_nine_floor_mask(),_recovered_enemy_mask(),_irregular_mask(),_open_cells_mask(),_bandit_mask(),_enemy_tier_mask(),_exit_room_mask(),_floor_seed_overrides(),_cardinal_gate_mask(),_safe_entry_mask())
	plan_cache.request(0)
	_open_surface("town")

func _resume_slot(slot: int, background := false) -> void:
	var saved := store.load_slot(slot)
	if saved.is_empty() or not store.supported(saved):
		_show_slots()
		_message("This expedition could not be resumed.")
		return
	run = saved
	plan_cache.reset(run.seed,_progression_mask(),_legacy_coffin_mask(),_nine_floor_mask(),_recovered_enemy_mask(),_irregular_mask(),_open_cells_mask(),_bandit_mask(),_enemy_tier_mask(),_exit_room_mask(),_floor_seed_overrides(),_cardinal_gate_mask(),_safe_entry_mask())
	inventory = Inventory.new()
	Store.restore_inventory(inventory, run.inventory)
	_sync_crest()
	var old_torches:=maxi(0,int(run.get("torch",0))-int(inventory.owns("torch")))
	for i in old_torches: inventory.add_to_backpack("torch")
	run.erase("torch")
	run.get_or_add("potion",0)
	for record:Dictionary in run.get_or_add("followers",[]):
		Roster.restore_crest(record)
		Roster.restore_clergy_hair(record)
	run.get_or_add("follower_serial",0)
	run.get_or_add("encounter_serial",0)
	_restore_location(background)

func _sync_crest() -> void:
	# The edited or rolled heraldic project is the persistent identity source.
	inventory.appearance.crest = preload("res://heraldry.gd").profile_id(run.profile)

func _restore_location(background := false) -> void:
	if run.location=="encounter":
		var encounter:Dictionary=run.get("encounter",{})
		if not encounter.is_empty() and encounter.get("state") is Dictionary:
			_enter_wilderness(encounter,"resume")
		else:_open_surface("world",run.get("map_position",Vector2.INF))
	elif run.location == "floor":
		if background: _request_floor(run.depth,"resume")
		else: _enter_floor(run.depth, "resume")
	else:
		var saved: Vector2 = run.get("map_position", Vector2.INF)
		if run.location == "world" and run.get("world_version", 0) < 4:
			# The retired strip map only had a town and a monastery.
			_open_surface("world", Vector2.INF, saved.is_finite() and saved.x > 1008)
		else:
			_open_surface(run.location, saved,false,true)

func teleport(target: String) -> void:
	# Navigation is an explicit admin teleport, not the ordinary cleared
	# encounter exit. Persist the current state before changing locations.
	if is_instance_valid(surface_camp) or is_instance_valid(settlement_editor) or loading_floor or run.is_empty() or run.hp<=0 or (_in_floor() and stage.hp<=0):return
	var valid:=target in ["map_editor","settlement_editor:town","settlement_editor:village","creator","world","town","village:"+Village.LEPER_TEST_ID] or TownShops.LABELS.has(target)
	if target.begins_with("floor:"):
		var requested:=target.trim_prefix("floor:").to_int()-1
		valid=requested>=0 and requested<Layout.FLOOR_COUNT
	if not valid or not checkpoint():return
	var encounter_return:Dictionary=run.get("encounter",{}).duplicate(true) if _in_encounter() else {}
	tuning.hide()
	if target.begins_with("settlement_editor:"):
		_open_settlement_editor(target.trim_prefix("settlement_editor:"))
		return
	if target == "map_editor":
		pause_stage()
		_hide_panel()
		map_editor = World.new()
		map_editor.editing = true
		map_editor.player = Vector2.INF
		if stage is World:
			map_editor.region = stage.region
			map_editor.player = stage.player
		elif not encounter_return.is_empty():map_editor.player=encounter_return.get("return_position",Vector2.INF)
		map_editor.finished.connect(_close_map_editor)
		ui.add_child(map_editor)
		return
	if target=="village:"+Village.LEPER_TEST_ID:
		var site:=World.village_site(Village.LEPER_TEST_ID)
		if not site.is_empty():
			run.village_id=site.id
			# An explicit admin jump returns to the real world POI, rather
			# than a stale arrival from another village.
			run.village_world_return=site.position
			_open_surface("village",Village.entry_position(site.id))
		return
	if target.begins_with("floor:"):
		var floor_index := target.trim_prefix("floor:").to_int() - 1
		if floor_index >= 0 and floor_index < Layout.FLOOR_COUNT:
			var arrival := "resume" if run.floors.get(floor_index, {}).has("position") else "entry"
			_request_floor(floor_index, arrival)
		return
	match target:
		"creator":
			_edit_run_character()
		"world":
			_open_surface("world",encounter_return.get("return_position",Vector2.INF))
			if not encounter_return.is_empty() and stage is World:
				stage.zoom=clampi(int(encounter_return.get("return_zoom",1)),1,3)
				stage.facing=encounter_return.get("approach",Vector2.DOWN)
				stage._update_camera()
				checkpoint()
		"town":
			_open_surface("town", Travel.town_entry_position())
		_:
			if TownShops.LABELS.has(target):_open_town_service(target)

func _edit_run_character() -> void:
	pause_stage()
	_hide_panel()
	_clear_stage()
	var creator := Creator.new()
	creator.profile = run.profile.duplicate(true)
	creator.back_requested.connect(_restore_location.call_deferred)
	creator.character_confirmed.connect(func(profile: Dictionary):
		Creator.apply_features(inventory.appearance,profile.get("appearance",{}),run.profile.get("appearance",{}))
		run.profile = profile.duplicate(true)
		_sync_crest()
		_restore_location.call_deferred()
	)
	stage = creator
	add_child(creator)

func _identity(profile: Dictionary) -> String:
	return ("%s %s" % [profile.get("name", ""), profile.get("cognomen", "")]).strip_edges()

var mercy_foe:Variant=null

func _show_mercy(foe)->void:
	if not _in_floor() or stage.is_wilderness() or foe.hp<=0. or foe.mode!="beg" or suspended or is_instance_valid(dialog):return
	stage._process(0.) # publish the new kneeling pose before freezing presentation
	stage.painting.queue_redraw()
	pause_stage()
	_panel("He begs for mercy")
	mercy_foe=foe
	_button("Spare",_choose_mercy.bind(true))
	_button("Kill",_choose_mercy.bind(false))
	checkpoint()

func _choose_mercy(spare:bool)->void:
	if mercy_foe==null or not _in_floor() or mercy_foe.mode!="beg" or mercy_foe.hp<=0.:return
	var foe=mercy_foe
	stage.choose_mercy(foe,spare)
	if not checkpoint():
		# Do not leave an unsaved decision or consume the mercy roll.
		foe.mode="beg"
		foe.flight_state="panic"
		foe.flight_cornered=true
		return
	mercy_foe=null
	resume_stage()

func _clear_stage() -> void:
	if not encounter_idle_preview.is_empty():
		encounter_preparation.cancel_ground()
		encounter_idle_preview.clear()
	mercy_foe=null
	if is_instance_valid(settlement_editor):
		settlement_editor.hide()
		settlement_editor.queue_free()
		settlement_editor=null
		settlement_editor_mode=""
	death_choice_active=false
	death_finalized=false
	_cancel_dialog_rest()
	camp_after_exit=Callable()
	if is_instance_valid(surface_camp):
		surface_camp.hide()
		surface_camp.queue_free()
		surface_camp=null
	if is_instance_valid(date_hud): date_hud.hide()
	if is_instance_valid(floor_hud): floor_hud.hide()
	if is_instance_valid(day_night_dial):day_night_dial.hide()
	if is_instance_valid(stage):
		# Direct floor entry and surface travel may bypass the stair UI.
		# Snapshot only if this floor still belongs to the active run and
		# inventory; loading another slot must never overwrite that save.
		var current_state:Dictionary=run.get("encounter",{}).get("state",{}) if _in_encounter() else run.get("floors",{}).get(stage.depth,{}) if _in_floor() else {}
		if _in_floor() and stage.inventory==inventory and is_same(current_state,stage.floor_state):
			stage.retire_cornered_on_departure()
			_update_floor_status()
			stage.snapshot()
		remove_child(stage)
		stage.queue_free()
		stage = null

func _open_surface(location: String, position := Vector2.INF, from_monastery := false, restore_parked:=false) -> void:
	# Migrate old standalone Armorer saves and admin jumps to the same
	# in-town modal used by the Provisioner. Normal entry keeps this town.
	if TownShops.LABELS.has(location):
		_open_town_service(location)
		return
	var leaving_encounter:=_in_encounter()
	suspended = false
	status = ""
	_hide_panel()
	_clear_stage()
	# Leaving a combat scene for peaceful, time-abstracted travel gives
	# any fleeting flames time to extinguish. A combat checkpoint or
	# direct floor-to-floor transition instead preserves the two timers.
	run.erase("burn_remaining")
	run.erase("burn_tick")
	run.erase("poison_remaining")
	run.erase("poison_tick")
	if leaving_encounter:run.erase("encounter")
	var travel: Travel
	if location=="world": travel=World.new()
	elif location=="village":
		travel=Village.new()
		travel.village_id=String(run.get("village_id",""))
		travel.village_label=World.village_label(travel.village_id)
	else: travel=Travel.new()
	travel.world_clock = func(): return float(run.get("minutes",720.))
	travel.diseased=DiseaseStatus.restored(run.get("diseased",false))
	travel.disease_contracted.connect(_contract_surface_disease)
	# Resolve actual movement before the run clock reads is_walking.
	travel.process_priority=-1
	if travel is World:
		travel.from_monastery = from_monastery
		travel.player = position
		travel.camp_requested.connect(_queue_surface_camp)
		run.world_version = 4
	travel.expedition_mode = true
	travel.show_instructions = show_readouts
	travel.configure(location, inventory,run.get("followers",[]))
	travel.set_horse_owned(bool(run.get("horse_owned",false)),run.get("horse_coat","brown"))
	Roster.release_offers(hire_offers)
	hire_offers.clear()
	dog_hire_offer.clear()
	if location in ["town","village"] and not (travel is Village and travel.is_leper_testing()):
		var roll:=RandomNumberGenerator.new()
		roll.randomize()
		var offer_seed:=roll.randi()
		hire_offers=Roster.make_offers(offer_seed,location=="town",true)
		dog_hire_offer=Roster.dog_offer(offer_seed)
		travel.settlement_offers=hire_offers.duplicate(true)
	if position != Vector2.INF:
		travel.player = position
	var old_local:=restore_parked and int(run.get("settlement_layout_version",0))<Travel.SettlementLayout.VERSION
	if location in ["town","village"]:
		travel.prepare_settlement(position,old_local,restore_parked and run.get("settlement_mount") is Dictionary and run.settlement_mount.get("location")==location and (location!="village" or run.get("village_id","")==run.settlement_mount.get("village_id","")))
	# Old saves default to automatic mounting. Only a genuine resume of
	# the same local map restores its parked horse; fresh map transitions
	# collect the owned horse for overland travel as before.
	var mount_value:Variant=run.get("settlement_mount",{}) if restore_parked else {}
	var saved_mount:Dictionary=mount_value if mount_value is Dictionary else {}
	if location==saved_mount.get("location") and (location!="village" or run.get("village_id","")==saved_mount.get("village_id","")):
		if old_local and travel.layout_version()>0 and saved_mount.get("position") is Vector2:
			saved_mount=saved_mount.duplicate(true)
			saved_mount.position=travel.migrate_settlement_position(saved_mount.position)
		travel.restore_parked_mount(saved_mount)
	else:run.erase("settlement_mount")
	travel.navigate.connect(_queue_travel)
	stage = travel
	run.location = location
	add_child(travel)
	_update_hud()
	checkpoint()

# Only first physical contact changes the run. The ordinary checkpoint
# is deferred until the accepted movement step has updated map position.
func _contract_surface_disease()->void:
	if run.is_empty() or run.hp<=0 or DiseaseStatus.restored(run.get("diseased",false)):return
	run.diseased=true
	checkpoint.call_deferred()

func _queue_travel(target: String) -> void:
	_travel.call_deferred(target,true)

func _travel(target: String, background := false) -> void:
	if stage is Travel:stage.clear_pending_entry()
	if target.begins_with("village:"):
		if not stage is World or stage.editing: return
		for site:Dictionary in stage.landmarks:
			if site.destination==target and stage.player.distance_to(site.position)<stage.INTERACTION_RADIUS:
				if not checkpoint(): return
				# Store the real arrival point instead of replacing it with a
				# village centre. Local and world positions belong to different
				# coordinate spaces and survive a checkpoint independently.
				run.village_id=site.id
				run.village_world_return=stage.player
				_open_surface("village",Village.entry_position(site.id))
				return
		return
	match target:
		"dungeon":
			if background: _request_floor(0)
			else: _enter_floor(0)
		"town":
			_open_surface("town", Travel.town_entry_position())
		"world":
			var return_at:Vector2=run.get("village_world_return",Vector2.INF) if run.location=="village" else Vector2.INF
			_open_surface("world",return_at)
		_:
			if TownShops.LABELS.has(target):_show_town_service(target)

# Camp is a transient overlay, not a second map coordinate space. Keep the
# same World or Calm wilderness scene frozen beneath it so exiting and
# save/reopen cannot reposition the knight or replace the active inventory.
func _queue_surface_camp() -> void:
	_start_surface_camp.call_deferred()

func _new_field_camp()->Node:
	if field_camp_script==null:field_camp_script=load("res://surface_camp.gd")
	return field_camp_script.new()

func _start_surface_camp() -> void:
	if run.is_empty() or run.hp<=0 or suspended or loading_floor or is_instance_valid(surface_camp) or is_instance_valid(dialog): return
	if is_instance_valid(tuning) and tuning.visible:return
	if _in_encounter():
		if stage.hp<=0 or stage.paused or not stage.is_calm():return
	elif not stage is World or stage.editing or is_instance_valid(stage.prompt_layer):return
	if not checkpoint(): return
	pause_stage()
	var camp=_new_field_camp()
	# Seed the same field clearing from this location. This overlay has no
	# dungeon anchors and keeps the authoritative encounter record intact.
	var camp_seed:int=run.encounter.seed if _in_encounter() else (stage.floor_seed() if _in_floor() else run.seed)
	camp.configure(inventory,hash(Vector3i(camp_seed,roundi(stage.player.x),roundi(stage.player.y))),run.minutes,run.get("followers",[]))
	camp.dungeon_host=self
	camp.rest_requested.connect(_rest_surface_camp)
	camp.exited.connect(_exit_surface_camp)
	surface_camp=camp
	ui.add_child(camp)

func _start_dungeon_camp() -> void:
	if run.is_empty() or suspended or loading_floor or is_instance_valid(surface_camp) or not _in_floor() or _in_encounter(): return
	if stage.hp<=0 or not stage.camp_nearby() or not stage.floor_state.fire or not stage.is_calm(): return
	if not checkpoint(): return
	pause_stage()
	var camp=_new_field_camp()
	camp.configure_dungeon(self,stage,run.minutes)
	camp.rest_requested.connect(_rest_surface_camp)
	camp.exited.connect(_exit_surface_camp)
	camp.dungeon_action_requested.connect(_dungeon_camp_action)
	camp.dungeon_anchor_requested.connect(_dungeon_camp_anchor)
	surface_camp=camp
	ui.add_child(camp)
	_update_hud() # The close-up owns its centered calendar, not a second corner date.

# Camp actions use the same inventory and run clock as ordinary gameplay.
# Only the explicit blackout callback may advance time; immediate food use
# doesn't heal or consume time. Unsaved mutations roll back atomically.
func camp_action_commit(action:String,id:String="",recipe:Dictionary={}) -> bool:
	if not is_instance_valid(surface_camp) or not suspended or run.hp<=0:return false
	if action!="eat" and (not surface_camp.transitioning or surface_camp.fade.color.a<.999):return false
	var allowed:Array=CampRules.available(inventory,run,action)
	if action in ["eat","sharpen","cook"] and id not in allowed:return false
	if action=="craft" and recipe not in CampRules.recipes(inventory,run):return false
	if action not in ["pray","sharpen","eat","cook","craft"]:return false
	var before:Dictionary={"minutes":run.minutes,"last_meal":run.last_meal,"food":run.food,"fuel":run.fuel}
	var gear_before:=Store.export_inventory(inventory)
	match action:
		"eat":
			CampRules.consume(inventory,run,id)
			run.last_meal=run.minutes
		"sharpen":CampRules.repair(inventory,id)
		"cook":
			CampRules.consume(inventory,run,id)
			inventory.add_to_backpack("cooked_meat")
		"craft":
			for input_id:String in recipe.inputs:CampRules.consume(inventory,run,input_id)
			if Inventory.ITEMS.has(recipe.id):
				if not inventory.add_gear_copy(recipe.id):
					run.merge(before,true)
					Store.restore_inventory(inventory,gear_before)
					return false
			else:inventory.add_to_backpack(recipe.id)
	if action!="eat":run.minutes+=60.
	inventory.sync_provisions(supplies())
	inventory.sync_materials()
	if not checkpoint():
		run.merge(before,true)
		Store.restore_inventory(inventory,gear_before)
		inventory.sync_provisions(supplies())
		run.inventory=Store.export_inventory(inventory)
		return false
	inventory.changed.emit()
	surface_camp.minutes=float(run.minutes)
	if _in_floor():stage._update_roof_daylight()
	if stage is CanvasItem:stage.queue_redraw()
	status=""
	_update_hud()
	_cue({"pray":"bell","sharpen":"latch","cook":"simmer","craft":"buckle","eat":"paper"}[action])
	return true

func _dungeon_camp_action(action:String) -> void:
	# Legacy caller, retained for internal compatibility; the actual menu
	# routes to single-item/recipe selection and the transactional blackout.
	if is_instance_valid(surface_camp):surface_camp.request_action(action)

func _dungeon_camp_anchor(index:int) -> void:
	if not _in_floor() or not is_instance_valid(surface_camp) or surface_camp.transitioning: return
	if not stage.floor_state.anchor: return
	if index<0: camp_after_exit=_return_to_town
	elif index!=run.depth and run.floors.get(index,{}).get("anchor",false):
		camp_after_exit=_travel_to_anchor.bind(index)
	else: return
	surface_camp.request_exit()

# Resolve a healer's best available material once per assigned recipient,
# in assignment order, without consuming anything before successful sleep.
func _camp_heal_plan()->Dictionary:
	var result:Dictionary={}
	if not is_instance_valid(surface_camp):return result
	var valid_ids:Array=["player"]
	for record:Dictionary in Roster.living(run.get("followers",[])):
		if float(record.hp)<100.:valid_ids.append(record.id)
	var salve:=inventory.material_count("ointment")
	var bandages:=inventory.material_count("bandage")
	for id:String in surface_camp.validated_follow_actions().heal:
		if result.size()>=CampRules.follower_capacity(run,"heal"):break
		if id not in valid_ids or result.has(id):continue
		var material:="ointment" if salve>0 else ("bandage" if bandages>0 else "")
		if material=="ointment":salve-=1
		elif material=="bandage":bandages-=1
		result[id]={"material":material,"rate":1.6 if material=="ointment" else (1.35 if material=="bandage" else 1.15)}
	return result

func camp_sleep_plan()->Dictionary:
	var health:float=stage.hp if _in_floor() else run.hp
	var stamina:float=stage.stamina if _in_floor() else run.stamina
	var care:=_camp_heal_plan()
	var rate:float=care.get("player",{}).get("rate",1.)
	return CampRules.sleep_plan(float(run.minutes),health,stamina,float(run.last_rest),rate)

func _commit_follower_rest(wake:float)->void:
	var tasks:Dictionary=surface_camp.validated_follow_actions()
	var care:=_camp_heal_plan()
	var meal_count:=0
	for id:String in tasks.follower_cook:
		if meal_count>=CampRules.follower_capacity(run,"follower_cook"):break
		if id in ["food","raw_meat"] and CampRules.consume(inventory,run,id):meal_count+=1
	var party_size:=1+Roster.living(run.get("followers",[])).size()
	if meal_count>0: run.last_meal=wake
	var repaired:Array=[]
	for id:String in tasks.mend:
		if repaired.size()>=CampRules.follower_capacity(run,"mend"):break
		if id not in repaired and id in CampRules.available(inventory,run,"mend"):
			CampRules.repair(inventory,id)
			repaired.append(id)
	for id:String in care:
		var material:String=care[id].material
		if not material.is_empty():CampRules.consume(inventory,run,material)
		if id=="player":continue
		for record:Dictionary in Roster.living(run.get("followers",[])):
			if record.id==id:
				# Follower recovery has no separate simulation yet. Use a
				# conservative healing-rate stub limited to this overnight rest.
				record.hp=minf(100.,float(record.hp)+maxf(0.,wake-float(run.minutes))/60.*3.*float(care[id].rate))
	inventory.sync_provisions(supplies())
	inventory.sync_materials()
	# A single selected Music performance raises persistent party morale,
	# never affinity, and never modifies combat statistics yet.
	if bool(tasks.sing) and CampRules.follower_capacity(run,"sing")>0:
		run.morale=CampRules.music_morale(run)
	run.last_camp_effects={"meal":"Hearty meal" if meal_count>0 else "","meal_fraction":minf(1.,float(meal_count)/float(party_size)),"sing":bool(tasks.sing) and CampRules.follower_capacity(run,"sing")>0,"confess":bool(tasks.confess) and CampRules.follower_capacity(run,"confess")>0,"mended":repaired,"healed":care.keys()}

func _rest_surface_camp() -> void:
	# The private rest signal is sent once, only after the actual camp
	# fade has reached full black. A direct or repeated call is ignored.
	if not is_instance_valid(surface_camp) or not surface_camp.rest_is_black(): return
	var sleep:=camp_sleep_plan()
	if not sleep.allowed:
		surface_camp.show_error("You're not tired yet")
		surface_camp.finish_rest(false)
		return
	var before:Dictionary={"minutes":run.minutes,"last_rest":run.last_rest,"hp":run.hp,"stamina":run.stamina,"food":run.food,"last_meal":run.last_meal}
	var previous_effects=run.get("last_camp_effects",null)
	var had_morale:bool=run.has("morale")
	var prior_morale:Variant=run.get("morale",null)
	var gear_before:=Store.export_inventory(inventory)
	var follower_hp:Dictionary={}
	for record:Dictionary in run.get("followers",[]):follower_hp[record.id]=record.hp
	var burn_before:=_rest_burn_state()
	var floor_before:Dictionary={}
	if _in_floor(): floor_before={"hp":stage.hp,"stamina":stage.stamina,"stamina_cap":stage.stamina_cap}
	_commit_follower_rest(float(sleep.wake))
	_restore_sleep_at(float(sleep.wake))
	if not checkpoint():
		run.merge(before,true)
		if previous_effects==null:run.erase("last_camp_effects")
		else:run.last_camp_effects=previous_effects
		if had_morale:run.morale=prior_morale
		else:run.erase("morale")
		Store.restore_inventory(inventory,gear_before)
		inventory.sync_provisions(supplies())
		run.inventory=Store.export_inventory(inventory)
		for record:Dictionary in run.get("followers",[]):record.hp=follower_hp[record.id]
		if _in_floor():
			stage.hp=floor_before.hp
			stage.stamina=floor_before.stamina
			stage.stamina_cap=floor_before.stamina_cap
			stage._update_roof_daylight()
		_restore_rest_burn(burn_before)
		if is_instance_valid(stage) and stage is CanvasItem: stage.queue_redraw()
		status=""
		_update_hud()
		surface_camp.show_error("The expedition could not be saved. Try again.")
		surface_camp.finish_rest(false)
		return
	inventory.changed.emit()
	_finish_rest_burn_visuals()
	surface_camp.minutes=float(run.minutes)
	_update_hud()
	surface_camp.finish_rest(true)

func _exit_surface_camp() -> void:
	if not is_instance_valid(surface_camp): return
	surface_camp.hide()
	surface_camp.queue_free()
	surface_camp=null
	resume_stage()
	_update_hud()
	if camp_after_exit.is_valid():
		var action:=camp_after_exit
		camp_after_exit=Callable()
		action.call_deferred()

# A floor with a persisted record from earlier versions regenerates its
# exact original prop layout. New and as-yet unvisited floors use the new
# themes; the first visit permanently records that choice.
func _progression_mask() -> int:
	var mask:=0
	var floors:Dictionary=run.get("floors",{})
	for index in Layout.FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("progression",false):
			mask|=1<<index
	return mask

# Previously visited themed floors still use their original object IDs.
func _legacy_coffin_mask() -> int:
	var mask:=0
	var floors:Dictionary=run.get("floors",{})
	for index in Layout.FLOOR_COUNT:
		if floors.has(index) and floors[index].get("progression",false) and not floors[index].get("coffin_pool_v2",false):
			mask|=1<<index
	return mask

func _nine_floor_mask()->int:
	var mask:=0
	var floors:Dictionary=run.get("floors",{})
	for index in Layout.FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("nine_floor_v1",false): mask|=1<<index
	return mask

func _recovered_enemy_mask()->int:
	var mask:=0
	var floors:Dictionary=run.get("floors",{})
	for index in Layout.FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("recovered_enemy_pool_v1",false): mask|=1<<index
	return mask

func _irregular_mask()->int:
	var mask:=0
	var floors:Dictionary=run.get("floors",{})
	for index in Layout.FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("irregular_v1",false): mask|=1<<index
	return mask

# Previously visited irregular plans originally included gates. New/untouched
# floor states omit them without reinterpreting their stable prop IDs or saves.
func _open_cells_mask()->int:
	var mask:=0
	var floors:Dictionary=run.get("floors",{})
	for index in Layout.FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("open_cells_v1",false): mask|=1<<index
	return mask

# Existing visited floors keep their old enemy IDs and species. Only a
# never-generated upper floor uses the new human encounter stream.
func _bandit_mask()->int:
	var mask:=0
	var floors:Dictionary=run.get("floors",{})
	for index in range(3):
		if not floors.has(index) or floors[index].get("bandit_pool_v1",false):mask|=1<<index
	return mask

# A visited floor keeps its established roster and IDs. New procedural
# floors get the exact tier pool, independently of historical layout flags.
func _enemy_tier_mask()->int:
	var mask:=0
	var floors:Dictionary=run.get("floors",{})
	for index in Layout.PROCEDURAL_FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("enemy_tiers_v2",false):mask|=1<<index
	return mask

# Preserve previously visited plans and saved fixture/loot coordinates.
func _exit_room_mask()->int:
	var mask:=0
	var floors:Dictionary=run.get("floors",{})
	for index in Layout.PROCEDURAL_FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("exit_room_v1",false):mask|=1<<index
	return mask

# Cardinal stairs are a new geometry version, never retroactive.
func _cardinal_gate_mask()->int:
	var mask:=0
	var floors:Dictionary=run.get("floors",{})
	for index in Layout.PROCEDURAL_FLOOR_COUNT:
		if not floors.has(index) or (floors[index].get("exit_room_v1",false) and floors[index].get("cardinal_gates_v1",false)):mask|=1<<index
	return mask

# Only untouched and explicitly versioned procedural floors reserve the
# entrance chamber; never reinterpret an older saved encounter roster.
func _safe_entry_mask()->int:
	var mask:=0
	var floors:Dictionary=run.get("floors",{})
	for index in Layout.PROCEDURAL_FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("safe_entry_v1",false):mask|=1<<index
	return mask

# Regeneration has an independent per-floor seed, leaving the run-wide
# seed, other floor records, and historical layouts untouched.
func floor_seed(index:int)->int:
	return int(run.get("floors",{}).get(index,{}).get("layout_seed",run.seed))

func _floor_seed_overrides()->Dictionary:
	var overrides:Dictionary={}
	for index in run.get("floors",{}):
		var state:Dictionary=run.floors[index]
		if state.has("layout_seed"):overrides[index]=int(state.layout_seed)
	return overrides

func can_regenerate_floor()->bool:
	return not run.is_empty() and _in_floor() and not _in_encounter() and not loading_floor and stage.hp>0 and stage.depth<Layout.PROCEDURAL_FLOOR_COUNT

func regenerate_floor()->bool:
	if not can_regenerate_floor() or not checkpoint():return false
	var index:int=stage.depth
	var prior:Dictionary=run.floors[index]
	var old_seed:=floor_seed(index)
	# Build an independent valid candidate first. Never clear or snapshot
	# the live geometry into the replacement ledger on a failed generation.
	var rng:=RandomNumberGenerator.new()
	rng.randomize()
	var next_seed:=int(rng.randi()&0x7fffffff)
	while next_seed==old_seed or next_seed==run.seed:next_seed=int(rng.randi()&0x7fffffff)
	run.floors.erase(index)
	var fresh:=_state(index)
	fresh.layout_seed=next_seed
	plan_cache.reset(run.seed,_progression_mask(),_legacy_coffin_mask(),_nine_floor_mask(),_recovered_enemy_mask(),_irregular_mask(),_open_cells_mask(),_bandit_mask(),_enemy_tier_mask(),_exit_room_mask(),_floor_seed_overrides(),_cardinal_gate_mask(),_safe_entry_mask())
	var replacement:=plan_cache.obtain(index)
	if replacement.is_empty():
		run.floors[index]=prior
		plan_cache.reset(run.seed,_progression_mask(),_legacy_coffin_mask(),_nine_floor_mask(),_recovered_enemy_mask(),_irregular_mask(),_open_cells_mask(),_bandit_mask(),_enemy_tier_mask(),_exit_room_mask(),_floor_seed_overrides(),_cardinal_gate_mask(),_safe_entry_mask())
		return false
	fresh.position=replacement.entry
	# Current inventory and bodily state already checkpointed above. The
	# new floor can be resumed safely even if interrupted before instantiation.
	if store.save_run(run,true)!=OK:
		run.floors[index]=prior
		plan_cache.reset(run.seed,_progression_mask(),_legacy_coffin_mask(),_nine_floor_mask(),_recovered_enemy_mask(),_irregular_mask(),_open_cells_mask(),_bandit_mask(),_enemy_tier_mask(),_exit_room_mask(),_floor_seed_overrides(),_cardinal_gate_mask(),_safe_entry_mask())
		return false
	if is_instance_valid(tuning):tuning.hide()
	_enter_floor(index,"entry")
	return true

func _state(index: int) -> Dictionary:
	if not run.floors.has(index):
		run.floors[index] = {
			"enemies": {}, "opened": {}, "broken": {}, "discovered_exit": false,
			"anchor": false, "fire": false, "marks": [], "surveyed": {}, "mapped": {}, "progression": true, "coffin_pool_v2": true, "plain_gear_pool_v1": true, "nine_floor_v1":true,"recovered_enemy_pool_v1":true,"loot_rules_v2":true,"rare_chests_v2":true,"round_shield_loot_v1":true,"polearm_loot_v1":true,"irregular_v1":true,"open_cells_v1":true,"bandit_pool_v1":index<3,"enemy_tiers_v2":index<Layout.PROCEDURAL_FLOOR_COUNT,"exit_room_v1":index<Layout.PROCEDURAL_FLOOR_COUNT,"cardinal_gates_v1":index<Layout.PROCEDURAL_FLOOR_COUNT,"diagonal_masonry_v1":index<Layout.PROCEDURAL_FLOOR_COUNT,"dungeon_lights_camps_v1":index<Layout.PROCEDURAL_FLOOR_COUNT,
		}
		run.floors[index]["dungeon_fauna_v1"]=index<3
		run.floors[index]["safe_entry_v1"]=index<Layout.PROCEDURAL_FLOOR_COUNT
	return run.floors[index]

# Geometry flags are read without creating a floor record. Unvisited
# floors predict exactly the defaults _state will commit on real entry.
func _floor_geometry_flags(index:int)->int:
	if index<0 or index>=Layout.PROCEDURAL_FLOOR_COUNT:return 0
	var floors:Dictionary=run.get("floors",{})
	if not floors.has(index):return PlanCache.GEOMETRY_DIAGONAL|PlanCache.GEOMETRY_LIGHTS
	var state:Dictionary=floors[index]
	return (PlanCache.GEOMETRY_DIAGONAL if state.get("diagonal_masonry_v1",false) else 0)|(PlanCache.GEOMETRY_LIGHTS if state.get("dungeon_lights_camps_v1",false) else 0)

func _remember_floor_geometry(index:int,plan:Dictionary)->void:
	plan_cache.remember_geometry(index,_floor_geometry_flags(index),plan)

# Keep only actionable adjacent floor plans generating while the current
# stage remains live. The World Map predicts the entrance (and the last
# visited floor), not all ten. Do not spend the travel/combat frame budget
# on speculative distant floors that may not be visited in this session.
# Visited/previously prepared immutable plans remain cached.
func _prefetch_floor() -> void:
	if run.is_empty() or loading_floor: return
	if _in_floor() and not _in_encounter() and stage.stream_rooms and not stage.room_stream_first_frame:return
	plan_cache.reset(run.seed,_progression_mask(),_legacy_coffin_mask(),_nine_floor_mask(),_recovered_enemy_mask(),_irregular_mask(),_open_cells_mask(),_bandit_mask(),_enemy_tier_mask(),_exit_room_mask(),_floor_seed_overrides(),_cardinal_gate_mask(),_safe_entry_mask())
	var priorities: Array = [run.depth+1,run.depth-1,run.depth] if run.location=="floor" else [0,run.depth]
	for index: int in priorities:
		if index<0 or index>=Layout.FLOOR_COUNT or plan_cache.ready(index): continue
		plan_cache.request(index)
		return
	# A second pure CPU stage precomputes the actual immutable masonry
	# and fixture placements on a private copy. Avoid initiating extra
	# work while the player is steering or actively fighting; no stage
	# nodes are instantiated, and no visit or prelit flag is committed.
	if suspended:return
	if stage is Travel:
		if stage.is_walking or not stage._motion().is_zero_approx() or stage.entry_pending:return
	elif _in_floor() and not _in_encounter():
		# The new entry room is a useful quiet preparation window for
		# the next floor too. Avoid any new jobs in actual nearby combat,
		# player motion, cinematics or while this room stream is pending.
		if stage.paused or stage.hp<=0. or stage.boss_intro_active() or not stage.pending_room_actors.is_empty() or not stage._move_vector().is_zero_approx() or stage.velocity.length_squared()>1. or stage.attack_held or stage.swing>0.:return
		if stage.enemies.any(func(d):return d.hp>0. and d.pos.distance_to(stage.player)<360.):return
	else:return
	for index:int in priorities:
		var flags:=_floor_geometry_flags(index)
		if flags!=0 and not plan_cache.geometry_ready(index,flags):
			plan_cache.request_geometry(index,flags)
			return
		var available:Dictionary=plan_cache.prepared_geometry.get(index,{}).get("plan",plan_cache.plans.get(index,{}))
		if not available.is_empty() and available.get("safe_entry_v1",false):
			if not room_assets.prepare_plan(available,available.entry):return

# Interactive entry never waits synchronously for a cold layout job.
# A brief modal is drawn while the previous stage stays safely paused.
func _request_floor(index: int, arrival := "entry") -> void:
	if loading_floor or run.is_empty() or index<0 or index>=Layout.FLOOR_COUNT: return
	if _in_floor() and stage.hp<=0:
		_finish_death()
		return
	plan_cache.reset(run.seed,_progression_mask(),_legacy_coffin_mask(),_nine_floor_mask(),_recovered_enemy_mask(),_irregular_mask(),_open_cells_mask(),_bandit_mask(),_enemy_tier_mask(),_exit_room_mask(),_floor_seed_overrides(),_cardinal_gate_mask(),_safe_entry_mask())
	if plan_cache.ready(index) and floor_scene!=null:
		_enter_floor(index,arrival,true)
		return
	loading_floor=true
	pause_stage()
	_panel("Preparing "+Layout.floor_label(index))
	_label("Generating the next chamber layout…")
	# Paint the existing loading screen, then reuse the existing bounded
	# texture imports and one-script-per-frame preparation sequence. The
	# dungeon does NOT need the wilderness PackedScene. Loading the whole
	# GDScript dependency graph on a worker leaks engine-owned references;
	# keeping each script compile on the main thread preserves the actual
	# scene while avoiding one monolithic callback. Layout works concurrently.
	plan_cache.request(index)
	await get_tree().process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
	if not is_inside_tree():return
	if floor_scene==null:
		while is_inside_tree() and not encounter_preparation.floor_ready():
			encounter_preparation.step(true,true)
			await get_tree().process_frame
		if not is_inside_tree():return
		floor_scene=load(FLOOR_SCENE_PATH)
	while is_inside_tree() and not plan_cache.ready(index):
		plan_cache.request(index)
		await get_tree().process_frame
	if not is_inside_tree():return
	var host:=get_tree().current_scene
	if floor_scene!=null and is_instance_valid(host) and host.has_method("prepare_dungeon_rendering"):
		await host.prepare_dungeon_rendering()
	if not is_inside_tree():return
	loading_floor=false
	_enter_floor(index,arrival,true)

func _exit_tree() -> void:
	plan_cache.close()
	room_assets.close()
	encounter_preparation.close()

func _enter_floor(index: int, arrival := "entry",interactive:=false) -> void:
	if index<0 or index>=Layout.FLOOR_COUNT: return
	if _in_floor() and stage.hp <= 0:
		_finish_death()
		return
	plan_cache.reset(run.seed,_progression_mask(),_legacy_coffin_mask(),_nine_floor_mask(),_recovered_enemy_mask(),_irregular_mask(),_open_cells_mask(),_bandit_mask(),_enemy_tier_mask(),_exit_room_mask(),_floor_seed_overrides(),_cardinal_gate_mask(),_safe_entry_mask())
	var plan := plan_cache.obtain(index)
	if floor_scene==null:floor_scene=load(FLOOR_SCENE_PATH)
	if plan.is_empty() or floor_scene==null:
		pause_stage()
		_panel("Floor unavailable")
		_label("%s could not be loaded for seed %d." % [Layout.floor_label(index), run.seed])
		_button("Return to Town", _return_to_town)
		return
	var leaving_encounter:=_in_encounter()
	_hide_panel()
	_clear_stage()
	if leaving_encounter:run.erase("encounter")
	suspended = false
	status = ""
	var dungeon = floor_scene.instantiate()
	stage = dungeon
	run.location = "floor"
	run.depth = index
	run.max_depth = maxi(run.max_depth, index + 1)
	var fresh:bool=not run.floors.has(index)
	var state:=_state(index)
	var prepared:=plan_cache.obtain_geometry(index,_floor_geometry_flags(index))
	dungeon.configure(self,index,plan if prepared.is_empty() else prepared,state,arrival,not prepared.is_empty(),interactive and fresh and arrival=="entry")
	if dungeon.has_method("configure_followers"):dungeon.configure_followers(run.get("followers",[]),plan.entry)
	add_child(dungeon)
	_update_floor_status()
	_update_hud()
	if dungeon.hp<=0:
		_finish_death()
		return
	checkpoint()
	_prefetch_floor()

func _travel_to_anchor(index: int) -> void:
	stage.snapshot()
	_enter_floor(index, "camp")

func _return_to_town() -> void:
	if _in_floor():
		stage.snapshot()
	_open_surface("town", Travel.town_entry_position())

func _in_floor() -> bool:
	return is_instance_valid(stage) and stage.has_method("snapshot")

func _in_encounter()->bool:
	return is_instance_valid(stage) and stage.has_method("is_wilderness") and stage.is_wilderness()

func _show_encounter_choices()->void:
	if run.is_empty() or run.hp<=0 or suspended or loading_floor or is_instance_valid(surface_camp) or is_instance_valid(dialog):return
	if not stage is World or stage.editing or is_instance_valid(stage.prompt_layer) or (is_instance_valid(tuning) and tuning.visible):return
	var terrain:String=stage.region.encounter_terrain(stage.player)
	pause_stage()
	_panel({"road":"Roadside encounter","plains":"Plains encounter","forest":"Wilderness encounter"}[terrain])
	_button("Random encounter",_choose_encounter.bind(""))
	for theme:String in WildlifePool.regional_choices(terrain):
		var label:String=WildlifePool.REGIONAL_LABELS[theme]
		if theme=="snakes" and terrain=="plains":label="Giant snakes"
		_button(label,_choose_encounter.bind(theme))
	_button("Back",resume_stage)
	if _async_encounter_picker():
		encounter_preview=_encounter_recipe(terrain)
		encounter_preview_extent=EncounterBounds.WIDE.grow(EncounterBounds.TERRAIN_MARGIN)
		encounter_preparation.request_ground(encounter_preview,encounter_preview_extent)

func _encounter_recipe(terrain:String)->Dictionary:
	var at:Vector2=stage.player
	var heading:Vector2=stage.facing
	if heading.length_squared()<.01:heading=Vector2.RIGHT
	var seed_value:=hash(Vector4i(run.seed,int(run.get("encounter_serial",0)),roundi(at.x),roundi(at.y)))
	# Terrain and seed do not depend on the selected enemy family.
	return {"seed":seed_value,"terrain":terrain,"axis":heading.normalized(),"bounds":EncounterBounds.WIDE}

func _advance_idle_encounter_ground()->void:
	# Only the exact stationary world-map recipe is speculative. No RNG,
	# checkpoint, roster, progression or movement state is changed.
	if not stage is World or run.is_empty() or suspended or loading_floor or stage.editing or stage.is_walking or stage.entry_pending or is_instance_valid(stage.prompt_layer) or is_instance_valid(dialog):
		if not encounter_idle_preview.is_empty():encounter_preparation.cancel_ground();encounter_idle_preview.clear()
		return
	var recipe:=_encounter_recipe(stage.region.encounter_terrain(stage.player))
	if recipe!=encounter_idle_preview:
		if not encounter_idle_preview.is_empty():encounter_preparation.cancel_ground()
		encounter_idle_preview=recipe
		encounter_idle_since=Time.get_ticks_msec()
		return
	if Time.get_ticks_msec()-encounter_idle_since>=ENCOUNTER_IDLE_PREPARE_MSEC:
		encounter_preparation.request_ground(recipe,EncounterBounds.WIDE.grow(EncounterBounds.TERRAIN_MARGIN))

func _async_encounter_picker()->bool:
	return force_async_encounter_picker or DisplayServer.get_name()!="headless"

func _advance_encounter_preparation()->void:
	encounter_preparation.collect_ground()
	# Imported textures can prepare while travelling. GDScript compilation
	# runs on the main thread and can block a moving/stationary map for
	# hundreds of milliseconds. Only compile after a real encounter choice
	# (or the explicit dungeon preparation coroutine), never silently on
	# one stopped movement frame or during ordinary menu interaction.
	if not loading_floor and not _in_floor() and is_instance_valid(stage):
		var chosen:=pending_encounter_choice!=null and not encounter_preview.is_empty() and is_instance_valid(dialog) and stage is World
		encounter_preparation.step(chosen)
	if encounter_preview.is_empty() or not is_instance_valid(dialog) or not stage is World:
		_advance_idle_encounter_ground()
		return
	encounter_preparation.request_ground(encounter_preview,encounter_preview_extent)
	encounter_preparation.warm_sun(float(run.get("minutes",720.)))
	if pending_encounter_choice==null or not encounter_preparation.ready() or not encounter_preparation.ground_ready(encounter_preview,encounter_preview_extent):return
	var theme:String=pending_encounter_choice
	resume_stage()
	_start_wilderness(theme)

func _choose_encounter(theme:String)->void:
	if not suspended or not is_instance_valid(dialog) or not stage is World:return
	if _async_encounter_picker():
		if pending_encounter_choice==null:pending_encounter_choice=theme
		return
	resume_stage()
	_start_wilderness(theme)

func _start_wilderness(theme:="")->void:
	if run.is_empty() or run.hp<=0 or suspended or loading_floor or is_instance_valid(surface_camp):return
	if not stage is World or stage.editing or is_instance_valid(stage.prompt_layer) or (is_instance_valid(tuning) and tuning.visible):return
	if not checkpoint():return
	var scene:=encounter_preparation.obtain()
	if scene==null:return
	var combat=scene.instantiate()
	var serial:int=int(run.get("encounter_serial",0))
	run.encounter_serial=serial+1
	var at:Vector2=stage.player
	var heading:Vector2=stage.facing
	if heading.length_squared()<.01:heading=Vector2.RIGHT
	var terrain:String=stage.region.encounter_terrain(at)
	var seed_value:=hash(Vector4i(run.seed,serial,roundi(at.x),roundi(at.y)))
	var picked:String=WildlifePool.regional_theme(seed_value,terrain,theme)
	var encounter:Dictionary={"seed":seed_value,"difficulty":WildlifePool.REGIONAL_MODES[picked],"regional_encounter_v5":true,"regional_props_v6":true,"wide_arena_v7":true,"ambient_wildlife_v8":true,"ambient_crows_v10":true,"serpent_groups_v9":true,"regional_theme":picked,"wildlife_pool_v2":true,"wildlife_coats_v3":true,"outdoor_props_v3":true,"outdoor_props_v4":true,"outdoor_hives_v1":true,
		"terrain":terrain,"approach":heading.normalized(),"return_position":at,
		"return_zoom":stage.zoom,"bandit_pool_v1":true,"state":combat.new_state()}
	_enter_wilderness(encounter,"entry",combat)

func _enter_wilderness(encounter:Dictionary,arrival:String,prepared:Node=null)->void:
	var combat=prepared
	if combat==null:
		var scene:=encounter_preparation.obtain()
		if scene==null:return
		combat=scene.instantiate()
	_hide_panel()
	_clear_stage()
	suspended=false
	status=""
	run.encounter=encounter
	run.location="encounter"
	stage=combat
	combat.configure_wilderness(self,encounter,encounter.state,arrival)
	if combat.has_method("configure_followers"):combat.configure_followers(run.get("followers",[]),combat.plan.entry)
	add_child(combat)
	_update_floor_status()
	_update_hud()
	if combat.hp<=0:
		_finish_death()
		return
	checkpoint()

func _show_encounter_exit()->void:
	if not _in_encounter() or suspended or loading_floor or stage.paused or stage.hp<=0 or is_instance_valid(dialog):return
	pause_stage()
	_panel("Leave encounter?")
	var leave:=_button("Exit to Map",_confirm_encounter_exit)
	leave.disabled=not stage.exit_reachable()
	if leave.disabled:leave.tooltip_text="Defeat the remaining threats before leaving."
	_button("Return",resume_stage)

func _confirm_encounter_exit()->void:
	# The encounter remains frozen until the authoritative exit transaction
	# succeeds. If the checkpoint fails, leave the choices available.
	if not _in_encounter() or not suspended or not is_instance_valid(dialog):return
	if not stage.is_calm() or not stage.exit_reachable():return
	_cue("latch")
	_leave_wilderness()

func _leave_wilderness()->void:
	if not _in_encounter() or not stage.is_calm() or not stage.exit_reachable():return
	if not checkpoint():return
	var encounter:Dictionary=run.encounter
	var return_at:Vector2=encounter.return_position
	var previous_zoom:int=int(encounter.get("return_zoom",1))
	var previous_facing:Vector2=encounter.approach
	run.erase("encounter")
	_open_surface("world",return_at)
	if stage is World:
		stage.zoom=clampi(previous_zoom,1,3)
		stage.facing=previous_facing
		stage._update_camera()
		checkpoint()

# Direct Navigation/legacy shop resume builds a real town, then moves
# to the current authored approach marker rather than an obsolete coordinate.
func _open_town_service(id:String)->void:
	_cue("latch")
	_open_surface("town",Travel.service_position(id))
	_show_town_service(id)

func _show_town_service(id:String)->void:
	if not stage is Travel or stage.mode not in ["town","village"]:return
	if stage.mode=="village" and id not in ["supplies","tavern"]:return
	if id=="tavern":
		_show_tavern()
	elif id=="hospital":
		# Retain the old saved destination. The Cloister is one building
		# with two future institutions, neither grants gameplay effects.
		pause_stage()
		_panel(TownShops.LABELS[id])
		surface_service=id
		armorer_buttons.clear()
		_button("Hospital",_show_cloister_stub.bind("hospital"))
		_button("Orphanage",_show_cloister_stub.bind("orphanage"))
		_button("Back",_leave_supplies)
	elif id in TownShops.STUBS:
		pause_stage()
		_panel(TownShops.LABELS[id])
		surface_service=id
		armorer_buttons.clear()
		_button("Back",_leave_supplies)
	elif TownShops.is_merchant(id):
		_show_shop(id)

func _show_cloister_stub(kind:String)->void:
	if not stage is Travel or stage.mode!="town" or not suspended or surface_service!="hospital" or kind not in ["hospital","orphanage"]:return
	_panel("Hospital" if kind=="hospital" else "Orphanage")
	surface_service="cloister_"+kind
	armorer_buttons.clear()
	_button("Back",_show_town_service.bind("hospital"))

func _show_supplies()->void:
	_show_shop("supplies")

func _show_armorer()->void:
	_show_shop("shop")

# All specialist merchants share the Armorer's pointed stock rows, gold
# balance and in-place update after a successful durable transaction.
func _show_shop(id:String)->void:
	if not TownShops.is_merchant(id):return
	id=TownShops.id_for(id)
	if not stage is Travel or stage.mode not in ["town","village"]:
		_open_town_service(id)
		return
	if stage.mode=="village" and id!="supplies":return
	var items:=TownShops.stock(id,stage.mode=="village")
	pause_stage()
	_panel(TownShops.LABELS[id])
	surface_service=TownShops.service_for(id)
	armorer_gold_label=_label("Gold %d"%inventory.gold)
	armorer_gold_label.add_theme_color_override("font_color",MenuTheme.GOLD)
	armorer_buttons.clear()
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size.y=mini(351,items.size()*45-9)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	var stock:=VBoxContainer.new()
	stock.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stock.add_theme_constant_override("separation",9)
	scroll.add_child(stock)
	for item:String in items:
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",12)
		stock.add_child(row)
		var label:=Label.new()
		_style_label(label)
		label.text=inventory.item_label(item)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var buy:=Button.new()
		buy.custom_minimum_size=Vector2(154,36)
		buy.pressed.connect(_armorer_purchase.bind(item,scroll))
		row.add_child(buy)
		armorer_buttons[item]=buy
	_refresh_armorer_stock()
	_button("Back",_leave_supplies)

func _stock_count(id:String)->int:
	if id in Inventory.PROVISIONS:return int(run.get(id,0))
	if id=="torch":return inventory.torch_count()
	return inventory.material_count(id)

func _refresh_armorer_stock()->void:
	if is_instance_valid(armorer_gold_label):armorer_gold_label.text="Gold %d"%inventory.gold
	for id:String in armorer_buttons:
		var buy:Button=armorer_buttons[id]
		if not is_instance_valid(buy):continue
		var price:=TownShops.price(id)
		if Inventory.stackable(id):
			buy.text="%d gold"%price
			buy.disabled=inventory.gold<price or _stock_count(id)>=Inventory.MAX_STACK
		else:
			var owned:=inventory.acquisition_owns(id)
			var repair_cost:=inventory.repair_price(id)
			buy.text=("Repair   |   %d gold"%repair_cost if repair_cost>0 else "Owned") if owned else "%d gold"%price
			buy.disabled=(repair_cost<=0 or inventory.gold<repair_cost) if owned else inventory.gold<price

func _armorer_purchase(id:String,scroll:ScrollContainer)->void:
	if not is_instance_valid(scroll) or not TownShops.is_merchant(surface_service):return
	if id not in TownShops.stock(surface_service,stage.mode=="village"):return
	var price:=TownShops.price(id)
	if price<=0:return
	var old:=Store.export_inventory(inventory)
	var old_supplies:=supplies()
	var success:=false
	if Store.SUPPLIES.has(id):
		success=buy_supply(id)
	elif Inventory.MATERIALS.has(id):
		if inventory.gold>=price and _stock_count(id)<Inventory.MAX_STACK:
			inventory.gold-=price
			inventory.add_to_backpack(id)
			success=true
	else:
		success=inventory.repair(id) if inventory.acquisition_owns(id) else inventory.buy(id)
	if not success:return
	if not checkpoint():
		Store.restore_inventory(inventory,old)
		run.inventory=old
		for key in old_supplies:run[key]=old_supplies[key]
		inventory.sync_provisions(old_supplies)
		inventory.changed.emit()
		return
	if Inventory.MATERIALS.has(id):inventory.changed.emit()
	_cue("till" if price>=10 else "coin")
	_refresh_armorer_stock()

func _leave_supplies() -> void:
	surface_service = ""
	resume_stage()

func buy_supply(item: String) -> bool:
	if not Store.SUPPLIES.has(item) or _stock_count(item)>=Inventory.MAX_STACK:
		return false
	var price: int = Store.SUPPLIES[item]
	if inventory.gold < price:
		return false
	inventory.gold -= price
	if item == "torch":
		inventory.add_to_backpack(item)
	else:
		run[item] = int(run.get(item,0))+1
	inventory.sync_provisions(supplies())
	inventory.changed.emit()
	return true

# Admin Navigation grants the exact catalogue item through the same
# inventory and run-owned provision counters as gameplay. Stack quantities
# are allowed for stacks and gold; unique gear is always a single grant.
func can_spawn_item(item_id:String,quantity:=1)->bool:
	if run.is_empty() or run.hp<=0 or (_in_floor() and stage.hp<=0) or loading_floor or not Inventory.spawnable_id(item_id) or quantity<1 or quantity>9999:return false
	if item_id=="gold":return true
	if not Inventory.stackable(item_id):
		return quantity==1 and Inventory.ITEMS.has(item_id) and (inventory.gear_reserves.size()<Inventory.MAX_GEAR_COPIES or not inventory.owns(item_id))
	var current:=0
	if item_id in Inventory.PROVISIONS:current=int(run.get(item_id,0))
	elif item_id=="torch":current=inventory.torch_count()
	else:current=inventory.material_count(item_id)
	return current<=Inventory.MAX_STACK-quantity

func spawn_item(item_id: String, quantity := 1,dye:Variant=null) -> bool:
	if not can_spawn_item(item_id,quantity) or (dye!=null and not Inventory.Dyes.valid(item_id,dye)):return false
	var previous:=Store.export_inventory(inventory)
	var old_supplies:=supplies()
	if item_id=="gold":
		inventory.gold+=quantity
	elif item_id in Inventory.PROVISIONS:
		run[item_id]=int(run.get(item_id,0))+quantity
	elif item_id=="torch":
		inventory.add_to_backpack(item_id,quantity)
	elif Inventory.MATERIALS.has(item_id):
		inventory.add_to_backpack(item_id,quantity)
	else:
		if not inventory.add_gear_copy(item_id,1,1.,true,{},dye):return false
	inventory.sync_provisions(supplies())
	if not checkpoint():
		Store.restore_inventory(inventory,previous)
		run.inventory=previous
		for key in old_supplies: run[key]=old_supplies[key]
		inventory.sync_provisions(old_supplies)
		inventory.changed.emit()
		return false
	inventory.changed.emit()
	return true

func _show_tavern(_new_offers:=true) -> void:
	pause_stage()
	_panel("Tavern")
	surface_service="tavern"
	# The settlement owns its roster for this visit; reopening Tavern does
	# not silently replace candidates or conjure more wandering knights.
	var bed := _button("Sleep   |   2 gold", _start_dialog_rest.bind(2,_show_tavern.bind(false)))
	bed.disabled = inventory.gold < 2
	if not bool(run.get("horse_owned",false)):
		var horse:=_button("Horse   |   %d gold"%HorseDrive.PRICE,_buy_horse)
		horse.disabled=inventory.gold<HorseDrive.PRICE
	if not (stage is Village and stage.is_leper_testing()):_button("Hire followers",_show_hire_menu)
	_button("Back", resume_stage)

# Tavern purchase is an ordinary saved run transaction. The horse is a
# permanent travel mount, not an inventory stack, follower or food drain.
func _buy_horse()->bool:
	if surface_service!="tavern" or run.is_empty() or not stage is Travel or stage.mode not in ["town","village"]:return false
	if bool(run.get("horse_owned",false)) or inventory.gold<HorseDrive.PRICE:return false
	var was_present:=run.has("horse_owned")
	var before:Variant=run.get("horse_owned",false)
	var old_coat:Variant=run.get("horse_coat",null)
	inventory.gold-=HorseDrive.PRICE
	run.horse_owned=true
	run.horse_coat=HorseArt.COATS.pick_random()
	if not checkpoint():
		inventory.gold+=HorseDrive.PRICE
		if was_present:run.horse_owned=before
		else:run.erase("horse_owned")
		if old_coat==null:run.erase("horse_coat")
		else:run.horse_coat=old_coat
		run.inventory=Store.export_inventory(inventory)
		inventory.changed.emit()
		return false
	stage.set_horse_owned(true,run.horse_coat)
	inventory.changed.emit()
	_show_tavern(false)
	_cue("coin")
	_cue("horse")
	return true

func _show_hire_menu()->void:
	if not stage is Travel or stage.mode not in ["town","village"] or run.is_empty() or (stage is Village and stage.is_leper_testing()):return
	pause_stage()
	_panel("Hire followers")
	surface_service="hire"
	# Reserve a right-hand pane even while no row is hovered, so the list
	# never jumps beneath the cursor as the preview opens or closes.
	var list_panel:=content.get_parent() as PanelContainer
	dialog.remove_child(list_panel)
	var pair:=HBoxContainer.new()
	pair.add_theme_constant_override("separation",16)
	dialog.add_child(pair)
	pair.add_child(list_panel)
	list_panel.custom_minimum_size.x=530
	list_panel.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var preview_holder:=Control.new()
	preview_holder.name="HirePreviewHolder"
	preview_holder.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if hire_preview_script==null:hire_preview_script=load("res://expedition/hire_preview.gd")
	preview_holder.custom_minimum_size=hire_preview_script.EXTENT
	preview_holder.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	pair.add_child(preview_holder)
	var preview=hire_preview_script.new()
	preview.name="HirePreview"
	preview_holder.add_child(preview)
	var records:Array=run.get_or_add("followers",[])
	_label("Gold %d   |   Followers %d / %d"%[inventory.gold,Roster.living(records).size(),Roster.MAX_PARTY])
	var available:Array=hire_offers+([dog_hire_offer] if not dog_hire_offer.is_empty() else [])
	for offer:Dictionary in available:
		var b:=_button("%s   |   %d gold"%[Roster.label(offer),offer.price],_hire_offer.bind(offer.id))
		b.add_theme_font_size_override("font_size",16)
		b.disabled=inventory.gold<int(offer.price) or Roster.living(records).size()>=Roster.MAX_PARTY
		b.mouse_entered.connect(preview.show_offer.bind(offer,b))
		b.mouse_exited.connect(preview.dismiss_offer.bind(offer.id))
		b.focus_entered.connect(preview.show_offer.bind(offer,b))
		b.focus_exited.connect(preview.dismiss_offer.bind(offer.id))
	var back:=_button("Back",_show_tavern.bind(false))
	back.mouse_entered.connect(preview.clear_offer)
	back.focus_entered.connect(preview.clear_offer)

func _hire_offer(id:String)->bool:
	if surface_service!="hire" or run.is_empty() or not stage is Travel or stage.mode not in ["town","village"]:return false
	if not dog_hire_offer.is_empty() and dog_hire_offer.id==id:
		return _show_dog_name(id)
	var index:=hire_offers.find_custom(func(candidate):return candidate.id==id)
	if index<0:return false
	return _commit_hire(hire_offers[index],index)

# Selecting the dog opens its name field before money or party records
# change; cancelling never consumes stock or gold. Confirm is the same
# atomic checkpoint as human recruitment, with no second charge.
func _show_dog_name(id:String)->bool:
	if surface_service!="hire" or dog_hire_offer.is_empty() or dog_hire_offer.id!=id or inventory.gold<Roster.DOG_PRICE or Roster.living(run.get("followers",[])).size()>=Roster.MAX_PARTY:return false
	_panel("Name your dog")
	surface_service="name_dog"
	var name_field:=LineEdit.new()
	name_field.name="DogName"
	name_field.placeholder_text="Name"
	name_field.max_length=Roster.DOG_NAME_LIMIT
	name_field.custom_minimum_size.y=42.
	name_field.add_theme_font_override("font",MenuTheme.FONT)
	content.add_child(name_field)
	var buy:=_button("Buy   |   %d gold"%Roster.DOG_PRICE,func():_confirm_dog_name(id,name_field.text))
	buy.name="BuyDog"
	buy.disabled=true
	name_field.text_changed.connect(func(value):buy.disabled=Roster.dog_name(value).is_empty())
	name_field.text_submitted.connect(func(value):_confirm_dog_name(id,value))
	_button("Back",_show_hire_menu)
	name_field.grab_focus()
	return true

func _confirm_dog_name(id:String,raw:String)->bool:
	if surface_service!="name_dog" or run.is_empty() or not stage is Travel or stage.mode not in ["town","village"] or dog_hire_offer.is_empty() or dog_hire_offer.id!=id:return false
	var named:=Roster.name_dog(dog_hire_offer,raw)
	if named.is_empty():return false
	if not _commit_hire(named,-1):
		_message("Could not purchase dog.")
		return false
	return true

func _commit_hire(offer:Dictionary,index:int)->bool:
	if inventory.gold<int(offer.price):return false
	var id:String=offer.id
	var prior_records:Array=run.get_or_add("followers",[]).duplicate(true)
	var prior_serial:int=int(run.get("follower_serial",0))
	var record:=Roster.recruit(run,offer)
	if record.is_empty():return false
	inventory.gold-=int(offer.price)
	if not checkpoint():
		inventory.gold+=int(offer.price)
		run.followers=prior_records
		run.follower_serial=prior_serial
		run.inventory=Store.export_inventory(inventory)
		stage.set_party(run.followers)
		return false
	if offer.role=="dog":dog_hire_offer.clear()
	else:
		hire_offers.remove_at(index)
		stage.settlement_offers=stage.settlement_offers.filter(func(candidate):return candidate.id!=id)
		if stage.inhabitants!=null:stage.inhabitants.remove_recruited_actor(id)
	inventory.changed.emit()
	stage.set_party(run.followers)
	_show_hire_menu()
	_cue("coin")
	return true

func _update_floor_status() -> void:
	if not _in_floor():
		return
	if not _in_encounter():
		if stage.is_calm():
			stage.floor_state.anchor = true
		for index in stage.plan.rooms.size():
			if stage.player.distance_to(stage.plan.rooms[index]) < 88.:
				stage.floor_state.surveyed[index] = true
		if stage.player.distance_to(stage.plan.exit) < 115. and stage._clear_path(stage.player, stage.plan.exit):
			stage.floor_state.discovered_exit = true
	var awake_hours: float = (run.minutes - run.last_rest) / 60.
	# Hunger is recorded but deliberately has no gameplay consequence yet.
	stage.stamina_cap = 100. if stage.god_mode() else maxf(52., 100. - maxf(0., awake_hours - STAMINA_RESTED_HOURS) * 2.)
	stage.stamina = minf(stage.stamina, stage.stamina_cap)

func _nearby(loot_only:=false) -> Array:
	# A reachable gate takes precedence over nearby props, even in Alert.
	var exit_at: Vector2 = stage.plan.exit
	if not _in_encounter() and not loot_only and stage.player.distance_to(exit_at) < 62. and stage._clear_path(stage.player, exit_at):
		return [exit_at, "down" if stage.exit_unlocked() else "locked_exit", {}]
	var choices:Array=[] if loot_only or _in_encounter() else [[stage.plan.entry,"up",{}]]
	# Ignition is an ordinary interaction even on Alert floors. A lit
	# hearth offers only the separate C camp action, and only when Calm.
	if not loot_only and not _in_encounter() and not stage.floor_state.fire:
		choices.append([stage._fire_position(),"camp",{}])
	for cache: Dictionary in stage.plan.containers:
		if not stage.floor_state.opened.has(cache.id) and (not loot_only or not ChestKeys.locked(stage.floor_state,cache,stage.prop_for_id(cache.id))):
			choices.append([cache.position, "loot", cache])
	# Admin-spawned chests can be searched directly just like the originals.
	for prop:Dictionary in stage.plan.get("props",[]):
		if prop.kind in ["chest","explorer_remains"] and not prop.has("cache_id") and not stage.floor_state.opened.has(prop.id) and stage.prop_active(prop) and (not loot_only or not ChestKeys.locked(stage.floor_state,prop)):
			choices.append([prop.position,"loot",prop])
	for drop:Dictionary in stage.dropped_loot():
		# A broken original cache is already listed above; other smashed
		# props leave their own persistent pick-up record.
		if not drop.has("cache_id"):
			choices.append([drop.position,"loot",drop])
	for fixture: Dictionary in stage.plan.fixtures:
		if not loot_only and not _in_encounter() and not stage.floor_state.lit_fixtures.has(fixture.id) and stage.fixture_active(fixture):
			choices.append([fixture.position, "fixture", fixture])
	var nearest: Array = []
	var distance := 62.
	for choice: Array in choices:
		var gap: float = stage.player.distance_to(choice[0])
		var id:String=choice[2].get("id","")
		if gap < distance and stage.interaction_clear(choice[0],id):
			nearest = choice
			distance = gap
	if nearest.is_empty() and not loot_only and _in_encounter() and stage.exit_reachable():
		return [stage.player,"encounter_exit",{}]
	return nearest

func _interact(background := false) -> void:
	if loading_floor or suspended or not _in_floor() or stage.paused or stage.hp<=0 or stage.boss_intro_active():return
	var spot := _nearby()
	if _in_encounter() and (spot.is_empty() or spot[1]=="encounter_exit"):
		_show_encounter_exit()
		return
	if spot.is_empty() or spot[1]=="locked_exit":return
	if spot[1] in ["up","down"]:_cue("latch")
	match spot[1]:
		"up":
			stage.snapshot()
			if run.depth > 0:
				if background: _request_floor(run.depth - 1,"exit")
				else: _enter_floor(run.depth - 1,"exit")
			else:
				_open_surface("world", Vector2.INF, true)
		"down":
			stage.floor_state.discovered_exit = true
			stage.snapshot()
			if run.depth + 1 < Layout.FLOOR_COUNT:
				if background: _request_floor(run.depth+1)
				else: _enter_floor(run.depth+1)
			else:
				run.finished = true
				status = "Descent complete. Return by stairs or from a cleared camp."
				checkpoint()
		"camp":
			if not light_camp():
				status = "Equip a torch to light the campfire."
		"loot": open_cache(spot[2])
		"fixture":
			light_fixture(spot[2])

# Independently seeded bonus rewards preserve the pre-existing layout and
# base loot streams. The same run/floor/object ID always rolls the same bonus.
static func cache_bonus(seed_value:int, depth:int, id:String, chest:bool, plain_pool:=true,legacy_potion_pool:=false)->Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector4i(seed_value,depth,hash(id),0x726577))
	if rng.randf() >= (.75 if chest else .14): return {}
	if rng.randf() < (.68 if chest else .27):
		var gear:=["sword","mace","spear","wooden_shield","buckler","cap","gambeson","coif","nasal","lantern"]
		if chest:
			gear.append_array(["shield","helmet","chestplate","mail","reinforced_helm","reinforced_cuirass"])
		elif depth>=2:
			gear.append_array(["mail","shield"])
		if plain_pool: gear.append_array(["plain_wooden_shield","plain_surcoat","plain_shield"])
		return {gear[rng.randi_range(0,gear.size()-1)]:1}
	var supply: String=["food","fuel","torch","potion"][rng.randi_range(0,3)]
	# Substitute only after the old draws, retaining the original quantity.
	var count:=rng.randi_range(1,2) if chest and supply in ["food","fuel"] else 1
	if supply=="potion" and not legacy_potion_pool:supply="food"
	return {supply:count}

func _base_cache_rewards(cache:Dictionary)->Dictionary:
	# A pristine hive is not an interactable treasure. Retain the loose
	# player-drop overlay independently even after the generated comb was claimed.
	if stage.floor_state.opened.has(cache.id) or cache.get("kind","")=="player_drop":return {}
	if str(cache.id).begins_with("wild_hive_") and (not stage.has_method("hive_reward_available") or not stage.hive_reward_available(cache.id)):return {}
	var prop:Dictionary=stage.prop_for_id(cache.id)
	var revised:bool=cache.get("loot_v2",false) or prop.get("loot_v2",false)
	var rewards:Dictionary=(prop.loot if prop.get("loot_v2",false) else cache.loot).duplicate()
	# Legacy already-exposed drops retain the exact loot seen before the
	# balance change. New object records contain the final roll directly.
	var is_chest:bool=cache.id.begins_with("cache_") or (not prop.is_empty() and prop.kind=="chest")
	if not revised and (is_chest or (not prop.is_empty() and prop.kind not in Layout.DEPTH_KINDS)):
		var old_potion:bool=_in_encounter() or stage.floor_state.get("legacy_loot_ids",{}).has(cache.id) or stage.floor_state.get("potion_legacy_ids",{}).has(cache.id)
		var bonus:=cache_bonus(stage.floor_seed(),stage.depth,cache.id,is_chest,stage.floor_state.get("plain_gear_pool_v1",false),old_potion)
		for item in bonus: rewards[item]=int(rewards.get(item,0))+int(bonus[item])
	# A partially searched pile retains its deterministic original reward
	# roll; only individual stacks already taken are omitted. Old saves
	# have no ledger and start with all unclaimed stacks intact.
	var taken:Dictionary=stage.floor_state.get("loot_taken",{}).get(cache.id,{})
	for item in taken:
		# Boolean entries are whole-stack claims in older saves. Integer
		# entries count the exact generated units already collected.
		if not rewards.has(item):continue
		var claim:Variant=taken[item]
		var left:int=0 if claim is bool else maxi(0,int(rewards[item])-int(claim))
		if left==0:rewards.erase(item)
		else:rewards[item]=left
	return rewards

# User-dropped gear is a persistent overlay on a marker, not a rewrite of
# the deterministic generated chest/corpse reward. Multiple physical units
# may retain differing worn condition or a lantern's wick setting.
func cache_rewards(cache:Dictionary)->Dictionary:
	var rewards:=_base_cache_rewards(cache)
	var items:Dictionary=stage.floor_state.get("player_drops",{}).get(cache.id,{}).get("items",{})
	for id:String in items:
		for unit:Dictionary in items[id]:
			rewards[id]=int(rewards.get(id,0))+int(unit.count)
	return rewards

func _can_discard_surface_item() -> bool:
	return is_instance_valid(stage) and stage is Travel and stage.mode in ["world","town","village"] and suspended and surface_service.is_empty()

func discard_surface_inventory_item(id:String,area:String,index:int)->bool:
	return _discard_surface_item(id,area,index)

func _discard_surface_item(id:String,area:String,index:int)->bool:
	if not _can_discard_surface_item() or id.is_empty() or inventory.item_at(area,index)!=id:return false
	var previous:=Store.export_inventory(inventory)
	var old_supplies:=supplies()
	if id in Inventory.PROVISIONS:
		if int(run.get(id,0))<=0:return false
		run[id]=0
		inventory.sync_provisions(supplies())
	elif inventory.take_for_ground(id,area,index).is_empty():
		return false
	if not checkpoint():
		Store.restore_inventory(inventory,previous)
		run.inventory=previous
		for key in old_supplies:run[key]=old_supplies[key]
		inventory.sync_provisions(old_supplies)
		inventory.changed.emit()
		return false
	inventory.changed.emit()
	return true

func drop_inventory_item(id:String,area:String,index:int)->bool:
	if loading_floor or run.is_empty() or run.hp<=0 or not suspended:return false
	if _can_discard_surface_item():
		return _discard_surface_item(id,area,index)
	# In the two dungeon combat scenes, a drag creates persistent ground loot.
	if not _in_floor() or stage.hp<=0 or not stage.paused or is_instance_valid(surface_camp):return false
	if inventory.item_at(area,index)!=id or id.is_empty():return false
	var previous:=Store.export_inventory(inventory)
	var prior_supplies:=supplies()
	var data:Dictionary={}
	if id in Inventory.PROVISIONS:
		var count:int=int(run.get(id,0))
		if count<=0:return false
		data={"count":count,"condition":1.}
		run[id]=0
		inventory.sync_provisions(run)
	else:
		data=inventory.take_for_ground(id,area,index)
		if data.is_empty():return false
		id=str(data.get("id",id))
	var drops:Dictionary=stage.floor_state.get_or_add("player_drops",{})
	var previous_drops:=drops.duplicate(true)
	var previous_serial:int=int(stage.floor_state.get("player_drop_serial",0))
	var serial:=previous_serial
	var marker_id:=""
	var at:Vector2=stage.player
	# Native marker base is roughly 9 world units wide; merge only loot
	# physically beneath the character, not the broad interaction radius.
	var distance:=18.
	for record:Dictionary in stage.loot_marker_records():
		var gap:float=stage.player.distance_to(record.position)
		if gap>distance or not stage.interaction_clear(record.position,record.id) or cache_rewards(record).is_empty():continue
		marker_id=record.id
		at=record.position
		distance=gap
	if marker_id.is_empty():
		while true:
			serial+=1
			marker_id="player_drop_%d"%serial
			if not drops.has(marker_id):break
		stage.floor_state.player_drop_serial=serial
	var record:Dictionary=drops.get_or_add(marker_id,{"position":at,"items":{}})
	var units:Array=record.items.get_or_add(id,[])
	# Combine identical units to prevent repeatedly dropping stackables
	# into the same marker from growing an unnecessary unbounded ledger.
	var merged:=false
	for unit:Dictionary in units:
		if unit.get("condition",1.)==data.get("condition",1.) and unit.get("lantern_enabled",true)==data.get("lantern_enabled",true) and unit.get("censer_charge",{})==data.get("censer_charge",{}) and unit.get("dye")==data.get("dye") and id!="torch":
			unit.count=int(unit.count)+int(data.count)
			merged=true
			break
	if not merged:units.append(data)
	if not checkpoint():
		stage.floor_state.player_drops=previous_drops
		stage.floor_state.player_drop_serial=previous_serial
		Store.restore_inventory(inventory,previous)
		for key in prior_supplies:run[key]=prior_supplies[key]
		inventory.sync_provisions(run)
		run.inventory=previous
		inventory.changed.emit()
		return false
	inventory.changed.emit()
	return true

func collect_preview_item(id:String,item:String)->bool:
	return not collect_preview_items(id,[item]).is_empty()

func collect_preview_items(id:String,items:Array)->Array:
	if loading_floor or suspended or not _in_floor() or stage.paused or stage.hp<=0:return []
	var prompt:=interaction_prompt()
	if prompt.get("loot_id","")!=id:return []
	var requested:Array=[]
	for item:String in items:
		if prompt.get("loot",{}).has(item) and item not in requested:requested.append(item)
	if requested.is_empty():return []
	for drop:Dictionary in stage.loot_marker_records():
		if drop.id==id:return _take_cache(drop,requested)
	return []

func _stack_space(id:String,amount:int)->int:
	if amount<=0:return 0
	if Inventory.MATERIALS.has(id):return clampi(Inventory.MAX_STACK-inventory.material_count(id),0,amount)
	if id in Inventory.PROVISIONS:return clampi(Inventory.MAX_STACK-int(run.get(id,0)),0,amount)
	if id=="torch":return clampi(Inventory.MAX_STACK-inventory.torch_count(),0,amount)
	if Inventory.ITEMS.has(id):
		# Each physical gear cell owns an independent condition. Accept
		# only as many copies as the existing inventory can actually hold.
		return clampi(Inventory.MAX_GEAR_COPIES-inventory.gear_reserves.size()+int(not inventory.owns(id)),0,amount)
	return amount if id=="gold" else 0

func _award_stack(item:String,amount:int,condition:float=1.,wick_enabled:=true,censer_charge:Dictionary={},dye:Variant=null)->bool:
	if amount<=0:return false
	if item=="gold":inventory.award_gold(amount)
	elif item=="torch" or Inventory.MATERIALS.has(item):inventory.add_to_backpack(item,amount)
	elif Inventory.ITEMS.has(item):
		# Loot never silently sells the player's selection. The same
		# physical spare path as the spawner preserves independent wear.
		return inventory.add_gear_copy(item,amount,condition,wick_enabled,censer_charge,dye)
	elif item in Inventory.PROVISIONS:run[item]=int(run.get(item,0))+amount
	else:return false
	return true

# Only one partially burned torch can be active in inventory; reserves
# are full torches. If an active partial conflicts, leave the other partial
# on the marker and recover any fresh reserves instead of selling fuel.
func _take_dropped_torches(units:Array)->Array:
	var left:Array=[]
	for unit:Dictionary in units:
		var amount:int=int(unit.count)
		var remaining:float=float(unit.get("condition",1.))
		var partial:bool=remaining<1.
		var conflict:bool=partial and inventory.owns("torch") and inventory.condition_of("torch")<1.
		var grant:int=_stack_space("torch",amount-int(conflict))
		if grant>0:
			inventory.add_to_backpack("torch",grant)
			if partial and not conflict:inventory.set_condition("torch",remaining,false)
		if grant<amount:
			var deferred:=unit.duplicate();deferred.count=amount-grant
			if partial and not conflict and grant>0:deferred.condition=1.
			left.append(deferred)
	return left

# Original generated torch records can contain one partial plus fresh
# reserves. Preserve the partial independently of the integer stack ledger
# when the existing inventory has an incompatible partially burnt torch.
func _take_generated_torches(cache:Dictionary,amount:int,claims:Dictionary)->int:
	var condition:=clampf(float(cache.get("condition",{}).get("torch",1.)),0.,1.)
	if condition<1.:
		# Older ledgers took the partial first (sometimes sold it), so
		# preserve their claim rather than inventing a second partial.
		var old_claim:Variant=claims.get("torch",0)
		var partial_taken:=bool(claims.get("__torch_partial_taken",old_claim is bool and old_claim or not old_claim is bool and int(old_claim)>0))
		if partial_taken:condition=1.
	var left:=_take_dropped_torches([{"count":amount,"condition":condition}])
	var remaining:=0
	var partial_left:=false
	for unit:Dictionary in left:
		remaining+=int(unit.count)
		partial_left=partial_left or float(unit.condition)<1.
	var grant:=amount-remaining
	if grant>0 and condition<1.:claims["__torch_partial_taken"]=not partial_left
	return grant

func _unlock_cache(cache:Dictionary)->bool:
	var id:String=cache.get("id","")
	if id.is_empty() or _in_encounter() or inventory.material_count(ChestKeys.ITEM)<=0:return false
	var prop:Dictionary=stage.prop_for_id(id)
	if prop.is_empty() or prop.kind!="chest" or not stage.prop_active(prop) or not ChestKeys.locked(stage.floor_state,cache,prop):return false
	if stage.player.distance_to(prop.position)>=62. or not stage.interaction_clear(prop.position,id):return false
	var before:=Store.export_inventory(inventory)
	var prior:Dictionary=stage.floor_state.get("unlocked_chests",{}).duplicate(true)
	var unlocked:Dictionary=stage.floor_state.get_or_add("unlocked_chests",{})
	unlocked[id]=true
	inventory.materials[ChestKeys.ITEM]=inventory.material_count(ChestKeys.ITEM)-1
	inventory.sync_materials()
	if not checkpoint():
		stage.floor_state.unlocked_chests=prior
		Store.restore_inventory(inventory,before)
		run.inventory=before
		inventory.changed.emit()
		return false
	# Open-chest native pose and corresponding caster appear only after
	# the committed key use; existing reward and inventory remain untouched.
	stage._sync_prop_shadows()
	inventory.changed.emit()
	_cue("latch")
	return true

func open_cache(cache:Dictionary,selected:String="")->bool:
	if ChestKeys.locked(stage.floor_state,cache,stage.prop_for_id(cache.get("id",""))):
		return selected.is_empty() and _unlock_cache(cache)
	return not _take_cache(cache,[] if selected.is_empty() else [selected]).is_empty()

func _take_cache(cache:Dictionary,requested:Array)->Array:
	# Always use authoritative saved corpse data, including its condition.
	var id:String=cache.get("id","")
	if id.is_empty():return []
	var drops:Dictionary=stage.floor_state.get_or_add("player_drops",{})
	if stage.floor_state.get("corpses",{}).has(id) or id.begins_with("corpse_foe_") or id.begins_with("corpse_debug_foe_"):
		cache=stage.floor_state.corpses.get(id,cache if drops.has(id) else {})
		if cache.is_empty():return []
	var prop:Dictionary=stage.prop_for_id(id)
	if ChestKeys.locked(stage.floor_state,cache,prop):return []
	if not prop.is_empty() and prop.kind not in ["chest","explorer_remains"] and stage.prop_active(prop):return []
	var base:=_base_cache_rewards(cache)
	var rewards:=cache_rewards(cache)
	var loose:Dictionary=drops.get(id,{}).get("items",{})
	var taken:Array=[]
	for item:String in rewards:
		if (requested.is_empty() or item in requested) and _stack_space(item,int(rewards[item]))>0:taken.append(item)
	if taken.is_empty():return []
	var previous:=Store.export_inventory(inventory)
	var prior_supplies:=supplies()
	var previous_drops:=drops.duplicate(true)
	var previous_opened:Dictionary=stage.floor_state.opened.duplicate()
	var ledger:Dictionary=stage.floor_state.get_or_add("loot_taken",{})
	var previous_ledger:=ledger.duplicate(true)
	var accepted:Array=[]
	for item:String in taken:
		# Recover physical player equipment first; generated copies also
		# retain their own wear without overwriting existing equipment.
		var units:Array=loose.get(item,[])
		var acquired:=false
		var remaining:Array=[]
		if item=="torch" and not units.is_empty():
			var before_count:int=inventory.torch_count()
			remaining=_take_dropped_torches(units)
			acquired=inventory.torch_count()>before_count
		else:
			for unit:Dictionary in units:
				var count:int=int(unit.count)
				var grant:int=_stack_space(item,count)
				if grant>0:
					if _award_stack(item,grant,float(unit.get("condition",1.)),bool(unit.get("lantern_enabled",true)),Inventory.valid_censer_charge(unit.get("censer_charge",{})),unit.get("dye")):acquired=true
					else:grant=0
				if grant<count:
					var deferred:=unit.duplicate();deferred.count=count-grant
					remaining.append(deferred)
		if remaining.is_empty():loose.erase(item)
		else:loose[item]=remaining
		if base.has(item):
			var base_count:int=int(base[item])
			var grant:int=_stack_space(item,base_count)
			var claims:Dictionary=ledger.get(id,{}).duplicate()
			if item=="torch":
				grant=_take_generated_torches(cache,base_count,claims)
			elif grant>0 and not _award_stack(item,grant,float(cache.get("condition",{}).get(item,1.))):
				grant=0
			if grant>0:
				ledger[id]=claims
				if grant==base_count:
					claims[item]=true
					base.erase(item)
				else:
					claims[item]=int(claims.get(item,0))+grant
					base[item]=base_count-grant
				acquired=true
		if acquired:accepted.append(item)
	if accepted.is_empty():return []
	if loose.is_empty():drops.erase(id)
	var opened_now:bool=base.is_empty() and not stage.floor_state.opened.has(id) and cache.get("kind","")!="player_drop"
	if opened_now:
		stage.floor_state.opened[id]=true
		ledger.erase(id)
		if not prop.is_empty() and stage.prop_active(prop) and prop.kind=="chest":stage._sync_prop_shadows()
	inventory.sync_provisions(run)
	if not checkpoint():
		stage.floor_state.player_drops=previous_drops
		stage.floor_state.opened=previous_opened
		stage.floor_state.loot_taken=previous_ledger
		Store.restore_inventory(inventory,previous)
		for key in prior_supplies:run[key]=prior_supplies[key]
		inventory.sync_provisions(run)
		run.inventory=previous
		if opened_now and not prop.is_empty() and stage.prop_active(prop) and prop.kind=="chest":stage._sync_prop_shadows()
		inventory.changed.emit()
		return []
	status=""
	inventory.changed.emit()
	_cue("lid" if prop.get("kind","")=="chest" else ("coin" if "gold" in accepted else "buckle"))
	return accepted

func _show_camp() -> void:
	pause_stage()
	_panel("Camp")
	_label("Rations %d   |   Oil %d   |   Potions %d" % [run.food, run.fuel,run.get("potion",0)])
	var fire := _button("Light Campfire", func():
		light_camp()
		_show_camp()
	)
	fire.disabled = stage.floor_state.fire or not inventory.has_torch_equipped()
	if not inventory.has_torch_equipped():
		_label("Equip a torch to light the campfire.")
	var meal := _button("Eat   |   1 food", func():
		eat()
		_show_camp()
	)
	meal.disabled = run.food <= 0
	var sharpen:=_button("Sharpen Edged Weapons",func():
		sharpen_at_camp()
		_show_camp())
	sharpen.disabled=not inventory.can_sharpen()
	var refill:=_button("Refill Lantern   |   1 oil",func():
		refill_lantern()
		_show_camp())
	refill.disabled=run.fuel<=0 or not inventory.can_refill_lantern()
	var potion:=_button("Drink Potion   |   1 potion",func():
		drink_potion()
		_show_camp())
	potion.disabled=run.get("potion",0)<=0 or stage.hp>=100
	var sleep := _button("Rest Until Sunrise", _start_dialog_rest.bind(0,_show_camp))
	sleep.disabled = not stage.floor_state.fire
	if stage.floor_state.anchor:
		_button("Return to Town", _return_to_town)
		for index: int in run.floors:
			if index != run.depth and run.floors[index].anchor:
				_button("Travel to Floor %d" % (index + 1), _travel_to_anchor.bind(index))
	_button("Continue", resume_stage)

func sharpen_at_camp() -> bool:
	if not _in_floor() or not stage.is_calm() or not inventory.sharpen_weapons(): return false
	status="Edged weapons sharpened."
	return checkpoint()

# EQ right-click uses a transactional checkpoint on the whole unique item.
func toggle_lantern()->bool:
	if run.is_empty(): return false
	var previous:=inventory.lantern_enabled
	if not inventory.toggle_lantern(false): return false
	if checkpoint():
		inventory.changed.emit()
		_cue("click")
		return true
	inventory.lantern_enabled=previous
	run.inventory=Store.export_inventory(inventory)
	inventory.changed.emit()
	return false

# Censer controls use the same whole-inventory transaction as other EQ
# changes, including consumed stacks and independent spare vessel charges.
func change_censer(operation:String,id:String,fuel:String="")->bool:
	if run.is_empty():return false
	var previous:=Store.export_inventory(inventory)
	var success:=false
	match operation:
		"load":success=inventory.load_censer(id,fuel,false)
		"empty":success=inventory.empty_censer(id,false)
		"toggle":success=inventory.toggle_censer(id,false)
	if not success:return false
	if checkpoint():
		inventory.changed.emit()
		_cue("buckle")
		return true
	Store.restore_inventory(inventory,previous)
	run.inventory=previous
	inventory.changed.emit()
	return false

# The hood action may safely stow another physical garment. Save all
# affected slots and the independent dye together; failed writes roll back.
func change_cloak(operation:String,id:String,dye:Color)->bool:
	if run.is_empty():return false
	var previous:=Store.export_inventory(inventory)
	var success:=false
	match operation:
		"toggle":success=inventory.toggle_cloak(id,false)
		"cowl":success=inventory.toggle_cowl(id,false)
		"dye":success=inventory.set_item_dye(id,dye,false) if not id.is_empty() else inventory.set_cloak_color(dye,false)
	if not success:return false
	if checkpoint():
		inventory.changed.emit()
		_cue("paper")
		return true
	Store.restore_inventory(inventory,previous)
	run.inventory=previous
	inventory.changed.emit()
	return false

func refill_lantern() -> bool:
	if run.is_empty() or run.fuel<=0 or not inventory.can_refill_lantern(): return false
	var previous:=inventory.condition_of("lantern")
	var previous_status:=status
	var previous_backpack:=inventory.backpack.duplicate()
	run.fuel-=1
	inventory.refill_lantern()
	# Persist the real supply count and corresponding slot, including
	# the disappearance of a final oil bottle, in the same checkpoint.
	inventory.sync_provisions(supplies())
	if checkpoint():
		_cue("bubble")
		return true
	# Failed writes must not silently consume oil. Restore both values
	# and the provision cell; the existing checkpoint error remains shown.
	run.fuel+=1
	inventory.set_condition("lantern",previous,false)
	inventory.backpack.assign(previous_backpack)
	status=previous_status
	run.inventory=Store.export_inventory(inventory)
	inventory.changed.emit()
	return false

func drink_potion() -> bool:
	if run.is_empty() or run.get("potion",0)<=0: return false
	var health:float=stage.hp if _in_floor() else run.hp
	if health>=100 or health<=0: return false
	var before_health:int=run.hp
	var before_backpack:=inventory.backpack.duplicate()
	run.potion-=1
	if _in_floor(): stage.hp=mini(100,stage.hp+35)
	else: run.hp=mini(100,run.hp+35)
	inventory.sync_provisions(supplies())
	if checkpoint():
		_update_hud()
		_cue("cork")
		_cue("bubble")
		return true
	run.potion+=1
	run.hp=before_health
	if _in_floor(): stage.hp=int(health)
	inventory.backpack.assign(before_backpack)
	run.inventory=Store.export_inventory(inventory)
	inventory.changed.emit()
	return false

func light_camp() -> bool:
	if not _in_floor() or _in_encounter() or stage.hp<=0 or stage.floor_state.fire or not inventory.has_torch_equipped():
		return false
	stage.light_camp()
	status = ""
	checkpoint()
	return true

func eat() -> bool:
	if run.is_empty() or run.food <= 0 or run.hp<=0 or (_in_floor() and stage.hp<=0):
		return false
	var before:Dictionary={"food":run.food,"last_meal":run.last_meal,"minutes":run.minutes,"stamina":run.stamina}
	var before_stamina:float=stage.stamina if _in_floor() else run.stamina
	var before_cap:float=stage.stamina_cap if _in_floor() else 100.
	var before_backpack:=inventory.backpack.duplicate()
	run.food -= 1
	run.last_meal = float(run.minutes) + 10.
	run.minutes = run.last_meal
	if _in_floor():
		stage.stamina = minf(100., stage.stamina + 25.)
	else:
		run.stamina = minf(100., run.stamina + 25.)
	inventory.sync_provisions(supplies())
	if checkpoint():
		_update_hud()
		_cue("paper")
		return true
	run.merge(before,true)
	if _in_floor():
		stage.stamina=before_stamina
		stage.stamina_cap=before_cap
	inventory.backpack.assign(before_backpack)
	run.inventory=Store.export_inventory(inventory)
	inventory.changed.emit()
	return false

func light_fixture(fixture: Dictionary) -> bool:
	# Ordinary dungeon fixtures can be lit by touch while navigating
	# without a carried wick. Campfire ignition remains a separate rule.
	if not _in_floor() or _in_encounter() or stage.floor_state.lit_fixtures.has(fixture.id) or not stage.fixture_active(fixture):
		return false
	stage.light_fixture(fixture)
	status = ""
	checkpoint()
	return true

# Tavern and the legacy camp dialog use the same suspended, transaction-
# safe blackout as the field camp. Charge the bed only at full black.
func _start_dialog_rest(cost:int,reopen:Callable)->void:
	if is_instance_valid(dialog_rest_fade) or not is_instance_valid(dialog) or run.is_empty() or inventory.gold<cost: return
	pause_stage()
	for button in dialog.find_children("*","BaseButton",true,false): button.disabled=true
	dialog_rest_fade=ColorRect.new()
	dialog_rest_fade.color=Color(0,0,0,0)
	dialog_rest_fade.mouse_filter=Control.MOUSE_FILTER_STOP
	dialog_rest_fade.z_index=1024
	ui.add_child(dialog_rest_fade)
	dialog_rest_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog_rest_tween=create_tween()
	dialog_rest_tween.tween_property(dialog_rest_fade,"color:a",1.,.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	dialog_rest_tween.tween_interval(.12)
	dialog_rest_tween.tween_callback(_commit_dialog_rest.bind(cost,reopen))

func _commit_dialog_rest(cost:int,reopen:Callable)->void:
	if not is_instance_valid(dialog_rest_fade) or dialog_rest_fade.color.a<.999 or run.is_empty(): return
	var before:Dictionary={"minutes":run.minutes,"last_rest":run.last_rest,"hp":run.hp,"stamina":run.stamina,"inventory":run.inventory.duplicate(true)}
	var gold_before:=inventory.gold
	var burn_before:=_rest_burn_state()
	var floor_before:Dictionary={}
	if _in_floor(): floor_before={"hp":stage.hp,"stamina":stage.stamina,"stamina_cap":stage.stamina_cap}
	inventory.gold-=cost
	sleep_until_dawn()
	var success:=checkpoint()
	if success:
		_finish_rest_burn_visuals()
		_hide_panel()
	else:
		run.merge(before,true)
		inventory.gold=gold_before
		if _in_floor():
			stage.hp=floor_before.hp
			stage.stamina=floor_before.stamina
			stage.stamina_cap=floor_before.stamina_cap
			stage._update_roof_daylight()
		_restore_rest_burn(burn_before)
		status=""
		if reopen.is_valid(): reopen.call()
		if is_instance_valid(dialog):
			for button in dialog.find_children("*","BaseButton",true,false):
				dialog_rest_buttons[button]=button.disabled
				button.disabled=true
		if is_instance_valid(error_label):
			error_label.text="The expedition could not be saved. Try again."
			error_label.show()
		if is_instance_valid(stage) and stage is CanvasItem: stage.queue_redraw()
	_update_hud()
	# Reopened dialogs may have been added after the overlay. Its z-order
	# remains above every panel and HUD until the same smooth fade finishes.
	dialog_rest_tween=create_tween()
	dialog_rest_tween.tween_interval(.16)
	dialog_rest_tween.tween_property(dialog_rest_fade,"color:a",0.,.72).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	dialog_rest_tween.tween_callback(_finish_dialog_rest.bind(success))

func _finish_dialog_rest(success:bool)->void:
	if is_instance_valid(dialog_rest_fade): dialog_rest_fade.queue_free()
	dialog_rest_fade=null
	dialog_rest_tween=null
	if success: resume_stage()
	else:
		for button in dialog_rest_buttons:
			if is_instance_valid(button): button.disabled=dialog_rest_buttons[button]
	dialog_rest_buttons.clear()

func _cancel_dialog_rest()->void:
	if is_instance_valid(dialog_rest_tween): dialog_rest_tween.kill()
	if is_instance_valid(dialog_rest_fade): dialog_rest_fade.queue_free()
	dialog_rest_tween=null
	dialog_rest_fade=null
	dialog_rest_buttons.clear()
# The rest commit skips hours while dungeon physics is paused. Capture
# both ledgers (including missing keys on old saves) before modifying them.
func _rest_burn_state()->Dictionary:
	var saved:Dictionary={}
	for key in ["burn_remaining","burn_tick","poison_remaining","poison_tick"]:
		if run.has(key):saved[key]=run[key]
	var live:Dictionary={}
	if _in_floor():live={"burn_remaining":stage.burn_remaining,"burn_tick":stage.burn_tick,"poison_remaining":stage.poison_remaining,"poison_tick":stage.poison_tick}
	return {"saved":saved,"live":live}

func _restore_rest_burn(before:Dictionary)->void:
	for key in ["burn_remaining","burn_tick","poison_remaining","poison_tick"]:run.erase(key)
	run.merge(before.saved,true)
	if _in_floor() and not before.live.is_empty():
		stage.burn_remaining=before.live.burn_remaining
		stage.burn_tick=before.live.burn_tick
		stage.poison_remaining=before.live.poison_remaining
		stage.poison_tick=before.live.poison_tick
		stage._bind_dynamic_fire_lights()
		stage.painting.queue_redraw()

func _finish_rest_burn_visuals()->void:
	# Decorative embers cannot survive the overnight time jump. Do this
	# only following a successful save, not during the rollback path.
	if _in_floor():
		stage.painting.burn_visuals.states.erase(stage)
		stage.painting.burn_visuals.sparks.clear()
		stage.painting.poison_visuals.clear_actor(stage)
		stage.painting.queue_redraw()

func sleep_until_dawn() -> void:
	_restore_sleep_at(Calendar.next_rest_morning(float(run.minutes)))

func _restore_sleep_at(next_dawn:float)->void:
	_cue("chime")
	run.minutes = next_dawn
	run.last_rest = next_dawn
	run.hp = 100
	run.stamina = 100.
	run.burn_remaining=0.
	run.burn_tick=BurnStatus.PULSE_INTERVAL
	run.poison_remaining=0.
	run.poison_tick=PoisonStatus.PULSE_INTERVAL
	if _in_floor():
		BurnStatus.clear(stage)
		PoisonStatus.clear(stage)
		stage._bind_dynamic_fire_lights()
		stage.painting.queue_redraw()
		stage.hp = 100
		stage.stamina = 100.
		stage.stamina_cap = 100.
	# Rest changes the authoritative expedition clock. Redraw while still
	# suspended so the fade reveals the new day instead of a stale night.
	if is_instance_valid(stage):
		if _in_floor(): stage._update_roof_daylight()
		if stage is CanvasItem: stage.queue_redraw()
	# The black-screen restoration is the feedback; no success popup.
	status = ""
	_update_hud()

func _process(delta: float) -> void:
	room_assets.collect()
	if _async_encounter_picker():_advance_encounter_preparation()
	if run.is_empty():
		return
	_prefetch_floor()
	if loading_floor: return
	if _in_floor() and stage.hp<=0:
		if not death_choice_active or not is_instance_valid(dialog):_finish_death()
		return
	if not suspended and not is_instance_valid(dialog) and _in_floor():
		var supplicant=stage.pending_mercy()
		if supplicant!=null:
			_show_mercy(supplicant)
			return
	if suspended or is_instance_valid(dialog) or (_in_floor() and stage.boss_intro_active()):
		# Do not bank any last-tick movement through a menu or camp pause.
		if _in_floor():stage.consume_campaign_movement_time()
		return
	notice_time = maxf(0., notice_time - delta)
	var minutes := delta * 1440. / float(run.cycle_seconds)
	# Only actual overland displacement advances the calendar tenfold.
	# Settlement walking and combat (including dungeon movement) retain
	# ordinary clock speed. Action/fuel/recovery deltas are unchanged.
	if stage is World and stage.is_processing() and stage.can_process() and not stage.editing and not is_instance_valid(stage.prompt_layer) and not stage.entry_pending and stage.is_walking:
		minutes*=10.
	elif _in_floor():
		# Drain the movement ledger also used by paused and resumed floors.
		stage.consume_campaign_movement_time()
	run.minutes += minutes
	# A charged, switched-on, actually held censer burns in daylight too:
	# one loaded item per in-game day of active use. Camp/time skips and
	# suspended menus never consume it, and floor physics does not double it.
	if inventory.censer_active() and run.hp>0:
		if _in_floor() and not stage.paused and stage.hp>0. and not stage.active_censer_hands().is_empty():
			inventory.burn_censer(minutes/1440.,false,stage.throwables.hand if stage.throwables.active() else "")
		elif stage is Travel and not stage is Creator and stage.mode!="shop" and not is_instance_valid(stage.prompt_layer):
			inventory.burn_censer(minutes/1440.,false)
	if _in_floor():
		_update_floor_status()
		# Dungeon physics owns recovery while below ground; do not bank surface time.
		surface_recovery.reset()
	elif is_instance_valid(stage) and not stage is Creator:
		# Daylight travel and camps never consume carried torch/oil condition.
		if stage is Travel and stage.mode != "shop" and not is_instance_valid(stage.prompt_layer) and stage.can_process():
			if surface_recovery_run != run.id:
				surface_recovery.reset()
				surface_recovery_run = run.id
			run.hp = surface_recovery.advance(run.hp, delta)
	save_elapsed += delta
	hud_elapsed += delta
	if hud_elapsed >= .15:
		hud_elapsed = 0.
		if _in_floor() and not _in_encounter():
			_survey_ground()
		_update_hud()
	if save_elapsed >= 12.:
		checkpoint()

func interaction_prompt() -> Dictionary:
	if not _in_floor() or suspended or stage.paused or stage.hp <= 0 or stage.boss_intro_active():
		return {}
	var spot := _nearby()
	if not spot.is_empty() and spot[1]=="locked_exit":return {"text":"Locked gate","position":spot[0]+Vector2(0,28),"kind":"locked_exit","bottom_right":true}
	if spot.is_empty():
		# Prefer an available Ctrl action (including revealed loot) to the
		# optional C hint. A lit hearth cannot hide a valid loot preview.
		if not _in_encounter() and stage.floor_state.fire and stage.is_calm() and stage.camp_nearby():
			spot=[stage._fire_position(),"camp",{}]
		else:
			return {}
	var action: String = {
		"up": "ascend", "down": "descend", "loot": "loot", "camp": "camp", "encounter_exit":"leave encounter",
		"fixture": "light",
	}[spot[1]]
	if spot[1] == "down" and run.depth+1 >= Layout.FLOOR_COUNT:
		action = "complete descent"
	var text := Bindings.hint("interact")+" to "+action if action!="Equip a torch" else action
	if spot[1]=="camp":
		text=Bindings.hint("camp")+" to camp" if stage.floor_state.fire else (Bindings.hint("interact")+" to light campfire" if inventory.has_torch_equipped() else "Equip a torch")
	if spot[1]=="loot" and ChestKeys.locked(stage.floor_state,spot[2],stage.prop_for_id(spot[2].id)):
		text=Bindings.hint("interact")+" to unlock chest" if inventory.material_count(ChestKeys.ITEM)>0 else "Locked chest"
	var prompt:Dictionary={"text":text,"position":spot[0] + Vector2(0,28),"kind":spot[1],"bottom_right":true}
	# Preview reachable exposed loot across nearly the full pickup radius. A
	# closed chest offers an interaction but does not reveal contents.
	if spot[1]=="loot":
		var candidate:Dictionary=spot[2]
		for drop:Dictionary in stage.loot_marker_records():
			if drop.id!=candidate.id: continue
			prompt["text"]=Bindings.hint("interact")+" to Loot All"
			var distance:float=stage.player.distance_to(drop.position)
			var close:bool=distance<=56.
			if drop.get("kind","")=="explorer_remains" and stage.prop_active(drop):
				# Remains are a solid environmental prop. Approach
				# the visible footprint instead of inside its hitbox.
				var box:=Layout.prop_bounds(drop)
				close=stage.player.distance_to(stage.player.clamp(box.position,box.end))<=44.
			if close:
				prompt["loot_at"]=drop.position
				prompt["loot_id"]=drop.id
				prompt["loot"]=cache_rewards(drop)
			break
	# A separate C hint never replaces the Ctrl loot or world-return
	# prompt and is offered only for the same Calm encounter gate.
	if _in_encounter() and stage.is_calm():
		prompt.camp_hint=Bindings.hint("camp")+" to camp"
	return prompt

func _survey_ground() -> void:
	var mapped: Dictionary = stage.floor_state.get_or_add("mapped", {})
	var cell_size := 32.
	var bounds:Rect2=Layout.bounds_for(stage.plan)
	var center := Vector2i(((stage.player - bounds.position) / cell_size).floor())
	for row in range(-4, 5):
		for column in range(-4, 5):
			var cell := center + Vector2i(column, row)
			if mapped.has(cell):
				continue
			var point := bounds.position + (Vector2(cell) + Vector2(.5, .5)) * cell_size
			if stage.player.distance_to(point) > 126. or not Layout.inside_floor(stage.plan,point):
				continue
			if stage._resolve(point, 11.).distance_to(point) < .1 and stage._clear_path(stage.player, point):
				mapped[cell] = true

func _survey_map() -> Control:
	var sketch := Control.new()
	sketch.custom_minimum_size = Vector2(460, 254)
	var surveyed: Dictionary = stage.floor_state.get("mapped", {})
	var player_at: Vector2 = stage.player
	var stairs: Vector2 = stage.plan.exit
	var up: Vector2 = stage.plan.entry
	var camp: Vector2 = stage.plan.camp if stage.floor_state.anchor else Vector2.INF
	var discovered: bool = stage.floor_state.discovered_exit
	var bounds:Rect2=Layout.bounds_for(stage.plan)
	var foes: Array[Vector2] = []
	if tuning.values.highlight_enemies:
		for foe in stage.enemies:
			if foe.hp>0.:
				foes.append(foe.pos)
	sketch.draw.connect(func():
		var scale_factor := minf(sketch.size.x / bounds.size.x, sketch.size.y / bounds.size.y)
		var extent := bounds.size * scale_factor
		var offset := (sketch.size - extent) * .5
		sketch.draw_rect(Rect2(offset, extent), Color("101111"))
		for cell: Vector2i in surveyed:
			sketch.draw_rect(Rect2(offset + Vector2(cell) * 32. * scale_factor, Vector2.ONE * (32. * scale_factor + 1.)), Color("494736"))
		for feature: Array in [[up, true, Color("a99d79")], [stairs, discovered, Color("c49b58")], [camp, camp != Vector2.INF, Color("84926b")], [player_at, true, Color("eee3bf")]]:
			if feature[1]:
				sketch.draw_circle(offset + (feature[0] - bounds.position) * scale_factor, 4., feature[2])
		for foe in foes:
			sketch.draw_circle(offset+(foe-bounds.position)*scale_factor,3.,Color("ff3930"))
	)
	return sketch

func _update_hud() -> void:
	if run.is_empty():
		return
	var time := floori(run.minutes)
	var hour := floori(float(time % 1440) / 60.)
	var clock_text := "Day %d   %02d:%02d" % [floori(time / 1440.) + 1, hour, time % 60]
	hud.text = "%s   |   %s   |   Gold %d   |   Seed %d" % [_identity(run.profile), clock_text, inventory.gold, run.seed]
	hud.position.y = 350. if _in_floor() else 92.
	hud.visible = show_readouts
	var encounter_clock:=_in_encounter()
	var dungeon_clock:=_in_floor() and not encounter_clock
	var dungeon_camp:=dungeon_clock and is_instance_valid(surface_camp)
	var outdoor_clock:bool=encounter_clock or (is_instance_valid(stage) and stage is Travel and stage.mode in ["town","world","village"])
	date_hud.visible=outdoor_clock or (dungeon_clock and not dungeon_camp)
	day_night_dial.visible=outdoor_clock
	floor_hud.visible=dungeon_clock
	if dungeon_clock or outdoor_clock:
		# Restore the shared native right-corner calendar, globe and floor
		# anchors. Their geometry never depends on the knight's identity.
		date_hud.offset_left=-370. if dungeon_clock else -442.
		date_hud.offset_right=-40. if dungeon_clock else -112.
		date_hud.offset_top=12.
		date_hud.offset_bottom=74. if dungeon_clock else 88.
		date_hud.text=Calendar.surface_label(run.minutes)
	if dungeon_clock:
		floor_hud.text=stage.floor_title()
		floor_hud.offset_top=18. if dungeon_camp else 74.
		floor_hud.offset_bottom=50. if dungeon_camp else 106.
	if outdoor_clock:
		day_night_dial.set_minutes(float(run.minutes))
	hint.visible = show_readouts
	hint.text = ""
	if _in_floor():
		hint.text = "%s   |   E  Inventory" % ("Calm" if stage.is_calm() else "Alert") if _in_encounter() else "%s   |   M  Survey   |   E  Inventory" % ("Calm" if stage.is_calm() else "Alert")
		hint.text += "\nWASD  Move   |   Shift  Sneak   |   LMB  Attack   |   RMB  Guard   |   Esc  Pause"
	notice.text = status
	notice.visible = notice_time > 0.

func toggle_readouts() -> void:
	show_readouts = not show_readouts
	if is_instance_valid(stage) and stage is Travel:
		stage.show_instructions = show_readouts
		stage.queue_redraw()
	_update_hud()

func _show_survey() -> void:
	_cue("paper")
	pause_stage()
	_panel("Floor Survey")
	_label("%s   |   Floor %d   |   Seed %d" % [stage.plan.theme, run.depth + 1, stage.floor_seed()])
	_label("Rooms surveyed %d / %d   |   Exit %s   |   Anchor %s" % [
		stage.floor_state.surveyed.size(), stage.plan.rooms.size(),
		"discovered" if stage.floor_state.discovered_exit else "undiscovered",
		"available" if stage.floor_state.anchor else "locked"])
	var signpost := "Exit" if stage.floor_state.discovered_exit else "Passage away from arrival"
	var target: Vector2 = stage.plan.exit if stage.floor_state.discovered_exit else stage.plan.rooms[2]
	var bearing: Vector2 = target - stage.player
	var compass := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
	_label("%s   |   %s   |   %d units" % [signpost, compass[posmod(roundi(bearing.angle() * 4. / PI), 8)], roundi(bearing.length())])
	content.add_child(_survey_map())
	_label("White marks your position. Gold marks the discovered exit.")
	_label("Hold Shift to move quietly. Stairs are open in Danger.")
	_button("Back", resume_stage)

func checkpoint() -> bool:
	if run.is_empty() or death_finalized:
		return true
	if _in_floor():
		_update_floor_status()
		stage.snapshot()
	elif is_instance_valid(stage) and stage is Control and "player" in stage:
		run.map_position = stage.player
	if stage is Travel and stage.mode in ["town","village"]:
		run.settlement_layout_version=stage.layout_version()
		var mount:Dictionary=stage.mount_snapshot()
		if mount.is_empty():run.erase("settlement_mount")
		else:
			mount.location=stage.mode
			if stage.mode=="village":mount.village_id=run.get("village_id","")
			run.settlement_mount=mount
	else:run.erase("settlement_mount")
	if run.hp<=0:
		if not TEMPORARY_REVIVE_ENABLED:return _record_death()
		# Save the actual zero-HP location, inventory and floor graph
		# without recording an outcome before the player chooses.
		run.death_pending=true
	else:run.erase("death_pending")
	run.inventory = Store.export_inventory(inventory)
	var result := store.save_run(run,true)
	save_elapsed = 0.
	if result != OK:
		_message("Expedition could not be saved (%s)." % error_string(result))
	return result == OK

func _record_death() -> bool:
	var result := store.record_death(run)
	# If Codex committed but deleting the stale slot failed, that outcome
	# is already authoritative. Retrying deletion is safe; revival is not.
	death_finalized=result==OK or store.codex().any(func(entry:Dictionary):return entry.id==run.id)
	if result != OK:
		_message("Could not save the Codex outcome (%s)." % error_string(result))
	return result == OK

func _confirm_death()->void:
	if run.is_empty() or run.hp>0:return
	if _record_death():
		_show_slots()
	else:
		if is_instance_valid(death_revive_button):death_revive_button.disabled=death_finalized
		if is_instance_valid(death_exit_button):death_exit_button.text="Retry Saving Outcome"

func _finish_death() -> void:
	if not _in_floor() or stage.hp>0:return
	if death_choice_active and is_instance_valid(dialog):return
	_cue("toll")
	death_choice_active=true
	pause_stage()
	stage.hp=0
	stage.phase=stage.Phase.DEAD
	stage.snapshot()
	_panel("Game Over")
	_label("%s fell in the wilderness." % _identity(run.profile) if _in_encounter() else "%s reached Floor %d." % [_identity(run.profile), run.max_depth])
	if TEMPORARY_REVIVE_ENABLED:
		death_revive_button=_button("Revive",_revive_player)
		death_revive_button.disabled=death_finalized
		death_exit_button=_button("Return to Expeditions",_confirm_death)
		checkpoint()
	elif _record_death():
		_button("Return to Expeditions",_show_slots)
	else:
		death_exit_button=_button("Retry Saving Outcome",_confirm_death)

func _revive_player()->void:
	if not TEMPORARY_REVIVE_ENABLED or death_finalized or not death_choice_active or not _in_floor() or stage.hp>0 or run.hp>0:return
	var previous:Dictionary={"stamina":stage.stamina,"cap":stage.stamina_cap,"last_rest":run.last_rest,"burn":_rest_burn_state()}
	stage.hp=100
	stage.stamina=100.
	stage.stamina_cap=100.
	# Full stamina requires the ordinary cap to remain full after the
	# next checkpoint. Reduce only excess wake fatigue, never advance time.
	run.last_rest=maxf(float(run.last_rest),float(run.minutes)-STAMINA_RESTED_HOURS*60.)
	BurnStatus.clear(stage)
	PoisonStatus.clear(stage)
	if not checkpoint():
		stage.hp=0
		stage.stamina=previous.stamina
		stage.stamina_cap=previous.cap
		run.last_rest=previous.last_rest
		run.death_pending=true
		_restore_rest_burn(previous.burn)
		stage.snapshot()
		return
	# Only after the full-health transaction is durable can play resume.
	# Preserve live enemies/projectiles, loot, equipment, position and time.
	stage.revive_after_death()
	death_choice_active=false
	status=""
	_update_hud()
	resume_stage()

func _open_settlement_editor(mode:String)->void:
	if mode not in ["town","village"] or is_instance_valid(settlement_editor):return
	var editor_script:Script=load(SETTLEMENT_EDITOR_PATH)
	if not editor_script:
		_show_pause()
		return
	pause_stage()
	_hide_panel()
	interaction_ctrl_stage=null
	settlement_editor_mode=mode
	settlement_editor=editor_script.new()
	settlement_editor.process_mode=Node.PROCESS_MODE_ALWAYS
	settlement_editor.setup(mode,_close_settlement_editor)
	# A full-screen editor owns its own input, camera and modal panels.
	ui.add_child(settlement_editor)

func _close_settlement_editor(changed:bool)->void:
	if not is_instance_valid(settlement_editor):return
	var edited_mode:=settlement_editor_mode
	settlement_editor.hide()
	settlement_editor.queue_free()
	settlement_editor=null
	settlement_editor_mode=""
	interaction_ctrl_stage=null
	# Refresh the currently frozen local stage in place: the editor is not
	# an admin teleport and must not reshuffle residents or discard the party.
	var refreshed:=true
	if changed and stage is Travel and stage.mode==edited_mode:
		refreshed=stage.reload_settlement_layout()
		if refreshed:checkpoint()
	resume_stage()
	if not refreshed:status="Map saved. Re-enter the settlement to apply it."
	_update_hud()

func _close_map_editor() -> void:
	map_editor.queue_free()
	map_editor = null
	resume_stage()

func escape() -> void:
	if mercy_foe!=null and is_instance_valid(dialog):return
	if loading_floor or is_instance_valid(dialog_rest_fade): return
	if is_instance_valid(surface_camp):
		surface_camp.request_exit()
		return
	if is_instance_valid(settlement_editor):
		settlement_editor.escape()
		return
	if is_instance_valid(map_editor):
		_close_map_editor()
		return
	if is_instance_valid(stage) and stage is Creator:
		if stage.dismiss_prompt(): return
		stage.back_requested.emit()
	elif run.is_empty():
		if is_instance_valid(stage):
			stage.back_requested.emit()
		else:
			_show_slots()
	elif run.hp <= 0:
		return
	elif is_instance_valid(dialog):
		if surface_service in ["cloister_hospital","cloister_orphanage"]:
			_show_town_service("hospital")
			return
		if surface_service=="name_dog":
			_show_hire_menu()
			return
		surface_service = ""
		resume_stage()
	elif is_instance_valid(stage) and stage.has_method("dismiss_prompt") and stage.dismiss_prompt():
		return
	else:
		_show_pause()

# Losing focus is not a second kind of pause. Only active gameplay
# opens the same authoritative menu as Escape; existing menus, creator,
# camp, transitions and outcome dialogs are never dismissed by tab-out.
func pause_on_focus_loss()->void:
	if run.is_empty() or run.hp<=0 or suspended or loading_floor or not is_instance_valid(stage):return
	if stage is Creator or is_instance_valid(dialog) or is_instance_valid(surface_camp) or is_instance_valid(map_editor) or is_instance_valid(settlement_editor) or is_instance_valid(dialog_rest_fade):return
	if _in_floor() and (stage.paused or stage.hp<=0):return
	if stage is Travel and is_instance_valid(stage.prompt_layer):return
	_show_pause()

func _show_pause() -> void:
	pause_stage()
	_panel("Paused")
	_button("Continue", resume_stage)
	_button("Settings", _open_settings.bind(false))
	_button("Navigation", _open_settings.bind(true))
	_button("Save and quit", func():
		if checkpoint():
			_show_slots()
	)

func apply_admin_loadout(look: Dictionary, rolled_arms: Dictionary={}) -> bool:
	if run.is_empty() or run.hp<=0: return false
	# Explicit Admin R loadout transaction only. The randomizer
	# supplies editable arms and pigment; the isolated Sprite Studio never calls this.
	var crest: String=""
	if not rolled_arms.is_empty():
		crest=preload("res://heraldry.gd").register(rolled_arms)
		if crest.is_empty(): return false
	var previous := Store.export_inventory(inventory)
	var previous_profile: Dictionary=run.profile.duplicate(true)
	if not inventory.equip_studio(look): return false
	if not rolled_arms.is_empty():
		run.profile.arms=rolled_arms.duplicate(true)
		run.profile.crest=crest
		_sync_crest()
	if not checkpoint():
		Store.restore_inventory(inventory,previous)
		run.inventory=previous
		run.profile=previous_profile
		return false
	inventory.changed.emit()
	return true

func _open_settings(navigation: bool) -> void:
	_hide_panel()
	tuning.startup = false
	tuning.title.text = "Paused"
	tuning.studio_host=self
	tuning.show_teleports(true)
	if navigation:
		tuning.open_navigation()
	else:
		tuning.show_settings()

func pause_stage() -> void:
	suspended = true
	if _in_floor():
		stage.pause_game()
	elif is_instance_valid(stage):
		stage.process_mode = Node.PROCESS_MODE_DISABLED

func resume_stage() -> void:
	if TownShops.is_merchant(surface_service):
		# Equipment closes over the existing shop; consuming or discarding
		# something there may change its available stock button state.
		_refresh_armorer_stock()
		return
	_hide_panel()
	suspended = false
	if _in_floor():
		stage.resume_game()
	elif is_instance_valid(stage):
		stage.process_mode = Node.PROCESS_MODE_INHERIT

func equipment_allowed() -> bool:
	return not run.is_empty() and not stage is Creator and (not suspended or TownShops.is_merchant(surface_service)) and run.hp > 0

# EQ's explicitly saved preset uses the same durable run checkpoint as a
# purchase. On failure roll back only the preset, not current EQ edits.
func save_quick_loadout(index:int)->bool:
	if run.is_empty() or run.hp<=0 or (_in_floor() and stage.hp<=0): return false
	var previous:Dictionary=inventory.loadouts.duplicate(true)
	if not inventory.save_loadout(index): return false
	if checkpoint(): return true
	inventory.loadouts=previous
	run.inventory=Store.export_inventory(inventory)
	return false

func supplies() -> Dictionary:
	return {"food": run.get("food", 0), "fuel": run.get("fuel", 0),"potion":run.get("potion",0)}

func _quick_pickup()->void:
	if loading_floor or suspended or not _in_floor() or stage.paused or stage.hp<=0 or stage.boss_intro_active(): return
	var spot:=_nearby(true)
	# Alternate pickup keys are deliberately not generic interaction: they
	# must never enter a stair, light a fixture or camp accidentally.
	if not spot.is_empty() and spot[1]=="loot": open_cache(spot[2])

func _input(event:InputEvent)->void:
	if is_instance_valid(settlement_editor):return
	if _in_floor() and stage.boss_intro_active():
		interaction_ctrl_stage=null
		return
	if not (event is InputEventKey or event is InputEventMouseButton) or event.is_echo(): return
	var key_code:int=(event.physical_keycode if event.physical_keycode!=0 else event.keycode) if event is InputEventKey else 0
	var clean_chord:bool=(not event.ctrl_pressed or key_code==KEY_CTRL) and (not event.alt_pressed or key_code==KEY_ALT) and (not event.meta_pressed or key_code==KEY_META)
	if stage is World and Bindings.pressed(event,"encounter") and clean_chord and (not event.shift_pressed or key_code==KEY_SHIFT):
		if not stage.editing and not suspended and not is_instance_valid(stage.prompt_layer):
			_show_encounter_choices.call_deferred()
			get_viewport().set_input_as_handled()
		return
	# Q is a contextual mount interaction before its ordinary pickup alias.
	if Bindings.pressed(event,"dismount") and clean_chord and (not event.shift_pressed or key_code==KEY_SHIFT):
		var outdoor_ready:bool=_in_encounter() and not stage.paused and stage.hp>0
		var settlement_ready:bool=stage is Travel and stage.mode in ["town","village"] and not run.is_empty() and run.hp>0 and stage.can_process()
		if not suspended and not is_instance_valid(dialog) and (outdoor_ready or settlement_ready) and stage.can_toggle_mount():
			interaction_ctrl_stage=null
			if stage.toggle_mount():
				checkpoint()
				get_viewport().set_input_as_handled()
				return
	if not Bindings.matches(event,"interact"):
		if event.is_pressed(): interaction_ctrl_stage=null
		if Bindings.pressed(event,"pickup") and clean_chord:
			if not suspended and _in_floor() and not stage.paused and stage.hp>0:
				_quick_pickup.call_deferred()
				get_viewport().set_input_as_handled()
		return
	# The primary interaction remains a standalone tap. With the default
	# physical Left Ctrl, chords cancel and Right Ctrl never interacts.
	if event.is_pressed():
		if not suspended and _in_floor() and not stage.paused and stage.hp>0 and clean_chord and (not event.shift_pressed or key_code==KEY_SHIFT):
			interaction_ctrl_stage=stage
		else: interaction_ctrl_stage=null
		return
	var armed:=is_instance_valid(interaction_ctrl_stage) and interaction_ctrl_stage==stage
	interaction_ctrl_stage=null
	if armed and not suspended and _in_floor() and not stage.paused and stage.hp>0:
		_interact.call_deferred(true)
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or suspended or not _in_floor() or stage.hp <= 0 or stage.boss_intro_active():
		return
	match Bindings.action_for(event,["camp","survey"]):
		"camp":
			if _in_encounter():_start_surface_camp.call_deferred()
			else:_start_dungeon_camp.call_deferred()
		"survey":
			if _in_encounter():return
			_show_survey()
		_: return
	get_viewport().set_input_as_handled()

func _hide_panel() -> void:
	if not encounter_preview.is_empty():
		encounter_preparation.cancel_ground()
		encounter_idle_preview.clear()
	pending_encounter_choice=null
	encounter_preview.clear()
	surface_service = ""
	if is_instance_valid(dialog):
		dialog.hide()
		dialog.queue_free()
		dialog = null

func _panel(title: String) -> void:
	_hide_panel()
	var panel:=SlotPanel.make(ui,title)
	dialog=panel.dialog
	content=panel.content
	error_label=panel.error_label

func _label(words: String) -> Label:
	return SlotPanel.label(content,words)

func _style_label(label: Label) -> void:
	label.add_theme_font_override("font", face)
	label.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	label.add_theme_font_size_override("font_size",18)
	label.add_theme_color_override("font_color", PARCHMENT)

func _button(words: String, action: Callable) -> Button:
	return SlotPanel.button(content,words,action)

func _message(words: String) -> void:
	status = words
	if is_instance_valid(dialog) and is_instance_valid(error_label):
		error_label.text = words
		error_label.show()

func _cue(key:String) -> void:
	if is_inside_tree():get_tree().call_group("soundscape","play",key,-14.)
