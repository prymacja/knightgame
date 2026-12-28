extends RefCounted

const Styles = preload("res://styles/catalog.gd")
const Menu=preload("res://menu_theme.gd")
const StatusIcons=preload("res://status_icons.gd")
# Alternate HUDs retain their original anchors and are never covered by
# the condition row, including intentionally bottom-mounted vitals.
const STATUS_ORIGINS:={"Age of Harvest":Vector2(250,18),"Cyclopean: The Great Abyss":Vector2(208,70),"Cyclopean II: The Dreamlands":Vector2(208,70),"Darkwood":Vector2(208,34),"Dungeon Lurker":Vector2(282,32),"Fear & Hunger":Vector2(872,628),"Ichorous":Vector2(270,32),"Mondrayn":Vector2(288,63),"Scorched Sun":Vector2(786,620),"Your Debt Is Paid":Vector2(202,60)}
const INK := Color("09090c")

# These flourishes stay outside the combat area and never change the crop.
static func frame(canvas: Node2D, key: String, base: Color, accent: Color, gold: Color) -> void:
	if key=="Your Debt Is Paid":
		for inset in [10,16,19]:
			var bevel := StyleBoxFlat.new()
			bevel.draw_center=false
			bevel.set_corner_radius_all(52-inset)
			bevel.set_border_width_all(4 if inset==10 else 2)
			bevel.border_color = base.darkened(.52) if inset==10 else accent.darkened(.66) if inset==16 else gold.darkened(.76)
			canvas.draw_style_box(bevel,Rect2(0,0,1280,720).grow(-inset))
		for x in [24,1248]:
			for y in range(120,610,16):
				canvas.draw_rect(Rect2(x,y,8,14),base.darkened(.42 if y%32==8 else .22))
	elif key.begins_with("Cyclopean"):
		var trim := base.lightened(.08)
		for y in [10,702]:
			canvas.draw_rect(Rect2(54,y-3,1172,12),INK)
			for x in range(54,1224,18):
				canvas.draw_rect(Rect2(x,y,16,6),trim)
				canvas.draw_rect(Rect2(x,y,14,2),gold.darkened(.32))
		for x in [22,1258]:
			canvas.draw_line(Vector2(x,46),Vector2(x,674),trim,4)
			for y in range(55,675,30):
				canvas._diamond(Vector2(x,y),8,accent)
				canvas._diamond(Vector2(x,y),5,INK)
				canvas._diamond(Vector2(x,y),2,gold)
	elif key in ["Mondrayn","Scorched Sun","Fear & Hunger"]:
		for x in [1,-1]:
			for y in [1,-1]:
				var p := Vector2(640-620*x,360-342*y)
				var tint := gold.darkened(.35)
				canvas.draw_line(p,p+Vector2(x*123,0),tint,1)
				canvas.draw_line(p,p+Vector2(0,y*78),tint,1)
				canvas._diamond(p,6,tint)
				if key=="Mondrayn":
					for i in 12:
						var r := 19.-i
						canvas.draw_arc(p+Vector2(x*(12+i*7),0),r,0,PI*y,16,accent,1)
						canvas.draw_arc(p+Vector2(0,y*(12+i*7)),r,-PI*.5,PI*.5 if x>0 else -PI*1.5,16,accent,1)

static func emblem(canvas: Node2D,key: String,p: Vector2,accent: Color,bright: Color) -> void:
	canvas.draw_circle(p,21,INK)
	if key.begins_with("Cyclopean"):
		for side in [-1,1]:
			canvas.draw_polyline(PackedVector2Array([p+Vector2(-20,0),p+Vector2(0,side*11),p+Vector2(20,0)]),bright,2)
		canvas.draw_circle(p,9,accent)
		canvas._diamond(p,6,bright)
		canvas._diamond(p,3,INK)
	elif key=="Dungeon Lurker" or key=="Your Debt Is Paid":
		for r in [20,16,11,6]:
			canvas._diamond(p,r,bright if r==20 or r==6 else INK if r==16 else accent)
	elif key=="Ichorous":
		for i in 9:
			var dir := Vector2.from_angle(i*TAU/9.)
			canvas.draw_line(p+dir*11,p+dir.rotated(.36)*(18+i%3*3),accent,2)
		canvas.draw_circle(p,13,accent)
		canvas.draw_circle(p,9,INK)
		canvas._diamond(p,7,bright)
	else:
		var count := 12 if key=="Scorched Sun" else 8
		for i in count:
			var dir := Vector2.from_angle(i*TAU/count)
			canvas.draw_line(p+dir*10,p+dir*(21 if i%2==0 else 15),bright,2)
		canvas.draw_arc(p,10,0,TAU,24,accent,2)
		canvas._diamond(p,6,bright)

