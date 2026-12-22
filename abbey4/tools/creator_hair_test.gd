extends SceneTree

const Creator=preload("res://character_creator.gd")
var failures:=0

func check(condition:bool,description:String)->void:
	print("PASS " if condition else "FAIL ",description)
	if not condition: failures+=1

func _initialize()->void:
	call_deferred("run")

func run()->void:
	# Exercise the real Creator menu, including reopening an old shaved save.
	var creator=Creator.new()
	creator.profile={"name":"John","cognomen":"The Brave","appearance":{"skinTone":"medium","hairstyle":"shaved","hairColor":"brown","beard":"none"}}
	root.add_child(creator)
	await process_frame
	var hairstyle:OptionButton=creator._choices.hairstyle
	var labels:=[]
	for i in hairstyle.item_count: labels.append(hairstyle.get_item_text(i))
	check(labels==["Short","Long","Bald","Tonsure"],"Creator menu omits Shaved and keeps all four other choices")
	check(creator._appearance().hairstyle=="bald","Reopening legacy Shaved presents the hairless Bald equivalent")
	var look:Dictionary={}
	Creator.apply_features(look,{"skinTone":"medium","hairstyle":"shaved","hairColor":"brown","beard":"none"})
	check(look.hair==false,"Legacy Shaved save remains hairless in the game")
	seed(20261222)
	var seen:Dictionary={}
	for i in 64:
		creator._roll_appearance()
		seen[creator._appearance().hairstyle]=true
	check(seen.size()==4 and not seen.has("shaved"),"Appearance randomization only rolls the four available hairstyles")
	hairstyle.select(1)
	creator._refresh_appearance()
	check(creator._appearance().hairstyle=="long","Selecting Long updates the actual Creator state")
	creator.character_confirmed.connect(func(profile:Dictionary):
		check(profile.appearance.hairstyle=="long","Creator confirmation saves the existing Long identifier")
	)
	creator._submit()
	var valid_plate:=Creator.LONG_HAIR.size()==32
	for line:String in Creator.LONG_HAIR:
		valid_plate=valid_plate and line.length()==26
	check(valid_plate,"Long-hair plate remains on the existing portrait pixel grid")
	var unmasked_face:=true
	for skin in Creator.CHOICES.skinTone:
		for hair in Creator.CHOICES.hairColor:
			for beard in Creator.CHOICES.beard:
				var selected:Dictionary={"skinTone":skin,"hairstyle":"long","hairColor":hair,"beard":beard}
				var bald:Dictionary=selected.duplicate();bald.hairstyle="bald"
				for y in range(10,18):
					for x in range(-7,7) if y<15 else range(-5,5):
						unmasked_face=unmasked_face and Creator.portrait_pigment(selected,x,y)==Creator.portrait_pigment(bald,x,y)
	check(unmasked_face,"All 54 long-hair skin/color/beard combinations preserve eyes and central cheeks")
	var no_extra_row:=true
	for style in ["short","bald","shaved","tonsure"]:
		for x in range(-13,13):
			no_extra_row=no_extra_row and Creator.portrait_pigment({"skinTone":"medium","hairstyle":style,"hairColor":"brown","beard":"full"},x,31).a==0.
	check(no_extra_row,"Only Long can use the added hair-tip row; other portraits retain old bounds")
	# Save a native preview from the exact per-pixel rendering function used by
	# _draw_portrait; no hardware screenshot is implied by this raster.
	var sheet:=Image.create(26*6,32*2,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("100f0e"))
	for i in Creator.CHOICES.hairColor.size():
		for j in 2:
			var selected:Dictionary={"skinTone":"medium","hairstyle":"long","hairColor":Creator.CHOICES.hairColor[i],"beard":"full" if j else "none"}
			for y in 32:
				for x in range(-13,13):
					var ink:=Creator.portrait_pigment(selected,x,y)
					if ink.a>0.:sheet.set_pixel(i*26+x+13,j*32+y,ink)
	sheet.resize(sheet.get_width()*6,sheet.get_height()*6,Image.INTERPOLATE_NEAREST)
	check(sheet.save_png(OS.get_temp_dir().path_join("creator-long-hair.png"))==OK,"Export native six-pixel-grid Long portrait swatches")
	creator.queue_free()
	await process_frame
	quit(failures)
