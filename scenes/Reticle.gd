extends Node2D

export (float) var radius := 40.0

onready var player = get_parent()
onready var arrow_sprite = $Sprite
onready var shield_sprite = $Shield
onready var slash_anim = $Slash

var slash_playing := false  # flag to prevent multiple triggers

func _ready():
	slash_anim.visible = false
	slash_anim.stop()
	slash_anim.frame = 0

func _process(delta):
	var mouse_pos = get_global_mouse_position()
	var to_mouse = mouse_pos - player.global_position
	var angle = to_mouse.angle()

	# Rotate the reticle 90 degrees clockwise
	rotation = angle + deg2rad(270)
	position = Vector2(cos(angle), sin(angle)) * radius

	# Handle visibility depending on player state
	if player.attacking:
		arrow_sprite.visible = false
		shield_sprite.visible = false
		if not slash_playing:
			show_slash_effect()
	elif player.shield_up:
		arrow_sprite.visible = false
		shield_sprite.visible = true
	else:
		arrow_sprite.visible = true
		shield_sprite.visible = false
		slash_anim.visible = false
		slash_anim.stop()
		slash_anim.frame = 0
		slash_playing = false


func show_slash_effect():
	slash_playing = true
	slash_anim.visible = true
	slash_anim.frame = 0
	slash_anim.play("slash")

	# Hide after the animation finishes
	var frame_count = slash_anim.frames.get_frame_count("slash")
	var fps = slash_anim.frames.get_animation_speed("slash")
	var duration = frame_count / float(fps)
	yield(get_tree().create_timer(duration), "timeout")
	slash_anim.visible = false
	slash_anim.stop()
	slash_anim.frame = 0
	slash_playing = false
