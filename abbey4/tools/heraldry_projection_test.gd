extends SceneTree
# Regression: a Latin cross must not acquire a second detached crossbar
# when its miniature shield is turned/foreshortened.
const Arms=preload("res://heraldry.gd")
const Rig=preload("res://wardrobe.gd")
const Studio=preload("res://heraldry_studio.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	if not ok:
		failures+=1
		push_error(message)
func is_red(c:Color)->bool:
	return c.a>.5 and c.r>.14 and c.r>c.g*1.35 and c.r>c.b*1.35

# Any vertical line through a simple Latin cross intersects at most one
# uninterrupted red interval. A split/replayed crossbar makes a second.
func red_gaps(image:Image)->int:
	var gaps:=0
	for x in image.get_width():
		var seen:=false
		var ended:=false
		for y in image.get_height():
			var red:=is_red(image.get_pixel(x,y))
			if red:
				if ended:
					gaps+=1
					ended=false
				seen=true
			elif seen: ended=true
	return gaps

func red_pixels(image:Image)->int:
	var count:=0
	for y in image.get_height():
		for x in image.get_width():
			if is_red(image.get_pixel(x,y)): count+=1
	return count

func stamp_image(rig)->Image:
	var art:=Image.create_empty(288,324,false,Image.FORMAT_RGBA8)
	for at in rig.stamps:
		var pixels:PackedColorArray=rig.stamps[at]
		check(pixels[0]==pixels[1] and pixels[0]==pixels[2] and pixels[0]==pixels[3],"Crest must not subdivide a native texel")
		for i in 4:
			art.set_pixelv(at*2+Vector2i(i%2,i/2),pixels[i])
	if rig.mirror: art.flip_x()
	return art

func painted_part(rig)->Image:
	var art:Image=rig.sheet.duplicate()
	art.resize(288,324,Image.INTERPOLATE_NEAREST)
	if rig.mirror: art.flip_x()
	var detail:=stamp_image(rig)
	var used:=detail.get_used_rect()
	if used.has_area(): art.blit_rect_mask(detail,detail,used,used.position)
	return art

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var data:=Studio.render_arms({"version":2,"name":"Regression: red Latin cross","pattern":"perpale","charge":"latin-cross",
		"colors":{"field":"#e9e9e5","pattern":"#101010","charge":"#bb202d","outline":"#251f1b","third":"#28642f"}})
	var id:=Arms.register(data)
	check(id!="","Could not render the reported crest")
	var original:Image=Arms.design(id).shield
	check(red_gaps(original)==0,"The small source shield already has separated red rows")
	var sheet:=Image.create_empty(6*36,2*44,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("191711"))
	var column:=0
	var tested:=0
	for mirrored in [false,true]:
		for heading in [0,1,2,3,4,5,6,7]:
			var rig:=Rig.new()
			rig.look.crest=id
			rig.look.surcoat=true
			rig.look.right_arm="shield" if mirrored else "sword"
			rig.look.left_arm="sword" if mirrored else "shield"
			rig.j={"clip":"Guard","fore":Vector2.from_angle(heading*PI/4.),"right":Vector2.from_angle(heading*PI/4.+PI/2.)}
			rig.mirror=mirrored
			rig.stamps={}
			rig.sheet.fill(Color.TRANSPARENT)
			rig.surface.fill(Color.TRANSPARENT)
			rig.j.guard=true # Check the real chest-height blocking face.
			rig.paint_shield(Vector2.ZERO,"shield",false)
			var art:=stamp_image(rig)
			if rig.j.fore.y>=-.3:
				check(red_pixels(art)>0,"Cross disappeared heading %d mirror %s"%[heading,mirrored])
				check(red_gaps(art)==0,"Detached shield crossbar heading %d mirror %s"%[heading,mirrored])
				if column<6:
					var shown:=painted_part(rig)
					var crop:=shown.get_used_rect()
					sheet.blend_rect(shown,crop,Vector2i(column*36+(36-crop.size.x)/2,(44-crop.size.y)/2))
					column+=1
			else:
				check(red_pixels(art)==0,"Front crest painted on back of shield")
			# Test actual assembled, cached rig poses with arms and overlays.
			var actor:=Rig.new()
			actor.look.surcoat=true
			actor.look.crest=id
			actor.look.right_arm="shield" if mirrored else "sword"
			actor.look.left_arm="sword" if mirrored else "shield"
			for clip in ["Idle","Walk","Guard","Across","Jump"]:
				actor.render(clip,mini(2,actor.CLIPS[clip]-1),heading)
				check(actor.pixels.get_used_rect().has_area(),"Missing assembled pose")
				tested+=1
			# Direct chest render without occluding armor/arms: any disconnected
			# secondary crossbar must not be introduced by the cloth sampler.
			rig.j.torso=Vector2.ZERO
			rig.fabric=true
			rig.dye=rig.surcoat_dye()
			rig.stamps={}
			rig.sheet.fill(Color.TRANSPARENT)
			rig.surface.fill(Color.TRANSPARENT)
			rig.coat("surcoat")
			var cloth:=stamp_image(rig)
			check(red_gaps(cloth)==0,"Detached cloth crossbar heading %d mirror %s"%[heading,mirrored])
			if not mirrored and heading in [0,1,2,3,4,6]:
				var shown:=painted_part(rig)
				var crop:=shown.get_used_rect()
				var col:int=[0,1,2,3,4,6].find(heading)
				sheet.blend_rect(shown,crop,Vector2i(col*36+(36-crop.size.x)/2,44+(44-crop.size.y)/2))
	sheet.resize(sheet.get_width()*4,sheet.get_height()*4,Image.INTERPOLATE_NEAREST)
	sheet.save_png(OS.get_temp_dir().path_join("heraldry-projection-preview.png"))
	print("Checked ",tested," assembled poses and shield/cloth cross continuity. Failures: ",failures)
	quit(1 if failures else 0)
