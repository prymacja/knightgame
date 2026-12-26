extends SceneTree
# Ephemeral speech lifecycle and actual entry point in both settlement maps.
const Travel=preload("res://travel_view.gd")
const Village=preload("res://village_view.gd")
const Chatter=preload("res://settlement_chatter.gd")
var checks:=0
var failures:=0
var demo
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func snap()->Image:
	await frames()
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func lifecycle()->void:
	var ch:=Chatter.new()
	ch.reset(42)
	var residents:Array[Dictionary]=[{"id":1},{"id":2},{"id":3}]
	var eligible:=func(_resident,_line):return true
	check(ch.wait>=Chatter.FIRST_MIN and ch.wait<=Chatter.FIRST_MAX and not ch.active(),"Random first delay; no chatter on entry")
	var seen:Dictionary={}
	var varied:=true
	var last:Dictionary={}
	for i in range(50):
		ch.advance(ch.wait,residents,eligible)
		varied=varied and ch.active() and not is_same(ch.actor,last) and ch.line in Chatter.LINES and not seen.has(ch.line)
		seen[ch.line]=true
		last=ch.actor
		ch.advance(Chatter.DURATION,residents,eligible)
		varied=varied and not ch.active() and ch.wait>=Chatter.GAP_MIN and ch.wait<=Chatter.GAP_MAX
	check(Chatter.LINES.size()==50 and seen.size()==50 and varied,"Fifty unique lines, shuffled without replacement, alternating speakers and bounded pauses")
	ch.wait=0.;ch.advance(0.,residents,eligible)
	check(ch.opacity()==0. and ch.rise()==0.,"Line starts fully transparent at its anchor")
	ch.advance(Chatter.FADE_IN,residents,eligible)
	var initial:=ch.rise()
	check(is_equal_approx(ch.opacity(),1.),"Gentle fade-in reaches full lettering opacity")
	ch.advance(2.7,residents,eligible)
	check(ch.rise()>initial and ch.rise()<Chatter.RISE and ch.opacity()>0. and ch.opacity()<1.,"Drifts upward while fading to transparency")
	ch.advance(Chatter.DURATION,residents,eligible)
	check(not ch.active() and ch.opacity()==0.,"Expired line completely removed")
	ch.wait=0.;ch.advance(0.,residents,func(_resident,_line):return false)
	check(not ch.active() and is_equal_approx(ch.wait,Chatter.RETRY),"No visible speaker retries without generating offscreen speech")
	ch.advance(ch.wait,residents,eligible)
	var without:Array[Dictionary]=residents.filter(func(a):return not is_same(a,ch.actor))
	ch.advance(.1,without,eligible)
	check(not ch.active(),"Removed/hired speaker cancels its line")

func choose_view(stage:Travel)->Dictionary:
	# Use an actual clear screen-space witness from the live population,
	# not a synthetic relocated sprite or authoring viewport.
	for actor:Dictionary in stage.inhabitants.actors:
		stage.player=Vector2(actor.position)+Vector2(70.,35.)
		stage._update_camera()
		var labels:=stage.settlement_labels()
		if not stage.chatter_layout(actor,Chatter.LINES[0],0.,labels).is_empty() and not stage.chatter_layout(actor,Chatter.LINES[0],Chatter.RISE,labels).is_empty():return actor
	return {}

