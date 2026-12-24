extends "res://travel_view.gd"

# Isolated full-screen variant of the provisional Town movement area.
# No inventory, expedition, game-flow host, enemies or save callbacks exist.
signal return_to_studio
signal return_to_game
const Cut=preload("res://blade.gd")
const ATTACK_CLIPS:=Cut.CLIPS+["Jab"]
const JUMP_TIME:=.54
# Camera-only integer zoom, not an asset or native-pixel rescale.
const TEST_CAMERA_ZOOM:=2.
const TEST_EXTENT:=MAP_SIZE/TEST_CAMERA_ZOOM
var preview_model
var female:=false
var elderly:=false
var horse_preview:=false
var civilian:=false
var attack_bindings_down:Dictionary={}
var test_return_buttons:Array[Button]=[]
var test_settings:Dictionary={}
var preview_texture:ImageTexture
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
	elderly=body_type=="elderly"
	horse_preview=body_type=="horse"
	civilian=female or elderly or horse_preview
	attack_bindings_down.clear()
	preview_model=source.get_script().new()
	preview_model.look=source.look.duplicate(true)
	if not civilian:
		preview_model.lantern_mounted=source.lantern_mounted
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
	if civilian or active_weapon.is_empty(): return
	attack_alternate=alternate
	attack_cut=Cut.attack_cut(active_weapon,alternate,slash_index)
	attack_duration=Cut.attack_duration(active_weapon,alternate)
	attack_left=attack_duration
	attack_hold=0.
	attack_facing=_aim()
	praying=false

func _attack_press()->void:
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
	if not Bindings.matches(event,"attack") or event.is_echo(): return
	# Match live first-down/last-up behavior. Mouse events over return
	# controls remain ordinary GUI clicks, not preview attacks.
	var over_return:=false
	if event is InputEventMouseButton:
		for button in test_return_buttons:
			if button.get_global_rect().has_point(event.position): over_return=true; break
	_attack_edge(event,not over_return)
	if not over_return and event.is_pressed(): get_viewport().set_input_as_handled()

func _notification(what:int)->void:
	super._notification(what)
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_MOUSE_EXIT]:
		attack_bindings_down.clear()
		aim_valid=false
		tap_left=0.

func _unhandled_input(event:InputEvent)->void:
	if Bindings.pressed(event,"camp"):
		if not elderly and not horse_preview and attack_left<=0. and jump_left<=0.: praying=not praying
		get_viewport().set_input_as_handled()
	elif Bindings.matches(event,"attack") and not event.is_echo():
		_attack_edge(event)
		get_viewport().set_input_as_handled()
	elif Bindings.pressed(event,"dodge"):
		if not civilian and jump_left<=0.:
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
	if horse_preview:
		elapsed+=dt
		is_walking=motion!=Vector2.ZERO
		if is_walking:facing=motion
		elif aim_valid:facing=_aim()
		var step:=motion*155.*dt
		player=(player+step).clamp(Vector2(50,85),Vector2(TEST_EXTENT.x-50,TEST_EXTENT.y-28))
		horse_phase=fposmod(horse_phase+step.length()/HorseDrive.STRIDE_DISTANCE,1.)
		pose_clip="Run" if is_walking else "Idle"
		queue_redraw()
		return
	elapsed+=dt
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
	ease.advance(dt,civilian or praying or attacking or holding_attack or guard or jump_left>0. or is_walking or step!=Vector2.ZERO,preview_model.look)
	pose_frame=0
	if praying: pose_clip="Pray"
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
	if horse_preview:
		HorseArt.draw_surface_shadow(self,player,facing)
		HorseArt.draw(self,player,HorseArt.pose(facing,is_walking,horse_phase,elapsed,preview_model.look.coat))
		return
	var heading:=posmod(roundi(facing.angle()*8./TAU),8)
	if not civilian: preview_model.charged_mace=attack_alternate and Cut.charged_weapon(active_weapon)
	var settle:=clampf(attack_left/.03,0.,1.) if pose_frame==13 else 1.
	if preview_model.render(pose_clip,pose_frame,heading,elapsed,facing,settle) or preview_texture==null:
		var pixels:Image=preview_model.fine_pixels()
		if preview_texture==null: preview_texture=ImageTexture.create_from_image(pixels)
		else: preview_texture.update(pixels)
	if not elderly: ContactShadow.draw(self,player)
	var lift:=8.*(1.-pow(2.*clampf(jump_left/jump_duration,0.,1.)-1.,4.)) if jump_left>0. else 0.
	var foot:Vector2=(player-Vector2(0,lift)).snapped(Vector2(2,2))
	if elderly: _elderly_shadow(foot)
	var dest:=Rect2(foot-Vector2(preview_model.ANCHOR)*2.,Vector2(preview_model.art.get_size())*2.)
	if attack_left>0. and not civilian and active_weapon!="torch":
		var fade:=1.-smoothstep(.705,1.,_attack_phase())
		draw_texture_rect(preview_model.sweep_texture,dest,false,Color(1,1,1,maxf(.24,fade)))
	draw_texture_rect(preview_texture,dest,false)
	if not civilian:
		for hand in held_embers:
			var visible:bool=preview_model.torch_cores.has(hand)
			var core:=foot+Vector2(preview_model.torch_cores.get(hand,Vector2.ZERO))*2.
			for spark in held_embers[hand].update(elapsed,core,visible,player.y):
				draw_texture_rect_region(TorchFlame.SPARKS,Rect2(spark.position,Vector2(2,2)),Rect2(Vector2(spark.tone,0),Vector2.ONE))