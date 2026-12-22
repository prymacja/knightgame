extends SceneTree

func _initialize() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var menu=current_scene.tuning
	menu.show_teleports(true)
	menu.open_navigation()
	menu.open_studio()
	await process_frame
	var editor=menu.studio
	editor.playing=false
	for i in 6: await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-studio.png"))
	var rig=editor.model
	var sheet:=Image.create_empty(8*72,9*68,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("252622"))
	for row in 9:
		rig.look.chest=["","", "", "gambeson","mail","chestplate","chestplate","chestplate","chestplate"][row]
		rig.look.head=["","","cap","coif","nasal","","helmet","helmet",""][row]
		rig.look.tunic=row>=2 and row<5
		rig.look.surcoat=row==7
		rig.look.skin=row%3
		rig.look.hair=row>1
		rig.look.beard=row>1
		rig.look.right_arm=["","","torch","mace","shield","mace","sword","sword","lantern"][row]
		rig.look.left_arm=["","","lantern","wooden_shield","sword","","shield","buckler","torch"][row]
		for side in 8:
			rig.render("Walk",2,side)
			sheet.blit_rect_mask(rig.pixels,rig.pixels,Rect2i(36,38,72,68),Vector2i(side*72,row*68))
	sheet.resize(sheet.get_width()*2,sheet.get_height()*2,Image.INTERPOLATE_NEAREST)
	sheet.save_png(OS.get_temp_dir().path_join("knight-gear.png"))
	if not check_anatomy(rig):
		quit(1)
		return
	for clip in rig.CLIPS:
		for side in 8:
			for frame in rig.CLIPS[clip]:
				rig.render(clip,frame,side)
				if not Rect2i(1,1,142,160).encloses(rig.pixels.get_used_rect()):
					push_error("Clipped pose")
					quit(1)
					return
	if not check_layers(rig):
		quit(1)
		return
	menu.escape()
	print("PASS wardrobe")
	quit()

# Compare actual composed pixels with the opaque cells of the bucket helm.
# A test of bounds alone misses hands painted in front of the head.
func head_clear(rig) -> bool:
	var layer=rig.sheets["bucket@ffffffff"]
	var entry: Array=layer.frames[rig.key]
	var box: Rect2i=entry[0]
	for y in box.size.y:
		for x in box.size.x:
			var offset:=Vector2i(x,y)
			var expected: Color=layer.ink.get_pixelv(box.position+offset)
			if expected.a==0.: continue
			var at: Vector2i=entry[1]+offset
			if rig.mirror: at.x=rig.pixels.get_width()-1-at.x
			if rig.pixels.get_pixelv(at)!=expected: return false
	return true

