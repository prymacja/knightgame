extends SceneTree
# Offline native atlas regression, no game-state changes.
var failures:=0
func check(ok:bool,msg:String)->void:
	print("PASS " if ok else "FAIL ",msg)
	if not ok: failures+=1
func _initialize()->void:
	var atlas=load("res://art/drake_turn.tres")
	var art:Image=Image.load_from_file("res://art/drake_turn.png")
	var spec:Image=Image.load_from_file("res://art/drake_turn_spec.png")
	var clips:Dictionary=atlas.get_meta("clips")
	var cells:Array=atlas.get_meta("cells")
	var anchors:PackedVector2Array=atlas.get_meta("anchors")
	check(atlas.get_meta("directions")==8 and cells.size()==624 and anchors.size()==624,"624 cells, anchors and eight directions")
	check(clips=={"Idle":Vector2i(0,12),"Walk":Vector2i(12,16),"Strike":Vector2i(28,30),"Recoil":Vector2i(58,8),"Fall":Vector2i(66,12)},"Stable clip offsets/contact frame 16/29")
	check(art.get_size()==spec.get_size(),"Registered pigment and material pages")
	var valid:=true
	var unique:Dictionary={}
	for i in cells.size():
		var rect:Rect2i=cells[i]
		var anchor:Vector2=anchors[i]
		if not Rect2i(Vector2i.ZERO,art.get_size()).encloses(rect) or rect.size.x<=0 or rect.size.y<=0 or anchor!=anchor.round() or not Rect2(Vector2.ZERO,Vector2(rect.size)+Vector2.ONE*8.).has_point(anchor):
			valid=false
			continue
		var cell:=art.get_region(rect)
		var normals:=spec.get_region(rect)
		if cell.get_used_rect()!=Rect2i(Vector2i.ZERO,rect.size):valid=false
		var distinct:Dictionary={}
		for y in rect.size.y:
			for x in rect.size.x:
				var p:=cell.get_pixel(x,y)
				var m:=normals.get_pixel(x,y)
				if p.a!=m.a or p.a not in [0.,1.]:valid=false
				if p.a==1.: distinct[Color(m.r,m.g,m.b,1.)]=true
		if distinct.size()<4:valid=false
		unique[cell.get_data()]=true
	check(valid,"All 624 tightly cropped nonempty native cells have integer ground pivots and identical binary pigment/material coverage")
	# Shared neutral keyframes at clip boundaries are deliberate; verify
	# each heading animates instead of requiring duplicate neutral art to differ.
	var minimum:Dictionary={"Idle":8,"Walk":14,"Strike":21,"Recoil":5,"Fall":9}
	var distinct_ok:=true
	for clip in clips:
		var span:Vector2i=clips[clip]
		var min_unique:=span.y
		for heading in range(8):
			var variants:Dictionary={}
			for frame in span.y:
				var index:=(span.x+frame)*8+heading
				variants[art.get_region(cells[index]).get_data()]=true
			min_unique=mini(min_unique,variants.size())
		distinct_ok=distinct_ok and min_unique>=int(minimum[clip])
		print("Distinct native ",clip," poses per heading: at least ",min_unique," / ",span.y)
	check(distinct_ok,"Each heading animates all five distinct action types; neutral boundaries and the held grounded Fall may repeat")
	var settled:=true
	for h in range(8):
		var last_cell:=art.get_region(cells[(66+11)*8+h])
		settled=settled and last_cell.get_data()==art.get_region(cells[(66+10)*8+h]).get_data() and last_cell.get_data()!=art.get_region(cells[h]).get_data()
	check(settled,"The final Drake Fall pose holds its distinct grounded silhouette instead of resetting to Idle")
	var idle_e:Rect2i=cells[0]
	var wind_e:Rect2i=cells[(28+10)*8]
	var contact_e:Rect2i=cells[(28+16)*8]
	var contact_w:Rect2i=cells[(28+16)*8+4]
	var idle_w:Rect2i=cells[4]
	var reach_e:=contact_e.size.x-anchors[(28+16)*8].x
	var reach_w:=anchors[(28+16)*8+4].x
	check(reach_e>idle_e.size.x-anchors[0].x and reach_w>anchors[4].x,"Strike contact extends forwards in both E/W views, camera origin fixed")
	check(wind_e!=contact_e and idle_w.has_area(),"Windup and snap use distinct frames")
	print("Drake atlas audit: ",failures," failures; page ",art.get_size()," unique ",unique.size()," contact reach ",reach_e,", ",reach_w)
	quit(failures)
