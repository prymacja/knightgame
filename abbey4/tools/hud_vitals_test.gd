extends SceneTree

const Arms=preload("res://heraldry.gd")
const Studio=preload("res://heraldry_studio.gd")
const Art=preload("res://hud_art.gd")
const Organ=preload("res://organ_hud.gd")
const Clock=preload("res://organ_vitals_clock.gd")
const Menu=preload("res://menu_theme.gd")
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

func compare_crest(raw:Image,source:Image,at:Vector2)->bool:
	var count:=0
	var mismatch:=0
	for y in source.get_height():
		for x in source.get_width():
			var pigment:=source.get_pixel(x,y)
			if pigment.a<.999:continue
			var actual:=raw.get_pixelv(Vector2i(at)+Vector2i(x,y))
			count+=1
			if not same_color(actual,pigment):mismatch+=1
	print("Rendered original crest: ",count," opaque source pixels, mismatches ",mismatch)
	return count>2000 and mismatch==0

func compare_reticle(raw:Image,box:Rect2,kind:int,fill:float,frame:int,condition:float)->bool:
	var ring:=Organ.ring(kind,Organ.ring_level(fill)).get_image()
	var organ:=Organ.organ(kind,frame,condition).get_image()
	var matches:=0
	var mismatch:=0
	for y in Organ.NATIVE:
		for x in Organ.NATIVE:
			var expected:=ring.get_pixel(x,y)
			var pad:=(Organ.NATIVE-Organ.ORGAN_NATIVE)/2
			if x>=pad and x<pad+Organ.ORGAN_NATIVE and y>=pad and y<pad+Organ.ORGAN_NATIVE:
				var ink:=organ.get_pixel(x-pad,y-pad)
				if ink.a>.999:expected=ink
			if expected.a<.999:continue
			for dx in 2:
				for dy in 2:
					var actual:=raw.get_pixelv(Vector2i(box.position)+Vector2i(x*2+dx,y*2+dy))
					matches+=1
					if not same_color(actual,expected):mismatch+=1
	return matches>2800 and mismatch==0

func compare_organs(game,raw:Image)->bool:
	var b:Array=game.hud.organ_layout().rings
	var v:Dictionary=game.hud.displayed_vitals()
	return compare_reticle(raw,b[0],0,v.health,game.hud.organ_clock.heart_frame(),v.sinfulness) and compare_reticle(raw,b[1],1,v.stamina,game.hud.organ_clock.lungs_frame(),0.) and compare_reticle(raw,b[2],2,v.sanity,0,v.sanity)

