extends SceneTree
const Rig=preload("res://wardrobe.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	if not ok:
		failures+=1
		push_error(message)
func _initialize()->void:
	run.call_deferred()

# The far elbow needs an opaque body pixel in its actual render layer
# (the far arm is painted first). Check the articulated part cache rather
# than mistaking a visible near forearm or sword grip for the elbow.
func chest_covers(rig,point:Vector2i)->bool:
	for id in rig.sheets:
		if not (id.begins_with("surcoat") or id.begins_with("plate@")): continue
		var page=rig.sheets[id]
		if not page.frames.has(rig.key): continue
		var entry:Array=page.frames[rig.key]
		var at:Vector2i=entry[0].position+point-entry[1]
		if entry[0].has_point(at) and page.ink.get_pixelv(at).a>.99: return true
	return false

func run()->void:
	var poses:=0
	var proof:=Image.create_empty(4*76,2*100,false,Image.FORMAT_RGBA8)
	proof.fill(Color("191711"))
	for right in [false,true]:
		for kind in ["shield","wooden_shield"]:
			for coat in [false,true]:
				var rig:=Rig.new()
				rig.look.crest="cross"
				rig.look.right_arm=kind if right else "sword"
				rig.look.left_arm="sword" if right else kind
				rig.look.surcoat=coat
				for clip in ["Idle","Guard","Walk"]:
					for frame in rig.CLIPS[clip]:
						rig.render(clip,frame,5)
						var dx:float=rig.j.shield.x-rig.j.torso.x
						var expected:float=(7. if clip=="Guard" else 2.) if right else (-9. if clip=="Guard" else -10.)
						check(absf(dx-expected)<.01,"Northwest shield offset")
						var elbow:Vector2i=rig.ANCHOR+Vector2i((rig.j.torso+Vector2(-1. if right else 1.,3.)).round())
						check(chest_covers(rig,elbow),"Far right elbow is outside the chest mask")
						check(rig.pixels.get_used_rect().has_area(),"Missing northwest pose")
						poses+=1
						if kind=="shield" and clip!="Walk" and frame==0:
							var col:int=2*int(coat)+int(clip=="Guard")
							proof.blend_rect(rig.fine_pixels(),Rect2i(106,84,76,100),Vector2i(col*76,int(right)*100))
	# A mirrored northeast can share a canonical frame index with NW.
	# Switching equipment hands on the same live rig must not recycle a
	# north-west-specific elbow or shield grip into another heading.
	for coat in [false,true]:
		for clip in ["Idle","Guard"]:
			for first_right in [false,true]:
				var reused:=Rig.new()
				reused.look.crest="cross"
				reused.look.surcoat=coat
				reused.look.right_arm="shield" if first_right else "sword"
				reused.look.left_arm="sword" if first_right else "shield"
				reused.render(clip,0,5)
				var fresh:=Rig.new()
				fresh.look=reused.look.duplicate()
				fresh.look.right_arm="sword" if first_right else "shield"
				fresh.look.left_arm="shield" if first_right else "sword"
				reused.look=fresh.look.duplicate()
				reused.render(clip,0,7)
				fresh.render(clip,0,7)
				check(reused.fine_pixels().get_data()==fresh.fine_pixels().get_data() and reused.relief.get_data()==fresh.relief.get_data(),"NW pose cache leaked through the mirror")
	proof.resize(proof.get_width()*3,proof.get_height()*3,Image.INTERPOLATE_NEAREST)
	proof.save_png(OS.get_temp_dir().path_join("northwest-shields.png"))
	print("Checked ",poses," northwest poses, shield offsets and concealed far elbow. Failures: ",failures)
	quit(failures)
