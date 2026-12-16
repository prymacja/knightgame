extends Area2D

func _ready():
	connect("area_entered", self, "_on_area_entered")

func _on_area_entered(area):
	if area.name == "Hitbox" and area.get_parent().has_method("attack_damage"):
		var attacker = area.get_parent()
		if attacker.has_method("attack_damage"):
			get_parent().take_damage(attacker.attack_damage)
