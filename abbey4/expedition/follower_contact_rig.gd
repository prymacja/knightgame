extends "res://wardrobe.gd"
## The exact Wardrobe attack mask without compositing an invisible body.
## IronRig.pose builds identical authored joints; only the expensive
## garment/arm texture composition is omitted in physics.
func dress(joints:Dictionary)->void:
	_cynocephalus_landmarks(joints)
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
# One contact rig is shared by the party. Cache exact, final world-facing
# rasters (not body textures or approximate angular bins). A sword or head
# slash depends on heading, hand, frame, opposite equipment and wear; a
# Jab additionally needs the full normalized aim vector, never just heading.
const CONTACT_CACHE_LIMIT:=96
const INDEX_MASK:=32767
const ZONE_SHIFT:=15
var contact_cache:Dictionary={}
var last_contact:Array=[]
var contact_bounds:=Rect2i()
var contact_pixels:=PackedInt32Array()
var cache_enabled:=true
var cache_hits:=0
var cache_misses:=0
var cache_evictions:=0
var cache_bytes:=0
var texture_builds:=0
var _active_entry:Dictionary={}

func clear_contact_cache()->void:
	contact_cache.clear()
	last_contact=[]
	_active_entry={}
	cache_hits=0;cache_misses=0;cache_evictions=0;cache_bytes=0;texture_builds=0

func signature_for(weapon:String,offhand:String,left:bool,frame:int,aim:Vector2,cynocephalus:=false)->Array:
	var heading:=posmod(roundi(aim.angle()*8./TAU),8)
	return [weapon,offhand,left,frame,heading,aim.normalized() if weapon=="spear" else Vector2.ZERO,sword_tatter_percent,cynocephalus]

func build(weapon:String,offhand:String,left:bool,frame:int,aim:Vector2,cynocephalus:=false)->void:
	var signature:=signature_for(weapon,offhand,left,frame,aim,cynocephalus)
	var heading:int=signature[4]
	var clip:="Jab" if weapon=="spear" else "Across"
	var directed:Vector2=signature[5]
	if signature==last_contact:
		cache_hits+=1
		return
	last_contact=signature
	mirror=left
	primary=weapon
	secondary=offhand
	look.cynocephalus=cynocephalus
	look.right_arm=offhand if left else weapon
	look.left_arm=weapon if left else offhand
	thrust_aim=Vector2(-directed.x,directed.y) if mirror else directed
	thrust_settle=1.
	raised_mask=0
	if cache_enabled and contact_cache.has(signature):
		cache_hits+=1
		var entry:Dictionary=contact_cache[signature]
		contact_cache.erase(signature)
		contact_cache[signature]=entry # bounded LRU: hot followers remain resident
		_restore_entry(entry)
		return
	cache_misses+=1
	# Previously cached images are immutable. Never fill or flip one in
	# place while another follower (or the LRU) retains its reference.
	spark=Image.create_empty(spark.get_width(),spark.get_height(),false,Image.FORMAT_RGBA8)
	sword_regions=Image.create_empty(spark.get_width(),spark.get_height(),false,Image.FORMAT_L8)
	sweep_pigments=spark
	if mirror:
		heading=posmod(4-heading,8)
		if REVERSED.has(clip):clip=REVERSED[clip]
	pose(clip,frame,heading*2)
	split_sword_sweep=j.cut and primary=="sword" and j.clip!="Jab"
	tip_only_sweep=j.cut and primary in ["mace","spear","halberd","battle_axe"] and j.clip!="Jab"
	mace_samples={}
	if j.clip=="Jab":_paint_thrust()
	elif split_sword_sweep:_prepare_sword_sweep()
	elif tip_only_sweep:_prepare_head_sweep(true)
	else:_paint_sweep()
	if mirror:
		spark.flip_x()
		if split_sword_sweep:
			sword_regions.flip_x()
			sweep_pigments.flip_x()
	if not split_sword_sweep:sweep_pigments=spark
	_index_contact()
	var image_bytes:=spark.get_width()*spark.get_height()*(9 if split_sword_sweep else 5)
	var entry:Dictionary={"spark":spark,"regions":sword_regions,"ink":sweep_pigments,"split":split_sword_sweep,"tip":tip_only_sweep,
		"joints":j,"grip":strike_grip,"point":strike_tip,"samples":mace_samples,"bounds":contact_bounds,"pixels":contact_pixels,
		"bytes":image_bytes+contact_pixels.size()*4,"texture":null}
	_active_entry=entry
	if not cache_enabled:return
	while contact_cache.size()>=CONTACT_CACHE_LIMIT:
		var oldest:Variant=contact_cache.keys()[0]
		cache_bytes-=int(contact_cache[oldest].bytes)
		contact_cache.erase(oldest)
		cache_evictions+=1
	contact_cache[signature]=entry
	cache_bytes+=int(entry.bytes)

func _restore_entry(entry:Dictionary)->void:
	_active_entry=entry
	spark=entry.spark
	sword_regions=entry.regions
	sweep_pigments=entry.ink
	split_sword_sweep=entry.split
	tip_only_sweep=entry.tip
	j=entry.joints
	strike_grip=entry.grip
	strike_tip=entry.point
	mace_samples=entry.samples
	contact_bounds=entry.bounds
	contact_pixels=entry.pixels

func _index_contact()->void:
	contact_bounds=spark.get_used_rect()
	contact_pixels=PackedInt32Array()
	if not contact_bounds.has_area():return
	var width:=spark.get_width()
	var data:=sword_regions.get_data() if split_sword_sweep else spark.get_data()
	# Preserve the exact old row-major scan and alpha threshold. Body
	# still wins when a sword body and tip both overlap an enemy.
	for y in range(contact_bounds.position.y,contact_bounds.end.y):
		for x in range(contact_bounds.position.x,contact_bounds.end.x):
			var index:=y*width+x
			var zone:=roundi(float(data[index])*3./255.) if split_sword_sweep else (SwordZone.BODY if data[index*4+3]>33 else 0)
			if zone>0:contact_pixels.append(index|(zone<<ZONE_SHIFT))

func contact_texture()->ImageTexture:
	# All followers with identical geometry can draw the same immutable
	# texture; each cache entry uploads once, not once per follower/tick.
	if _active_entry.get("texture")==null:
		_active_entry.texture=ImageTexture.create_from_image(sweep_pigments)
		texture_builds+=1
	return _active_entry.texture