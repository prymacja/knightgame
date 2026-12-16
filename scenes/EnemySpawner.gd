extends Node2D

export(PackedScene) var enemy_scene
export(int, 1, 10) var min_enemies = 1
export(int, 1, 10) var max_enemies = 10
export(NodePath) var floor_tilemap_path  # path to your floor TileMap node

func _ready():
	randomize()

	var floor_map = get_node_or_null(floor_tilemap_path)
	if not floor_map:
		print("No floor TileMap found!")
		return

	var floor_cells = floor_map.get_used_cells()
	if floor_cells.empty():
		print("No floor cells found!")
		return

	var enemy_count = randi() % (max_enemies - min_enemies + 1) + min_enemies

	for i in range(enemy_count):
		spawn_enemy(floor_map, floor_cells)


func spawn_enemy(floor_map: TileMap, floor_cells: Array):
	if not enemy_scene:
		return

	var cell = floor_cells[randi() % floor_cells.size()]
	var cell_pos = floor_map.map_to_world(cell) + floor_map.cell_size / 2

	var enemy = enemy_scene.instance()
	add_child(enemy)
	enemy.global_position = floor_map.to_global(cell_pos)
