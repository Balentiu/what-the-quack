extends Node2D

@export var enemy_scene: PackedScene
@export var spawn_radius: float = 700.0
@export var arena_left: float = -1120.0
@export var arena_right: float = 1120.0
@export var arena_top: float = -670.0
@export var arena_bottom: float = 670.0
@export var min_distance_from_player: float = 260.0

@onready var timer: Timer = $Timer

func _ready() -> void:
	timer.timeout.connect(_on_timer_timeout)

func _on_timer_timeout() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player == null or enemy_scene == null:
		return
		
	var enemy = enemy_scene.instantiate()
	enemy.global_position = get_random_arena_spawn_position()
	get_tree().current_scene.call_deferred("add_child", enemy)
	
func get_random_arena_spawn_position() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var pos := Vector2.ZERO

	for attempt in range(10):
		pos = Vector2(
			randf_range(arena_left, arena_right),
			randf_range(arena_top, arena_bottom)
		)
		if player == null or pos.distance_to(player.global_position) >= min_distance_from_player:
			return pos

	return pos
