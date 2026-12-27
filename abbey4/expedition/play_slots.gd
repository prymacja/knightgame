extends CanvasLayer
## Read-only title slot shell. Heavy scripts are compiled on the main
## thread in bounded stages after the first actual visible frame. A prior
## threaded script graph experiment leaked engine-owned RefCounteds.
const Store=preload("res://expedition/run_store.gd")
const SlotPanel=preload("res://expedition/slot_panel.gd")
const EXPEDITION_PATH:="res://expedition/expedition.gd"
const PREPARATION:Array[String]=[
	"res://blade.gd", "res://iron_rig.gd", "res://garment_art.gd", "res://devotional_pose.gd",
	"res://angel_art.gd", "res://clerical_hand_art.gd", "res://censer_swing_art.gd",
	"res://fine_cloth_art.gd", "res://lute_art.gd", "res://cynocephalus_art.gd", "res://bascinet_art.gd",
	"res://decorative_hat_art.gd", "res://jewelry_art.gd", "res://cape_art.gd", "res://cloak_art.gd",
	"res://fine_armor_art.gd", "res://surcoat_art.gd", "res://throwables.gd", "res://pole_weapon_art.gd",
	"res://studio_hair_beard_art.gd", "res://wardrobe.gd", "res://bandit_body_rig.gd",
	"res://expedition/follower_visual_rig.gd", "res://bandit_enemy.gd", "res://skeleton_enemy.gd",
	"res://expedition/layout.gd", "res://horse_art.gd", "res://female_studio_rig.gd", "res://elderly_studio_rig.gd",
	"res://settlement_population.gd", "res://expedition/follower_roster.gd",
	"res://settlement_layout.gd", "res://surface_party.gd", "res://travel_view.gd",
	"res://world_view.gd", "res://village_view.gd", "res://arms_composer.gd",
	"res://heraldry_studio.gd", "res://character_creator.gd", EXPEDITION_PATH]
const IDLE_GRACE:=.20
# Several tiny roots may share a frame, but once the budget is spent,
# yield to input and the real presentation. A single GDScript compile
# is atomic and may overrun this soft budget.
const PREPARATION_BUDGET_USEC:=16000
signal menu_requested
signal slot_requested(action:String,slot:int)
var store:=Store.new()
var dialog:CenterContainer
var content:VBoxContainer
var choices:Array[Button]=[]
var visible_summaries:Array[Dictionary]=[]
var pending:Dictionary={}
var prepared:Array[Resource]=[]
var script_index:=0
var expedition_script:Script
var shown:=false
var focused:=true
var idle_elapsed:=0.
var max_step_usec:=0
var submitted:=false
var closed:=false
var preparation_failed:=false

func _ready()->void:
	layer=3
	refresh()
	_after_first_frame.call_deferred()

func _after_first_frame()->void:
	await get_tree().process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
	if not closed:shown=true

func refresh()->void:
	if is_instance_valid(dialog):
		dialog.hide();dialog.queue_free()
	var panel:=SlotPanel.make(self,"Play")
	dialog=panel.dialog;content=panel.content
	visible_summaries=store.slot_summaries()
	choices=SlotPanel.rows(content,store,_request.bind("new"),_request.bind("resume"),_return_to_menu,visible_summaries)

func _request(slot:int,action:String)->void:
	if closed or not pending.is_empty() or submitted or not focused:return
	var summary:Dictionary=store.slot_summaries()[slot-1]
	if summary!=visible_summaries[slot-1] or (action=="new" and not summary.is_empty()) or (action=="resume" and (summary.is_empty() or not store.supported(summary))):
		refresh();return
	pending={"action":action,"slot":slot,"summary":summary}
	preparation_failed=false
	for choice in choices:choice.disabled=true

func _input(event:InputEvent)->void:
	# Speculation begins only after the visitor stops moving/selecting
	# controls. A committed choice proceeds regardless of pointer motion.
	if event is InputEventMouseMotion or event.is_pressed():idle_elapsed=0.

func _process(dt:float)->void:
	if closed or not shown or not focused:return
	if expedition_script==null:
		idle_elapsed+=dt
		if pending.is_empty() and (idle_elapsed<IDLE_GRACE or preparation_failed):return
		var started:=Time.get_ticks_usec()
		while script_index<PREPARATION.size():
			var path:String=PREPARATION[script_index]
			var step_started:=Time.get_ticks_usec()
			var resource:Resource=load(path)
			var elapsed:=Time.get_ticks_usec()-step_started
			if OS.has_environment("KNIGHTGAME_PLAY_SLOT_TRACE"):print("PLAY_SLOT_PREP ",path," ",elapsed/1000.," ms")
			if resource==null or (path==EXPEDITION_PATH and (not resource is Script or not resource.can_instantiate())):
				# Retain a usable menu rather than leaving a selected slot stuck.
				preparation_failed=true;cancel_selection();idle_elapsed=0.;return
			prepared.append(resource)
			script_index+=1
			if script_index==PREPARATION.size():expedition_script=resource as Script
			if Time.get_ticks_usec()-started>=PREPARATION_BUDGET_USEC:break
		max_step_usec=maxi(max_step_usec,Time.get_ticks_usec()-started)
		return
	if pending.is_empty() or submitted:return
	# The save may have changed while resources prepared. Never open a
	# different identity or overwrite a newly occupied slot on stale input.
	if store.slot_summaries()[int(pending.slot)-1]!=pending.summary:
		cancel_selection();return
	submitted=true
	slot_requested.emit(str(pending.action),int(pending.slot))

func cancel_selection()->void:
	pending.clear();submitted=false;refresh()

func escape()->void:
	# Escape previously refreshed the Play list without leaving the title
	# route; while a selection prepares, the same action cancels it.
	cancel_selection()

func focus_changed(value:bool)->void:
	focused=value
	if not focused and not pending.is_empty():cancel_selection()

func _return_to_menu()->void:
	if closed:return
	closed=true
	pending.clear()
	menu_requested.emit()

func close()->void:
	closed=true;pending.clear();prepared.clear();expedition_script=null
	if is_instance_valid(dialog):dialog.hide()
