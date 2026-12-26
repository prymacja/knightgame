extends RefCounted
## Local map edits are transactions against a raw native manifest. No save
## slot or campaign data is touched; only a validated complete override is
## published. Undo/redo includes object geometry, linked services and terrain.
const Layout=preload("res://settlement_layout.gd")
const CATALOG_PATH="res://art/settlements/editor/catalog.json"
const HISTORY_LIMIT:=48
const STEP:=16.
const CLEARANCE:=Vector2(13.,8.)
var mode:=""
var data:Dictionary={}
var base:Dictionary={}
var catalog:Dictionary={}
var selected_id:=""
var dirty:=false
var last_error:=""
var last_warning:=""
var _undo:Array[Dictionary]=[]
var _redo:Array[Dictionary]=[]
var _transaction:Dictionary={}
var _saved:Dictionary={}
var _serial:=0
var catalog_path:=CATALOG_PATH

func open(kind:String)->bool:
	if kind not in ["town","village"]:return false
	mode=kind;base=Layout.read_raw(mode,true)
	if base.is_empty():return _error("Settlement unavailable")
	catalog.clear()
	var raw:Variant=JSON.parse_string(FileAccess.get_file_as_string(catalog_path)) if FileAccess.file_exists(catalog_path) else null
	if not raw is Dictionary or not raw.get("assets") is Array:return _error("Asset catalogue unavailable")
	for asset:Dictionary in raw.assets:
		if asset.get("poses") is Array and not asset.poses.is_empty():catalog[String(asset.key)]=asset
	# Keep ground source manifests authored; only the exported play manifest
	# has generated user:// tile paths. Every replay starts from source.
	data=Layout.read_raw(mode).duplicate(true)
	_normalize(data)
	_saved=data.duplicate(true);_undo.clear();_redo.clear();_transaction.clear()
	dirty=false;selected_id="";last_error=""
	return true

func _normalize(layout:Dictionary)->void:
	layout.ground_tiles=base.ground_tiles.duplicate(true)
	layout.drain_flow=base.get("drain_flow",[]).duplicate(true)
	if not layout.has("terrain_strokes"):layout.terrain_strokes=[]
	for o:Dictionary in layout.objects:
		o.key=asset_key(o);o.rotation=rotation(o)

func _error(message:String)->bool:
	last_error=message
	return false

func record(id:String)->Dictionary:
	for o:Dictionary in data.get("objects",[]):
		if String(o.id)==id:return o
	return {}

func _infer_key(o:Dictionary)->String:
	var path:=Layout.path_for(mode,String(o.get("texture","")))
	for key:String in catalog:
		for pose:Dictionary in catalog[key].poses:
			if (String(pose.get("texture",""))==path and pose.get("texture_region",[])==o.get("texture_region",[])) or path in pose.get("aliases",[]):return key
	var stem:=path.get_file().get_basename()
	var split:=stem.rfind("_")
	if split>=0 and stem.substr(split+1).is_valid_int() and catalog.has(stem.substr(0,split)):return stem.substr(0,split)
	return stem if catalog.has(stem) else ""

func asset_key(o:Dictionary)->String:
	return String(o.key) if o.has("key") else _infer_key(o)

func rotation(o:Dictionary)->int:
	if o.has("rotation"):return int(o.rotation)
	var path:=Layout.path_for(mode,String(o.get("texture","")))
	var key:=asset_key(o)
	if catalog.has(key):
		for pose:Dictionary in catalog[key].poses:
			if (String(pose.get("texture",""))==path and pose.get("texture_region",[])==o.get("texture_region",[])) or path in pose.get("aliases",[]):return int(pose.rotation)
	var stem:=path.get_file().get_basename()
	var split:=stem.rfind("_")
	return int(stem.substr(split+1)) if split>=0 and stem.substr(split+1).is_valid_int() else 0

func pose_for(key:String,angle:int)->Dictionary:
	for pose:Dictionary in catalog.get(key,{}).get("poses",[]):
		if int(pose.rotation)==posmod(angle,360):return pose
	return {}

func is_protected(id:String)->bool:
	for site:Dictionary in data.get("landmarks",[]):
		if String(site.get("object_id",""))==id:return true
	return false

func begin_transaction()->void:
	if _transaction.is_empty():_transaction={"data":data.duplicate(true),"selected":selected_id}

func commit_transaction()->bool:
	if _transaction.is_empty():return false
	var old:=_transaction;_transaction={}
	if old.data==data:return false
	_undo.append(old)
	if _undo.size()>HISTORY_LIMIT:_undo.pop_front()
	_redo.clear();dirty=data!=_saved
	return true

