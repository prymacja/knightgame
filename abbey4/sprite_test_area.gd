extends "res://travel_view.gd"

# Isolated full-screen variant of the provisional Town movement area.
# No inventory, expedition, game-flow host, enemies or save callbacks exist.
signal return_to_studio
signal return_to_game
const HumanDeathMotion=preload("res://human_fall_motion.gd")
const Devotion=preload("res://devotional_pose.gd")
const CenserSwingArt=preload("res://censer_swing_art.gd")
const CenserSwing=preload("res://censer_swing.gd")
const LuteArt=preload("res://lute_art.gd")
const CynIdle=preload("res://cynocephalus_art.gd")
const AngelArt=preload("res://angel_art.gd")
const Aetherial=preload("res://aetherial_art.gd")
var preview_aetherial:=-1
const AngelLight=preload("res://angel_light.gd")
const Cut=preload("res://blade.gd")
const EnemyRig=preload("res://enemy_studio_rig.gd")
const Kind=preload("res://enemy_kind.gd")
const Chief=preload("res://dog_chieftain.gd")
const ToadTongue=preload("res://toad_tongue.gd")
const ATTACK_CLIPS:=Cut.CLIPS+["Jab"]
const JUMP_TIME:=.54
# Camera-only integer zoom, not an asset or native-pixel rescale.
const TEST_CAMERA_ZOOM:=2.
const TEST_EXTENT:=MAP_SIZE/TEST_CAMERA_ZOOM
var preview_model
var female:=false
var devotional_male:=false
var angel_preview:=false
var pending_wing_action:=""
var elderly:=false
var horse_preview:=false
var leper:=false
var civilian:=false
var enemy_preview:=false
var bandit_preview:=false
var skeleton_preview:=false
var enemy_move_clock:=0.
var enemy_action:=""
var enemy_pending_action:=""
var enemy_action_elapsed:=0.
var enemy_action_duration:=0.
var enemy_action_facing:=Vector2.RIGHT
var enemy_down:=false
var enemy_mark:=Vector2.ZERO
var posed_rest:=""
var rest_elapsed:=0.
var attack_bindings_down:Dictionary={}
var preview_censer_buttons:Dictionary={}
var preview_censer_time:=-1.
var preview_censer_hand:=""
var preview_censer_axis:=Vector2.RIGHT
var test_return_buttons:Array[Button]=[]
var test_settings:Dictionary={}
var preview_texture:Texture2D
var idle_shadow_image:Image
var idle_shadow_models:Dictionary={}
var idle_shadow_records:Dictionary={}
var pose_clip:="Idle"
var pose_frame:=0
var attack_left:=0.
var attack_duration:=0.
var attack_hold:=0.
var attack_alternate:=false
var attack_cut:=0
var slash_index:=0
var tap_left:=0.
var attack_facing:=Vector2.RIGHT
var jump_left:=0.
var jump_duration:=JUMP_TIME
var jump_axis:=Vector2.DOWN
var praying:=false
var guard_held:=false
var move_clock:=0.
var active_weapon:=""
# Same root logical event that draws the custom reticle. Device polling
# can return a stale pre-adjustment position at non-default gain.
var aim_local:=Vector2.ZERO
var aim_valid:=false

func configure_preview(source,body_type:String,settings:Dictionary)->void:
	female=body_type=="female"
	devotional_male=body_type in ["male","angel"]
	angel_preview=body_type=="angel"
	pending_wing_action=""
	elderly=body_type=="elderly"
	horse_preview=body_type=="horse"
	leper=body_type=="leper"
	enemy_preview=body_type in EnemyRig.ENEMIES and body_type!="skeleton"
	bandit_preview=body_type=="bandit"
	skeleton_preview=body_type=="skeleton"
	civilian=female or elderly or horse_preview or leper
	attack_bindings_down.clear()
	preview_model=source.get_script().new()
	preview_model.look=preload("res://studio_appearance.gd").copy_look(source.look)
	if angel_preview:preview_model.look.wing_open=false
	if enemy_preview:preview_model.motions()
	if not civilian and not enemy_preview:
		preview_model.lantern_mounted=false
		preview_model.lantern_lit=source.lantern_lit
		preview_model.set_sword_tattering(float(source.sword_tatter_percent)/100.)
		for item in [preview_model.look.right_arm,preview_model.look.left_arm]:
			if (item in EquipmentData.WEAPON_HANDS and item not in EquipmentData.LOCKED) or item=="torch": active_weapon=item; break
	test_settings=settings.duplicate(true)
	player=TEST_EXTENT*Vector2(.5,.60)
	pose_clip="Idle"

func _ready()->void:
	# Reuse Town's fixed 1280x720 map, native foot anchor, movement binding
	# reader and nearest-filtered drawing. Empty stage: no land or shop POIs.
	mode="world"
	super._ready()
	mode="test"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var header:=HBoxContainer.new()
	add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_left=34.
	header.offset_right=-34.
	header.offset_top=24.
	header.offset_bottom=64.
	header.add_theme_constant_override("separation",16)
	header.theme=MenuTheme.make(17)
	var title:=Label.new()
	title.text="Sprite Studio  /  Test area"
	MenuTheme.heading(title,30)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(title)
	for pair in [["Return to Studio",func(): return_to_studio.emit()],["Return to game",func(): return_to_game.emit()]]:
		var button:=Button.new()
		button.text=pair[0]
		button.custom_minimum_size=Vector2(196,42)
		button.pressed.connect(pair[1])
		header.add_child(button)
		test_return_buttons.append(button)
	_add_action_buttons()
	queue_redraw()

func _process(_dt:float)->void:
	# Town's ordinary movement/POIs never run in this isolated variant.
	pass

func _physics_process(dt:float)->void:
	advance_preview(dt,_motion(),not civilian and Bindings.held("guard"),not civilian and not attack_bindings_down.is_empty())

func _aim()->Vector2:
	if not aim_valid or size.x<=0. or size.y<=0.: return facing
	var cursor:=aim_local*TEST_EXTENT/size
	# Match gameplay's body-centred aim, not the actor's ground foot.
	var origin:=player-Vector2(0.,30.)
	return origin.direction_to(cursor) if origin.distance_to(cursor)>3. else facing

func _begin_attack(alternate:=false)->void:
	if enemy_preview or bandit_preview:
		if enemy_preview and Kind.passive(preview_model.look.entity):return
		var attack:String="Stab" if enemy_preview and preview_model.look.entity=="dog_chieftain" and alternate else preview_model.action() if enemy_preview else "Jab" if active_weapon=="spear" else "Across"
		if enemy_preview or not active_weapon.is_empty():request_enemy_action(attack)
		return
	if civilian or active_weapon.is_empty() or posed_rest=="Fall" or (skeleton_preview and posed_rest=="Reanimate"): return
	attack_alternate=alternate
	attack_cut=Cut.attack_cut(active_weapon,alternate,slash_index)
	attack_duration=Cut.attack_duration(active_weapon,alternate)
	attack_left=attack_duration
	attack_hold=0.
	attack_facing=_aim()
	pending_wing_action=""
	posed_rest=""
	praying=false

func _preview_censer_hand()->String:
	if preview_model==null or civilian or enemy_preview or bandit_preview:return ""
	for hand in ["right_arm","left_arm"]:
		if preview_model.look.get(hand,"")=="censer":return hand
	return ""

