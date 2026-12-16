extends SceneTree
var fails = 0
func test(ok,label):
    print("PASS " if ok else "FAIL ", label)
    if not ok:
        fails+=1
func tap(code):
    var key=InputEventKey.new()
    key.physical_keycode=code
    key.pressed=true
    current_scene._unhandled_input(key)
func _initialize():
    change_scene_to_file("res://abbey.tscn")
    await process_frame
    await process_frame
    var g=current_scene
    test(not g._clear_path(Vector2(792,203),Vector2(650,203)),"stone blocks")
    test(not g._clear_path(Vector2(610,242),Vector2(437,242)),"wall blocks")
    test(g._clear_path(Vector2(610,343),Vector2(437,343)),"west breach")
    test(g._clear_path(Vector2(1062,288),Vector2(1280,288)),"east breach")
    var north=g.player
    for i in 310:
        north=g._resolve(north+Vector2.UP*4,11)
    test(north.y< -890,"walk up the northern passage")
    var loop=true
    for target in [Vector2(406,-912),Vector2(406,-1320),Vector2(1230,-1320),Vector2(1230,-912),Vector2(806,-912)]:
        for i in 240:
            north=g._resolve(north.move_toward(target,4.),11)
        loop=loop and north.distance_to(target)<1.
    test(loop,"walk around all sides of the giant")
    var chest=g.REGENT+Vector2(0,180)
    for i in 80:
        chest=g._resolve(chest+Vector2.UP*4.,11)
    test(absf(chest.y-(g.REGENT.y-70.))<.1,"walk into the ribs, stop at the spine")
    for x in [-188,184]:
        var q = g.REGENT+Vector2(x,180)
        for i in 55:
            q=g._resolve(q+Vector2.UP*4.,11)
        test(q.y>g.REGENT.y,"low bone collision "+str(q))
    var continuous=true
    for i in g.cover.size():
        var p
        if i<g.WALLS.size():
            var wall=g.WALLS[i]
            p=Vector2(wall.get_center().x,wall.position.y-14)
        else:
            var rock=g.ROCKS[i-g.WALLS.size()]
            p=Vector2(rock.x,rock.y-rock.z-12)
        g.player=p
        g.cover.fill(1.)
        for j in 35:
            var before=g.cover[i]
            g._update_cover(1./60.)
            continuous=continuous and g.cover[i]<=before and before-g.cover[i]<.12
        continuous=continuous and g.cover[i]<.46
        g.player=p-Vector2(0,200)
        for j in 35:
            var before=g.cover[i]
            g._update_cover(1./60.)
            continuous=continuous and g.cover[i]>=before and g.cover[i]-before<.12
        continuous=continuous and g.cover[i]>.98
    test(continuous,"monotone fades across all blockers")
    for goal in [Vector2(824,-1320),Vector2(80,210),Vector2(350,242),Vector2(1640,180),Vector2(1202,458),Vector2(680,303)]:
        var d=g.enemies[0]
        d.pos=Vector2(648,192) if goal.y==303 else Vector2(806,328)
        d.repath=0.
        g.player=goal
        for i in 3000:
            var velocity=g._approach(d)
            d.repath-=1.0/60
            d.pos=g._resolve(d.pos+velocity,13)
            if d.pos.distance_to(goal)<42 and g._clear_path(g.player,d.pos):
                break
        test(d.pos.distance_to(goal)<42 and g._clear_path(g.player,d.pos),"route "+str(goal)+" finished at "+str(d.pos))
    tap(KEY_T)
    await physics_frame
    test(g.exploration and g.enemies.is_empty() and g.hp>0,"lighting exploration")
    tap(KEY_F2)
    test(not g.crt and not g.tube.get_shader_parameter("enabled"),"native display")
    tap(KEY_T)
    for i in 4: await process_frame
    test(not current_scene.exploration and current_scene.enemies.size()==2,"return to combat")
    print("Failures ",fails)
    quit(fails)
