class_name Player
extends CharacterBody2D

@export var speed: float = 180.0
@export var radius: float = 6.0

var _collision_shape: CollisionShape2D
var _visual: ColorRect

func _ready() -> void:
	_collision_shape = CollisionShape2D.new()
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = radius
	_collision_shape.shape = circle
	add_child(_collision_shape)

	_visual = ColorRect.new()
	_visual.color = Color(0.95, 0.85, 0.35, 1.0)
	var s: float = radius * 2.0
	_visual.size = Vector2(s, s)
	_visual.position = Vector2(-radius, -radius)
	_visual.z_index = 5
	add_child(_visual)

func _physics_process(delta: float) -> void:
	var direction: Vector2 = Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	)
	if direction != Vector2.ZERO:
		direction = direction.normalized()
	velocity = direction * speed
	move_and_slide()
