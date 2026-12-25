extends SceneTree
# Native full-neighbour silhouette audit. Old first/last-column rims
# permitted color to touch transparent diagonal corners at the taper.
const Rig=preload("res://wardrobe.gd")
const Arms=preload("res://heraldry.gd")
const Studio=preload("res://heraldry_studio.gd")
const Icons=preload("res://item_icons.gd")
var checks:=0
var failures:=0
var out:=OS.get_temp_dir().path_join("knightgame-shield-rim")
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",msg)
func enclosed(img:Image,at:Vector2i)->bool:
	for dy in [-1,0,1]:
		for dx in [-1,0,1]:
			var q:=at+Vector2i(dx,dy)
			if not Rect2i(Vector2i.ZERO,img.get_size()).has_point(q) or img.get_pixelv(q).a<.99:return false
	return true
# Absolute silhouette, independent of stamp/crest ownership. A blank
# heater previously passed the relative alpha test while carrying two
# deliberately painted, dark extra columns outside the actual metal rim.
func exact_body(r,round_shield:bool)->bool:
	var turned:bool=absf(r.j.fore.x)>.6 if round_shield else r.j.fore.x>.6 and not r.shield_back()
	var back:bool=r.shield_back()
	var width:int
	if round_shield:
		width=4 if absf(r.j.fore.x)>.99 else (6 if turned or back else 7)
		if r.j.clip in ["AtEase","Taunt"]:width=2 if absf(r.j.fore.x)>.95 else 5 if absf(r.j.fore.x)>.3 else 7
	else:
		width=4 if r.j.fore.x>.99 or (r.mirror and r.j.fore.x<-.99) else (5 if turned or back else 6)
		if r.j.clip in ["AtEase","Taunt"]:width=2 if absf(r.j.fore.x)>.95 else 4 if absf(r.j.fore.x)>.3 else 6
	var expected:=0
	var center:Vector2i=r.origin
	var rows:int=Rig.ROUND_EXTENTS.size() if round_shield else Rig.SHIELD.size()
	for row in rows:
		var half:int
		if round_shield:half=roundi(Rig.ROUND_EXTENTS[row]*width/7.)
		else:
			var extent:int=(Rig.SHIELD[row].length()-1-Rig.SHIELD[row].count("."))/2
			half=width-1 if row==0 else roundi(extent*width/6.)
		var y:int=center.y+row-(7 if round_shield else 9)
		expected+=half*2+1
		for x in range(-half,half+1):
			if r.sheet.get_pixel(center.x+x,y).a<.99:return false
		# Deliberately test just outside BOTH the actual rim edges. The
		# previous extra dark "bevel" and lip columns fail this check.
		if r.sheet.get_pixel(center.x-half-1,y).a>0. or r.sheet.get_pixel(center.x+half+1,y).a>0.:return false
	var count:=0
	var box:Rect2i=r.sheet.get_used_rect()
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			if r.sheet.get_pixel(x,y).a>0.:count+=1
	return count==expected

func alpha_equal(a:Image,b:Image)->bool:
	if a.get_used_rect()!=b.get_used_rect():return false
	var rect:=a.get_used_rect()
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if a.get_pixel(x,y).a!=b.get_pixel(x,y).a:return false
	return true
func paired(r)->bool:
	return alpha_equal(r.pixels,r.relief)
func visible_safe(r)->bool:
	for at:Vector2i in r.visible_stamps:
		if not r.shield_face_pixels.has(at):return false
		var xy:=Vector2i(r.pixels.get_width()-1-at.x,at.y) if r.mirror else at
		if not Rect2i(Vector2i.ZERO,r.pixels.get_size()).has_point(xy):return false
		if r.pixels.get_pixelv(xy).a<.99 or r.relief.get_pixelv(xy).a<.99:return false
	return true
