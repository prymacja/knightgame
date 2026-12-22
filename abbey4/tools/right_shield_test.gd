extends SceneTree
const Arms=preload("res://heraldry.gd")
const Rig=preload("res://wardrobe.gd")
const Studio=preload("res://heraldry_studio.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	if not ok:
		failures+=1
		push_error(message)
func _initialize()->void:
	run.call_deferred()

# Inspect the actual shield part's torso-side edge after the whole knight
# is assembled. This catches sprites hidden behind the torso or repainted
# by the crest detail plane rather than only testing the shield silhouette.
func inspect_rim(rig)->Dictionary:
	for id in rig.sheets:
		if not id.begins_with("heldarm-1"): continue
		var page=rig.sheets[id]
		if not page.frames.has(rig.key): continue
		var entry:Array=page.frames[rig.key]
		var rect:Rect2i=entry[0]
		var start:Vector2i=entry[1]
		var visible:=0
		var tested:=0
		for y in range(2,mini(15,rect.size.y)):
			for x in rect.size.x:
				var c:Color=page.ink.get_pixelv(rect.position+Vector2i(x,y))
				if c.a<=0.: continue
				var at:=start+Vector2i(x,y)
				var screen:=Vector2i(rig.pixels.get_width()-1-at.x,at.y)
				tested+=1
				if rig.pixels.get_pixelv(screen)==c and not rig.visible_stamps.has(at): visible+=1
				break
		return {"visible":visible,"tested":tested,"crest":not entry[2].is_empty()}
	return {}

func run()->void:
	var data:=Studio.render_arms({"version":2,"name":"Right shield regression","pattern":"perpale","charge":"latin-cross",
		"colors":{"field":"#e9e9e5","pattern":"#101010","charge":"#bb202d","outline":"#251f1b","third":"#28642f"}})
	var id:=Arms.register(data)
	var sheet:=Image.create_empty(6*76,2*100,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("191711"))
	var tested:=0
	for kind in ["shield","wooden_shield"]:
		for row in [0,1]:
			for heading in [3,4]:
				for mode in ["Idle","Guard","Raised"]:
					var rig:=Rig.new()
					rig.look.surcoat=row==0
					rig.look.chest="chestplate"
					rig.look.crest=id
					rig.look.right_arm=kind
					rig.look.left_arm="sword"
					var clip:="Guard" if mode=="Guard" else "Idle"
					rig.look.raise=1 if mode=="Raised" else 0
					rig.render(clip,0,heading)
					var evidence:=inspect_rim(rig)
					check(not evidence.is_empty(),"Missing right-hand shield part")
					if not evidence.is_empty():
						var front:bool=heading==3 or mode!="Idle"
						check(evidence.crest==front,"Wrong exposed shield face %s %d %s"%[kind,heading,mode])
						check(evidence.visible>=evidence.tested-2,"Right rim obscured %s %d %s: %s"%[kind,heading,mode,evidence])
					if kind=="shield":
						var col:int=(heading-3)*3+["Idle","Guard","Raised"].find(mode)
						var fine:=rig.fine_pixels()
						sheet.blend_rect(fine,Rect2i(106,84,76,100),Vector2i(col*76,row*100))
					tested+=1
	sheet.resize(sheet.get_width()*2,sheet.get_height()*2,Image.INTERPOLATE_NEAREST)
	sheet.save_png(OS.get_temp_dir().path_join("right-shield-preview.png"))
	print("Checked ",tested," right-hand shield poses, exposed edge and front/back face. Failures: ",failures)
	quit(1 if failures else 0)
