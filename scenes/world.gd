extends Node2D

onready var win_label = $CanvasLayer/WinLabel
onready var close_button = $CanvasLayer/CloseButton
onready var player = $YSort/player

func _ready():
	win_label.visible = false
	close_button.visible = false
	close_button.connect("pressed", self, "_on_close_pressed")

func _process(delta):
	# Check if all enemies are gone
	if get_tree().get_nodes_in_group("enemies").empty():
		show_win_screen()

func show_win_screen():
	win_label.text = "You win!"
	win_label.visible = true
	close_button.visible = true
	if player:
		player.set_process(false)

func _on_close_pressed():
	get_tree().quit()
