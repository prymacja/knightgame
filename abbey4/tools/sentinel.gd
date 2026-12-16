extends SceneTree
# Original 64 x 48 cels. Every mark is also a material assignment.
const PALETTE := {
	"#":"100f16", "d":"252633", "s":"414657","m":"70787a","l":"abb4ac","w":"e3e1bd",
	"r":"441621","c":"7f2025","v":"bc3524","o":"774326","g":"b98543","y":"f0cc75",
	"b":"182333","a":"324554"
}
var ink := Image.create_empty(384,48,false,Image.FORMAT_RGBA8)
var spec := Image.create_empty(384,48,false,Image.FORMAT_RGBA8)
var frame := 0

func dot_at(x: int,y: int,k: String) -> void:
	if k==".":
		return
	x += frame*64+26
	y += 48
	ink.set_pixel(x,y,Color(PALETTE[k]))
	var data := Color(0,0,0)
	if k in ["s","m","l","w"]:
		data = Color(0.65 if k!="s" else 0.32,0.84,0.035)
	elif k in ["y","g"]:
		data = Color(0.62,0.72,0.91)
	spec.set_pixel(x,y,data)

func stamp(x: int,y: int,rows: Array) -> void:
	for j in rows.size():
		for i in rows[j].length():
			dot_at(x+i,y+j,rows[j][i])

func stroke(p: Vector2,q: Vector2,k: String,width := 1) -> void:
	var steps := ceili((p-q).length()*2)
	for j in steps+1:
		var v := p.lerp(q,float(j)/maxi(1,steps)).round()
		for y in width:
			for x in width:
				dot_at(int(v.x)+x,int(v.y)+y,k)

func draw_frame(i: int) -> void:
	frame = i
	var rise := [0,1,0,2,0,1][i] as int
	var lean := [0,1,1,-1,-1,3][i] as int
	# Split cloak, dark hem, two raised folds.
	for j in 17:
		var trailing := j*(12 if i in [1,2,5] else 7)/16
		var left := lean-5-trailing
		for x in range(left,1):
			if j>=14 and (x-left)%5 in [0,1]:
				continue
			var k := "r" if (x-left)%5 in [0,1] or j>=14 else "c"
			if x==left: k="#"
			if x==left+1 and j<10: k="v"
			dot_at(x,-25+j+rise,k)
	# Two jointed greaves and boots.
	for side in [1,-1]:
		var step := [4,7,-1,5,4,8][i] as int
		var x: int = side*step-2
		var dy := -2 if i==1 and side<0 else 0
		stroke(Vector2(lean+side*2-2,-13),Vector2(x,-5+dy),"#",5)
		stroke(Vector2(lean+side*2-1,-13),Vector2(x+1,-5+dy),"s",3)
		stamp(x,-8+dy,[".##..","#mlm#","#ds#.","#dm#.","#ds#.","#sm##","#ddsm#","######"])
	# Plate, mail skirt, belt and crimson gorget.
	stamp(lean-6,-26+rise,[
		"..##########..",".#ccccccccrv#.","#rdssmmmllmm#.","#dsmmllmwwlm#.",
		"#dssmmmlllm#..",".#dsssmmlms#..",".#sddssssmd#..","..#smmmllms#..",
		"..#dsssssmd#..","..#smmmmlls#..","..#oooogyg#...","..#ddsdogo#...",
		".#dsdsdsdsd#..",".#ddsdsdsdd#..","#ssddsdssmms#.","#############."])
	# Flat-topped helm, deep sight slit and brass nasal.
	stamp(lean-4,-35+rise,[
		"..#######..",".#smmllww#.","#dsmmmllyl#","#dsmmmlwgl#","#dssmmllgl#",
		"#s######g##","#dsoggggyg#","#dssmm#lgm#",".#ds#mlmg#.",".#dssm#lg#.",
		"..#dsmmgo#.","...######.."])
	var shield_x := lean+4
	var shield_y := -24+rise
	if i==3:
		shield_x = 3
		shield_y = -29
	var shield := [
		"...####....",".##gyyy##..","#gggaaaag#.","#aabblbba#.","#aabblbba#.",
		"#ablwwwla#.","#abbblbba#.","#abbblbba#.","#abbbmbba#.","#abbbmbba#.",
		".#abbbba#..",".#abbbba#..","..#abba#...","...#aa#....","....##....."]
	if i!=3: stamp(shield_x,shield_y,shield)
	var start := Vector2(lean-5,-23+rise)
	var hand: Vector2 = [Vector2(-3,-14),Vector2(-5,-16),Vector2(-1,-14),Vector2(-4,-13),Vector2(-9,-25),Vector2(12,-20)][i]
	var elbow := Vector2(lean-7,-17+rise) if i!=5 else Vector2(3,-19)
	for limb in [[start,elbow],[elbow,hand]]:
		stroke(limb[0]-Vector2(2,2),limb[1]-Vector2(2,2),"#",5)
		stroke(limb[0]-Vector2.ONE,limb[1]-Vector2.ONE,"m",3)
		stroke(limb[0]+Vector2.RIGHT,limb[1]+Vector2.RIGHT,"l")
	stamp(lean-9,-26+rise,["..####..",".#mllw#.","#smlllm#","#dsmmms#","#sssssd#",".######."])
	var tip: Vector2 = [Vector2(13,-6),Vector2(11,-9),Vector2(14,-4),Vector2(10,-6),Vector2(-17,-42),Vector2(34,-22)][i]
	var axis := hand.direction_to(tip)
	var cross := axis.orthogonal()
	var guard := hand+axis*3
	stroke(hand-axis*4,guard,"o",2)
	stroke(guard-Vector2.ONE,tip-Vector2.ONE,"#",3)
	stroke(guard,tip,"l",2)
	stroke(guard,tip,"w")
	stroke(guard-cross*3,guard+cross*3,"g",2)
	stroke(guard-cross*3,guard+cross*3,"y")
	stamp(hand.x-2,hand.y-2,[".###.","#mlm#","#dsm#",".###."])
	if i==3: stamp(shield_x,shield_y,shield)

func _initialize() -> void:
	for i in 6:
		draw_frame(i)
	var a := ink.save_png("res://art/sentinel.png")
	var b := spec.save_png("res://art/sentinel_spec.png")
	quit(0 if a==OK and b==OK else 1)
