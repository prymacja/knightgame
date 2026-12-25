extends SceneTree
# Imported production assets, metadata and real arena painting resource path.
const KINDS=["giant_snake","two_legged_snake","winged_snake"]
const SPANS={"Idle":Vector2i(0,8),"Walk":Vector2i(8,12),"Strike":Vector2i(20,16),"Recoil":Vector2i(36,6),"Fall":Vector2i(42,8)}
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func frame(pixels:Image,cells:Array,clip:String,pose:int,heading:int)->Image:
	return pixels.get_region(cells[(SPANS[clip].x+pose)*8+heading])
func native_bounds(pixels:Image,cells:Array,anchors:PackedVector2Array,clip:String,pose:int,heading:int)->Rect2:
	var i:int=(SPANS[clip].x+pose)*8+heading
	var q:=pixels.get_region(cells[i]).get_used_rect()
	return Rect2(Vector2(q.position)-anchors[i],Vector2(q.size))
# Wing tips can extend forward of the raised head. Measure the actual
# registered eye/socket material instead of a whole-sprite wing extent.
func head_tag_x(palette:Image,cells:Array,anchors:PackedVector2Array,clip:String,pose:int,heading:int)->float:
	var i:int=(SPANS[clip].x+pose)*8+heading
	var q:=palette.get_region(cells[i])
	var x_max:float=-INF
	for y in q.get_height():
		for x in q.get_width():
			var p:=q.get_pixel(x,y)
			if p.a>.5 and roundi(p.r*255.)==2:x_max=maxf(x_max,float(x)-anchors[i].x)
	return x_max
