extends RefCounted

# Native singleton-blade shapes. Rows run from the foremost longitudinal
# point backwards along the haft; columns run toward the cutting edge.
# The compact crescent cutting edge has a short opposed hook, not a second blade.
const HALBERD_ROWS := [
	"..l.....", "..l.....", "..p.....", ".plm....", ".mpl....", ".tml....", "..mt...h",
	"tmmt..pl", "plmtmplh", ".tmtmmlh", "..tmtplh", "..smtplh",
	"..smmpl.", "..sm..l.", "..t.....", "..s.....", "..t....."
]
const AXE_ROWS := [
	".......tl.", "......tplh", "..m..tmtlh", "..mptmtplh", "..smsttpmh",
	"..smsttpmh", "..tsttmplh", "....tmlph.", "......tl.."
]
const STEEL := {"s":"454747","t":"656668","m":"86847d","p":"aaa596","l":"d1c9b2","h":"eee4c6"}
const AXIS_COLUMN := 2
const AXE_FORWARD := 4

static func head_cells(item:String,tip:Vector2,direction:Vector2,swing_side:float) -> Dictionary:
	var rows:Array=HALBERD_ROWS if item=="halberd" else AXE_ROWS
	var axis:=direction.normalized()
	var normal:=axis.orthogonal()*swing_side
	var forward:=0 if item=="halberd" else AXE_FORWARD
	var result:Dictionary={}
	# Inverse sample the authored plate on the native integer grid. Direct
	# transformed row centers supplement thin points at diagonal headings.
	# This very same set of cells is used for sweep contacts, not just art.
	# Tight projected bounding box instead of a large empty square: this
	# geometry is sampled dozens of times in a single motion interval.
	var minimum:=Vector2.INF
	var maximum:=-Vector2.INF
	for along in [float(forward)+.5,float(forward-rows.size())+.5]:
		for across in [-float(AXIS_COLUMN)-.5,7.5]:
			var q:Vector2=tip+axis*float(along)+normal*float(across)
			minimum=minimum.min(q)
			maximum=maximum.max(q)
	for y in range(floori(minimum.y),ceili(maximum.y)+1):
		for x in range(floori(minimum.x),ceili(maximum.x)+1):
			var delta:=Vector2(x,y)-tip
			var row:=roundi(float(forward)-delta.dot(axis))
			var col:=roundi(float(AXIS_COLUMN)+delta.dot(normal))
			if row<0 or row>=rows.size() or col<0 or col>=rows[row].length():continue
			var pigment:String=rows[row][col]
			if pigment!=".":result[Vector2i(x,y)]=pigment
	for y in rows.size():
		for x in rows[y].length():
			var pigment:String=rows[y][x]
			if pigment==".":continue
			var at:=Vector2i((tip+axis*float(forward-y)+normal*float(x-AXIS_COLUMN)).round())
			if not result.has(at):result[at]=pigment
	return result

# Orthographic projection of steel in its real vertical cutting plane.
# The haft direction and physical gravity axis are independently projected:
# a front/back view naturally collapses the plate to its narrow thickness,
# rather than rotating the cutting edge sideways in screen space.
static func projected_head_cells(item:String,tip:Vector2,axis:Vector2,down:Vector2)->Dictionary:
	var rows:Array=HALBERD_ROWS if item=="halberd" else AXE_ROWS
	var forward:=0 if item=="halberd" else AXE_FORWARD
	var result:Dictionary={}
	var determinant:=axis.cross(down)
	var minimum:=Vector2.INF
	var maximum:=-Vector2.INF
	for along in [float(forward)+.5,float(forward-rows.size())+.5]:
		for across in [-float(AXIS_COLUMN)-.5,float(rows[0].length()-AXIS_COLUMN)-.5]:
			var q:=tip+axis*float(along)+down*float(across)
			minimum=minimum.min(q);maximum=maximum.max(q)
	if absf(determinant)>.12:
		for y in range(floori(minimum.y),ceili(maximum.y)+1):
			for x in range(floori(minimum.x),ceili(maximum.x)+1):
				var delta:=Vector2(x,y)-tip
				var row:=roundi(float(forward)-delta.cross(down)/determinant)
				var col:=roundi(float(AXIS_COLUMN)+axis.cross(delta)/determinant)
				if row<0 or row>=rows.size() or col<0 or col>=rows[row].length():continue
				var pigment:String=rows[row][col]
				if pigment!=".":result[Vector2i(x,y)]=pigment
	# Forward mapping retains fine diagonal points. In the truly axial
	# views the front/back thickness is one narrow native steel edge.
	for y in rows.size():
		for x in rows[y].length():
			var pigment:String=rows[y][x]
			if pigment==".":continue
			var at:=tip+axis*float(forward-y)+down*float(x-AXIS_COLUMN)
			if absf(determinant)<=.12:
				var q:=Vector2i(at.round())
				result[q]=pigment
				# The sleeve/socket is one narrow central strip; the steel
				# cutting bevel has a little more physical thickness, visible
				# at its lower end, instead of resembling a uniform sword.
				if x>AXIS_COLUMN+2:
					result[q+Vector2i(-1,0)]="t"
					result[q+Vector2i(1,0)]="m" if pigment in ["l","h"] else "t"
				elif not result.has(q+Vector2i(-1,0)):
					result[q+Vector2i(-1,0)]="t"
			else:
				var q:=Vector2i(at.round())
				if not result.has(q):result[q]=pigment
	return result

static func _shaft(image:Image,a:Vector2,b:Vector2,width:int) -> void:
	var axis:=a.direction_to(b)
	for i in ceili(a.distance_to(b)*2.)+1:
		var t:=float(i)/maxi(1,ceili(a.distance_to(b)*2.))
		var p:=a.lerp(b,t)
		for n in width:
			var at:=Vector2i((p+axis.orthogonal()*n).round())
			if not Rect2i(0,0,32,32).has_point(at):continue
			var c:=Color("76583c") if n==0 else Color("46372e")
			if n==0 and posmod(at.x*7+at.y*13,19)<3:c=Color("ab8759")
			image.set_pixelv(at,c)

static func icon_image(item:String) -> Image:
	var image:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	var shaft_end:=Vector2(2,29) if item=="halberd" else Vector2(3,28)
	var tip:=Vector2(28,3) if item=="halberd" else Vector2(18,13)
	var axis:=shaft_end.direction_to(tip)
	_shaft(image,shaft_end,tip-axis*5. if item=="halberd" else tip,2)
	# Slightly worn butt band and leather grip, with no black frame.
	for p in [Vector2i(shaft_end.round()),Vector2i((shaft_end+axis).round())]:image.set_pixelv(p,Color("9b9686"))
	for i in range(3,8):
		var p:=Vector2i((shaft_end+axis*i).round())
		image.set_pixelv(p,Color("4a3b2b") if i%2==0 else Color("8b7250"))
	var cells:=head_cells(item,tip,axis,signf(axis.orthogonal().y))
	for pos:Vector2i in cells:
		if not Rect2i(0,0,32,32).has_point(pos):continue
		# One head stamp is shared with the actor; steel tonal keys carry
		# the same material ramp in its 32-native-texel EQ illustration.
		image.set_pixelv(pos,Color(STEEL[cells[pos]]))
	return image
