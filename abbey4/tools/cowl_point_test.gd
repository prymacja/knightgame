extends SceneTree
# Directional short hood-point audit. The body rigs and inventory icon
# are rendered through their production generators at native pitch.
const Art=preload("res://garment_art.gd")
const Rig=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
const Dye:=Color("527260")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func _initialize()->void:
	run.call_deferred()
func tail_span(ink:Image,neck:Vector2,fore:Vector2,small:bool)->bool:
	var n:=Vector2i(neck.round())
	var count:=0
	for y in range(-4,3):
		var w:int=([1,2,3,4,4,4,4,4,3,2][y+5] if small else (3 if y==-4 or (absf(fore.x)>.95 and y<-2) else 4))
		var e:=Art.hood_point_extension(fore,y,small)
		var rear:int=-int(signf(fore.x))
		for i in range(1,e+1):
			count+=1
			var p:=n+Vector2i(rear*(w+i),y)
			if ink.get_pixelv(p).a<.99: return false
		if e>0 and ink.get_pixelv(n+Vector2i(rear*w,y)).a<.99: return false
	return count>0 if absf(fore.x)>.95 or (absf(fore.x)>.2 and absf(fore.x)<.95) else count==0
func run()->void:
	var male:=Rig.new()
	male.look.merge({"hood":"hood_up","hood_color":Dye,"head":"","coif_layer":"","chest":"","right_arm":"","left_arm":"","tunic":true,"cloth":Color("793b46"),"beard":false},true)
	var female:=Female.new()
	female.look.merge({"hood":"hood_up","hood_color":Dye,"veil":false},true)
	var sheet:=Image.create_empty(8*40,6*48,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("21231f"))
	for row in range(6):
		var model=male if row<3 else female
		var clip: String="Walk" if row%3>0 else "Idle"
		var frame:int=0 if row%3!=2 else 4
		for heading in range(8):
			model.render(clip,frame,heading)
			var n:=Vector2(Rig.ANCHOR)+Vector2(model.j.neck)
			if row>=3: n+=Vector2.DOWN*1.25 # actual feminine head-neck adjustment
			var fore:=Vector2(model.j.fore)
			check(tail_span(model.pixels,n,fore,row>=3),"Connected rearward cloth point at body row %d heading %d"%[row,heading])
			var crop:=Rect2i(Vector2i(Rig.ANCHOR)-Vector2i(20,40),Vector2i(40,48))
			sheet.blit_rect_mask(model.pixels,model.pixels,crop,Vector2i(40*heading,48*row))
	var icon:=Art.hood_icon(Dye,false)
	var folded:=Art.hood_icon(Dye,true)
	check(icon.get_used_rect().position.x>0 and icon.get_used_rect().end.x<32,"Raised icon keeps native padded silhouette")
	check(icon.get_used_rect()!=folded.get_used_rect(),"Independent folded icon is distinct")
	if "--preview" in OS.get_cmdline_user_args():
		var out:=OS.get_temp_dir().path_join("knightgame-cowl-point")
		DirAccess.make_dir_recursive_absolute(out)
		sheet.resize(sheet.get_width()*4,sheet.get_height()*4,Image.INTERPOLATE_NEAREST)
		check(sheet.save_png(out.path_join("cowl-point-poses.png"))==OK,"Save actual native rig contact sheet")
		icon.resize(128,128,Image.INTERPOLATE_NEAREST)
		check(icon.save_png(out.path_join("cowl-point-icon.png"))==OK,"Save native raised equipment icon")
		if DisplayServer.get_name()!="headless":
			var studio:=Studio.new()
			root.add_child(studio)
			await process_frame
			studio.playing=false
			var head=studio.layer_selectors["male_head"]
			head.select_layer("head","")
			head.select_layer("hood","hood_up")
			head.select_dye("hood_color",Dye)
			studio.model.look.merge({"coif_layer":"","chest":"","right_arm":"","left_arm":"","tunic":true,"beard":false},true)
			for kind in ["male","female"]:
				studio._set_body_type(kind)
				head=studio.layer_selectors[kind+"_head"]
				head.select_layer("hood","hood_up")
				head.select_dye("hood_color",Dye)
				for motion in ["Idle","Walk"]:
					studio.motion_picker.select(studio.motion_values.find(motion))
					studio.motion_picker.item_selected.emit(studio.motion_values.find(motion))
					for heading in [0,4,5,7]:
						studio.direction.select(heading)
						studio.heading=heading
						studio.clock=.32
						studio._process(0.)
						await process_frame
						await RenderingServer.frame_post_draw
						check(root.get_texture().get_image().save_png(out.path_join("%s-%s-%d.png"%[kind,motion,heading]))==OK,"Actual Studio %s %s heading %d"%[kind,motion,heading])
			studio.queue_free()
	print("Cowl point: ",checks," checks, ",failures," failures")
	quit(failures)
