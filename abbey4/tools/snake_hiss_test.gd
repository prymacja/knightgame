extends SceneTree
# Test actual Game Flow cue discovery, real spawned actor IDs and the
# production proximity/attack/death dispatcher. The Dummy driver remains
# silent; optional real-driver verification also decodes the playing bank.
const Sound=preload("res://soundscape.gd")
class Probe extends Sound:
	var calls:Array=[]
	func play(cue:String,db:float=-10.,pitch:float=1.,gap:float=.075,offset:=Vector2.INF,ambient_voice:=false)->void:
		calls.append({"cue":cue,"db":db,"pitch":pitch,"gap":gap,"offset":offset,"ambient":ambient_voice})
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _initialize()->void:
	run.call_deferred()
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	for i in 3:await process_frame
	var flow=current_scene
	flow.open_destination("dungeon")
	for i in 3:await process_frame
	var stage=flow.active
	stage.set_physics_process(false);stage.set_process(false);stage.paused=false
	stage.enemies.clear();stage.has_regent=false;stage.walls=[];stage.obstacles.clear();stage.voids=[]
	stage.player=Vector2(420,300)
	var live=flow._soundscape
	live.set_process(false)
	var probe=Probe.new()
	probe.audio_output=true
	probe._prepare_sample_paths()
	probe._load_samples("hiss")
	var bank:Array=probe.samples.get("hiss",[])
	check(bank.size()==3,"Real cue discovery imports all three numbered dry snake hisses")
	for i in bank.size():
		var clip:AudioStreamWAV=bank[i]
		check(clip.mix_rate==48000 and not clip.stereo and clip.get_length()>.70 and clip.get_length()<.94 and clip.data.size()>1000,
			"Imported mono take %d has a valid duration, rate and audio payload"%i)
	for kind:String in ["giant_snake","two_legged_snake","winged_snake","king_cobra"]:
		var d=stage.Devil.new();d.pos=stage.player+Vector2(80,0);stage._configure_enemy(d,kind)
		stage.enemies.assign([d]);d.mode="wind";probe.calls.clear();probe.tracked.clear();probe.animal_tick=0.
		probe._nearby(flow,.06)
		var count:=0
		for call:Dictionary in probe.calls:
			if call.cue=="hiss":count+=1
		check(count==1,kind+" real attack transition emits one hiss")
		var attack:Dictionary=probe.calls.back().duplicate()
		check(attack.cue=="hiss" and attack.gap==.48 and attack.pitch>=.88 and attack.offset==Vector2(80,0),kind+" keeps proximity, cooldown and sibilant pitch")
		probe.calls.clear();probe.creature(stage,d,false,true)
		var idle:Dictionary=probe.calls.back()
		check(idle.cue=="hiss" and is_equal_approx(attack.db-idle.db,9.) and idle.ambient,kind+" idle hiss stays quieter")
		probe.calls.clear();probe.creature(stage,d,true)
		var death:Dictionary=probe.calls.back()
		check(death.cue=="hiss" and is_equal_approx(death.pitch,attack.pitch*.92) and death.gap==.24 and not death.ambient,kind+" dying hiss keeps a dry, unpitched-exhale character")
		probe.calls.clear();d.pos=stage.player+Vector2(405,0);probe.creature(stage,d)
		check(probe.calls.is_empty(),kind+" respects original distance culling")
		d.pos=stage.player+Vector2(80,0);stage.walls=[Rect2(450,290,10,20)];probe.calls.clear();probe.creature(stage,d)
		check(is_equal_approx(attack.db-probe.calls.back().db,11.),kind+" keeps existing obstructed-call attenuation")
		stage.walls=[]
	# With a real audio driver, exercise the production Voice -> Master path
	# as well, measuring the captured decoded PCM. No native voices on Dummy.
	if live.audio_output:
		var capture=AudioEffectCapture.new();AudioServer.add_bus_effect(0,capture)
		for voice:AudioStreamPlayer in live.pool:voice.stop()
		for voice:AudioStreamPlayer in live.beds.values():voice.stop()
		var d=stage.enemies[0];d.pos=stage.player+Vector2(80,0)
		live.next_cue.clear();live.creature(stage,d)
		var found:=false
		for voice:AudioStreamPlayer in live.pool:
			if voice.playing and voice.stream in live.samples.hiss:found=true
		check(found,"Production voice pool starts a real imported hiss")
		await create_timer(.48).timeout
		var pcm:=capture.get_buffer(capture.get_frames_available())
		var square:=0.
		for frame:Vector2 in pcm:square+=frame.length_squared()*.5
		check(not pcm.is_empty() and sqrt(square/maxi(1,pcm.size()))>.001,"Real master bus receives decoded hiss PCM")
		AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	probe.free()
	print("Snake hiss audit: %d checks, %d failures"%[checks,failures])
	quit(failures)
