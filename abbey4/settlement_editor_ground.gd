extends RefCounted
class_name SettlementEditorGround
## Native terrain edit layer. All placement/brush API coordinates are world
## units; each ground/solar mask texel occupies exactly two of those units.
## Source pigment is never flattened with old shadows. The dirty rectangles
## only are rebuilt, then uploaded at native pitch. Unedited tiles keep the
## original production image verbatim.
const ROOT := "res://art/settlements/"
const PITCH := 2.0
const CHUNK := 512

var mode := ""
var extent := Vector2i.ZERO
var tiles: Array[Dictionary] = []
var flows: Array[Dictionary] = []
var materials: Dictionary = {}
var pose_paths: Dictionary = {}
var pose_keys:Dictionary={}
var shadow_cache: Dictionary = {}
var _shadow_atlas_cache:Dictionary={}
var object_shadows: Dictionary = {}
var dirty: Dictionary = {}
var flow_dirty: Dictionary = {}
var source_strokes: Array = []
var _history_dirty:=false
var _shade_lut:=PackedByteArray()
var last_error := ""

static func _vec(v: Variant) -> Vector2:
	if v is Vector2 or v is Vector2i: return Vector2(v)
	if v is Array and v.size() >= 2: return Vector2(float(v[0]), float(v[1]))
	return Vector2.ZERO

static func _rect(v: Variant) -> Rect2i:
	if v is Rect2 or v is Rect2i: return Rect2i(v)
	if v is Array and v.size() >= 4: return Rect2i(int(v[0]),int(v[1]),int(v[2]),int(v[3]))
	return Rect2i()

static func _path(folder: String, filename: String) -> String:
	if filename.begins_with("res://") or filename.begins_with("user://"): return filename.simplify_path()
	return (folder + filename).simplify_path()

static func _image(path: String, format: Image.Format) -> Image:
	var result: Image
	if path.begins_with("res://") and ResourceLoader.exists(path):
		var texture := load(path) as Texture2D
		if texture != null: result = texture.get_image()
	if result == null or result.is_empty(): result = Image.load_from_file(path)
	if result == null or result.is_empty(): return null
	if result.get_format() != format: result.convert(format)
	return result

func init(map_mode: String, raw_layout: Dictionary, catalog: Dictionary) -> bool:
	if map_mode not in ["town","village"]: return false
	mode=map_mode
	_shade_lut.resize(65536)
	for a in 256:
		for b in 256:_shade_lut[a*256+b]=_shaded(b,a)
	extent=Vector2i(_vec(raw_layout.get("extent",[]))/PITCH)
	var folder:=ROOT+"editor_ground/"+mode+"/"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder+"base.json"))
	if not parsed is Dictionary: last_error="Missing editor ground base";return false
	var production: Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+mode+"/layout.json"))
	if not production is Dictionary: return false
	for asset: Dictionary in catalog.get("assets",[]):
		for pose: Dictionary in asset.get("poses",[]):
			var path:=String(pose.get("texture","")).simplify_path()
			pose_keys[String(asset.get("key",""))+":"+str(int(pose.get("rotation",0)))]=pose
			if not path.is_empty(): pose_paths[path]=pose
			for alias: Variant in pose.get("aliases",[]): pose_paths[String(alias).simplify_path()]=pose
			# Shared texture atlases can contain several registered poses.
			if pose.has("texture_region"):
				pose_paths[path+str(_rect(pose.texture_region))]=pose
	for record: Dictionary in parsed.tiles:
		var b:=_rect(record.rect)
		var nr:=Rect2i(Vector2i(b.position/2),Vector2i(b.size/2))
		var base:=_image(folder+String(record.file),Image.FORMAT_RGB8)
		if base == null or base.get_size()!=nr.size:
			last_error="Invalid native editor base";return false
		var index:=tiles.size()
		var prod: Dictionary=production.ground_tiles[index]
		if _rect(prod.rect)!=b: last_error="Ground registration mismatch";return false
		var original_path:=_path(ROOT+mode+"/",prod.file)
		var original:=_image(original_path,Image.FORMAT_RGB8)
		if original==null:return false
		var coverage:=PackedByteArray();coverage.resize(nr.size.x*nr.size.y)
		tiles.append({"rect":nr,"base":base,"pigment":base.duplicate(),"coverage":coverage,"image":original,"texture":ImageTexture.create_from_image(original),"path":original_path,"changed":false,"painted":false})
	for material: String in parsed.materials:
		var im:=_image(folder+String(parsed.materials[material]),Image.FORMAT_RGB8)
		if im==null:return false
		materials[material]={"size":im.get_size(),"rgb":im.get_data()}
	for record: Dictionary in parsed.get("flows",[]):
		var b:=_rect(record.rect)
		var src:=_image(folder+String(record.file),Image.FORMAT_RGBA8)
		if src==null:return false
		var original_path:=_path(ROOT+mode+"/",String(record.file))
		var original:=_image(original_path,Image.FORMAT_RGBA8)
		if original==null:return false
		flows.append({"rect":Rect2i(Vector2i(b.position/2),Vector2i(b.size/2)),"base":src,"image":original,"texture":ImageTexture.create_from_image(original),"path":original_path,"changed":false,"frames":int(record.frames),"fps":float(record.fps)})
	# Starting from the deployed map avoids gratuitous recomposition on open.
	# Establish source placements, then dirty only altered/deleted/added poses.
	object_shadows=_placements(production.objects)
	if not last_error.is_empty():return false
	set_objects(raw_layout.get("objects",[]))
	reset_strokes(raw_layout.get("terrain_strokes",[]))
	compose_dirty()
	return true