var c: Node2D
var g
var key: String
var bright: Color
var accent: Color
var base: Color
var font: Font
var level: String

func text_at(words: String,x: int,y: int,size: int,color: Color,center := false) -> void:
	if words.is_empty():return
	var p := Vector2(x,y)
	if center: p.x-=roundf(font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5)
	Menu.draw_native_text(c,font,p,words,size,color,INK)

func panel(rect: Rect2,line: Color,cut := 3) -> void:
	c.draw_rect(rect,Color(INK,.93))
	c.draw_rect(rect,line,false,1)
	if cut>0:
		for p in [rect.position,rect.end,Vector2(rect.position.x,rect.end.y),Vector2(rect.end.x,rect.position.y)]:
			c._diamond(p,cut,line.lightened(.18))

func meter(x: int,y: int,w: int,h: int,value: float,tint: Color,divisions := 0) -> void:
	var r := Rect2(x,y,w,h)
	c.draw_rect(r.grow(2),INK)
	c.draw_rect(r,tint.darkened(.78))
	var fill := roundf(w*clampf(value*.01,0.,1.))
	if fill>0:
		c.draw_rect(Rect2(x,y,fill,h),tint)
		c.draw_rect(Rect2(x,y,fill,1),tint.lightened(.27))
	for n in range(1,divisions):
		c.draw_rect(Rect2(x+roundf(w*float(n)/divisions),y,2,h),INK)

func helm(x: int,y: int,tint: Color) -> void:
	# Hand-pixeled bascinet with a narrow visor, at three screen pixels per cell.
	var rows := ["...23321...","..3422221..",".342222211.",".322211111.",".211111111.","13222221111","..1000001..",".132112211.",".121212121.","..2111111..","...21111...","....111...."]
	var colors := [INK,tint.darkened(.62),tint.darkened(.29),tint,tint.lightened(.26)]
	for j in rows.size():
		for i in rows[j].length():
			var pixel: String=rows[j][i]
			if pixel!=".": c.draw_rect(Rect2(x+i*3,y+j*3,3,3),colors[int(pixel)])

func harvest() -> void:
	# Linked nodes and thin drafting rules.
	for i in 2:
		var y := 39+23*i
		var length := 172-36*i
		c.draw_line(Vector2(43,y),Vector2(70+length,y),bright.darkened(.42),1)
		for x in [43,70+length]:
			c.draw_circle(Vector2(x,y),6,INK)
			c.draw_arc(Vector2(x,y),6,0,TAU,8,bright,1)
		meter(58,y-3,length,6,g.hp if i==0 else g.stamina,accent if i==0 else bright.darkened(.28),8)
	c.draw_line(Vector2(43,45),Vector2(43,56),bright,1)
	text_at(level.to_upper(),124,92,15,bright,true)

func cyclopean() -> void:
	var dream := key.begins_with("Cyclopean II")
	var letters := Color("78b5b2") if dream else bright
	var trim := base.lightened(.16)
	panel(Rect2(41,32,158,126),trim,0)
	if not level.is_empty():panel(Rect2(1081,32,158,62),trim,0)
	text_at("VITALS",120,55,17,letters,true)
	c.draw_line(Vector2(48,64),Vector2(192,64),trim,2)
	for i in 2:
		var value: float=g.hp if i==0 else g.stamina
		var y := 87+i*36
		text_at(("%-8s %3d" % ["Health" if i==0 else "Stamina",roundi(value)]),54,y,16,letters)
		meter(54,y+6,132,6,value,accent if i==0 else letters.darkened(.34),12)
	if not level.is_empty():
		text_at("LOCATION",1160,54,15,letters,true)
		text_at(level,1160,78,18,letters,true)
	emblem(c,key,Vector2(640,28),accent,bright)

func darkwood() -> void:
	for i in 2:
		var y := 34+i*17
		meter(34,y,162-42*i,10,g.hp if i==0 else g.stamina,Color("88392d") if i==0 else Color("aea99b"),4)
		for j in 17:
			c.draw_rect(Rect2(36+(j*31)%(158-42*i),y+j%6,2,2),Color(INK,.37))
	if not level.is_empty():
		var p := Vector2(1201,57)
		c.draw_circle(p,30,Color(INK,.8))
		for i in 12:
			var ray := Vector2.from_angle(i*TAU/12.)
			c.draw_line(p+ray*22,p+ray*26,bright.darkened(.35),1)
		text_at(level,1201,62,13,bright,true)