func cancel_transaction()->void:
	if _transaction.is_empty():return
	data=_transaction.data;selected_id=_transaction.selected;_transaction={}
	dirty=data!=_saved

func can_undo()->bool:return not _undo.is_empty()
func can_redo()->bool:return not _redo.is_empty()

func undo()->bool:
	if not _transaction.is_empty():commit_transaction()
	if not can_undo():return false
	_redo.append({"data":data.duplicate(true),"selected":selected_id})
	var old:Dictionary=_undo.pop_back();data=old.data;selected_id=old.selected
	dirty=data!=_saved;last_error=""
	return true

func redo()->bool:
	if not _transaction.is_empty():commit_transaction()
	if not can_redo():return false
	_undo.append({"data":data.duplicate(true),"selected":selected_id})
	var next:Dictionary=_redo.pop_back();data=next.data;selected_id=next.selected
	dirty=data!=_saved;last_error=""
	return true

func _start()->bool:
	var owns:=_transaction.is_empty()
	if owns:begin_transaction()
	return owns
func _finish(owns:bool)->void:
	if owns:commit_transaction()
	dirty=data!=_saved;last_error=""

static func _arr(p:Vector2)->Array:return [p.x,p.y]
static func _box(r:Rect2)->Array:return [r.position.x,r.position.y,r.size.x,r.size.y]
static func _shift(box:Variant,delta:Vector2)->Array:
	var r:=Layout.rect(box);r.position+=delta
	return _box(r)
func _snap(at:Vector2)->Vector2:return at.snapped(Vector2(2.,2.))

func _valid_position(o:Dictionary)->bool:
	var area:=Rect2(Vector2.ZERO,Layout.vector(data.extent))
	var at:=Layout.vector(o.at,Vector2.INF)
	if not at.is_finite() or not area.has_point(at):return _error("Outside map")
	var bounds:=Layout.rect(o.bounds)
	if bounds.has_area() and not area.encloses(bounds):return _error("Outside map")
	if not area.encloses(Layout.rect(o.rect)):return _error("Outside map")
	return true

func _new_record(key:String,pose:Dictionary,id:String,at:Vector2)->Dictionary:
	var collision:Array=[]
	for box:Variant in pose.get("collision",[]):collision.append(_shift(box,at))
	var o:Dictionary={"id":id,"key":key,"rotation":int(pose.rotation),"texture":String(pose.texture),"at":_arr(at),"anchor":pose.anchor.duplicate(),"rect":_shift(pose.rect,at),"bounds":_shift(pose.bounds,at),"collision":collision,"sort_y":at.y+float(pose.sort_offset),"occlude":bool(pose.occlude)}
	if pose.has("texture_region"):o.texture_region=pose.texture_region.duplicate()
	return o

func preview_object(key:String,angle:int,at:Vector2)->Dictionary:
	var pose:=pose_for(key,angle)
	return {} if pose.is_empty() else _new_record(key,pose,"",_snap(at))

func _id()->String:
	while true:
		_serial+=1
		var candidate:="editor_"+str(_serial)
		if record(candidate).is_empty():return candidate
	return ""

func place(key:String,angle:int,at:Vector2)->String:
	var pose:=pose_for(key,angle)
	if pose.is_empty():_error("Unavailable orientation");return ""
	var id:=_id()
	var o:=_new_record(key,pose,id,_snap(at))
	if not _valid_position(o):return ""
	var owns:=_start()
	data.objects.append(o);selected_id=id;_finish(owns)
	return id

func _translate(o:Dictionary,delta:Vector2)->Dictionary:
	var moved:=o.duplicate(true)
	moved.at=_arr(Layout.vector(o.at)+delta)
	moved.rect=_shift(o.rect,delta);moved.bounds=_shift(o.bounds,delta)
	moved.collision=[]
	for box:Variant in o.get("collision",[]):moved.collision.append(_shift(box,delta))
	moved.sort_y=float(o.sort_y)+delta.y
	return moved

func _replace(id:String,o:Dictionary)->void:
	for i in data.objects.size():
		if data.objects[i].id==id:data.objects[i]=o;return