func _pose(object: Dictionary) -> Dictionary:
	var path:=_path(ROOT+mode+"/",String(object.get("texture",object.get("path",""))))
	var region:Variant=object.get("texture_region",null)
	if region!=null and pose_paths.has(path+str(_rect(region))):return pose_paths[path+str(_rect(region))]
	var key:=String(object.get("key",""))+":"+str(int(object.get("rotation",0)))
	if not String(object.get("key","")).is_empty() and pose_keys.has(key):return pose_keys[key]
	return pose_paths.get(path,{})

func _placements(objects: Array) -> Dictionary:
	var result:Dictionary={}
	for object: Dictionary in objects:
		var pose:=_pose(object)
		if pose.is_empty():
			last_error="Missing solar pose: "+String(object.get("texture",""));continue
		var path:=String(pose.get("shadow",""))
		if path.is_empty():continue
		var key:=path+str(pose.get("shadow_region",[]))
		if not shadow_cache.has(key):
			var mask:Image=_shadow_atlas_cache.get(path)
			if mask==null:
				mask=_image(path,Image.FORMAT_L8)
				if mask==null: last_error="Missing solar mask: "+path;continue
				if _shadow_atlas_cache.size()>=4:_shadow_atlas_cache.clear()
				_shadow_atlas_cache[path]=mask
			var region:=_rect(pose.get("shadow_region",[]))
			if region.has_area():mask=mask.get_region(region)
			shadow_cache[key]={"size":mask.get_size(),"bytes":mask.get_data()}
		var pos:=Vector2i((_vec(object.get("at",[]))/PITCH).round()-_vec(pose.get("shadow_anchor",[])))
		var data:Dictionary=shadow_cache[key]
		result[String(object.id)]={"rect":Rect2i(pos,data.size),"key":key}
	return result

func set_objects(objects: Array) -> void:
	var newer:=_placements(objects)
	# Compare only compact placement signatures; unchanged objects are not
	# marked dirty. Multiple intersecting masks always form a maximum union.
	for id: String in object_shadows:
		var old:Dictionary=object_shadows[id]
		if not newer.has(id) or newer[id]!=old:_mark(old.rect,true)
	for id: String in newer:
		var fresh:Dictionary=newer[id]
		if not object_shadows.has(id) or fresh!=object_shadows[id]:_mark(fresh.rect,true)
	object_shadows=newer

func _mark(box: Rect2i, include_flow:=true) -> void:
	box=box.intersection(Rect2i(Vector2i.ZERO,extent))
	if not box.has_area():return
	for i in tiles.size():
		var overlap:=box.intersection(tiles[i].rect)
		if overlap.has_area(): dirty[i]=Rect2i(dirty[i]).merge(overlap) if dirty.has(i) else overlap
	if include_flow:
		for i in flows.size():
			if box.intersects(flows[i].rect):flow_dirty[i]=true

static func _hash(x: int,y: int) -> float:
	var n: int=(x*73856093)^(y*19349663)^88721
	n=((n^(n>>13))*1274126177)&0x7fffffff
	return float(n&1023)/1023.

func _edge_noise(x: int,y: int) -> float:
	# Bounded coarser native-cell breakup plus native grit; no event RNG.
	return (_hash(x/4,y/3)-.5)*1.6+(_hash(x,y)-.5)*.8

