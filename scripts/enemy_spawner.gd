extends Node2D

@export var enemy_scene: PackedScene = preload("res://scenes/enemy_chaser.tscn")
@export var extra_enemy_scenes: Array[PackedScene] = []
@export var base_spawn_interval: float = 1.4
@export var min_spawn_interval: float = 0.35
@export var max_alive_enemies: int = 45
@export var min_distance_from_player: float = 260.0
@export var spawn_padding: float = 72.0

var _spawn_timer: Timer = null
var _player: Node2D = null
var _current_wave: int = 1
var _spawning_enabled: bool = true
var _spawn_lock_timer: float = 0.0

func _ready() -> void:
	add_to_group("enemy_spawner")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_resolve_player()
	_setup_single_timer()
	_connect_wave_signals()

func _process(delta: float) -> void:
	if _spawn_lock_timer > 0.0:
		_spawn_lock_timer -= delta

func _resolve_player() -> void:
	if _player != null and is_instance_valid(_player):
		return
	if get_tree() != null:
		_player = get_tree().get_first_node_in_group("player") as Node2D

func _setup_single_timer() -> void:
	for child in get_children():
		if child is Timer:
			child.stop()
			remove_child(child)
			child.queue_free()

	_spawn_timer = Timer.new()
	_spawn_timer.name = "WaveSpawnTimer"
	_spawn_timer.one_shot = false
	_spawn_timer.autostart = false
	_spawn_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_spawn_timer)

	_spawn_timer.timeout.connect(_on_spawn_timer_timeout)
	_update_spawn_rate()
	_spawn_timer.start()

func _connect_wave_signals() -> void:
	if get_tree() == null:
		return
	var shop := get_tree().get_first_node_in_group("shop_ui")
	if shop != null and shop.has_signal("shop_closed"):
		if not shop.shop_closed.is_connected(_on_wave_resumed):
			shop.shop_closed.connect(_on_wave_resumed)

func _on_wave_resumed() -> void:
	_current_wave += 1
	_spawning_enabled = true
	_update_spawn_rate()
	if _spawn_timer != null and _spawn_timer.is_stopped():
		_spawn_timer.start()

func set_wave(wave_num: int) -> void:
	_current_wave = maxi(1, wave_num)
	_spawning_enabled = true
	_update_spawn_rate()
	if _spawn_timer != null and _spawn_timer.is_stopped():
		_spawn_timer.start()

func set_spawning_enabled(enabled: bool) -> void:
	_spawning_enabled = enabled
	if _spawn_timer == null:
		return
	if enabled:
		if _spawn_timer.is_stopped():
			_spawn_timer.start()
	else:
		_spawn_timer.stop()

func _update_spawn_rate() -> void:
	if _spawn_timer == null:
		return
	var scaled := base_spawn_interval * pow(0.92, float(maxi(0, _current_wave - 1)))
	_spawn_timer.wait_time = maxf(min_spawn_interval, scaled)

func _on_spawn_timer_timeout() -> void:
	if not _spawning_enabled or get_tree().paused:
		return
	spawn_enemy()

func _get_arena_rect() -> Rect2:
	var vp_size := get_viewport_rect().size
	if vp_size.x < 200.0 or vp_size.y < 200.0:
		vp_size = Vector2(1920.0, 1080.0)
	var vp_rect := Rect2(Vector2.ZERO, vp_size)

	var arena := get_parent()
	if arena != null:
		var best_area := 0.0
		var best_rect := Rect2()
		for child in arena.get_children():
			if child is Sprite2D:
				var sp := child as Sprite2D
				if sp.texture != null:
					var sz := sp.texture.get_size() * sp.global_scale.abs()
					var pos := sp.global_position - (sz * 0.5 if sp.centered else Vector2.ZERO)
					var area := sz.x * sz.y
					if area > best_area and sz.x > 300.0 and sz.y > 300.0:
						best_area = area
						best_rect = Rect2(pos, sz)
			elif child is Control:
				var ctrl := child as Control
				var sz := ctrl.size * ctrl.scale.abs()
				var area := sz.x * sz.y
				if area > best_area and sz.x > 300.0 and sz.y > 300.0:
					best_area = area
					best_rect = Rect2(ctrl.global_position, sz)

		if best_area > 0.0:
			var clipped := best_rect.intersection(vp_rect)
			if clipped.size.x > 200.0 and clipped.size.y > 200.0:
				return clipped
			return best_rect

	return vp_rect

func _pick_spawn_position() -> Vector2:
	_resolve_player()
	var rect := _get_arena_rect()
	var min_x := rect.position.x + spawn_padding
	var max_x := maxf(min_x + 48.0, rect.end.x - spawn_padding)
	var min_y := rect.position.y + spawn_padding
	var max_y := maxf(min_y + 48.0, rect.end.y - spawn_padding)

	var candidate := Vector2(randf_range(min_x, max_x), randf_range(min_y, max_y))
	if _player == null or not is_instance_valid(_player):
		return candidate

	var player_pos := _player.global_position
	var best_pos := candidate
	var best_dist := player_pos.distance_to(candidate)

	for _attempt in range(18):
		var pt := Vector2(randf_range(min_x, max_x), randf_range(min_y, max_y))
		var dist := player_pos.distance_to(pt)
		if dist >= min_distance_from_player:
			return pt
		if dist > best_dist:
			best_dist = dist
			best_pos = pt

	return best_pos

func _pick_enemy_scene() -> PackedScene:
	var pool: Array[PackedScene] = []
	if enemy_scene != null:
		pool.append(enemy_scene)
	for s in extra_enemy_scenes:
		if s != null:
			pool.append(s)
	if pool.is_empty():
		return null
	return pool[randi() % pool.size()]

func spawn_enemy() -> void:
	if get_tree() == null or _spawn_lock_timer > 0.0:
		return

	var alive_count := get_tree().get_nodes_in_group("enemies").size()
	if alive_count >= max_alive_enemies:
		return

	var chosen_scene := _pick_enemy_scene()
	if chosen_scene == null:
		return

	var enemy := chosen_scene.instantiate()
	if enemy == null:
		return

	_spawn_lock_timer = min_spawn_interval * 0.75

	var target_parent: Node = get_parent() if get_parent() != null else get_tree().current_scene
	target_parent.add_child(enemy)
	enemy.add_to_group("enemies")

	if enemy is Node2D:
		(enemy as Node2D).global_position = _pick_spawn_position()

	if enemy.has_method("apply_wave_scaling"):
		enemy.apply_wave_scaling(_current_wave)
	else:
		var wave_mult := 1.0 + float(maxi(0, _current_wave - 1)) * 0.22
		if "max_hp" in enemy:
			enemy.max_hp = round(float(enemy.max_hp) * wave_mult)
		if "hp" in enemy:
			enemy.hp = float(enemy.max_hp) if "max_hp" in enemy else round(float(enemy.hp) * wave_mult)