func organ_art_audit()->void:
	var rings_ok:=true
	for kind in 3:
		var cleared:=Organ.ring(kind,0).get_image()
		var full:=Organ.ring(kind,100).get_image()
		var before:=0
		for percent in range(101):
			var image:=Organ.ring(kind,percent).get_image()
			var changed:=0
			for y in Organ.NATIVE:
				for x in Organ.NATIVE:
					var p:=image.get_pixel(x,y)
					var a:=cleared.get_pixel(x,y)
					if not same_color(p,a):changed+=1
					rings_ok=rings_ok and p.a==a.a and (p==a or p==full.get_pixel(x,y))
			rings_ok=rings_ok and changed>=before and (changed>0 if percent>0 else changed==0)
			before=changed
	check(rings_ok and Organ.ring_level(.0001)==1 and Organ.ring_level(0.)==0 and Organ.ring_level(.999)==99 and Organ.ring_level(1.)==100,"All 303 native depletion states preserve hard-edged silhouette; near-zero visible, zero empty, full exact")
	var base:=Organ.organ(0,0,0.).get_image()
	var dark:=Organ.organ(0,0,1.).get_image()
	var valid:=true
	var base_energy:=0.
	var dark_energy:=0.
	for y in Organ.ORGAN_NATIVE:
		for x in Organ.ORGAN_NATIVE:
			var a:=base.get_pixel(x,y);var b:=dark.get_pixel(x,y)
			valid=valid and a.a==b.a and a.r>=a.g and a.r>=a.b and b.r>=b.g and b.r>=b.b
			if a.a>.999:
				base_energy+=a.get_luminance()
				dark_energy+=b.get_luminance()
	check(valid and dark_energy<base_energy*.30 and dark_energy>base_energy*.08,"Heart uses red-only native pigments; sinfulness darkens its internal texture without erasing contour")
	var pink:=Organ.organ(2,0,1.).get_image()
	var gray:=Organ.organ(2,0,0.).get_image()
	var middle:=Organ.organ(2,0,.5).get_image()
	var color_ok:=true
	for y in Organ.ORGAN_NATIVE:
		for x in Organ.ORGAN_NATIVE:
			var p:=pink.get_pixel(x,y);var g:=gray.get_pixel(x,y);var m:=middle.get_pixel(x,y)
			color_ok=color_ok and p.a==g.a and p.a==m.a and g.r==g.g and g.r==g.b and (m.r-m.g)<=(p.r-p.g)+.005
	check(color_ok and pink.get_data()!=gray.get_data(),"Static brain progressively desaturates without changing its native shape")
	var distinct:=true
	for kind in [0,1]:
		var states:Dictionary={}
		for i in 3:
			var image:=Organ.pose_image(kind,i)
			states[hash(image.get_data())]=true
		distinct=distinct and states.size()==3
	check(distinct,"Each pumping organ has three distinct registered native-pixel volume cells")
	var short:=Organ.layout(Menu.FONT,"Sir John the Brave")
	var long_label:="Sir Alexander Bartholomew Christopher the Keeper of the Long-forgotten Chapel and the Silver Sword"
	var long_name:=Organ.layout(Menu.FONT,long_label)
	var fits:=true
	for layout:Dictionary in [short,long_name]:
		var screen:=Rect2(0,0,1280,720)
		fits=fits and screen.encloses(layout.crest) and layout.crest.position==Art.CREST_AT and screen.encloses(layout.name_rect) and layout.name_rect.position.x>=layout.crest.end.x and layout.rings.size()==3
		for i in 3:
			fits=fits and screen.encloses(layout.rings[i]) and layout.rings[i].size==Organ.SIZE and not layout.name_rect.intersects(layout.rings[i]) and layout.rings[i].position.x==Art.CREST_AT.x+(Art.CREST_SIZE-Organ.SIZE.x)*.5 and layout.rings[i].position.y==Art.CREST_AT.y+Art.CREST_SIZE+Organ.SPACING+i*(Organ.SIZE.y+Organ.SPACING)
			if i>0:fits=fits and not layout.rings[i].intersects(layout.rings[i-1])
	check(Organ.SIZE.x<Art.CREST_SIZE and Organ.SIZE.x==Organ.NATIVE*Organ.PITCH and absf(Art.CREST_SIZE/64.-1.2)<.02 and fits and short.crest==long_name.crest and short.rings==long_name.rings and " ".join(long_name.lines)==long_label and Organ.full_name({"name":"John","cognomen":"The Brave"})=="Sir John the Brave","Fixed original upper-left crest and reticles; full knight identity wraps without moving or clipping them")
	var camp:=Organ.layout(Menu.FONT,long_label,true)
	var compact:bool=camp.crest==short.crest and camp.rings[0].position.x==Art.CREST_AT.x+(Art.CREST_SIZE-Organ.SIZE.x)*.5 and camp.rings[0].position.y>=camp.name_rect.end.y and camp.rings[2].end.x<300.
	for i in range(1,3):
		compact=compact and camp.rings[i].position.y==camp.rings[0].position.y and camp.rings[i].position.x==camp.rings[i-1].end.x+Organ.SPACING
	check(compact,"Dungeon camp reserves a compact top-left organ row while retaining the original crest")