func _preview_censer_action()->String:
	return "" if _preview_censer_hand().is_empty() else "attack" if active_weapon.is_empty() else "guard"

func _preview_censer_begin()->void:
	var hand:=_preview_censer_hand()
	if hand.is_empty() or preview_censer_time>=0. or attack_left>0. or attack_hold>0. or jump_left>0.:return
	preview_censer_hand=hand
	preview_censer_axis=CenserSwingArt.native_axis(_aim())
	preview_censer_time=0.
	posed_rest="";praying=false;pending_wing_action="";guard_held=false
	ease.reset()

func _attack_press()->void:
	if _preview_censer_action()=="attack":_preview_censer_begin();return
	if preview_censer_time>=0.:return
	if enemy_preview or bandit_preview:
		_begin_attack()
		return
	if civilian or active_weapon.is_empty(): return
	var speed:=float(test_settings.get("attack_speed",1.))
	if attack_left<=0. and attack_hold<=0.:
		_begin_attack()
		tap_left=.30/maxf(1.,speed)
	elif tap_left>0. and not attack_alternate and attack_left>Cut.release_time(active_weapon):
		var used:=attack_duration-attack_left
		attack_alternate=true
		attack_cut=Cut.attack_cut(active_weapon,true,slash_index)
		attack_duration=Cut.attack_duration(active_weapon,true)
		attack_left=attack_duration-minf(used,attack_duration-Cut.release_time(active_weapon)-.04)
		if active_weapon not in ["mace","spear","halberd","battle_axe"]: attack_left=minf(attack_left,.34)
		tap_left=0.

func _release_attack(event:InputEvent)->void:
	if Bindings.matches(event,"attack") and not event.is_pressed() and not event.is_echo():
		attack_bindings_down.erase(str(Bindings.token(event)))

func _attack_edge(event:InputEvent,allow_start:=true)->void:
	if event.is_pressed():
		var first:=attack_bindings_down.is_empty()
		if not first or allow_start:
			attack_bindings_down[str(Bindings.token(event))]=true
		if first and allow_start: _attack_press()
	else:
		_release_attack(event)

func _input(event:InputEvent)->void:
	if AtEase.activity(event): ease.reset()
	if not is_visible_in_tree(): return
	if event is InputEventMouse:
		aim_local=get_global_transform_with_canvas().affine_inverse()*event.position
		aim_valid=Rect2(Vector2.ZERO,size).has_point(aim_local)
	if event.is_echo():return
	var censer_action:=_preview_censer_action()
	var token:=str(Bindings.token(event))
	if not event.is_pressed() and preview_censer_buttons.has(token):
		preview_censer_buttons.erase(token);return
	var censer_event:bool=not censer_action.is_empty() and Bindings.matches(event,censer_action)
	if not censer_event and not Bindings.matches(event,"attack"):return
	# Match live first-down/last-up behavior. Mouse events over return
	# controls remain ordinary GUI clicks, not preview attacks.
	var over_return:=false
	if event is InputEventMouseButton:
		for button in test_return_buttons:
			if button.get_global_rect().has_point(event.position): over_return=true; break
	if censer_event:
		if event.is_pressed() and not over_return:
			if preview_censer_buttons.is_empty():_preview_censer_begin()
			preview_censer_buttons[token]=true
		if not over_return and event.is_pressed():get_viewport().set_input_as_handled()
		return
	if preview_censer_time>=0. and event.is_pressed():return
	_attack_edge(event,not over_return)
	if not over_return and event.is_pressed(): get_viewport().set_input_as_handled()

func _notification(what:int)->void:
	super._notification(what)
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_MOUSE_EXIT]:
		attack_bindings_down.clear()
		preview_censer_buttons.clear()
		aim_valid=false
		tap_left=0.

func _unhandled_input(event:InputEvent)->void:
	if Bindings.pressed(event,"camp"):
		if enemy_preview:
			if "Reanimate" in preview_model.motions():request_enemy_action("Reanimate")
		elif bandit_preview or leper:pass
		elif skeleton_preview:_trigger_pose_button("Reanimate")
		elif horse_preview:posed_rest="" if posed_rest=="Graze" else "Graze"
		elif elderly:posed_rest="" if posed_rest=="Sit" else "Sit"
		elif attack_left<=0. and jump_left<=0.:
			posed_rest="";pending_wing_action="";praying=not praying
		get_viewport().set_input_as_handled()
	elif Bindings.matches(event,"attack") and not event.is_echo():
		_attack_edge(event)
		get_viewport().set_input_as_handled()
	elif Bindings.pressed(event,"dodge"):
		if enemy_preview:
			if preview_model.look.entity=="dog_chieftain":request_enemy_action("Dash")
			elif "Step" in preview_model.motions():request_enemy_action("Step")
		elif not bandit_preview and not civilian and jump_left<=0.:
			jump_duration=JUMP_TIME/float(test_settings.get("jump_speed",1.))
			jump_left=jump_duration
			var motion:=_motion()
			jump_axis=motion if motion!=Vector2.ZERO else facing
			praying=false
		get_viewport().set_input_as_handled()

func _attack_phase()->float:
	if attack_hold>0.: return .705
	var release:=Cut.release_time(active_weapon)
	if attack_left>release: return .285*(attack_duration-attack_left)/maxf(.001,attack_duration-release)
	if attack_cut==Cut.THRUST: return .285+.715*(1.-attack_left/release)
	var t:=1.-attack_left/release
	return lerpf(.286,.705,smoothstep(0.,.36,t)) if t<.36 else lerpf(.705,.999,smoothstep(.36,1.,t))

