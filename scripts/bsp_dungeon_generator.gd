extends RefCounted
class_name BSPDungeonGenerator

const TILE_WALL := 0
const TILE_FLOOR := 1

var tile_size: int = 16
var map_width: int = 80
var map_height: int = 60
var min_room_size: int = 6
var max_room_size: int = 14
var min_split_size: int = 12
var max_depth: int = 6
var corridor_width: int = 1

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var grid: Array = []
var rooms: Array = []

func generate(seed: int = -1) -> Array:
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	grid.clear()
	rooms.clear()
	for y in range(map_height):
		var row: Array = []
		row.resize(map_width)
		row.fill(TILE_WALL)
		grid.append(row)
	var root: BSPNode = BSPNode.new(Rect2i(0, 0, map_width, map_height))
	_split(root, 0)
	_carve_rooms(root)
	_connect_rooms(root)
	_ensure_connectivity()
	return grid

func _split(node: BSPNode, depth: int) -> void:
	if depth >= max_depth:
		return
	var r: Rect2i = node.rect
	var can_split_h: bool = r.size.y >= min_split_size * 2
	var can_split_v: bool = r.size.x >= min_split_size * 2
	if not can_split_h and not can_split_v:
		return
	var split_vertical: bool
	if can_split_h and can_split_v:
		split_vertical = rng.next_bool()
	else:
		split_vertical = can_split_v
	var left: Rect2i
	var right: Rect2i
	if split_vertical:
		var min_x: int = r.position.x + min_split_size
		var max_x: int = r.position.x + r.size.x - min_split_size
		if max_x <= min_x:
			return
		var sx: int = rng.randi_range(min_x, max_x)
		left = Rect2i(r.position.x, r.position.y, sx - r.position.x, r.size.y)
		right = Rect2i(sx, r.position.y, r.position.x + r.size.x - sx, r.size.y)
	else:
		var min_y: int = r.position.y + min_split_size
		var max_y: int = r.position.y + r.size.y - min_split_size
		if max_y <= min_y:
			return
		var sy: int = rng.randi_range(min_y, max_y)
		left = Rect2i(r.position.x, r.position.y, r.size.x, sy - r.position.y)
		right = Rect2i(r.position.x, sy, r.size.x, r.position.y + r.size.y - sy)
	node.left = BSPNode.new(left)
	node.right = BSPNode.new(right)
	_split(node.left, depth + 1)
	_split(node.right, depth + 1)

func _carve_rooms(node: BSPNode) -> void:
	if node == null:
		return
	if node.left == null and node.right == null:
		var r: Rect2i = node.rect
		var room_w: int = rng.randi_range(min_room_size, min(max_room_size, r.size.x - 1))
		var room_h: int = rng.randi_range(min_room_size, min(max_room_size, r.size.y - 1))
		var rx: int = r.position.x + rng.randi_range(1, max(1, r.size.x - room_w))
		var ry: int = r.position.y + rng.randi_range(1, max(1, r.size.y - room_h))
		var room: Rect2i = Rect2i(rx, ry, room_w, room_h)
		node.room = room
		rooms.append(room)
		_fill_rect(room, TILE_FLOOR)
	else:
		_carve_rooms(node.left)
		_carve_rooms(node.right)

func _connect_rooms(node: BSPNode) -> void:
	if node == null:
		return
	if node.left == null or node.right == null:
		return
	_connect_rooms(node.left)
	_connect_rooms(node.right)
	var a: Rect2i = _get_room(node.left)
	var b: Rect2i = _get_room(node.right)
	if a == Rect2i() or b == Rect2i():
		return
	_carve_corridor(a, b)

func _get_room(node: BSPNode) -> Rect2i:
	if node == null:
		return Rect2i()
	if node.left == null and node.right == null:
		return node.room
	var left_room: Rect2i = _get_room(node.left)
	if left_room != Rect2i():
		return left_room
	return _get_room(node.right)

