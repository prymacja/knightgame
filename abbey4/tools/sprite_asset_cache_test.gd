extends SceneTree
# Original eager readback/packing oracle, exact native data, plus actual
# production preview-only visits and retained mutable CPU canvas clients.
const Enemy=preload("res://enemy_studio_rig.gd")
const Rig=preload("res://wardrobe.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
class LegacyParts:
	var ink:=Image.create_empty(256,32,false,Image.FORMAT_RGBA8)
	var map:=ink.duplicate()
	var cursor:=Vector2i.ZERO
	var bottom:=0
	var frames:Dictionary={}
	func add(id:Vector3i,a:Image,b:Image)->void:
		var box:=a.get_used_rect()
		if cursor.x+box.size.x>256:cursor=Vector2i(0,bottom)
		bottom=maxi(bottom,cursor.y+box.size.y)
		while bottom>ink.get_height():
			for page in [ink,map]:
				var copy:Image=page.duplicate()
				page.crop(256,page.get_height()*2)
				page.blit_rect(copy,copy.get_used_rect(),copy.get_used_rect().position)
		frames[id]=[Rect2i(cursor,box.size),box.position]
		for pair in [[ink,a],[map,b]]:pair[0].blit_rect(pair[1],box,cursor)
		cursor.x+=box.size.x
var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL "+msg)
func settle()->void:
	await process_frame
	await process_frame
	if graphical:await RenderingServer.frame_post_draw
func decode(tex:Texture2D)->Image:
	var img:=tex.get_image()
	if img.is_compressed():img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img
func padded(crop:Image,model)->Image:
	var full:=Image.create_empty(model.extent.size.x,model.extent.size.y,false,Image.FORMAT_RGBA8)
	full.fill(Color.TRANSPARENT)
	full.blit_rect(crop,Rect2i(Vector2i.ZERO,crop.get_size()),Vector2i(model.display_anchor()-model.anchor))
	return full
func compare_native(model,source:Image,material:Image)->bool:
	return model.native_pixels.get_data()==source.get_region(model.region).get_data() and model.native_material.get_data()==material.get_region(model.region).get_data()
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	# Every page growth is exactly the original pigment, material and
	# frame placement, including the transparent native padding.
	var old:=LegacyParts.new()
	var actual:=Rig.Parts.new()
	var a:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8);var b:=a.duplicate()
	var rng:=RandomNumberGenerator.new();rng.seed=7381
	for i in 200:
		a.fill(Color.TRANSPARENT);b.fill(Color.TRANSPARENT)
		var box:=Rect2i(rng.randi_range(0,30),rng.randi_range(0,65),rng.randi_range(1,80),rng.randi_range(1,65))
		a.fill_rect(box,Color(.25,.33,.13));b.fill_rect(box,Color(.06,.43,.01))
		if i%13==0:a.set_pixelv(box.position,Color.TRANSPARENT);b.set_pixelv(box.position,Color.TRANSPARENT)
		var key:=Vector3i(i,i%3,i%8)
		old.add(key,a,b);actual.add(key,a,b)
		check(old.frames[key]==actual.frames[key] and old.ink.get_size()==actual.ink.get_size(),"Exact part placement")
		if i%11==0:check(old.ink.get_data()==actual.ink.get_data() and old.map.get_data()==actual.map.get_data(),"Exact raster growth and transparent page bytes")
	check(old.ink.get_data()==actual.ink.get_data() and old.map.get_data()==actual.map.get_data(),"Complete legacy part pages byte-identical")
	var studio:=Studio.new()
	root.add_child(studio)
	await settle()
	studio.set_process(false);studio.playing=false;studio.turning=false
	for id in ["dragon","drake","basilisk","wolf","bear","giant_toad","stag"]:
		studio._set_body_type(id)
		await settle()
		var model=studio.enemy_model
		var locomotion:="Walk" if model.motions().has("Walk") else "Run"
		studio.clip=locomotion
		for heading in 8:
			for f in 3:
				studio.heading=heading;studio.clock=float(f);studio._process(0.)
		check(model._sheet==null and model._relief==null and model._material_ids==null and model._native_pixels==null and model._native_material==null and not model._preview_observed,id+" actual preview never reads or crops CPU image")
		check(studio.image.texture==model.preview_atlas and model.display_texture()==model.preview_atlas,id+" uses original persistent atlas")
		var path:="res://art/"+str(Enemy.ENEMIES[id].sheet)
		var source:=decode(load(path+".png"))
		var material:=decode(load(path+"_spec.png"))
		check(compare_native(model,source,material),id+" explicit crop and material exactly match eager oracle")
		var canvas:Image=model.display_pixels()
		check(canvas.get_data()==padded(source.get_region(model.region),model).get_data(),id+" padded original CPU canvas exactly reconstructed")
		studio.heading=1;studio.clock=1.;studio._process(0.)
		check(canvas==model.display_pixels() and canvas.get_data()==padded(source.get_region(model.region),model).get_data(),id+" retained live CPU image remains exact")
		if not Enemy.default_palette(id).is_empty():
			var palette:=Enemy.default_palette(id);var key:String=palette.keys()[0]
			model.look.palette[key]="dd85aa"
			studio.clock=2.;studio._process(0.)
			var expected:=source.get_region(model.region)
			for y in expected.get_height():
				for x in expected.get_width():
					var at:=Vector2i(x,y);var c:=expected.get_pixelv(at)
					if c.a>0. and model._group_at(c,model.region.position+at)==key:expected.set_pixelv(at,Enemy.shifted(c,Color(palette[key]),Color("dd85aa")))
			check(model.native_pixels.get_data()==expected.get_data() and model.native_material.get_data()==material.get_region(model.region).get_data(),id+" palette changes only requested native pixels")
			check(canvas.get_data()==padded(expected,model).get_data(),id+" palette CPU canvas exact")
			model.look.palette=palette;studio._process(0.)
			check(model.display_texture()==model.preview_atlas and compare_native(model,source,material),id+" edited palette returns identical original atlas")
		var area:=Area.new();area.configure_preview(model,id,{})
		root.add_child(area);area.set_physics_process(false)
		await settle()
		area.pose_clip=locomotion;area.pose_frame=1;area.facing=Vector2.DOWN;area.queue_redraw()
		await settle()
		check(area.preview_model._sheet==null and area.preview_model._relief==null and area.preview_model._material_ids==null and area.preview_texture is AtlasTexture,id+" actual detached Test reads no CPU images")
		if graphical and id=="drake":
			var out:=OS.get_temp_dir().path_join("sprite-lazy-atlas-test.png")
			check(root.get_texture().get_image().save_png(out)==OK,"Actual detached production screenshot")
		area.queue_free();await settle()
		if graphical and id=="drake":
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("sprite-lazy-atlas-studio.png"))
	studio.queue_free()
	print("Sprite asset cache: ",checks," checks, ",failures," failures")
	quit(failures)
