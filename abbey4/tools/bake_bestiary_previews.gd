extends SceneTree
# Compact Idle-only sprite banks for the visual enemy spawner. Source
# cells are never scaled; cropped transparent margins preserve pivot.
const Kind=preload("res://enemy_kind.gd")
func _initialize()->void:
	var failures:=0
	var count:=0
	var args:=OS.get_cmdline_user_args()
	var ids: Array = ["boar"] if "--boar-only" in args else Kind.NEW_IDS
	if "--basilisk-only" in args:ids=["basilisk"]
	if "--killer-hare-only" in args:ids=["killer_hare"]
	if "--tranes-only" in args:ids=["tranes"]
	if "--passive-only" in args:ids=Kind.WILDLIFE_IDS
	if "--crow-only" in args:ids=["crow"]
	if "--rats-only" in args:ids=Kind.NEW_IDS.filter(func(id):return Kind.family(id)=="giant_rat")
	for id:String in ids:
		if not Kind.atlas_available(id):
			push_error("Missing native atlas: "+id)
			failures+=1
			continue
		var path:="res://art/%s_turn"%id
		var native:Resource=load(path+".tres")
		var tex:Texture2D=load(path+".png")
		var source:=tex.get_image()
		if source.is_compressed():source.decompress()
		source.convert(Image.FORMAT_RGBA8)
		var frames:Vector2i=native.get_meta("clips")["Idle"]
		var dirs:int=native.get_meta("directions",8)
		var cells:Array=native.get_meta("cells")
		var anchors:PackedVector2Array=native.get_meta("anchors")
		var crops:Array[Rect2i]=[]
		var indices:=PackedInt32Array()
		var crop_index:Dictionary={}
		var offsets:=PackedVector2Array()
		var cell_size:=Vector2i.ONE
		for f in frames.y:
			for h in dirs:
				var index:=(frames.x+f)*dirs+h
				var src:Rect2i=cells[index]
				var crop:=source.get_region(src).get_used_rect()
				if not crop.has_area():
					push_error("Empty Idle pose "+id+" "+str(index))
					failures+=1
					crop=Rect2i(Vector2i.ZERO,Vector2i.ONE)
				var absolute:=Rect2i(src.position+crop.position,crop.size)
				if not crop_index.has(absolute):
					crop_index[absolute]=crops.size()
					crops.append(absolute)
				indices.append(int(crop_index[absolute]))
				offsets.append(anchors[index]-Vector2(crop.position))
				cell_size=cell_size.max(crop.size)
		# The swarm intentionally shares the same actual cloud frame among
		# all headings. Deduplicate identical native source rectangles.
		var columns:=mini(dirs,crops.size())
		var ink:=Image.create_empty(cell_size.x*columns,cell_size.y*ceili(float(crops.size())/columns),false,Image.FORMAT_RGBA8)
		var unique:Array[Rect2i]=[]
		for i in crops.size():
			var dest:=Vector2i(i%columns,i/columns)*cell_size
			ink.blit_rect(source,crops[i],dest)
			unique.append(Rect2i(dest,crops[i].size))
		var packed:Array[Rect2i]=[]
		for i in indices:packed.append(unique[i])
		var resource:=Resource.new()
		resource.set_meta("texture",ImageTexture.create_from_image(ink))
		resource.set_meta("directions",dirs)
		resource.set_meta("clips",{"Idle":Vector2i(0,frames.y)})
		resource.set_meta("cells",packed)
		resource.set_meta("anchors",offsets)
		var result:=ResourceSaver.save(resource,path+"_preview.res",ResourceSaver.FLAG_COMPRESS)
		if result!=OK:failures+=1;push_error("Unable to bake preview "+id)
		else:count+=1;print("Preview ",id," ",ink.get_size()," ",packed.size()," exact native Idle cells")
	print("Bestiary previews: ",count,"; failures ",failures)
	quit(failures)
