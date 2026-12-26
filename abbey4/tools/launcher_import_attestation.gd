extends RefCounted
## Byte-level attestation for the ordinary launcher only. Never substitutes
## for the editor import on a cache miss, a fresh checkout, or -Verify.
const REQUIRED:PackedStringArray=["uid_cache.bin","global_script_class_cache.cfg"]
var root_path:String
var engine_signature:String
var cache_path:String
var import_path:String
var paths:PackedStringArray=[]
var declarations:PackedStringArray=[]
var path_set:Dictionary={}
# The identical source snapshot used in the combined cache fingerprint.
# A miss can pass this directly to the later post-import attestation.
var last_input_fingerprint:=""

func _init(project_root:="res://",signature:="")->void:
	root_path=project_root
	engine_signature=signature
	cache_path=root_path.path_join(".godot")
	import_path=cache_path.path_join("imported")

func stamp_path()->String:return cache_path.path_join("launcher-import-v2.txt")

func matches()->bool:
	last_input_fingerprint=""
	var marker:=stamp_path()
	var stored:=FileAccess.get_file_as_string(marker).strip_edges() if FileAccess.file_exists(marker) else ""
	if stored.is_empty():return false
	# A matching SHA-256 attests the exact input/declaration/product and
	# provenance bytes already validated when the stamp was written.
	# Re-parsing every declaration and rehashing both ends with MD5 here
	# cannot strengthen an identical full-byte digest.
	var current:=fingerprint("",false)
	return not current.is_empty() and stored==current

func stamp_current(expected_input:="")->bool:
	var current:=fingerprint(expected_input)
	if current.is_empty():return false
	var marker:=stamp_path()
	var temporary:=marker+".tmp"
	var output:=FileAccess.open(temporary,FileAccess.WRITE)
	if output==null:return false
	output.store_string(current+"\n")
	output.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(marker))==OK

func _enumerate(path:String,base:bool=false)->bool:
	var dir:=DirAccess.open(path)
	if dir==null:return false
	dir.include_hidden=true
	dir.include_navigational=false
	for file in dir.get_files():
		var absolute:=path.path_join(file)
		paths.append(absolute)
		if base and file.ends_with(".import"):declarations.append(absolute)
	for folder in dir.get_directories():
		if base and path==root_path and folder==".godot":continue
		if not _enumerate(path.path_join(folder),base):return false
	return true

# The launcher runs this in a tiny independent project, not the game's
# autoload graph. Preserve the original v2 res:// record names so existing
# valid stamps remain reusable regardless of the probe's working project.
func _record(path:String,digest:String)->PackedByteArray:
	var logical:=path
	if root_path.is_absolute_path() and not root_path.begins_with("res://") and not root_path.begins_with("user://"):
		logical="res://"+path.trim_prefix(root_path.trim_suffix("/")+"/")
	return (logical+"\t"+digest+"\n").to_utf8_buffer()

# Every file still contributes its full SHA-256, in the same sorted
# record order. Independent reads are bounded and joined before merging;
# workers never mutate the same Dictionary or touch engine resources.
func _hash_range(batch:PackedStringArray)->Dictionary:
	var result:Dictionary={}
	for path in batch:
		if not FileAccess.file_exists(path):return {}
		var digest:=FileAccess.get_sha256(path)
		if digest.is_empty():return {}
		result[path]=digest
	return result

func _hash_uncaptured(captured:Dictionary)->bool:
	var missing:=PackedStringArray()
	for path in paths:
		if not captured.has(path):missing.append(path)
	if missing.is_empty():return true
	var workers:=mini(4,OS.get_processor_count()) if missing.size()>=128 else 1
	var batches:Array[PackedStringArray]=[]
	# Consecutive sorted filenames retain reasonable disk locality.
	var width:=ceili(float(missing.size())/maxi(1,workers))
	for start in range(0,missing.size(),width):batches.append(missing.slice(start,mini(start+width,missing.size())))
	var threads:Array[Thread]=[]
	var results:Array[Dictionary]=[]
	for batch in batches:
		if batches.size()==1:
			results.append(_hash_range(batch))
			continue
		var worker:=Thread.new()
		if worker.start(_hash_range.bind(batch))==OK:threads.append(worker)
		else:results.append(_hash_range(batch))
	for worker in threads:results.append(worker.wait_to_finish())
	for result in results:
		if result.is_empty():return false
		captured.merge(result,true)
	return true

func input_fingerprint()->String:
	paths.clear()
	declarations.clear()
	if not _enumerate(root_path,true):return ""
	var context:=HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	paths.sort()
	var digests:Dictionary={}
	if not _hash_uncaptured(digests):return ""
	for path in paths:
		if not digests.has(path):return ""
		context.update(_record(path,digests[path]))
	return context.finish().hex_encode()

# Capture both provenance and strong digests from the same exact byte
# buffer. A product can change while an editor process is finishing; a
# validated old MD5 must never be paired with the newer product's SHA-256.
func _digest(bytes:PackedByteArray,kind:HashingContext.HashType)->String:
	var context:=HashingContext.new()
	if context.start(kind)!=OK or context.update(bytes)!=OK:return ""
	return context.finish().hex_encode()