func check_layers(rig) -> bool:
	var rows := [
		["","","","Guard"],["sword","","","Guard"],["torch","shield","helmet","Guard"],
		["lantern","torch","helmet","Walk"],["shield","sword","helmet","Across"],
		["torch","","helmet","Jab"],["","torch","helmet","Across"],
		["sword","wooden_shield","coif","Idle"],["mace","buckler","nasal","Walk"]]
	var grid:=Image.create_empty(8*96,rows.size()*76,false,Image.FORMAT_RGBA8)
	grid.fill(Color("242321"))
	var tested:=0
	for i in rows.size():
		var row:Array=rows[i]
		rig.look=rig.DEFAULT.duplicate()
		rig.look.merge({"right_arm":row[0],"left_arm":row[1],"head":row[2],"chest":"mail"},true)
		for side in 8:
			for frame in rig.CLIPS[row[3]]:
				rig.render(row[3],frame,side)
				tested+=1
				if row[2]=="helmet" and not head_clear(rig):
					push_error("Helmet overdraw %s %d %d" % [row,side,frame])
					return false
				if frame==mini(6,rig.CLIPS[row[3]]-1):
					grid.blit_rect_mask(rig.pixels,rig.pixels,Rect2i(24,30,96,76),Vector2i(side*96,i*76))
	grid.resize(grid.get_width()*2,grid.get_height()*2,Image.INTERPOLATE_NEAREST)
	grid.save_png(OS.get_temp_dir().path_join("knight-layers.png"))
	# Opaque outer cloth must be independent of hidden torso materials.
	rig.look=rig.DEFAULT.duplicate()
	rig.look.surcoat=true
	rig.look.tunic=true
	for side in 8:
		for clip in ["Idle","Walk","Guard","Jump","Jab","Rise"]:
			rig.look.chest=""
			rig.render(clip,2 if clip!="Jump" else 0,side)
			var reference: PackedByteArray=rig.pixels.get_data()
			var relief: PackedByteArray=rig.relief.get_data()
			for inner in ["mail","gambeson"]:
				rig.look.chest=inner
				rig.render(clip,2 if clip!="Jump" else 0,side)
				if reference!=rig.pixels.get_data() or relief!=rig.relief.get_data():
					push_error("Underlayer leak "+inner)
					return false
	for left in [true,false]:
		rig.look=rig.DEFAULT.duplicate()
		var hand: String="left_arm" if left else "right_arm"
		if not left: rig.look.left_arm="sword"
		for clip in ["Walk","Guard","Across"]:
			for heading in [0,4]:
				rig.look[hand]="shield"
				rig.render(clip,3,heading)
				var front: PackedByteArray=rig.pixels.get_data()
				rig.look[hand]="wooden_shield"
				rig.render(clip,3,heading)
				# A carried right-hand west shield now exposes the
				# lining; wood and steel should look different there.
				# Guarding and every other side view still show the face.
				var expect_back:bool=not left and heading==4 and clip!="Guard"
				var same:bool=rig.pixels.get_data()==front
				if same==expect_back:
					push_error("Wrong side-facing shield surface")
					return false
	print("PASS ",tested," pose checks and opaque surcoat comparisons")
	return true

func check_anatomy(rig) -> bool:
	var poses:=Image.create_empty(8*46,5*56,false,Image.FORMAT_RGBA8)
	poses.fill(Color("292724"))
	for row in 5:
		rig.look=rig.DEFAULT.duplicate()
		rig.look.merge({"head":["","","cap","nasal",""][row],"chest":"","tunic":row==4,
			"surcoat":row==4,"right_arm":"torch" if row in [1,4] else "","left_arm":"",
			"hair_color":Color("bd8852"),"cloth":Color("aa70ba"),"crest":"keep"},true)
		for side in 8:
			for frame in 8:
				rig.render("Walk",frame,side)
				if row in [2,3]:
					var lower: int=rig.ANCHOR.y+roundi(rig.j.neck.y)
					var cap: Image=rig.pixels.get_region(Rect2i(0,0,144,lower))
					rig.look.hair=false
					rig.render("Walk",frame,side)
					if cap.get_data()!=rig.pixels.get_region(Rect2i(0,0,144,lower)).get_data():
						push_error("Hair crosses headgear band")
						return false
					rig.look.hair=true
					rig.render("Walk",frame,side)
				if row<4:
					for signum in [-1,1]:
						var joint: Vector2=rig.j.hip+rig.j.right*signum*2.2
						for i in 12:
							var point: Vector2=rig.j.torso.lerp(rig.j.hip,minf(1.,i/9.))
							if i>9: point=rig.j.hip.lerp(joint,(i-9)/2.)
							if i<10:
								for dx in [-2,2]:
									if rig.pixels.get_pixelv(rig.ANCHOR+Vector2i(point.round())+Vector2i(dx,0)).a<.9:
										push_error("Missing torso width")
										return false
							if rig.pixels.get_pixelv(rig.ANCHOR+Vector2i(point.round())).a<.9:
								push_error("Missing hip connection")
								return false
				if frame==5:
					poses.blit_rect_mask(rig.pixels,rig.pixels,Rect2i(49,42,46,56),Vector2i(side*46,row*56))
	poses.resize(1472,1120,Image.INTERPOLATE_NEAREST)
	poses.save_png(OS.get_temp_dir().path_join("knight-anatomy.png"))
	print("PASS hip connections in all walking directions")
	return true
