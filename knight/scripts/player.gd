extends KinematicBody2D

# --- CONFIG ---
export (int) var speed = 200

# --- NODES ---
onready var anim = $AnimatedSprite

# --- STATE ---
var velocity = Vector2.ZERO
var facing_left = false
var shield_up = false
var attacking = false

func _process(delta):
	handle_input()
	update_animation()

func handle_input():
	velocity = Vector2.ZERO

	# Movement input
	if Input.is_action_pressed("move_up"):
		velocity.y -= 1
	if Input.is_action_pressed("move_down"):
		velocity.y += 1
	if Input.is_action_pressed("move_left"):
		velocity.x -= 1
	if Input.is_action_pressed("move_right"):
		velocity.x += 1

	velocity = velocity.normalized()

	# Shield state (right mouse button)
	shield_up = Input.is_action_pressed("shield")

	# Attack (left mouse button)
	if Input.is_action_just_pressed("attack") and not attacking:
		play_attack_animation()

	# --- Speed modifiers ---
	var current_speed = speed
	if shield_up:
		current_speed *= 0.4   # 20% slower
	if attacking:
		current_speed *= 0.2   # 80% slower

	# Apply movement
	velocity *= current_speed
	move_and_slide(velocity)

	# Direction handling
	if velocity.x < 0:
		facing_left = true
	elif velocity.x > 0:
		facing_left = false

func play_attack_animation():
	attacking = true
	anim.play("attack")
	anim.flip_h = facing_left

	# Calculate attack animation duration for Godot 3.5.2
	var frame_count = anim.frames.get_frame_count("attack")
	var fps = anim.frames.get_animation_speed("attack")
	var attack_time = frame_count / float(fps)

	yield(get_tree().create_timer(attack_time), "timeout")
	attacking = false

func update_animation():
	if attacking:
		return # Don't override attack animation mid-swing

	if shield_up:
		if velocity.length() > 0:
			anim.play("shieldrun")
		else:
			anim.play("shieldidle")
	else:
		if velocity.length() > 0:
			anim.play("run")
		else:
			anim.play("idle")

	anim.flip_h = facing_left
