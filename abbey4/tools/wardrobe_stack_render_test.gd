extends SceneTree
# Native stack render audit. No inventory migration or ownership is written.
const Rig=preload("res://wardrobe.gd")
const Cloth=preload("res://garment_art.gd")
var failures:=0
var checks:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=40: push_error(what)
func _initialize()->void:
	run.call_deferred()

func body(hood:="",coif:="",head:="",under:="tunic",padding:="",mail:="",plate:="",outer:="")->Dictionary:
	return {"hood":hood,"coif_layer":coif,"head":head,"under":under,"padding":padding,"mail_layer":mail,"chest":plate,"outer":outer,"right_arm":"sword","left_arm":"plain_shield"}

func snapshot(r:Rig,b:Dictionary,clip:String,frame:int,heading:int)->Image:
	r.equip(b)
	r.render(clip,frame,heading)
	return r.pixels.duplicate()

func head_region(r:Rig) -> Rect2i:
	var n:=Rig.ANCHOR+Vector2i(r.j.neck.round())
	if r.mirror: n.x=r.pixels.get_width()-1-n.x
	# Cape starts three pixels below neck, so include no shoulder fabric.
	return Rect2i(n-Vector2i(9,9),Vector2i(19,12))

func count_cape(r:Rig)->int:
	var palette:Dictionary={}
	for i in 5: palette[Cloth.hood_shade(r.look.hood_color,i).to_html()]=true
	var p:=Rig.ANCHOR+Vector2i(r.j.torso.round())
	if r.mirror:p.x=r.pixels.get_width()-1-p.x
	var count:=0
	for y in range(-4,8):
		for x in range(-9,10):
			if palette.has(r.pixels.get_pixelv(p+Vector2i(x,y)).to_html()): count+=1
	return count

func part_visible(r:Rig,prefix:String)->int:
	var count:=0
	for id:String in r.sheets:
		if not id.begins_with(prefix) or not r.sheets[id].frames.has(r.key): continue
		var page:Variant=r.sheets[id]
		var entry:Array=page.frames[r.key]
		var box:Rect2i=entry[0]
		for y in box.size.y:
			for x in box.size.x:
				var p:=Vector2i(x,y)
				var c:Color=page.ink.get_pixelv(box.position+p)
				if c.a==0.: continue
				var at:Vector2i=entry[1]+p
				if r.mirror: at.x=r.pixels.get_width()-1-at.x
				if r.pixels.get_pixelv(at)==c: count+=1
	return count