func _transform_sites(id:String,old_at:Vector2,new_at:Vector2,angle:=0.)->void:
	for site:Dictionary in data.landmarks:
		if String(site.get("object_id",""))!=id:continue
		for field:String in ["position","approach"]:
			if not site.has(field):continue
			var offset:=Layout.vector(site[field])-old_at
			# Undo the 2:1 settlement ground foreshortening while rotating.
			var transformed:=(offset*Vector2(1.,2.)).rotated(angle)*Vector2(1.,.5)
			site[field]=_arr(_snap(new_at+transformed))
		if site.destination=="world":
			# Town gate owns the arrival point as well. Keep its original
			# entry-vs-marker offset under the same translation/rotation.
			var offset:=Layout.vector(data.entry)-old_at
			data.entry=_arr(_snap(new_at+(offset*Vector2(1.,2.)).rotated(angle)*Vector2(1.,.5)))

func move(id:String,at:Vector2)->bool:
	var o:=record(id)
	if o.is_empty():return _error("No selection")
	var old_at:=Layout.vector(o.at);var next:=_snap(at)
	if old_at==next:return true
	var moved:=_translate(o,next-old_at)
	if not _valid_position(moved):return false
	var owns:=_start();_replace(id,moved);_transform_sites(id,old_at,next)
	selected_id=id;_finish(owns);return true

func rotate(id:String,step:=1)->bool:
	var o:=record(id)
	if o.is_empty():return _error("No selection")
	var key:=asset_key(o)
	var poses:Array=catalog.get(key,{}).get("poses",[])
	if poses.size()<2:return _error("Fixed orientation")
	var index:=0
	for i in poses.size():
		if int(poses[i].rotation)==rotation(o):index=i;break
	var pose:Dictionary=poses[posmod(index+step,poses.size())]
	var at:=Layout.vector(o.at);var turned:=_new_record(key,pose,id,at)
	if not _valid_position(turned):return false
	var owns:=_start();_replace(id,turned)
	_transform_sites(id,at,at,deg_to_rad(float(rotation(o)-int(pose.rotation))))
	selected_id=id;_finish(owns);return true

func duplicate(id:String)->String:
	var o:=record(id)
	if o.is_empty():return ""
	var at:=Layout.vector(o.at)
	for shift:Vector2 in [Vector2(32.,32.),Vector2(-32.,32.),Vector2(32.,-32.),Vector2(-32.,-32.)]:
		var next:=_translate(o,shift)
		if not _valid_position(next):continue
		var owns:=_start();next.id=_id();data.objects.append(next)
		selected_id=next.id;_finish(owns);return selected_id
	return ""

func remove(id:String)->bool:
	if is_protected(id):return _error("Service cannot be deleted")
	for i in data.objects.size():
		if data.objects[i].id!=id:continue
		var owns:=_start();data.objects.remove_at(i)
		if selected_id==id:selected_id=""
		_finish(owns);return true
	return _error("No selection")

func reset_defaults()->bool:
	var owns:=_start();data=base.duplicate(true);_normalize(data);selected_id=""
	_finish(owns);return true

func append_terrain_stroke(stroke:Dictionary)->bool:
	if not stroke.get("points") is Array or stroke.points.is_empty() or float(stroke.get("width",0.))<=0.:return _error("Invalid terrain stroke")
	var owns:=_start();data.terrain_strokes.append(stroke.duplicate(true));_finish(owns)
	return true