func settlement(stage:Travel,label:String)->void:
	stage.set_process(false)
	var chosen:=choose_view(stage)
	check(not chosen.is_empty(),label+" actual visible inhabitant at a scrolled camera position")
	if chosen.is_empty():return
	var rng_state:=stage.inhabitants.rng.state
	stage.chatter.reset(37 if label=="Town" else 96);stage.chatter.wait=0.
	# Start through production advance, using the real visibility predicate.
	stage._advance_chatter(0.)
	check(stage.chatter.active() and stage.inhabitants.rng.state==rng_state,label+" production scheduler chooses a visible resident without consuming the resident RNG")
	if not stage.chatter.active():return
	var actor:=stage.chatter.actor
	var line:=stage.chatter.line
	var labels:=stage.settlement_labels()
	var base:=stage.chatter_layout(actor,line,0.,labels)
	stage._advance_chatter(.6)
	var first:=stage.chatter_layout(actor,line,stage.chatter.rise(),labels)
	check(not base.is_empty() and not first.is_empty() and first.baseline.y<base.baseline.y,label+" actual text moves above the displayed sprite")
	if first.is_empty():return
	check(first.baseline.x==snappedf(first.baseline.x,2.) and first.baseline.y==snappedf(first.baseline.y,2.),label+" dialogue aligned to the native menu grid")
	if DisplayServer.get_name()!="headless":
		stage.queue_redraw()
		var shown:=await snap()
		var early:=stage.chatter.age
		stage.chatter.age=0.
		stage.queue_redraw()
		var clear:=await snap()
		stage.chatter.age=early
		var changed:=0
		var region:Rect2=Rect2(first.rect.position*Vector2(shown.get_size())/Travel.MAP_SIZE,first.rect.size*Vector2(shown.get_size())/Travel.MAP_SIZE)
		for y in range(int(region.position.y),int(region.end.y)):
			for x in range(int(region.position.x),int(region.end.x)):
				if shown.get_pixel(x,y)!=clear.get_pixel(x,y):changed+=1
		check(changed>30,label+" actual visible text changes native framebuffer pixels")
		var out:=OS.get_environment("CHATTER_CAPTURE_DIR")
		if not out.is_empty():shown.save_png(out.path_join(label.to_lower()+"-chatter.png"))
	# Choose a real speaker with enough screen room at every camera zoom.
	# Very edge-dwelling residents legitimately disappear on a wide view.
	var zoom_ok:=false
	for witness:Dictionary in stage.inhabitants.actors:
		var all_zooms:=true
		for zoom in Travel.SETTLEMENT_ZOOMS:
			stage.settlement_zoom=zoom
			stage.player=Vector2(witness.position)+Vector2(0.,Vector2(witness.pose.offset).y)
			stage._update_camera()
			var where:=stage.chatter_layout(witness,line,0.,[])
			var head:=stage._chatter_anchor(witness)
			all_zooms=all_zooms and head.is_finite() and not where.is_empty() and is_equal_approx(where.get("rect",Rect2()).size.x,base.rect.size.x) and Vector2(where.get("baseline",Vector2.INF)).y<=head.y-10.
			if not all_zooms:break
		if all_zooms:zoom_ok=true;break
	check(zoom_ok,label+" text follows live native pose at all four zooms with fixed screen pitch")
	stage.settlement_zoom=1.;stage.player=actor.position;stage._update_camera()
	var current:=stage.chatter_layout(actor,line,0.,[])
	check(not current.is_empty() and stage.chatter_layout(actor,line,0.,[{"rect":current.get("rect",Rect2())}]).is_empty(),label+" service title retains priority")
	var before:=stage.chatter.age
	demo.pause_stage()
	stage._advance_chatter(1.)
	check(stage.chatter.age==before and stage.chatter_layout(actor,line,0.,[]).is_empty(),label+" pause or shop freezes and hides chatter")
	demo.resume_stage();stage.set_process(false)
	stage.camera_offset=Vector2(100000.,100000.)
	check(stage.chatter_layout(actor,line,0.,[]).is_empty(),label+" offscreen speakers do not draw a floating label")
	stage._update_camera()
	stage._advance_chatter(Chatter.DURATION)
	check(not stage.chatter.active(),label+" speech expires on real advance")
func run()->void:
	lifecycle()
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	demo=current_scene.active
	demo.store.directory="user://chatter-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	demo.set_process(false)
	demo.run.minutes=720.;demo._update_hud()
	await settlement(demo.stage,"Town")
	demo.run.village_id="village_west"
	demo._open_surface("village",Village.entry_position("village_west"));await frames()
	await settlement(demo.stage,"Village")
	demo.run.village_id=Village.LEPER_TEST_ID
	demo._open_surface("village",Village.entry_position(Village.LEPER_TEST_ID));await frames()
	check(demo.stage.chatter!=null and not demo.stage.chatter.active() and demo.stage.inhabitants.actors.size()==20,"Village D uses independent ephemeral speech; leper test population unchanged")
	demo._open_surface("world",Vector2.INF);await frames()
	check(demo.stage.mode=="world" and demo.stage.chatter==null,"World Map does not instantiate ambient settlement chatter")
	print("Settlement chatter audit: ",checks," checks, ",failures," failures")
	quit(failures)