func advance_preview(dt:float,motion:Vector2,guard:bool,holding_attack:bool)->void:
	if preview_model==null: return
	if enemy_preview or bandit_preview:
		advance_enemy(dt,motion,guard,holding_attack)
		return
	if leper:
		elapsed+=dt
		if posed_rest=="Fall":
			rest_elapsed+=dt;pose_clip="Fall";pose_frame=preload("res://death_presentation.gd").human_frame(rest_elapsed)
			queue_redraw();return
		is_walking=motion.length_squared()>.01
		if aim_valid:facing=_aim()
		elif is_walking:facing=motion.normalized()
		var variant:int=preview_model.look.variant
		var speed:=17.5 if variant<3 else 63. if variant<6 else 12.5
		var cadence:=6. if variant in [3,4,5] else 4.5
		player=(player+motion*speed*dt).clamp(Vector2(50,85),Vector2(TEST_EXTENT.x-50,TEST_EXTENT.y-28))
		pose_clip="Walk" if is_walking else "Idle"
		if is_walking:move_clock+=dt
		pose_frame=posmod(floori(move_clock*cadence),8) if is_walking else posmod(floori(elapsed*1.7),4)
		queue_redraw()
		return
	if horse_preview:
		elapsed+=dt
		if posed_rest=="Fall":
			if motion!=Vector2.ZERO and rest_elapsed>=1.5:posed_rest=""
			else:
				rest_elapsed+=dt;pose_clip="Fall";pose_frame=mini(11,floori(rest_elapsed*8.))
				queue_redraw();return
			pose_clip="Idle"
		is_walking=motion!=Vector2.ZERO
		if is_walking:facing=motion
		elif aim_valid:facing=_aim()
		var slow:=Bindings.held("sneak")
		var step:=motion*(72. if slow else 155.)*dt
		player=(player+step).clamp(Vector2(50,85),Vector2(TEST_EXTENT.x-50,TEST_EXTENT.y-28))
		horse_phase=fposmod(horse_phase+step.length()/HorseDrive.STRIDE_DISTANCE,1.)
		if is_walking:posed_rest=""
		if HorseArt.ACTION_FRAMES.has(posed_rest):
			rest_elapsed+=dt
			pose_frame=mini(int(HorseArt.ACTION_FRAMES[posed_rest])-1,floori(rest_elapsed*float(HorseArt.ACTION_FPS[posed_rest])))
			pose_clip=posed_rest
			if rest_elapsed>=float(HorseArt.ACTION_FRAMES[posed_rest])/float(HorseArt.ACTION_FPS[posed_rest]):posed_rest=""
		else:pose_clip=("Walk" if slow else "Run") if is_walking else "Graze" if posed_rest=="Graze" else "Idle"
		queue_redraw()
		return
	elapsed+=dt
	if preview_censer_time<0. and not preview_censer_buttons.is_empty():_preview_censer_begin()
	if preview_censer_time>=0.:
		preview_censer_time+=dt*float(test_settings.get("attack_speed",1.))
		pose_clip=CenserSwingArt.clip(preview_censer_hand)
		pose_frame=mini(CenserSwingArt.FRAMES-1,floori(preview_censer_time/CenserSwing.FRAME_TIME))
		facing=preview_censer_axis
		player=(player+motion*122.*.55*dt*float(test_settings.get("move_speed",1.))).clamp(Vector2(28,85),Vector2(TEST_EXTENT.x-28,TEST_EXTENT.y-28))
		is_walking=motion!=Vector2.ZERO
		if preview_censer_time>=CenserSwingArt.FRAMES*CenserSwing.FRAME_TIME:preview_censer_time=-1.
		queue_redraw()
		return
	if posed_rest=="Fall" and not skeleton_preview:
		rest_elapsed+=dt
		pose_clip="Fall"
		pose_frame=preload("res://death_presentation.gd").human_frame(rest_elapsed)
		queue_redraw();return
	if skeleton_preview and posed_rest in ["Fall","Reanimate"]:
		rest_elapsed+=dt
		pose_clip=posed_rest
		pose_frame=mini(13,floori(rest_elapsed*10.)) if posed_rest=="Reanimate" else mini(7,floori(rest_elapsed*14.))
		if posed_rest=="Reanimate" and pose_frame==13:posed_rest=""
		queue_redraw()
		return
	tap_left=maxf(0.,tap_left-dt)
	if not civilian and holding_attack and attack_left<=0. and attack_hold<=0.: _begin_attack()
	if attack_left>0.:
		if attack_hold>0.: attack_hold=maxf(0.,attack_hold-dt)
		else:
			var old:=attack_left
			attack_left=maxf(0.,attack_left-dt*float(test_settings.get("attack_speed",1.)))
			var release:=Cut.release_time(active_weapon)
			var endpoint:=release*(.126/.285 if attack_cut==Cut.THRUST else .1824/.285)
			if old>endpoint and attack_left<=endpoint:
				attack_hold=float(test_settings.get("attack_linger_frames",6.))/60.
			if old>release and attack_left<=release and attack_cut!=Cut.THRUST and not (Cut.charged_weapon(active_weapon) and attack_alternate):
				slash_index=(slash_index+1)%Cut.CLIPS.size()
	var attacking:=attack_left>0. or attack_hold>0.
	var has_shield:bool=not civilian and (preview_model.look.right_arm in EquipmentData.SHIELDS or preview_model.look.left_arm in EquipmentData.SHIELDS)
	guard_held=guard and has_shield and not attacking
	if motion!=Vector2.ZERO:
		praying=false
		posed_rest=""
		pending_wing_action=""
		if not attacking and not aim_valid: facing=motion
	# Male, female and elderly actors turn toward the same logical
	# reticle whether standing or walking. A committed strike or jump
	# keeps its captured heading rather than snapping mid-action.
	if not attacking and jump_left<=0. and aim_valid: facing=_aim()
	if attacking: facing=attack_facing
	var speed:=(42. if elderly else 122.)*float(test_settings.get("move_speed",1.))
	if attacking: speed*=.32
	elif guard and not civilian:
		var shield:String=preview_model.look.right_arm if preview_model.look.right_arm in EquipmentData.SHIELDS else preview_model.look.left_arm
		match EquipmentData.shield_type(shield):
			"shield": speed*=.46
			"wooden_shield": speed*=.58
			"buckler": speed*=.70
			_: speed*=.80
	var step:=motion*speed*dt
	if jump_left>0.:
		step=jump_axis*(92.8*float(test_settings.get("jump_distance",1.))/jump_duration)*minf(dt,jump_left)
		jump_left=maxf(0.,jump_left-dt)
	player=(player+step).clamp(Vector2(28,85),Vector2(TEST_EXTENT.x-28,TEST_EXTENT.y-28))
	is_walking=motion!=Vector2.ZERO
	if is_walking: move_clock+=dt
	ease.advance(dt,civilian or praying or attacking or holding_attack or guard or jump_left>0. or is_walking or step!=Vector2.ZERO or CynIdle.IDLE_CLIPS.has(posed_rest) or LuteArt.CLIPS.has(posed_rest) or (angel_preview and AngelArt.CLIPS.has(posed_rest)),preview_model.look)
	pose_frame=0
	if (CynIdle.IDLE_CLIPS.has(posed_rest) or LuteArt.CLIPS.has(posed_rest)) and (attacking or guard or jump_left>0. or (LuteArt.CLIPS.has(posed_rest) and motion!=Vector2.ZERO)):
		posed_rest=""
	if angel_preview and AngelArt.CLIPS.has(posed_rest) and (attacking or guard or jump_left>0. or motion!=Vector2.ZERO):
		posed_rest=""
		pending_wing_action=""
	if angel_preview and AngelArt.CLIPS.has(posed_rest):
		pose_clip=posed_rest
		if posed_rest in ["WingOpen","Protect"]:pose_frame=0
		else:
			rest_elapsed+=dt
			var count:int=AngelArt.CLIPS[posed_rest]
			pose_frame=mini(count-1,floori(rest_elapsed*AngelArt.fps(posed_rest)))
			if rest_elapsed>=float(count)/AngelArt.fps(posed_rest):
				if posed_rest=="WingFold":
					posed_rest=""
					pending_wing_action=""
				elif posed_rest in ["WingSpread","WingFlap"] and not pending_wing_action.is_empty():
					posed_rest=pending_wing_action
					pending_wing_action=""
				else:posed_rest="WingOpen"
				rest_elapsed=0.
	elif CynIdle.IDLE_CLIPS.has(posed_rest):
		rest_elapsed+=dt
		pose_clip=posed_rest
		pose_frame=mini(CynIdle.IDLE_CLIPS[posed_rest]-1,floori(rest_elapsed*CynIdle.idle_fps(posed_rest)))
		if rest_elapsed>=float(CynIdle.IDLE_CLIPS[posed_rest])/CynIdle.idle_fps(posed_rest):posed_rest=""
	elif LuteArt.CLIPS.has(posed_rest):
		rest_elapsed+=dt
		pose_clip=posed_rest
		pose_frame=posmod(floori(rest_elapsed*LuteArt.FPS),LuteArt.CLIPS[posed_rest])
	elif Devotion.CLIPS.has(posed_rest):
		rest_elapsed+=dt
		pose_clip=posed_rest
		pose_frame=mini(Devotion.CLIPS[posed_rest]-1,floori(rest_elapsed*Devotion.FPS))
		if rest_elapsed>=float(Devotion.CLIPS[posed_rest])/Devotion.FPS:
			praying=posed_rest in [Devotion.KNEEL_SIGN,Devotion.PROSTRATION]
			posed_rest=""
	elif posed_rest in ["Sit","Fall","SitDown","StandUp"]:
		rest_elapsed+=dt;pose_clip=posed_rest
		if posed_rest=="Fall":pose_frame=mini(7,floori(rest_elapsed*14.))
		elif posed_rest in ["SitDown","StandUp"]:
			pose_frame=mini(8,floori(rest_elapsed*10.))
			if pose_frame==8:posed_rest="Sit" if posed_rest=="SitDown" else ""
	elif praying: pose_clip="Pray"
	elif attacking:
		pose_clip=("Air" if jump_left>0. else "")+ATTACK_CLIPS[attack_cut]
		pose_frame=clampi(floori(_attack_phase()*14.),0,13)
	elif jump_left>0.: pose_clip="AirGuard" if guard_held else "Jump"
	elif guard_held:
		pose_clip="Guard"
		pose_frame=floori(move_clock*12.)%8 if is_walking else 0
	elif is_walking:
		pose_clip="Walk"
		pose_frame=floori(move_clock*(8. if elderly else 12.))%8
	elif not civilian and ease.active(preview_model.look):
		pose_clip="AtEase"
	else:
		pose_clip="Idle"
		pose_frame=floori(elapsed*3.)%4
	queue_redraw()

