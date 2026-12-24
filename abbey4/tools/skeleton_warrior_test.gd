extends SceneTree

var checks:=0
var failures:=0
func _initialize()->void:
	run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func run()->void:
	var atlas:Resource=load("res://art/skeleton_turn.tres")
	var clips:Dictionary=atlas.get_meta("clips")
	var cells:Array=atlas.get_meta("cells")
	var anchors:PackedVector2Array=atlas.get_meta("anchors")
	var images:Array=[]
	for suffix in ["","_spec","_palette"]:
		var texture:Texture2D=load("res://art/skeleton_turn%s.png"%suffix)
		images.append(texture.get_image())
	check(clips.keys()==["Idle","Walk","Strike","Guard","Recoil","Fall","Reanimate"],"Complete skeletal motions")
	check(cells.size()==480 and anchors.size()==480 and atlas.get_meta("directions")==8,"Eight heading 480-cell layout")
	var alpha_ok:=true
	var materials:=true
	var padding:=true
	var coverage:=true
	var distinct:=true
	for i in cells.size():
		var rect:Rect2i=cells[i]
		var color:Image=images[0].get_region(rect)
		var spec:Image=images[1].get_region(rect)
		var palette:Image=images[2].get_region(rect)
		var bounds:=color.get_used_rect()
		padding=padding and bounds.position.x>0 and bounds.position.y>0 and bounds.end.x<64 and bounds.end.y<64 and anchors[i]==Vector2(32,48)
		coverage=coverage and bounds.has_area()
		for y in 64:
			for x in 64:
				var p:=color.get_pixel(x,y);var m:=spec.get_pixel(x,y);var c:=palette.get_pixel(x,y)
				alpha_ok=alpha_ok and p.a==m.a and p.a==c.a
				if p.a>0:materials=materials and c.r+c.g+c.b==1.
	check(alpha_ok,"Color/spec/palette share exact alpha")
	check(materials,"Every occupied pixel has one palette class")
	check(padding and coverage,"All poses have safe padding and constant pivot")
	for h in 8:
		var idle:Image=images[0].get_region(cells[h])
		var pile:Image=images[0].get_region(cells[clips.Reanimate.x*8+h])
		var raised:Image=images[0].get_region(cells[(clips.Reanimate.x+clips.Reanimate.y-1)*8+h])
		check(idle.get_data()==raised.get_data(),"Reanimation meets idle exactly in heading %d"%h)
		check(pile.get_used_rect().size.y<idle.get_used_rect().size.y*.65,"Pile grounded in heading %d"%h)
		for name in ["Walk","Strike","Guard"]:
			var span:Vector2i=clips[name]
			distinct=distinct and images[0].get_region(cells[span.x*8+h]).get_data()!=images[0].get_region(cells[(span.x+floori(span.y*.5))*8+h]).get_data()
	check(distinct,"Locomotion, attack, and guard actually animate in all directions")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("dungeon")
	await process_frame
	var arena=flow.active
	arena.pause_game()
	arena.player=Vector2(820,340)
	arena.enemies.clear()
	arena.spawn_random("skeleton",true)
	check(arena.enemies.size()==1,"Debug spawn produces skeleton")
	var foe=arena.enemies[0]
	check(foe.creature=="skeleton" and foe.mode=="reanimate" and arena.painting.creature_pose(foe).clip=="Reanimate","Spawn uses actual pile to assembly clip")
	var before:Vector2=foe.pos
	arena._devil(foe,.7)
	check(foe.mode=="reanimate" and foe.pos.distance_to(before)<8.,"Assembly cannot walk away")
	arena._devil(foe,.71)
	check(foe.mode=="idle","Assembly finishes into idle")
	arena.settings.godmode=false
	arena.settings.enemy_attack=1.
	arena.settings.enemy_recovery=1.
	arena.hp=100
	arena.guard=false
	arena.invulnerable=0.
	foe.mode="wind"
	foe.timer=.62
	foe.strike=(arena.player-foe.pos).normalized()
	arena._devil(foe,.2)
	check(arena.hp==100 and foe.mode=="wind","Sword windup has no damage")
	foe.timer=.001
	arena._devil(foe,.002)
	check(arena.hp<100 and foe.mode=="recover","Sword contact deals damage once at transition")
	var player_hp:int=arena.hp
	arena._devil(foe,.1)
	check(arena.hp==player_hp,"Recovery never applies a second hit")
	foe.mode="recover"
	foe.timer=.001
	arena._devil(foe,.016)
	check(foe.mode=="guard" and arena.painting.creature_pose(foe).clip=="Guard","Recovery transitions into guard")
	foe.timer=.25
	var hp:float=foe.hp
	check(arena._skeleton_blocks(foe,foe.pos+foe.strike*10.) and not arena._skeleton_blocks(foe,foe.pos-foe.strike*10.),"Raised shield blocks only frontal attacks")
	check(not arena.ignite_enemy(foe),"Dry skeleton does not ignite")
	arena.apply_follower_hit(foe,foe.pos+foe.strike*10.,-foe.strike,"sword",0)
	check(foe.hp==hp,"Front follower attack deflected")
	arena.apply_follower_hit(foe,foe.pos-foe.strike*10.,foe.strike,"sword",0)
	check(foe.hp<hp,"Rear follower attack damages skeleton")
	foe.hp=0.
	var fragments:int=arena.painting.chunks.size()
	arena._finish_enemy_death(foe,Vector2.RIGHT)
	check(foe.mode=="dead" and arena.painting.chunks.size()==fragments+12,"Death bursts into bones")
	print("Skeleton warrior: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
