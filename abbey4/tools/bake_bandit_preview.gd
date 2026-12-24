extends SceneTree

# The spawner thumbnail is derived from the exact game rig; no separate art.
# Runtime actors assemble their live loadout using these same modular pieces.
const Bandits=preload("res://bandit_enemy.gd")
const Rig=preload("res://expedition/follower_visual_rig.gd")
const CELL:=Vector2i(88,72)
const PIVOT:=Vector2i(44,55)
func _initialize()->void:
	var model:=Rig.new()
	var data:=Bandits.roll(1,0)
	for seed_value in range(1,1000):
		data=Bandits.roll(seed_value,0)
		if data.grade==0 and data.weapon=="sword" and data.shield=="" and data.look.right_arm=="sword" and data.look.left_arm=="" and data.look.hood=="hood_down":break
	model.look=data.look.duplicate(true)
	var atlas:=Image.create_empty(CELL.x*8,CELL.y*4,false,Image.FORMAT_RGBA8)
	var material:=Image.create_empty(CELL.x*8,CELL.y*4,false,Image.FORMAT_RGBA8)
	var cells:Array[Rect2i]=[]
	var anchors:=PackedVector2Array()
	var crop:=Rect2i(model.ANCHOR-PIVOT,CELL)
	for frame in 4:
		for heading in 8:
			model.render("Idle",frame,heading,0.,Vector2.from_angle(heading*TAU/8.),1.,false)
			if not crop.encloses(model.pixels.get_used_rect()):
				push_error("Bandit preview crop clips authored pixels %s vs %s: %s %s"%[str(model.pixels.get_used_rect()),str(crop),frame,heading])
				quit(1);return
			var dest:=Vector2i(heading*CELL.x,frame*CELL.y)
			atlas.blit_rect(model.pixels,crop,dest)
			material.blit_rect(model.relief,crop,dest)
			cells.append(Rect2i(dest,CELL))
			anchors.append(Vector2(PIVOT))
	var info:=Resource.new()
	info.set_meta("directions",8)
	info.set_meta("clips",{"Idle":Vector2i(0,4)})
	info.set_meta("cells",cells)
	info.set_meta("anchors",anchors)
	var ink:=ImageTexture.create_from_image(atlas)
	var response:=ImageTexture.create_from_image(material)
	var ok:=ResourceSaver.save(ink,"res://art/bandit_idle_preview.res")==OK and ResourceSaver.save(response,"res://art/bandit_idle_preview_spec.res")==OK and ResourceSaver.save(info,"res://art/bandit_idle_preview.tres")==OK
	print("Bandit native preview: 32 frames; crop ",crop,"; save ",ok)
	quit(0 if ok else 1)