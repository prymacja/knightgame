extends SceneTree

const Arms=preload("res://heraldry.gd")
const Studio=preload("res://heraldry_studio.gd")
const Art=preload("res://hud_art.gd")
var checks:=0
var failures:=0

func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1

func _initialize()->void:
	run.call_deferred()

func settle()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

func same_color(a:Color,b:Color)->bool:
	return absf(a.r-b.r)<=1./255. and absf(a.g-b.g)<=1./255. and absf(a.b-b.b)<=1./255.

func payload(charge:String)->Dictionary:
	return Studio.render_arms({"name":"HUD Audit","pattern":"perpale","charge":charge,
		"colors":{"field":"#d4c7a6","pattern":"#25232a","charge":"#943b31","outline":"#391a15"}})

func native_meter_audit(size:Vector2i,tint:Color)->void:
	var meter:=Art.meter(size,tint)
	var frame:Image=meter.frame.get_image()
	var fill:Image=meter.fill.get_image()
	var ok:=true
	var colors:Dictionary={}
	for y in size.y:
		for x in size.x:
			var at:=Vector2i(x,y)
			var border:=frame.get_pixelv(at)
			var ink:=fill.get_pixelv(at)
			if ink.a>0.:
				colors[ink.to_rgba32()]=true
				ok=ok and border.a==1.
			else:
				ok=ok and ink.a==0.
	check(ok and frame.get_size()==size and fill.get_size()==size and frame.get_pixel(0,0).a==0. and frame.get_pixel(0,size.y/2).a==1. and colors.size()>=12,"Pointed opaque gold frame and native patinated shaded fill: "+str(size))
	var prior:=0
	for value in range(101):
		var region:=Art.fill_region(meter,float(value))
		ok=ok and region.size.x>=prior and region.size.x<=meter.bounds.size.x
		prior=region.size.x
	check(ok and not Art.fill_region(meter,0.).has_area() and Art.fill_region(meter,100.)==meter.bounds and Art.fill_region(meter,200.)==meter.bounds and not Art.fill_region(meter,-20.).has_area(),"Every possible fill percentage remains monotonic, exact at endpoints and clipped to the native cavity")
	check(is_same(meter,Art.meter(size,tint)),"Meter art is cached across redraws")

func covered(source:Image,rim:Image,origin:Vector2,at:Vector2i)->bool:
	var p:=at-Vector2i(origin)
	if Rect2i(Vector2i.ZERO,source.get_size()).has_point(p) and source.get_pixelv(p).a>.5:return true
	p+=Vector2i.ONE*Art.CREST_RIM
	return Rect2i(Vector2i.ZERO,rim.get_size()).has_point(p) and rim.get_pixelv(p).a>.5

func audit_join(original_icon:Texture2D)->bool:
	var icon:=Art.crest_display(original_icon)
	var rim_texture:=Art.crest_frame(icon)
	var source:=icon.get_image()
	var rim:=rim_texture.get_image()
	var origin:=Art.crest_origin(icon)
	var layout:=Art.vital_layout(icon,rim_texture)
	var ok:bool=layout.health.at.x==layout.stamina.at.x and layout.stamina.at.y==layout.health.at.y+Art.HEALTH_SIZE.y*Art.PITCH+2.
	for spec in [[layout.health,Art.HEALTH_SIZE,Art.HEALTH_TINT],[layout.stamina,Art.STAMINA_SIZE,Art.STAMINA_TINT]]:
		var position:Vector2i=Vector2i(spec[0].at)
		var hidden:int=spec[0].hidden
		var size:Vector2i=spec[1]
		var meter:=Art.meter(size,spec[2])
		var frame:Image=meter.frame.get_image()
		var bounds:Rect2i=meter.bounds
		ok=ok and hidden>0
		for y in range(size.y*2):
			var first_visible:=-1
			for x in range(size.x*2):
				if frame.get_pixel(x/2,y/2).a<=0.:continue
				var has_crest:=covered(source,rim,origin,position+Vector2i(x,y))
				if x<(Art.Menu.TAPER_NATIVE+1)*2:ok=ok and has_crest
				if not has_crest and first_visible<0:first_visible=x
			ok=ok and first_visible>0 and covered(source,rim,origin,position+Vector2i(first_visible-1,y))
		for value in [0.,1.,5.,25.,100.]:
			var region:=Art.fill_region(meter,value,hidden)
			var shown:=maxi(1,roundi((bounds.size.x-hidden)*value/100.)) if value>0. else 0
			ok=ok and region.size.x==(hidden+shown if shown>0 else 0)
	return ok

