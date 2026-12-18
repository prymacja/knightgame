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
    key(KEY_R,true)
    for i in 6:
        await process_frame
    key(KEY_R,false)
    g = current_scene
    check(g and g.hp==100 and g.phase==g.Phase.READY,"restart")
    # Reach is measured up to the nearest point of the enemy body.
    d = g.enemies[0]
    g.enemies.resize(1)
    g.direction = Vector2.RIGHT
    g.cut = g.Cut.THRUST
    g.swing_id += 1
    var full_hp = d.hp
    d.pos = g.player+Vector2(125+d.radius,0)
    g._sweep()
    check(d.hp==full_hp,"thrust stops beyond tip")
    d.pos = g.player+Vector2(120,d.radius+5)
    g._sweep()
    check(d.hp==full_hp,"thrust misses off axis")
    d.pos = g.player+Vector2(124+d.radius,0)
    g._sweep()
    g._sweep()
    check(d.hp==full_hp-1.5,"thrust connects once at visible tip")
    print("TOTAL FAILURES ",failed)
    quit(failed)
