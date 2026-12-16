extends Node2D

# List of all shop Area2D node names
var shop_areas = [
	"MoneyLender",
	"Market",
	"Blacksmith",
	"Castle",
	"Alchemist",
	"Church",
	"Cloister",
	"Beggar"
]

var screen_size = OS.window_size

func _ready():
	var bg = get_node("Background")
	var scale_x = screen_size.x / bg.texture.get_width()
	var scale_y = screen_size.y / bg.texture.get_height()
	
	# Scale the background
	bg.scale = Vector2(scale_x, scale_y)
	
	# Connect mouse signals and scale each shop
	for shop_name in shop_areas:
		var shop = get_node(shop_name)
		
		# Scale shop position
		shop.position *= Vector2(scale_x, scale_y)
		
		# Scale CollisionPolygon2D
		var polygon_node = shop.get_node("CollisionPolygon2D")
		if polygon_node:
			var points = polygon_node.polygon
			for i in range(points.size()):
				points[i] = Vector2(points[i].x * scale_x, points[i].y * scale_y)
			polygon_node.polygon = points
		
		# Scale highlight sprite
		var highlight = shop.get_node("Sprite")
		if highlight:
			highlight.scale = Vector2(scale_x, scale_y)
			highlight.visible = false  # hide by default
		
		# Connect mouse signals
		shop.connect("mouse_entered", self, "_on_shop_mouse_entered", [highlight])
		shop.connect("mouse_exited", self, "_on_shop_mouse_exited", [highlight])

# Called when mouse enters a shop area
func _on_shop_mouse_entered(highlight):
	if highlight:
		highlight.visible = true

# Called when mouse exits a shop area
func _on_shop_mouse_exited(highlight):
	if highlight:
		highlight.visible = false
