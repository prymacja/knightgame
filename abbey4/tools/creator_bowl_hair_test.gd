extends SceneTree
const Creator=preload("res://character_creator.gd")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok: failures+=1
func _initialize()->void:
	run.call_deferred()
func frame()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
func distance(a:Color,b:Color)->float:
	return absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)+absf(a.a-b.a)
func palette(look:Dictionary,x:int,y:int)->Color:
	return Creator.portrait_pigment(look,x,y)
func run()->void:
	var valid:=Creator.BOWL_HAIR.size()==12
	for line:String in Creator.BOWL_HAIR: valid=valid and line.length()==26
	check(valid,"New haircut plate retains 26-column native portrait sampling")
	var equal_band:=true
	var clear_face:=true
	var crown:=true
	var distinct:=true
	for skin in Creator.CHOICES.skinTone:
		for hair in Creator.CHOICES.hairColor:
			for beard in Creator.CHOICES.beard:
				var bowl:Dictionary={"skinTone":skin,"hairstyle":"short","hairColor":hair,"beard":beard}
				var monk:=bowl.duplicate();monk.hairstyle="tonsure"
				var bald:=bowl.duplicate();bald.hairstyle="bald"
				for y in range(7,32):
					for x in range(-13,13):
						equal_band=equal_band and palette(bowl,x,y)==palette(monk,x,y)
						if y>=12 or (y>=10 and x>=-7 and x<7): clear_face=clear_face and palette(bowl,x,y)==palette(bald,x,y)
				for y in range(2,5):
					for x in range(-4,4):
						crown=crown and distance(palette(monk,x,y),palette(bald,x,y))<distance(palette(bowl,x,y),palette(bald,x,y))
				distinct=distinct and palette(bowl,0,3)!=palette(monk,0,3)
	check(equal_band,"All 54 color/skin/beard combinations preserve identical bowl fringe and side band for Tonsure")
	check(clear_face,"All 54 combinations preserve face, eyes, cheeks, ears and beard below the cut")
	check(crown,"All 54 combinations expose skin-colored contiguous top crown instead of hair")
	check(distinct,"Every palette distinguishes bowl and shaved crown")
	var creator=Creator.new()
	creator.expedition_setup=true
	creator.profile={"name":"John","cognomen":"The Brave","appearance":{"skinTone":"lightest","hairstyle":"short","hairColor":"brown","beard":"none"}}
	root.add_child(creator)
	await frame()
	for pair in [[0,"short"],[3,"tonsure"]]:
		creator._choices.hairstyle.select(pair[0])
		creator._refresh_appearance()
		await frame()
		check(creator._appearance().hairstyle==pair[1],"Actual Creator selects "+pair[1])
		if DisplayServer.get_name()!="headless":
			var im:=root.get_texture().get_image()
			var full:=OS.get_temp_dir().path_join("creator-"+pair[1]+"-actual.png")
			check(im.save_png(full)==OK,"Actual full Creator view "+pair[1])
			var crop:=im.get_region(Rect2i(Vector2i(creator._portrait.get_global_rect().position),Vector2i(creator._portrait.size)))
			crop.save_png(OS.get_temp_dir().path_join("creator-"+pair[1]+"-portrait.png"))
	var sheet:=Image.create_empty(26*6,32*2,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("100f0e"))
	for i in Creator.CHOICES.hairColor.size():
		for j in 2:
			var look:Dictionary={"skinTone":"medium","hairstyle":"short" if j==0 else "tonsure","hairColor":Creator.CHOICES.hairColor[i],"beard":"none"}
			for y in 32:
				for x in range(-13,13):
					var col:=palette(look,x,y)
					if col.a>0.:sheet.set_pixel(i*26+x+13,j*32+y,col)
	sheet.resize(sheet.get_width()*6,sheet.get_height()*6,Image.INTERPOLATE_NEAREST)
	check(sheet.save_png(OS.get_temp_dir().path_join("creator-bowl-tonsure-native.png"))==OK,"Renderer-derived same-grid swatches")
	print("Creator bowl hair audit: ",checks," checks; ",failures," failures")
	quit(failures)
