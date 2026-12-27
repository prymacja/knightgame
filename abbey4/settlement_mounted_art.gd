extends RefCounted

## Native horse + Wardrobe compositor for wandering residents. Same exact
## saddle, stirrups, foreground depth and shield/polearm corrections as
## the player; a combined alpha mask gives hover the actual silhouette.
const HorseArt=preload("res://horse_art.gd")
var images:Dictionary={}

func _image(texture:Texture2D)->Image:
	if not images.has(texture):
		# Five coats, each with a base and foreground; no per-frame readback.
		images[texture]=texture.get_image()
	return images[texture]

func build(rig,actor:Dictionary,key:Vector3i)->Dictionary:
	var frame:=key.y
	var facing:=Vector2.from_angle(float(key.x)*TAU/8.)
	var horse:=HorseArt.pose(facing,frame>=HorseArt.IDLE_FRAMES,(float(frame-HorseArt.IDLE_FRAMES)+.1)/HorseArt.RUN_FRAMES,(frame+.1)/2.,actor.horse_coat)
	var ground:=Vector2.ZERO
	var foot:=Vector2(horse.rider)
	rig.mounted_heading=key.x
	rig.mount_cape_frame=int(horse.frame)
	rig.mount_stirrups=horse.stirrups
	rig.render("Idle",posmod(frame,4),key.x,0.)
	var horse_box:=Rect2i(Vector2i(-HorseArt.ANCHOR),HorseArt.CELL)
	var body_used:Rect2i=rig.pixels.get_used_rect()
	var body_box:=Rect2i(Vector2i(foot*.5)-Vector2i(rig.ANCHOR)+body_used.position,body_used.size)
	var full:=horse_box.merge(body_box)
	var layers:Array=[{"image":_image(horse.texture),"region":Rect2i(horse.region),"at":horse_box.position},{"image":rig.pixels,"region":body_used,"at":body_box.position}]
	if horse.tall_neck:layers.append({"image":_image(horse.foreground),"region":Rect2i(horse.get("fore_region",horse.region)),"at":horse_box.position})
	var profile:=HorseArt.far_polearm_overlay(ground,foot,horse,rig)
	if not profile.is_empty():
		var ink:Image=profile.ink.get_image()
		var box:=Rect2i(Vector2i(HorseArt.far_polearm_rect(ground,profile).position*.5),ink.get_size())
		full=full.merge(box)
		layers.append({"image":ink,"region":Rect2i(Vector2i.ZERO,ink.get_size()),"at":box.position})
	if rig.mounted_shield_box.has_area():
		var ink:Image=rig.mounted_shield_art.get_image()
		var box:=Rect2i(Vector2i(rig.mounted_shield_rect(foot).position*.5),ink.get_size())
		full=full.merge(box)
		layers.append({"image":ink,"region":Rect2i(Vector2i.ZERO,ink.get_size()),"at":box.position})
	var composite:=Image.create_empty(full.size.x,full.size.y,false,Image.FORMAT_RGBA8)
	for layer:Dictionary in layers:composite.blend_rect(layer.image,layer.region,layer.at-full.position)
	var used:=composite.get_used_rect()
	if not used.has_area():return {}
	return {"pixels":composite.get_region(used),"offset":Vector2(full.position+used.position)*2.,"size":Vector2(used.size)*2.}
