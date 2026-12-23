extends SceneTree
const Hair=preload("res://long_hair_art.gd")
const Female=preload("res://female_studio_rig.gd")
const Elderly=preload("res://elderly_studio_rig.gd")
const Male=preload("res://wardrobe.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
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
func capture(name:String)->void:
	await frame()
	if DisplayServer.get_name()!="headless":
		check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))==OK,"Actual renderer "+name)
func is_hair(c:Color)->bool:
	return c.a>.99 and absf(c.r-Hair.MATERIAL.r)<.006 and absf(c.g-Hair.MATERIAL.g)<.006 and c.b<.006
func material_matches(a:Color,b:Color)->bool:
	return a.a>.99 and absf(a.r-b.r)<.006 and absf(a.g-b.g)<.006 and absf(a.b-b.b)<.006
func run()->void:
	check(Hair.SWATCHES==["211d1a","664332","a18255","aaa59a","db7034","85878a"] and Male.BASIC_SWATCHES.hair_color==["211d1a","664332","a18255","aaa59a","85878a"] and Elderly.HAIR_SWATCHES==Hair.SWATCHES,"Neutral gray appended without changing existing hair dyes")
	check(Creator.HAIR.gray==Color("888782") and Creator.HAIR.white==Color("c0bdb0"),"Creator retains original gray/white without duplicate dyes")
	var look:Dictionary={}
	Creator.apply_features(look,{"skinTone":"medium","hairstyle":"short","hairColor":"gray","beard":"full"})
	check(look.hair_color==Creator.HAIR.gray and look.beard_color==Creator.HAIR.gray,"Existing Creator Gray carries into real game hair and beard")
	var expected: Array=["Short","Medium","Long","Short Braided","Medium Braided","Long Braided"]
	var old_names:=Elderly.hairstyles().values()
	check(Hair.STYLES.values()==expected and old_names.slice(0,4)==Elderly.MALE_HAIRSTYLES.values() and old_names.slice(4)==expected.map(func(label):return label+" (F)"),"Six renamed female choices retain IDs and elderly F suffix without changing male hair labels")
	var female:=Female.new()
	var old:=Elderly.new()
	for tuple in [[female,false],[old,true]]:
		var rig=tuple[0]
		var elderly:bool=tuple[1]
		var anchor:Vector2i=Elderly.ANCHOR if elderly else Female.ANCHOR
		var material_ok:=true
		var worst_overlap:=1.
		var worst_shift:=100.
		var chest_visible:=true
		var chest_overlap:=1.
		var rear_hidden:=true
		var cane_intact:=true
		var per_style:Dictionary={}
		var count:=0
		rig.look.hair_color=Color(Hair.GREY)
		for style in Hair.STYLES.keys():
			for h in range(8):
				for phase in [0,2,4,6]:
					if elderly: rig.look.hairstyle="bald"
					else: rig.look.hair=false
					rig.render("Walk",phase,h)
					var bare:Image=rig.pixels.duplicate()
					var bare_mat:Image=rig.relief.duplicate()
					rig.look.hairstyle=style
					if not elderly: rig.look.hair=true
					rig.render("Walk",phase,h)
					var box:Rect2i=rig.pixels.get_used_rect()
					var n:Vector2=rig.joints.head+Vector2.DOWN if elderly else rig.j.neck+Vector2.DOWN*1.25
					var shoulder_y:float=n.y+4 if elderly else float(rig.j.torso.y)-1.
					var overlap:=0
					var drape:=0
					var lateral:=0.
					var front_count:=0
					var front_overlap:=0
					for y in range(box.position.y,box.end.y):
						for x in range(box.position.x,box.end.x):
							var p:=Vector2i(x,y)
							var c:Color=rig.pixels.get_pixelv(p)
							var m:Color=rig.relief.get_pixelv(p)
							material_ok=material_ok and c.a==m.a
							if elderly and material_matches(bare_mat.get_pixelv(p),Elderly.CANE_MAT):
								cane_intact=cane_intact and c==bare.get_pixelv(p) and m==bare_mat.get_pixelv(p)
							if elderly and y>=anchor.y+roundi(shoulder_y) and is_hair(m):
								front_count+=1
								front_overlap+=int(bare.get_pixelv(p).a>.99)
							if h in [5,7] and y>=anchor.y+roundi(shoulder_y) and is_hair(m):
								drape+=1
								overlap+=int(bare.get_pixelv(p).a>.99)
								lateral+=(float(x)-anchor.x-n.x)*(1. if h==5 else -1.)
					if elderly:
						per_style[[style,h,phase]]=front_count
						if h==2:
							chest_visible=chest_visible and front_count>2
							if front_count>0: chest_overlap=minf(chest_overlap,float(front_overlap)/front_count)
						if h==6: rear_hidden=rear_hidden and front_overlap==0
					if not elderly and h in [5,7]:
						if drape==0: worst_overlap=0.
						else:
							if float(overlap)/drape<worst_overlap: print("Rear minimum: elderly=",elderly," style=",style," heading=",h," frame=",phase," overlap=",float(overlap)/drape," n=",n)
							worst_overlap=minf(worst_overlap,float(overlap)/drape)
							worst_shift=minf(worst_shift,lateral/drape)
					count+=1
		check(count==192 and material_ok,"All 6 long styles × 8 headings × 4 gait phases retain identical art/material support: "+str(elderly))
		if elderly:
			var reduced:=true
			for style in Hair.STYLES.keys():
				for phase in [0,2,4,6]:
					for h in [5,6,7]:
						if int(per_style[[style,h,phase]])>=int(per_style[[style,2,phase]]): print("Poor occlusion ",style," h=",h," phase=",phase," rear=",per_style[[style,h,phase]]," south=",per_style[[style,2,phase]])
						reduced=reduced and int(per_style[[style,h,phase]])<int(per_style[[style,2,phase]])
			check(chest_visible and chest_overlap>=.5,"Elderly parted locks visible over front chest in all styles (min %.2f coverage)"%chest_overlap)
			check(rear_hidden and reduced,"Elderly rear angles occlude the front locks rather than drawing a full back drape")
			check(cane_intact,"Elderly hair never replaces the visible cane pigment/material")
		else:
			check(worst_overlap>=.65,"Female rear diagonal drape lies against clothed silhouette even at extreme gait (min %.2f)"%worst_overlap)
			check(worst_shift>.10,"Female rear-quarter hair flows shift toward the visible back, not the chest (min %.2f)"%worst_shift)
	var studio:=Studio.new()
	root.add_child(studio)
	await frame()
	for body in ["male","female","elderly"]:
		studio._set_body_type(body)
		studio.playing=false
		var holder:Control=studio.male_figure if body=="male" else studio.female_figure if body=="female" else studio.elderly_figure
		var row:HBoxContainer
		for child in holder.get_children():
			if child is HBoxContainer and child.get_child_count()>2 and child.get_child(0) is Label and child.get_child(0).text=="Hair color": row=child;break
		check(is_instance_valid(row),"Actual "+body+" Studio hair row")
		if not is_instance_valid(row): continue
		var swatch:Button=row.get_child(row.get_child_count()-2)
		var picker:ColorPickerButton=row.get_child(-1)
		swatch.pressed.emit()
		var source=studio.active_preview_model()
		check(source.look.hair_color==Color(Hair.GREY) and picker.color==Color(Hair.GREY),"Actual neutral gray swatch selects the same rig and picker pigment: "+body)
		var hairstyle:OptionButton
		for child in holder.get_children():
			if child is HBoxContainer and child.get_child_count()>=2 and child.get_child(0) is Label and child.get_child(0).text in ["Hair","Hairstyle"] and child.get_child(1) is OptionButton:
				hairstyle=child.get_child(1)
				break
		if is_instance_valid(hairstyle):
			var choice:=1 if body=="male" else Hair.STYLES.keys().find("waist") if body=="female" else Elderly.hairstyles().keys().find("waist_braided")
			hairstyle.select(choice)
			hairstyle.item_selected.emit(choice)
		if body=="male": source.look.head=""
		var directionList: Array=[1,2,5,6,7] if body=="elderly" else [5,7]
		for h in directionList:
			studio.heading=h
			studio.direction.select(h)
			studio.clip="Walk"
			studio.clock=0.
			studio._process(0.)
			await capture("hair-gray-"+body+"-studio-"+str(h))
			var area:=Area.new()
			area.configure_preview(source,body,{})
			root.add_child(area)
			area.set_physics_process(false)
			area.set_process(false)
			area.pose_clip="Walk"
			area.pose_frame=2
			area.facing=Vector2.from_angle(h*TAU/8.)
			area.queue_redraw()
			await frame()
			source.render("Walk",2,h)
			area.preview_model.render("Walk",2,h)
			check(area.preview_model.look==source.look and area.preview_model.pixels.get_data()==source.pixels.get_data(),"Detached Test Area matches exact Studio rig pigment/pose native pixels: "+body+" "+str(h))
			await capture("hair-gray-"+body+"-test-area-"+str(h))
			area.queue_free()
			await frame()
	studio.queue_free()
	await frame()
	var creator:=Creator.new()
	creator.expedition_setup=true
	creator.profile={"name":"John","appearance":{"skinTone":"medium","hairstyle":"short","hairColor":"gray","beard":"full"}}
	root.add_child(creator)
	await frame()
	check(creator._appearance().hairColor=="gray","Actual Creator restores established gray selection")
	await capture("hair-gray-creator")
	print("Rear hair audit: ",checks," checks; ",failures," failures")
	quit(failures)