func _elderly_shadow_at(center:Vector2,radius:Vector2,opacity:float)->void:
	# Pixel-grid shadow with staggered feathered edges. Each planted boot
	# has a distinct dark contact; cane tip gets its own small contact.
	var p:=center.snapped(Vector2(2,2))
	for y in range(-ceili(radius.y),ceili(radius.y)+1):
		for x in range(-ceili(radius.x),ceili(radius.x)+1):
			var q:=Vector2(x,y)
			var d:float=(q/radius).length()
			if d>1.: continue
			draw_rect(Rect2(p+q*2.-Vector2.ONE,Vector2(2,2)),Color(0,0,0,opacity*(.55 if d>.72 else 1.)))

func _elderly_shadow(foot:Vector2)->void:
	var j:Dictionary=preview_model.joints
	_elderly_shadow_at(foot,Vector2(5.,2.),.15)
	for side:int in [-1,1]:
		var ground:Vector2=j.get("ground_%d"%side,Vector2.ZERO)
		var planted:bool=j.get("planted_%d"%side,true)
		_elderly_shadow_at(foot+ground*2.,Vector2(1.7,1.),.24 if planted else .09)
	if j.get("cane_planted",false):
		_elderly_shadow_at(foot+Vector2(j.cane_tip)*2.,Vector2(1.,.75),.36)

func _draw()->void:
	if preview_model==null or size.x<=0. or size.y<=0.: return
	var scale_factor:=size/TEST_EXTENT
	draw_set_transform(Vector2.ZERO,0.,scale_factor)
	draw_rect(Rect2(Vector2.ZERO,TEST_EXTENT),Color("686868"))
	var ghost_state:int=int(preview_model.look.get("aetherial",0)) if angel_preview else Aetherial.State.NORMAL
	if angel_preview and not Aetherial.active(ghost_state):
		var death_shift:=Vector2.ZERO
		if pose_clip=="Fall":
			var physical:=HumanDeathMotion.pose(pose_frame,"angel")
			death_shift=(HumanDeathMotion.projected(physical.torso,facing)-Vector2(0.,-30.))*2.
		draw_texture_rect(AngelLight.texture(),AngelLight.bounds(player+death_shift,AngelLight.WORLD_PITCH),false)
	if horse_preview:
		HorseArt.draw_surface_shadow(self,player,facing)
		if pose_clip=="Fall":
			HorseArt.draw(self,player,preview_model.visual_pose(HorseArt.fall_pose(facing,pose_frame,preview_model.look.coat)))
		elif HorseArt.ACTION_FRAMES.has(pose_clip):
			HorseArt.draw(self,player,preview_model.visual_pose(HorseArt.action_pose(facing,pose_clip,pose_frame,preview_model.look.coat)))
		elif pose_clip in ["Graze","Walk"]:
			var h:=posmod(roundi(facing.angle()*8./TAU),8)
			var frame:=floori(elapsed*(8. if pose_clip=="Walk" else 2.4))%(HorseArt.WALK_FRAMES if pose_clip=="Walk" else HorseArt.GRAZE_FRAMES)
			preview_model.render(pose_clip,frame,h,elapsed)
			var px:Image=preview_model.fine_pixels()
			if preview_texture==null:preview_texture=ImageTexture.create_from_image(px)
			else:preview_texture.update(px)
			draw_texture_rect(preview_texture,Rect2(player-Vector2(preview_model.ANCHOR)*2.,Vector2(px.get_size())*2.),false)
		else:HorseArt.draw(self,player,preview_model.visual_pose(HorseArt.pose(facing,is_walking,horse_phase,elapsed,preview_model.look.coat)))
		return
	var heading:=posmod(roundi(facing.angle()*8./TAU),8)
	if enemy_preview:
		_draw_enemy_sheet(heading)
		return
	if leper:
		preview_model.render(pose_clip,pose_frame,heading,elapsed)
		ContactShadow.draw(self,player)
		var leper_foot:Vector2=player.snapped(Vector2.ONE*2.)
		_draw_human_death_blood(leper_foot,heading,true)
		draw_texture_rect(preview_model.art,Rect2(leper_foot-Vector2(preview_model.ANCHOR)*2.,Vector2(preview_model.art.get_size())*2.),false)
		_draw_human_death_blood(leper_foot,heading,false)
		return
	if not civilian: preview_model.charged_mace=attack_alternate and Cut.charged_weapon(active_weapon)
	var settle:=clampf(attack_left/.03,0.,1.) if pose_frame==13 else 1.
	if preview_model.render(pose_clip,pose_frame,heading,elapsed,facing,settle) or preview_texture==null or preview_aetherial!=ghost_state:
		preview_aetherial=ghost_state
		var pixels:Image=Aetherial.wardrobe_pixels(preview_model,ghost_state) if Aetherial.active(ghost_state) else AngelLight.lit_wardrobe_pixels(preview_model) if angel_preview else preview_model.fine_pixels()
		if preview_texture==null: preview_texture=ImageTexture.create_from_image(pixels)
		else: preview_texture.update(pixels)
	if not elderly: ContactShadow.draw(self,player)
	var lift:=8.*(1.-pow(2.*clampf(jump_left/jump_duration,0.,1.)-1.,4.)) if jump_left>0. else 0.
	var foot:Vector2=(player-Vector2(0,lift)).snapped(Vector2(2,2))
	if elderly: _elderly_shadow(foot)
	var dest:=Rect2(foot-Vector2(preview_model.ANCHOR)*2.,Vector2(preview_model.art.get_size())*2.)
	if (attack_left>0. or bandit_preview and pose_clip in ["Across","Jab"]) and not civilian and active_weapon!="torch" and not pose_clip.ends_with("Jab"):
		var fade:=1.-smoothstep(.705,1.,float(pose_frame)/13. if bandit_preview else _attack_phase())
		draw_texture_rect(preview_model.sweep_texture,dest,false,Color(1,1,1,maxf(.24,fade)))
	_draw_human_death_blood(foot,heading,true)
	draw_texture_rect(preview_texture,dest,false)
	_draw_human_death_blood(foot,heading,false)
	if not civilian:
		censer_smoke.draw(self,elapsed,foot,preview_model)
		for hand in held_embers:
			var visible:bool=preview_model.torch_cores.has(hand)
			var core:=foot+Vector2(preview_model.torch_cores.get(hand,Vector2.ZERO))*2.
			for spark in held_embers[hand].update(elapsed,core,visible,player.y):
				draw_texture_rect_region(TorchFlame.SPARKS,Rect2(spark.position,Vector2(2,2)),Rect2(Vector2(spark.tone,0),Vector2.ONE))
