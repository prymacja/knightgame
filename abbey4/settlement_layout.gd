extends RefCounted

## Data-only authored settlement loader. No art is loaded when the main
## menu or the World Map imports this script. Coordinates in the manifest
## are the game's projected world units; all source sprite anchors are
## native pixels at the same two-world-unit pitch as the Wardrobe.
const NATIVE_PITCH:=2.
const VERSION:=1
const ROOT:="res://art/settlements/"
static var manifests:Dictionary={}

static func vector(values:Variant,fallback:=Vector2.ZERO)->Vector2:
	if values is Array and values.size()>=2:return Vector2(float(values[0]),float(values[1]))
	return fallback

static func rect(values:Variant)->Rect2:
	if values is Array and values.size()>=4:return Rect2(float(values[0]),float(values[1]),float(values[2]),float(values[3]))
	return Rect2()

static func read(mode:String)->Dictionary:
	if mode not in ["town","village"]:return {}
	if manifests.has(mode):return manifests[mode]
	var folder:=ROOT+mode+"/"
	var filename:=folder+"layout.json"
	if not FileAccess.file_exists(filename):return {}
	var value:Variant=JSON.parse_string(FileAccess.get_file_as_string(filename))
	if not value is Dictionary or not value.get("objects") is Array or not value.get("landmarks") is Array:return {}
	var extent:=vector(value.get("extent"))
	if extent.x<=0. or extent.y<=0.:return {}
	var walk:=rect(value.get("walk_bounds"))
	if not walk.has_area():walk=Rect2(Vector2.ZERO,extent)
	var result:Dictionary={"extent":extent,"walk_bounds":walk,"entry":vector(value.get("entry"),walk.get_center()),"objects":[],"landmarks":[],"ground_tiles":[],"drain_flow":[],"obstacles":[],"by_id":{},"test_entry":vector(value.get("test_entry"),Vector2.INF),"test_area":rect(value.get("test_area")),"resident_spawns":[]}
	for record:Dictionary in value.get("ground_tiles",[]):
		var box:=rect(record.get("rect"))
		if box.has_area():result.ground_tiles.append({"path":(folder+String(record.file)).simplify_path(),"rect":box})
	for record:Dictionary in value.get("drain_flow",[]):
		var box:=rect(record.get("rect"))
		var count:=int(record.get("frames",0))
		var fps:=float(record.get("fps",0.))
		if box.has_area() and count>1 and fps>0.:
			result.drain_flow.append({"path":(folder+String(record.file)).simplify_path(),"rect":box,"frames":count,"fps":fps})
	for record:Dictionary in value.objects:
		var at:=vector(record.get("at"))
		var anchor:=vector(record.get("anchor"))
		var bounds:=rect(record.get("bounds"))
		var draw_rect:=rect(record.get("rect"))
		if not draw_rect.has_area():
			var native_size:=vector(record.get("size"))
			if native_size.x>0. and native_size.y>0.:draw_rect=Rect2(at-anchor*NATIVE_PITCH,native_size*NATIVE_PITCH)
		var object:Dictionary={"id":String(record.id),"path":(folder+String(record.texture)).simplify_path(),"at":at,"anchor":anchor,"bounds":bounds,"rect":draw_rect,"sort_y":float(record.get("sort_y",bounds.end.y if bounds.has_area() else at.y)),"occlude":bool(record.get("occlude",false))}
		result.objects.append(object)
		result.by_id[object.id]=object
		for footprint:Variant in record.get("collision",[]):
			var box:=rect(footprint)
			if box.has_area():result.obstacles.append(box)
	for record:Dictionary in value.landmarks:
		var at:=vector(record.get("position"))
		result.landmarks.append({"destination":String(record.destination),"label":String(record.label),"position":at,"approach":vector(record.get("approach"),at),"object_id":String(record.get("object_id",""))})
	for coordinate:Variant in value.get("resident_spawns",[]):result.resident_spawns.append(vector(coordinate))
	manifests[mode]=result
	return result

static func entry(mode:String,test:=false)->Vector2:
	var data:=read(mode)
	if data.is_empty():return Vector2.INF
	if test and Vector2(data.test_entry).is_finite():return data.test_entry
	return data.entry

static func service(mode:String,destination:String)->Vector2:
	for site:Dictionary in read(mode).get("landmarks",[]):
		if site.destination==destination:return site.approach
	return Vector2.INF