func _capture(path:String,hashes:Dictionary)->PackedByteArray:
	if not path_set.has(path):return PackedByteArray()
	var input:=FileAccess.open(path,FileAccess.READ)
	if input==null:return PackedByteArray()
	var length:=input.get_length()
	var bytes:=input.get_buffer(length)
	if bytes.size()!=length or input.get_length()!=length:return PackedByteArray()
	var digest:=_digest(bytes,HashingContext.HASH_SHA256)
	if digest.is_empty() or (hashes.has(path) and hashes[path]!=digest):return PackedByteArray()
	hashes[path]=digest
	return bytes

func _verify_declaration(path:String,captured:Dictionary)->bool:
	var declaration:=_capture(path,captured)
	if declaration.is_empty():return false
	var config:=ConfigFile.new()
	if config.parse(declaration.get_string_from_utf8())!=OK:return false
	var targets:Variant=config.get_value("deps","dest_files",[])
	# Current project imports are single-product (texture/font). A new
	# importer with unrecognized multiple products conservatively misses.
	if not targets is Array or targets.size()!=1:return false
	var source:=root_path.path_join(str(config.get_value("deps","source_file","")).trim_prefix("res://"))
	var target:=root_path.path_join(str(targets[0]).trim_prefix("res://"))
	var md5_path:=target.get_basename()+".md5"
	var provenance:=_capture(md5_path,captured)
	var source_bytes:=_capture(source,captured)
	var target_bytes:=_capture(target,captured)
	if provenance.is_empty() or source_bytes.is_empty() or target_bytes.is_empty():return false
	var md5_lines:=provenance.get_string_from_utf8().replace("\r","").split("\n")
	var source_digest:=_digest(source_bytes,HashingContext.HASH_MD5)
	var target_digest:=_digest(target_bytes,HashingContext.HASH_MD5)
	if source_digest.is_empty() or target_digest.is_empty():return false
	if not 'source_md5="%s"'%source_digest in md5_lines or not 'dest_md5="%s"'%target_digest in md5_lines:return false
	return true

func _verify_declaration_batch(batch:PackedStringArray)->Dictionary:
	var captured:Dictionary={}
	for path in batch:
		if not _verify_declaration(path,captured):return {}
	return captured

func _verify_declarations(captured:Dictionary)->bool:
	var workers:=mini(4,OS.get_processor_count()) if declarations.size()>=128 else 1
	var width:=ceili(float(declarations.size())/maxi(1,workers))
	var threads:Array[Thread]=[]
	var results:Array[Dictionary]=[]
	var ordered:=declarations.duplicate()
	ordered.sort()
	for start in range(0,ordered.size(),width):
		var batch:=ordered.slice(start,mini(start+width,ordered.size()))
		if workers==1:
			results.append(_verify_declaration_batch(batch))
			continue
		var worker:=Thread.new()
		if worker.start(_verify_declaration_batch.bind(batch))==OK:threads.append(worker)
		else:results.append(_verify_declaration_batch(batch))
	for worker in threads:results.append(worker.wait_to_finish())
	for result in results:
		if result.is_empty():return false
		for path:String in result:
			if captured.has(path) and captured[path]!=result[path]:return false
			captured[path]=result[path]
	return true

func fingerprint(expected_input:="",verify_provenance:=true)->String:
	last_input_fingerprint=""
	paths.clear()
	declarations.clear()
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(import_path)):return ""
	if not _enumerate(root_path,true):return ""
	# Include Godot's actual import products, not just timestamps. If an
	# asset or a generated cache byte is modified/deleted, re-import.
	var input_count:=paths.size()
	if declarations.is_empty() or not _enumerate(import_path) or paths.size()==input_count:return ""
	for item in REQUIRED:
		var path:=cache_path.path_join(item)
		if not FileAccess.file_exists(path):return ""
		paths.append(path)
	var editor_path:=cache_path.path_join("editor")
	var editor:=DirAccess.open(editor_path)
	if editor==null:return ""
	var scanned:=false
	for file in editor.get_files():
		if file.begins_with("filesystem_cache"):
			paths.append(editor_path.path_join(file))
			scanned=true
	if not scanned:return ""
	# Verify source/product hashes captured from identical byte buffers.
	# Each declaration is independent; on overlapping files the final
	# merge additionally requires all workers to have seen the same digest.
	path_set.clear()
	for path in paths:path_set[path]=true
	var captured:Dictionary={}
	if verify_provenance and not _verify_declarations(captured):return ""
	var signature:=engine_signature
	if signature.is_empty():
		var executable:=OS.get_executable_path()
		var binary_hash:=FileAccess.get_sha256(executable)
		if binary_hash.is_empty():return ""
		signature=executable+"\n"+str(Engine.get_version_info().string)+"\n"+binary_hash
	var context:=HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	var input_context:=HashingContext.new()
	input_context.start(HashingContext.HASH_SHA256)
	context.update(("Abbey4 import attestation v2\n"+signature+"\n").to_utf8_buffer())
	paths.sort()
	if not _hash_uncaptured(captured):return ""
	for path in paths:
		if not FileAccess.file_exists(path):return ""
		var hash_text:String=captured.get(path,"")
		if hash_text.is_empty():return ""
		var record:=_record(path,hash_text)
		context.update(record)
		if not path.begins_with(cache_path+"/"):input_context.update(record)
	last_input_fingerprint=input_context.finish().hex_encode()
	if not expected_input.is_empty() and last_input_fingerprint!=expected_input:return ""
	return context.finish().hex_encode()
