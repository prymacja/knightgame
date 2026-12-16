extends Area2D

onready var highlight = $Sprite

func _ready():
	highlight.visible = false

func _on_mouse_entered():
	highlight.visible = true

func _on_mouse_exited():
	highlight.visible = false


func _on_Market_mouse_entered():
	pass # Replace with function body.


func _on_Market_mouse_exited():
	pass # Replace with function body.