func lurker() -> void:
	panel(Rect2(38,28,232,54),bright.darkened(.25),5)
	panel(Rect2(34,24,51,62),base.lightened(.41),5)
	helm(43,35,bright)
	meter(94,35,168,18,g.hp,Color("47744b"))
	text_at("%d / 100" % roundi(g.hp),178,50,16,Color("e4e6d5"),true)
	meter(94,61,168,10,g.stamina,Color("61729a"),10)
	for i in 3:
		var p := Vector2(1112+39*i,652)
		c._diamond(p,19,bright.darkened(.35))
		c._diamond(p,16,INK)
		if i<=g.wave: c._diamond(p,8,accent)
	text_at(level,1151,623,17,bright,true)

func hunger() -> void:
	panel(Rect2(418,613,444,78),Color("746353"),1)
	helm(441,634,bright)
	text_at("Knight",493,643,20,bright)
	text_at(level,493,670,16,bright.darkened(.22))
	for i in 2:
		var y := 644+i*25
		var value: float=g.hp if i==0 else g.stamina
		text_at("Body" if i==0 else "Stamina",585,y,16,bright)
		text_at(str(roundi(value)),669,y,16,bright)
		meter(709,y-9,131,7,value,accent if i==0 else Color("617078"))

func ichorous() -> void:
	var p := Vector2(63,57)
	c.draw_circle(p,23,INK)
	for i in 39:
		var a := i*TAU/39.
		var dir := Vector2.from_angle(a)
		var r := 22.+sin(a*7.)*3.
		c.draw_line(p+dir*r,p+dir.rotated(.23)*(r+5),bright if i%7==0 else accent,2)
	c.draw_circle(p,14,accent)
	c.draw_circle(p,10,INK)
	c._diamond(p,6,bright)
	meter(91,42,171,10,g.hp,accent,6)
	meter(91,62,131,4,g.stamina,Color("938246"))
	for i in 23:
		var x := 91+i*7
		c.draw_line(Vector2(x,40),Vector2(x+4,39-i*7%11),accent.darkened(.13),1)
		if i%4==0: c.draw_circle(Vector2(x,56),2,bright)
	text_at(level,1192,53,19,bright,true)

func mondrayn() -> void:
	panel(Rect2(54,48,222,70),accent.darkened(.22),6)
	panel(Rect2(59,53,212,60),Color("6b5544"),2)
	helm(71,64,Color("bea88b"))
	for i in 29:
		var x := 57+i*7
		c.draw_line(Vector2(x,51),Vector2(x+3,49-i*5%7),Color("88735c"),1)
	meter(116,65,136,9,g.hp,accent)
	meter(116,83,115,7,g.stamina,Color("75637d"))
	text_at(level,116,107,14,Color("c4aa8e"))

func sun() -> void:
	# Quiet lower readout with brass end stops and a compass rose.
	emblem(c,key,Vector2(61,62),accent,bright)
	text_at(level,100,68,17,bright)
	for i in 2:
		var y := 624+i*42
		text_at("Health" if i==0 else "Stamina",640,y,16,Color("c4c6cf"),true)
		meter(514,y+9,252,4,g.hp if i==0 else g.stamina,accent if i==0 else Color("8291ad"))
		for x in [506,774]: c._diamond(Vector2(x,y+11),4,bright)

func debt() -> void:
	var paper := Color("ded5c0")
	for i in 2:
		var x := 53 if i==0 else 207 if g.is_wilderness() or c.uses_dungeon_clock() else 1091
		var value: float=g.hp if i==0 else g.stamina
		panel(Rect2(x,51,136,62),bright.darkened(.36),1)
		text_at("HP" if i==0 else "SP",x+12,76,19,paper)
		text_at("%03d" % roundi(value),x+88,76,19,paper)
		meter(x+12,88,112,12,value,accent if i==0 else Color("58737e"),8)
		for j in (0 if g.has_method("floor_title") and i==1 else 3):
			var p := Vector2(x+(16 if i==0 else 120),160+j*40)
			panel(Rect2(p-Vector2(14,14),Vector2(28,28)),bright.darkened(.32),0)
			if i==0:
				c.draw_line(p+Vector2(-6,7),p+Vector2(6,-7),paper,2)
				c.draw_line(p+Vector2(-6,-2),p+Vector2(2,6),paper,2)
			else:
				c._diamond(p,7,accent if j<=g.wave else bright.darkened(.68))
	text_at(level,640,61,17,paper,true)

