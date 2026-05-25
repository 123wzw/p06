class_name Monster
extends CharacterBody2D

enum State { IDLE, PATROL, CHASE, SEARCH }

@export var speed: float = 100.0
@export var vision_range: float = 200.0
@export var search_duration: float = 3.0
@export var patrol_radius: float = 60.0
@export var radius: float = 5.0

var state: State = State.IDLE
var player: Node2D
var navigation_agent: NavigationAgent2D
var last_known_position: Vector2
var search_timer: float = 0.0
var patrol_timer: float = 0.0
var home_position: Vector2
var _collision_shape: CollisionShape2D
var _visual: ColorRect

func _ready() -> void:
	_collision_shape = CollisionShape2D.new()
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = radius
	_collision_shape.shape = circle
	add_child(_collision_shape)

	_visual = ColorRect.new()
	_visual.color = Color(0.9, 0.2, 0.2, 1.0)
	var s: float = radius * 2.0
	_visual.size = Vector2(s, s)
	_visual.position = Vector2(-radius, -radius)
	_visual.z_index = 5
	add_child(_visual)

	navigation_agent = NavigationAgent2D.new()
	navigation_agent.path_desired_distance = 4.0
	navigation_agent.target_desired_distance = 4.0
	navigation_agent.velocity_computed.connect(_on_velocity_computed)
	add_child(navigation_agent)

	home_position = global_position
	last_known_position = home_position
	_change_state(State.IDLE)

func setup(p_player: Node2D) -> void:
	player = p_player

func _physics_process(delta: float) -> void:
	match state:
		State.IDLE:
			_process_idle(delta)
		State.PATROL:
			_process_patrol(delta)
		State.CHASE:
			_process_chase(delta)
		State.SEARCH:
			_process_search(delta)

	if _can_see_player():
		if state != State.CHASE:
			_change_state(State.CHASE)
		last_known_position = player.global_position

func _process_idle(delta: float) -> void:
	patrol_timer += delta
	if patrol_timer > 2.0:
		patrol_timer = 0.0
		_change_state(State.PATROL)

func _process_patrol(delta: float) -> void:
	if navigation_agent.is_navigation_finished():
		var offset: Vector2 = Vector2(
			randf_range(-patrol_radius, patrol_radius),
			randf_range(-patrol_radius, patrol_radius)
		)
		var target: Vector2 = home_position + offset
		navigation_agent.set_target_position(target)
		patrol_timer = 0.0
	_move_towards_target()

func _process_chase(_delta: float) -> void:
	if player and _can_see_player():
		last_known_position = player.global_position
		navigation_agent.set_target_position(player.global_position)
	_move_towards_target()

func _process_search(delta: float) -> void:
	search_timer += delta
	if navigation_agent.is_navigation_finished():
		if search_timer >= search_duration:
			search_timer = 0.0
			_change_state(State.PATROL)
		else:
			var search_offset: Vector2 = Vector2(
				randf_range(-40.0, 40.0),
				randf_range(-40.0, 40.0)
			)
			navigation_agent.set_target_position(last_known_position + search_offset)
	_move_towards_target()

func _move_towards_target() -> void:
	var next_pos: Vector2 = navigation_agent.get_next_path_position()
	if next_pos == Vector2.INF:
		return
	var direction: Vector2 = (next_pos - global_position).normalized()
	navigation_agent.velocity = direction * speed
	move_and_slide()

func _on_velocity_computed(safe_velocity: Vector2) -> void:
	velocity = safe_velocity

func _can_see_player() -> bool:
	if player == null:
		return false
	var dist: float = global_position.distance_to(player.global_position)
	if dist > vision_range:
		return false
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position, player.global_position)
	query.exclude = [self]
	var result: Dictionary = space.intersect_ray(query)
	return result.is_empty()

func _change_state(new_state: State) -> void:
	state = new_state
	match state:
		State.IDLE:
			_visual.color = Color(0.5, 0.5, 0.5, 1.0)
		State.PATROL:
			_visual.color = Color(0.9, 0.7, 0.2, 1.0)
		State.CHASE:
			_visual.color = Color(0.9, 0.2, 0.2, 1.0)
		State.SEARCH:
			_visual.color = Color(0.2, 0.5, 0.9, 1.0)