func stroke(a: Vector2,b: Vector2,material: String,width_world: float) -> void:
	if material!="erase" and not materials.has(material):return
	_history_dirty=true
	var p:Vector2=(a/PITCH).round()
	var q:Vector2=(b/PITCH).round()
	var radial:=clampf(width_world/4.,1.,180.)
	var margin:=radial+3.
	var lo:=Vector2i((p.min(q)-Vector2.ONE*margin).floor())
	var hi:=Vector2i((p.max(q)+Vector2.ONE*margin).ceil())
	var box:=Rect2i(lo,hi-lo+Vector2i.ONE).intersection(Rect2i(Vector2i.ZERO,extent))
	if not box.has_area():return
	# Actual projected road width: ground depth is half horizontal; use
	# metric distance in a flattened ellipse rather than circular stamps.
	var pp:=Vector2(p.x,p.y*2.)
	var qq:=Vector2(q.x,q.y*2.)
	for i in tiles.size():
		var tile:Dictionary=tiles[i]
		var intersection:=box.intersection(tile.rect)
		if not intersection.has_area():continue
		var tile_pos:Vector2i=tile.rect.position
		var sz:Vector2i=tile.rect.size
		var pigment:PackedByteArray=tile.pigment.get_data()
		var original:PackedByteArray=tile.base.get_data()
		var coverage:PackedByteArray=tile.coverage
		var mat:Dictionary=materials.get(material,{})
		var ms:Vector2i=mat.get("size",Vector2i.ONE)
		var rgb:PackedByteArray=mat.get("rgb",PackedByteArray())
		for y in range(intersection.position.y,intersection.end.y):
			for x in range(intersection.position.x,intersection.end.x):
				var point:=Vector2(x,y*2.)
				var foot:=Geometry2D.get_closest_point_to_segment(point,pp,qq)
				var d:=point.distance_to(foot)
				var amount:=clampf((radial-d+_edge_noise(x,y)+1.2)/2.4,0.,1.)
				if amount<=0.:continue
				var index:=((y-tile_pos.y)*sz.x+(x-tile_pos.x))
				var k:=index*3
				if material=="erase":
					for channel in 3:pigment[k+channel]=roundi(lerpf(pigment[k+channel],original[k+channel],amount))
					coverage[index]=roundi(float(coverage[index])*(1.-amount))
				else:
					var src:=((posmod(y,ms.y)*ms.x)+posmod(x,ms.x))*3
					for channel in 3:pigment[k+channel]=roundi(lerpf(pigment[k+channel],rgb[src+channel],amount))
					coverage[index]=maxi(coverage[index],roundi(amount*255.))
		tile.pigment=Image.create_from_data(sz.x,sz.y,false,Image.FORMAT_RGB8,pigment)
		tile.coverage=coverage
		tile.painted=true
		tiles[i]=tile
	_mark(box)

func reset_strokes(strokes: Array) -> void:
	if strokes==source_strokes and not _history_dirty:return
	# Replay from immutable authored pigment only on history/undo/load.
	# Clear previous brush-modified regions, retaining structural edits.
	for i in tiles.size():
		var tile:Dictionary=tiles[i]
		var coverage:PackedByteArray=tile.coverage
		if bool(tile.painted):
			tile.pigment=tile.base.duplicate()
			coverage.fill(0);tile.coverage=coverage;tile.painted=false
			tiles[i]=tile;_mark(tile.rect)
	for record: Dictionary in strokes:
		var pts:Array=record.get("points",[])
		var material:String=record.get("material","")
		var width:float=float(record.get("width",24.))
		if not pts.is_empty():stroke(_vec(pts[0]),_vec(pts[0]),material,width)
		for i in range(1,pts.size()):stroke(_vec(pts[i-1]),_vec(pts[i]),material,width)
	source_strokes=strokes.duplicate(true)
	_history_dirty=false

## The UI has painted precisely the points it just committed to history.
## Acknowledge this on successful append to avoid replay until real undo.
func accept_strokes(strokes:Array)->void:
	source_strokes=strokes.duplicate(true)
	_history_dirty=false

func _solar(box: Rect2i) -> PackedByteArray:
	var result:=PackedByteArray();result.resize(box.size.x*box.size.y)
	for cast: Dictionary in object_shadows.values():
		var cb:Rect2i=cast.rect
		var overlap:=box.intersection(cb)
		if not overlap.has_area():continue
		var mask:PackedByteArray=shadow_cache[cast.key].bytes
		for y in range(overlap.position.y,overlap.end.y):
			var di: int=(y-box.position.y)*box.size.x+overlap.position.x-box.position.x
			var si: int=(y-cb.position.y)*cb.size.x+overlap.position.x-cb.position.x
			for x in overlap.size.x:
				result[di+x]=maxi(result[di+x],mask[si+x])
	return result

