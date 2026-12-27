extends Node2D
# Final encounter health display at the native two-logical-pixel pitch,
# composited in the same frame as the ordinary HUD before the CRT output.
const Menu=preload("res://menu_theme.gd")
const TITLE:="The Vile Snake-Cock"
var title:=TITLE
var game
var opacity:=0.
var bounds:=Rect2()
var displayed_health:=0.
func _process(delta:float)->void:
	var boss=game.boss_actor()
	var should_show:bool=not game.paused and not game.boss_intro_active() and game.hp>0 and game.boss_encounter_seen() and game.boss_room_contains(game.player) and boss!=null and boss.hp>0.
	if boss!=null:displayed_health=clampf(boss.hp/maxf(.001,boss.max_hp),0.,1.)
	if game.paused:
		hide()
		return
	visible=true
	opacity=move_toward(opacity,1. if should_show else 0.,delta/(.9 if should_show else .55))
	if opacity<=0.:
		bounds=Rect2()
		hide()
		return
	var base_y:=666.
	# Loot owns the bottom-centre cells. A nearby loot pile temporarily
	# lifts the boss bar without moving any interactive slot.
	var loot:Dictionary=game.hud._loot_preview_layout()
	if not loot.is_empty():base_y=minf(base_y,float(loot.rect.position.y)-52.)
	bounds=Rect2(Vector2(400.,maxf(170.,base_y)).snapped(Vector2(2,2)),Vector2(480.,18.))
	queue_redraw()

func _draw()->void:
	if opacity<=0. or not bounds.has_area():return
	var alpha:=smoothstep(0.,1.,opacity)
	var top:=bounds.position
	var center:=bounds.get_center()
	var text_size:=20
	var text_width:=Menu.FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x
	Menu.draw_native_text(self,Menu.FONT,Vector2(center.x-text_width*.5,top.y-10.).snapped(Vector2(2,2)),title,text_size,Color(Menu.INK,alpha),Color(0,0,0,.8*alpha))
	draw_rect(bounds.grow(4.),Color("17140f",alpha))
	draw_rect(bounds.grow(2.),Color("786646",alpha),false,2.)
	draw_rect(bounds,Color("28201d",alpha))
	var filled:=floorf((bounds.size.x-4.)*displayed_health/2.)*2.
	if filled>0.:
		draw_rect(Rect2(top+Vector2(2,2),Vector2(filled,14)),Color("743c34",alpha))
		draw_rect(Rect2(top+Vector2(2,2),Vector2(filled,4)),Color("a35c48",alpha))
		draw_rect(Rect2(top+Vector2(2,12),Vector2(filled,4)),Color("482721",alpha))
		for y in range(6,14,2):
			for x in range(2,int(filled)+1,2):
				if posmod(x/2+3*y/2,11)==0:
					draw_rect(Rect2(top+Vector2(x,y),Vector2(2,2)),Color("542b25",alpha))
	for side in [-1,1]:
		var at:=center+Vector2(side*252.,0.)
		draw_colored_polygon(PackedVector2Array([at+Vector2(-6,0),at+Vector2(0,-6),at+Vector2(6,0),at+Vector2(0,6)]),Color("9e8057",alpha))
