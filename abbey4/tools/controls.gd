extends SceneTree
var g
var failed := 0

func check(result, label):
    print("PASS " if result else "FAIL ", label)
    if not result:
        failed += 1

func key(code, pressed):
    var event = InputEventKey.new()
    event.physical_keycode = code
    event.pressed = pressed
    Input.parse_input_event(event)

func mouse(button, pressed):
    var event = InputEventMouseButton.new()
    event.button_index = button
    event.position = Vector2(1020,455)
    event.pressed = pressed
    Input.parse_input_event(event)

func _initialize():
    change_scene_to_file("res://abbey.tscn")
    await process_frame
    await process_frame
    g = current_scene
    if not g:
        quit(1)
        return
    # Exercise damage and death independently of the saved debug toggle.
    g.settings.godmode=false
    var initial = g.player
    key(KEY_D,true)
    for i in 12:
        await physics_frame
    key(KEY_D,false)
    check(g.phase==g.Phase.FIGHT and g.player.x>initial.x+10,"start and travel")
    mouse(MOUSE_BUTTON_LEFT,true)
    await physics_frame
    await physics_frame
    mouse(MOUSE_BUTTON_LEFT,false)
    check(g.swing>0,"mouse swing")
    # Saved attack speed and pose linger can extend the recovery past 30 ticks.
    for i in 120:
        if g.swing <= 0 and not g.attack_pose_hold:
            break
        await physics_frame
    mouse(MOUSE_BUTTON_RIGHT,true)
    await physics_frame
    await physics_frame
    check(g.guard,"shield up")
    var d = g.enemies[0]
    d.pos = g.player+g.direction*34
    g._receive(d)
    check(g.parry>0.8 and g.hp==100 and d.mode=="stagger","parry")
    g.guard_age=0.4
    g._receive(d)
    check(g.barrier==58 and g.hp==100,"sustained block")
    d.pos = g.player-g.direction*34
    g._receive(d)
    check(g.hp==84,"unguarded rear")
    mouse(MOUSE_BUTTON_RIGHT,false)
    for i in 10:
        await physics_frame
    key(KEY_SPACE,true)
    for i in 3:
        await physics_frame
    key(KEY_SPACE,false)
    check(g.dodge>0 and g.invulnerable>0,"step")
    key(KEY_ESCAPE,true)
    await process_frame
    key(KEY_ESCAPE,false)
    await process_frame
    var stopped = g.player
    for i in 10:
        await physics_frame
    check(g.paused and g.player==stopped,"pause")
    key(KEY_ESCAPE,true)
    await process_frame
    key(KEY_ESCAPE,false)
    await process_frame
    check(not g.paused,"resume")
    for i in 2000:
        await physics_frame
        if g.phase==g.Phase.DEAD:
            break
    check(g.phase==g.Phase.DEAD,"death")
    key(KEY_F5,true)
    for i in 6:
        await process_frame
    key(KEY_F5,false)
    g = current_scene
    check(g and g.hp==100 and g.phase==g.Phase.READY,"restart")
    # A full-extension jab can only connect through the current mask.
    d = g.enemies[0]
    g.enemies.resize(1)
    g.phase = g.Phase.FIGHT
    g.direction = Vector2.RIGHT
    g.cut = g.Cut.THRUST
    g.swing = .126
    g.swing_id += 1
    var full_hp = d.hp
    for offset in [Vector2(160,0),Vector2(70,80),Vector2(70,0)]:
        d.pos = g.player+offset
        g.painting.trace_headless()
        g._sweep()
        if offset.y!=0 or offset.x>100:
            check(d.hp==full_hp,"thrust misses outside its triangle")
    g._sweep()
    check(d.hp==full_hp-1.5,"thrust connects once inside triangle")
    # Probe the last visible pixel and its immediate neighbor with a
    # one-pixel enemy. This also catches a cached mask from an earlier pose.
    var scene = g.painting
    var rig = scene.knight
    var point = (rig.strike_tip+rig.strike_grip.direction_to(rig.strike_tip)*7.).round()
    var dot_image = Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
    dot_image.fill(Color.WHITE)
    var dot_tex = ImageTexture.create_from_image(dot_image)
    var bits = BitMap.new()
    bits.create_from_image_alpha(dot_image)
    scene.masks[dot_tex] = bits
    for extra in [0,1]:
        g.swing_id+=1
        var corner = scene.trace_top+(Vector2(rig.ANCHOR)+point+Vector2(extra,0))*2.
        scene.enemy_poses[d]=[Rect2(corner,Vector2(2,2)),dot_tex,Transform2D(0.,Vector2(.5,.5),0.,-corner*.5),Rect2(0,0,1,1),Vector2.ZERO]
        scene._trace_trail()
        check((scene.touched.get(d,-1)==g.swing_id)==(extra==0),"thrust boundary pixel +%d"%extra)
    print("TOTAL FAILURES ",failed)
    quit(failed)
