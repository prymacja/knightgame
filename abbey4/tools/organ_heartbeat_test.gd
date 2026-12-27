extends SceneTree
# Drive the actual stage/HUD/pool path with exact phase stepping.
# With PulseAudio (including a null sink), capture real decoded master PCM.
const Clock=preload("res://organ_vitals_clock.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1
func frames()->void:
	for i in 3:await process_frame
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://organ-heartbeat-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await frames()
	var stage=demo.stage
	demo.set_process(false);stage.set_process(false);stage.set_physics_process(false);stage.hud.set_process(false)
	var sound=flow._soundscape
	sound.set_process(false)
	for voice:AudioStreamPlayer in sound.pool+sound.beds.values():voice.stop();voice.stream_paused=false
	stage.hp=100
	stage.hud.organ_clock=Clock.new()
	sound.heartbeat_serial=-1
	stage.hud.enable_debug_vitals(true)
	stage.hud.set_debug_vital("health",.01)
	var initial:int=sound.heartbeat_requests
	var capture:AudioEffectCapture
	var bus_index:=-1
	if sound.audio_output:
		capture=AudioEffectCapture.new()
		capture.buffer_length=1.
		bus_index=AudioServer.get_bus_effect_count(0)
		AudioServer.add_bus_effect(0,capture)
	stage.hud._update_organ_vitals(0.)
	check(sound.heartbeat_requests==initial+1 and stage.hud.organ_clock.heart_frame()==2,"One actual HUD event starts the first contraction and requests one existing cue")
	if sound.audio_output:
		var pulse:AudioStreamPlayer=sound.pool[0]
		check(pulse.playing and pulse.stream in sound.samples.pulse and is_equal_approx(pulse.pitch_scale,1.),"Reserved actual voice uses an original imported pulse take at exact pitch")
	sound.heartbeat(stage,.01,stage.hud.organ_clock.beat_count)
	stage.hud._update_organ_vitals(.02)
	check(sound.heartbeat_requests==initial+1 and stage.hud.organ_clock.heart_frame()==2,"Repeated dispatch rejected, first sound peak shares first contraction")
	stage.hud._update_organ_vitals(.22)
	check(sound.heartbeat_requests==initial+1 and stage.hud.organ_clock.heart_frame()==1,"Second native contraction shares the .24-s second sample peak without a second cue")
	if sound.audio_output:
		# The simulation clock may advance quickly in a headless renderer.
		# Wait for the actual audio mixer, not a simulated SceneTree timer.
		var due:=Time.get_ticks_msec()+6000
		while capture.get_frames_available()<roundi(AudioServer.get_mix_rate()*.46) and Time.get_ticks_msec()<due:
			await process_frame
		var pcm:=capture.get_buffer(capture.get_frames_available())
		var window:=roundi(AudioServer.get_mix_rate()*.01)
		var energies:Array[float]=[]
		for start in range(0,pcm.size(),window):
			var square:=0.
			var count:=mini(window,pcm.size()-start)
			for i in count:square+=Vector2(pcm[start+i]).length_squared()*.5
			energies.append(sqrt(square/maxi(1,count)))
		var peak:=0.
		for energy in energies:peak=maxf(peak,energy)
		var groups:Array[int]=[]
		var previous:=-99
		for i in energies.size():
			if energies[i]>peak*.30 and peak>.002:
				if i-previous>5:groups.append(i)
				previous=i
		print("Decoded pulse: ",pcm.size()," frames, RMS peak ",peak,", impulse groups ",groups)
		check(groups.size()==2 and groups[1]-groups[0]>=18 and groups[1]-groups[0]<=27,"Master PCM contains exactly one decoded lub-dub with the expected impulse spacing")
		AudioServer.remove_bus_effect(0,bus_index)
	stage.hud._update_organ_vitals(.24)
	check(sound.heartbeat_requests==initial+2 and stage.hud.organ_clock.heart_frame()==2,"Low Blood advances the second cycle in under half a second")
	stage.pause_game()
	sound._update_ambient_pause(flow)
	var before:Array=[sound.heartbeat_requests,stage.hud.organ_clock.heart_phase,stage.hud.organ_clock.since_beat]
	stage.hud._update_organ_vitals(10.)
	check(before==[sound.heartbeat_requests,stage.hud.organ_clock.heart_phase,stage.hud.organ_clock.since_beat] and (not sound.audio_output or sound.pool[0].stream_paused),"Pause freezes one shared phase and the actual pulse voice")
	stage.resume_game();sound._update_ambient_pause(flow)
	stage.hud.set_debug_vital("health",0.)
	stage.hud._update_organ_vitals(10.)
	check(sound.heartbeat_requests==initial+2 and stage.hud.organ_clock.heart_frame()==0,"Zero preview Blood stops the heart without killing or mutating the knight")
	print("Organ heartbeat audit: ",checks," checks, ",failures," failures")
	quit(failures)