# Native-grid route witness. A four-connected flood with conservative padded
# cells cannot jump through a wall; every target also passes exact clearance.
func _route_witness(layout:Dictionary,margin:=CLEARANCE,residents:=true)->Dictionary:
	var walk:=Layout.rect(layout.walk_bounds)
	var size:=Vector2i((walk.size/STEP).floor())+Vector2i.ONE
	var origin:=walk.position
	var blocked:=PackedByteArray();blocked.resize(size.x*size.y)
	var obstacles:Array[Rect2]=[]
	var resident_obstacles:Array[Rect2]=[]
	for o:Dictionary in layout.objects:
		for raw:Variant in o.get("collision",[]):
			var b:=Layout.rect(raw)
			if not b.has_area():continue
			resident_obstacles.append(b.grow(17.))
			b=b.grow_individual(margin.x,margin.y,margin.x,margin.y)
			obstacles.append(b)
			var lo:=Vector2i(((b.position-origin)/STEP).ceil()).clamp(Vector2i.ZERO,size-Vector2i.ONE)
			var hi:=Vector2i(((b.end-origin)/STEP).floor()).clamp(Vector2i.ZERO,size-Vector2i.ONE)
			for y in range(lo.y,hi.y+1):
				for x in range(lo.x,hi.x+1):blocked[y*size.x+x]=1
	var inner:=walk.grow_individual(-margin.x,-margin.y,-margin.x,-margin.y)
	var clear:=func(at:Vector2)->bool:
		if not inner.has_point(at):return false
		for box:Rect2 in obstacles:
			if box.has_point(at):return false
		return true
	var cell:=func(at:Vector2)->Vector2i:return Vector2i(((at-origin)/STEP).round()).clamp(Vector2i.ZERO,size-Vector2i.ONE)
	var entry:=Layout.vector(layout.entry)
	if not clear.call(entry):return {"error":"Entry blocked"}
	var start:Vector2i=cell.call(entry)
	if blocked[start.y*size.x+start.x]:return {"error":"Entry blocked"}
	var visited:=PackedByteArray();visited.resize(blocked.size())
	var todo:=PackedInt32Array([start.y*size.x+start.x]);visited[todo[0]]=1;var head:=0
	while head<todo.size():
		var i:=todo[head];head+=1
		var x:=i%size.x;var y:=i/size.x
		for j:int in [i-1 if x>0 else -1,i+1 if x<size.x-1 else -1,i-size.x if y>0 else -1,i+size.x if y<size.y-1 else -1]:
			if j<0 or blocked[j] or visited[j]:continue
			visited[j]=1;todo.append(j)
	var reachable:=func(at:Vector2)->bool:
		if not clear.call(at):return false
		var c:Vector2i=cell.call(at)
		# A target can sit between native grid witnesses; nearest clear
		# witness must be linked by a collision-free short segment.
		for yy in range(maxi(0,c.y-1),mini(size.y,c.y+2)):
			for xx in range(maxi(0,c.x-1),mini(size.x,c.x+2)):
				if not visited[yy*size.x+xx]:continue
				var target:=origin+Vector2(xx,yy)*STEP
				var ok:=true
				for n in range(1,5):
					if not clear.call(at.lerp(target,float(n)/4.)):ok=false;break
				if ok:return true
		return false
	var inaccessible:Array=[]
	for site:Dictionary in layout.landmarks:
		if not reachable.call(Layout.vector(site.get("approach",site.position))):inaccessible.append(String(site.label))
	if not residents:return {"inaccessible":inaccessible}
	if not inaccessible.is_empty():return {"error":"Blocked route: "+String(inaccessible[0])}
	# A mounted arrival must have a real clear recovery anchor. These
	# conservative axis-aligned envelopes encompass the production full
	# horse capsule for horizontal and vertical headings respectively.
	var mount_space:=false
	for ring in range(7):
		for h in range(1 if ring==0 else 8):
			var at:=entry+Vector2.from_angle(h*TAU/8.)*float(ring)*STEP
			if not reachable.call(at):continue
			for reach:Vector2 in [Vector2(47.,13.),Vector2(21.,28.)]:
				var area:=Rect2(at-reach,reach*2.)
				if not walk.encloses(area):continue
				var ok:=true
				for o:Dictionary in layout.objects:
					for raw:Variant in o.get("collision",[]):
						if Layout.rect(raw).intersects(area,true):ok=false;break
					if not ok:break
				if ok:mount_space=true;break
			if mount_space:break
		if mount_space:break
	if not mount_space:return {"error":"No safe mounted entry"}
	if layout.has("test_entry") and not reachable.call(Layout.vector(layout.test_entry)):return {"error":"Test entry blocked"}
	var resident_clear:=func(at:Vector2)->bool:
		if not inner.has_point(at):return false
		for box:Rect2 in resident_obstacles:
			if box.has_point(at):return false
		return true
	if layout.has("test_area"):
		var test_area:=Layout.rect(layout.test_area)
		var leper_cells:=0
		for y in range(ceili(test_area.position.y+24.),floori(test_area.end.y-24.),48):
			for x in range(ceili(test_area.position.x+24.),floori(test_area.end.x-24.),48):
				var at:=Vector2(x,y)
				if resident_clear.call(at) and reachable.call(at):leper_cells+=1
		if leper_cells<20:return {"error":"Insufficient leper test space"}
	var spawns:Array=[]
	for raw:Variant in base.get("resident_spawns",[]):
		var at:=Layout.vector(raw)
		if resident_clear.call(at) and reachable.call(at):spawns.append(raw)
	# If substantial development blocked old witnesses, add accessible
	# evenly spaced cells, retaining deterministic seeded population.
	if spawns.size()<80:
		for y in range(2,size.y-2,5):
			for x in range(2,size.x-2,5):
				if visited[y*size.x+x] and resident_clear.call(origin+Vector2(x,y)*STEP):spawns.append(_arr(origin+Vector2(x,y)*STEP))
	if spawns.size()<40:return {"error":"Insufficient open resident space"}
	return {"spawns":spawns}

