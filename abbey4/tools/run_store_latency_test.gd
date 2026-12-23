extends SceneTree

const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func run()->void:
	var store:=Store.new()
	store.directory="user://run-store-latency-"+str(Time.get_ticks_usec())
	var data:=store.new_run(1,42,{"name":"Martin","cognomen":"The Brave"})
	data.location="dungeon"
	data.depth=7
	data.hp=47
	data.stamina=35.25
	data.inventory.gold=123
	for depth in 8:
		var marks:Array=[]
		for i in 4300:
			marks.append({"rect":Rect2(620+posmod(i*13,420),180+posmod(i*19,280),4,4),"color":Color("64171b",.85)})
		data.floors[depth]={"position":Vector2(12.,64.),"marks":marks,"broken":{"barrel":true},"prop_hits":{"box":1},"opened":{"chest":true},"claimed":{"loot":true},"corpses":{"dead":{"position":Vector2(100,300)}},"enemies":{"dead":{"hp":0.}},"mapped":{Vector2i(1,2):true}}
	var slot:=store._path(1)
	var start:=Time.get_ticks_usec()
	check(store._write(slot,"run",data)==OK,"Legacy config write")
	print("Eight-floor legacy text save ms: ",float(Time.get_ticks_usec()-start)/1000.)
	var legacy_bytes:=FileAccess.get_file_as_bytes(slot).size()
	var legacy:=store.load_slot(1)
	check(store.supported(legacy) and legacy.id==data.id and legacy.floors[7].broken==data.floors[7].broken and legacy.floors[7].prop_hits==data.floors[7].prop_hits,"Legacy run IDs and critical state retained")
	start=Time.get_ticks_usec()
	check(store.save_run(data)==OK,"Atomic binary write")
	print("Eight-floor binary save ms: ",float(Time.get_ticks_usec()-start)/1000.)
	var bytes:=FileAccess.get_file_as_bytes(slot).size()
	print("Legacy/binary bytes: ",legacy_bytes," / ",bytes)
	var binary:=store.load_slot(1)
	check(binary==data,"Native binary roundtrip exact typed values incl. loot claims, enemy state, map cells, HP/inventory and blood")
	check(store.save_run(data,true)==OK,"Initial cache packing")
	data.floors[7].marks[2050]["decorative"]=true
	start=Time.get_ticks_usec()
	check(store.save_run(data,true)==OK,"Cached historical floors checkpoint")
	print("Eight-floor packed warm checkpoint ms: ",float(Time.get_ticks_usec()-start)/1000.)
	check(store.load_slot(1)==data,"Cached checkpoint retained new active-floor marks and all prior floors")
	check(not FileAccess.file_exists(slot+".tmp"),"Successful atomic replacement cleared temp")
	# A failed or interrupted write never replaces the last committed slot.
	var temp:=FileAccess.open(slot+".tmp",FileAccess.WRITE)
	temp.store_32(Store.RUN_MAGIC)
	temp.close()
	check(store.load_slot(1)==data,"Interrupted temp left complete committed slot")
	data.hp=0
	check(store.save_run(data)==ERR_INVALID_DATA,"Dead run not saved over live slot")
	check(store.load_slot(1).hp==47,"Invalid run left prior HP")
	check(store.record_death(data)==OK and store.load_slot(1).is_empty(),"Codex outcome overrides stale slot atomically")
	# A malformed file cannot be treated as a supported run; no object
	# decoding is enabled even if a hostile save contains object Variants.
	var bad:=FileAccess.open(store._path(2),FileAccess.WRITE)
	bad.store_32(Store.RUN_MAGIC)
	bad.store_var("not a run",false)
	bad.close()
	check(store.load_slot(2).is_empty(),"Malformed binary payload rejected")
	print("Run store latency audit ",checks," checks; failures ",failures)
	quit(failures)