extends SceneTree

const Female=preload("res://female_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func run()->void:
	var r:=Female.new()
	var valid:=true
	var trim:=true
	var unchanged:=true
	var atlas:=Image.create_empty(8*34,3*40,false,Image.FORMAT_RGBA8)
	atlas.fill(Color("252820"))
	for h in range(8):
		for clip in ["Idle","Walk"]:
			for frame in range(Female.MOTIONS[clip]):
				r.last=[]
				r.render(clip,frame,h)
				var area:=r.pixels.get_used_rect()
				for y in range(area.position.y,area.end.y):
					for x in range(area.position.x,area.end.x):valid=valid and r.pixels.get_pixel(x,y).a==r.relief.get_pixel(x,y).a
				if frame==0 or clip=="Walk" and frame==4:
					var row:=0 if clip=="Idle" else 1 if frame==0 else 2
					atlas.blit_rect_mask(r.pixels,r.pixels,Rect2i(Female.ANCHOR-Vector2i(17,35),Vector2i(34,40)),Vector2i(h*34,row*40))
				var fore:=Vector2(r.j.fore)
				var rear:=fore.y<-.4
				var t:=Vector2(r.j.torso)+Vector2.DOWN
				if clip=="Idle" and frame in [2,3]:t.y-=1.
				r.pixels.fill(Color.TRANSPARENT)
				r.relief.fill(Color.TRANSPARENT)
				r.bodice(t,Vector2.UP if rear else fore)
				for y in range(-2,6):
					var span:=r.bodice_span(Vector2.UP if rear else fore,y)
					var l:=Female.ANCHOR+Vector2i((t+Vector2(span.x,y)).round())
					var rr:=Female.ANCHOR+Vector2i((t+Vector2(span.y,y)).round())
					if h==7:trim=trim and r.pixels.get_pixelv(l).a==0. and r.pixels.get_pixelv(l+Vector2i.RIGHT).a==1. and r.pixels.get_pixelv(rr).a==1.
					elif h==5:trim=trim and r.pixels.get_pixelv(rr).a==0. and r.pixels.get_pixelv(rr+Vector2i.LEFT).a==1. and r.pixels.get_pixelv(l).a==1.
					else:unchanged=unchanged and r.pixels.get_pixelv(l).a==1. and r.pixels.get_pixelv(rr).a==1.
	check(valid,"All 96 native composed idle/walk frames preserve material registration")
	check(trim,"North-east left back edge and north-west right back edge each lose exactly one dress texel")
	check(unchanged,"All other headings keep their existing bodice edges")
	atlas.resize(atlas.get_width()*4,atlas.get_height()*4,Image.INTERPOLATE_NEAREST)
	check(atlas.save_png(OS.get_temp_dir().path_join("female-back-trim-sheet.png"))==OK,"Save all-heading native visual audit")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	studio._set_body_type("female")
	studio.playing=false
	for clip in ["Idle","Walk"]:
		studio.motion_picker.select(studio.motion_values.find(clip))
		studio.motion_picker.item_selected.emit(studio.motion_values.find(clip))
		for h in [5,7]:
			studio.heading=h
			studio.direction.select(h)
			studio.clock=0. if clip=="Idle" else 3.
			studio._process(0.)
			check(studio.female_model.j.clip==clip and studio.female_model.j.side==h*2,"Actual Studio rear-quarter "+clip+"/"+str(h))
			if DisplayServer.get_name()!="headless":
				await process_frame
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("female-back-%s-%d.png"%[clip,h]))==OK,"Actual Studio capture")
	print("Female back trim audit ",checks," checks, ",failures," failures")
	studio.queue_free()
	await process_frame
	quit(failures)