func compare_meter(raw:Image,layout:Dictionary,size:Vector2i,value:float,tint:Color,icon:Texture2D,rim_texture:Texture2D)->bool:
	var at:Vector2=layout.at
	var source:=icon.get_image()
	var rim:=rim_texture.get_image()
	var origin:=Art.crest_origin(icon)
	var meter:=Art.meter(size,tint)
	var frame:Image=meter.frame.get_image()
	var fill:Image=meter.fill.get_image()
	var visible:=Art.fill_region(meter,value,int(layout.hidden))
	var count:=0
	var colored:=0
	var mismatch:=0
	for y in size.y:
		for x in size.x:
			var p:=Vector2i(x,y)
			var expected:=frame.get_pixelv(p)
			if expected.a==0.:continue
			var painted:=fill.get_pixelv(p)
			if visible.has_point(p) and painted.a>0.:expected=painted
			for dx in 2:
				for dy in 2:
					var screen:=Vector2i(at)+p*2+Vector2i(dx,dy)
					if covered(source,rim,origin,screen):continue
					var sampled:=raw.get_pixelv(screen)
					count+=1
					if visible.has_point(p) and painted.a>0.:colored+=1
					if not same_color(sampled,expected):mismatch+=1
	print("Rendered native meter ",size," value ",value,": ",count," exposed exact-pitch samples, ",colored," visible fill pixels, mismatches ",mismatch)
	return count>0 and mismatch==0 and (colored>0 if value>0. else colored==0)

func compare_crest(raw:Image,source:Image)->bool:
	var count:=0
	var mismatch:=0
	for y in source.get_height():
		for x in source.get_width():
			var pigment:=source.get_pixel(x,y)
			if pigment.a<.999:continue
			var actual:=raw.get_pixelv(Vector2i(Art.CREST_AT)+Vector2i(x,y))
			count+=1
			if not same_color(actual,pigment):mismatch+=1
	print("Rendered original crest: ",count," opaque source pixels, mismatches ",mismatch)
	return count>2000 and mismatch==0