func clear_part(r)->void:
	r.stamps={}
	r.sheet.fill(Color.TRANSPARENT);r.surface.fill(Color.TRANSPARENT)
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK,"Actual visible "+name)
func run()->void:
	DirAccess.make_dir_recursive_absolute(out)
	var crests:Array=[]
	for design in [["perpale","latin-cross"],["quarterly","eagle-1"],["chequy",""],["ih-pattern-per-chevron","wolf-rampant-1"]]:
		var data:=Studio.render_arms({"version":2,"name":"Rim edge audit","pattern":design[0],"charge":design[1],"colors":{"field":"#f2eccc","pattern":"#405f81","charge":"#bf382f","outline":"#251f1b","third":"#28642f"}})
		var id:=Arms.register(data)
		check(not id.is_empty(),"Registered distinct bright crest field "+str(design))
		crests.append(id)
	var sheet:=Image.create_empty(8*25,8*24,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("272822"))
	var r:=Rig.new()
	r.look.surcoat=false
	var native_total:=0
	var pigment_total:=0
	for right in [false,true]:
		r.mirror=right
		for heading in 8:
			for clip in ["Idle","Guard","Walk","AtEase","Taunt","Across","Jump"]:
				r.j={"clip":clip,"fore":Vector2.from_angle(heading*PI/4.),"right":Vector2.from_angle(heading*PI/4.+PI/2.),"guard":clip=="Guard"}
				for kind in ["shield","wooden_shield"]:
					r.look.right_arm=kind if right else "sword";r.look.left_arm="sword" if right else kind
					r.look.crest=""
					clear_part(r);r.paint_shield(Vector2.ZERO,kind,false)
					var bare:=r.sheet.duplicate()
					check(exact_body(r,false),"Unmarked shield silhouette stops at the actual rim "+kind+clip+str(heading)+str(right))
					for crest in crests:
						r.look.crest=crest
						clear_part(r);r.paint_shield(Vector2.ZERO,kind,false)
						var safe:=true
						for at:Vector2i in r.stamps:
							if not enclosed(r.sheet,at) or r.surface.get_pixelv(at).a<.99:safe=false
							pigment_total+=1
						check(safe and exact_body(r,false) and alpha_equal(r.sheet,bare) and alpha_equal(r.sheet,r.surface),"Exact silhouette and complete protected crest inset "+kind+clip+str(heading)+str(right))
						if not r.shield_back():check(not r.stamps.is_empty(),"Visible front still bears crest "+kind+clip)
						else:check(r.stamps.is_empty(),"Rear never inherits heraldry "+kind+clip)
						native_total+=1
						if crest==crests[0] and clip in ["Guard","AtEase"]:
							var img:=r.sheet.duplicate()
							if right:img.flip_x()
							var row:=4*int(kind=="wooden_shield")+2*int(right)+int(clip=="AtEase")
							sheet.blit_rect_mask(img,img,Rect2i(Rig.ANCHOR-Vector2i(12,11),Vector2i(25,24)),Vector2i(heading*25,row*24))
				clear_part(r);r.paint_round_wooden_shield(Vector2.ZERO,false)
				var wood_safe:=true
				var bounds:=r.sheet.get_used_rect()
				var wood:Array=[]
				for code in ["U","A","B","Z","c","b","r"]:wood.append(r.colors[code])
				for y in range(bounds.position.y,bounds.end.y):
					for x in range(bounds.position.x,bounds.end.x):
						var pigment:Color=r.sheet.get_pixel(x,y)
						if wood.any(func(c):return pigment.is_equal_approx(c)) and not enclosed(r.sheet,Vector2i(x,y)):wood_safe=false
				check(wood_safe and exact_body(r,true) and alpha_equal(r.sheet,r.surface),"Round oak extends only inside complete iron rim "+clip+str(heading))
	sheet.resize(1200,1152,Image.INTERPOLATE_NEAREST)
	check(sheet.save_png(out.path_join("native-rim-compilation.png"))==OK,"Final full pose/hand/material native comparison")
	# Actual assembled and cached Wardrobe frames including overlays,
	# motion, taunt, horseback and right-hand reflected counterparts.
	r=Rig.new()
	r.look.surcoat=false
	r.look.crest=crests[0]
	for right in [false,true]:
		for kind in ["shield","wooden_shield"]:
			r.look.right_arm=kind if right else "sword";r.look.left_arm="sword" if right else kind
			for heading in 8:
				for clip in ["Idle","Walk","Guard","Across","Jump","AtEase","Taunt"]:
					r.render(clip,3 if clip in ["Walk","Across","Taunt"] else 0,heading,1.)
					check(paired(r) and visible_safe(r),"Actual assembled visible crest has shield ownership "+kind+clip+str(heading)+str(right))
				r.mounted_heading=heading
				r.render("Idle",0,heading,1.)
				check(paired(r) and visible_safe(r),"Actual mounted crest retains rim and ownership")
				r.mounted_heading=-1
	var icons:=Icons.new()
	for kind in ["shield","wooden_shield"]:
		icons.configure({"crest":""})
		var unpainted:=icons.icon(kind).get_image()
		for crest in crests:
			icons.configure({"crest":crest})
			var painted:=icons.icon(kind).get_image()
			var safe:=true;var changed:=0
			for y in 32:
				for x in 32:
					var at:=Vector2i(x,y)
					if painted.get_pixelv(at)!=unpainted.get_pixelv(at):
						changed+=1
						if not enclosed(unpainted,at):safe=false
			check(safe and changed>0 and alpha_equal(unpainted,painted),"EQ pigment remains inside native atlas silhouette "+kind)
	if DisplayServer.get_name()!="headless":
		change_scene_to_file("res://game_flow.tscn");await process_frame;await process_frame
		current_scene.open_destination("dungeon");await process_frame;await process_frame
		var g=current_scene.active
		g.set_process(false);g.set_physics_process(false);g.resume_game();g.exploration=true;g.phase=g.Phase.FIGHT
		g.settings.global_light=.6;g.settings.brightness=1.;g.settings.distance=16.
		g.player=Vector2(824,328);g.zoom_distance=-1.;g._set_distance(1.)
		g.mouse_in_window=false;g.enemies.clear()
		g.inventory.appearance.crest=crests[0]
		for right in [false,true]:
			for kind in ["shield","wooden_shield"]:
				g.inventory.body.right_arm=kind if right else "sword";g.inventory.body.left_arm="sword" if right else kind
				for heading in [1,2,3]:
					g.direction=Vector2.from_angle(heading*TAU/8.)
					g._process(.01);g.painting.queue_redraw()
					await process_frame;await RenderingServer.frame_post_draw
					check(visible_safe(g.painting.knight),"Actual dungeon mounted native color owner "+kind+str(heading))
					await capture("%s-%s-%d"%[kind,"right" if right else "left",heading])
	print("Shield rim: ",checks," checks, ",failures," failures; ",native_total," isolated native poses; ",pigment_total," painted face cells")
	quit(failures)
