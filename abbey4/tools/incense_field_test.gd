extends SceneTree

const Field=preload("res://incense_field.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func room(at:Vector2)->bool:return Rect2(0,0,144,144).has_point(at)
func large(at:Vector2)->bool:return Rect2(0,0,432,432).has_point(at)
func narrow(at:Vector2)->bool:return room(at) and not (at.x>=4. and at.x<12.)
func separated(at:Vector2)->bool:return Rect2(0,0,144,144).has_point(at) or Rect2(152,0,144,144).has_point(at)
func mass(f)->float:
	var sum:=0.
	for x:float in f.total.values():sum+=x
	return sum
func coverage(f,box:Rect2,min_alpha:float)->float:
	var n:=0;var lit:=0
	for y in range(int(box.position.y)+12,int(box.end.y),24):
		for x in range(int(box.position.x)+12,int(box.end.x),24):
			n+=1
			if Field.opacity(f.sample(Vector2(x,y)))>=min_alpha:lit+=1
	return float(lit)/maxi(1,n)

class Preview extends Node2D:
	var small
	var large
	func _draw()->void:
		draw_rect(Rect2(0,0,1280,720),Color("222221"))
		for pair in [[small,Rect2(0,0,144,144),Vector2(70,80)],[large,Rect2(0,0,432,432),Vector2(470,62)]]:
			var box:Rect2=pair[1];var corner:Vector2=pair[2]
			draw_set_transform(corner,0.,Vector2(1.5,1.5))
			for y in range(0,int(box.size.y),24):
				for x in range(0,int(box.size.x),48):
					var light:=Color("565047") if (x+y)%48==0 else Color("61584b")
					draw_rect(Rect2(x+1,y+1,48-2,24-2).intersection(box),light)
			draw_rect(Rect2(box.position,box.size),Color("897454"),false,3.)
			draw_rect(Rect2(box.get_center()-Vector2(8,16),Vector2(16,32)),Color("473322"))
			pair[0].draw(self)

func run()->void:
	var f:=Field.new()
	check(not f.has_live() and f.active_count()==0,"Empty field starts with no work")
	var p:=Vector2(72,72)
	f.emit(p,"frankincense",1.,true)
	check(f.has_live(),"Queued emission wakes simulation")
	var queued:=Field.new();queued.restore(f.snapshot());queued.step(0.,false,room)
	check(queued.active_count()==5 and absf(mass(queued)-6.)<.001,"An unflushed queued emission survives a checkpoint")
	f.step(0.,false,room)
	check(f.active_count()==5 and absf(mass(f)-6.)<.001 and f.sample(p,"frankincense")>2.,"Single swing distributes six mass across five connected cells")
	var rev:int=f.revision
	f.step(.10,false,room)
	check(f.revision==rev,"No redraw revision between fixed ticks")
	f.step(.15,false,room)
	check(f.revision>rev and mass(f)<6. and mass(f)>5.8,"Fixed step decays and conserves most open mass")
	var before:=mass(f)
	f.emit(p,"myrrh",.12,false);f.step(0.,false,room)
	check(f.sample(p,"myrrh")>.09 and absf(mass(f)-before-.096)<.001 and f.avoidance_cost(p,"frankincense")>f.avoidance_cost(p,"myrrh"),"Passive sparse smoke, distinct fuel concentrations and optional query cost")
	var saved:=f.snapshot();var restored:=Field.new();restored.restore(saved)
	check(restored.snapshot()==saved and restored.active_regions().size()==f.active_count() and restored.active_bounds()==f.active_bounds(),"Sparse fuel/state snapshot round-trips exactly; query regions")
	f.clear();check(not f.has_live() and f.active_count()==0,"Clear retires all state")
	var a:=Field.new();var b:=Field.new()
	for v in [a,b]:v.emit(p,"frankincense",1.,true)
	for i in 12:a.step(.25,false,room)
	for i in 60:b.step(.05,false,room)
	check(a.fuels==b.fuels and is_equal_approx(a.carry,b.carry),"Same fixed steps under different frame schedules")
	var blocked:=Field.new();blocked.emit(Vector2(133,72),"myrrh",1.,true)
	for i in 180:blocked.step(.25,false,separated)
	check(blocked.total.keys().all(func(k):return room(Field.center(k))) and blocked.sample(Vector2(180,72))==0.,"No diffusion through the eight-unit separating wall")
	var sliver:=Field.new();sliver.emit(Vector2(15,72),"myrrh",1.,true);sliver.step(0.,false,narrow)
	check(sliver.total.has(Vector2i(0,3)) and sliver.sample(Vector2(9,72))==0. and sliver.sample(Vector2(15,72))>0.,"Blocked point inside occupied tile has zero query concentration")
	sliver._build_mesh()
	var vertices:PackedVector3Array=sliver._mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var wall_clear:=true
	var exposed:=false
	for i in range(0,vertices.size(),4):
		var rect:=Rect2(Vector2(vertices[i].x,vertices[i].y),Vector2(vertices[i+3].x-vertices[i].x,vertices[i+3].y-vertices[i].y))
		for y in range(int(rect.position.y)+1,int(rect.end.y),2):
			for x in range(int(rect.position.x)+1,int(rect.end.x),2):
				wall_clear=wall_clear and narrow(Vector2(x,y))
				if x==15 and y==73:exposed=true
	check(wall_clear and exposed,"Actual mesh has no native coverage over an eight-unit wall offset inside an occupied tile")
	var small:=Field.new();var big:=Field.new();var outdoor:=Field.new()
	for i in 24:
		if i%4==0:
			small.emit(p,"frankincense",1.,true)
			big.emit(Vector2(216,216),"frankincense",1.,true)
			outdoor.emit(p,"frankincense",1.,true)
		small.step(.25,false,room);big.step(.25,false,large);outdoor.step(.25,true)
	for i in range(24,60):
		if i%4==0:
			small.emit(p,"frankincense",1.,true)
			big.emit(Vector2(216,216),"frankincense",1.,true)
			outdoor.emit(p,"frankincense",1.,true)
		small.step(.25,false,room);big.step(.25,false,large);outdoor.step(.25,true)
	var small_cover:=coverage(small,Rect2(0,0,144,144),.10)
	var big_cover:=coverage(big,Rect2(0,0,432,432),.10)
	print("Indoor coverage small ",small_cover," large ",big_cover," center alpha ",Field.opacity(small.sample(p))," total ",mass(small)," outdoor mass ",mass(outdoor))
	check(small_cover>.88 and big_cover<.45 and Field.opacity(small.sample(p))>.26 and Field.opacity(small.sample(p))<=Field.MAX_ALPHA,"Repeated sweeps envelop small rooms but not large halls")
	var small_mass:=mass(small);var out_mass:=mass(outdoor)
	for i in 32:outdoor.step(.25,true);small.step(.25,false,room)
	check(mass(outdoor)<out_mass*.08 and mass(small)>small_mass*.7,"Outdoors disperses rapidly; indoor cloud lingers")
	var old_mass:=mass(small);small.advance_absence(45.,false,room)
	check(mass(small)<old_mass*.6 and mass(small)>old_mass*.25,"Bounded off-floor aging retains a reduced indoor cloud")
	small.advance_absence(181.,false,room)
	check(not small.has_live(),"Full rest clears stale fog")
	var stress:=Field.new();var t0:=Time.get_ticks_usec()
	for i in 180:
		stress.emit(Vector2((i%18)*48,(i/18)*48),"incense_"+str(i%10),1.,true)
		stress.step(.25,false)
	var entries:=0
	for values:Dictionary in stress.fuels.values():entries+=values.size()
	print("Stress ",entries," entries, ",stress.active_count()," cells, ",stress.fuels.size()," fuels, total ms ",float(Time.get_ticks_usec()-t0)/1000.)
	check(entries<=Field.MAX_ENTRIES and stress.fuels.size()<=Field.MAX_FUELS,"Bounded memory under dispersed multi-fuel emission")
	var build_start:=Time.get_ticks_usec();stress._build_mesh();print("Worst bounded mesh build ms ",float(Time.get_ticks_usec()-build_start)/1000.)
	check(stress._mesh!=null and stress._mesh.get_surface_count()==1,"One cached aggregate mesh, no per-cell alpha stacking")
	if DisplayServer.get_name()!="headless":
		var preview:=Preview.new();preview.small=Field.new();preview.large=big
		for i in 60:
			if i%4==0:preview.small.emit(p,"frankincense",1.,true)
			preview.small.step(.25,false,room)
		root.add_child(preview)
		for i in 5:await process_frame
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		check(image.save_png(OS.get_temp_dir().path_join("kg-incense-field-native.png"))==OK,"Native smoke mesh rendered over scene-like pigment")
	print("Incense field audit: ",checks," checks, failures ",failures)
	quit(failures)
