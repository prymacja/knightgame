extends RefCounted
# Imported pigment/material resources load off the main thread. The engine
# previously leaked RefCounteds when the complete script graph was threaded,
# so compile its remaining stages on the main thread, one stage per callback,
# before the player makes a choice. Keep references until expedition exit.
const SCENE_PATH:="res://expedition/wilderness_floor.tscn"
const TEXTURES:=[
	"regent","knight","penitent","cantor","amphisbaena","iron","penitent_turn","cantor_turn",
	"iron_spec","penitent_turn_spec","cantor_turn_spec","regent_spec","knight_spec","penitent_spec","cantor_spec","amphisbaena_spec"]
const SCRIPTS:=[
	"expedition/wilderness_props.gd","expedition/wilderness_hives.gd","expedition/wilderness_layout.gd",
	"paving.gd","masonry.gd","regent_fade.gd","toad_tongue.gd","bat_swarm.gd","overlay.gd",
	"painting.gd","abbey.gd","expedition/floor.gd"]
var references:Array=[]
var requests:Array[String]=[]
var texture_index:=0
var script_index:=0
var deferred_outdoor_roots:Array[String]=[]
var scene:PackedScene
var max_step_usec:=0
var sun_slot:=-1
var sun_index:=0
var ground_task:=-1
var ground_job:GroundJob
var ground_art:Script

class GroundJob extends RefCounted:
	var art:Script
	var plan:Dictionary
	var extent:Rect2
	var source:Array[Image]
	var image:Image
	var mutex:=Mutex.new()
	var cancelled:=false
	func cancel()->void:
		mutex.lock()
		cancelled=true
		mutex.unlock()
	func is_cancelled()->bool:
		mutex.lock()
		var value:=cancelled
		mutex.unlock()
		return value
	func generate()->void:
		image=art.ground_image(plan,extent,source,is_cancelled)

func step(allow_compile:=true,dungeon_only:=false)->void:
	if scene!=null:return
	var started:=Time.get_ticks_usec()
	_step(allow_compile,dungeon_only)
	max_step_usec=maxi(max_step_usec,Time.get_ticks_usec()-started)

func _step(allow_compile:bool,dungeon_only:bool)->void:
	for i in range(requests.size()-1,-1,-1):
		var path:=requests[i]
		var status:=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
		if status==ResourceLoader.THREAD_LOAD_LOADED:references.append(ResourceLoader.load_threaded_get(path))
		requests.remove_at(i)
	while requests.size()<3 and texture_index<TEXTURES.size():
		var path:="res://art/"+str(TEXTURES[texture_index])+".png"
		texture_index+=1
		if ResourceLoader.has_cached(path):references.append(load(path));continue
		if ResourceLoader.load_threaded_request(path,"Texture2D")==OK:requests.append(path)
	if texture_index<TEXTURES.size() or not requests.is_empty() or not allow_compile:return
	if not dungeon_only and not deferred_outdoor_roots.is_empty():
		# Later wilderness choices still compile every skipped root one
		# at a time; don't shift their cost into a monolithic PackedScene.
		references.append(load(deferred_outdoor_roots.pop_front()))
		return
	if dungeon_only:
		while script_index<3:
			deferred_outdoor_roots.append("res://"+str(SCRIPTS[script_index]))
			script_index+=1
	if script_index<SCRIPTS.size():
		var path:="res://"+str(SCRIPTS[script_index])
		var started:=Time.get_ticks_usec()
		references.append(load(path))
		if OS.has_environment("KNIGHTGAME_FLOOR_PREP_TRACE"):print("FLOOR_PREP ",path," ",(Time.get_ticks_usec()-started)/1000.," ms")
		script_index+=1
	else:scene=load(SCENE_PATH)

func obtain()->PackedScene:
	# Synchronous restore/direct admin calls retain the established contract.
	# Normal interactive picker waits for ready() instead of blocking here.
	if scene==null:scene=load(SCENE_PATH)
	return scene

func ready()->bool:return scene!=null

# Dungeon and wilderness share the expensive base scene scripts. The
# former may stop once its actual dependency is compiled; it need not
# instantiate or load the wilderness PackedScene merely to enter Floor 1.
func floor_ready()->bool:
	return scene!=null or script_index>=SCRIPTS.size() or ResourceLoader.has_cached("res://expedition/floor.gd")

func request_ground(plan:Dictionary,extent:Rect2)->void:
	collect_ground()
	if ground_art==null:ground_art=load("res://expedition/wilderness_art.gd")
	if ground_art.ground_cached(plan,extent):return
	if ground_task!=-1:
		# A just-stopped map position can differ from an idle speculative
		# job. Retire that job cooperatively; never wait on it in input.
		if ground_art.ground_key(ground_job.plan,ground_job.extent)!=ground_art.ground_key(plan,extent):ground_job.cancel()
		return
	ground_job=GroundJob.new()
	ground_job.art=ground_art
	ground_job.plan=plan.duplicate(true)
	ground_job.extent=extent
	ground_job.source=ground_art.ground_sources()
	ground_task=WorkerThreadPool.add_task(ground_job.generate,false,"Prepare encounter terrain")

# Tree projections are fixed for a solar slot; amortize the first
# encounter's exact 65ms worth of masks while the choice is on screen.
func warm_sun(minutes:float)->void:
	if ground_art==null:return
	var slot:int=ground_art.sun_slot(minutes)
	if slot!=sun_slot:
		sun_slot=slot
		sun_index=0
	if sun_index>=11:return
	while sun_index<11 and ground_art.sun_shadow_ready(sun_index,slot):sun_index+=1
	if sun_index<11:
		ground_art.sun_shadow(sun_index,slot)
		sun_index+=1

func cancel_ground()->void:
	if ground_task!=-1:ground_job.cancel()

func collect_ground()->void:
	if ground_task==-1 or not WorkerThreadPool.is_task_completed(ground_task):return
	_finish_ground()

func _finish_ground()->void:
	WorkerThreadPool.wait_for_task_completion(ground_task)
	if ground_job.image!=null and not ground_job.is_cancelled():ground_art.cache_ground(ground_job.plan,ground_job.extent,ground_job.image)
	ground_task=-1
	ground_job=null

func ground_ready(plan:Dictionary,extent:Rect2)->bool:
	collect_ground()
	return ground_art!=null and ground_art.ground_cached(plan,extent)

func close()->void:
	if ground_task!=-1:
		cancel_ground()
		_finish_ground()
	# Reap submitted image-resource requests even if the player leaves
	# before selecting an encounter. Never start a new load during exit.
	for path:String in requests:
		var status:=ResourceLoader.load_threaded_get_status(path)
		if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS,ResourceLoader.THREAD_LOAD_LOADED]:references.append(ResourceLoader.load_threaded_get(path))
	requests.clear()
	references.clear()
