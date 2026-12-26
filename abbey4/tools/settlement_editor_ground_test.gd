extends SceneTree
## Native texture/solar proof independent of the UI/model. Run with:
## godot --headless --path abbey4 --script res://tools/settlement_editor_ground_test.gd
const Ground=preload("res://settlement_editor_ground.gd")
var failures:=0
var checks:=0
func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures+=1;printerr("FAIL: ",label)
func _initialize()->void:
	call_deferred("_run")
func _bytes(ground:RefCounted)->Array:
	var out:Array=[]
	for t:Dictionary in ground.tiles:out.append(t.image.get_data())
	return out
func _flows(ground:RefCounted)->Array:
	var out:Array=[]
	for f:Dictionary in ground.flows:out.append(f.image.get_data())
	return out
func _run()->void:
	var path:="res://art/settlements/editor/catalog.json"
	var args:=OS.get_cmdline_user_args()
	if args.size()>0:path=args[0]
	var catalog:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not catalog is Dictionary:printerr("Missing actual editor catalog");quit(1);return
	var modes:=["town","village"] if args.size()<2 else [args[1]]
	for mode:String in modes:
		var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://art/settlements/"+mode+"/layout.json"))
		var g=Ground.new()
		var start:=Time.get_ticks_msec()
		if not g.init(mode,data,catalog):check(false,mode+" "+g.last_error);continue
		print(mode," initialized ",Time.get_ticks_msec()-start,"ms")
		var before:=_bytes(g);var before_water:=_flows(g)
		# Force a complete independent rebuild. Opening alone intentionally
		# preserves original texture, so this catches source/mask drift.
		g._mark(Rect2i(Vector2i.ZERO,g.extent));start=Time.get_ticks_msec();g.compose_dirty()
		var after:=_bytes(g);var mismatches:=0
		for i in before.size():
			if before[i]!=after[i]:
				mismatches+=1
				var diff:=0;var max_delta:=0
				for j in before[i].size():
					if before[i][j]!=after[i][j]:diff+=1;max_delta=maxi(max_delta,absi(before[i][j]-after[i][j]))
				print(mode," tile ",i," mismatched RGB bytes=",diff," max delta=",max_delta)
		check(mismatches==0,mode+" full independent solar recomposition exactly equals shipped native RGB bytes")
		check(before_water==_flows(g),mode+" regenerated animated water bytes equal production")
		print(mode," full shadow rebuild ",Time.get_ticks_msec()-start,"ms")
		var objects:Array=data.objects.duplicate(true)
		var first:Dictionary=objects.pop_front()
		g.set_objects(objects);g.compose_dirty()
		check(_bytes(g)!=before,mode+" delete actor clears its old ground shadow")
		g.set_objects(data.objects);g.compose_dirty()
		check(_bytes(g)==before,mode+" restore actor shadow exact; overlap does not double darken")
		# A live stroke across a real chunk edge. Replay the exact first dab
		# and all swept segments, then reset and compare all map tiles.
		var points:Array=[[1000.,650.],[1048.,660.],[1100.,688.]]
		var history:Array=[{"material":"setts","width":88.,"points":points}]
		start=Time.get_ticks_msec()
		g.stroke(Vector2(1000,650),Vector2(1000,650),"setts",88.)
		g.stroke(Vector2(1000,650),Vector2(1048,660),"setts",88.)
		g.stroke(Vector2(1048,660),Vector2(1100,688),"setts",88.)
		g.compose_dirty()
		var live:=_bytes(g)
		print(mode," brush / compose ",Time.get_ticks_msec()-start,"ms for three swept segments")
		check(live!=before,mode+" brush changed actual native pigment")
		g.reset_strokes(history);g.compose_dirty()
		check(_bytes(g)==live,mode+" exact live preview / history replay")
		g.reset_strokes([]);g.compose_dirty()
		check(_bytes(g)==before,mode+" undo restores byte-exact original ground")
		g.reset_strokes(history);g.compose_dirty()
		var export_layout:=data.duplicate(true)
		var folder:="user://editor_ground_test_%s"%mode
		check(g.export(folder,export_layout),mode+" export success")
		for i in export_layout.ground_tiles.size():
			var r:Dictionary=export_layout.ground_tiles[i]
			var im:Image=Ground._image(r.file,Image.FORMAT_RGB8)
			check(im!=null and im.get_data()==g.tiles[i].image.get_data(),mode+" exact exported tile "+str(i))
	print("Settlement editor ground: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
