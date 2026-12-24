extends SceneTree

var checks := 0
var failures := 0

func check(ok:bool, message:String)->void:
	checks += 1
	if not ok:
		failures += 1
		printerr(message)

func _initialize()->void:
	call_deferred("_test")

func _test()->void:
	for kind:String in ["bear","boar"]:
		var stem := "res://art/%s_turn" % kind
		var metadata:Resource=load(stem+".tres")
		var atlas:Image=load(stem+".png").get_image()
		var spec:Image=load(stem+"_spec.png").get_image()
		var palette:Image=load(stem+"_palette.png").get_image()
		var mask:BitMap=load(stem+"_hit_mask.res")
		check(metadata.get_meta("directions")==8,kind+" eight directions")
		check(atlas.get_size()==spec.get_size() and atlas.get_size()==palette.get_size() and atlas.get_size()==mask.get_size(),kind+" maps registered")
		var clips:Dictionary=metadata.get_meta("clips")
		var cells:Array=metadata.get_meta("cells")
		var anchors:PackedVector2Array=metadata.get_meta("anchors")
		check(clips=={"Idle":Vector2i(0,8),"Walk":Vector2i(8,12),"Strike":Vector2i(20,12),"Recoil":Vector2i(32,6),"Fall":Vector2i(38,10)},kind+" clip offsets/contact phase")
		check(cells.size()==384 and anchors.size()==384,kind+" complete frame index")
		var opaque_counts:PackedInt32Array=[]
		var tags:Dictionary={}
		var same:=true
		var no_clip:=true
		var all_nonempty:=true
		var unique:Dictionary={}
		for i:int in cells.size():
			var rect:Rect2i=cells[i]
			var pigment:Image=atlas.get_region(rect)
			var material:Image=spec.get_region(rect)
			var ids:Image=palette.get_region(rect)
			var p:=pigment.get_data()
			var m:=material.get_data()
			var t:=ids.get_data()
			var count:=0
			for y:int in rect.size.y:
				for x:int in rect.size.x:
					var j:=(y*rect.size.x+x)*4
					var a:=p[j+3]
					if a!=m[j+3] or a!=t[j+3] or (a>0)!=mask.get_bit(rect.position.x+x,rect.position.y+y): same=false
					if a>0:
						count+=1
						tags[t[j]]=true
						if x==0 or y==0 or x==rect.size.x-1 or y==rect.size.y-1: no_clip=false
			opaque_counts.append(count)
			all_nonempty=all_nonempty and count>100 and anchors[i]==Vector2(40,55)
			unique[hash(p)]=true
		check(same,kind+" exact color/material/palette/hit-mask coverage")
		check(no_clip,kind+" transparent borders across all poses")
		check(all_nonempty,kind+" no empty pose, shared fixed anchor")
		check(tags.has(1) and tags.has(2) and tags.has(3),kind+" material regions represented")
		check(unique.size()>270,kind+" meaningful directional/animation changes")
		for h:int in 8:
			var base:Image=atlas.get_region(cells[h])
			var contact:Image=atlas.get_region(cells[26*8+h])
			var finish:Image=atlas.get_region(cells[31*8+h])
			var recoil:Image=atlas.get_region(cells[37*8+h])
			check(base.get_data()!=contact.get_data(),kind+" contact differs " + str(h))
			check(base.get_data()==finish.get_data() and base.get_data()==recoil.get_data(),kind+" recovery returns neutral " + str(h))
	print("Woodland beasts art: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