func draw(canvas: Node2D,game,title: String,show_vitals:=true) -> void:
	c=canvas
	g=game
	key=g.arena_style
	level=title
	var palette: Array=Styles.PRESETS[key]
	base=Color(palette[2])
	accent=Color(palette[3])
	bright=Color(palette[4])
	font=Menu.FONT
	frame(c,key,base,accent,bright)
	if show_vitals:
		match key:
			"Age of Harvest": harvest()
			"Cyclopean: The Great Abyss","Cyclopean II: The Dreamlands": cyclopean()
			"Darkwood": darkwood()
			"Dungeon Lurker": lurker()
			"Fear & Hunger": hunger()
			"Ichorous": ichorous()
			"Mondrayn": mondrayn()
			"Scorched Sun": sun()
			"Your Debt Is Paid": debt()
		var status_origin:Vector2=Vector2(360,60) if (g.is_wilderness() or c.uses_dungeon_clock()) and key=="Your Debt Is Paid" else STATUS_ORIGINS.get(key,Vector2(282,14))
		StatusIcons.draw(c,status_origin,StatusIcons.actor_active(g))
		if g.god_mode():
			var y := 142 if g.is_wilderness() or c.uses_dungeon_clock() else 123 if key.begins_with("Cyclopean") else 138 if key=="Your Debt Is Paid" else 101
			text_at("God mode",1149,y,14,bright,true)
	else:
		# Keep ornate style borders behind the fixed native organ HUD.
		c._draw_organ_vitals()
		c._draw_throw_slots()
		text_at(level,640,36,17,bright,true)
		if g.god_mode():text_at("God mode",1149,142 if g.is_wilderness() or c.uses_dungeon_clock() else 91,16,bright,true)
	if g.death_reveal_active():return
	if g.phase in [g.Phase.DEAD,g.Phase.WON]:
		c.draw_rect(Rect2(0,0,1280,720),Color(INK,.76))
		if not g.paused:
			panel(Rect2(399,257,482,192),accent,6)
			emblem(c,key,Vector2(640,290),accent,bright)
			text_at("Game over" if g.hp<=0 else "Victory",640,365,45,bright,true)
			if not g.has_method("floor_title"):text_at("R  Restart     Esc  "+("Pause" if g.flow else "Quit"),640,418,18,bright,true)
		return
	if g.paused or g.has_method("floor_title"): return
	if g.phase==g.Phase.REST and not g.exploration:
		text_at("Level complete",640,145,27,bright,true)
	elif g.exploration or g.phase==g.Phase.READY or (g.wave==0 and g.phase_time<4):
		var y := 583 if key in ["Fear & Hunger","Scorched Sun","Dungeon Lurker"] else 666
		var words := "T  Return to combat     F2  Toggle CRT" if g.exploration else "WASD  Move    Hold LMB  Slash    Double-click  Stab    RMB  Block    Space  Jump    T  Explore    Esc  Pause"
		var w := ceili(font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x*.5)+17
		panel(Rect2(640-w,y-23,w*2,34),accent.darkened(.31),2)
		text_at(words,640,y,16,bright,true)

func divisions(style: String) -> int:
	match style:
		"Age of Harvest","Darkwood": return 4
		"Cyclopean: The Great Abyss","Cyclopean II: The Dreamlands": return 15
		"Dungeon Lurker","Your Debt Is Paid": return 8
		"Ichorous","Mondrayn": return 11
		_: return 6

func aim(target: Node2D,style: String,center: Vector2,alpha: float,cursor: bool) -> void:
	var palette: Array=Styles.PRESETS[style]
	var ink := Color(palette[4],alpha)
	var radius := 4 if cursor else 2
	for y in range(-radius-1,radius+2):
		for x in range(-radius-1,radius+2):
			var ax := absi(x)
			var ay := absi(y)
			var d := ax+ay
			var square := maxi(ax,ay)
			var line := false
			match style:
				"Darkwood","Scorched Sun":
					line=mini(ax,ay)==0 and d>=radius-1 and d<=radius
				"Age of Harvest","Mondrayn":
					line=d==radius
				"Cyclopean: The Great Abyss","Cyclopean II: The Dreamlands":
					line=ax+2*ay in [radius,radius+1] and square<=radius
				"Ichorous","Fear & Hunger":
					line=ax==ay and ax>0 and ax<radius
				_:
					line=square==radius and mini(ax,ay)>=radius-1
			if not line and square>radius: continue
			if d==0 and not cursor: continue
			var color := ink if line or (cursor and d==0) else Color(INK,alpha*.68)
			target.draw_rect(Rect2(center+Vector2(x,y),Vector2.ONE),color)