func _mounted_warning()->void:
	# A wider grid is a conservative warning for narrow lanes. Ordinary
	# foot-only routes remain legal, and actual movement tests its full
	# oriented capsule. Compare against source, not a fictional wide city.
	var wide:=Vector2(32.,32.)
	var original:=_route_witness(base,wide,false)
	var current:=_route_witness(data,wide,false)
	last_warning=""
	if current.has("error"):
		if not original.has("error"):last_warning="Mounted entry may need dismounting"
		return
	var prior:Array=original.get("inaccessible",[])
	var hidden:Array=current.get("inaccessible",[]).filter(func(name):return name not in prior)
	if not hidden.is_empty():last_warning="Narrow mounted routes: "+", ".join(hidden)

func validate()->bool:
	var result:=_route_witness(data)
	if result.has("error"):return _error(result.error)
	_mounted_warning()
	last_error="";return true

func _discard_revision(folder:String)->void:
	# Only private generated assets in this model's own revision namespace.
	if not folder.begins_with(Layout.edit_root+mode+"_"):return
	var directory:=DirAccess.open(folder)
	if directory==null:return
	for file:String in directory.get_files():
		if (file.begins_with("ground_") or file.begins_with("flow_")) and file.ends_with(".png"):
			directory.remove(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))

func _retire_previous(prior:Dictionary)->void:
	var folders:Dictionary={}
	for field:String in ["ground_tiles","drain_flow"]:
		for tile:Dictionary in prior.get(field,[]):
			var path:=String(tile.get("file",""))
			if path.begins_with(Layout.edit_root+mode+"_"):folders[path.get_base_dir()]=true
	for folder:String in folders:_discard_revision(folder)

func save()->bool:
	if Layout.verifying_authored():return _error("Verification cannot publish a personal map")
	if not _transaction.is_empty():commit_transaction()
	if not dirty:return true
	var original:=base.duplicate(true);_normalize(original)
	var path:=Layout.override_path(mode)
	var prior:=Layout.read_raw(mode)
	if original==data:
		# Explicit Reset followed by Save restores the original manifest and
		# original pre-baked ground byte-for-byte, not a recomposed imitation.
		if FileAccess.file_exists(path):
			var retired:=path+".reset"
			if DirAccess.rename_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(retired))!=OK:return _error("Cannot restore original map")
			DirAccess.remove_absolute(ProjectSettings.globalize_path(retired))
			_retire_previous(prior)
		_saved=data.duplicate(true);dirty=false;last_error="";Layout.invalidate(mode)
		return true
	var witness:=_route_witness(data)
	if witness.has("error"):return _error(witness.error)
	_mounted_warning()
	var publish:=data.duplicate(true)
	publish.resident_spawns=witness.spawns
	var folder:=Layout.edit_root+mode+"_"+str(Time.get_ticks_usec())+"_"+str(randi())
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:return _error("Cannot create map revision")
	# Dynamically loaded because this editor dependency is irrelevant to
	# title startup and ordinary settlements.
	var script:Script=load("res://settlement_editor_ground.gd") if ResourceLoader.exists("res://settlement_editor_ground.gd") else null
	if script==null:_discard_revision(folder);return _error("Terrain compositor unavailable")
	var compositor:RefCounted=script.new()
	if not compositor.init(mode,data,{"assets":catalog.values()}):
		_discard_revision(folder);return _error("Terrain unavailable: "+compositor.last_error)
	compositor.set_objects(data.objects);compositor.reset_strokes(data.terrain_strokes);compositor.compose_dirty()
	if not compositor.export(folder,publish):_discard_revision(folder);return _error("Cannot write map textures: "+compositor.last_error)
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if f==null:_discard_revision(folder);return _error("Cannot write map")
	f.store_string(JSON.stringify({"schema":1,"mode":mode,"layout":publish}))
	f.flush();var result:=f.get_error();f.close()
	if result!=OK:_discard_revision(folder);return _error("Cannot write map")
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))!=OK:
		_discard_revision(folder);return _error("Cannot publish map")
	_retire_previous(prior)
	_saved=data.duplicate(true);dirty=false;last_error="";Layout.invalidate(mode)
	return true
