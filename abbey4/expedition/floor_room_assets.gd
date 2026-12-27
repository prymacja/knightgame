extends RefCounted
## Room-local presentation resources only. Never queue scripts, live
## actor objects, saved state or GPU readbacks. One imported resource in
## flight, retained briefly across short dungeon transitions.
const Kind=preload("res://enemy_kind.gd")
const Layout=preload("res://expedition/layout.gd")
const CAPACITY:=24
var references:Dictionary={}
var order:Array[String]=[]
var pending:=""
var failures:Dictionary={}
var completed_plan_keys:Dictionary={}

func paths_for(sprite:String)->Array[String]:
	var result:Array[String]=[]
	if sprite.is_empty() or sprite=="bandit":return result
	var family:=Kind.family(sprite)
	var path:="res://art/%s_turn"%sprite
	var base:="res://art/%s_turn"%family
	if not ResourceLoader.exists(path+".png") or not ResourceLoader.exists(base+"_spec.png") or not ResourceLoader.exists(base+".tres"):return result
	result.assign([path+".png",base+"_spec.png",base+".tres"])
	if ResourceLoader.exists(base+"_hit_mask.res"):result.append(base+"_hit_mask.res")
	return result

func _retain(path:String,resource:Resource)->void:
	if resource==null:return
	references[path]=resource
	order.erase(path)
	order.append(path)
	while order.size()>CAPACITY:references.erase(order.pop_front())

func collect()->void:
	if pending.is_empty():return
	var status:=ResourceLoader.load_threaded_get_status(pending)
	if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
	if status==ResourceLoader.THREAD_LOAD_LOADED:_retain(pending,ResourceLoader.load_threaded_get(pending))
	else:failures[pending]=true
	pending=""

# Advances exactly one request. A visible actor always uses the existing
# authoritative lazy load, even if an import is still outstanding. A failed
# speculative request never suppresses a real load.
func ready_for(sprite:String)->bool:
	collect()
	for path in paths_for(sprite):
		if references.has(path) or ResourceLoader.has_cached(path) or failures.has(path):continue
		if not pending.is_empty():return false
		if ResourceLoader.load_threaded_request(path,"",false)==OK:
			pending=path
			return false
		# Another preparation owner may already be loading this resource.
		# Do not spin indefinitely or take ownership of its completion.
		failures[path]=true
	return true

func prepare_plan(plan:Dictionary,origin:Vector2)->bool:
	collect()
	if not pending.is_empty():return false
	var key:=hash([plan.get("enemies",[]),origin])
	if completed_plan_keys.has(key):return true
	var sources:Array=plan.get("enemies",[]).duplicate()
	var ranks:=Layout.room_ranks(plan,origin)
	sources.sort_custom(func(a,b):
		var ar:int=int(ranks.get(Layout.room_index(plan,a.position),1000))
		var br:int=int(ranks.get(Layout.room_index(plan,b.position),1000))
		return ar<br if ar!=br else Vector2(a.position).distance_squared_to(origin)<Vector2(b.position).distance_squared_to(origin))
	for source:Dictionary in sources:
		if not ready_for(str(source.sprite)):return false
	if completed_plan_keys.size()>=8:completed_plan_keys.erase(completed_plan_keys.keys()[0])
	completed_plan_keys[key]=true
	return true

func close()->void:
	if not pending.is_empty():
		# Reap a single already-submitted immutable import. No new requests.
		var status:=ResourceLoader.load_threaded_get_status(pending)
		if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS,ResourceLoader.THREAD_LOAD_LOADED]:ResourceLoader.load_threaded_get(pending)
		pending=""
	references.clear()
	order.clear()
	completed_plan_keys.clear()
