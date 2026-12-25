extends SceneTree
const Region=preload("res://world_region.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func sig(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data)
	return h.finish().hex_encode()
func map_digest(region:Region)->String:
	var bytes:=PackedByteArray()
	for p:Dictionary in region.props+region.bridges:
		bytes.append_array(var_to_bytes([p.origin,p.depth,p.texture.get_size()]))
		bytes.append_array(p.texture.get_image().get_data())
	return sig(bytes)
func run()->void:
	var r:=Region.new("user://world-rotation-test-no-extras.json")
	var expected:Array[Dictionary]=[]
	var sources:Array=[]
	var variants:Dictionary={}
	for p in r.spec.props:
		if p.kind=="knight":continue
		var image:=r._texture(p.kind)
		if absf(p.get("angle",0.))>.01:
			var angle:=deg_to_rad(p.angle)
			sources.append([image,angle])
			variants[[p.kind,angle]]=true
			image=r._rotate_piece(image,angle)
		expected.append(r._sprite(image,Region.point(p.position),p.get("anchor","ground")=="center"))
	expected.sort_custom(func(a,b):return a.depth<b.depth)
	check(expected.size()==r.props.size(),"Every authored prop exists")
	if expected.size()!=r.props.size():quit(failures+1);return
	var map_equal:=true
	for i in expected.size():
		var a:Dictionary=expected[i];var b:Dictionary=r.props[i]
		map_equal=map_equal and a.origin==b.origin and a.depth==b.depth and a.texture.get_size()==b.texture.get_size() and a.texture.get_image().get_data()==b.texture.get_image().get_data()
	check(map_equal,"Full authored prop list matches independent uncached construction")
	print("BASELINE MAP ",map_digest(r)," ",sig(r.navigation.get_data())," ",sig(r.solids.get_data())," ",sig(r.decks.get_data()))
	var old_ms:Array[float]=[];var new_ms:Array[float]=[]
	for i in 7:
		var before:Array[Texture2D]=[];var after:Array[Texture2D]=[];var cache:Dictionary={}
		for mode in [i%2,1-i%2]:
			var start:=Time.get_ticks_usec()
			for input:Array in sources:
				if mode==0:before.append(r._rotate_piece(input[0],input[1]))
				else:after.append(r._cached_rotation(cache,input[0],input[1]))
			var elapsed:float=(Time.get_ticks_usec()-start)/1000.
			if mode==0:old_ms.append(elapsed)
			else:new_ms.append(elapsed)
		for j in before.size():
			check(before[j].get_size()==after[j].get_size() and before[j].get_image().get_data()==after[j].get_image().get_data(),"Native rotation parity "+str(j))
		var unique:Dictionary={}
		for tex in after:unique[tex.get_instance_id()]=true
		check(before.size()==sources.size() and unique.size()==variants.size(),"Exactly one texture for each authored source-angle pair")
	old_ms.sort();new_ms.sort()
	print("World rotation paired median old/new ms ",old_ms[3]," / ",new_ms[3])
	print("World rotation cache audit: ",checks," checks, ",failures," failures")
	quit(failures)
