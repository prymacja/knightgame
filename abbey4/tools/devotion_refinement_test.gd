extends SceneTree
const Rig=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const D=preload("res://devotional_pose.gd")
const Flask=preload("res://throwables.gd")
const Area=preload("res://sprite_test_area.gd")
var out:=""
var checks:=0
var failures:=0
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",msg)
func contact_sheet(r,clip:String,frames:Array,name:String)->void:
	var crop:=Rect2i(Rig.ANCHOR-Vector2i(34,55),Vector2i(68,72))
	var sheet:=Image.create_empty(8*crop.size.x,frames.size()*crop.size.y,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("242620"))
	for h in range(8):
		for n in range(frames.size()):
			r.render(clip,frames[n],h)
			var box:Rect2i=r.pixels.get_used_rect()
			check(box.has_area() and box==r.relief.get_used_rect(),name+" heading "+str(h)+" frame "+str(frames[n]))
			sheet.blit_rect_mask(r.pixels,r.pixels,crop,Vector2i(h*crop.size.x,n*crop.size.y))
	sheet.resize(sheet.get_width()*2,sheet.get_height()*2,Image.INTERPOLATE_NEAREST)
	sheet.save_png(out.path_join(name+".png"))
func flask_texels(r:Rig)->int:
	var count:=0
	var rect:Rect2i=r.relief.get_used_rect()
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var c:Color=r.relief.get_pixel(x,y)
			if c.a>.99 and absf(c.r-.42)<.005 and absf(c.g-.38)<.005 and c.b<.005:count+=1
	return count

func shield_depth(r:Rig)->void:
	# Compare the actual final shield mask against an independently
	# painted raw shield and the otherwise identical empty-hand figure.
	# Every shared native cell must be hidden S/SE, visible N.
	for h in [1,2,6]:
		for side in [-1,1]:
			var overlap:=0
			for frame in [0,2,5,9,13,16]:
				r.look.right_arm="";r.look.left_arm=""
				r.render(D.TAUNT,frame,h)
				var person:Image=r.pixels.duplicate()
				r.look.right_arm="wooden_shield" if side==1 else ""
				r.look.left_arm="wooden_shield" if side==-1 else ""
				r.render(D.TAUNT,frame,h)
				var a:Dictionary=r.j.rest_arms[side]
				var center:Vector2=Vector2(a.elbow).lerp(a.wrist,.58)+Vector2(0,1.5)
				var visible:Dictionary=r.shield_face_pixels.duplicate()
				r.sheet.fill(Color.TRANSPARENT);r.surface.fill(Color.TRANSPARENT)
				r.held("wooden_shield",center,Vector2.UP*26.,h!=6)
				var rect:=r.sheet.get_used_rect()
				var valid:=true
				for y in range(rect.position.y,rect.end.y):
					for x in range(rect.position.x,rect.end.x):
						var at:=Vector2i(x,y)
						if r.sheet.get_pixelv(at).a<=0.:continue
						var shared:bool=person.get_pixelv(at).a>0.
						overlap+=int(shared)
						var expected:bool=h==6 or not shared
						valid=valid and visible.has(at)==expected
				check(valid,"Taunt actual shield mask ground plane "+str(h)+":"+str(side)+":"+str(frame))
			check(overlap>0,"Taunt overlap tested "+str(h)+":"+str(side))
	r.look.right_arm="";r.look.left_arm=""

func throw_depth(r:Rig)->void:
	for hand in Rig.THROW_CLIPS:
		for id in ["water_bottle","flame_flask","poison_flask"]:
			r.throw_flask=id
			for h in 8:
				var present:=false
				for f in 8:
					r.render(hand,f,h)
					var count:=flask_texels(r)
					present=present or count>0
					var near:bool=r.throwing_front(1 if r.throwing_hand(1) else -1)
					check((count==0 if f>=4 else (not near or count>7)),"Held flask appears only before release, near flask visible "+hand+id+str(h)+":"+str(f))
				check(present,"Every throw direction exposes held bottle at some point "+hand+id+str(h))
	for heading in range(8):
		var axis:=Vector2.from_angle(heading*TAU/8.)
		for near in [false,true]:
			var p:=Flask.flight_depth({"position":Vector2(5.,6.),"direction":axis,"near_release":near})
			check(is_equal_approx(p.x,5.) and (is_equal_approx(p.y,6.) if absf(axis.y)>.0001 else (p.y>6.)==near),"Flight uses projected ground depth and lateral tie")