func _draw_human_death_blood(foot:Vector2,heading:int,behind:bool)->void:
	if pose_clip!="Fall" or skeleton_preview or horse_preview or enemy_preview:return
	if angel_preview and Aetherial.active(int(preview_model.look.get("aetherial",0))):return
	var profile:="leper" if leper else "female" if female else "elderly" if elderly else "angel" if angel_preview else "cynocephalus" if preview_model.look.get("cynocephalus",false) else "male"
	# Bandit preview's separate enemy clock is measured in authored age;
	# other humanoid action buttons share the same rest clock.
	var age:=rest_elapsed if not bandit_preview else enemy_action_elapsed
	for drop:Dictionary in HumanDeathMotion.blood_particles(age,heading,profile,preload("res://leper_art.gd").variant_index(preview_model.look.get("variant",0)),int(preview_model.look.get("missing_side",-1))):
		if bool(drop.behind)!=behind:continue
		draw_rect(Rect2((foot+Vector2(drop.at)*2.).snapped(Vector2.ONE*2.),Vector2.ONE*2.*float(drop.size)),drop.color)

func _add_action_buttons()->void:
	var names:Array=[]
	if enemy_preview:
		var motions:Dictionary=preview_model.motions()
		for action in ["Peck","Fly","Idle Yawn","Idle Root","Idle Groom","Idle Dig","Idle Alert","Idle Paw","Bow","Play","StalkLeft","StalkRight","Leap","Charge","Recoil","Fall","Reanimate","Step"]:
			if motions.has(action):names.append(action)
		if preview_model.look.entity=="dog_chieftain":
			for action in ["Smash","Stab","Dash","Stalk"]:
				if motions.has(action):names.append(action)
		if motions.has("Guard"):names.append("Guard")
		if motions.has("Fall"):names.append("Idle")
	elif bandit_preview:names=["Fall","Idle"]
	elif leper:
		if preview_model.MOTIONS.has("Fall"):names=["Fall","Idle"]
	else:
		if horse_preview:names=["Graze","Paw","Head shake","Tail flick","Fall","Idle"]
		elif elderly:names=["Sit","Fall","Idle"]
		elif female:names=["Pray","Sit","Fall","Idle"]+Devotion.FEMALE_CLIPS.keys()
		elif skeleton_preview:names=["Fall","Reanimate"]
		else:names=["Pray","Sit","Fall","Idle"]+(Devotion.CLIPS.keys() if devotional_male else CynIdle.IDLE_CLIPS.keys() if CynIdle.active(preview_model.look) else [])
	if devotional_male:names.append_array(LuteArt.CLIPS.keys())
	if angel_preview:names.append_array(["WingSpread","WingFold","WingFlap","Protect"])
	if not _preview_censer_hand().is_empty():names.append(CenserSwingArt.clip(_preview_censer_hand()))
	if names.is_empty():return
	var canid_actions:=enemy_preview and "Bow" in names
	var multi_row:=canid_actions or names.size()>4
	var actions:Container=GridContainer.new() if multi_row else HBoxContainer.new()
	if multi_row:(actions as GridContainer).columns=4
	add_child(actions)
	actions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	actions.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	actions.offset_right=-24.
	actions.offset_bottom=-24.
	actions.offset_top=-(24.+float(ceili(float(names.size())/4.))*34.+float(maxi(0,ceili(float(names.size())/4.)-1))*8.) if multi_row else -68.
	actions.add_theme_constant_override("separation",8)
	if multi_row:
		actions.add_theme_constant_override("h_separation",8)
		actions.add_theme_constant_override("v_separation",8)
	actions.theme=MenuTheme.make(17)
	for action in names:
		var button:=Button.new()
		button.text=CenserSwingArt.label(action) if action in CenserSwingArt.CLIPS else AngelArt.label(action) if AngelArt.CLIPS.has(action) else CynIdle.idle_label(action) if CynIdle.IDLE_CLIPS.has(action) else LuteArt.label(action) if LuteArt.CLIPS.has(action) else Devotion.label(action) if Devotion.CLIPS.has(action) else "Stalk L" if action=="StalkLeft" else "Stalk R" if action=="StalkRight" else str(action).trim_prefix("Idle ")
		button.custom_minimum_size=Vector2(105,34)
		actions.add_child(button)
		test_return_buttons.append(button)
		button.pressed.connect(func():
			_trigger_pose_button(action)
			# Wing buttons are action controls, not persistent keyboard focus.
			# Otherwise Space would re-trigger the button instead of jumping.
			if angel_preview and AngelArt.CLIPS.has(action):button.release_focus())

