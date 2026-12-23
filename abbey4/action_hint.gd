extends RefCounted

# Every gameplay interaction hint shares the same logical 1280x720 corner,
# independent of world zoom, CRT style, or text length. Menu dialogs stay put.
const CORNER:=Vector2(1253,690)
const LINE_HEIGHT:=24.
const FONT_SIZE:=17

static func baseline(font:Font,text:String,row_from_bottom:int=0)->Vector2:
	return (CORNER-Vector2(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE).x,LINE_HEIGHT*row_from_bottom)).round()

static func draw_lines(target:CanvasItem,font:Font,lines:Array,color:Color)->void:
	for i in lines.size():
		var text:String=lines[i]
		var at:=baseline(font,text,lines.size()-1-i)
		target.draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,4,Color(0,0,0,.83))
		target.draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,color)
