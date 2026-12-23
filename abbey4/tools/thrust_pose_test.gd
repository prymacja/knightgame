extends SceneTree

const Rig=preload("res://wardrobe.gd")
class NativeAudit extends "res://wardrobe.gd":
	var clipped:=0
	func pixel(p:Vector2,code:String)->void:
		var local:=origin+Vector2i(p.round())
		if not Rect2i(Vector2i.ZERO,sheet.get_size()).has_point(local):
			clipped+=1
			return
		super(p,code)

var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=30: push_error(what)

func _initialize()->void:
	run.call_deferred()

func cell(r:Rig,p:Vector2)->Vector2i:
	var result:=r.ANCHOR+Vector2i(p.round())
	if r.mirror: result.x=r.pixels.get_width()-1-result.x
	return result

func run()->void:
	var r:=NativeAudit.new()
	var proof:=Image.create_empty(8*144,10*162,false,Image.FORMAT_RGBA8)
	proof.fill(Color("27241f"))
	var sequence:=Image.create_empty(14*144,4*162,false,Image.FORMAT_RGBA8)
	sequence.fill(Color("27241f"))
	for left in [false,true]:
		for item in ["spear","sword"]:
			for heading in range(8):
				r.look.right_arm="shield" if left else item
				r.look.left_arm=item if left else "shield"
				r.render("Idle",0,heading)
				var rest:Dictionary=r.primary_arm_pose.duplicate()
				var actual:Vector2=rest.axis
				check(absf(actual.length()-(r.SPEAR_STAB_LENGTH if item=="spear" else r.SWORD_STAB_LENGTH))<.01,"Carry weapon has changed length")
				if left: actual.x=-actual.x
				if item=="spear" and heading in [5,6,7]:
					var desired:=Vector2.from_angle(heading*TAU/8.)
					check(actual.length()>31. and actual.normalized().dot(desired)>.985,"Northern spear carry shortened or pointed off heading")
					if heading==6: check(actual.x<0. if left else actual.x>0.,"North spear tilts toward anatomical weapon side")
				if item=="spear":
					var rect:=Rect2i(0,0,144,162)
					var dest:=Vector2i(heading*144,(0 if not left else 5)*162)
					proof.blit_rect_mask(r.pixels,r.pixels,rect,dest)
				for variant in ["Jab","AirJab"]:
					var drawn_length:=0.
					for f in range(14):
						r.render(variant,f,heading)
						var pose:Dictionary=r.primary_arm_pose
						check(pose.grip.distance_to(r.strike_grip)<.01 and (pose.grip+pose.axis).distance_to(r.strike_tip)<.01,"Weapon raster and trace use different grip or tip")
						var axis:Vector2=pose.axis
						check(absf(axis.length()-rest.axis.length())<.01,"Weapon length telescopes from carry in Jab")
						var tip:=cell(r,r.strike_tip)
						check(Rect2i(Vector2i.ZERO,r.pixels.get_size()).has_point(tip),"Thrust tip leaves native canvas")
						if f==0 or f==13:
							check(pose.grip.distance_to(rest.grip)<.01 and axis.distance_to(rest.axis)<.01,"Thrust rest endpoints do not match carry")
						if f==3:
							drawn_length=axis.length()
							var fore:Vector2=r.j.fore
							check((pose.elbow-pose.shoulder).dot(Vector2(fore.x,fore.y*.42))<0. or fore.y>.8,"Windup elbow did not pull back")
						if f in [4,5,6,7,8,9]:
							check(absf(axis.length()-drawn_length)<.01,"Weapon length telescopes during a straight thrust")
						if f in [6,7,8,9]:
							check(axis.normalized().dot(r.j.fore)>.999,"Full thrust not facing forward")
							var arm:Vector2=pose.grip-pose.shoulder
							check(arm.y>=-.2 and absf(Geometry2D.get_closest_point_to_segment(pose.elbow,pose.shoulder,pose.grip).distance_to(pose.elbow))<.5,"Full extension lifts above shoulder or leaves bent elbow")
							check(r.spark.get_pixelv(tip).a>.13,"Visible thrust tip missing from contact mask")
						if variant=="Jab" and heading==(4 if left else 0) and "--preview" in OS.get_cmdline_user_args():
							var row:=int(left)*2+int(item=="sword")
							sequence.blit_rect_mask(r.pixels,r.pixels,Rect2i(0,0,144,162),Vector2i(f*144,row*162))
						if variant=="Jab" and f in [3,6] and "--preview" in OS.get_cmdline_user_args():
							var row: int=(1 if item=="spear" else 3)+int(f==6)+(5 if left else 0)
							var rect:=Rect2i(0,0,144,162)
							var dest:=Vector2i(heading*144,row*162)
							proof.blit_rect_mask(r.pixels,r.pixels,rect,dest)
	# The exact new lengths must fit the native actor without clipping in
	# all carry, walk, guard and leap states, with either weapon hand.
	for left in [false,true]:
		for item in ["spear","sword"]:
			for shield in ["","wooden_shield","buckler","plain_shield"]:
				r.look.right_arm=shield if left else item
				r.look.left_arm=item if left else shield
				for heading in range(8):
					for variant in ["Idle","Walk","Guard","Jump","AirGuard","Jab","AirJab"]:
						for f in r.CLIPS[variant]:
							r.render(variant,f,heading)
							check(r.clipped==0,"Native spear/sword pose exceeded canvas")
	if "--preview" in OS.get_cmdline_user_args():
		proof.save_png("user://thrust-pose-proof.png")
		sequence.save_png("user://thrust-motion-proof.png")
	print("Thrust pose checks ",checks,"; failures ",failures)
	quit(failures)
