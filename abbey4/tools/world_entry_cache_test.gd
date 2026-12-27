extends SceneTree
const Region=preload("res://world_region.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames()->void:
	await process_frame;await process_frame
func same_sprites(a:Array,b:Array)->bool:
	if a.size()!=b.size():return false
	var compared:Dictionary={}
	for i in a.size():
		var x:Dictionary=a[i];var y:Dictionary=b[i]
		if x.origin!=y.origin or x.depth!=y.depth or x.get("extra",false)!=y.get("extra",false) or x.texture.get_size()!=y.texture.get_size():return false
		var key:=[x.texture.get_instance_id(),y.texture.get_instance_id()]
		if not compared.has(key):
			if x.texture.get_image().get_data()!=y.texture.get_image().get_data():return false
			compared[key]=true
	return true
func capture(stage,r:Region)->Image:
	stage.region=r;stage.ground.material=r.material
	r.material.set_shader_parameter("margin",stage.MAP_SIZE/(2*Region.PITCH));stage._update_camera()
	await frames();await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func run()->void:
	var path:="user://world-entry-test-"+str(Time.get_ticks_usec())+".json"
	var ref:=Region.new(path,false);var seed:=Region.new(path);var candidate:=Region.new(path)
	check(ref.spec==candidate.spec and ref.anchors==candidate.anchors,"Exact authored map and decoration anchors")
	for name:String in ["navigation","road_field","biome_field","settlement_field","solids","decks"]:
		var a:Image=ref.get(name);var b:Image=candidate.get(name)
		check(a.get_size()==b.get_size() and a.get_data()==b.get_data() and a!=b,name+" private native map bytes unchanged")
	check(same_sprites(ref.props,candidate.props) and same_sprites(ref.bridges,candidate.bridges),"All authored prop and bridge placement/depth/native pigment exact")
	var uniforms:=true
	for uniform in ref.material.shader.get_shader_uniform_list():
		var a:Variant=ref.material.get_shader_parameter(uniform.name);var b:Variant=candidate.material.get_shader_parameter(uniform.name)
		if a!=b:print("UNIFORM DIFF ",uniform.name," ",a," / ",b)
		uniforms=uniforms and a==b
	check(ref.material!=candidate.material and uniforms,"Independent world shader material with original uniform resources")
	var ground:=Vector2i(-1,-1)
	for y in range(10,Region.SIZE.y,7):
		for x in range(10,Region.SIZE.x,7):
			if candidate.can_place_decoration(Vector2i(x,y)):ground=Vector2i(x,y);break
		if ground.x>=0:break
	check(ground.x>=0 and candidate.edit("oak",ground),"Actual map editor writes one decoration in isolated extras")
	var reopened:=Region.new(path);check(reopened.extras.size()==1 and reopened.props.size()==ref.props.size()+1 and seed.extras.is_empty(),"Reentry reads fresh editor extras; template and other instance untouched")
	check(reopened.edit("") and Region.new(path).extras.is_empty(),"Removing editor extra persists without stale cached art")
	candidate.navigation.set_pixel(0,0,Color.WHITE);candidate.props[0].origin=Vector2(-1,-1);candidate.material.set_shader_parameter("margin",Vector2(12.,34.))
	var untouched:=Region.new(path)
	check(untouched.navigation.get_data()==ref.navigation.get_data() and untouched.props[0].origin==ref.props[0].origin and untouched.material.get_shader_parameter("margin")==ref.material.get_shader_parameter("margin"),"Private field, prop and shader edits cannot contaminate future world entries")
	var old_ms:Array[float]=[];var new_ms:Array[float]=[]
	for trial in 8:
		for cached:bool in ([false,true] if trial%2 else [true,false]):
			var start:=Time.get_ticks_usec();var r:=Region.new(path,cached);var ms:=float(Time.get_ticks_usec()-start)/1000.
			if cached:new_ms.append(ms)
			else:old_ms.append(ms)
			check(r.props.size()==ref.props.size(),"Paired world build retains authored props "+str(trial)+" cache "+str(cached))
	old_ms.sort();new_ms.sort();print("WORLD authored rebuild/cache median ms ",(old_ms[3]+old_ms[4])*.5," / ",(new_ms[3]+new_ms[4])*.5)
	change_scene_to_file("res://game_flow.tscn");await frames();current_scene.open_destination("expedition");await frames();var demo=current_scene.active
	demo.store.directory="user://world-entry-run-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo._open_surface("world");await frames();var stage=demo.stage
	check(stage.region.props.size()==ref.props.size(),"Actual expedition world entry uses complete authored base")
	if DisplayServer.get_name()!="headless":
		stage.set_process(false);demo.set_process(false)
		# Compare the actual scene before the unrelated time-dependent CRT jitter.
		current_scene.set_process(false);current_scene.screen_display.hide();root.get_node("GamePointer").hide()
		var a:=await capture(stage,ref);var b:=await capture(stage,untouched);var again:=await capture(stage,ref)
		print("VIEW world A/B ",a.get_data()==b.get_data()," A/A ",a.get_data()==again.get_data())
		a.save_png(OS.get_temp_dir().path_join("entry-world-a.png"));b.save_png(OS.get_temp_dir().path_join("entry-world-b.png"));again.save_png(OS.get_temp_dir().path_join("entry-world-again.png"))
		check(a.get_data()==b.get_data() and a.get_data()==again.get_data(),"Actual frozen World Map A/B/A viewport exact")
		b.save_png(OS.get_temp_dir().path_join("world-entry-cache.png"))
	DirAccess.remove_absolute(path)
	print("World entry cache audit: ",checks," checks, ",failures," failures");quit(failures)
