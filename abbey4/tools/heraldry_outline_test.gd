extends SceneTree
# Outline is a charge-only tincture. Every simple field reaches the exact
# heater silhouette, and changing ink cannot change a chargeless design.
const Pixel=preload("res://arms_pixel_art.gd")
const Pixels=preload("res://arms_pixel_catalog.gd")
const Studio=preload("res://heraldry_studio.gd")
const Arms=preload("res://heraldry.gd")
const Composer=preload("res://arms_composer.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	if not ok:
		failures+=1
		push_error(message)
func decode(value:String)->Image:
	var art:=Image.new()
	check(art.load_png_from_buffer(Marshalls.base64_to_raw(value))==OK,"Invalid PNG")
	return art
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var catalog:=Pixels.catalog()
	var atlas:=Pixels.atlas()
	var shield:=Pixel.stencil()
	var safe:=Pixel.clearance(shield)
	var project:={"version":2,"name":"Outline test","pattern":"plain","charge":"",
		"colors":{"field":"#8a3428","pattern":"#d6b457","charge":"#d8cbd0","outline":"#13f4ff","third":"#315746"}}
	# Compare the opacity at the exact pattern mask, including its point.
	var cases:=0
	for row in catalog.patterns:
		project.pattern=row.id
		for flipped in [false,true]:
			project.flipPattern=flipped
			project.colors.outline="#13f4ff"
			var a:=Studio.render_arms(project)
			project.colors.outline="#d800ff"
			var b:=Studio.render_arms(project)
			check(a.png==b.png and a.pigment_png==b.pigment_png,"Outline changed field pattern "+row.id)
			var art:=decode(a.pigment_png)
			var mask:=shield.duplicate() as Image
			if flipped: mask.flip_x()
			for y in 128:
				for x in 128:
					var v:=art.get_pixel(x,y)
					if mask.get_pixel(x,y).a<.5:
						check(v.a==0.,"Field escaped heater")
						continue
					check(v.a==1. and v in [Color(project.colors.field),Color(project.colors.pattern),Color(project.colors.third)],"Missing or stray field pixel "+row.id)
					if row.id=="plain": check(v==Color(project.colors.field),"Plain field failed to reach edge")
			cases+=1
	# All historical source charge plates are unchanged relative to the
	# published atlas pages; the edge repair touches pattern cells only.
	var page:Image
	for row in catalog.charges:
		var i:=int(row.index)
		if page==null or i%Pixel.PAGE_CELLS==0:
			page=load("res://art/heraldry/page_%02d.res"%(i/Pixel.PAGE_CELLS))
		var original:=page.get_region(Pixel.rect(i%Pixel.PAGE_CELLS))
		var corrected:=atlas.get_region(Pixel.rect(i))
		check(original.get_data()==corrected.get_data(),"Charge plate changed: "+row.id)
	project.pattern="perpale"
	project.flipPattern=false
	project.charge="lion-1"
	project.colors.outline="#13f4ff"
	var a:=Studio.render_arms(project)
	project.colors.outline="#d800ff"
	var b:=Studio.render_arms(project)
	var first:=decode(a.pigment_png)
	var second:=decode(b.pigment_png)
	var changed:=0
	for y in 128:
		for x in 128:
			if first.get_pixel(x,y)==second.get_pixel(x,y): continue
			changed+=1
			check(safe.get_pixel(x,y).a>.5,"Changing charge ink touched an unsafe border pixel")
	check(changed>0,"Charge ink no longer recolorable")
	# The advanced compositor must retain genuine field divisions and
	# heraldic border ordinaries without a decorative tintable stroke.
	var design:={"field":{"kind":"per-pale","colors":["#8a3428","#d6b457"]},"layers":[]}
	project.advanced=design
	project.colors.outline="#13f4ff"
	a=Studio.render_arms(project)
	project.colors.outline="#d800ff"
	b=Studio.render_arms(project)
	check(a.png==b.png and a.pigment_png==b.pigment_png,"Advanced field depends on charge ink")
	design.layers=[{"type":"ordinary","kind":"bordure","color":"#315746"}]
	var bordered:=Studio.render_arms(project)
	check(bordered.pigment_png!=b.pigment_png,"Genuine heraldic bordure was erased")
	design.layers=[{"type":"charges","art":"lion-1","color":"#d8cbd0"}]
	project.colors.outline="#13f4ff"
	a=Studio.render_arms(project)
	project.colors.outline="#d800ff"
	b=Studio.render_arms(project)
	check(a.pigment_png!=b.pigment_png,"Advanced charge ink no longer works")
	var advanced_a:=decode(a.pigment_png)
	var advanced_b:=decode(b.pigment_png)
	for y in 128:
		for x in 128:
			if advanced_a.get_pixel(x,y)!=advanced_b.get_pixel(x,y):
				check(x>=19 and x<109 and y>=4 and y<124,"Advanced charge ink changed border")
	project.erase("advanced")
	project.charge=""
	var modern:=Studio.render_arms(project)
	check(modern.project.fieldEdgeVersion==1,"Missing field-edge version")
	check(not Arms.register(modern).is_empty(),"Arms registration failed")
	# Known native version-one artwork is refreshed in the editor, but the
	# original payload remains loadable and is not changed on disk.
	var old:=modern.duplicate(true)
	old.project.erase("fieldEdgeVersion")
	old.png=a.png
	var editor:=Studio.new()
	root.add_child(editor)
	editor.open(old.project,false,old)
	await process_frame
	check(editor.payload.png==modern.png,"Old native field did not refresh on opening the studio")
	check(Arms.register(old)!="","Legacy PNG payload no longer registers")
	editor.close()
	await process_frame
	print("Field-outline audit: ",cases," simple pattern/flip pairs, ",catalog.charges.size()," untouched charge plates, ",changed," recolored charge pixels. Failures: ",failures)
	quit(failures)