func run()->void:
	var design:=payload("eagle-1")
	var id:=Arms.register(design)
	var original:=Image.new()
	original.load_png_from_buffer(Marshalls.base64_to_raw(design.png))
	var icon:=Arms.presentation_icon(id)
	check(not id.is_empty() and icon.get_size()==Vector2(128,128) and icon.get_image().get_data()==original.get_data(),"Registered custom display crest is byte-identical to the Creator's original 128px weathered PNG")
	check(Arms.design(id).icon.get_size()==Vector2(33,41) and Arms.design(id).shield.get_size()==Vector2i(9,13) and Arms.design(id).cloth.get_size()==Vector2i(9,9),"HUD uses the independent 128px crest while miniature shield and cloth use native pigment resolutions")
	var builtins:=true
	var unique:Dictionary={}
	for key in ["","cross","keep","moon"]:
		var art:=Arms.presentation_icon(key)
		var image:=art.get_image()
		builtins=builtins and art.get_size()==Vector2(128,128) and image.get_used_rect().has_area() and art==Arms.presentation_icon(key)
		unique[hash(image.get_data())]=true
	check(builtins and unique.size()==4,"Blank and all three legacy crests are repainted at 128px native source resolution, not enlarged thumbnails")
	var rim_start:=Time.get_ticks_usec()
	var display:=Art.crest_display(icon)
	var reduced:=original.duplicate()
	reduced.resize(64,64,Image.INTERPOLATE_NEAREST)
	check(display.get_size()==Vector2(64,64) and display.get_image().get_data()==reduced.get_data(),"HUD crest is exactly half linear size, nearest sampled from unchanged 128px source")
	check(icon.get_image().get_size()==Vector2i(128,128) and icon.get_image().get_data()==original.get_data(),"Downsampling never mutates the canonical cached Creator source, including the headless renderer")
	var rim:=Art.crest_frame(display).get_image()
	print("Native crest rim build: ",float(Time.get_ticks_usec()-rim_start)/1000.," ms")
	var intact:=true
	for y in 64:
		for x in 64:
			if reduced.get_pixel(x,y).a>.5:intact=intact and rim.get_pixel(x+Art.CREST_RIM,y+Art.CREST_RIM).a==0.
	check(intact and rim.get_used_rect().has_area() and rim.get_size()==Vector2i(68,68),"Gold rim is entirely outside the source silhouette and cannot obscure crest pigments")
	native_meter_audit(Art.HEALTH_SIZE,Art.HEALTH_TINT)
	native_meter_audit(Art.STAMINA_SIZE,Art.STAMINA_TINT)
	var joins:=Art.PITCH==2. and Art.HEALTH_SIZE.y==Art.STAMINA_SIZE.y and Art.HEALTH_SIZE.x>Art.STAMINA_SIZE.x and audit_join(icon)
	for key in ["","cross","keep","moon"]:joins=joins and audit_join(Arms.presentation_icon(key))
	check(joins,"Both equal-height bars align with a two-pixel vertical gap; the exact crest and rim conceal every left taper pixel, and visible fractions remain correct at 0/1/5/25/100")

	change_scene_to_file("res://game_flow.tscn")
	await settle()
	var flow=current_scene
	flow.open_destination("expedition")
	await settle()
	var demo=flow.active
	demo.store.directory="user://hud-vitals-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo.selected_profile={"name":"John","cognomen":"The Brave","crest":id,"arms":design,"appearance":{"skinTone":"lightest","hairstyle":"short","hairColor":"brown","beard":"none"}}
	demo._choose_knight(1)
	await settle()
	var creator=demo.stage
	check(creator._crest_view.texture==icon and creator._crest_view.texture.get_image().get_data()==original.get_data(),"Actual Character Creator shares the identical cached source plate")
	if DisplayServer.get_name()!="headless":
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-hud-creator.png"))
	demo._start_run()
	demo._enter_floor(0)
	await settle()
	var game=demo.stage
	demo.set_process(false)
	game.set_process(false)
	game.set_physics_process(false)
	game.enemies.clear()
	# Ordinary equipped starting torch and surcoat, in the actual first
	# generated room instead of the dark entry threshold. No debug light
	# or fabricated backdrop is needed for the finished gameplay proof.
	game.inventory.move("torch","left_arm")
	game.inventory.move("surcoat","outer")
	game.inventory.set_condition("torch",1.,false)
	game.player=game.plan.rooms[0]
	game.direction=Vector2.DOWN
	game._process(0.)
	check(game.inventory.has_torch_equipped(),"Actual finished HUD capture uses an ordinary lit torch loadout")
	game.hp=64.
	game.stamina=38.
	game.hud.queue_redraw()
	await settle()
	check(game.hud.crest_source==icon and game.hud.crest_rim!=null and game.hud.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"Actual dungeon HUD uses the same high-resolution crest and cached native silhouette rim")
	if DisplayServer.get_name()!="headless":
		var raw:Image=game.frame.get_texture().get_image()
		check(compare_crest(raw,reduced),"Actual HUD framebuffer shows every opaque nearest-downsampled crest pixel unchanged")
		check(compare_meter(raw,game.hud.vitals_layout.health,Art.HEALTH_SIZE,game.hp,Art.HEALTH_TINT,game.hud.crest_display,game.hud.crest_rim) and compare_meter(raw,game.hud.vitals_layout.stamina,Art.STAMINA_SIZE,game.stamina,Art.STAMINA_TINT,game.hud.crest_display,game.hud.crest_rim),"Actual partial health/stamina fill and gold rims match every native framebuffer pixel")
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-hud-partial.png"))
	game.hp=100.
	game.stamina=100.
	game.hud.queue_redraw()
	await settle()
	if DisplayServer.get_name()!="headless":
		var raw:Image=game.frame.get_texture().get_image()
		check(compare_meter(raw,game.hud.vitals_layout.health,Art.HEALTH_SIZE,100.,Art.HEALTH_TINT,game.hud.crest_display,game.hud.crest_rim) and compare_meter(raw,game.hud.vitals_layout.stamina,Art.STAMINA_SIZE,100.,Art.STAMINA_TINT,game.hud.crest_display,game.hud.crest_rim),"Actual full health/stamina fill exactly reaches both pointed cavities")
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-hud-full.png"))
	for values in [[1.,5.],[25.,1.]]:
		game.hp=values[0]
		game.stamina=values[1]
		game.hud.queue_redraw()
		await settle()
		if DisplayServer.get_name()!="headless":
			var raw:Image=game.frame.get_texture().get_image()
			check(compare_meter(raw,game.hud.vitals_layout.health,Art.HEALTH_SIZE,game.hp,Art.HEALTH_TINT,game.hud.crest_display,game.hud.crest_rim) and compare_meter(raw,game.hud.vitals_layout.stamina,Art.STAMINA_SIZE,game.stamina,Art.STAMINA_TINT,game.hud.crest_display,game.hud.crest_rim),"Every low-value meter remains visibly colored beyond the shield overlap")
			if values[0]==1.:root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-hud-low.png"))
	game.hp=27.
	game.stamina=0.
	var other:=Arms.register(payload("lion-1"))
	game.inventory.appearance.crest=other
	game.hud.queue_redraw()
	await settle()
	check(game.hud.crest_source==Arms.presentation_icon(other) and game.hud.crest_source!=icon,"Changing the active crest refreshes the high-resolution HUD plate")
	if DisplayServer.get_name()!="headless":
		var raw:Image=game.frame.get_texture().get_image()
		check(compare_meter(raw,game.hud.vitals_layout.health,Art.HEALTH_SIZE,27.,Art.HEALTH_TINT,game.hud.crest_display,game.hud.crest_rim) and compare_meter(raw,game.hud.vitals_layout.stamina,Art.STAMINA_SIZE,0.,Art.STAMINA_TINT,game.hud.crest_display,game.hud.crest_rim),"Actual depleted stamina leaves only the dark cavity and gilded frame")
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-hud-depleted.png"))
	print("HUD vitals audit: ",checks," checks, failures ",failures)
	quit(failures)