func _trigger_pose_button(action:String)->void:
	if action in CenserSwingArt.CLIPS:_preview_censer_begin()
	elif angel_preview and AngelArt.CLIPS.has(action):
		# Repeated commands are idempotent and a fold requested during a
		# flap waits for the authored open endpoint before lowering.
		if action==posed_rest:
			if action=="WingSpread":pending_wing_action=""
			return
		if action==pending_wing_action:return
		if posed_rest=="WingFlap":
			pending_wing_action=action if action in ["WingFold","Protect"] else ""
			return
		var open:=posed_rest=="WingOpen"
		praying=false
		attack_left=0.
		attack_hold=0.
		jump_left=0.
		guard_held=false
		# Fold and flap operate from the extended state: when requested
		# from rest, first spread the wings instead of snapping them open.
		if action in ["WingFold","WingFlap"] and not open:
			pending_wing_action=action
			if posed_rest!="WingSpread":posed_rest="WingSpread";rest_elapsed=0.
		elif action=="WingSpread" and open:
			posed_rest="WingOpen"
			pending_wing_action=""
			rest_elapsed=0.
		else:
			posed_rest=action
			pending_wing_action=""
			rest_elapsed=0.
		pose_clip=posed_rest
		pose_frame=0
		queue_redraw()
		return
	if angel_preview:pending_wing_action=""
	if enemy_preview or bandit_preview:request_enemy_action(action)
	elif action=="Idle":posed_rest="";rest_elapsed=0.
	elif action=="Fall" and not skeleton_preview:
		praying=false;attack_left=0.;attack_hold=0.;jump_left=0.;guard_held=false
		preview_censer_time=-1.;posed_rest="Fall";rest_elapsed=0.;pose_clip="Fall";pose_frame=0
	elif horse_preview and HorseArt.ACTION_FRAMES.has(action):
		posed_rest=action;rest_elapsed=0.;pose_clip=action;pose_frame=0
	elif skeleton_preview and action in ["Fall","Reanimate"]:
		praying=false
		attack_left=0.
		attack_hold=0.
		jump_left=0.
		posed_rest=action
		rest_elapsed=0.
	elif CynIdle.IDLE_CLIPS.has(action) and CynIdle.active(preview_model.look):
		praying=false
		attack_left=0.
		attack_hold=0.
		jump_left=0.
		guard_held=false
		posed_rest=action
		rest_elapsed=0.
	elif LuteArt.CLIPS.has(action):
		praying=false;attack_left=0.;attack_hold=0.;jump_left=0.;guard_held=false
		posed_rest="" if posed_rest==action else action
		rest_elapsed=0.
	elif Devotion.CLIPS.has(action):
		praying=false
		attack_left=0.
		attack_hold=0.
		jump_left=0.
		guard_held=false
		posed_rest=action
		rest_elapsed=0.
	elif action=="Pray":
		posed_rest=""
		praying=not praying
	elif action in ["Graze","Sit","Fall"]:
		praying=false
		rest_elapsed=0.
		if action=="Sit" and not civilian:posed_rest="StandUp" if posed_rest in ["Sit","SitDown"] else "SitDown"
		else:posed_rest="" if posed_rest==action else action
	queue_redraw()

func request_enemy_action(action:String)->void:
	if not (enemy_preview or bandit_preview):return
	var motions:Dictionary=preview_model.motions() if enemy_preview else {"Idle":4,"Walk":8,"Guard":8,"Across":14,"Jab":14,"Fall":HumanDeathMotion.FRAMES}
	if not motions.has(action):return
	if action=="Idle":
		enemy_down=false;enemy_action="";enemy_pending_action="";return
	if not enemy_action.is_empty():
		# A voluntary rest action never prevents a deliberate attack or
		# another chosen clip; a committed combat clip remains protected.
		if (enemy_action.begins_with("Idle ") or enemy_action=="Peck") and action!=enemy_action:enemy_action=""
		else:return
	if enemy_preview and preview_model.look.entity=="giant_toad" and pose_clip=="Walk" and Kind.hop_landing_pending(enemy_move_clock*preview_model.fps("Walk")/float(motions.Walk)):
		# A requested attack waits for the authored planted recovery.
		if enemy_pending_action.is_empty():enemy_pending_action=action
		return
	if action=="Reanimate":
		# The skeleton assembles from its authored heap; permit manual
		# replay even if it wasn't already fallen in the empty test area.
		enemy_down=false
	elif enemy_down:return
	enemy_action=action
	enemy_action_elapsed=0.
	enemy_action_duration=float(motions[action])/preview_model.fps(action) if enemy_preview else HumanDeathMotion.DURATION if action=="Fall" else 1.02 if action in ["Across","Jab"] else .46
	enemy_action_facing=_aim()
	enemy_mark=player+enemy_action_facing*110.
	if aim_valid:enemy_mark=aim_local*TEST_EXTENT/size
	if enemy_preview and preview_model.look.entity=="giant_toad":
		if aim_valid:enemy_mark+=Vector2(0.,ToadTongue.TARGET_HEIGHT)
		enemy_mark=ToadTongue.committed_target(player,enemy_mark)
		if player.distance_to(enemy_mark)>3.:enemy_action_facing=player.direction_to(enemy_mark)

func _enemy_duration(clip_name:String)->float:
	var motions:Dictionary=preview_model.motions() if enemy_preview else {"Idle":4,"Walk":8,"Guard":8,"Across":14,"Jab":14,"Fall":HumanDeathMotion.FRAMES}
	return float(motions[clip_name])/preview_model.fps(clip_name) if enemy_preview else preload("res://death_presentation.gd").HUMAN_ANIMATION if clip_name=="Fall" else 1.02

func _clamp_enemy_position(at:Vector2)->Vector2:
	var minimum:=Vector2(50,100)
	var maximum:=TEST_EXTENT-Vector2(50,35)
	if enemy_preview:
		# The entire long body stays visible while turning, biting or
		# moving against any edge of the isolated gray play-test area.
		var extent:Rect2i=preview_model.extent
		minimum=minimum.max(-Vector2(extent.position)*2.)
		maximum=maximum.min(TEST_EXTENT-Vector2(extent.end)*2.)
	return at.clamp(minimum,maximum)

