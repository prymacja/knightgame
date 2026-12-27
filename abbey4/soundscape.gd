extends Node

const OutdoorGrade = preload("res://outdoor_light.gd")
var beds := {}
var targets := {}
var refresh := 0.
var detail_wait := 5.
var deep_wait := 24.
var breath_wait := 0.
# Timing lives exclusively in the active organ HUD clock. This records
# dispatched requests, including silent Dummy runs, for pause/sync audits.
var heartbeat_requests:=0
var heartbeat_stage:=0
var heartbeat_serial:=-1
var cough_wait := 8.
var previous_stage := 0
var previous_position := Vector2.ZERO
var last_step := -1
var rng := RandomNumberGenerator.new()
var audio_output:=true
var room_bus:StringName
var channels:Dictionary={}
var room:AudioEffectReverb
var room_wet:=0.
const WORKSHOPS := {
	"armorer":"forge", "weaponsmith":"forge", "tailor":"shears", "saddler":"leather",
	"apothecary":"pestle", "chandler":"ember", "jeweler":"coin", "general_goods":"paper",
	"supplies":"buckle"
}
var last_workshop := ""
var workshop_wait := 0.
var ambient_paused:=false
var ambient_pause_stage:=0

func _ready() -> void:
	# The Dummy audio driver has no audible sink. Starting native voices
	# there is redundant, and Godot can retain playback references until
	# a later mix/update even after the players are stopped at shutdown.
	# Keep target selection and stage/detail dispatch active in silent
	# CI; only actual stream playback requires a real output driver.
	audio_output=AudioServer.get_driver_name()!="Dummy"
	if audio_output:_prepare_acoustics()
	rng.randomize()
	add_to_group("soundscape")
	_prepare_sample_paths()
	_load_samples("click")
	_load_samples("dice")
	for i in 16:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		pool.append(voice)
	get_tree().node_added.connect(_observe_control)
	for key in ["day","night","vault","water","fire","market","river","tavern","chapel","moor","leaves"]:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -80.
		add_child(voice)
		beds[key] = voice

# Preparation belongs to the explicit Play/demo transition, not the
# first title frame. Once gameplay is requested, keep the same preloaded
# cue banks as before so a first strike never pays for loading its sound.
var gameplay_audio_prepared:=false
func prepare_gameplay_audio()->void:
	if gameplay_audio_prepared or not audio_output:return
	gameplay_audio_prepared=true
	for cue in sample_paths:_load_samples(cue)
	for key:String in beds:
		_load_bed(key)

func _load_bed(key:String)->void:
	var voice:AudioStreamPlayer=beds[key]
	if voice.stream!=null:return
	var stream:AudioStreamOggVorbis=load("res://audio/"+key+".ogg")
	stream.loop=true
	voice.stream=stream

func _prepare_acoustics() -> void:
	# All spatial channels feed one shared room. Keep menus and recorded
	# environmental loops dry, even when the previous room is ringing out.
	room_bus=StringName("Abbey Room %d"%get_instance_id())
	AudioServer.add_bus()
	var index:=AudioServer.bus_count-1
	AudioServer.set_bus_name(index,room_bus)
	room=AudioEffectReverb.new()
	room.room_size=.69
	room.damping=.64
	room.predelay_msec=24.
	room.dry=1.
	room.wet=0.
	AudioServer.add_bus_effect(index,room)
	for side in [-2,-1,1,2]:
		AudioServer.add_bus()
		index=AudioServer.bus_count-1
		var channel:=StringName("%s %d"%[room_bus,side])
		channels[side]=channel
		AudioServer.set_bus_name(index,channel)
		AudioServer.set_bus_send(index,room_bus)
		var panner:=AudioEffectPanner.new()
		panner.pan=side*.29
		AudioServer.add_bus_effect(index,panner)

func _exit_tree() -> void:
	# Stop and release every stream explicitly before tree teardown. In
	# particular, looping bed voices must not keep native playback and
	# imported Ogg packet resources alive after the owning scene exits.
	set_process(false)
	for voice:AudioStreamPlayer in beds.values()+pool:
		if not is_instance_valid(voice):continue
		voice.stop()
		voice.stream=null
	beds.clear()
	pool.clear()
	samples.clear()
	sample_paths.clear()
	targets.clear()
	tracked.clear()
	if room!=null:
		for channel in channels.values()+[room_bus]:
			var index:=AudioServer.get_bus_index(channel)
			if index>0:AudioServer.remove_bus(index)

