extends KinematicBody2D

# --- CONFIG ---
export (float) var speed := 100.0
export (int) var max_health := 50
export (int) var attack_damage := 15
export (float) var attack_range := 40.0
export (float) var attack_cooldown := 1.2  # seconds between attacks

# --- NODES ---
onready var anim = $AnimatedSprite
onready var detection_area = $detection_area
onready var health_bar = $HealthBar
onready var player = null

# --- STATE ---
var moving_towards_player := false
var facing_left := true  # sprite faces left by default
var health := max_health
var can_attack := true
var attacking := false
var dead := false  # prevents any action after death

var knockback_velocity = Vector2.ZERO
var knockback_friction = 24.0  # how fast it slows down



func _ready():
	anim.play("idle")
	anim.flip_h = false
	detection_area.connect("body_entered", self, "_on_body_entered")
	detection_area.connect("body_exited", self, "_on_body_exited")
	update_health_bar()

func _physics_process(delta):
	if dead:
		return  # stop all movement and actions

	# --- Handle knockback first ---
	if knockback_velocity.length() > 1:
		move_and_slide(knockback_velocity)
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_friction)
		anim.play("hurt")
		return

	if not player:
		if not attacking:
			anim.play("idle")
			anim.flip_h = not facing_left
		return

	if moving_towards_player and not attacking:
		var direction = (player.global_position - global_position).normalized()
		move_and_slide(direction * speed)
		anim.play("walk")

		# Flip sprite
		facing_left = direction.x < 0
		anim.flip_h = not facing_left

		# Attack if in range
		if global_position.distance_to(player.global_position) <= attack_range and can_attack:
			start_attack()
	else:
		if not attacking:
			anim.play("idle")
			anim.flip_h = not facing_left
		
func apply_knockback(force: Vector2):
	knockback_velocity = force * 5  # tweak multiplier to taste (e.g. *3 to *6)

# --- ATTACKING ---
func start_attack():
	attacking = true
	can_attack = false
	anim.play("attack")

	# Calculate attack duration
	var frame_count = anim.frames.get_frame_count("attack")
	var fps = anim.frames.get_animation_speed("attack")
	var attack_time = frame_count / float(fps)

	# Damage happens at the end of the attack animation
	yield(get_tree().create_timer(attack_time), "timeout")

	if player and global_position.distance_to(player.global_position) < attack_range:
		if player.has_method("take_damage"):
			player.take_damage(attack_damage)

	attacking = false

	# Cooldown before next attack
	yield(get_tree().create_timer(attack_cooldown), "timeout")
	can_attack = true

# --- DAMAGE & HEALTH ---
func take_damage(amount):
	if dead:
		return  # ignore damage if already dead
	health = max(health - amount, 0)
	update_health_bar()

	if health <= 0:
		die()

func update_health_bar():
	if health_bar:
		health_bar.value = float(health) / max_health * 100

func die():
	dead = true  # prevent further actions
	if anim.frames.has_animation("death"):
		anim.play("death")
		yield(anim, "animation_finished")  # wait until death animation finishes
	queue_free()  # remove enemy after animation

# --- DETECTION SIGNALS ---
func _on_body_entered(body):
	if dead:
		return
	if body.name == "player":
		player = body
		moving_towards_player = true

func _on_body_exited(body):
	if dead:
		return
	if body == player:
		player = null
		moving_towards_player = false
