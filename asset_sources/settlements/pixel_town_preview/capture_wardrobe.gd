extends SceneTree
# Diagnostic only. Exports actual unchanged game pigment frames at native
# pitch and their existing ground anchors. No saves, scene or UI changes.
const Male=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const Contact=preload("res://actor_contact_shadow.gd")
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var args=OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Provide an absolute temporary output directory after --")
		quit(2)
		return
	var out=args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var catalog:Dictionary={}
	for i in range(7):
		var rig:Variant=Male.new() if i<5 else Female.new()
		if i<4:
			rig.look.merge({"tunic":true,"chest":"","head":"","right_arm":"","left_arm":"","hair":true,"beard":i%2==0,"cloth":Color(["74694a","51664e","754b3a","5b6270"][i]),"hood":"hood_down" if i==1 else "","garment":"fine_tunic" if i==3 else ""},true)
		elif i==4:
			rig.look.merge({"head":"nasal","surcoat":true,"cloth":Color("67533f"),"crest":""},true)
		else:
			rig.look.merge({"cloth":Color(["726343","59586c"][i-5]),"garment":"fine_dress" if i==6 else "medieval_dress","veil":i==5},true)
		for heading in range(8):
			rig.render("Idle",0,heading,0.)
			var used:Rect2i=rig.pixels.get_used_rect()
			var pic:Image=rig.pixels.get_region(used)
			var key="%d_%d"%[i,heading]
			var a:Vector2i=rig.ANCHOR-used.position
			if pic.save_png(out.path_join(key+".png"))!=OK:
				printerr("Cannot save "+key)
				quit(3)
				return
			catalog[key]={"file":key+".png","anchor":[a.x,a.y],"size":[used.size.x,used.size.y]}
	for shadow in [["contact_player.png",Contact.PLAYER_SIZE],["contact_follower.png",Contact.FOLLOWER_SIZE]]:
		if Contact.mask(shadow[1]).save_png(out.path_join(shadow[0]))!=OK:
			printerr("Cannot save existing contact mask")
			quit(4)
			return
	var f=FileAccess.open(out.path_join("wardrobe.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(catalog,"  "))
	print("Exported ",catalog.size()," actual Wardrobe native frames")
	quit(0)