# Distinguish a real gameplay pause from the title, a merchant's active
# ambience and the active field camp. Those deliberately remain audible.
func ambient_pause_required(flow) -> bool:
	var game=flow.active
	if not is_instance_valid(game):return false
	var campaign:bool=flow.destination=="expedition"
	var stage=game.stage if campaign else game
	if not is_instance_valid(stage):return false
	if not stage.has_method("uses_horse") and not stage.has_method("player_mounted"):return false
	if flow.tuning.visible or flow.equipment_visible():return true
	if campaign and (not game.surface_service.is_empty() or is_instance_valid(game.surface_camp)):return false
	if campaign and game.suspended:return true
	if stage.has_method("player_mounted"):return stage.paused
	return is_instance_valid(stage.prompt_layer) if stage.has_method("uses_horse") else false

func _ambient_stage_id(flow)->int:
	var game=flow.active
	if not is_instance_valid(game):return 0
	var stage=game.stage if flow.destination=="expedition" else game
	return stage.get_instance_id() if is_instance_valid(stage) else 0

func _update_ambient_pause(flow)->void:
	var paused:=ambient_pause_required(flow)
	if paused==ambient_paused:return
	ambient_paused=paused
	var stage_id:=_ambient_stage_id(flow)
	if paused:ambient_pause_stage=stage_id
	# True stream pause (rather than a gain fade) preserves the exact bed
	# position, and pauses individual environmental sounds already playing.
	for voice:AudioStreamPlayer in beds.values():voice.stream_paused=paused
	for voice:AudioStreamPlayer in pool:
		if not bool(voice.get_meta("ambient_voice",false)):continue
		if not paused and stage_id!=ambient_pause_stage:voice.stop()
		voice.stream_paused=paused
	if not paused:refresh=0.

func _process(dt:float) -> void:
	_update_ambient_pause(get_parent())
	_sync_heartbeat_stage(get_parent())
	if ambient_paused:return
	_nearby(get_parent(),dt)
	if audio_output:_travel(get_parent())
	refresh -= dt
	if refresh <= 0.:
		refresh = .1
		_mix(get_parent())
		if room!=null:
			room_wet=lerpf(room_wet,.19 if targets.has("vault") else 0.,.32)
			room.wet=room_wet
	for key in beds:
		var voice:AudioStreamPlayer = beds[key]
		var goal:float = targets.get(key,0.)
		if audio_output and goal > 0. and not voice.playing:
			_load_bed(key)
			voice.play(rng.randf()*voice.stream.get_length())
		if voice.playing:
			voice.volume_linear = lerpf(voice.volume_linear,goal,1.-exp(-dt*2.6))
			if goal == 0. and voice.volume_linear < .0002:
				voice.stop()

func _mix(flow) -> void:
	targets.clear()
	var game = flow.active
	var shop := ""
	if flow.destination=="expedition" and is_instance_valid(game) and game.surface_service in WORKSHOPS:
		shop=game.surface_service
	_workshop(shop,flow.equipment_visible() or flow.tuning.visible)
	if not is_instance_valid(game):
		targets.fire = .16
		return
	var campaign:bool = flow.destination == "expedition"
	var stage = game.stage if campaign else game
	if not is_instance_valid(stage):return
	if not stage.has_method("uses_horse") and not stage.has_method("player_mounted"):
		targets.fire=.16
		return
	var indoors:bool = not campaign or (game._in_floor() and not game._in_encounter())
	var camp:bool = campaign and is_instance_valid(game.surface_camp)
	var quiet:bool = flow.tuning.visible or flow.equipment_visible() or (campaign and game.suspended)
	var fire := 0.
	if indoors:
		targets.vault = .18
		targets.water = .045
		for point in stage.fires:
			fire = maxf(fire,1.-smoothstep(40.,320.,stage.player.distance_to(point)))
		if campaign and stage.floor_state.get("fire",false):
			fire = maxf(fire,1.-smoothstep(50.,360.,stage.player.distance_to(stage._fire_position())))
	else:
		var sun:float = OutdoorGrade.sunlight(game.run.get("minutes",720.))
		var settlement:bool = game.run.get("location","") in ["town","village"]
		targets.day = (.19 if settlement else .38)*sun
		targets.night = .085*(1.-sun)
		if settlement:
			targets.market = .23*sun
			if game.surface_service in ["tavern","hire"]:
				targets={"tavern":.21,"fire":.28}
			elif game.surface_service in ["cathedral","hospital","cloister_hospital","cloister_orphanage"]:
				targets={"chapel":.12}
			elif not game.surface_service.is_empty():
				targets.market*=.42
				targets.day*=.35
				targets.night*=.35
				if game.surface_service in ["armorer","weaponsmith","chandler"]:fire=.54
		elif "region" in stage and stage.has_method("uses_horse"):
			_region(stage)
		elif game._in_encounter():
			targets["leaves" if stage.plan.terrain=="forest" else "moor"]=.065
	if not targets.has("fire"):targets.fire = .54 if camp else .48*fire
	if not quiet and "player" in stage and "diseased" in stage and (stage.has_method("uses_horse") or stage.has_method("_enemy_sprite")):
		_details(indoors,stage)
	if flow.tuning.visible or flow.equipment_visible():
		for key in targets:targets[key] *= .35

