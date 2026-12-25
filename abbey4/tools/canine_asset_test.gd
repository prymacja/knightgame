extends SceneTree
## Native atlas registration and anatomy/turnaround regression; no preview-only
## assets involved. The normal Studio/arena integration is audited separately.
const NAMES=["wolf","wolf_brown","wolf_black","wolf_white","dog","dog_brown","dog_black","dog_white","dog_blond"]
const CLIPS={"Idle":Vector2i(0,8),"Walk":Vector2i(8,12),"Strike":Vector2i(20,12),"Recoil":Vector2i(32,4),"Fall":Vector2i(36,8),"Bow":Vector2i(44,8),"Play":Vector2i(52,12),"StalkLeft":Vector2i(64,12),"StalkRight":Vector2i(76,12),"Leap":Vector2i(88,12),"Idle Yawn":Vector2i(100,16)}
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(what)
	else:print("PASS ",what)
func connected(art:Image,box:Rect2i)->bool:
	var occupied:Dictionary={}
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			if art.get_pixel(x,y).a>.5:occupied[Vector2i(x,y)]=true
	if occupied.is_empty():return false
	var queue:Array=[occupied.keys()[0]]
	occupied.erase(queue[0])
	var index:=0
	while index<queue.size():
		for y in range(-1,2):
			for x in range(-1,2):
				var p:Vector2i=queue[index]+Vector2i(x,y)
				if occupied.has(p):occupied.erase(p);queue.append(p)
		index+=1
	# The anatomical mesh should leave no detached part (two or more pixels).
	return occupied.is_empty()
func run()->void:
	var family_masks:Dictionary={}
	for name:String in NAMES:
		var base:="res://art/"+name+"_turn"
		var tex:Texture2D=load(base+".png")
		var spec:Texture2D=load(base+"_spec.png")
		var palette:Texture2D=load(base+"_palette.png")
		var meta:Resource=load(base+".tres")
		if tex==null or spec==null or palette==null or meta==null:
			check(false,name+" missing required art");continue
		var image:=tex.get_image();var material:=spec.get_image();var pal:=palette.get_image()
		var cells:Array[Rect2i]=meta.get_meta("cells")
		var anchors:PackedVector2Array=meta.get_meta("anchors")
		check(meta.get_meta("clips")==CLIPS and meta.get_meta("directions")==8 and cells.size()==928 and anchors.size()==928,name+" clip order / eight heading frame count")
		var register:=true;var anatomy:=true;var eyes_ok:=true;var seen:Dictionary={}
		for i in cells.size():
			var box:=cells[i];var crop:=image.get_region(box);var m:=material.get_region(box);var t:=pal.get_region(box)
			var used:=crop.get_used_rect();register=register and crop.get_size()==Vector2i(64,64) and anchors[i]==Vector2(32,40) and used.position.x>=1 and used.position.y>=1 and used.end.x<=63 and used.end.y<=63 and used.has_area() and used==m.get_used_rect() and used==t.get_used_rect()
			var pixels:=crop.get_data();var materials:=m.get_data();var tags:=t.get_data()
			for j in range(3,pixels.size(),4):
				if pixels[j]!=materials[j] or pixels[j]!=tags[j]:register=false;break
				if pixels[j]>0 and tags[j-3] not in [1,2,3]:register=false;break
			if name in ["wolf","dog"] or i<8:anatomy=anatomy and connected(crop,used)
			if i<8:
				seen[hash(pixels)]=true
				var eye_count:=0;var bad_eye:=false
				for j in range(0,tags.size(),4):
					if tags[j+3]==0 or tags[j]!=2:continue
					eye_count+=1
					if name.begins_with("wolf") and not (pixels[j]>pixels[j+1]*2 and pixels[j]>pixels[j+2]*2):bad_eye=true
					if name.begins_with("dog") and pixels[j]>pixels[j+1]*2.5 and pixels[j]>pixels[j+2]*2.5:bad_eye=true
				eyes_ok=eyes_ok and not bad_eye and (eye_count>0 or i in [5,6,7])
			# Every variant keeps the same silhouette and registered material.
			var family:=name.get_slice("_",0)
			if name==family:
				if not family_masks.has(family):family_masks[family]=[]
				family_masks[family].append(materials)
			else:register=register and family_masks[family][i]==materials
		check(register,name+" all 928 pigment/material/palette frames match, transparent padding and ground anchor")
		check(seen.size()==8 and anatomy,name+" all eight distinct idle directions and connected tested poses")
		check(eyes_ok,name+" visible eyes use intended species color, rear eye may be occluded")
	print("Canine asset audit: ",checks," checks, ",failures," failures")
	quit(failures)
