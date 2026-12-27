extends SceneTree

const Creator=preload("res://character_creator.gd")
const Studio=preload("res://heraldry_studio.gd")
const Arms=preload("res://heraldry.gd")
const Rig=preload("res://wardrobe.gd")
const Horse=preload("res://horse_art.gd")
var checks:=0
var failures:=0

func check(ok:bool,message:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",message)
	if not ok:failures+=1

func _initialize()->void:
	run.call_deferred()

func frame()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

func select_gallery(editor,slot:String,id:String)->void:
	var i:=int(slot=="charge")
	if slot=="charge" and id.is_empty():i=0
	else:
		for entry in editor.visible_rows[slot]:
			if entry.id==id:break
			i+=1
	if i>=editor.lists[slot].item_count:
		check(false,"Missing selectable gallery row "+id)
		return
	editor.lists[slot].select(i)
	editor.lists[slot].item_selected.emit(i)

func pixels(editor)->Image:
	var native:Image=editor.knight.texture.get_image()
	var integer_blocks:=true
	for y in range(0,native.get_height(),2):
		for x in range(0,native.get_width(),2):
			var c:=native.get_pixel(x,y)
			integer_blocks=integer_blocks and c==native.get_pixel(x+1,y) and c==native.get_pixel(x,y+1) and c==native.get_pixel(x+1,y+1)
	check(native.get_size()==Vector2i(336,192) and integer_blocks,"Every specimen has the uniform two-logical-pixel pitch")
	native.resize(168,96,Image.INTERPOLATE_NEAREST)
	return native

func specimen(image:Image,index:int)->PackedByteArray:
	if index==3:return image.get_region(Rect2i(0,51,168,45)).get_data()
	return image.get_region(Rect2i(12+48*index,0,48,51)).get_data()

func actual_native_pose_oracle(image:Image)->void:
	# Compare to each production pose, without calling the Studio helper.
	# The whole occupied art (including alpha) must be present at this pitch.
	for i in 3:
		var r:=Rig.new()
		r.look.crest="preview"
		r.look.right_arm=""
		r.look.left_arm="shield" if i==2 else ""
		r.look.cape="heraldic_cape" if i==0 else ""
		r.look.surcoat=i==1
		r.render("Idle",0,[6,2,4][i])
		var rect:=r.pixels.get_used_rect()
		var actual:=image.get_region(Rect2i(Vector2i(36+i*48,44)+rect.position-Rig.ANCHOR,rect.size))
		check(actual.get_data()==r.pixels.get_region(rect).get_data() and rect.size.y>30,"Unclipped production "+["rear cape","front surcoat","side shield"][i])
		if i==2:check(r.shield_face_pixels.size()>100,"Broad physical heater face visible")
	var horse:=Horse.equipped_pose(Horse.pose(Vector2.RIGHT,false,0.,0.,"brown"),{"caparison":"heraldic_caparison"},{"crest":"preview"})
	var full:Image=horse.texture.get_image().get_region(Rect2i(horse.region))
	var rect:=full.get_used_rect()
	check(image.get_region(Rect2i((168-rect.size.x)/2,54,rect.size.x,rect.size.y)).get_data()==full.get_region(rect).get_data() and horse.side==0,"Unclipped production field-only caparison in sideways horse pose below the knights")

func layout(editor,caption:String)->void:
	var viewport:=root.get_visible_rect()
	var a:Rect2=editor.preview.get_global_rect()
	var b:Rect2=editor.knight.get_global_rect()
	var action:Button
	for button in editor.find_children("*","Button",true,false):
		if button.text=="Use these arms":action=button;break
	var c:=action.get_global_rect()
	check(viewport.encloses(a) and viewport.encloses(b) and viewport.encloses(c) and a.end.y<=b.position.y and b.end.y<c.position.y and b.size.x>=336. and b.size.y>=192.,"All artwork and confirmation button fit without overlap at "+caption)
	if DisplayServer.get_name()!="headless":
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("heraldry-outfit-"+caption+".png"))

func mouse(at:Vector2,button:MouseButton)->void:
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	root.push_input(motion,true)
	for pressed in [true,false]:
		var click:=InputEventMouseButton.new()
		click.position=at
		click.button_index=button
		click.pressed=pressed
		root.push_input(click,true)

func rim_bytes(list:ItemList)->PackedByteArray:
	var image:=root.get_texture().get_image()
	var scale_factor:=Vector2(image.get_size())/root.get_visible_rect().size
	var outer:Rect2=list.get_parent().get_global_rect()
	var inner:Rect2=list.get_global_rect()
	# Leave one logical pixel at the clip boundary for fractional OS stretch.
	# Every sampled pixel belongs to the unchanged ornamental frame.
	var bands:=[Rect2(outer.position,Vector2(outer.size.x,inner.position.y-outer.position.y-1)),
		Rect2(Vector2(outer.position.x,inner.end.y+1),Vector2(outer.size.x,outer.end.y-inner.end.y-1)),
		Rect2(Vector2(outer.position.x,inner.position.y),Vector2(inner.position.x-outer.position.x-1,inner.size.y)),
		Rect2(Vector2(inner.end.x+1,inner.position.y),Vector2(outer.end.x-inner.end.x-1,inner.size.y))]
	var result:=PackedByteArray()
	for band:Rect2 in bands:
		var pixels:=Rect2i(Vector2i((band.position*scale_factor).ceil()),Vector2i((band.end*scale_factor).floor()-(band.position*scale_factor).ceil()))
		result.append_array(image.get_region(pixels).get_data())
	return result

