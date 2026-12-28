extends RefCounted

## Data-only authored settlement loader. No art is loaded when the main
## menu or the World Map imports this script. Coordinates in the manifest
## are the game's projected world units; all source sprite anchors are
## native pixels at the same two-world-unit pitch as the Wardrobe.
const NATIVE_PITCH:=2.
const VERSION:=1
const ROOT:="res://art/settlements/"
static var manifests:Dictionary={}
const EDIT_ROOT:="user://settlement_editor/"
static var edit_root:=EDIT_ROOT

static func override_path(mode:String)->String:return edit_root+mode+".json"

static func invalidate(mode:String)->void:manifests.erase(mode)

static func verifying_authored()->bool:
	return edit_root==EDIT_ROOT and OS.get_environment("KNIGHTGAME_VERIFY_SETTLEMENTS")=="1"

static func path_for(mode:String,path:String)->String:
	if path.begins_with("res://") or path.begins_with("user://"):return path.simplify_path()
	return (ROOT+mode+"/"+path).simplify_path()

static func read_raw(mode:String,authored:=false)->Dictionary:
	if mode not in ["town","village","monastery"]:return {}
	var filename:=ROOT+mode+"/layout.json"
	var value:Variant=JSON.parse_string(FileAccess.get_file_as_string(filename)) if FileAccess.file_exists(filename) else null
	if not value is Dictionary or not value.get("objects") is Array or not value.get("landmarks") is Array:return {}
	if mode=="monastery" or authored or verifying_authored():return value
	var override:=override_path(mode)
	if FileAccess.file_exists(override):
		var edited:Variant=JSON.parse_string(FileAccess.get_file_as_string(override))
		if edited is Dictionary and edited.get("schema")==1 and edited.get("mode")==mode and edited.get("layout") is Dictionary:
			var candidate:Dictionary=edited.layout
			# The editor owns only mutable layout data. Reject incomplete or
			# wrong-map manifests without falling into a partially loaded stage.
			if _valid_override(mode,candidate,value):return candidate
	return value

static func _valid_override(mode:String,candidate:Dictionary,original:Dictionary)->bool:
	if candidate.get("extent")!=original.get("extent") or candidate.get("walk_bounds")!=original.get("walk_bounds"):return false
	for field:String in ["objects","landmarks","ground_tiles","resident_spawns"]:
		if not candidate.get(field) is Array:return false
	if not vector(candidate.get("entry"),Vector2.INF).is_finite():return false
	if candidate.landmarks.size()!=original.landmarks.size() or candidate.ground_tiles.size()!=original.ground_tiles.size():return false
	var ids:Dictionary={}
	for object:Variant in candidate.objects:
		if not object is Dictionary or not object.get("id") is String or not object.get("texture") is String or ids.has(object.id):return false
		if not vector(object.get("at"),Vector2.INF).is_finite() or not rect(object.get("rect")).has_area() or not object.get("collision") is Array:return false
		var texture:=path_for(mode,String(object.texture))
		if not FileAccess.file_exists(texture) and not ResourceLoader.exists(texture):return false
		ids[object.id]=true
	for i in candidate.landmarks.size():
		var marker:Variant=candidate.landmarks[i]
		var prior:Dictionary=original.landmarks[i]
		if not marker is Dictionary or marker.get("destination")!=prior.get("destination") or marker.get("object_id","")!=prior.get("object_id",""):return false
		if not String(marker.get("object_id","")).is_empty() and not ids.has(marker.object_id):return false
		if not vector(marker.get("position"),Vector2.INF).is_finite():return false
	for i in candidate.ground_tiles.size():
		var tile:Variant=candidate.ground_tiles[i]
		if not tile is Dictionary or tile.get("rect")!=original.ground_tiles[i].get("rect"):return false
		var path:=path_for(mode,String(tile.get("file","")))
		if not FileAccess.file_exists(path) and not ResourceLoader.exists(path):return false
	return true

static func vector(values:Variant,fallback:=Vector2.ZERO)->Vector2:
	if values is Array and values.size()>=2:return Vector2(float(values[0]),float(values[1]))
	return fallback

static func rect(values:Variant)->Rect2:
	if values is Array and values.size()>=4:return Rect2(float(values[0]),float(values[1]),float(values[2]),float(values[3]))
	return Rect2()

static func read(mode:String)->Dictionary:
	if mode not in ["town","village","monastery"]:return {}
	if manifests.has(mode):return manifests[mode]
	var value:=read_raw(mode)
	if value.is_empty():return {}
	var extent:=vector(value.get("extent"))
	if extent.x<=0. or extent.y<=0.:return {}
	var walk:=rect(value.get("walk_bounds"))
	if not walk.has_area():walk=Rect2(Vector2.ZERO,extent)
	var result:Dictionary={"extent":extent,"walk_bounds":walk,"entry":vector(value.get("entry"),walk.get_center()),"objects":[],"landmarks":[],"ground_tiles":[],"drain_flow":[],"obstacles":[],"by_id":{},"test_entry":vector(value.get("test_entry"),Vector2.INF),"test_area":rect(value.get("test_area")),"resident_spawns":[]}
	for record:Dictionary in value.get("ground_tiles",[]):
		var box:=rect(record.get("rect"))
		if box.has_area():result.ground_tiles.append({"path":path_for(mode,String(record.file)),"rect":box})
	for record:Dictionary in value.get("drain_flow",[]):
		var box:=rect(record.get("rect"))
		var count:=int(record.get("frames",0))
		var fps:=float(record.get("fps",0.))
		if box.has_area() and count>1 and fps>0.:
			result.drain_flow.append({"path":path_for(mode,String(record.file)),"rect":box,"frames":count,"fps":fps})
	for record:Dictionary in value.objects:
		var at:=vector(record.get("at"))
		var anchor:=vector(record.get("anchor"))
		var bounds:=rect(record.get("bounds"))
		var draw_rect:=rect(record.get("rect"))
		if not draw_rect.has_area():
			var native_size:=vector(record.get("size"))
			if native_size.x>0. and native_size.y>0.:draw_rect=Rect2(at-anchor*NATIVE_PITCH,native_size*NATIVE_PITCH)
		var object:Dictionary={"id":String(record.id),"path":path_for(mode,String(record.texture)),"at":at,"anchor":anchor,"bounds":bounds,"rect":draw_rect,"sort_y":float(record.get("sort_y",bounds.end.y if bounds.has_area() else at.y)),"occlude":bool(record.get("occlude",false))}
		if record.has("texture_region"):object.texture_region=rect(record.texture_region)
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
