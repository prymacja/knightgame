extends "res://expedition/follower_visual_rig.gd"
## Same anatomical joints, garment layers and native grid as the visible
## actor. Held objects are omitted only from this hidden body mask; their
## actual physical shield interaction is resolved separately.
var include_guard_shield:=false
func use_guard_shield(enabled:bool)->void:
	if enabled!=include_guard_shield:
		include_guard_shield=enabled
		last=[]
func part(name:String,draw:Callable,color:=Color.WHITE,cloth:=false,shield_part:=false)->void:
	if (name.begins_with("held") and not (shield_part and include_guard_shield)) or name.begins_with("mounted"):
		return
	super.part(name,draw,color,cloth,shield_part)
