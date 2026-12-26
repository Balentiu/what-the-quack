extends Node2D

@export var enemy_scene: PackedScene = preload("res://scenes/enemy_chaser.tscn")
@export var extra_enemy_scenes: Array[PackedScene] = []
@export var base_spawn_interval: float = 1.4
@export var min_spawn_interval: float = 0.35
@export var max_alive_enemies: int = 45
@export var extra_alive_cap_per_wave: int = 6
@export var max_enemies_per_burst: int = 6
@export var min_distance_from_player: float = 250.0
@export var min_distance_between_spawns: float = 140.0
@export var spawn_padding: float = 72.0

@export_group("Arena Bounds")
@export var arena_node: NodePath
@export var use_manual_arena_rect: bool = false
@export var manual_arena_rect: Rect2 = Rect2(-800.0, -450.0, 1600.0, 900.0)
@export var debug_draw_spawn_bounds: bool = false

var _spawn_timer: Timer = null
var _player: Node2D = null
var _current_wave: int = 1
var _spawning_enabled: bool = true
var _spawn_lock_timer: float = 0.0
var _recent_spawns: Array[Vector2] = []

const MAX_RECENT_SPAWNS: int = 12

func _ready() -> void:
	randomize()
	add_to_group("enemy_spawner")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_resolve_player()
	_setup_single_timer()
	_connect_wave_signals()
	if debug_draw_spawn_bounds:
		queue_redraw()

func _process(delta: float) -> void:
	if _spawn_lock_timer > 0.0:
		_spawn_lock_timer -= delta
	if debug_draw_spawn_bounds:
		queue_redraw()

func _draw() -> void:
	if not debug_draw_spawn_bounds:
		return
	var outer := _get_arena_rect()
	var inner := _get_padded_spawn_rect(outer)
	draw_rect(Rect2(to_local(outer.position), outer.size), Color(1.0, 0.85, 0.2, 0.85), false, 3.0)
	draw_rect(Rect2(to_local(inner.position), inner.size), Color(0.2, 1.0, 0.4, 0.9), false, 2.0)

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

func _sync_wave_from_hud() -> void:
	if get_tree() == null:
		return
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and "current_wave" in hud:
		var hud_wave := maxi(1, int(hud.current_wave))
		if hud_wave != _current_wave:
			_current_wave = hud_wave
			_update_spawn_rate()

func _on_wave_resumed() -> void:
	_current_wave += 1
	_spawning_enabled = true
	_recent_spawns.clear()
	_update_spawn_rate()
	if _spawn_timer != null and _spawn_timer.is_stopped():
		_spawn_timer.start()

func set_wave(wave_num: int) -> void:
	_current_wave = maxi(1, wave_num)
	_spawning_enabled = true
	_recent_spawns.clear()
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
	var scaled := base_spawn_interval * pow(0.91, float(maxi(0, _current_wave - 1)))
	_spawn_timer.wait_time = maxf(min_spawn_interval, scaled)

func _on_spawn_timer_timeout() -> void:
	if not _spawning_enabled or get_tree().paused:
		return
	_sync_wave_from_hud()
	spawn_wave_burst()

func _get_node_world_rect(node: Node) -> Rect2:
	if node == null:
		return Rect2()

	if node is Sprite2D:
		var sp := node as Sprite2D
		if sp.texture != null:
			var tex_size := sp.region_rect.size if sp.region_enabled else sp.texture.get_size()
			var sz := tex_size * sp.global_scale.abs()
			var top_left := sp.global_position + (sp.offset * sp.global_scale) - (sz * 0.5 if sp.centered else Vector2.ZERO)
			return Rect2(top_left, sz)

	if node is Control:
		var ctrl := node as Control
		return Rect2(ctrl.global_position, ctrl.size * ctrl.scale.abs())

	if node.is_class("TileMapLayer") or node.is_class("TileMap"):
		var used: Rect2i = node.call("get_used_rect")
		var ts = node.get("tile_set")
		if used.size.x > 0 and used.size.y > 0 and ts != null and node is Node2D:
			var n2d := node as Node2D
			var cell_sz := Vector2(ts.tile_size)
			var p1 := n2d.to_global(Vector2(used.position) * cell_sz)
			var p2 := n2d.to_global(Vector2(used.end) * cell_sz)
			return Rect2(p1, p2 - p1).abs()

	return Rect2()

func _get_arena_rect() -> Rect2:
	if use_manual_arena_rect and manual_arena_rect.size.x > 100.0 and manual_arena_rect.size.y > 100.0:
		return manual_arena_rect

	if arena_node != NodePath():
		var explicit_node := get_node_or_null(arena_node)
		var explicit_rect := _get_node_world_rect(explicit_node)
		if explicit_rect.size.x > 150.0 and explicit_rect.size.y > 150.0:
			return explicit_rect

	var arena := get_parent()
	if arena != null:
		var best_area := 0.0
		var best_rect := Rect2()
		for child in arena.get_children():
			if child == self or child is CanvasLayer:
				continue
			var r := _get_node_world_rect(child)
			var area := r.size.x * r.size.y
			if area > best_area and r.size.x > 300.0 and r.size.y > 300.0:
				best_area = area
				best_rect = r
		if best_area > 0.0:
			return best_rect

	var vp_size := get_viewport_rect().size
	if vp_size.x < 200.0 or vp_size.y < 200.0:
		vp_size = Vector2(1920.0, 1080.0)

	if get_viewport() != null:
		var cam := get_viewport().get_camera_2d()
		if cam != null:
			var has_limits := (
				cam.limit_left > -100000 and cam.limit_right < 100000 and
				cam.limit_top > -100000 and cam.limit_bottom < 100000
			)
			if has_limits:
				return Rect2(
					float(cam.limit_left),
					float(cam.limit_top),
					float(cam.limit_right - cam.limit_left),
					float(cam.limit_bottom - cam.limit_top)
				)
			var center := cam.get_screen_center_position()
			return Rect2(center - vp_size * 0.5, vp_size)

	return Rect2(Vector2.ZERO, vp_size)

