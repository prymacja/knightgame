extends Node

const OutdoorGrade = preload("res://outdoor_light.gd")
var beds := {}
var targets := {}
var refresh := 0.
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	for key in ["day","night","vault","water","fire","market"]:
		var voice := AudioStreamPlayer.new()
		var stream: AudioStreamOggVorbis = load("res://audio/"+key+".ogg")
		stream.loop = true
		voice.stream = stream
		voice.volume_db = -80.
		add_child(voice)
		beds[key] = voice

func _process(dt:float) -> void:
	refresh -= dt
	if refresh <= 0.:
		refresh = .1
		_mix(get_parent())
	for key in beds:
		var voice:AudioStreamPlayer = beds[key]
		var goal:float = targets.get(key,0.)
		if goal > 0. and not voice.playing:
			voice.play(rng.randf()*voice.stream.get_length())
		if voice.playing:
			voice.volume_linear = lerpf(voice.volume_linear,goal,1.-exp(-dt*2.6))
			if goal == 0. and voice.volume_linear < .0002:
				voice.stop()

func _mix(flow) -> void:
	targets.clear()
	var game = flow.active
	if not is_instance_valid(game):
		targets.fire = .16
		return
	var campaign:bool = flow.destination == "expedition"
	var stage = game.stage if campaign else game
	if not is_instance_valid(stage):return
	var indoors:bool = not campaign or (game._in_floor() and not game._in_encounter())
	var camp:bool = campaign and is_instance_valid(game.surface_camp)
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
		if settlement:targets.market = .23*sun
	targets.fire = .54 if camp else .48*fire
	if flow.tuning.visible or flow.equipment.visible:
		for key in targets:targets[key] *= .35
