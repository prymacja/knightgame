extends RefCounted

## Surcoats share the cape's independent rectangular background plate.
## `surcoat` remains the old heraldic item ID, now the detailed type;
## simple heraldry follows the dominant field tincture without a charge.
const Heraldry=preload("res://heraldry.gd")
const PLAIN:="plain_surcoat"
const SIMPLE:="simple_surcoat"
const DETAILED:="surcoat"
const ITEMS:=[PLAIN,SIMPLE,DETAILED]

static func type_for(look:Dictionary)->String:
	if not bool(look.get("surcoat",false)):return ""
	if look.get("plain_surcoat",false):return PLAIN
	if look.get("simple_surcoat",false):return SIMPLE
	return DETAILED

static func set_type(look:Dictionary,id:String)->void:
	look.surcoat=id in ITEMS
	look.plain_surcoat=id==PLAIN
	if id==SIMPLE:look.simple_surcoat=true
	else:look.erase("simple_surcoat")

static func design(look:Dictionary)->Dictionary:
	var crest:=str(look.get("crest",""))
	if type_for(look) not in [SIMPLE,DETAILED] or crest.is_empty() or Heraldry.resolve(crest)!=crest:return {}
	return Heraldry.design(crest)

static func dye(look:Dictionary)->Color:
	var fallback:Color=look.get("surcoat_color",look.get("cloth",Color("68735b")))
	var record:=design(look)
	if record.is_empty():return fallback
	return record.get("simple_surcoat_dye",record.dye) if type_for(look)==SIMPLE else record.dye

# The field is an anatomical full cloth plate, not a shield-shaped stamp.
# Map the visible surface of a rounded torso to the wearer's own lateral
# coordinate. This reverses the pattern on the back, foreshortens it at
# profiles, and applies the same UV seam down the flared skirt. A mirrored
# pose changes render coordinates, never the wearer's dyed side.
static func field_u(x:int,half:int,body_right:Vector2,reflected:bool)->float:
	var across:=clampf(float(x)/(float(half)+.5),-.999,.999)
	var near:=sqrt(maxf(0.,1.-across*across))
	var anatomical_right:=body_right.x*across+body_right.y*near
	if reflected:anatomical_right=-anatomical_right
	return clampf(.5-.5*anatomical_right,0.,1.)

static func field_color(record:Dictionary,base:Color,u:float,v:float)->Color:
	var field:Image=record.get("surcoat_field")
	if field==null:return base
	# Cardinal heading sin/cos contains tiny residuals; resolve an exact
	# lattice boundary consistently in either handedness.
	var sample:=field.get_pixel(clampi(floori(u*field.get_width()+.00001),0,field.get_width()-1),clampi(floori(v*field.get_height()+.00001),0,field.get_height()-1))
	return sample if sample.a>.5 else base
