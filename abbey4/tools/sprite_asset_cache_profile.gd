extends SceneTree
# Diagnostic only. Invoke this unchanged script against a baseline and
# candidate project in sequential isolated processes. No timing threshold
# in CI, no account save writes, no cached art simplification.
const Enemy=preload("res://enemy_studio_rig.gd")
const Rig=preload("res://wardrobe.gd")
func _initialize()->void:run.call_deferred()
func median(values:Array[float])->float:
	values.sort()
	return values[values.size()/2]
func run()->void:
	var cold:Array[float]=[]
	var frames:Array[float]=[]
	var memory:Array=[]
	for i in 3:
		var r:=Enemy.new()
		for id in ["dragon","drake","basilisk","wolf","bear","giant_toad","stag"]:
			var start:=Time.get_ticks_usec()
			r.select_entity(id);r.render("Idle",0,2)
			cold.append((Time.get_ticks_usec()-start)/1000.)
			var motion:String="Walk" if r.motions().has("Walk") else "Run"
			start=Time.get_ticks_usec()
			for repeat in 5:
				for h in 8:
					for f in 4:
						r.render(motion,f,h)
						var tex:=r.display_texture()
			frames.append((Time.get_ticks_usec()-start)/1000.)
			memory.append(OS.get_static_memory_usage())
	print("Enemy select ms ",cold," median ",median(cold))
	print("Enemy 160 rendered AtlasTexture poses ms ",frames," median ",median(frames)," memory MB ",float(memory.max())/1048576.)
	var rig:=Rig.new();rig.look.merge({"chest":"chestplate","head":"helmet","right_arm":"sword","left_arm":"shield","crest":"cross"},true)
	var first:=Time.get_ticks_usec()
	for h in 8:
		for f in 8:rig.render("Walk",f,h)
	print("Cold wardrobe turns ms ",(Time.get_ticks_usec()-first)/1000.)
	var turns:Array[float]=[]
	for i in 5:
		first=Time.get_ticks_usec()
		for h in 8:
			for f in 8:rig.render("Walk",f,h)
		turns.append((Time.get_ticks_usec()-first)/1000.)
	print("Warm wardrobe 64 poses median ",median(turns)," metrics ",Rig.part_cache_metrics())
	# Isolated reproducible growth workload. It exercises only the same
	# native paired part page packer, with a large number of cold frames.
	var a:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
	var b:=a.duplicate()
	a.fill_rect(Rect2i(12,21,65,57),Color.RED);b.fill_rect(Rect2i(12,21,65,57),Color.GREEN)
	var pages:Array[float]=[]
	for repeat in 5:
		var t:=Time.get_ticks_usec()
		var p:=Rig.Parts.new()
		for i in 350:p.add(Vector3i(i,0,0),a,b)
		pages.append((Time.get_ticks_usec()-t)/1000.)
	print("Cold 350-frame page packing median ms ",median(pages)," samples ",pages)
	quit()
