extends RefCounted

## Detached horse preview. Uses the same native, material-registered art
## as the actual expedition; changing a Studio coat never alters ownership.
const Art=preload("res://horse_art.gd")
const MOTIONS:={"Idle":Art.IDLE_FRAMES,"Walk":Art.WALK_FRAMES,"Run":Art.RUN_FRAMES,"Graze":Art.GRAZE_FRAMES,"Paw":16,"Head shake":12,"Tail flick":10}
const ANCHOR:=Art.ANCHOR
var look:Dictionary={"coat":"brown"}
var last:Array=[]
var cached_coat:=""
var pages:Dictionary={}
var pixels:=Image.create_empty(Art.CELL.x,Art.CELL.y,false,Image.FORMAT_RGBA8)

func render(clip:String,frame:int,heading:int,_clock:float)->bool:
	var coat:=Art.normalize_coat(look.get("coat","brown"))
	var signature:=[clip,frame,heading,coat]
	if signature==last:return false
	last=signature
	var grazing:=clip in ["Walk","Graze"]
	var row:=frame+(Art.GRAZE_FRAMES if clip=="Walk" else Art.IDLE_FRAMES if clip=="Run" else 0)
	if cached_coat!=coat:
		cached_coat=coat
		pages.clear()
	var page:="horse_idle_actions" if Art.ACTION_ROWS.has(clip) else "horse_grazing" if grazing else "horse_turn"
	if Art.ACTION_ROWS.has(clip):row=int(Art.ACTION_ROWS[clip])+frame
	if not pages.has(page):pages[page]=Art.texture_for(coat,page).get_image()
	pixels=pages[page].get_region(Rect2i(heading*Art.CELL.x,row*Art.CELL.y,Art.CELL.x,Art.CELL.y))
	return true

func fine_pixels()->Image:return pixels