func _workshop(shop:String,muted:bool) -> void:
	if last_workshop!=shop:
		last_workshop=shop
		workshop_wait=.4
	if muted or shop.is_empty():return
	workshop_wait-=.1
	if workshop_wait>0.:return
	play(WORKSHOPS[shop],-21.,.85 if shop=="armorer" else 1.,.075,Vector2.INF,true)
	workshop_wait=rng.randf_range(7.,16.)

func _region(stage) -> void:
	var region=stage.region
	if region==null:return
	var cell:=Vector2i((stage.player/region.PITCH).round())
	if not region.walkable(cell):return
	var biome:Color=region.biome_field.get_pixelv(cell)
	var woods:=smoothstep(.15,.8,biome.r+biome.g)
	targets.leaves=.07*woods
	targets.moor=.045*(1.-woods)
	# Probe the authored water channels in concentric rings, including decks.
	for radius in [0,5,12,23,36]:
		for axis in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.ONE,-Vector2i.ONE,Vector2i(-1,1),Vector2i(1,-1)]:
			var point:Vector2i=cell+axis*radius
			if not Rect2i(Vector2i.ZERO,region.SIZE).has_point(point):continue
			var nav:Color=region.navigation.get_pixelv(point)
			if maxf(nav.g,nav.b)>.5:
				targets.river=.17*(1.-float(radius)/44.)
				return
			if radius==0:break

func _details(indoors:bool,stage) -> void:
	if stage.diseased:
		cough_wait-=.1
		if cough_wait<=0.:
			play("cough",-17.,1.,.075,Vector2.INF,true)
			cough_wait=rng.randf_range(24.,55.)
	detail_wait-=.1
	deep_wait-=.1
	if detail_wait<=0.:
		detail_wait=rng.randf_range(6.,17.)
		if indoors:
			play("rustle" if rng.randf()<.33 else "drip",-23.,rng.randf_range(.68,1.14),.075,Vector2.INF,true)
		elif rng.randf()<.4:
			play("rustle",-22.,1.,.075,Vector2.INF,true)
		else:
			play("owl" if targets.get("night",0.)>.042 else "crow",-25.,1.,.075,Vector2.INF,true)
	if deep_wait<=0. and indoors:
		deep_wait=rng.randf_range(38.,102.)
		play("groan",-24.,rng.randf_range(.48,.83),.075,Vector2.INF,true)
	if not stage.has_method("_enemy_sprite") or stage.paused or stage.hp<=0:return
	breath_wait-=.1
	if stage.stamina<stage.stamina_cap*.18 and breath_wait<=0.:
		breath_wait=rng.randf_range(2.,3.8)
		play("pant",-19.,.9,.075,Vector2.INF,true)

func _travel(flow) -> void:
	var stage=flow.active
	if not is_instance_valid(stage):return
	if flow.destination=="expedition":
		if stage.suspended:return
		stage=stage.stage
	if not is_instance_valid(stage) or flow.tuning.visible or flow.equipment_visible():return
	var combat:bool=stage.has_method("player_mounted")
	if not combat and not stage.has_method("uses_horse"):return
	var delta_pos:=previous_position.distance_to(stage.player)
	previous_position=stage.player
	if previous_stage!=stage.get_instance_id() or delta_pos>100.:
		previous_stage=stage.get_instance_id()
		last_step=-1
		return
	if delta_pos<.001:return
	if combat and (stage.paused or stage.dodge>0. or stage.hp<=0 or stage.velocity.length()<10.):return
	if not combat and (not stage.is_walking or ("editing" in stage and stage.editing)):return
	var mounted:bool=stage.player_mounted() if combat else stage.uses_horse()
	# Two planted feet per Walk cycle. Travel draws eight frames at 12 fps.
	var phase:float=stage.stride/TAU if combat else stage.elapsed*1.5
	if mounted:phase=stage.horse_drive.gait_phase if combat else stage.horse_phase
	var step:=floori(phase*2.)
	if step==last_step:return
	last_step=step
	var stone:bool=targets.has("vault") or targets.has("market")
	if "region" in stage and stage.region!=null:
		var region=stage.region
		var cell:=Vector2i((stage.player/region.PITCH).round())
		if region.walkable(cell):
			stone=region.road_field.get_pixelv(cell).g>.5 or region.settlement_field.get_pixelv(cell).r>.5 or region.decks.get_pixelv(cell).r>.5
	play("hoof" if mounted else ("stone" if stone else "grass"),-16. if mounted else -19.,1.,.11,Vector2.ZERO)
	if step%2==0:play("leather" if mounted else "linen",-25. if mounted else -29.,1.,.22,Vector2.ZERO)

