extends KinematicBody2D  # or Node2D if you handle movement manually

# Enemy stats
export (float) var speed := 100.0  # pixels per second

# References to child nodes
onready var anim = $AnimatedSprite
onready var detection_area = $detection_area
onready var player = null

# Movement state
var moving_towards_player := false
var facing_left := true  # sprite faces left by default

func _ready():
	anim.play("idle")
	anim.flip_h = false  # no flip needed for default left-facing sprite
	detection_area.connect("body_entered", self, "_on_body_entered")
	detection_area.connect("body_exited", self, "_on_body_exited")

func _physics_process(delta):
	if moving_towards_player and player:
		var direction = (player.global_position - global_position).normalized()
		move_and_slide(direction * speed)
		anim.play("walk")
		
		# Flip sprite if moving right (since default faces left)
		if direction.x != 0:
			facing_left = direction.x < 0
			anim.flip_h = not facing_left  # flip only if moving right
	else:
		anim.play("idle")
		anim.flip_h = not facing_left  # maintain same orientation when idle
		

# Detection signals
func _on_body_entered(body):
	if body.name == "player":  # adjust to your player's node name
		player = body
		moving_towards_player = true

func _on_body_exited(body):
	if body == player:
		player = null
		moving_towards_player = false
