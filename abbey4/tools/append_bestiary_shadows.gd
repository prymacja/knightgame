extends SceneTree
# Append registered 3D surface voxel frames, retaining old atlas tiles
# byte-for-byte; optional replacements must preserve count/order.
# Manifest JSON: [{"id":"wolf","tiles":"wolf-shadow.bin","bounds":"wolf-shadow.json"},...]
# Tile streams are tightly packed 48x48 RGBA8, 32 vertical bits per cell.
const GRID:=48
const COLS:=16
const TILE_BYTES:=GRID*GRID*4
const RES:="res://art/enemy_shadow_voxels.res"

func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1:
		push_error("Pass a manifest JSON file with tile and bounds paths")
		quit(1);return
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not manifest is Array:
		push_error("Invalid manifest")
		quit(1);return
	var original:Resource=load(RES)
	var atlas_old:Image=original.get_meta("texture").get_image()
	var original_models:Dictionary=original.get_meta("models")
	var models:Dictionary=original_models.duplicate(true)
	var replaced:Dictionary={}
	var frame_count:=0
	for id in models:
		frame_count=maxi(frame_count,int(models[id].first)+models[id].bounds.size())
	var input:Array[Dictionary]=[]
	var directory:=args[0].get_base_dir()
	for entry:Dictionary in manifest:
		var id:String=entry.id
		var bytes:PackedByteArray=FileAccess.get_file_as_bytes(directory.path_join(entry.tiles) if not String(entry.tiles).is_absolute_path() else entry.tiles)
		var payload:Variant=JSON.parse_string(FileAccess.get_file_as_string(directory.path_join(entry.bounds) if not String(entry.bounds).is_absolute_path() else entry.bounds))
		var bounds:Variant=payload.get("bounds",[]) if payload is Dictionary else payload
		if not bounds is Array or bounds.is_empty() or bytes.size()!=bounds.size()*TILE_BYTES:
			push_error("Wrong registered tile byte count: "+id)
			quit(1);return
		for box:Variant in bounds:
			if not box is Array or box.size()!=6 or float(box[0])< -96 or float(box[1])< -96 or float(box[2])< -16 or float(box[3])>96 or float(box[4])>96 or float(box[5])>112:
				push_error("Invalid physical bounds: "+id)
				quit(1);return
		var first:=frame_count
		if models.has(id):
			first=int(models[id].first)
			if models[id].bounds.size()!=bounds.size():
				# An explicit tail-only growth preserves every existing model's
				# absolute index while adding newly authored actions.
				var existing:int=models[id].bounds.size()
				if not bool(entry.get("extend_last",false)) or first+existing!=frame_count or bounds.size()<existing:
					push_error("Replacement frame count mismatch: "+id)
					quit(1);return
				frame_count=first+bounds.size()
		else:frame_count+=bounds.size()
		var metadata:Dictionary={"first":first,"bounds":bounds}
		if payload is Dictionary:
			for field in ["max_projection_error_native_px","median_projection_error_native_px"]:
				if payload.has(field):metadata[field]=payload[field]
		if original_models.has(id):replaced[id]=true
		models[id]=metadata
		input.append({"first":first,"bytes":bytes,"count":bounds.size(),"id":id})
	var atlas:=Image.create_empty(COLS*GRID,ceili(float(frame_count)/COLS)*GRID,false,Image.FORMAT_RGBA8)
	atlas.blit_rect(atlas_old,Rect2i(Vector2i.ZERO,atlas_old.get_size()),Vector2i.ZERO)
	for record:Dictionary in input:
		for i in int(record.count):
			var index:int=record.first+i
			var tile:=Image.create_from_data(GRID,GRID,false,Image.FORMAT_RGBA8,record.bytes.slice(i*TILE_BYTES,(i+1)*TILE_BYTES))
			atlas.blit_rect(tile,Rect2i(Vector2i.ZERO,Vector2i(GRID,GRID)),Vector2i(index%COLS,index/COLS)*GRID)
		print(record.id," first ",record.first," frames ",record.count)
	# Exact guard for unrelated old caster pixels and original frame IDs.
	var unchanged:=0
	for id in original_models:
		if replaced.has(id):continue
		var m:Dictionary=original_models[id]
		for f in m.bounds.size():
			var index:int=int(m.first)+f
			var rect:=Rect2i(Vector2i(index%COLS,index/COLS)*GRID,Vector2i(GRID,GRID))
			if atlas.get_region(rect).get_data()!=atlas_old.get_region(rect).get_data():
				push_error("Unrelated old shadow tile changed: "+str(id)+" "+str(f))
				quit(1);return
			unchanged+=1
	print("Unrelated old caster frames byte-identical: ",unchanged)
	var out:=Resource.new()
	for key:StringName in original.get_meta_list():
		if key not in [&"texture",&"models"]:out.set_meta(key,original.get_meta(key))
	out.set_meta("texture",ImageTexture.create_from_image(atlas))
	out.set_meta("models",models)
	var result:=ResourceSaver.save(out,RES,ResourceSaver.FLAG_COMPRESS)
	print("Bestiary shadow atlas: ",frame_count," frames; ",atlas.get_size()," result ",result)
	quit(result)
