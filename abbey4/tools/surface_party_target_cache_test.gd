extends SceneTree
# Original arc-length interpolation is the oracle; force its calculation on
# every stationary frame in a separate real surface actor instance.
const Party=preload("res://surface_party.gd")
const Pop=preload("res://settlement_population.gd")
const Horse=preload("res://horse_drive.gd")

class Reference extends Party:
	func _standing_targets()->PackedVector2Array:
		standing_targets.clear()
		standing_gap=lead_gap
		for i in actors.size():standing_targets.append(_sample(lead_gap+SPACING*(i+1)))
		return standing_targets

var checks:=0
var failures:=0
var exclusion:=Rect2()
var valid:=func(at:Vector2)->bool:
	return Rect2(0,0,1800,1800).has_point(at) and (not exclusion.has_area() or not exclusion.has_point(at))
func _initialize()->void:call_deferred("run")
func check(ok:bool,what:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func roster()->Array[Dictionary]:
	var pop:=Pop.new();pop.rng.seed=177
	var records:Array[Dictionary]=[]
	var roles:=["knight","woman","elder","priest","monk","nun","knight","woman"]
	for i in roles.size():
		var role:String=roles[i]
		var look:Dictionary=pop._look_for(role)
		records.append({"id":"surface-cache-%d"%i,"name":"Companion %d"%i,"role":role,"body":pop._body(role),"look":look,"combat":role=="knight","hp":100.,"price":40})
	return records
func state(p)->Array:
	var result:Array=[p.history.duplicate(),p.cursor,p.last_build_count]
	for actor:Dictionary in p.actors:
		result.append([actor.position,actor.heading,actor.walking,actor.phase,actor.pose.get("key"),actor.cache.keys()])
	return result
func native_equal(a,b)->bool:
	for i in a.actors.size():
		var one:Dictionary=a.actors[i].pose;var two:Dictionary=b.actors[i].pose
		if one.is_empty()!=two.is_empty():return false
		if not one.is_empty() and (one.offset!=two.offset or one.size!=two.size or one.texture.get_image().get_data()!=two.texture.get_image().get_data()):return false
	return true

func run()->void:
	var records:=roster()
	for mounted:bool in [false,true]:
		var expected:=Reference.new();var actual:=Party.new()
		var at:=Vector2(650,650)
		if mounted:
			expected.lead_gap=Horse.FOLLOWER_LEAD;actual.lead_gap=Horse.FOLLOWER_LEAD
		expected.set_party(records,at,Vector2.RIGHT,valid)
		actual.set_party(records,at,Vector2.RIGHT,valid)
		var exact:=true
		for i in 180:
			expected.advance(at,Vector2.RIGHT,1./60.,valid)
			actual.advance(at,Vector2.RIGHT,1./60.,valid)
			exact=exact and state(expected)==state(actual)
		check(exact and native_equal(expected,actual),"Exact eight-member stationary state and native art "+str(mounted))
		var saved:=actual.standing_targets
		var point_matches:=true
		for i in actual.actors.size():
			point_matches=point_matches and saved[i]==actual._sample(actual.lead_gap+Party.SPACING*(i+1))
		check(point_matches and saved.size()==8,"Cached raw targets match original arc arithmetic "+str(mounted))
		# A stationary leader is still tested against new validity conditions.
		exclusion=Rect2(actual.actors[0].position-Vector2(4,4),Vector2(8,8))
		expected.advance(at,Vector2.DOWN,1./60.,valid);actual.advance(at,Vector2.DOWN,1./60.,valid)
		check(state(expected)==state(actual),"Stationary current validity and mounted steering are not cached "+str(mounted))
		exclusion=Rect2()
		exact=true
		for i in 160:
			var direction:=Vector2.RIGHT if i<40 else Vector2.DOWN if i<80 else Vector2.LEFT if i<120 else Vector2.UP
			if i%20<15:at+=direction*3.2
			expected.advance(at,direction,1./60.,valid)
			actual.advance(at,direction,1./60.,valid)
			exact=exact and state(expected)==state(actual)
			if i%10==0:exact=exact and native_equal(expected,actual)
		check(exact,"Exact moving, turning, stopping and actual native pose images "+str(mounted))
		expected.lead_gap=0. if mounted else Horse.FOLLOWER_LEAD
		actual.lead_gap=expected.lead_gap
		expected.advance(at,Vector2.DOWN,1./60.,valid);actual.advance(at,Vector2.DOWN,1./60.,valid)
		check(state(expected)==state(actual),"Changing lead gap invalidates raw targets "+str(mounted))
		var smaller:Array[Dictionary]=records.slice(0,4)
		expected.set_party(smaller,at,Vector2.RIGHT,valid);actual.set_party(smaller,at,Vector2.RIGHT,valid)
		expected.advance(at,Vector2.RIGHT,1./60.,valid);actual.advance(at,Vector2.RIGHT,1./60.,valid)
		check(state(expected)==state(actual) and actual.standing_targets.size()==4,"Replacing roster invalidates raw targets "+str(mounted))
		at=Vector2(100,300)
		expected.advance(at,Vector2.DOWN,1./60.,valid);actual.advance(at,Vector2.DOWN,1./60.,valid)
		check(state(expected)==state(actual) and native_equal(expected,actual),"Exact border reset and relocation "+str(mounted))
	print("Surface target cache audit ",checks," checks, ",failures," failures")
	quit(failures)