func gallery_clipping(editor,caption:String)->void:
	for slot in ["pattern","charge"]:
		editor.tabs.current_tab=int(slot=="charge")
		await frame()
		var list:ItemList=editor.lists[slot]
		var outer:Rect2=list.get_parent().get_global_rect()
		var inner:=list.get_global_rect()
		check(list.clip_contents and list.get_parent() is PanelContainer and outer.encloses(inner.grow(Studio.GALLERY_FRAME_INSET)),"Separate clipped gallery and ornamental rim: "+slot+" "+caption)
		var bar:=list.get_v_scroll_bar()
		bar.value=0.
		var at:=inner.get_center()
		var motion:=InputEventMouseMotion.new()
		motion.position=at
		root.push_input(motion,true)
		await frame()
		var rim:=PackedByteArray()
		var top:=PackedByteArray()
		if DisplayServer.get_name()!="headless":
			rim=rim_bytes(list)
			top=root.get_texture().get_image().get_data()
		mouse(at,MOUSE_BUTTON_WHEEL_DOWN)
		await frame()
		check(bar.value>0.,"Real wheel scrolls "+slot+" "+caption)
		# Deliberately straddle top and bottom with icons and labels.
		bar.value=67.
		await frame()
		if DisplayServer.get_name()!="headless":
			var current:=root.get_texture().get_image()
			check(rim==rim_bytes(list) and top!=current.get_data(),"Scrolled art changes without a single altered frame pixel: "+slot+" "+caption)
			current.save_png(OS.get_temp_dir().path_join("heraldry-gallery-"+slot+"-"+caption+".png"))
		var index:=list.get_item_at_position(list.size*.5,true)
		if index<0:
			# Find a visible tile interior (center may lie in column separation).
			at+=Vector2(-30,20)
			index=list.get_item_at_position(at-inner.position,true)
		check(index>=0,"Visible tile hit: "+slot+" "+caption)
		if index>=0:
			var id:String="" if slot=="charge" and index==0 else editor.visible_rows[slot][index-int(slot=="charge")].id
			mouse(at,MOUSE_BUTTON_LEFT)
			await frame()
			check(editor.draft[slot]==id,"Real scrolled tile click updates draft: "+slot+" "+caption)

func run()->void:
	var creator:=Creator.new()
	creator.expedition_setup=true
	creator.profile={"name":"John","cognomen":"The Brave"}
	root.add_child(creator)
	await frame()
	var original_player:Dictionary=creator._custom.duplicate(true)
	var original_id:String=creator._crest
	var original_pixels:PackedByteArray=Arms.design("cross").shield.get_data()
	creator._open_studio(false)
	await frame()
	var editor=creator.studio
	await gallery_clipping(editor,"1280x720")
	editor.tabs.current_tab=0
	select_gallery(editor,"pattern","perpale")
	await frame()
	select_gallery(editor,"charge","coverage-lion-2")
	await frame()
	editor.pickers.field.color=Color("814130")
	editor.pickers.field.color_changed.emit(editor.pickers.field.color)
	editor.pickers.pattern.color=Color("c5a85b")
	editor.pickers.pattern.color_changed.emit(editor.pickers.pattern.color)
	await frame()
	var start:=pixels(editor)
	actual_native_pose_oracle(start)
	layout(editor,"1280x720")
	# The actual color picker callbacks change every patterned specimen.
	editor.tabs.current_tab=2
	editor.pickers.field.color=Color("285b6a")
	editor.pickers.field.color_changed.emit(editor.pickers.field.color)
	await frame()
	var colored:=pixels(editor)
	for i in 4:check(specimen(colored,i)!=specimen(start,i),"Field picker refreshes specimen "+str(i))
	actual_native_pose_oracle(colored)
	# No charge must contaminate the horse's background-only UV textile.
	select_gallery(editor,"charge","")
	await frame()
	var plain:=pixels(editor)
	for i in 3:check(specimen(plain,i)!=specimen(colored,i),"Charge change refreshes human "+str(i))
	check(specimen(plain,3)==specimen(colored,3),"Charge removed but caparison bytes unchanged")
	editor.flips.flipPattern.pressed.emit()
	await frame()
	var flipped:=pixels(editor)
	for i in 4:check(specimen(flipped,i)!=specimen(plain,i),"Mirroring division refreshes specimen "+str(i))
	# Resize the real open editor without changing its layout or pose pixels.
	if DisplayServer.get_name()!="headless":
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1024,576)
		await create_timer(.14).timeout
		await frame()
		layout(editor,"1024x576")
		await gallery_clipping(editor,"1024x576")
		root.size=Vector2i(800,450)
		await create_timer(.14).timeout
		await frame()
		await gallery_clipping(editor,"800x450")
		root.size=Vector2i(1280,720)
		await frame()
	check(editor.knight.texture.get_image().get_pixel(0,0).a==0. and editor.knight.stretch_mode==TextureRect.STRETCH_KEEP_CENTERED,"Preview stays transparent and centered without resampling")
	check(creator._crest==original_id and creator._custom==original_player and Arms.design("cross").shield.get_data()==original_pixels,"Draft edits leave the existing player and preset crests intact")
	editor.close()
	await frame()
	check(creator.studio==null and creator._crest==original_id and creator._custom==original_player,"Cancel restores creator's unchanged arms")
	creator._open_studio(false)
	await frame()
	editor=creator.studio
	select_gallery(editor,"pattern","chequy")
	await frame()
	var expected:String=editor.payload.png
	editor.apply()
	await frame()
	check(creator.studio==null and creator._custom.png==expected and creator._custom.project.pattern=="chequy","Use these arms applies the exact same draft, preserving ordinary save workflow")
	print("Heraldry outfit preview audit: ",checks," checks; ",failures," failures")
	quit(failures)