func clock_audit()->void:
	var slow:=Clock.new()
	var quick:=Clock.new()
	var event_ok:=true
	for tick in 1200:
		var old:=slow.beat_count
		var issued:=slow.advance(1./120.,1.,1.,0.,true,true)
		event_ok=event_ok and (int(issued)==slow.beat_count-old)
		if issued:event_ok=event_ok and slow.heart_frame()==2 and slow.since_beat==0.
		quick.advance(1./120.,.01,.1,1.,true,true)
	check(event_ok and quick.beat_count>slow.beat_count*1.7 and quick.beat_count<slow.beat_count*2.2,"Single clock issues exactly one visible contraction and sound event per cycle, wounded faster")
	check(quick.breathing_rate>.8 and slow.breathing_rate<.3,"Exertion accelerates visible breathing")
	var before:=[quick.beat_count,quick.heart_phase,quick.since_beat,quick.breathing_phase]
	quick.advance(12.,.01,.1,1.,false,true)
	check(before==[quick.beat_count,quick.heart_phase,quick.since_beat,quick.breathing_phase],"Pause freezes both organ clocks without accumulating overdue audio")
	for i in 240:quick.advance(1./120.,.01,.1,0.,true,true)
	check(quick.breathing_rate<.3,"Breathing settles with rest even when stamina remains low")
	check(not quick.advance(1.,0.,0.,0.,true,false) and quick.heart_frame()==0,"Zero Blood stops pulse and shows a still organ")

func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("organ-hud-"+name+".png"))

