class_name Game
extends Node2D

@export var tile_size: int = 16
@export var map_width: int = 80
@export var map_height: int = 60
@export var seed: int = -1
@export var vision_radius: float = 120.0
@export var monster_count: int = 5

var _dungeon: BSPDungeonGenerator
var _tiles_container: Node2D
var _fog: ColorRect
var _fog_shader: ShaderMaterial
var _wall_colliders: StaticBody2D
var _navigation_region: NavigationRegion2D
var _navigation_polygon: NavigationPolygon
var player: Player
var _camera: Camera2D
var monsters: Array = []

func _ready() -> void:
	randomize()
	var actual_seed: int = seed
	if actual_seed < 0:
		actual_seed = randi()
	print("Dungeon seed: ", actual_seed)

	_dungeon = BSPDungeonGenerator.new()
	_dungeon.tile_size = tile_size
	_dungeon.map_width = map_width
	_dungeon.map_height = map_height
	var grid: Array = _dungeon.generate(actual_seed)

	_tiles_container = Node2D.new()
	_tiles_container.name = "Tiles"
	add_child(_tiles_container)

	_wall_colliders = StaticBody2D.new()
	_wall_colliders.name = "Walls"
	add_child(_wall_colliders)

	_navigation_region = NavigationRegion2D.new()
	_navigation_region.name = "Navigation"
	add_child(_navigation_region)
	_navigation_polygon = NavigationPolygon.new()
	_navigation_region.navigation_polygon = _navigation_polygon

	_draw_dungeon(grid)
	_build_navigation_mesh(grid)

	var spawn_tile: Vector2i = _dungeon.get_random_room_center()
	player = Player.new()
	player.position = (spawn_tile + Vector2i(0.5, 0.5)) * tile_size
	player.z_index = 10
	add_child(player)

	_camera = Camera2D.new()
	_camera.zoom = Vector2(2.0, 2.0)
	player.add_child(_camera)

	_setup_fog()
	_spawn_monsters()

func _draw_dungeon(grid: Array) -> void:
	var wall_shape: RectangleShape2D = RectangleShape2D.new()
	wall_shape.size = Vector2(tile_size, tile_size)

	for y in range(map_height):
		for x in range(map_width):
			var tile: int = grid[y][x]
			var pos: Vector2 = Vector2(x * tile_size, y * tile_size)
			var color: Color
			if tile == BSPDungeonGenerator.TILE_FLOOR:
				color = Color(0.22, 0.18, 0.14, 1.0)
			else:
				color = Color(0.08, 0.07, 0.06, 1.0)
			var rect: ColorRect = ColorRect.new()
			rect.color = color
			rect.position = pos
			rect.size = Vector2(tile_size, tile_size)
			_tiles_container.add_child(rect)

			if tile == BSPDungeonGenerator.TILE_WALL:
				var cs: CollisionShape2D = CollisionShape2D.new()
				cs.position = pos + Vector2(tile_size * 0.5, tile_size * 0.5)
				cs.shape = wall_shape
				_wall_colliders.add_child(cs)

func _build_navigation_mesh(grid: Array) -> void:
	var vertices: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var half_tile: float = tile_size * 0.5
	var vertex_map: Dictionary = {}
	var vertex_idx: int = 0

	for y in range(map_height):
		for x in range(map_width):
			if grid[y][x] == BSPDungeonGenerator.TILE_FLOOR:
				var cx: float = x * tile_size + half_tile
				var cy: float = y * tile_size + half_tile
				var key: String = str(x) + "_" + str(y)
				vertex_map[key] = vertex_idx
				vertices.append(Vector2(cx, cy))
				vertex_idx += 1

	for y in range(map_height):
		for x in range(map_width):
			if grid[y][x] != BSPDungeonGenerator.TILE_FLOOR:
				continue
			var key: String = str(x) + "_" + str(y)
			var idx: int = vertex_map[key]
			var right_key: String = str(x + 1) + "_" + str(y)
			var down_key: String = str(x) + "_" + str(y + 1)
			var diag_key: String = str(x + 1) + "_" + str(y + 1)

			if vertex_map.has(right_key) and vertex_map.has(down_key) and vertex_map.has(diag_key):
				var right_idx: int = vertex_map[right_key]
				var down_idx: int = vertex_map[down_key]
				var diag_idx: int = vertex_map[diag_key]
				indices.append(idx)
				indices.append(right_idx)
				indices.append(diag_idx)
				indices.append(idx)
				indices.append(diag_idx)
				indices.append(down_idx)

	_navigation_polygon.vertices = vertices
	_navigation_polygon.indices = indices
	_navigation_region.bake_navigation_mesh()

func _setup_fog() -> void:
	_fog = ColorRect.new()
	_fog.name = "Fog"
	_fog.color = Color.BLACK
	_fog.z_index = 100
	_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = Shader.new()
	shader.code = "shader_type canvas_item;\n\nuniform vec2 player_pos = vec2(0.0, 0.0);\nuniform float vision_radius = 120.0;\nuniform float falloff = 30.0;\n\nvoid fragment() {\n\tvec2 p = (GLOBAL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;\n\tfloat d = distance(p, player_pos);\n\tfloat alpha = smoothstep(vision_radius - falloff, vision_radius, d);\n\tCOLOR = vec4(0.0, 0.0, 0.0, alpha);\n}\n"
	_fog_shader = ShaderMaterial.new()
	_fog_shader.shader = shader
	_fog.material = _fog_shader
	add_child(_fog)
	_resize_fog()

func _resize_fog() -> void:
	if _fog == null or _camera == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	_fog.size = vp
	var top_left: Vector2 = _camera.global_position - vp * 0.5 * _camera.zoom.x
	_fog.position = top_left
	_fog.scale = Vector2(_camera.zoom.x, _camera.zoom.y)

func _spawn_monsters() -> void:
	var rooms: Array = _dungeon.rooms.duplicate()
	if rooms.is_empty():
		return
	rooms.shuffle()
	var player_room_key: String = str(floor(player.position.x / tile_size)) + "_" + str(floor(player.position.y / tile_size))
	var spawned: int = 0
	for room in rooms:
		if spawned >= monster_count:
			break
		var center: Vector2i = Vector2i(
			room.position.x + room.size.x / 2,
			room.position.y + room.size.y / 2
		)
		var room_key: String = str(center.x) + "_" + str(center.y)
		if room_key == player_room_key:
			continue
		var monster: Monster = Monster.new()
		monster.position = (center + Vector2i(0.5, 0.5)) * tile_size
		monster.z_index = 10
		monster.setup(player)
		add_child(monster)
		monsters.append(monster)
		spawned += 1

func _process(_delta: float) -> void:
	_resize_fog()
	if player and _fog_shader:
		_fog_shader.set_shader_parameter("player_pos", player.global_position)
		_fog_shader.set_shader_parameter("vision_radius", vision_radius)