func run()->void:
	var r:=Rig.new()
	r.look.hood_color=Color("4e617b")
	# Canonical handoff is unchanged by both equip and native render.
	var stack:=body("cap","coif","helmet","tunic","gambeson","mail","chestplate","plain_surcoat")
	var before:=stack.duplicate(true)
	r.equip(stack)
	check(r.look.head=="helmet" and r.look.hood=="cap" and r.look.coif_layer=="coif","Canonical head fields remain independent")
	check(r.look.chest=="chestplate" and r.look.padding_layer=="gambeson" and r.look.mail_layer=="mail","Canonical body fields remain independent")
	r.render("Walk",3,6)
	check(stack==before and r.look.head=="helmet" and r.look.chest=="chestplate","Render doesn't mutate canonical equipment or the caller's model")
	r.equip(body("","","coif","tunic","","","gambeson"))
	check(r.look.head=="" and r.look.coif_layer=="coif" and r.look.chest=="" and r.look.padding_layer=="gambeson" and r.visible_chest()=="gambeson","Legacy direct head/chest IDs normalize only in render snapshot")

	for heading in range(8):
		for row in [["coif",""],["","helmet"],["coif","helmet"],["coif","nasal"],["","nasal"],["coif","reinforced_helm"]]:
			var b:=body("",row[0],row[1],"tunic","gambeson","mail")
			for pose in [["Idle",0],["Walk",3],["Guard",1],["Across",7]]:
				var naked:=snapshot(r,b,pose[0],pose[1],heading)
				var n:=head_region(r)
				b.hood="hood_up"
				var hood:=snapshot(r,b,pose[0],pose[1],heading)
				check(naked.get_region(n).get_data()==hood.get_region(n).get_data(),"Armored head has visible hood shell %s %s %d"%[row,pose[0],heading])
				check(count_cape(r)>4,"Raised hood loses cape beneath %s %s %d"%[row,pose[0],heading])
				b.hood=""
		for row in [["coif",""],["coif","helmet"],["","helmet"]]:
			var b:=body("",row[0],row[1])
			var naked:=snapshot(r,b,"Idle",0,heading)
			var n:=head_region(r)
			b.hood="cap"
			var cap:=snapshot(r,b,"Idle",0,heading)
			check(naked.get_region(n).get_data()==cap.get_region(n).get_data(),"Cap leaks through armored head %s %d"%[row,heading])
		var coif_helmet:=body("cap","coif","helmet")
		r.equip(coif_helmet)
		r.render("Idle",0,heading)
		check(part_visible(r,"coif@")>0 and part_visible(r,"bucket@")>10,"Mail collar not visible under bucket helmet")
		var no_armor:=body("hood_up","","")
		var hood:=snapshot(r,no_armor,"Idle",0,heading)
		check(part_visible(r,"hood opening")>4 and count_cape(r)>4,"Unarmored raised hood and cape missing")

	# Canonical full body layers paint in order; expose real hems under a
	# cuirass, but never invent protrusions if a surcoat covers them.
	var b:=body("cap","coif","helmet","tunic","gambeson","mail","chestplate")
	r.look.cloth=Color("ad9160")
	r.look.padding=Color("89563e")
	for heading in range(8):
		r.equip(b)
		r.render("Idle",0,heading)
		check(part_visible(r,"plate")>10,"Topmost equipped plate rendered")
		check(part_visible(r,"mail stack true")>0,"Mail under cuirass has no visible skirt or shoulder edge")
		check(part_visible(r,"tunic@")>0,"Base garment hem lost beneath cuirass")
		var box:=r.pixels.get_used_rect()
		check(box.position.x>0 and box.position.y>0 and box.end.x<144 and box.end.y<162,"Body stack clips native canvas")
		b.outer="plain_surcoat"
		r.equip(b)
		r.render("Idle",0,heading)
		check(part_visible(r,"surcoatplain")>15 and r.visible_chest()=="chestplate","Surcoat remains outermost over plate without losing armor")
		b.outer=""
	r.equip(body("","","","tunic","gambeson","mail","",""))
	r.render("Idle",0,2)
	check(part_visible(r,"quilt stack true")>0 and part_visible(r,"mail stack false")>0,"Padded hem remains beneath chainmail")
	if "--preview" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		await live()
	print("Wardrobe stack render audit: ",checks," checks, failures ",failures)
	quit(failures)

func live()->void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.paused=false
	game.settings.global_light=.38
	game.settings.distance=16.
	game.zoom_distance=-1.
	game._set_distance(1.)
	game.settings.brightness=1.
	game.settings.godmode=true
	game.settings.highlight_enemies=false
	game.mouse_in_window=false
	game.phase=game.Phase.FIGHT
	game.enemies.clear()
	game.player=Vector2(842,328)
	game.inventory.appearance={"cloth":Color("445667"),"padding":Color("89563e"),"hood_color":Color("625040")}
	var out:=OS.get_environment("TEMP").path_join("knightgame-wardrobe-stacks")
	DirAccess.make_dir_recursive_absolute(out)
	var cases:=[
		["hood-up-coif-mail",body("hood_up","coif","","tunic","gambeson","mail"),2],
		["hood-up-nasal-full",body("hood_up","coif","nasal","tunic","gambeson","mail","chestplate","plain_surcoat"),2],
		["hood-up-bucket-full",body("hood_up","coif","helmet","tunic","gambeson","mail","chestplate"),6],
		["cap-coif-bucket-full",body("cap","coif","helmet","tunic","gambeson","mail","chestplate"),2],
		["hood-up-unarmored",body("hood_up","","","habit_brown"),2]]
	for row in cases:
		var b:Dictionary=row[1]
		b.left_arm="torch"
		for slot in b: game.inventory.body[slot]=b[slot]
		game.inventory.set_condition("torch",1.)
		game.inventory.set_condition("sword",1.)
		game.direction=Vector2.from_angle(row[2]*TAU/8.)
		game._process(0.)
		await process_frame
		await RenderingServer.frame_post_draw
		await process_frame
		await RenderingServer.frame_post_draw
		var rig:Rig=game.painting.knight
		check(rig.look.hood==b.hood and rig.look.head==b.head and rig.look.coif_layer==b.coif_layer and rig.look.chest==b.chest,"Actual game retained canonical stack")
		root.get_texture().get_image().save_png(out.path_join(row[0]+".png"))
