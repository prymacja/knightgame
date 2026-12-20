extends SceneTree
const Rig = preload("res://iron_rig.gd")
const CLIPS = Rig.CLIPS
const ANCHOR = Rig.ANCHOR

func _initialize():
	var rig := Rig.new()
	var atlas := Resource.new()
	var clips := {}
	var directions := {}
	var cells: Array[Rect2i] = []
	var anchors := PackedVector2Array()
	# Crop each rig.pose and pack the three layers at matching coordinates.
	var pages := [Image.create_empty(2048,5120,false,Image.FORMAT_RGBA8),Image.create_empty(2048,5120,false,Image.FORMAT_RGBA8),Image.create_empty(2048,5120,false,Image.FORMAT_RGBA8)]
	rig.sheet=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
	rig.surface=rig.sheet.duplicate()
	rig.spark=rig.sheet.duplicate()
	var cursor := Vector2i(1,1)
	var bottom := 1
	rig.origin = ANCHOR
	for clip in CLIPS:
		var sides := 8
		directions[clip]=sides
		clips[clip]=Vector2i(cells.size(),CLIPS[clip])
		for f in CLIPS[clip]:
			for side in sides:
				for layer in [rig.sheet,rig.surface,rig.spark]:
					layer.fill(Color.TRANSPARENT)
				rig.pose(clip,f,side*16/sides)
				var crop := rig.sheet.get_used_rect()
				if rig.spark.get_used_rect().has_area():
					crop=crop.merge(rig.spark.get_used_rect())
				if not Rect2i(1,1,142,160).encloses(crop):
					push_error("Clipped %s %d side %d %s"%[clip,f,side,crop])
					quit(1)
					return
				if cursor.x+crop.size.x+1>2048:
					cursor=Vector2i(1,bottom+1)
				cells.append(Rect2i(cursor,crop.size))
				anchors.append(ANCHOR-crop.position)
				for k in 3:
					pages[k].blit_rect([rig.sheet,rig.surface,rig.spark][k],crop,cursor)
				cursor.x+=crop.size.x+2
				bottom=maxi(bottom,cursor.y+crop.size.y+1)
	atlas.set_meta("directions",directions)
	atlas.set_meta("cells",cells)
	atlas.set_meta("anchors",anchors)
	atlas.set_meta("clips",clips)
	for k in 3:
		pages[k].crop(2048,bottom)
		var path: String = "res://art/iron"+["","_spec","_trails"][k]+".png"
		if pages[k].save_png(path)!=OK:
			quit(1)
			return
	print(cells.size()," poses, height ",bottom)
	quit(ResourceSaver.save(atlas,"res://art/iron.tres"))