func advance_enemy(dt:float,motion:Vector2,guard:bool,holding_attack:bool)->void:
	if (enemy_action.begins_with("Idle ") or enemy_action=="Peck") and (motion.length_squared()>.01 or (pose_clip!="Peck" and guard) or (pose_clip!="Peck" and holding_attack)):
		enemy_action="";enemy_pending_action=""
	if enemy_preview and preview_model.look.entity=="crow" and enemy_action.is_empty() and not enemy_down:
		var Flight=preload("res://crow_flight.gd")
		elapsed+=dt
		guard_held=false
		var moving:=motion.length_squared()>.01
		is_walking=moving
		if moving or pose_clip=="Fly":
			if moving:facing=motion.normalized()
			if pose_clip!="Fly":enemy_move_clock=0.
			enemy_move_clock=Flight.advance(enemy_move_clock,dt,moving)
			if enemy_move_clock>=Flight.FRAMES:
				pose_clip="Idle";pose_frame=0
			else:
				pose_clip="Fly";pose_frame=floori(enemy_move_clock)
				player=_clamp_enemy_position(player+facing*Flight.SPEED*Flight.drive(enemy_move_clock)*dt)
		else:
			if aim_valid:facing=_aim()
			pose_clip="Idle";pose_frame=posmod(floori(elapsed*preview_model.fps("Idle")),int(preview_model.motions().Idle))
		queue_redraw()
		return
	if enemy_preview and Kind.wildlife(preview_model.look.entity) and enemy_action.is_empty() and not enemy_down and not (holding_attack and preview_model.look.entity=="stag"):
		# Wildlife locomotion never responds to a combat action; movement
		# uses its only authored locomotion, and turns into the tangent.
		guard_held=false
		elapsed+=dt
		is_walking=motion.length_squared()>.01
		if is_walking:
			facing=motion.normalized()
			if pose_clip!="Run":enemy_move_clock=0.
			pose_clip="Run"
			var count:int=preview_model.motions().Run
			if preview_model.look.entity=="hare":
				enemy_move_clock+=dt
				var cycle:float=enemy_move_clock*preview_model.fps("Run")/float(count)
				player=_clamp_enemy_position(player+motion*preview_model.speed()*dt*Kind.hare_drive(cycle))
			else:
				var before:=player
				player=_clamp_enemy_position(player+motion*preview_model.speed()*dt)
				enemy_move_clock+=maxf(0.,(player-before).dot(facing))/preview_model.speed()
				if player==before:pose_clip="Idle"
			pose_frame=posmod(floori(enemy_move_clock*preview_model.fps("Run")),count) if pose_clip=="Run" else 0
		else:
			if aim_valid:facing=_aim()
			pose_clip="Idle"
			pose_frame=posmod(floori(elapsed*preview_model.fps("Idle")),int(preview_model.motions().Idle))
		queue_redraw()
		return
	elapsed+=dt
	var motions:Dictionary=preview_model.motions() if enemy_preview else {"Idle":4,"Walk":8,"Guard":8,"Across":14,"Jab":14,"Fall":HumanDeathMotion.FRAMES}
	# Every implemented attack can be repeated after its authored recovery.
	if not enemy_pending_action.is_empty() and enemy_action.is_empty() and not enemy_down:
		if pose_clip!="Walk" or not Kind.hop_landing_pending(enemy_move_clock*preview_model.fps("Walk")/float(motions.Walk)):
			var queued:=enemy_pending_action
			enemy_pending_action=""
			request_enemy_action(queued)
	if holding_attack and enemy_action.is_empty() and not enemy_down:_begin_attack()
	if not enemy_action.is_empty():
		var previous_action_elapsed:=enemy_action_elapsed
		enemy_action_elapsed+=dt*(1. if enemy_action.begins_with("Idle ") or enemy_action in ["Peck","Fly","Fall"] else float(test_settings.get("enemy_attack",1.)))
		pose_clip=enemy_action
		var phase:=clampf(enemy_action_elapsed/maxf(.001,enemy_action_duration),0.,1.)
		pose_frame=preload("res://death_presentation.gd").human_frame(enemy_action_elapsed) if bandit_preview and pose_clip=="Fall" else mini(int(motions[pose_clip])-1,floori(phase*float(motions[pose_clip])))
		facing=enemy_action_facing
		var step:=0.
		if enemy_preview and pose_clip=="Fly" and preview_model.look.entity=="crow":
			step=preload("res://crow_flight.gd").SPEED*preload("res://crow_flight.gd").drive(phase*16.)
		elif enemy_preview and pose_clip=="Leap":
			# Same authored contact and grounded recovery split as the AI.
			var wind:=.54
			var contact:=7./12.
			phase=clampf(enemy_action_elapsed/wind*contact,0.,contact) if enemy_action_elapsed<wind else lerpf(contact,1.,clampf((enemy_action_elapsed-wind)/.46,0.,1.))
			pose_frame=mini(11,floori(phase*12.))
			if enemy_action_elapsed>=wind-.34 and enemy_action_elapsed<wind:step=154.
		elif enemy_preview and pose_clip in ["StalkLeft","StalkRight"]:
			step=preview_model.speed()*.65 if motion.length_squared()>.01 else 0.
			if motion.length_squared()>.01:
				facing=motion.normalized()
		if enemy_preview:
			var id:String=preview_model.look.entity
			if id=="dog_chieftain" and pose_clip in ["Smash","Stab","Dash"]:
				phase=Chief.preview_phase(pose_clip,enemy_action_elapsed)
				pose_frame=mini(int(motions[pose_clip])-1,floori(phase*float(motions[pose_clip])))
				var travel:float=Chief.preview_step(pose_clip,enemy_action_elapsed)-Chief.preview_step(pose_clip,previous_action_elapsed)
				step=travel/maxf(dt,.00001)
				# Completion uses the elapsed action clock, not the clamped native phase.
				if enemy_action_elapsed>=enemy_action_duration:phase=1.
			elif id=="dog_chieftain" and pose_clip=="Stalk" and motion.length_squared()>.01:
				step=preview_model.speed()*.5
				facing=motion.normalized()
			# Native bestiary poses use the same physical wind/contact/
			# recovery split as the real AI rather than uniform playback.
			if id=="stag" and pose_clip=="Charge":
				var profile:=Kind.profile(id)
				var wind:float=profile.wind
				var contact:float=profile.contact_phase
				phase=clampf(enemy_action_elapsed/wind*contact,0.,contact) if enemy_action_elapsed<wind else Kind.strike_recovery_phase(profile,enemy_action_elapsed-wind)
				pose_frame=mini(int(motions[pose_clip])-1,floori(phase*float(motions[pose_clip])))
				if enemy_action_elapsed>=float(profile.charge_start) and enemy_action_elapsed<wind:step=float(profile.attack_step)
			if Kind.new_creature(id) and pose_clip=="Strike":
				var profile:=Kind.profile(id)
				var wind:float=profile.wind
				var contact:float=profile.contact_phase
				phase=clampf(enemy_action_elapsed/wind*contact,0.,contact) if enemy_action_elapsed<wind else Kind.strike_recovery_phase(profile,enemy_action_elapsed-wind)
				pose_frame=mini(int(motions[pose_clip])-1,floori(phase*float(motions[pose_clip])))
				if enemy_action_elapsed<wind and (Kind.bear_wind_step(profile,wind-enemy_action_elapsed) if id=="bear" else enemy_action_elapsed>=wind*(.28 if Kind.assault_hare(id) else .6)):
					step=float(profile.attack_step)
			match id:
				"penitent":
					if pose_clip=="Strike" and phase<.39:step=125.+250.*sin(PI*phase/.39)
				"drake":
					if pose_clip=="Strike" and phase>=.29 and phase<.49:step=96.
				"small_demon":
					if pose_clip=="Strike" and phase>=.262 and phase<.4375:step=118.
				"dragon":
					if pose_clip=="Bite" and phase>.35 and phase<.49:step=230.
				"warden":
					if pose_clip=="Step":step=105.*sin(PI*phase)
		player=_clamp_enemy_position(player+facing*step*dt)
		if phase>=1.:
			if pose_clip=="Fall":
				enemy_down=true
				enemy_action=""
			elif pose_clip=="Cut" and motions.has("Return"):
				enemy_action="Return";enemy_action_elapsed=0.;enemy_action_duration=_enemy_duration("Return")
			else:
				if pose_clip=="Fly" and enemy_preview and preview_model.look.entity=="crow":pose_clip="Idle";pose_frame=0
				enemy_action=""
		queue_redraw()
		return
	if enemy_down:
		pose_clip="Fall";pose_frame=int(motions.Fall)-1
		queue_redraw()
		return
	if aim_valid:facing=_aim()
	elif motion!=Vector2.ZERO:facing=motion
	var has_guard:bool=motions.has("Guard") and (enemy_preview or (preview_model.look.right_arm in EquipmentData.SHIELDS or preview_model.look.left_arm in EquipmentData.SHIELDS))
	var old_guard:=guard_held
	guard_held=guard and has_guard
	if guard_held and not old_guard:enemy_move_clock=0.
	var move_speed:float=preview_model.speed() if enemy_preview else 72.
	var locomotion:="Run" if enemy_preview and Kind.assault_hare(preview_model.look.entity) else "Walk"
	if guard_held:move_speed*=.50
	is_walking=motion!=Vector2.ZERO
	if enemy_preview and preview_model.look.entity=="giant_toad" and pose_clip=="Walk":
		is_walking=is_walking or Kind.hop_landing_pending(enemy_move_clock*preview_model.fps("Walk")/float(motions.Walk))
	if enemy_preview and preview_model.look.entity=="giant_toad" and is_walking:
		var cycle_time:float=(enemy_move_clock if pose_clip=="Walk" else 0.)+dt
		var cycle:float=cycle_time*preview_model.fps("Walk")/float(motions.Walk)
		move_speed*=Kind.hop_drive(cycle)
	if locomotion=="Run" and is_walking:
		var cycle_time:float=(enemy_move_clock if pose_clip=="Run" else 0.)+dt
		move_speed*=Kind.hare_drive(cycle_time*preview_model.fps("Run")/float(motions.Run))
	player=_clamp_enemy_position(player+motion*move_speed*dt)
	if guard_held:
		enemy_move_clock+=dt
		if enemy_preview and preview_model.look.entity=="dog_chieftain" and is_walking:
			pose_clip="Stalk"
			pose_frame=posmod(floori(enemy_move_clock*preview_model.fps("Stalk")),int(motions.Stalk))
		else:
			pose_clip="Guard"
			pose_frame=mini(int(motions.Guard)/2,int(enemy_move_clock*float(motions.Guard)/.46)) if enemy_preview else 0
	elif is_walking:
		if pose_clip!=locomotion:enemy_move_clock=0.
		enemy_move_clock+=dt
		pose_clip=locomotion
		pose_frame=posmod(floori(enemy_move_clock*(preview_model.fps(locomotion) if enemy_preview else 8.)),int(motions[locomotion]))
	else:
		pose_clip="Idle"
		pose_frame=posmod(floori(elapsed*(preview_model.fps("Idle") if enemy_preview else 3.)),int(motions.Idle))
	queue_redraw()

