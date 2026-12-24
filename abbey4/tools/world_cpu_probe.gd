extends SceneTree
# Reproducible CPU workload and full-output SHA-256 sampler; not a timing-sensitive CI gate.
const Region=preload("res://world_region.gd")
const Camp=preload("res://surface_camp.gd")
const Art=preload("res://expedition/wilderness_art.gd")
const Population=preload("res://settlement_population.gd")
const Flask=preload("res://throwables.gd")
func _initialize()->void:call_deferred("run")
func ms(start:int)->float:return (Time.get_ticks_usec()-start)/1000.
func sig(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data)
	return h.finish().hex_encode()
func run()->void:
	var region:Region
	var loads:Array=[]
	for i in 5:
		var started:=Time.get_ticks_usec()
		region=Region.new("user://optimization-probe-does-not-exist.json")
		loads.append(ms(started))
	print("WORLD INIT ms ",loads)
	print("MAP NAV/SOLIDS/DECKS ",sig(region.navigation.get_data())," ",sig(region.solids.get_data())," ",sig(region.decks.get_data()))
	var arr:=PackedByteArray()
	for p:Dictionary in region.props+region.bridges:
		arr.append_array(var_to_bytes([p.origin,p.depth,p.texture.get_size()]))
		arr.append_array(p.texture.get_image().get_data())
	print("MAP PROPS ",sig(arr))
	var pos:=Region.point(region.spec.town.castle)*Region.PITCH+Vector2(46,4)
	var path:=PackedVector2Array()
	var speeds:=PackedFloat64Array()
	var started:=Time.get_ticks_usec()
	for i in 4000:
		var dir:=Vector2.from_angle(floori(i/150.)*PI/4.)
		speeds.append(region.travel_multiplier(pos))
		pos=region.travel(pos,dir,172.,1./60.)
		path.append(pos)
	print("WORLD TRAVEL 4000 ms ",ms(started)," bytes ",sig(speeds.to_byte_array())," positions ",sig(path.to_byte_array()))
	for i in 3:
		var clock:float=[25.,438.,1002.][i]
		started=Time.get_ticks_usec()
		var img:=Camp.make_ground(34729+i,clock)
		print("CAMP ",clock," ms ",ms(started)," bytes ",sig(img.get_data()))
	var ext:=Rect2(Vector2(50,120),Vector2(920,680))
	for i in 3:
		var terrain:String=["plains","road","forest"][i]
		started=Time.get_ticks_usec()
		var ground:=Art.ground({"seed":17321+i,"terrain":terrain,"axis":Vector2(.6,.8),"bounds":ext},ext).get_image()
		print("ARENA ",terrain," ms ",ms(started)," bytes ",sig(ground.get_data()))
	var pop:=Population.new()
	started=Time.get_ticks_usec()
	pop.populate(false,Rect2(50,145,1180,475),[],Vector2(650,350),31719)
	print("VILLAGE entry ms ",ms(started)," count ",pop.actors.size())
	started=Time.get_ticks_usec()
	for i in 1000:
		var hero:=Vector2(640+sin(i*.013)*330,380+cos(i*.009)*70)
		for a in pop.actors:pop._update_actor(a,1./60.,hero)
	var people:Array=[]
	for a in pop.actors:people.append([a.position,a.heading,a.phase,a.wait,a.walking,a.target])
	print("VILLAGE 1000 AI ticks ms ",ms(started)," bytes ",sig(var_to_bytes(people)))
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	g.set_process(false);g.set_physics_process(false);g.enemies.clear()
	g.player=Vector2(820,340)
	var component:Flask=g.throwables
	started=Time.get_ticks_usec()
	for i in 24:
		component._shatter("water_bottle",Vector2(760+(i%6)*55,110+floori(i/6.)*82))
	for i in 8:
		component._shatter("flame_flask",Vector2(770+i*30.,230.))
	print("THROW PATCHES 32 ms ",ms(started))
	var pixels:=PackedByteArray()
	for patch in component.zones:pixels.append_array(component.images[patch.seed].alpha.get_data())
	print("THROW PIGMENT ",sig(pixels))
	var hit:=0
	var wet:=PackedByteArray()
	started=Time.get_ticks_usec()
	for i in 16000:
		var p:=Vector2(600+(i%100)*7,100+((i/100)%80)*6)
		var water:=component.water_at(p)
		wet.append(1 if water else 0)
		if water:hit+=1
	print("THROW WATER QUERY 16000 ms ",ms(started)," hits ",hit," sig ",sig(wet))
	# Existing real enemy actor classes, local fire patches, no render.
	for i in 8:
		var d=g.Devil.new();g._configure_enemy(d,"penitent");d.pos=Vector2(800+i*15,350);g.enemies.append(d)
	started=Time.get_ticks_usec()
	for i in 500:component.advance(.001)
	print("THROW 500 physics ticks ms ",ms(started))
	quit()
