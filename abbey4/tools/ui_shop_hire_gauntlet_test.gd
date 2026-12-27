extends SceneTree
# Paired old/new catalogue and portrait cache equivalence on real game menus.
const Shops=preload("res://expedition/town_shop_catalog.gd")
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const SurfaceParty=preload("res://surface_party.gd")
const Equipment=preload("res://equipment.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames()->void:
	for i in 3:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func median(fn:Callable,n:int)->float:
	var times:Array[int]=[]
	for i in n:
		var t:=Time.get_ticks_usec()
		fn.call()
		times.append(Time.get_ticks_usec()-t)
	times.sort()
	return times[n/2]/1000.
func legacy_stock(id:String,village:=false)->Array[String]:
	id=Shops.id_for(id)
	var result:Array[String]=[]
	if village:
		if id=="supplies":result.assign(["food","torch","fuel"])
		return result
	if id not in Shops.MERCHANTS:return result
	for item in Gear.SHOP_STOCK+Gear.ITEMS.keys()+Store.SUPPLIES.keys()+Gear.MATERIALS.keys():
		var key:=str(item)
		if Shops.category(key)==id and Shops.price(key)>0 and key not in result:result.append(key)
	return result
func run()->void:
	var equal:=true
	for id in Shops.MERCHANTS+["armorer","tavern","unknown",""]:
		for village in [false,true]:
			var expected:=legacy_stock(id,village)
			var actual:=Shops.stock(id,village)
			equal=equal and actual==expected
			actual.append("invalid-fixture")
			equal=equal and Shops.stock(id,village)==expected
	check(equal,"All ordered stocks, aliases, villages and mutable copies match independent legacy oracle")
	print("PROFILE all merchants old/new ms ",median(func():for m in Shops.MERCHANTS:legacy_stock(m),40),"/",median(func():for m in Shops.MERCHANTS:Shops.stock(m),40))
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	current_scene.open_destination("expedition")
	await frames()
	var demo=current_scene.active
	demo.store.directory="user://ui-shop-hire-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo._show_tavern()
	demo._show_hire_menu()
	await frames()
	var preview=demo.dialog.find_child("HirePreview",true,false)
	if not is_instance_valid(preview):
		check(false,"Actual hire preview present")
		quit(failures);return
	var oracle:=SurfaceParty.new()
	var civilian:Dictionary={}
	var knight:Dictionary={}
	for offer:Dictionary in demo.hire_offers:
		var armed:bool=offer.role=="knight"
		var expected:=oracle.pixels_for(offer,"AtEase" if armed else "Idle",0,2)
		preview.clear_offer();preview.show_offer(offer)
		var tex:Texture2D=preview.portrait.texture
		check(tex!=null and tex.get_image().get_data()==expected.image.get_region(expected.used).get_data() and preview.portrait.size==Vector2(expected.used.size)*Equipment.FIGURE_ZOOM,"Exact cropped portrait "+str(offer.id))
		preview.clear_offer();preview.show_offer(offer)
		check(preview.portrait.texture==tex,"Repeated hover reuses exact texture "+str(offer.id))
		if armed:knight=offer
		else:civilian=offer
	for candidate:Dictionary in [civilian,knight]:
		if candidate.is_empty():check(false,"Both candidate roles populated");continue
		var cold:=median(func():preview.clear_offer();preview.portrait_cache.erase(str(candidate.id));preview.show_offer(candidate),16)
		var warm:=median(func():preview.clear_offer();preview.show_offer(candidate),16)
		print("PROFILE hover ",candidate.role," cold/warm ms ",cold,"/",warm)
	if not knight.is_empty():
		var copied:=knight.duplicate(true)
		preview.show_offer(copied)
		var old:Texture2D=preview.portrait.texture
		copied.look["cape"]="cloak_down"
		preview.show_offer(copied)
		check(preview.portrait.texture!=old and "cloak_down" in preview.displayed_gear,"Visible same-ID changed cloak refreshes portrait and equipment")
		var result:=oracle.pixels_for(copied,"AtEase",0,2)
		check(preview.portrait.texture.get_image().get_data()==result.image.get_region(result.used).get_data(),"Changed cloak pixel exact independent render")
		await frames()
		if DisplayServer.get_name()!="headless":check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("gauntlet-ui-shop-hire.png"))==OK,"Actual hire preview saved in platform temp")
		for i in 16:
			copied.id="synthetic-"+str(i)
			preview.clear_offer();preview.show_offer(copied)
		check(preview.portrait_cache.size()==preview.PORTRAIT_CACHE_LIMIT and not preview.portrait_cache.has("synthetic-0") and preview.portrait_cache.has("synthetic-15"),"Portrait cache remains bounded and evicts old candidates")
	print("UI shop/hire gauntlet: ",checks," checks; ",failures," failures")
	quit(failures)
