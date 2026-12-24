extends SceneTree

const Rig=preload("res://wardrobe.gd")
const Dog=preload("res://cynocephalus_art.gd")
var checks:=0
var failures:=0

func _initialize()->void:run.call_deferred()
func check(ok:bool,description:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",description)

func perfectly_registered(model:Rig)->bool:
	var a:Image=model.pixels
	var b:Image=model.relief
	var bounds:=a.get_used_rect().merge(b.get_used_rect())
	if not bounds.has_area() or bounds.position.x<1 or bounds.position.y<1 or bounds.end.x>=a.get_width() or bounds.end.y>=a.get_height():return false
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			if a.get_pixel(x,y).a!=b.get_pixel(x,y).a:return false
	return true

func connected(img:Image)->bool:
	var cells:Dictionary={}
	var bounds:=img.get_used_rect()
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			if img.get_pixel(x,y).a>.5:cells[Vector2i(x,y)]=true
	if cells.is_empty():return false
	var queue:Array=[cells.keys()[0]]
	var seen:Dictionary={queue[0]:true}
	for i in range(cells.size()):
		if i>=queue.size():break
		var p:Vector2i=queue[i]
		for dx in range(-1,2):
			for dy in range(-1,2):
				var q:=p+Vector2i(dx,dy)
				if cells.has(q) and not seen.has(q):
					seen[q]=true
					queue.append(q)
	return seen.size()==cells.size()

func shade_match(a:Vector2,b:Vector2,offset:Vector2)->bool:
	return a.is_equal_approx(b+offset)

func neutral()->Dictionary:
	var look:=Rig.DEFAULT.duplicate(true)
	look.merge({"head":"","hood":"","coif_layer":"","tunic":false,"garment":"","chest":"","padding_layer":"","mail_layer":"","surcoat":false,"cape":"","right_arm":"","left_arm":"","skin":2,"hair":true,"beard":false},true)
	return look

func run()->void:
	var human:=Rig.new()
	var dog:=Rig.new()
	human.look=neutral()
	dog.look=human.look.duplicate(true)
	dog.look.cynocephalus=true
	# The stored dark-brown human skin is the single source of truth; even
	# malformed user previews may not accidentally paint a pale dog body.
	dog.look.skin=0
	var intact:=true
	var feet:=true
	var heights:Array[int]=[]
	for heading in range(8):
		for motion in ["Idle","Walk"]:
			for frame in Rig.CLIPS[motion]:
				human.render(motion,frame,heading)
				dog.render(motion,frame,heading)
				var h:=human.pixels.get_used_rect()
				var c:=dog.pixels.get_used_rect()
				heights.append(h.position.y-c.position.y)
				intact=intact and perfectly_registered(dog) and connected(dog.pixels)
				feet=feet and h.end.y==c.end.y and shade_match(dog.j.hip,human.j.hip,Vector2.UP*2.) and shade_match(dog.j.torso,human.j.torso,Vector2.UP*2.) and shade_match(dog.j.neck,human.j.neck,Vector2.UP*2.)
	print("Native standing crown differences, min ",heights.min()," max ",heights.max())
	check(heights.min()>=4 and heights.max()<=6 and heights.size()==96,"All native idle/walk comparisons are approximately five texels taller")
	check(feet,"Ground anchors remain identical and the original torso and neck follow the lifted hip")
	check(intact,"All unarmored frames have connected pigment, exact matching material coverage and transparent canvas margins")
	check(dog.look.skin==2,"Dog skin is forced to the established human Dark brown tone")
	# Check the actual pigment on the anatomical torso, not just the value
	# in the appearance object. The lifted torso remains the same art.
	var skin_equal:=true
	for heading in range(8):
		human.render("Idle",0,heading)
		dog.render("Idle",0,heading)
		var at:=Vector2i(Rig.ANCHOR)+Vector2i(human.j.torso.round())
		for y in range(at.y,at.y+5):
			for x in range(at.x-2,at.x+3):
				skin_equal=skin_equal and human.pixels.get_pixel(x,y).is_equal_approx(dog.pixels.get_pixel(x,y-2))
	check(skin_equal,"Exposed torso pigment is byte-identical to the ordinary dark-brown human palette")
	# Test three canonical equipment silhouettes and all directional clips.
	var sheet:=Image.create_empty(8*96,6*100,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("24231e"))
	var outfits:=[neutral(),neutral(),neutral()]
	outfits[1].merge({"tunic":true,"garment":"tattered_robes","cape":"cape","cape_color":Color("657054")},true)
	outfits[2].merge({"tunic":true,"chest":"chestplate","padding_layer":"gambeson","mail_layer":"mail","surcoat":true,"cape":"cape","right_arm":"sword","left_arm":"shield"},true)
	var clothing_ok:=true
	for i in outfits.size():
		for h in range(8):
			for model in [human,dog]:
				model.look=outfits[i].duplicate(true)
				if model==dog:model.look.cynocephalus=true
				for pair in [["Idle",0],["Walk",2],["Walk",6],["Guard",3],["Jump",0],["Sit",0],["Pray",0],["SitDown",4],["StandUp",4],["Fall",7]]:
					model.render(pair[0],pair[1],h)
					clothing_ok=clothing_ok and perfectly_registered(model)
				model.render("Idle",0,h)
				var crop:Image=model.pixels.get_region(Rect2i(Rig.ANCHOR-Vector2i(23,46),Vector2i(48,50)))
				crop.resize(96,100,Image.INTERPOLATE_NEAREST)
				sheet.blend_rect(crop,Rect2i(Vector2i.ZERO,crop.get_size()),Vector2i(h*96,(i*2+int(model==dog))*100))
	check(clothing_ok,"All eight headings across bare, clothed, caped and layered plate rigs retain native pigment/material registration in idle, attack preparation, walk, jump, resting and fall")
	var sheet_path:=OS.get_temp_dir().path_join("cynocephalus-height-turnaround.png")
	check(sheet.save_png(sheet_path)==OK,"Wrote actual native character comparison: "+sheet_path)
	# Full attack contact is unchanged for the raised shoulders: keep the
	# physical canonical wrist and sweep registered while only body height
	# differs. Jabs derive their own mask from actual current grip/tip.
	var attacks_ok:=true
	var same_sweep:=true
	for weapon in ["sword","mace","spear","halberd","battle_axe","torch"]:
		for left in [false,true]:
			var look:Dictionary=outfits[2].duplicate(true)
			look.right_arm="shield" if left else weapon
			look.left_arm=weapon if left else "shield"
			human.look=look.duplicate(true)
			dog.look=look.duplicate(true)
			dog.look.cynocephalus=true
			for h in range(8):
				var clip:="FallCut" if weapon in ["mace","battle_axe","torch"] else "Across"
				for frame in [0,6,13]:
					dog.render(clip,frame,h,.1)
					attacks_ok=attacks_ok and perfectly_registered(dog)
					if frame==6:
						human.render(clip,frame,h,.1)
						same_sweep=same_sweep and human.strike_grip.is_equal_approx(dog.strike_grip) and human.spark.get_data()==dog.spark.get_data()
				if weapon in ["sword","spear","halberd"]:
					dog.render("AirJab",6,h,.1)
					attacks_ok=attacks_ok and perfectly_registered(dog) and dog.spark.get_used_rect().has_area()
	check(attacks_ok,"Every weapon and both-handed grip orders retain native coverage and actual air-jab ink in eight headings")
	check(same_sweep,"Raised shoulder poses retain the exact physical canonical cut path and matching native damage ink")
	# Keep shared anatomical pages separate from the human counterpart even
	# when the dark-brown skin and clothes are identical.
	human.look=outfits[2].duplicate(true)
	human.render("Walk",3,2)
	var before:=human.pixels.get_data()
	dog.look=human.look.duplicate(true)
	dog.look.cynocephalus=true
	dog.render("Walk",3,2)
	var after_dog:=dog.pixels.get_data()
	human.render("Idle",0,2)
	human.render("Walk",3,2)
	check(before==human.pixels.get_data() and before!=after_dog,"Shared caches retain distinct human/dog geometry without leaking taller anatomy")
	print("Cynocephalus height audit: ",checks," checks, ",failures," failures")
	quit(failures)
