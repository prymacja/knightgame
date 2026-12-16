extends Area2D

export (int) var damage = 20

func _ready():
	connect("area_entered", self, "_on_area_entered")

func _on_area_entered(area):
	if area.name == "Hurtbox" and area.get_parent().has_method("take_damage"):
		area.get_parent().take_damage(damage)
