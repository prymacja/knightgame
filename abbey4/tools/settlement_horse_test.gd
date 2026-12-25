extends SceneTree
# Exercise real expedition input, saved stage transitions, and rendered
# material/lighting buffers; never use the player's original save.
const HorseArt=preload("res://horse_art.gd")
const Drive=preload("res://horse_drive.gd")
const Wild=preload("res://expedition/wilderness_floor.gd")
const Bindings=preload("res://input_bindings.gd")
const Calendar=preload("res://expedition/run_calendar.gd")
var checks:=0
var failures:=0
var out:=""
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func settle()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func key(code:int,pressed:bool)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=pressed
	event.shift_pressed=pressed and code==KEY_SHIFT
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func tap(code:int)->void:
	key(code,true)
	key(code,false)
func visible_frame(stage,label:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage.queue_redraw()
	await settle()
	root.get_texture().get_image().save_png(out.path_join(label+".png"))

# Find a ground position dynamically because settlement residents are
# genuinely rerolled on entry even under a fixed campaign seed.
func safe_start(stage)->Vector2:
	var area:Rect2=stage._walking_bounds()
	for y in range(ceili(area.position.y+80),floori(area.end.y-100),36):
		for x in range(ceili(area.position.x+100),floori(area.end.x-100),36):
			var at:=Vector2(x,y)
			var clear:=true
			for actor:Dictionary in stage.inhabitants.actors:
				if actor.position.distance_to(at)<80.:clear=false;break
			if not clear or not stage._scenery_clear(at,at,true,stage.facing):continue
			stage.player=at
			if stage.can_toggle_mount() and stage._dismount_position().y>at.y:return at
	return Vector2.INF

func audit_settlement(demo,place:String)->void:
	demo.run.minutes=720.
	demo._open_surface(place,Vector2(630,550))
	await settle()
	var stage=demo.stage
	stage.set_process(false)
	stage.facing=Vector2.RIGHT
	var origin:=safe_start(stage)
	check(origin.is_finite() and stage.uses_horse() and stage.mount_action_hint()=="Q to dismount",place+" has mounted contextual input")
	if not origin.is_finite():return
	await visible_frame(stage,place+"-mounted")
	tap(KEY_Q)
	await settle()
	check(demo.stage==stage and not stage.uses_horse() and stage.parked_mount==origin and stage.player!=origin and stage.mount_action_hint()=="Q to Mount",place+" Q parks exactly one horse and steps off without service entry")
	check(stage.player.y>origin.y and stage.player.distance_to(origin)>=43.9 and stage._foot_clear(stage.player),"Visible near-flank dismount clears scenery and exact resident anatomy in "+place)
	check(stage.parked_mount_delay==Drive.GRAZE_DELAY and stage.inhabitants.player_contact_radius==stage.inhabitants.PLAYER_RADIUS and stage.followers.lead_gap==0.,place+" standing delay and on-foot resident/follower contact")
	check(stage.inhabitants._blocked(origin),place+" parked horse blocks resident ground without becoming contagious")
	await visible_frame(stage,place+"-dismounted")
	# Walking farther from the horse makes the detached silhouette easy
	# to inspect, then return to the same legal landing for remount.
	var landing:Vector2=stage.player
	key(KEY_S,true)
	stage._process(.18)
	key(KEY_S,false)
	await visible_frame(stage,place+"-on-foot")
	stage.player=landing
	stage._process(Drive.GRAZE_DELAY)
	check(stage.parked_mount_delay==0.,place+" starts grazing only after real delay")
	await visible_frame(stage,place+"-grazing")
	# Walking toward the parked horse must stop at its footprint.
	var toward:Vector2=stage.player.direction_to(origin)
	var direction:=KEY_W if toward.y<-.5 else KEY_S if toward.y>.5 else KEY_D if toward.x>.5 else KEY_A
	key(direction,true)
	stage._process(.20)
	key(direction,false)
	check(stage._parked_gap(stage.player)>=Drive.SETTLEMENT_BODY_RADIUS+stage.inhabitants.PLAYER_RADIUS-.02,place+" normal movement cannot pass through parked horse")
	var off_position:Vector2=stage.player
	var off_mount:Vector2=stage.parked_mount
	stage.player=stage._safe_position(off_mount+Vector2(300,0))
	if stage.player.distance_to(off_mount)<=Drive.REMOUNT_RANGE:stage.player=stage._safe_position(off_mount+Vector2(-300,0))
	tap(KEY_Q)
	await settle()
	check(not stage.uses_horse() and stage.parked_mount==off_mount and stage.mount_action_hint().is_empty(),place+" Q cannot remount from far away")
	stage.player=off_position
	stage.parked_mount_delay=1.5
	var saved_ok:bool=demo.checkpoint()
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved_ok and saved.get("settlement_mount",{}).get("position")==off_mount and saved.get("settlement_mount",{}).get("location")==place,place+" parked local state is saved")
	demo._restore_location()
	await settle()
	stage=demo.stage
	stage.set_process(false)
	check(not stage.uses_horse() and stage.parked_mount==off_mount and stage.player==off_position and stage.parked_mount_delay>1.3 and stage.horse_coat=="grey",place+" resume preserves parked horse, exact player position, delay and coat")
	check(stage.inhabitants._blocked(off_mount),place+" regenerated residents respect restored horse capsule")
	# Pause must not consume the shared Q alias as a mount command.
	demo.pause_stage()
	tap(KEY_Q)
	await settle()
	check(not stage.uses_horse(),place+" pause prevents horse input")
	demo.resume_stage()
	stage.set_process(false)
	tap(KEY_Q)
	await settle()
	check(stage.uses_horse() and stage.player==off_mount and not stage.parked_mount.is_finite() and not demo.run.has("settlement_mount") and stage.inhabitants.player_contact_radius==Drive.SETTLEMENT_BODY_RADIUS,place+" remount consumes parked mount and restores mounted collision")
	await visible_frame(stage,place+"-remounted")
	var all_headings:=true
	origin=safe_start(stage)
	for heading in range(8):
		stage.facing=Vector2.from_angle(heading*TAU/8.)
		stage.player=origin
		var candidate:Vector2=stage._dismount_position()
		all_headings=all_headings and candidate.is_finite() and stage._foot_clear(candidate) and Drive.settlement_gap(candidate,origin,stage.facing)>=Drive.SETTLEMENT_BODY_RADIUS+stage.inhabitants.PLAYER_RADIUS and stage._clear_mount_link(origin,candidate)
	check(all_headings,place+" all eight facing directions find clear projected foot placement")
	stage.facing=Vector2.RIGHT
	# The supported modifier remap must still work in settlements.
	var old:=Bindings.bindings().duplicate(true)
	var remap_ok:=Bindings.set_slot("sneak",0,[KEY_J,0]).is_empty() and Bindings.set_slot("dismount",0,[KEY_SHIFT,0]).is_empty()
	tap(KEY_SHIFT)
	await settle()
	var parked_with_shift:bool=not stage.uses_horse()
	tap(KEY_SHIFT)
	await settle()
	check(remap_ok and parked_with_shift and stage.uses_horse(),place+" remapped Shift dismounts and remounts without false modifier chord")
	Bindings.load_saved(old)
	# Exact boundary positions are legal on the old settlement surface.
	var edge:Vector2=stage._safe_position(stage._walking_bounds().position+Vector2(20,300),true,Vector2.DOWN,stage.player)
	stage.restore_parked_mount({"position":edge,"heading":Vector2.DOWN,"graze_delay":1.})
	check(stage.parked_mount==edge and stage._scenery_clear(edge,edge,true,Vector2.DOWN),place+" exact valid boundary parking survives saved restoration")

