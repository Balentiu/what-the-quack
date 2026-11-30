extends Node2D

@export var enemy_scene: PackedScene
@export var spawn_radius: float = 700.0
@export var arena_left: float = -1120.0
@export var arena_right: float = 1120.0
@export var arena_top: float = -670.0
@export var arena_bottom: float = 670.0
@export var min_distance_from_player: float = 260.0
@export var hud_path: NodePath

@export_group("Wave Scaling")
@export var base_spawn_interval: float = 1.6
@export var min_spawn_interval: float = 0.45
@export var interval_reduction_per_wave: float = 0.12
@export var base_per_spawn: int = 1
@export var max_per_spawn: int = 5
@export var base_max_active_enemies: int = 20
@export var active_enemies_per_wave: int = 6

@onready var timer: Timer = $Timer

var _hud: Node = null
var _last_wave: int = -1

func _ready() -> void:
	_try_bind_hud()
	_sync_wave_scaling(true)
	if timer and not timer.timeout.is_connected(_on_timer_timeout):
		timer.timeout.connect(_on_timer_timeout)

func _process(_delta: float) -> void:
	_sync_wave_scaling(false)

func _try_bind_hud() -> void:
	if hud_path != NodePath():
		_hud = get_node_or_null(hud_path)
	if _hud == null:
		_hud = get_tree().get_first_node_in_group("hud")

func _get_current_wave() -> int:
	if _hud == null or not is_instance_valid(_hud):
		_try_bind_hud()
	if _hud != null and "current_wave" in _hud:
		return max(1, int(_hud.current_wave))
	return 1

func _sync_wave_scaling(force: bool) -> void:
	var wave := _get_current_wave()
	if not force and wave == _last_wave:
		return
	_last_wave = wave

	if timer != null:
		var scaled_interval := base_spawn_interval - float(wave - 1) * interval_reduction_per_wave
		timer.wait_time = maxf(min_spawn_interval, scaled_interval)
		if timer.is_stopped():
			timer.start()

func _get_enemies_to_spawn_this_tick() -> int:
	var wave := _get_current_wave()
	var count := base_per_spawn + int(floor(float(wave - 1) * 0.6))
	return clampi(count, 1, max_per_spawn)

func _get_max_active_enemies() -> int:
	var wave := _get_current_wave()
	return base_max_active_enemies + (wave - 1) * active_enemies_per_wave

func _can_spawn_enemy() -> bool:
	if get_tree().paused:
		return false
	if _hud == null or not is_instance_valid(_hud):
		_try_bind_hud()
	if _hud != null and "is_wave_active" in _hud:
		if not bool(_hud.is_wave_active):
			return false
	var active_count := get_tree().get_nodes_in_group("enemies").size()
	return active_count < _get_max_active_enemies()

func _on_timer_timeout() -> void:
	if not _can_spawn_enemy():
		return
	var player: Node = get_tree().get_first_node_in_group("player")
	if player == null or enemy_scene == null:
		return

	var max_active := _get_max_active_enemies()
	var current_active := get_tree().get_nodes_in_group("enemies").size()
	var to_spawn := mini(_get_enemies_to_spawn_this_tick(), max_active - current_active)

	for _i in range(max(0, to_spawn)):
		var enemy: Node = enemy_scene.instantiate()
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