static func _shaded(value:int,mask:int)->int:
	# Exact nearest integer: denominator 25500 is even, but numerator
	# parity means any tie is possible. Match numpy's half-to-even.
	# Production numpy float32 multiplication rounds these three half
	# witnesses just above .5. All 65,536 pairs otherwise match integer.
	if mask==250 and value==51:return 37
	if mask==250 and value==255:return 183
	if mask==255 and value==150:return 107
	var numerator:int=value*(25500-29*mask)
	var base:int=numerator/25500
	var remainder:int=numerator%25500
	if remainder>12750 or (remainder==12750 and base%2==1):base+=1
	return base

func compose_dirty() -> void:
	for i: int in dirty:
		var tile:Dictionary=tiles[i]
		var box:Rect2i=dirty[i]
		var mask:=_solar(box)
		var local:=box.position-Vector2i(tile.rect.position)
		var size:Vector2i=tile.rect.size
		var pixels:PackedByteArray=tile.pigment.get_data()
		var image:PackedByteArray=tile.image.get_data()
		for y in box.size.y:
			var p:=((y+local.y)*size.x+local.x)*3
			for x in box.size.x:
				var m:int=mask[y*box.size.x+x]
				for c in 3:image[p+x*3+c]=_shade_lut[m*256+pixels[p+x*3+c]]
		tile.image=Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGB8,image)
		tile.texture.update(tile.image)
		tile.changed=true;tiles[i]=tile
	dirty.clear()
	for i: int in flow_dirty:
		var flow:Dictionary=flows[i]
		var box:Rect2i=flow.rect
		var native_size:=box.size
		var raw:PackedByteArray=flow.base.get_data()
		var shade:=_solar(box)
		for y in native_size.y:
			for x in native_size.x:
				var p:=y*native_size.x+x
				var painted:=_brush_coverage(box.position+Vector2i(x,y))
				for frame in int(flow.frames):
					var k: int=(frame*native_size.x*native_size.y+p)*4
					if raw[k+3]==0:
						# Canonical transparent pixels remain transparent black,
						# including if an import previously added alpha-border RGB.
						raw[k]=0;raw[k+1]=0;raw[k+2]=0;continue
					if painted>0:raw[k+3]=255-painted
					if raw[k+3]==0:
						raw[k]=0;raw[k+1]=0;raw[k+2]=0;continue
					for c in 3:raw[k+c]=_shade_lut[int(shade[p])*256+raw[k+c]]
		flow.image=Image.create_from_data(native_size.x,native_size.y*int(flow.frames),false,Image.FORMAT_RGBA8,raw)
		flow.texture.update(flow.image);flow.changed=true;flows[i]=flow
	flow_dirty.clear()

func _brush_coverage(pos:Vector2i)->int:
	for tile:Dictionary in tiles:
		var b:Rect2i=tile.rect
		if b.has_point(pos):
			var d:=pos-b.position
			return int(tile.coverage[d.y*b.size.x+d.x])
	return 0

func textures() -> Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for tile:Dictionary in tiles:
		var r:Rect2i=tile.rect
		out.append({"rect":Rect2(Vector2(r.position)*PITCH,Vector2(r.size)*PITCH),"texture":tile.texture,"path":tile.path})
	return out

func flow_textures()->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for flow:Dictionary in flows:
		var r:Rect2i=flow.rect
		out.append({"rect":Rect2(Vector2(r.position)*PITCH,Vector2(r.size)*PITCH),"texture":flow.texture,"path":flow.path,"frames":flow.frames,"fps":flow.fps})
	return out

func export(folder:String,layout:Dictionary)->bool:
	if not last_error.is_empty():return false
	compose_dirty()
	if DirAccess.make_dir_recursive_absolute(folder)!=OK and not DirAccess.dir_exists_absolute(folder):return false
	var ground:Array=[]
	for i in tiles.size():
		var tile:Dictionary=tiles[i]
		var path:String=tile.path
		if tile.changed:
			path=folder.path_join("ground_%d.png"%i)
			if tile.image.save_png(path)!=OK:return false
		var b:Rect2i=tile.rect
		ground.append({"file":path,"rect":[b.position.x*2,b.position.y*2,b.size.x*2,b.size.y*2]})
	var water:Array=[]
	for i in flows.size():
		var flow:Dictionary=flows[i]
		var path:String=flow.path
		if flow.changed:
			path=folder.path_join("flow_%d.png"%i)
			if flow.image.save_png(path)!=OK:return false
		var b:Rect2i=flow.rect
		water.append({"file":path,"rect":[b.position.x*2,b.position.y*2,b.size.x*2,b.size.y*2],"frames":flow.frames,"fps":flow.fps})
	layout["ground_tiles"]=ground;layout["drain_flow"]=water
	return true