func run()->void:
	organ_art_audit()
	clock_audit()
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
	reduced.resize(Art.CREST_SIZE,Art.CREST_SIZE,Image.INTERPOLATE_NEAREST)
	check(display.get_size()==Vector2.ONE*Art.CREST_SIZE and display.get_image().get_data()==reduced.get_data(),"HUD crest nearest-sampled 76px, approximately 20 percent larger than the prior 64px display")
	check(icon.get_image().get_size()==Vector2i(128,128) and icon.get_image().get_data()==original.get_data(),"Downsampling never mutates the canonical cached Creator source, including the headless renderer")
	var rim:=Art.crest_frame(display).get_image()
	print("Native crest rim build: ",float(Time.get_ticks_usec()-rim_start)/1000.," ms")
	var intact:=true
	for y in Art.CREST_SIZE:
		for x in Art.CREST_SIZE:
			if reduced.get_pixel(x,y).a>.5:intact=intact and rim.get_pixel(x+Art.CREST_RIM,y+Art.CREST_RIM).a==0.
	check(intact and rim.get_used_rect().has_area() and rim.get_size()==Vector2i.ONE*(Art.CREST_SIZE+2*Art.CREST_RIM),"Gold rim is entirely outside the source silhouette and cannot obscure crest pigments")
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
	# Ordinary equipped starting torch and plain surcoat, in the actual first
	# generated room instead of the dark entry threshold. No debug light
	# or fabricated backdrop is needed for the finished gameplay proof.
	game.inventory.move("torch","left_arm")
	game.inventory.set_condition("torch",1.,false)
	game.player=game.plan.rooms[0]
	game.direction=Vector2.DOWN
	game._process(0.)
	check(game.inventory.has_torch_equipped(),"Actual finished HUD capture uses an ordinary lit torch loadout")
	game.hud.set_process(false)
	var live_hp:int=game.hp
	var live_stamina:float=game.stamina
	var sound=flow._soundscape
	sound.set_process(false)
	var timer_before:int=sound.heartbeat_requests
	game.hud.organ_clock=Clock.new()
	sound.heartbeat_serial=-1
	game.hud._update_organ_vitals(0.)
	game.hud._update_organ_vitals(.075)
	check(sound.heartbeat_requests==timer_before+1 and game.hud.organ_clock.beat_count==1 and sound.heartbeat_serial==1,"Actual game HUD clock dispatches exactly one recorded cue; redraw does not replay")
	game.paused=true
	game.hud._update_organ_vitals(5.)
	check(sound.heartbeat_requests==timer_before+1 and game.hud.organ_clock.beat_count==1,"Actual pause does not issue heartbeat requests")
	game.paused=false
	check(is_equal_approx(game.hud.sanity(),1.) and is_equal_approx(game.hud.sinfulness(),0.),"Old run without stub keys has full Reason and clean heart")
	game.hud.set_sanity(.44);game.hud.set_sinfulness(.72)
	check(is_equal_approx(float(demo.run.sanity),.44) and is_equal_approx(float(demo.run.sinfulness),.72) and game.hp==live_hp and game.stamina==live_stamina,"Live clamped stubs persist via additive run fields without gameplay effects")
	check(demo.checkpoint() and is_equal_approx(float(demo.store.load_slot(demo.run.slot).sanity),.44) and is_equal_approx(float(demo.store.load_slot(demo.run.slot).sinfulness),.72),"Actual checkpoint and reload preserve the additive stub fields")
	game.hud.set_sanity(5.);game.hud.set_sinfulness(-4.)
	check(game.hud.sanity()==1. and game.hud.sinfulness()==0.,"Stub setters clamp out-of-range values")
	game.hud.enable_debug_vitals(true)
	for pair in [[100.,100.,100.,0.],[64.,38.,55.,60.],[1.,1.,1.,100.],[0.,0.,0.,100.]]:
		for i in 4:game.hud.set_debug_vital(["health","stamina","sanity","sinfulness"][i],pair[i]*.01)
		game.hud._update_organ_vitals(0.)
		game.hud.queue_redraw()
		await settle()
		var shown:Dictionary=game.hud.displayed_vitals()
		check(shown.health==pair[0]*.01 and shown.stamina==pair[1]*.01 and shown.sanity==pair[2]*.01 and shown.sinfulness==pair[3]*.01,"Debug exact four displayed values: "+str(pair))
		if DisplayServer.get_name()!="headless":
			var raw:Image=game.frame.get_texture().get_image()
			check(compare_organs(game,raw),"Exact native framebuffer for all 3 medallions at "+str(pair))
			await capture("values-"+str(roundi(pair[0])))
	check(game.hp==live_hp and game.stamina==live_stamina and demo.run.sanity==1. and demo.run.sinfulness==0. and not demo.run.has("debug_vitals"),"All preview endpoints leave real combat and saved stubs untouched")
	game.hud.enable_debug_vitals(false)
	game.hud.queue_redraw()
	await settle()
	check(game.hud.crest_source==icon and game.hud.crest_rim!=null and game.hud.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"Actual dungeon HUD uses the same high-resolution crest and cached native silhouette rim")
	if DisplayServer.get_name()!="headless":
		var raw:Image=game.frame.get_texture().get_image()
		check(compare_crest(raw,reduced,game.hud.organ_layout().crest.position),"Actual HUD framebuffer shows every opaque nearest-downsampled crest pixel unchanged")
	var other:=Arms.register(payload("lion-1"))
	game.inventory.appearance.crest=other
	game.hud.queue_redraw()
	await settle()
	check(game.hud.crest_source==Arms.presentation_icon(other) and game.hud.crest_source!=icon,"Changing the active crest refreshes the high-resolution HUD plate")
	var labels_ok:=true
	var Icons=preload("res://status_icons.gd")
	var all_status:=Icons.cells(game.hud.status_origin(),Icons.active(true,true,true))
	var clean_status:=true
	var current_layout:Dictionary=game.hud.organ_layout()
	for box:Rect2 in all_status:
		clean_status=clean_status and not current_layout.crest.intersects(box) and not current_layout.name_rect.intersects(box)
		for ring:Rect2 in current_layout.rings:
			clean_status=clean_status and not ring.intersects(box)
	check(clean_status,"All three status icons clear the crest, full identity and organ column")
	game.mouse_in_window=true
	var pointer=root.get_node("GamePointer")
	pointer.set_process(false)
	pointer._set_relative_mode(false,false)
	for i in 3:
		var motion:=InputEventMouseMotion.new()
		motion.position=game.hud.organ_layout().rings[i].get_center()
		motion.global_position=motion.position
		root.push_input(motion,true)
		game.hud._update_organ_vitals(0.)
		labels_ok=labels_ok and game.hud.organ_hover==i
		await settle()
		await capture("hover-"+Organ.LABELS[i])
	game.pointer=Vector2(640,360)
	game.hud._update_organ_vitals(0.)
	check(labels_ok and game.hud.organ_hover==-1,"Hover labels Blood, Spirits and Reason follow actual logical cursor and clear off-reticle")
	pointer.set_process(true)
	var before_run:Dictionary=demo.run.profile.duplicate(true)
	demo.run.profile.name="Alexander Bartholomew Christopher"
	demo.run.profile.cognomen="The Keeper of the Long-forgotten Chapel and the Silver Sword"
	demo._update_hud()
	game.hud.queue_redraw()
	await settle()
	var long_box:Dictionary=game.hud.organ_layout()
	check(" ".join(long_box.lines)==Organ.full_name(demo.run.profile) and Rect2(0,0,1280,720).encloses(long_box.name_rect) and long_box.crest.position==Art.CREST_AT and demo.date_hud.offset_left==-370. and demo.date_hud.offset_right==-40. and demo.date_hud.get_global_rect().position.x>long_box.name_rect.end.x,"Live long knight identity stays beside the original left crest; restored calendar at original right anchor")
	if DisplayServer.get_name()!="headless":
		var old_size:=DisplayServer.window_get_size()
		for size in [Vector2i(960,540),Vector2i(1280,800),Vector2i(1280,720)]:
			DisplayServer.window_set_size(size)
			await settle()
			var view:=Rect2(Vector2.ZERO,Vector2(game.frame.size))
			check(view.encloses(long_box.crest) and view.encloses(long_box.name_rect) and long_box.rings.all(func(r):return view.encloses(r)) and view.encloses(game.hud.throw_slot(0)) and view.encloses(game.hud.throw_slot(2)),"Actual stretched viewport retains native HUD geometry at "+str(size))
			await capture("resolution-"+str(size.x)+"x"+str(size.y))
		DisplayServer.window_set_size(old_size)
		await settle()
	demo.run.profile=before_run
	demo._update_hud()
	game.hud.queue_redraw()
	# Decorative frames formerly occupied the left border. Ensure they
	# remain behind the new organ cells rather than cutting through them.
	if DisplayServer.get_name()!="headless":
		var styles_ok:=true
		for style:String in ["Your Debt Is Paid","Cyclopean: The Great Abyss","Mondrayn"]:
			game.settings.style=style
			game._sync_style()
			await settle()
			styles_ok=styles_ok and compare_organs(game,game.frame.get_texture().get_image())
			await capture("upper-left-"+style.replace(" ","-").replace(":",""))
		check(styles_ok,"Ornate alternate HUD frames never overpaint the original crest-side organ pigments")
		game.settings.style="Default"
		game._sync_style()
		await settle()
	# Render all three throwable slots beside a real centered loot marker.
	for i in 3:
		var flask_id:String=["water_bottle","flame_flask","poison_flask"][i]
		game.inventory.add_to_backpack(flask_id,i+2)
		game.inventory.move_to(flask_id,"accessories",i)
	var found:=false
	for room:Vector2 in game.plan.rooms:
		for offset:Vector2 in [Vector2(45,28),Vector2(-45,28),Vector2.ZERO]:
			var p:=room+offset
			if game._resolve_player(p).distance_to(p)>1.:continue
			game.player=p
			if demo.interaction_prompt().is_empty():found=true;break
		if found:break
	check(found,"Find actual open ground for simultaneous throwables and loot")
	if found:
		game.floor_state.corpses["corpse_organ_preview"]={"id":"corpse_organ_preview","kind":"bandit","source_enemy":"debug_foe_organ","sprite":"penitent","heading":2,"position":game.player,"loot":{"ruby":1,"gold":3,"food":2,"raw_meat":1},"condition":{}}
		game._process(0.)
		game.hud._process(.2)
		await settle()
		var layout:Dictionary=game.hud._loot_preview_layout()
		var clear:bool=not layout.is_empty() and layout.rect.get_center().x==640.
		for i in 3:clear=clear and not game.hud.throw_slot(i,3).intersects(layout.rect)
		check(clear and game.throwables.equipped()==["water_bottle","flame_flask","poison_flask"],"Three stacked bottom-left throwable icons coexist with centered bottom loot at the same native pitch")
		await capture("throwables-and-loot")
	# Exercise the actual debug settings controls, never persisted combat tuning.
	demo.pause_stage()
	demo._open_settings(false)
	await settle()
	var t=flow.tuning
	t.vitals_debug_toggle.button_pressed=true
	for key in t.vitals_debug_sliders:t.vitals_debug_sliders[key].value=37.
	check(not game.hud.debug_vitals.is_empty() and game.hud.displayed_vitals().values().all(func(v):return absf(v-.37)<.001),"Actual Admin slider controls set each live preview")
	t.vitals_debug_toggle.button_pressed=false
	check(game.hud.debug_vitals.is_empty() and game.hp==live_hp and game.stamina==live_stamina,"Actual Admin reset restores live values without changing game")
	t.hide()
	demo.resume_stage()
	print("HUD vitals audit: ",checks," checks, failures ",failures)
	quit(failures)
