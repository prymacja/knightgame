extends SceneTree
# Trace the actual Wardrobe compositor and check native overlap witnesses.
const Art=preload("res://angel_art.gd")
const Rig=preload("res://wardrobe.gd")
class TracedRig extends "res://wardrobe.gd":
	var sequence:Array[String]=[]
	var halo_pixels:Dictionary={}
	var over_far_feather:=0
	var under_near_feather:=0
	func feather(c:Color)->bool:
		return c.a>.99 and absf(c.r-Art.FEATHER_MAT.r)<.006 and absf(c.g-Art.FEATHER_MAT.g)<.006
	func draw_angel_wings(front:bool)->void:
		sequence.append("near wings" if front else "far wings")
		super(front)
		if front:
			for at:Vector2i in halo_pixels:
				if feather(relief.get_pixelv(at)) and pixels.get_pixelv(at)!=halo_pixels[at]:under_near_feather+=1
	func draw_angel_halo(front:bool)->void:
		if Art.halo_front(j.fore)!=front:
			super(front)
			return
		sequence.append("halo")
		var before:Image=pixels.duplicate()
		var old_mat:Image=relief.duplicate()
		super(front)
		for y in pixels.get_height():
			for x in pixels.get_width():
				var at:=Vector2i(x,y)
				var pigment:=pixels.get_pixelv(at)
				if pigment==before.get_pixelv(at):continue
				halo_pixels[at]=pigment
				if not front and feather(old_mat.get_pixelv(at)):over_far_feather+=1
	func paint_head()->void:
		sequence.append("head")
		super()
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func run()->void:
	var r:=TracedRig.new()
	r.look=Rig.DEFAULT.duplicate(true)
	r.look.merge({"angel":true,"wing_open":false,"hair_color":Color(Art.HAIR_SWATCHES[0]),"tunic":true,"chest":"","head":"","right_arm":"","left_arm":"","cape":""},true)
	for outfit in 2:
		if outfit==1:r.look.merge({"chest":"chestplate","head":"helmet","cape":"cloak_down","right_arm":"sword","left_arm":"shield"},true)
		for heading in 8:
			for pose in [["Idle",0],["Walk",3],["WingOpen",0],["WingFlap",7],["Sit",0],["Prostration",8]]:
				r.sequence.clear()
				r.halo_pixels.clear()
				r.last=[]
				r.render(pose[0],pose[1],heading)
				var halo:=r.sequence.find("halo")
				var head:=r.sequence.find("head")
				var near_wings:=r.sequence.find("near wings")
				var far_wings:=r.sequence.find("far wings")
				var rear:=Art.halo_front(r.j.fore)
				var correct:=halo>=0 and head>=0 and r.sequence.count("halo")==1 and r.sequence.count("head")==1
				var profile:=absf(r.j.fore.x)>.95
				correct=correct and (head<halo and halo<near_wings if rear else far_wings<near_wings and near_wings<halo and halo<head if profile else far_wings<halo and halo<head and halo<near_wings)
				check(correct,"Halo sits between actual head and wing planes %d/%d/%s"%[outfit,heading,pose[0]])
				if profile and pose[0] in ["Idle","Walk","WingOpen","WingFlap"]:
					var count:=0
					var top:int=r.relief.get_height();var bottom:=-1
					var bounds:Rect2i=r.relief.get_used_rect()
					for y in range(bounds.position.y,bounds.end.y):
						for x in range(bounds.position.x,bounds.end.x):
							var c:Color=r.relief.get_pixel(x,y)
							if c.a>.99 and absf(c.r-Art.HALO_MAT.r)<.005 and absf(c.g-Art.HALO_MAT.g)<.005 and absf(c.b-Art.HALO_MAT.b)<.005:
								count+=1;top=mini(top,y);bottom=maxi(bottom,y)
					check(count>=6 and bottom-top>=5,"Profile shows a real gold edge even with near wing spread or flapping %d/%d/%s"%[outfit,heading,pose[0]])
	check(r.over_far_feather>0 and r.under_near_feather>0,"Real rendered overlap: halo overlays far feathers, near feathers overwrite halo")
	print("Angel halo layering audit: ",checks," checks, ",failures," failures")
	quit(failures)