# These stationary clips can shift which anatomy actually touches the
# floor (upright rat hind paws, boar nose, tail). A single generic ellipse
# at the old actor anchor makes the rat appear to float in the detached
# preview. Reuse the production canonical physical voxel contact instead.
func _draw_idle_contact(heading:int)->bool:
	if not pose_clip.begins_with("Idle "):return false
	var family:=Kind.family(str(preview_model.look.entity))
	if family not in ["wolf","dog","bear","boar","giant_rat"]:return false
	if idle_shadow_image==null:
		var resource:Resource=load("res://art/enemy_shadow_voxels.res")
		idle_shadow_image=resource.get_meta("texture").get_image()
		idle_shadow_models=resource.get_meta("models")
	var model:Dictionary=idle_shadow_models.get(family+"_idle",{})
	if model.is_empty():return false
	var frame:=clampi(pose_frame,0,model.bounds.size()-1)
	var key:=[family,frame,heading]
	if not idle_shadow_records.has(key):
		var index:=int(model.first)+frame
		var bytes:=idle_shadow_image.get_region(Rect2i(Vector2i(index%16,index/16)*48,Vector2i(48,48))).get_data()
		var core:Dictionary={}
		var y_projection:=.5 if family in ["wolf","dog"] else 1.
		for y:int in 48:
			for x:int in 48:
				# z=-4..+7 are the near-floor slices of the 4-unit
				# occupancy mask; ignore lifted limbs and high anatomy.
				if (int(bytes[(y*48+x)*4])&0x38)==0:continue
				var q:=Vector2((x-23.5)*4.,(y-23.5)*4.).rotated(float(heading)*TAU/8.)
				var pixel:=Vector2i(roundi(q.x/2.),roundi(q.y*y_projection/2.))
				core[pixel]=true
				core[pixel+Vector2i(1,0)]=true
				if y_projection>.75:
					core[pixel+Vector2i(0,1)]=true
					core[pixel+Vector2i(1,1)]=true
		# Close the single-cell rotation gaps in the projected occupied
		# surface. Keep the shape's true disconnected paws and tail;
		# never create a dithered grid or a solid body-sized blob.
		var holes:Dictionary={}
		for pixel:Vector2i in core:
			for v:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var p:=pixel+v
				if core.has(p):continue
				if (core.has(p+Vector2i.LEFT) and core.has(p+Vector2i.RIGHT)) and (core.has(p+Vector2i.UP) or core.has(p+Vector2i.DOWN)):holes[p]=true
		core.merge(holes)
		var feather:Dictionary={}
		for pixel:Vector2i in core:
			for v:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				if not core.has(pixel+v):feather[pixel+v]=true
		idle_shadow_records[key]={"core":core.keys(),"feather":feather.keys()}
	var footprint:Dictionary=idle_shadow_records[key]
	var foot:=player.snapped(Vector2(2,2))
	for pixel:Vector2i in footprint.feather:draw_rect(Rect2(foot+Vector2(pixel)*2.-Vector2.ONE,Vector2(2,2)),Color(0,0,0,.13))
	for pixel:Vector2i in footprint.core:draw_rect(Rect2(foot+Vector2(pixel)*2.-Vector2.ONE,Vector2(2,2)),Color(0,0,0,.28))
	return true

func _draw_enemy_sheet(heading:int)->void:
	if preview_model.render(pose_clip,pose_frame,heading,elapsed) or preview_texture==null:
		preview_texture=preview_model.display_texture()
	if preview_model.look.entity=="crow":
		if pose_clip!="Fly" or not preload("res://crow_flight.gd").airborne(float(pose_frame)):
			ContactShadow.draw(self,player,4.)
	elif not (Kind.demon(preview_model.look.entity) and pose_clip=="Fall") and preview_model.look.entity not in ["bat_swarm","bee_swarm"] and not _draw_idle_contact(heading):ContactShadow.draw(self,player)
	var foot:=player.snapped(Vector2(2,2))
	var tongue:Array=[]
	if preview_model.look.entity=="giant_toad" and pose_clip=="Strike" and not enemy_action.is_empty():
		var p:=ToadTongue.strike_phase("wind" if enemy_action_elapsed<ToadTongue.WIND else "recover",ToadTongue.WIND-enemy_action_elapsed if enemy_action_elapsed<ToadTongue.WIND else ToadTongue.WIND+ToadTongue.RECOVER-enemy_action_elapsed)
		tongue=ToadTongue.cells(player,enemy_action_facing,p,enemy_mark)
		for pixel:Dictionary in tongue:
			if pixel.ground.y<=player.y:draw_rect(Rect2(pixel.pixel,Vector2.ONE*2.),_toad_palette(pixel.color))
	draw_texture_rect(preview_texture,Rect2(foot-preview_model.display_anchor()*2.,preview_texture.get_size()*2.),false)
	for pixel:Dictionary in tongue:
		if pixel.ground.y>player.y:draw_rect(Rect2(pixel.pixel,Vector2.ONE*2.),_toad_palette(pixel.color))
	# Cantor retains its real committed target mark and visible cast cue.
	if pose_clip=="Chant" and not enemy_action.is_empty():
		var ink:=Color(1.,.31,.12,.55)
		var phase:=clampf(enemy_action_elapsed/maxf(.001,enemy_action_duration),0.,1.)
		var progress:=clampf(phase/.58,0.,1.)
		draw_arc(enemy_mark,54.,0.,TAU*progress,52,Color("f7ce7f"),2.)
		if phase>.58:draw_arc(enemy_mark,56.,0.,TAU,52,ink,2.)

func _toad_palette(c:Color)->Color:
	var base:=Color(EnemyRig.default_palette("giant_toad").Underside)
	var tint:=Color.from_string(str(preview_model.look.palette.get("Underside",base.to_html(false))),base)
	return EnemyRig.shifted(c,base,tint) if tint!=base else c
