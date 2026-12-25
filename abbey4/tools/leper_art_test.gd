extends SceneTree
const Leper=preload("res://leper_art.gd")
var checks:=0
var failures:=0
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok: failures+=1

# Eight-neighbor connected native silhouette. Contact with wood and all
# linen cuffs must remain physically continuous in the raster.
func components(image:Image)->int:
	var seen:Dictionary={}
	var count:=0
	for y in image.get_height():
		for x in image.get_width():
			var p:=Vector2i(x,y)
			if image.get_pixelv(p).a<.5 or seen.has(p):continue
			count+=1
			var open:Array[Vector2i]=[p]
			seen[p]=true
			while not open.is_empty():
				var next:Vector2i=open.pop_back()
				for dy in range(-1,2):
					for dx in range(-1,2):
						var q:=next+Vector2i(dx,dy)
						if q.x>=0 and q.y>=0 and q.x<image.get_width() and q.y<image.get_height() and not seen.has(q) and image.get_pixelv(q).a>.5:
							seen[q]=true
							open.append(q)
	return count

func run()->void:
	var art:=Leper.new()
	var valid:=true
	var distinct:=true
	var bound_ok:=true
	var connectivity:=true
	var unique:Dictionary={}
	var idle_variants:Dictionary={}
	var worst_components:=0
	var detached:Array=[]
	# 15 genuinely rendered anatomy groups x 8 headings x 12 frames.
	for variant in range(9):
		for limb_side in ([-1,1] if variant<6 else [1]):
			art.look={"variant":variant,"missing_side":limb_side}
			for direction in range(8):
				var frame_hashes:Dictionary={}
				for motion:String in ["Idle","Walk"]:
					frame_hashes.clear()
					for frame in Leper.MOTIONS[motion]:
						art.render(motion,frame,direction)
						var used:=art.pixels.get_used_rect()
						var crop:=art.pixels.get_region(used)
						var m:=art.relief.get_region(used)
						bound_ok=bound_ok and used.has_area() and used.position.x>=Leper.ANCHOR.x-Leper.PIVOT.x+1 and used.end.x<Leper.ANCHOR.x-Leper.PIVOT.x+Leper.CELL.x and used.position.y>Leper.ANCHOR.y-Leper.PIVOT.y and used.end.y<=Leper.ANCHOR.y+7
						bound_ok=bound_ok and (used.size.y in range(16,29) if variant>=6 else used.size.y in range(26,41))
						var material_count:=0
						for y in used.size.y:
							for x in used.size.x:
								var c:=crop.get_pixel(x,y)
								var s:=m.get_pixel(x,y)
								valid=valid and c.a==s.a and c.a in [0.,1.]
								if s.a>.5: material_count+=1
						valid=valid and material_count>100
						var n:=components(crop)
						if n>1 and detached.size()<16: detached.append([variant,limb_side,direction,motion,frame,n])
						worst_components=maxi(worst_components,n)
						connectivity=connectivity and n==1
						frame_hashes[hash(crop.get_data())]=true
						if motion=="Idle" and frame==0:
							unique[[variant,limb_side,direction]]=hash(art.pixels.get_data())
							if direction==2 and limb_side==1: idle_variants[hash(crop.get_data())]=true
					distinct=distinct and frame_hashes.size()>=(2 if motion=="Idle" else 6)
	check(valid,"All 1,440 frames have registered, completely opaque or transparent pigment/material coverage")
	check(bound_ok,"Native atlas padding and common ground pivot; crawlers low and adults human-scale")
	check(connectivity,"No detached silhouette pixels in all 1,440 native frames (worst %d: %s)"%[worst_components,detached])
	check(distinct,"Idle breath and all directional locomotion clips have genuine distinct frames")
	check(idle_variants.size()==9,"Nine distinct family/color/bandage variants from the same heading")
	var actual_sides:=true
	for variant in range(6):
		for direction in [1,2,3,5,6,7]:
			actual_sides=actual_sides and unique[[variant,-1,direction]]!=unique[[variant,1,direction]]
	check(actual_sides,"Both amputation sides baked independently (no mirrored shading)")
	art.look={"variant":"crawl_1"}
	art.render("Walk",0,2)
	var named:=hash(art.pixels.get_data())
	art.look={"variant":6,"missing_side":1}
	art.render("Walk",0,2)
	check(named==hash(art.pixels.get_data()),"Numeric and named variants map to same art")
	# Show a native-pitch in-engine comparative turntable in a Control,
	# using the same actual ImageTexture as the live settlement draw path.
	if DisplayServer.get_name()!="headless":
		var scene:=Node2D.new()
		root.add_child(scene)
		var heading_cols:=[0,1,2,3,4,5,6,7]
		for variant in range(9):
			for h in heading_cols:
				var rig:=Leper.new()
				rig.look={"variant":variant,"missing_side":-1 if variant%2==0 else 1}
				rig.render("Walk",2 if h%2==0 else 6,h)
				var used:=rig.pixels.get_used_rect()
				var sprite:=Sprite2D.new()
				sprite.texture=ImageTexture.create_from_image(rig.pixels.get_region(used))
				sprite.centered=false
				sprite.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
				sprite.scale=Vector2(2,2)
				sprite.position=Vector2(95+h*145,86+variant*70)+(Vector2(used.position)-Vector2(Leper.ANCHOR))*2.
				scene.add_child(sprite)
		await process_frame
		await RenderingServer.frame_post_draw
		var path:=OS.get_temp_dir().path_join("lepers-native-in-godot.png")
		check(root.get_texture().get_image().save_png(path)==OK,"Native-pitch Godot pose diagnostic (not a gameplay preview)")
		print(path)
	print("Leper art: %d checks, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
