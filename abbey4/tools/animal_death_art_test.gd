extends SceneTree
## Native art checks separated from the gameplay death ledger. Audit every
## direction and frame of grounded creatures, and the new caster registrations.
const Rig=preload("res://enemy_studio_rig.gd")
const DATA=preload("res://art/enemy_shadow_voxels.res")
const FAMILIES:=["hare","doe","stag","crow","tranes","killer_hare","wolf","dog","bear","boar","giant_rat","giant_toad","giant_snake","king_cobra","two_legged_snake","winged_snake","drake","basilisk","dragon"]
const NEW:=["hare","doe","stag","crow","dragon","drake"]
var tests:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	tests+=1
	if not ok:failures+=1;printerr("FAIL ",label)
func coverage(art:Image,mat:Image,bits:BitMap,rect:Rect2i)->bool:
	var a:=art.get_region(rect).get_data();var b:=mat.get_region(rect).get_data()
	var visible:=0
	for y in rect.size.y:
		for x in rect.size.x:
			var i:=4*(y*rect.size.x+x)+3
			if a[i]>0:visible+=1
			if a[i]!=b[i] or bits.get_bitv(rect.position+Vector2i(x,y))!=(a[i]>33):return false
	return visible>5
func aligned(im:Image,r:Rect2i,pivot:Vector2)->Image:
	var cell:=im.get_region(r)
	var result:=Image.create_empty(160,160,false,Image.FORMAT_RGBA8)
	result.blit_rect(cell,Rect2i(Vector2i.ZERO,cell.get_size()),Vector2i(80,90)-Vector2i(pivot))
	return result
func visible_exact(a:Image,b:Image)->bool:
	var x:=a.get_data();var y:=b.get_data()
	for i in range(0,x.size(),4):
		if x[i+3]!=y[i+3]:return false
		if x[i+3]>0 and (x[i]!=y[i] or x[i+1]!=y[i+1] or x[i+2]!=y[i+2]):return false
	return true
func run()->void:
	var models:Dictionary=DATA.get_meta("models")
	for kind:String in FAMILIES:
		var stem:="res://art/amphisbaena" if kind=="dragon" else "res://art/"+kind+"_turn"
		var meta:Resource=load(stem+".tres")
		var color:Image=(load(stem+".png") as Texture2D).get_image()
		var material:Image=(load(stem+"_spec.png") as Texture2D).get_image()
		var mask:BitMap=load(stem+"_hit_mask.res")
		var span:Vector2i=meta.get_meta("clips").Fall
		var stride:int=meta.get_meta("directions",16 if kind=="dragon" else 8)
		var rects:Array=meta.get_meta("cells")
		var pivots:PackedVector2Array=meta.get_meta("anchors")
		var pixel_exact:=true;var varied:=true
		for h in stride:
			var start:Image=aligned(color,rects[span.x*stride+h],pivots[span.x*stride+h])
			var final:Image=aligned(color,rects[(span.x+span.y-1)*stride+h],pivots[(span.x+span.y-1)*stride+h])
			varied=varied and not visible_exact(start,final)
			for f in span.y:
				var k:=(span.x+f)*stride+h
				pixel_exact=pixel_exact and coverage(color,material,mask,rects[k])
			if kind in NEW:
				check(visible_exact(start,aligned(color,rects[h],pivots[h])),kind+" heading "+str(h)+" exact transition starts in original standing pigment")
		check(pixel_exact and varied,kind+" all registered native Fall pigment/material/masks and nonstatic motion")
		if kind in NEW:
			var frame_model:Dictionary=models[kind+"_fall"]
			check(span.y==12 and frame_model.bounds.size()==12,kind+" twelve independent true posed caster tiles")
			check(float(frame_model.bounds[-1][5])-float(frame_model.bounds[-1][2])<(float(frame_model.bounds[0][5])-float(frame_model.bounds[0][2]))*.72,kind+" final collapse substantially reduces physical height")
		var rig:=Rig.new();rig.select_entity(kind)
		check(rig.motions().has("Fall"),kind+" actual Studio exposes authored Fall")
	print("Animal native death art: ",tests," checks, ",failures," failures")
	quit(failures)
