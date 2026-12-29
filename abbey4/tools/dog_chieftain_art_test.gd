extends SceneTree
## Exact native registration for the independently articulated giant Cynocephalus.
const STEM="res://art/dog_chieftain_turn"
const Rig=preload("res://wardrobe.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func pixels(path:String)->Image:
	var result:Image=load(path).get_image()
	if result.is_compressed():result.decompress()
	result.convert(Image.FORMAT_RGBA8)
	return result
func run()->void:
	var atlas:Resource=load(STEM+".tres")
	var clips:Dictionary=atlas.get_meta("clips")
	var cells:Array=atlas.get_meta("cells")
	var anchors:PackedVector2Array=atlas.get_meta("anchors")
	var tips:PackedVector2Array=atlas.get_meta("weapon_tips")
	var grips:PackedVector2Array=atlas.get_meta("grips")
	var ink:=pixels(STEM+".png")
	var material:=pixels(STEM+"_spec.png")
	var palette:=pixels(STEM+"_palette.png")
	var height:=pixels(STEM+"_receiver.png")
	var full:BitMap=load(STEM+"_hit_mask.res")
	var body:BitMap=load(STEM+"_body_hit_mask.res")
	var registrations:Dictionary={"Idle":Vector2i(0,6),"Walk":Vector2i(6,8),"Stalk":Vector2i(14,8),"Smash":Vector2i(22,10),"Stab":Vector2i(32,10),"Dash":Vector2i(42,8),"Recoil":Vector2i(50,6),"Fall":Vector2i(56,10),"Strike":Vector2i(22,10),"Guard":Vector2i(14,8)}
	check(clips==registrations and cells.size()==528 and anchors.size()==528 and tips.size()==528 and grips.size()==528 and atlas.get_meta("directions")==8,"All eight headings across 66 distinct physically authored motions and two exact compatibility aliases")
	check(ink.get_size()==material.get_size() and ink.get_size()==palette.get_size() and ink.get_size()==height.get_size() and ink.get_size()==full.get_size() and ink.get_size()==body.get_size(),"All four pigment/material planes and two physical BitMaps share the packed native atlas")
	var valid:=true
	var clipped:=true
	var masks:=true
	var body_heights:Array[int]=[]
	var red_count:Array[int]=[]
	var tall:=0
	var all_weapons:=0
	var contact_weapons:=true
	var max_z:=0
	for index in cells.size():
		var cell:Rect2i=cells[index]
		var alpha:=ink.get_region(cell).get_used_rect()
		clipped=clipped and Rect2i(Vector2i.ONE,cell.size-Vector2i(2,2)).encloses(alpha)
		var body_extent:=Rect2i()
		var red:=0
		var weapon:=0
		for y in range(cell.position.y,cell.end.y):
			for x in range(cell.position.x,cell.end.x):
				var p:=Vector2i(x,y)
				var c:=ink.get_pixelv(p)
				var on:=c.a>.5
				var b:=body.get_bitv(p)
				var z:=height.get_pixelv(p)
				valid=valid and on==(material.get_pixelv(p).a>.5) and on==(palette.get_pixelv(p).a>.5) and on==(z.a>.5)
				masks=masks and on==full.get_bitv(p) and (not b or on)
				if b:body_extent=body_extent.merge(Rect2i(p,Vector2i.ONE)) if body_extent.has_area() else Rect2i(p,Vector2i.ONE)
				elif on:weapon+=1
				if on and c.r>.46 and c.r>c.g*2.7 and c.r>c.b*2.4:red+=1
				if on:max_z=maxi(max_z,z.r8)
				if on and z.r8>120:tall+=1
		if index<8:body_heights.append(body_extent.size.y);red_count.append(red)
		all_weapons+=weapon
		if index/8 in [int(clips.Smash.x)+6,int(clips.Stab.x)+6]:contact_weapons=contact_weapons and weapon>=20
	check(valid and clipped,"Every authored frame has an unclipped native silhouette with exact material, palette and physical-height coverage")
	check(masks and all_weapons>20000 and contact_weapons,"Weapon-only pixels in every extended attack are excluded from the separate contact silhouette; full-render alpha remains exact")
	check(tall>0 and max_z>150,"Native receiver retains genuinely giant heights and raised blade rather than 64-unit clamp")
	# Compare against the actual ordinary Cynocephalus in the same project.
	var rig:=Rig.new()
	rig.look=Rig.DEFAULT.duplicate(true)
	rig.look.merge({"cynocephalus":true,"skin":2,"head":"","hood":"","coif_layer":"","tunic":false,"garment":"","chest":"","padding_layer":"","mail_layer":"","surcoat":false,"cape":"","right_arm":"","left_arm":""},true)
	var old_heights:Array[int]=[]
	var scale_good:=true
	for h in 8:
		rig.render("Idle",0,h)
		var old:=rig.pixels.get_used_rect().size.y
		old_heights.append(old)
		var ratio:=float(body_heights[h])/old
		scale_good=scale_good and ratio>1.75 and ratio<2.35
	print("Ordinary Cynocephali heights ",old_heights,"; Chieftain body-only heights ",body_heights,"; visible red eyes ",red_count,"; max physical receiver height ",max_z)
	check(scale_good,"Genuine body-only silhouette is approximately 2x ordinary Cynocephalus at identical pixel pitch in every heading")
	check(red_count[0]>0 and red_count[2]>=2 and red_count[4]>0 and red_count[6]==0,"Tiny red eyes are visible in front and profiles, never pure rear")
	# The stored grip and blade tip are native offsets from the same anchor;
	# the full-extension and ground-smash profiles are not scaled copies.
	var smash_index:int=(clips.Smash.x+6)*8
	var stab_index:int=(clips.Stab.x+6)*8
	var smash_raised_index:int=(clips.Smash.x+3)*8
	check(tips[smash_index].x>45 and tips[stab_index].x>60 and tips[smash_index].y>tips[smash_raised_index].y+50 and absf(grips[stab_index].x-grips[smash_index].x)>5,"Actual forward smash and full-extension stab contact landmarks, with readable raised anticipation")
	var shadow:Resource=load("res://art/enemy_shadow_voxels.res")
	var model:Dictionary=shadow.get_meta("models").dog_chieftain
	check(model.bounds.size()==66 and model.bounds[slides(clips,"Smash",3)][5]>model.bounds[slides(clips,"Idle",0)][5] and model.bounds[slides(clips,"Fall",9)][5]<model.bounds[slides(clips,"Idle",0)][5]/2.,"Each canonical pose has a matching registered half-scale physical caster, including raised weapon and terminal collapsed shape")
	var preview:Resource=load(STEM+"_preview.res")
	var crop_sheet:Texture2D=preview.get_meta("texture")
	var crop_image:=crop_sheet.get_image()
	var preview_cells:Array=preview.get_meta("cells")
	var preview_anchors:PackedVector2Array=preview.get_meta("anchors")
	var exact:=true
	for index in preview_cells.size():
		exact=exact and crop_image.get_region(preview_cells[index]).get_data()==ink.get_region(cells[index]).get_data() and preview_anchors[index]==anchors[index]
	check(exact and preview_cells.size()==48,"Compact actual enemy preview is native identical Idle pixels and pivots, no smoothing or resampling")
	print("Dog-Headed Chieftain art audit: ",checks," checks, ",failures," failures")
	quit(failures)
func slides(clips:Dictionary,name:String,frame:int)->int:return clips[name].x+frame
