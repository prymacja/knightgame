extends SceneTree
const Arms=preload("res://heraldry.gd")
const Rig=preload("res://wardrobe.gd")
const Studio=preload("res://heraldry_studio.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	if not ok:
		failures+=1
		push_error(message)

func project(pattern:String,charge:String="",flip:bool=false)->Dictionary:
	return {"version":2,"name":"Divided test","pattern":pattern,"charge":charge,"flipPattern":flip,
		"colors":{"field":"#334c67","pattern":"#914137","charge":"#d6c6a1","outline":"#251f1b","third":"#52634a"}}

# Inspect the actual cached garment part, before a belt, shield or arm
# naturally occludes pixels. Convert from final screen X to pose space.
func cloth_pixel(rig,x:int,row:int)->Color:
	var id:String="surcoat"+rig.look.crest+str(rig.mirror)+"@"+rig.surcoat_dye().to_html()
	var page=rig.sheets[id]
	var entry:Array=page.frames[rig.key]
	var local_x:=-x if rig.mirror else x
	var at:Vector2i=rig.ANCHOR+Vector2i((rig.j.torso+Vector2(local_x,row-4)).round())
	var p:Vector2i=entry[0].position+at-entry[1]
	if not entry[0].has_point(p): return Color.TRANSPARENT
	return page.ink.get_pixelv(p)

func is_blue(c:Color)->bool: return c.a>.9 and c.b>c.r
func is_red(c:Color)->bool: return c.a>.9 and c.r>c.b

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var vertical:=Studio.render_arms(project("perpale"))
	var mark_payload:=Studio.render_arms(project("perpale","lion-1"))
	var horizontal:=Studio.render_arms(project("perfess"))
	var swapped:=Studio.render_arms(project("perpale","",true))
	var simple:=Studio.render_arms(project("plain","lion-1"))
	var ids:=[Arms.register(vertical),Arms.register(mark_payload),Arms.register(horizontal),Arms.register(swapped),Arms.register(simple)]
	for id in ids: check(id!="","Invalid heraldic profile")
	var data:=Arms.design(ids[1])
	check(data.surcoat_split.axis=="vertical" and data.surcoat_split.breast.get_used_rect().has_area(),"Missing charge-only breast")
	check(data.surcoat_split.breast.get_pixel(0,0).a==0.,"Field pigment leaked into charge overlay")
	check(not Arms.design(ids[4]).has("surcoat_split"),"Solid arms changed")
	# The shield follows the identical original reduction path; the new
	# cloth split is auxiliary data and must not modify the shield map.
	var flat:=Image.new()
	flat.load_png_from_buffer(Marshalls.base64_to_raw(mark_payload.pigment_png))
	for y in 128:
		for x in 128:
			var c:=flat.get_pixel(x,y)
			if c.a>0.: flat.set_pixel(x,y,Arms._subdued(c))
	var expected:=Arms.from_image(flat)
	check(expected.shield.get_data()==data.shield.get_data(),"Shield pixels changed")
	check(expected.cloth.get_data()==data.cloth.get_data(),"Legacy cloth reduction changed")
	check(not Arms.design("cross").has("surcoat_split"),"Built-in arms changed")
	# The same profile ID and split metadata must be restored from an old
	# payload which does not include the optional clean pigment PNG.
	Arms._cache.erase(ids[0])
	var old_id:=Arms.profile_id({"arms":{"png":vertical.png,"project":vertical.project}})
	check(old_id==ids[0] and Arms.design(old_id).surcoat_split.axis=="vertical","Legacy divided arms lost after loading")
	Arms._cache.erase(ids[0])
	check(Arms.profile_id({"arms":vertical})==ids[0],"Modern save identity changed")
	var preview:=Image.create_empty(8*76,5*100,false,Image.FORMAT_RGBA8)
	preview.fill(Color("191711"))
	var poses:=0
	for handedness in [false,true]:
		var rig:=Rig.new()
		rig.look.surcoat=true
		rig.look.right_arm="shield" if handedness else "sword"
		rig.look.left_arm="sword" if handedness else "shield"
		for i in [0,1,2,3]:
			rig.look.crest=ids[i]
			for heading in 8:
				rig.render("Idle",0,heading)
				var l:=cloth_pixel(rig,-2,13)
				var r:=cloth_pixel(rig,2,13)
				if i in [0,1,3]:
					var invert:bool=i==3
					if heading==2:
						check((is_red(l) and is_blue(r)) if invert else (is_blue(l) and is_red(r)),"Front colors incorrect")
					elif heading==6:
						check((is_blue(l) and is_red(r)) if invert else (is_red(l) and is_blue(r)),"Rear colors incorrect")
					elif heading==0:
						check((is_red(l) and is_red(r)) if invert else (is_blue(l) and is_blue(r)),"East side incorrect")
					elif heading==4:
						check((is_blue(l) and is_blue(r)) if invert else (is_red(l) and is_red(r)),"West side incorrect")
				else:
					check(is_blue(cloth_pixel(rig,-2,5)) and is_red(cloth_pixel(rig,-2,13)),"Horizontal split failed")
				if not handedness or i==1:
					var row:int=4 if handedness else i
					var fine:=rig.fine_pixels()
					preview.blend_rect(fine,Rect2i(106,84,76,100),Vector2i(heading*76,row*100))
				for clip in ["Walk","Guard","Jump","Across","Rise"]:
					var f:=mini(2,rig.CLIPS[clip]-1)
					rig.render(clip,f,heading)
					var bounds:=rig.pixels.get_used_rect()
					var relief:PackedByteArray=rig.relief.get_data()
					rig.look.crest=ids[4]
					rig.render(clip,f,heading)
					check(bounds==rig.pixels.get_used_rect() and relief==rig.relief.get_data(),
						"Divided coat changed pose geometry or material relief")
					rig.look.crest=ids[i]
					poses+=1
	preview.resize(preview.get_width()*2,preview.get_height()*2,Image.INTERPOLATE_NEAREST)
	preview.save_png(OS.get_temp_dir().path_join("divided-surcoat-preview.png"))
	print("Checked ",poses," divided and solid pose pairs, both handednesses and all eight headings. Failures: ",failures)
	quit(1 if failures else 0)