func membrane_count(palette:Image,cells:Array,clip:String,pose:int,heading:int)->int:
	var q:=frame(palette,cells,clip,pose,heading)
	var total:=0
	for y in q.get_height():
		for x in q.get_width():
			var p:=q.get_pixel(x,y)
			if p.a>.5 and roundi(p.r*255.)==5:total+=1
	return total
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("dungeon")
	await process_frame
	var game=flow.active
	game.set_process(false)
	game.set_physics_process(false)
	for kind:String in KINDS:
		var stem:="res://art/%s_turn"%kind
		var sheet:Dictionary=game.painting._creature_sheet(kind)
		check(not sheet.is_empty(),"Actual arena painting loader recognizes "+kind)
		if sheet.is_empty():continue
		var texture:Texture2D=sheet.texture
		var spec:Texture2D=sheet.spec
		var palette_tex:Texture2D=load(stem+"_palette.png")
		var atlas:Resource=sheet.atlas
		var cells:Array=atlas.get_meta("cells")
		var anchors:PackedVector2Array=atlas.get_meta("anchors")
		check(atlas.get_meta("clips")==SPANS and atlas.get_meta("directions")==8 and cells.size()==400 and anchors.size()==400,"Exact eight-heading complete clip metadata "+kind)
		var ink:=texture.get_image()
		var material:=spec.get_image()
		var palette:=palette_tex.get_image()
		for q:Image in [ink,material,palette]:
			if q.is_compressed():q.decompress()
			q.convert(Image.FORMAT_RGBA8)
		check(ink.get_size()==material.get_size() and ink.get_size()==palette.get_size() and ink.get_width()==768 and ink.get_height()<1300,"Trimmed native planes match, not padded 5M-texel atlas "+kind)
		var data:PackedByteArray=ink.get_data()
		var surf:PackedByteArray=material.get_data()
		var tag:PackedByteArray=palette.get_data()
		var matched:=true
		var categories:Dictionary={}
		var normal_ramp:Dictionary={}
		for i in range(3,data.size(),4):
			if data[i]!=surf[i] or data[i]!=tag[i]:
				matched=false
				break
			if data[i]>0:
				if not tag[i-3] in [1,2,3,4,5]:matched=false
				categories[tag[i-3]]=true
				normal_ramp[surf[i-3]]=true
		check(matched and normal_ramp.size()>12,"All imported native pigment, surface and categorical alpha registered "+kind)
		check(categories.has(1) and categories.has(2) and categories.has(3) and categories.has(4) and categories.has(5)==(kind=="winged_snake"),"Actual visible material categories "+kind)
		var padding:=true
		for i in cells.size():
			var cell:Rect2i=cells[i]
			var q:Rect2i=ink.get_region(cell).get_used_rect()
			if q.position!=Vector2i(2,2) or q.end!=cell.size-Vector2i(2,2) or not anchors[i].is_finite():
				padding=false
				break
		check(padding,"Every cell has exact native two-texel trim padding and finite registered ground pivot "+kind)
		for heading in range(8):
			check(frame(ink,cells,"Idle",0,heading).get_data()!=frame(ink,cells,"Walk",3,heading).get_data(),"Locomotion distinct "+kind+"/"+str(heading))
			check(frame(ink,cells,"Strike",5,heading).get_data()!=frame(ink,cells,"Strike",8,heading).get_data(),"Raised preparation distinct from actual bite "+kind+"/"+str(heading))
			check(frame(ink,cells,"Idle",0,heading).get_data()!=frame(ink,cells,"Fall",7,heading).get_data(),"Grounded fall distinct "+kind+"/"+str(heading))
		var low:=native_bounds(ink,cells,anchors,"Idle",0,0)
		var high:=native_bounds(ink,cells,anchors,"Strike",5,0)
		# Original east-facing idle tail occupied only 18 posterior cells;
		# revised mesh reaches >=32 without moving the head or ground pivot.
		var west:=native_bounds(ink,cells,anchors,"Idle",0,4)
		var south:=native_bounds(ink,cells,anchors,"Idle",0,2)
		var north:=native_bounds(ink,cells,anchors,"Idle",0,6)
		check(low.position.x<=-32. and west.end.x>=32. and south.position.y<=-32. and north.end.y>=32.,"Lengthened true posterior in all four axial views "+kind)
		check(absf(low.end.x-(29. if kind=="two_legged_snake" else 28.))<=1. and high.position.x<=-32. and absf(head_tag_x(palette,cells,anchors,"Idle",0,0)-23.)<=1.,"Unchanged head reach and stable posterior through raised attack "+kind)
		var wind_head:=head_tag_x(palette,cells,anchors,"Strike",5,0)
		var bite_head:=head_tag_x(palette,cells,anchors,"Strike",8,0)
		check(high.position.y<low.position.y-10. and is_finite(wind_head) and bite_head>wind_head+4.,"Side-facing preparation truly raises, actual head extends from windup "+kind)
		if kind=="winged_snake":
			var folded:=native_bounds(ink,cells,anchors,"Idle",0,2)
			var spread:=native_bounds(ink,cells,anchors,"Strike",5,2)
			check(spread.size.x>folded.size.x+10.,"South-facing actual wing flare expands folded silhouette")
			var front:=membrane_count(palette,cells,"Strike",5,2)
			var back:=membrane_count(palette,cells,"Strike",5,6)
			var east:=membrane_count(palette,cells,"Strike",5,0)
			var west_count:=membrane_count(palette,cells,"Strike",5,4)
			check(front>east and front>west_count and back>east and back>west_count,"True frontal/back wing membrane area exceeds its foreshortened profile")
			for heading in range(8):
				var exposed:=0
				for pose in SPANS["Idle"].y:exposed+=membrane_count(palette,cells,"Idle",pose,heading)
				for pose in SPANS["Walk"].y:exposed+=membrane_count(palette,cells,"Walk",pose,heading)
				exposed+=membrane_count(palette,cells,"Strike",0,heading)+membrane_count(palette,cells,"Strike",15,heading)
				check(exposed==0 and membrane_count(palette,cells,"Strike",5,heading)>40,"Folded membrane completely tucked in motion; open wing visibly flares /"+str(heading))
		check(game.painting.masks.has(texture),"Arena painting prewarms baked contact mask "+kind)
		var expected:=BitMap.new()
		expected.create_from_image_alpha(ink,.13)
		var baked:BitMap=game.painting.masks.get(texture)
		check(baked!=null and baked.get_size()==expected.get_size() and baked.convert_to_image().get_data()==expected.convert_to_image().get_data(),"Exact native contact mask "+kind)
	print("Snake art audit: ",checks," checks, ",failures," failures")
	quit(failures)
