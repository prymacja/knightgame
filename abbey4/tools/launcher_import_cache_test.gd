extends SceneTree
## Isolated fixture: no actual project assets/cache or player save are mutated.
const Attestation=preload("res://tools/launcher_import_attestation.gd")
class RacingAttestation extends Attestation:
	var replace_after_path:=""
	func _capture(path:String,hashes:Dictionary)->PackedByteArray:
		var bytes:=super._capture(path,hashes)
		if path==replace_after_path:
			var output:=FileAccess.open(path,FileAccess.WRITE)
			output.store_string("cache B")
			output.close()
			replace_after_path=""
		return bytes

class SerialAttestation extends Attestation:
	func _hash_uncaptured(captured:Dictionary)->bool:
		for path in paths:
			if captured.has(path):continue
			var digest:=FileAccess.get_sha256(path)
			if digest.is_empty():return false
			captured[path]=digest
		return true
	func _verify_declarations(captured:Dictionary)->bool:
		for path in declarations:
			if not _verify_declaration(path,captured):return false
		return true

var checks:=0
var failures:=0
func check(ok:bool,words:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",words)
	if not ok:failures+=1
func put(path:String,words:String)->void:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(words)
	file.close()

func _initialize()->void:
	var base:="user://launcher-import-audit-"+str(Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base.path_join(".godot/imported")))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base.path_join(".godot/editor")))
	var probe:=Attestation.new(base,"Godot fixture A")
	check(not probe.matches() and not probe.stamp_current(),"Fresh incomplete cache cannot be reused or stamped")
	put(base.path_join("project.godot"),"config_version=5")
	put(base.path_join("source.png"),"source A")
	put(base.path_join("source.png.import"),'[deps]\nsource_file="res://source.png"\ndest_files=["res://.godot/imported/source.ctex"]\n')
	put(base.path_join(".godot/imported/source.ctex"),"cache A")
	put(base.path_join(".godot/imported/source.md5"),'source_md5="%s"\ndest_md5="%s"\n'%[FileAccess.get_md5(base.path_join("source.png")),FileAccess.get_md5(base.path_join(".godot/imported/source.ctex"))])
	put(base.path_join(".godot/uid_cache.bin"),"uid")
	put(base.path_join(".godot/global_script_class_cache.cfg"),"global")
	put(base.path_join(".godot/editor/filesystem_cache10"),"filesystem")
	check(not probe.matches() and probe.stamp_current() and probe.matches(),"Only a complete freshly attested cache can be reused")
	put(base.path_join(".godot/editor/editor_layout.cfg"),"ordinary editor session data")
	check(probe.matches(),"Unrelated volatile editor layout does not invalidate imported products")
	var pre_import:=probe.input_fingerprint()
	put(base.path_join("source.png"),"source B")
	check(not probe.matches(),"Even same-size modified source bytes invalidate cache")
	check(probe.last_input_fingerprint==probe.input_fingerprint(),"A cache mismatch already captures the exact separate pre-import source snapshot")
	check(not probe.stamp_current(pre_import),"Source changed after import cannot be attested with old Godot output")
	put(base.path_join("source.png"),"source A")
	put(base.path_join("source.png.import"),'[deps]\nsource_file="res://source.png"\ndest_files=["res://.godot/imported/source.ctex"]\n[params]\ncompress/mode=1\n')
	check(not probe.stamp_current(pre_import),"Import settings changed between pre-import snapshot and stamp cannot be attested")
	put(base.path_join("source.png.import"),'[deps]\nsource_file="res://source.png"\ndest_files=["res://.godot/imported/source.ctex"]\n')
	put(base.path_join("source.png"),"source A")
	check(probe.matches(),"Restored exact input bytes validate again")
	put(base.path_join("new_script.gd"),"extends Node")
	check(not probe.matches(),"An added project script forces full import")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(base.path_join("new_script.gd")))
	check(probe.matches(),"Exact source inventory restored")
	put(base.path_join(".godot/imported/source.ctex"),"cache B")
	check(not probe.matches(),"Even same-size corrupted imported bytes force full import")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(base.path_join(".godot/imported/source.ctex")))
	check(not probe.matches() and not probe.stamp_current(),"Missing declared texture prevents both hit and attestation")
	put(base.path_join(".godot/imported/source.ctex"),"cache A")
	check(probe.matches(),"Exact imported output restored")
	var provenance:=base.path_join(".godot/imported/source.md5")
	var original_provenance:=FileAccess.get_file_as_string(provenance)
	put(provenance,original_provenance.replace("source_md5=","invalid_md5="))
	check(not probe.matches() and not probe.stamp_current(),"Changed provenance bytes invalidate a previously validated stamp and cannot form a new one")
	put(provenance,original_provenance)
	check(probe.matches(),"Restored provenance bytes match original strong digest")
	var racing:=RacingAttestation.new(base,"Godot fixture A")
	racing.replace_after_path=base.path_join(".godot/imported/source.ctex")
	check(racing.stamp_current(pre_import) and not racing.matches(),"A product replaced during stamping cannot reuse a validated prior MD5 with a different SHA-256")
	put(base.path_join(".godot/imported/source.ctex"),"cache A")
	check(probe.matches(),"Restoring the exact captured product restores the attestation")
	check(not Attestation.new(base,"Godot fixture B").matches(),"Different engine signature never reuses prior cache")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(base.path_join(".godot/uid_cache.bin")))
	check(not probe.matches(),"Missing Godot UID cache forces full import")
	check(probe.last_input_fingerprint.is_empty() and not probe.input_fingerprint().is_empty(),"Incomplete caches cannot return stale source snapshots; a fresh snapshot remains available")
	# Exercise real parallel batches, not just the tiny mutation fixture
	# (which intentionally uses a single worker). The serial reference
	# implements the original ordered full-byte hashing contract.
	put(base.path_join(".godot/uid_cache.bin"),"uid")
	for index in 180:put(base.path_join("file_%03d.dat"%index),"content_%03d"%index)
	var serial:=SerialAttestation.new(base,"Godot fixture A")
	check(probe.input_fingerprint()==serial.input_fingerprint(),"Large parallel source inventory equals independent serial snapshot")
	check(probe.stamp_current(serial.input_fingerprint()) and serial.matches() and probe.matches(),"Parallel stamp matches original exact ordered serial fingerprint")
	put(base.path_join("file_078.dat"),"content_XXX")
	check(not probe.matches() and not serial.matches(),"Large parallel inventory detects same-size changed bytes")
	put(base.path_join("file_078.dat"),"content_078")
	check(probe.matches() and serial.matches(),"Restored parallel source bytes recover the identical stamp")
	for index in 130:
		var name:="asset_%03d"%index
		var src:=base.path_join(name+".png")
		var dst:=base.path_join(".godot/imported/"+name+".ctex")
		put(src,"asset source "+name)
		put(dst,"asset product "+name)
		put(src+".import",'[deps]\nsource_file="res://%s.png"\ndest_files=["res://.godot/imported/%s.ctex"]\n'%[name,name])
		put(dst.get_basename()+".md5",'source_md5="%s"\ndest_md5="%s"\n'%[FileAccess.get_md5(src),FileAccess.get_md5(dst)])
	var large_input:=serial.input_fingerprint()
	check(probe.stamp_current(large_input) and serial.matches(),"Parallel declaration validation produces an exact serial-compatible stamp")
	var bad_product:=base.path_join(".godot/imported/asset_076.ctex")
	put(bad_product,"asset product CORRUPT")
	check(not probe.matches() and not probe.stamp_current(large_input),"One corrupt parallel declaration prevents re-attestation")
	put(bad_product,"asset product asset_076")
	check(probe.matches() and serial.matches(),"Restored imported product reproduces exact prior stamp")
	print("Launcher import attestation: ",checks," checks, failures ",failures)
	quit(failures)