func _get_padded_spawn_rect(outer: Rect2) -> Rect2:
	var pad_x := minf(spawn_padding, outer.size.x * 0.25)
	var pad_y := minf(spawn_padding, outer.size.y * 0.25)
	var pos := Vector2(outer.position.x + pad_x, outer.position.y + pad_y)
	var sz := Vector2(maxf(48.0, outer.size.x - pad_x * 2.0), maxf(48.0, outer.size.y - pad_y * 2.0))
	return Rect2(pos, sz)

func _record_spawn_point(pt: Vector2) -> void:
	_recent_spawns.append(pt)
	if _recent_spawns.size() > MAX_RECENT_SPAWNS:
		_recent_spawns.pop_front()

func _pick_spawn_position() -> Vector2:
	_resolve_player()
	var inner := _get_padded_spawn_rect(_get_arena_rect())
	var min_x := inner.position.x
	var max_x := inner.end.x
	var min_y := inner.position.y
	var max_y := inner.end.y

	var has_player := _player != null and is_instance_valid(_player)
	var player_pos := _player.global_position if has_player else Vector2.ZERO

	var samples: Array[Vector2] = []
	for _i in range(32):
		samples.append(Vector2(randf_range(min_x, max_x), randf_range(min_y, max_y)))

	var valid: Array[Vector2] = []
	if has_player:
		for pt in samples:
			if player_pos.distance_to(pt) >= min_distance_from_player:
				valid.append(pt)
		if valid.is_empty():
			for pt in samples:
				if player_pos.distance_to(pt) >= min_distance_from_player * 0.6:
					valid.append(pt)
	else:
		valid = samples

	if valid.is_empty():
		var best_pt := samples[0]
		var best_d := player_pos.distance_to(best_pt)
		for pt in samples:
			var d := player_pos.distance_to(pt)
			if d > best_d:
				best_d = d
				best_pt = pt
		_record_spawn_point(best_pt)
		return best_pt

	var scored: Array[Dictionary] = []
	for pt in valid:
		var nearest_recent := 99999.0
		for prev in _recent_spawns:
			nearest_recent = minf(nearest_recent, pt.distance_to(prev))
		var spacing_score := minf(nearest_recent, min_distance_between_spawns * 2.0)
		var jitter := randf_range(0.0, min_distance_between_spawns * 0.85)
		scored.append({"pt": pt, "score": spacing_score + jitter})

	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)

	var top_k := mini(4, scored.size())
	var chosen: Vector2 = scored[randi() % top_k]["pt"]
	_record_spawn_point(chosen)
	return chosen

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

func _get_burst_count_for_wave() -> int:
	var w := maxi(1, _current_wave)
	var min_count := clampi(1 + int(floor(float(w - 1) / 3.0)), 1, max_enemies_per_burst)
	var max_count := clampi(1 + int(floor(float(w) / 2.0)), min_count, max_enemies_per_burst)
	return randi_range(min_count, max_count)

func spawn_wave_burst() -> void:
	if get_tree() == null or _spawn_lock_timer > 0.0:
		return

	var alive_count := get_tree().get_nodes_in_group("enemies").size()
	var effective_cap := mini(105, max_alive_enemies + maxi(0, _current_wave - 1) * extra_alive_cap_per_wave)
	var available_slots := effective_cap - alive_count
	if available_slots <= 0:
		return

	var burst_count := mini(available_slots, _get_burst_count_for_wave())
	_spawn_lock_timer = min_spawn_interval * 0.65

	for _i in range(burst_count):
		_spawn_single_enemy_at(_pick_spawn_position())

func spawn_enemy() -> void:
	if get_tree() == null or _spawn_lock_timer > 0.0:
		return

	var alive_count := get_tree().get_nodes_in_group("enemies").size()
	var effective_cap := mini(105, max_alive_enemies + maxi(0, _current_wave - 1) * extra_alive_cap_per_wave)
	if alive_count >= effective_cap:
		return

	_spawn_lock_timer = min_spawn_interval * 0.65
	_spawn_single_enemy_at(_pick_spawn_position())

func _spawn_single_enemy_at(spawn_pos: Vector2) -> void:
	var chosen_scene := _pick_enemy_scene()
	if chosen_scene == null:
		return

	var enemy := chosen_scene.instantiate()
	if enemy == null:
		return

	var target_parent: Node = get_parent() if get_parent() != null else get_tree().current_scene
	if enemy is Node2D:
		if target_parent is Node2D:
			(enemy as Node2D).position = (target_parent as Node2D).to_local(spawn_pos)
		else:
			(enemy as Node2D).position = spawn_pos

	target_parent.add_child(enemy)
	enemy.add_to_group("enemies")

	if enemy is Node2D:
		(enemy as Node2D).global_position = spawn_pos

	if enemy.has_method("apply_wave_scaling"):
		enemy.apply_wave_scaling(_current_wave)
	else:
		var wave_mult := 1.0 + float(maxi(0, _current_wave - 1)) * 0.22
		if "max_hp" in enemy:
			enemy.max_hp = round(float(enemy.max_hp) * wave_mult)
		if "hp" in enemy:
			enemy.hp = float(enemy.max_hp) if "max_hp" in enemy else round(float(enemy.hp) * wave_mult)