func capture_test_area(source,body:String,label:String)->void:
	var area:=Area.new()
	area.configure_preview(source,body,{})
	root.add_child(area)
	area.set_physics_process(false)
	await process_frame
	if DisplayServer.get_name()!="headless":
		for h in [0,1,2,3,4,5,6,7]:
			area.facing=Vector2.from_angle(h*TAU/8.)
			area.aim_valid=false
			area._trigger_pose_button(D.PROSTRATION)
			area.advance_preview(.7,Vector2.ZERO,false,false)
			await process_frame
			await RenderingServer.frame_post_draw
			check(area.pose_clip==D.PROSTRATION and area.pose_frame==7 and root.get_texture().get_image().save_png(out.path_join(label+str(h)+".png"))==OK,"Actual detached Test bow "+body+str(h))
	area.queue_free()
	await process_frame

func run()->void:
	var args:=OS.get_cmdline_user_args()
	out=OS.get_temp_dir().path_join("kg-devref").path_join("before" if "--before" in args else "after")
	DirAccess.make_dir_recursive_absolute(out)
	var r:=Rig.new()
	r.look.merge({"tunic":true,"garment":"fine_tunic","chest":"","head":"","right_arm":"","left_arm":"","hair":false,"beard":false},true)
	for pair in [[D.SIGN,[0,3,7,11,15,19]],[D.KNEEL_SIGN,[0,3,7,11,15,19]]]:
		contact_sheet(r,pair[0],pair[1],"male-"+pair[0])
	r.look.left_arm="wooden_shield"
	contact_sheet(r,D.TAUNT,[0,3,6,9,13,16],"male-taunt-left")
	r.look.left_arm=""
	r.look.right_arm="wooden_shield"
	contact_sheet(r,D.TAUNT,[0,3,6,9,13,16],"male-taunt-right")
	r.look.right_arm=""
	shield_depth(r)
	r.look.cape="heraldic_cape"
	r.lantern_mounted=true
	r.lantern_lit=true
	contact_sheet(r,D.PROSTRATION,[0,3,6,9,13,16],"male-bow-cape-lamp")
	for h in 8:
		for frame in range(1,16):
			r.render(D.PROSTRATION,frame,h)
			var fixture:=r.mounted_fixture()
			check(fixture.center==fixture.bracket+Vector2.DOWN*5. and r.mounted_wick==fixture.center+Vector2(.5,.5) and fixture.center.y<=-5.,"Rigid hanging bow lantern/wick "+str(h)+":"+str(frame))
	await capture_test_area(r,"male","test-male-bow-")
	r.look.cape=""
	r.lantern_mounted=false
	r.look.right_arm="censer"
	contact_sheet(r,"Idle",[0],"male-censer")
	r.look.right_arm=""
	r.throw_flask="flame_flask"
	for carrying in ["none","shield_left","shield_right"]:
		r.look.right_arm="wooden_shield" if carrying=="shield_right" else ""
		r.look.left_arm="wooden_shield" if carrying=="shield_left" else ""
		for clip in Rig.THROW_CLIPS:
			contact_sheet(r,clip,range(8),"throw-"+carrying+"-"+clip)
	r.look.right_arm="";r.look.left_arm=""
	throw_depth(r)
	var f:=Female.new()
	f.look.garment="fine_dress"
	for clip in [D.SIGN,D.KNEEL_SIGN]:
		contact_sheet(f,clip,[0,3,7,11,15,19],"female-"+clip)
	f.look.cape="cape";f.look.cape_color=Color("4b6443")
	contact_sheet(f,D.PROSTRATION,[0,3,6,9,13,16],"female-bow-cape")
	await capture_test_area(f,"female","test-female-bow-")
	for rig in [r,f]:
		for clip in [D.SIGN,D.KNEEL_SIGN]:
			for frame in range(1,19):
				rig.render(clip,frame,7)
				check(not D.sign_arm_front(rig.j,1),"Anatomical NE signing hand lies beyond the torso "+clip+str(frame))
	print("Devotional refinement: ",checks," checks, ",failures," failures")
	quit(failures)