const Kinds = preload("res://enemy_kind.gd")
const CALLS = {
	"wolf":["snarl",.87],"dog":["bark",1.],"bear":["bear",.85],"bandit":["strain",.87],
	"giant_snake":["hiss",.96],"king_cobra":["hiss",1.12],"two_legged_snake":["hiss",.88],
	"winged_snake":["hiss",1.03],"dragon":["roar",.73],"drake":["roar",1.08],
	"small_demon":["fiend",1.33],"cantor":["fiend",.64],"penitent":["fiend",.96],
	"giant_rat":["squeak",1.27],"bat_swarm":["squeak",1.08],"skeleton":["bones",1.],
	"doe":["alarm",1.08],"stag":["alarm",.72],"basilisk":["hawk",.6],
	"giant_toad":["croak",.73],"boar":["boar",.83],"hare":["hare",1.],
	"killer_hare":["hare",.63],"tranes":["hare",.78]
}
var samples := {}
var sample_paths:Dictionary={}
var pool:Array[AudioStreamPlayer] = []
var last := {}
var remaining := {}
var next_cue := {}
var tracked := {}
var animal_tick := 0.

func _prepare_sample_paths() -> void:
	for path in ResourceLoader.list_directory("res://audio"):
		if not path.ends_with(".wav"):continue
		var cue := path.get_basename().left(-1)
		sample_paths.get_or_add(cue,[]).append("res://audio/"+path)

func _load_samples(cue:String)->void:
	if samples.has(cue) or not sample_paths.has(cue):return
	var takes:Array=[]
	for path in sample_paths[cue]:takes.append(load(path))
	samples[cue]=takes

func _active_heartbeat_stage(flow):
	var stage=flow.active
	if flow.destination=="expedition" and is_instance_valid(stage):stage=stage.stage
	if not is_instance_valid(stage) or not stage.has_method("player_mounted"):return null
	return stage

func _sync_heartbeat_stage(flow)->void:
	var stage=_active_heartbeat_stage(flow)
	var alive:bool=is_instance_valid(stage) and stage.hp>0 and is_instance_valid(stage.hud)
	if alive and not stage.hud.debug_vitals.is_empty():alive=float(stage.hud.debug_vitals.health)>0.
	var id:int=stage.get_instance_id() if alive else 0
	if heartbeat_stage==id:
		if id!=0 and not pool.is_empty() and not ambient_paused and pool[0].playing:
			pool[0].stream_paused=stage.has_method("boss_intro_active") and stage.boss_intro_active()
		return
	heartbeat_stage=id
	heartbeat_serial=-1
	if not pool.is_empty():
		pool[0].stop()
		pool[0].stream_paused=false

func heartbeat(stage,blood:float,serial:int)->void:
	var flow=get_parent()
	if not is_instance_valid(stage) or stage!=_active_heartbeat_stage(flow) or stage.paused or stage.hp<=0:return
	_update_ambient_pause(flow)
	_sync_heartbeat_stage(flow)
	# Suppress duplicate dispatch for a repeated draw or a stale actor.
	if ambient_paused or (stage.has_method("boss_intro_active") and stage.boss_intro_active()) or serial==heartbeat_serial:return
	heartbeat_serial=serial
	heartbeat_requests+=1
	# Both original pulse takes have two peaks ~.02 / .24 seconds from
	# start; exact pitch retains that timing across all health levels.
	# The one cue is quiet at full Blood and louder when wounded.
	play("pulse",lerpf(-15.,-32.,clampf(blood,0.,1.)),1.,0.,Vector2.INF,true)

