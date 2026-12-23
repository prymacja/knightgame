extends "res://wardrobe.gd"
## The exact Wardrobe attack mask without compositing an invisible body.
## IronRig.pose builds identical authored joints; only the expensive
## garment/arm texture composition is omitted in physics.
func dress(joints:Dictionary)->void:
	j=joints
	if j.clip!="Jab":return
	var start:Vector2=j.hand-j.fore*(4.5*smoothstep(3.,6.,j.frame)*(1.-smoothstep(9.,13.,j.frame)))
	var rest_grip:Vector2=start+Vector2(j.right.x*4.1,7.3+j.fore.y*1.1)+j.fore*1.4
	if northwest_heater() and not mirror:rest_grip.x=minf(rest_grip.x,j.torso.x+3.)
	var rest_axis:Vector2=(j.fore*Vector2(1.,.51)+Vector2(0.,.86))*(26./sqrt(2.))
	if j.side==12:rest_axis=Vector2(10.,7.5)
	rest_axis=fixed_carry_axis(primary,j.fore,rest_axis)
	if primary=="spear":rest_axis*=1.42/1.33
	var jab:=low_thrust_pose(primary,start,rest_grip,rest_axis)
	strike_grip=jab.grip
	strike_tip=strike_grip+weapon_offset(primary,jab.axis)
var last_contact:Array=[]
func build(weapon:String,offhand:String,left:bool,frame:int,aim:Vector2)->void:
	var heading:=posmod(roundi(aim.angle()*8./TAU),8)
	var clip:="Jab" if weapon=="spear" else "Across"
	var signature:=[weapon,offhand,left,frame,heading,aim if clip=="Jab" else Vector2.ZERO]
	if signature==last_contact:return
	last_contact=signature
	mirror=left
	primary=weapon
	secondary=offhand
	look.right_arm=offhand if left else weapon
	look.left_arm=weapon if left else offhand
	var directed:=aim.normalized() if clip=="Jab" else Vector2.ZERO
	thrust_aim=Vector2(-directed.x,directed.y) if mirror else directed
	thrust_settle=1.
	raised_mask=0
	if mirror:
		heading=posmod(4-heading,8)
		if REVERSED.has(clip):clip=REVERSED[clip]
	pose(clip,frame,heading*2)
	split_sword_sweep=j.cut and primary=="sword" and j.clip!="Jab"
	tip_only_sweep=j.cut and primary in ["mace","spear","halberd","battle_axe"] and j.clip!="Jab"
	mace_samples.clear()
	if j.clip=="Jab":_paint_thrust()
	elif split_sword_sweep:_prepare_sword_sweep()
	elif tip_only_sweep:_paint_head_sweep()
	else:_paint_sweep()
	if mirror:
		spark.flip_x()
		if split_sword_sweep:
			sword_regions.flip_x()
			sweep_pigments.flip_x()
	if not split_sword_sweep:sweep_pigments=spark
