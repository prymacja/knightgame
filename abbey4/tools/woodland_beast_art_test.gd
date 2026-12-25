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

# The ivory tusks share tag 3 with dark hooves. Test the actual rendered
# bright ivory components: both hooks must remain vertically continuous
# through five or more native rows, despite foreshortening and head bob.
func _boar_tusks_readable(p:PackedByteArray,t:PackedByteArray,size:Vector2i)->bool:
	var remaining:Dictionary={}
	for y:int in size.y:
		for x:int in size.x:
			var j:=(y*size.x+x)*4
			if t[j]==3 and p[j]>80 and p[j+3]>0:
				remaining[Vector2i(x,y)]=true
	var heights:Array[int]=[]
	while not remaining.is_empty():
		var seed:Vector2i=remaining.keys()[0]
		remaining.erase(seed)
		var queue:Array[Vector2i]=[seed]
		var lo:=seed.y
		var hi:=seed.y
		while not queue.is_empty():
			var current:Vector2i=queue.pop_back()
			lo=mini(lo,current.y)
			hi=maxi(hi,current.y)
			for dy:int in range(-1,2):
				for dx:int in range(-1,2):
					var neighbor:=current+Vector2i(dx,dy)
					if remaining.erase(neighbor):queue.append(neighbor)
		heights.append(hi-lo+1)
	return heights.size()==2 and heights[0]>=5 and heights[1]>=5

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
		var expected:Dictionary={"Idle":Vector2i(0,8),"Walk":Vector2i(8,12),"Strike":Vector2i(20,12),"Recoil":Vector2i(32,6),"Fall":Vector2i(38,10)}
		expected["Idle Yawn" if kind=="bear" else "Idle Root"]=Vector2i(48,16 if kind=="bear" else 20)
		check(clips==expected,kind+" original contact offsets plus additive idle")
		var expected_count:=512 if kind=="bear" else 544
		check(cells.size()==expected_count and anchors.size()==expected_count,kind+" complete frame index")
		var opaque_counts:PackedInt32Array=[]
		var tags:Dictionary={}
		var same:=true
		var no_clip:=true
		var all_nonempty:=true
		var unique:Dictionary={}
		var tusks_readable:=true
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
			all_nonempty=all_nonempty and count>100 and anchors[i]==(Vector2(48,70) if kind=="bear" else Vector2(40,55))
			unique[hash(p)]=true
			if kind=="boar" and i<38*8:
				tusks_readable=tusks_readable and _boar_tusks_readable(p,t,rect.size)
		check(same,kind+" exact color/material/palette/hit-mask coverage")
		check(no_clip,kind+" transparent borders across all poses")
		check(all_nonempty,kind+" no empty pose, shared fixed anchor")
		check(tags.has(1) and tags.has(2) and tags.has(3),kind+" material regions represented")
		check(unique.size()>270,kind+" meaningful directional/animation changes")
		if kind=="boar":check(tusks_readable,"Two continuous five-row upward tusks through all 304 standing boar poses")
		for h:int in 8:
			var base:Image=atlas.get_region(cells[h])
			var contact:Image=atlas.get_region(cells[26*8+h])
			var finish:Image=atlas.get_region(cells[31*8+h])
			var recoil:Image=atlas.get_region(cells[37*8+h])
			check(base.get_data()!=contact.get_data(),kind+" contact differs " + str(h))
			check(base.get_data()==finish.get_data() and base.get_data()==recoil.get_data(),kind+" recovery returns neutral " + str(h))
	print("Woodland beasts art: %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