func play(cue:String,db:float=-10.,pitch:float=1.,gap:float=.075,offset:=Vector2.INF,ambient_voice:=false) -> void:
	if not audio_output or (ambient_voice and ambient_paused):return
	_load_samples(cue)
	if not samples.has(cue):return
	var now := Time.get_ticks_msec()
	if now < next_cue.get(cue,0):return
	for voice in pool:
		# Reserve a single existing pool voice for the heartbeat so combat
		# effects cannot starve the visible pulse. Other cues use the rest.
		if (voice==pool[0])!=(cue=="pulse"):continue
		if voice.playing or voice.stream_paused:continue
		var takes:Array = samples[cue]
		var bag:Array=remaining.get_or_add(cue,[])
		if bag.is_empty():
			bag.assign(range(takes.size()))
		var pick:=rng.randi_range(0,bag.size()-1)
		if bag.size()>1 and bag[pick]==last.get(cue,-1):
			pick=(pick+rng.randi_range(1,bag.size()-1))%bag.size()
		var i:int=bag.pop_at(pick)
		last[cue]=i
		next_cue[cue]=now+roundi(gap*1000.)
		voice.set_meta("ambient_voice",ambient_voice)
		voice.stream_paused=false
		voice.bus=&"Master"
		if offset.is_finite() and room!=null:
			var side:=roundi(2.*offset.x/maxf(100.,offset.length()))
			voice.bus=channels.get(side,room_bus)
		voice.stream=takes[i]
		voice.volume_db=db+rng.randf_range(-1.5,.5)
		voice.pitch_scale=pitch if cue=="pulse" else pitch*rng.randf_range(.94,1.06)
		voice.play()
		return

func creature(stage,d,dying:=false,ambient:=false) -> void:
	if not audio_output:return
	var kind := Kinds.family(stage._enemy_sprite(d))
	if kind=="bee_swarm" and Time.get_ticks_msec()<next_cue.get("bees",0):return
	var offset:Vector2=d.pos-stage.player
	var distance:=offset.length()
	if distance>400.:return
	var db := (-20. if ambient else -11.)-24.*smoothstep(45.,400.,distance)
	if not stage._clear_path(stage.player,d.pos):db-=11.
	if kind=="bandit" and (dying or ambient):
		play("gasp" if dying else "leather",db-3.,.85,.075,offset,not dying)
		return
	if kind=="bee_swarm":
		play("bees",db-7.,1.,2.6,offset,not dying)
		return
	if kind=="basilisk":db-=5.
	if kind=="dog" and ambient:
		play("chitter",db,1.,2.,offset,true)
		return
	if kind=="bat_swarm":play("swarm",db,1.3,1.8,offset,not dying)
	if kind in ["winged_snake","basilisk","bat_swarm","drake","dragon"] and not dying:
		play("wings",db-4.,1.16 if kind=="bat_swarm" else .68,.42,offset,true)
	if CALLS.has(kind):
		var call:Array = CALLS[kind]
		var death_pitch:=.92 if call[0]=="hiss" else .77
		play(call[0],db,call[1]*(death_pitch if dying else 1.),.24 if dying else .48,offset,not dying)

func _nearby(flow,dt:float) -> void:
	animal_tick-=dt
	if animal_tick>0.:return
	animal_tick=.05
	var stage=flow.active
	if flow.destination=="expedition" and is_instance_valid(stage):stage=stage.stage
	if not is_instance_valid(stage) or not stage.has_method("_enemy_sprite"):
		tracked.clear()
		return
	if stage.paused:return
	var present:={}
	for d in stage.enemies:
		if d.hp<=0 or stage.player.distance_squared_to(d.pos)>160000.:continue
		var id:int=d.get_instance_id()
		var old:String=tracked.get(id,"")
		present[id]=d.mode
		if d.creature=="bee_swarm" and d.mode!="disperse":
			creature(stage,d,false,d.mode=="idle")
		elif d.mode!=old and (d.mode in ["wind","chant","reanimate","flee"] or (d.mode=="lunge" and old!="wind")):
			creature(stage,d)
		elif d.mode in ["idle","walk","flee"] and rng.randf()<.003:
			creature(stage,d,false,true)
	tracked=present

func _observe_control(control:Node) -> void:
	if control is BaseButton and not control.pressed.is_connected(_press):
		control.pressed.connect(_press.bind(control))

func _press(control:BaseButton) -> void:
	if control.accessibility_name.begins_with("Roll"):
		play("dice",-16.)
	else:
		play("click",-20.)

func _bag() -> void:
	play("buckle",-16.,1. if get_parent().equipment_visible() else .78)

