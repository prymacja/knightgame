extends KinematicBody2D

# --- CONFIG ---
export (int) var speed = 100
export (int) var max_health = 100
export (int) var attack_damage = 20
export (int) var knockback_strength = 120  # base knockback impulse

# --- NODES ---
onready var anim = $AnimatedSprite
onready var reticle = $Reticle
onready var hitbox = reticle.get_node("Hitbox")
onready var health_bar = $HealthBar # TextureProgress or ProgressBar node

# --- STATE ---
var velocity = Vector2.ZERO
var facing_left = false
var shield_up = false
var attacking = false
var health = max_health


func _ready():
	hitbox.monitoring = false
	hitbox.connect("body_entered", self, "_on_hitbox_body_entered")
	hitbox.position = Vector2(0, -40)  # 16 pixels in front of the Reticle
	update_health_bar()

func _process(delta):
	handle_input()
	update_animation()
	
	var mouse_pos = get_global_mouse_position()
	
	# Calculate direction vector from player to mouse
	var direction = mouse_pos - global_position

	# Calculate the angle in radians
	var angle = direction.angle() - deg2rad(90)

	# Rotate the Light2D node
	$Light2D.rotation = angle 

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
		current_speed *= 0.4   # slower while shielding
	if attacking:
		current_speed *= 0.2   # slower while attacking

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

	# Enable hitbox only briefly at start
	hitbox.monitoring = true
	yield(get_tree().create_timer(0.1), "timeout")
	hitbox.monitoring = false

	# Finish rest of attack duration
	var frame_count = anim.frames.get_frame_count("attack")
	var fps = anim.frames.get_animation_speed("attack")
	var attack_time = frame_count / float(fps)
	yield(get_tree().create_timer(attack_time - 0.1), "timeout")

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

# --- DAMAGE & HEALTH ---
func take_damage(amount):
	if shield_up:
		return # Optional: ignore damage while shielding

	health = max(health - amount, 0)
	update_health_bar()

	if health <= 0:
		die()

func update_health_bar():
	if health_bar:
		health_bar.value = float(health) / max_health * 100

func die():
	queue_free()  # simple death, can replace with animation later

# --- HITBOX SIGNAL ---
func _on_hitbox_body_entered(body):
	# Only apply damage to enemies with a take_damage() method
	if body.has_method("take_damage"):
		body.take_damage(attack_damage)

		# Smooth knockback via enemy's apply_knockback method
		if body.has_method("apply_knockback"):
			var direction = (body.global_position - global_position).normalized()
			body.apply_knockback(direction * knockback_strength)
