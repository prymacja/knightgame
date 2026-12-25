extends SceneTree
# Test the real native compositor, not a separately drawn turntable.
const Rig=preload("res://wardrobe.gd")
const Art=preload("res://angel_art.gd")
class TracedRig extends "res://wardrobe.gd":
	var near_done:=false
	var late_gear:=false
	var shield_hidden:=0
	var sword_hidden:=0
	var bad_mask:=false
	var traced_sword_pixels:Dictionary={}
	var witnesses:Dictionary={}
	func reset_trace()->void:
		near_done=false;late_gear=false;shield_hidden=0;sword_hidden=0;bad_mask=false
		traced_sword_pixels.clear();witnesses.clear()
	func part(name:String,draw:Callable,color:=Color.WHITE,cloth:=false,shield_part:=false)->void:
		var gear:=name.begins_with("held") or name.begins_with("taunt ") or name.begins_with("east front bowl") or name.begins_with("rear bowl") or name.begins_with("near shield") or name.begins_with("near grip") or name.begins_with("arm") or name.begins_with("upperarm") or name.begins_with("lowerarm") or name.begins_with("fist") or name.begins_with("throw flask") or name.begins_with("rest arm") or name.begins_with("gesture hand") or name.begins_with("lute")
		if near_done and gear:late_gear=true
		var sword:=gear and name.contains("sword") and (name.begins_with("held") or name.begins_with("taunt held"))
		var before:Image=pixels.duplicate() if sword else null
		super(name,draw,color,cloth,shield_part)
		if sword:
			var bounds:=pixels.get_used_rect()
			for y in range(bounds.position.y,bounds.end.y):
				for x in range(bounds.position.x,bounds.end.x):
					var at:=Vector2i(x,y)
					var ink:=pixels.get_pixelv(at)
					if ink!=before.get_pixelv(at):traced_sword_pixels[at]=[ink,relief.get_pixelv(at)]
	func resolve_strike_depth()->void:
		if near_done:late_gear=true
		super()
	func draw_angel_wings(front:bool)->void:
		if not front:super(false);return
		var old_shield:=shield_face_pixels.duplicate()
		var old_sword:Dictionary={}
		for at:Vector2i in traced_sword_pixels:
			var c:Array=traced_sword_pixels[at]
			if pixels.get_pixelv(at)==c[0] and relief.get_pixelv(at)==c[1]:old_sword[at]=true
		var projected:=Image.create_empty(pixels.get_width(),pixels.get_height(),false,Image.FORMAT_RGBA8)
		var projected_mat:=projected.duplicate()
		for side:int in [-int(j.near),int(j.near)]:
			if Art.front_side(j.fore,j.right,side):
				Art.paint_wing(projected,projected_mat,origin,angel_root(),j.fore,side,angel_wing_phase,mirror)
		super(true)
		near_done=true
		for at:Vector2i in old_shield:
			if projected.get_pixelv(at).a>.99:
				shield_hidden+=1
				bad_mask=bad_mask or shield_face_pixels.has(at) or visible_stamps.has(at)
				witnesses[at]=[projected.get_pixelv(at),projected_mat.get_pixelv(at)]
				bad_mask=bad_mask or pixels.get_pixelv(at)!=witnesses[at][0] or relief.get_pixelv(at)!=witnesses[at][1]
		for at:Vector2i in old_sword:
			if projected.get_pixelv(at).a>.99:
				sword_hidden+=1
				witnesses[at]=[projected.get_pixelv(at),projected_mat.get_pixelv(at)]
				bad_mask=bad_mask or pixels.get_pixelv(at)!=witnesses[at][0] or relief.get_pixelv(at)!=witnesses[at][1]
	func head()->void:
		super()
		# In profile, the head and thin halo remain on their established
		# foreground plane. Only those cells can replace the feather.
		if near_done and absf(j.fore.x)>.95:
			for at:Vector2i in witnesses.keys():
				if pixels.get_pixelv(at)!=witnesses[at][0] or relief.get_pixelv(at)!=witnesses[at][1]:witnesses.erase(at)
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(what)
func run()->void:
	var r:=TracedRig.new()
	r.look=Rig.DEFAULT.duplicate(true)
	r.look.merge({"angel":true,"tunic":true,"head":"nasal","chest":"chestplate","cape":"cloak_down"},true)
	var profile_sword:=[0,0]
	var profile_shield:=[0,0]
	var samples:=[["Idle",0],["Walk",3],["Guard",0],["AtEase",0],["Across",5],["WingOpen",0],["WingSpread",6],["WingFlap",7],["WingFold",7],["Taunt",6],["ThrowRight",3],["ThrowLeft",3],["Prostration",8],["Lute",5]]
	for hand in 2:
		r.look.right_arm="sword" if hand==0 else "shield"
		r.look.left_arm="shield" if hand==0 else "sword"
		for heading in 8:
			for pose in samples:
				r.reset_trace();r.last=[]
				r.render(pose[0],pose[1],heading)
				var good:=r.near_done and not r.late_gear and not r.bad_mask
				for at:Vector2i in r.witnesses:
					var dst:=Vector2i(r.pixels.get_width()-1-at.x,at.y) if r.mirror else at
					var expected:Array=r.witnesses[at]
					good=good and r.pixels.get_pixelv(dst)==expected[0] and r.relief.get_pixelv(dst)==expected[1]
				check(good,"Near wing final occlusion, including paired pigment/material and shield mask: %s %s %s"%[hand,heading,pose])
				if heading in [0,4] and pose[0] in ["WingOpen","WingFlap","WingSpread"]:
					profile_sword[heading >> 2]+=r.sword_hidden
					profile_shield[heading >> 2]+=r.shield_hidden
	check(profile_sword[0]>0 and profile_sword[1]>0,"Actual sword overlap hidden in both profiles: "+str(profile_sword))
	check(profile_shield[0]>0 and profile_shield[1]>0,"Actual shield overlap hidden in both profiles: "+str(profile_shield))
	print("Angel equipment occlusion: ",checks," checks, ",failures," failures; profile sword ",profile_sword," shield ",profile_shield)
	quit(failures)