func _carve_corridor(a: Rect2i, b: Rect2i) -> void:
	var pa: Vector2i = _rect_center(a)
	var pb: Vector2i = _rect_center(b)
	if rng.next_bool():
		_carve_h(pa.x, pb.x, pa.y)
		_carve_v(pa.y, pb.y, pb.x)
	else:
		_carve_v(pa.y, pb.y, pa.x)
		_carve_h(pa.x, pb.x, pb.y)

func _carve_h(x1: int, x2: int, y: int) -> void:
	var start: int = min(x1, x2)
	var end: int = max(x1, x2)
	for x in range(start, end + 1):
		for c in range(corridor_width):
			_set_tile(x, y + c, TILE_FLOOR)

func _carve_v(y1: int, y2: int, x: int) -> void:
	var start: int = min(y1, y2)
	var end: int = max(y1, y2)
	for y in range(start, end + 1):
		for c in range(corridor_width):
			_set_tile(x + c, y, TILE_FLOOR)

func _fill_rect(r: Rect2i, value: int) -> void:
	for y in range(r.position.y, r.position.y + r.size.y):
		for x in range(r.position.x, r.position.x + r.size.x):
			_set_tile(x, y, value)

func _set_tile(x: int, y: int, value: int) -> void:
	if x < 0 or y < 0 or x >= map_width or y >= map_height:
		return
	grid[y][x] = value

func _rect_center(r: Rect2i) -> Vector2i:
	return Vector2i(r.position.x + r.size.x / 2, r.position.y + r.size.y / 2)

func get_random_room_center() -> Vector2i:
	if rooms.is_empty():
		return Vector2i(map_width / 2, map_height / 2)
	var idx: int = rng.randi_range(0, rooms.size() - 1)
	var r: Rect2i = rooms[idx]
	return _rect_center(r)

func _ensure_connectivity() -> void:
	var regions: Array = _find_floor_regions()
	if regions.size() <= 1:
		return
	var main_region: Array = regions[0]
	for i in range(1, regions.size()):
		var region: Array = regions[i]
		var best_dist: int = 1000000
		var best_a: Vector2i = Vector2i.ZERO
		var best_b: Vector2i = Vector2i.ZERO
		for tile_a in region:
			for tile_b in main_region:
				var dist: int = abs(tile_a.x - tile_b.x) + abs(tile_a.y - tile_b.y)
				if dist < best_dist:
					best_dist = dist
					best_a = tile_a
					best_b = tile_b
		_carve_corridor_between(best_a, best_b)
		main_region.append_array(region)

func _find_floor_regions() -> Array:
	var visited: Array = []
	for y in range(map_height):
		var row: Array = []
		row.resize(map_width)
		row.fill(false)
		visited.append(row)
	var regions: Array = []
	for y in range(map_height):
		for x in range(map_width):
			if grid[y][x] == TILE_FLOOR and not visited[y][x]:
				var region: Array = []
				_flood_fill(Vector2i(x, y), visited, region)
				regions.append(region)
	return regions

func _flood_fill(start: Vector2i, visited: Array, region: Array) -> void:
	var stack: Array = [start]
	while not stack.is_empty():
		var pos: Vector2i = stack.pop_back()
		if pos.x < 0 or pos.y < 0 or pos.x >= map_width or pos.y >= map_height:
			continue
		if visited[pos.y][pos.x]:
			continue
		if grid[pos.y][pos.x] != TILE_FLOOR:
			continue
		visited[pos.y][pos.x] = true
		region.append(pos)
		stack.append(Vector2i(pos.x + 1, pos.y))
		stack.append(Vector2i(pos.x - 1, pos.y))
		stack.append(Vector2i(pos.x, pos.y + 1))
		stack.append(Vector2i(pos.x, pos.y - 1))

func _carve_corridor_between(a: Vector2i, b: Vector2i) -> void:
	if rng.next_bool():
		_carve_h(a.x, b.x, a.y)
		_carve_v(a.y, b.y, b.x)
	else:
		_carve_v(a.y, b.y, a.x)
		_carve_h(a.x, b.x, b.y)


class BSPNode:
	extends RefCounted

	var rect: Rect2i
	var left: BSPNode = null
	var right: BSPNode = null
	var room: Rect2i = Rect2i()

	func _init(p_rect: Rect2i) -> void:
		rect = p_rect
