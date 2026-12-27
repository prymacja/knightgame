extends RefCounted
const Menu=preload("res://menu_theme.gd")

# Every gameplay interaction hint shares the same logical 1280x720 corner,
# independent of world zoom, CRT style, or text length. Menu dialogs stay put.
const CORNER:=Vector2(1253,690)
const LINE_HEIGHT:=24.
const FONT_SIZE:=17

static func baseline(font:Font,text:String,row_from_bottom:int=0)->Vector2:
	return (CORNER-Vector2(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE).x,LINE_HEIGHT*row_from_bottom)).round()

static func draw_lines(target:CanvasItem,font:Font,lines:Array,color:Color,up_offset:=0.)->void:
	for i in lines.size():
		var text:String=lines[i]
		var at:=baseline(font,text,lines.size()-1-i)-Vector2(0.,up_offset)
		Menu.draw_native_text(target,font,at,text,FONT_SIZE,color,Color(0,0,0,.83))