func apply_sky(demo,stage,minutes:float,label:String)->Dictionary:
	demo.run.minutes=minutes
	stage._process(0.)
	stage.painting.queue_redraw()
	await settle()
	if DisplayServer.get_name()=="headless":return {}
	root.get_texture().get_image().save_png(out.path_join(label+".png"))
	var tags:Image=stage.surface_buffer.get_texture().get_image()
	var lit:Image=stage.lit.get_texture().get_image()
	var sum:=Vector3.ZERO
	var total:=0
	var max_luma:=0.
	for y in tags.get_height():
		for x in tags.get_width():
			var tag:=roundi(tags.get_pixel(x,y).b*255.)
			if tag<48 or tag>52:continue
			var c:=lit.get_pixel(x,y)
			sum+=Vector3(c.r,c.g,c.b)
			total+=1
			max_luma=maxf(max_luma,c.get_luminance())
	var mean:=sum/maxi(1,total)
	print("Horse receiver sample ",label," cells=",total," mean=",mean," max_luminance=",max_luma)
	return {"count":total,"mean":mean,"max":max_luma}
func audit_lighting(demo)->void:
	var encounter:Dictionary={"seed":42,"terrain":"plains","approach":Vector2.RIGHT,"return_position":Vector2(100,100),"return_zoom":1,"state":Wild.new_state()}
	demo.run.minutes=720.
	demo._enter_wilderness(encounter,"entry")
	await settle()
	var stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	stage.mouse_in_window=false
	stage.player=stage.plan.bounds.get_center()
	stage.horse_drive.reset(Vector2.RIGHT)
	stage.direction=Vector2.RIGHT
	stage.settings.distance=16.
	stage.zoom_distance=-1.
	stage._set_distance(1.)
	# Keep the time sweep fixed to the same mounted pose and visible material
	# while the actual main light pass applies seasonal sky changes.
	var noon:=await apply_sky(demo,stage,720.,"arena-mounted-noon")
	var dusk:=await apply_sky(demo,stage,Calendar.at_solar_minute(0.,1020.),"arena-mounted-dusk")
	var midnight:=await apply_sky(demo,stage,0.,"arena-mounted-midnight")
	check(stage.player_mounted() and stage.light.get_shader_parameter("horse_ground")==stage.player.snapped(Vector2(2,2)), "Horse ground lighting anchor is independent of rider")
	if DisplayServer.get_name()!="headless":
		check(noon.count>250 and noon.count==dusk.count and dusk.count==midnight.count,"Actual horse pixels share independent material tag in all three sky states")
		check(noon.mean.length()>dusk.mean.length() and dusk.mean.length()>midnight.mean.length() and midnight.mean.z>midnight.mean.x+.025,"Horse visibly dims from noon to dusk to blue moonlight")
	# Independent receiver, not the hero's body-attached self light.
	demo.inventory.add_to_backpack("lantern")
	demo.inventory.move("lantern","accessories")
	demo.inventory.lantern_enabled=true
	var lamp:=await apply_sky(demo,stage,0.,"arena-mounted-lamp")
	if DisplayServer.get_name()!="headless":
		check(lamp.count>250 and lamp.mean.x>midnight.mean.x+.03 and lamp.mean.x-lamp.mean.z>midnight.mean.x-midnight.mean.z+.06,"The real carried lamp warms nearby horse pigment at midnight")
	stage.inventory.lantern_enabled=false
	stage.player=stage._safe_mount_entry(stage.player)
	# Search an actual free region if a seeded tree occupies a safe exit.
	stage.enemies.clear()
	check(stage.toggle_mount(),"Actual wilderness dismount remains functional")
	if not stage.parked_horse:return
	var parked:Vector2=stage.parked_position
	var standing:Dictionary=stage.parked_pose()
	check(standing.material==HorseArt.MATERIAL and standing.shadow_sheet==HorseArt.COLOR,"Standing delay uses standing pigment, material and solar silhouette")
	stage.parked_graze_delay=0.
	var grazing:Dictionary=stage.parked_pose()
	check(grazing.material==HorseArt.GRAZING_MATERIAL and grazing.shadow_sheet==HorseArt.GRAZING,"Grazing retains its own exact material and solar silhouette")
	stage.player=parked+Vector2(100.,0.)
	var parked_day:=await apply_sky(demo,stage,720.,"arena-parked-noon")
	var parked_night:=await apply_sky(demo,stage,0.,"arena-parked-midnight")
	check(stage.light.get_shader_parameter("horse_ground")==parked.snapped(Vector2(2,2)) and stage.light.get_shader_parameter("horse_ground")!=stage.player,"Parked horse receives light at its own ground anchor")
	if DisplayServer.get_name()!="headless":
		check(parked_day.count>250 and parked_day.count==parked_night.count and parked_day.mean.length()>parked_night.mean.length() and parked_night.mean.z>parked_night.mean.x+.025,"Parked grazing horse also follows independent day and night shade")
	# A rider several hundred units away cannot trigger the horse's own
	# self-light. Both captures retain the same camera and grazing frame.
	stage.player=parked+Vector2(370.,0.)
	var far_off:=await apply_sky(demo,stage,0.,"arena-parked-distant-dark")
	stage.inventory.lantern_enabled=true
	var far_on:=await apply_sky(demo,stage,0.,"arena-parked-distant-lamp")
	if DisplayServer.get_name()!="headless":
		check(far_off.count>250 and far_off.count==far_on.count and (far_off.mean-far_on.mean).length()<.025,"Distant hero wick cannot give the parked horse false self illumination")

func run()->void:
	out=OS.get_temp_dir().path_join("knight-settlement-horse-audit")
	DirAccess.make_dir_recursive_absolute(out)
	Bindings.reset()
	change_scene_to_file("res://game_flow.tscn")
	await settle()
	var flow=current_scene
	flow.open_destination("expedition")
	await settle()
	var demo=flow.active
	demo.store.directory="user://settlement-horse-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	demo.set_process(false)
	demo.run.horse_owned=true
	demo.run.horse_coat="grey"
	await audit_settlement(demo,"town")
	demo.run.village_id="west"
	await audit_settlement(demo,"village")
	demo._open_surface("world",Vector2(1136,1066))
	await settle()
	check(demo.stage.uses_horse() and not demo.run.has("settlement_mount"),"Fresh overland transition gathers the owned mount")
	await audit_lighting(demo)
	print("Settlement horse audit: ",checks," checks, ",failures," failures. Screenshots in ",out)
	quit(failures)
