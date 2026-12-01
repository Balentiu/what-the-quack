extends Node2D

@export var projectile_scene: PackedScene = preload("res://scenes/projectile.tscn")
@export var attack_range: float = 400.0
@export var fire_interval: float = 0.6
@export var base_damage: float = 12.0
@export var weapon_type: String = "ranged"
@export var melee_hit_radius: float = 185.0
@export var melee_knockback_multiplier: float = 1.65
@export var knockback_force: float = 240.0
@export var pierce_count: int = 0
@export var custom_sprite_max_size: float = 72.0
@export var throw_weapon_sprite: bool = false

@onready var watergun: Node2D = get_node_or_null("Watergun")
@onready var muzzle: Marker2D = get_node_or_null("Watergun/Muzzle")
@onready var timer: Timer = get_node_or_null("Timer")

var sprite: Sprite2D = null
var _base_watergun_scale_y: float = 1.0
var weapon_data: Dictionary = {}
var _use_custom_sprite: bool = false
var _custom_sprite_scale: Vector2 = Vector2.ONE
var _is_swinging: bool = false
var _player: Node = null
var _last_target_id: int = -1

func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	sprite = get_node_or_null("Sprite2D") as Sprite2D

	if watergun != null:
		_base_watergun_scale_y = absf(watergun.scale.y)
	if sprite != null and not _use_custom_sprite:
		sprite.visible = false

	if timer != null:
		if not timer.timeout.is_connected(_on_timer_timeout):
			timer.timeout.connect(_on_timer_timeout)
		_apply_attack_speed_to_timer()
		timer.start()

func setup_weapon(data: Dictionary) -> void:
	weapon_data = data.duplicate(true)

	if is_inside_tree() and get_tree() != null:
		_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		var p := get_parent()
		while p != null:
			if p.is_in_group("player"):
				_player = p
				break
			p = p.get_parent()

	if sprite == null:
		sprite = get_node_or_null("Sprite2D") as Sprite2D
	if watergun != null:
		_base_watergun_scale_y = absf(watergun.scale.y)

	weapon_type = str(weapon_data.get("weapon_type", "ranged")).to_lower()
	base_damage = float(weapon_data.get("base_damage", 12.0))
	pierce_count = int(weapon_data.get("pierce_count", 0))
	throw_weapon_sprite = bool(weapon_data.get("throw_weapon_sprite", false))

	if weapon_data.has("sprite_size"):
		custom_sprite_max_size = float(weapon_data["sprite_size"])
	if weapon_data.has("knockback_force"):
		knockback_force = float(weapon_data["knockback_force"])
	if weapon_data.has("melee_hit_radius"):
		melee_hit_radius = float(weapon_data["melee_hit_radius"])

	if weapon_data.has("attack_range"):
		attack_range = float(weapon_data["attack_range"])
	elif weapon_type == "melee":
		attack_range = 225.0

	if weapon_data.has("attack_cooldown"):
		fire_interval = float(weapon_data["attack_cooldown"])
	elif weapon_data.has("fire_interval"):
		fire_interval = float(weapon_data["fire_interval"])

	var tex = weapon_data.get("texture", null)
	var use_wg := bool(weapon_data.get("use_watergun_node", false))
	if not weapon_data.has("use_watergun_node"):
		use_wg = (tex == null)

	if tex is Texture2D and not use_wg:
		if sprite == null:
			sprite = Sprite2D.new()
			sprite.name = "Sprite2D"
			add_child(sprite)

		_use_custom_sprite = true
		sprite.texture = tex
		sprite.visible = true

		if watergun != null:
			watergun.visible = false

		var max_dim: float = maxf(float(tex.get_width()), float(tex.get_height()))
		if max_dim > 0.0:
			var s: float = custom_sprite_max_size / max_dim
			_custom_sprite_scale = Vector2(s, s)
			sprite.scale = _custom_sprite_scale
	else:
		_use_custom_sprite = false
		if watergun != null:
			watergun.visible = true
		if sprite != null:
			sprite.visible = false

	_apply_attack_speed_to_timer()

func set_fire_interval(new_interval: float) -> void:
	fire_interval = maxf(0.05, new_interval)
	_apply_attack_speed_to_timer()

func _apply_attack_speed_to_timer() -> void:
	if timer == null:
		return
	var atk_spd: float = _get_stat("attack_speed", 0.0)
	var mult: float = maxf(0.25, 1.0 + (atk_spd / 100.0))
	timer.wait_time = maxf(0.05, fire_interval / mult)

func _get_stat(key: String, default_val: float = 0.0) -> float:
	if _player == null or not is_instance_valid(_player):
		if is_inside_tree() and get_tree() != null:
			_player = get_tree().get_first_node_in_group("player")
	if _player != null and "stats" in _player and typeof(_player.stats) == TYPE_DICTIONARY:
		return float(_player.stats.get(key, default_val))
	return default_val

func _get_origin_position() -> Vector2:
	if _player != null and is_instance_valid(_player) and _player is Node2D:
		return (_player as Node2D).global_position
	return global_position

func _get_effective_range() -> float:
	var base_r := attack_range
	if weapon_type == "melee":
		base_r = maxf(base_r, melee_hit_radius + 45.0)
	return maxf(60.0, base_r + _get_stat("range", 0.0))

func _get_final_damage() -> float:
	var dmg_pct: float = _get_stat("damage", 0.0)
	var specific_bonus: float = 0.0

	if weapon_type == "melee":
		specific_bonus = _get_stat("melee_damage", 0.0)
	else:
		specific_bonus = _get_stat("ranged_damage", 0.0)

	var total_dmg: float = (base_damage + specific_bonus) * maxf(0.1, 1.0 + (dmg_pct / 100.0))
	var crit_chance: float = clampf(_get_stat("crit_chance", 0.0), 0.0, 100.0)
	if crit_chance > 0.0 and randf() * 100.0 < crit_chance:
		total_dmg *= 1.5

	return maxf(1.0, total_dmg)

func _get_candidate_enemies() -> Array[Node2D]:
	var result: Array[Node2D] = []
	var grouped := get_tree().get_nodes_in_group("enemies")
	for n in grouped:
		if is_instance_valid(n) and n is Node2D:
			result.append(n as Node2D)

	if result.is_empty() and get_tree().current_scene != null:
		_collect_enemy_fallbacks(get_tree().current_scene, result)

	return result

func _collect_enemy_fallbacks(node: Node, out: Array[Node2D]) -> void:
	if node != self and node != _player and node is Node2D:
		if node.has_method("take_damage") or ("hp" in node):
			out.append(node as Node2D)
	for child in node.get_children():
		_collect_enemy_fallbacks(child, out)

func _get_closest_enemy() -> Node2D:
	var enemies := _get_candidate_enemies()
	var closest: Node2D = null
	var min_dist := _get_effective_range()
	var origin := _get_origin_position()

	for enemy in enemies:
		var dist := origin.distance_to(enemy.global_position)
		if dist < min_dist:
			min_dist = dist
			closest = enemy

	return closest

func _physics_process(_delta: float) -> void:
	_apply_attack_speed_to_timer()
	if _is_swinging:
		return

	var closest_enemy := _get_closest_enemy()
	if closest_enemy != null:
		aim_at_point(closest_enemy.global_position)
		var target_id := closest_enemy.get_instance_id()
		if target_id != _last_target_id and timer != null and not timer.is_stopped():
			if timer.time_left <= maxf(0.08, timer.wait_time * 0.35):
				_last_target_id = target_id
				timer.stop()
				_trigger_attack(closest_enemy)
				timer.start()
	else:
		_last_target_id = -1

func _on_timer_timeout() -> void:
	_apply_attack_speed_to_timer()
	if get_tree().paused:
		return

	var closest_enemy := _get_closest_enemy()
	if closest_enemy == null:
		_last_target_id = -1
		return

	_last_target_id = closest_enemy.get_instance_id()
	_trigger_attack(closest_enemy)

func _trigger_attack(target: Node2D) -> void:
	aim_at_point(target.global_position)
	if weapon_type == "melee":
		_perform_melee_swing(target)
	else:
		_shoot_ranged(target)

func _shoot_ranged(target: Node2D) -> void:
	if projectile_scene == null:
		return

	var spawn_pos := global_position
	if not _use_custom_sprite and muzzle != null:
		spawn_pos = muzzle.global_position

	var dir := spawn_pos.direction_to(target.global_position)
	var aim_angle := dir.angle()

	var proj := projectile_scene.instantiate()
	var dmg := _get_final_damage()
	if "damage" in proj:
		proj.damage = dmg
	elif proj.has_method("set_damage"):
		proj.set_damage(dmg)

	if "direction" in proj:
		proj.direction = dir
	if "velocity" in proj and typeof(proj.velocity) == TYPE_VECTOR2 and proj.velocity.length() > 0.0:
		proj.velocity = dir * proj.velocity.length()
	if "knockback" in proj:
		proj.knockback = knockback_force
	elif "knockback_force" in proj:
		proj.knockback_force = knockback_force

	if pierce_count > 0 and "pierce_count" in proj:
		proj.pierce_count = pierce_count

	if throw_weapon_sprite and _use_custom_sprite and sprite != null and sprite.texture != null:
		_apply_thrown_weapon_visual(proj, sprite.texture, aim_angle)

	get_tree().current_scene.add_child(proj)
	if proj is Node2D:
		var p2d := proj as Node2D
		p2d.global_position = spawn_pos
		p2d.rotation = aim_angle

func _apply_thrown_weapon_visual(proj: Node, tex: Texture2D, aim_angle: float) -> void:
	var target_sprite := _find_first_sprite(proj)
	if target_sprite == null:
		target_sprite = Sprite2D.new()
		target_sprite.name = "HarpoonSprite"
		proj.add_child(target_sprite)

	target_sprite.texture = tex
	var max_dim: float = maxf(float(tex.get_width()), float(tex.get_height()))
	if max_dim > 0.0:
		var s: float = (custom_sprite_max_size * 0.85) / max_dim
		var flip_y := cos(aim_angle) < 0.0
		target_sprite.scale = Vector2(s, -s if flip_y else s)

func _find_first_sprite(node: Node) -> Sprite2D:
	if node is Sprite2D:
		return node as Sprite2D
	for child in node.get_children():
		var found := _find_first_sprite(child)
		if found != null:
			return found
	return null

func _perform_melee_swing(target: Node2D) -> void:
	var aim_node: Node2D = sprite if (_use_custom_sprite and sprite != null) else watergun
	var origin := _get_origin_position()
	var dir: Vector2 = origin.direction_to(target.global_position)
	var dist_to_target: float = origin.distance_to(target.global_position)
	var base_angle: float = dir.angle()
	var effective_hit_radius: float = maxf(melee_hit_radius, dist_to_target + 35.0) + (_get_stat("range", 0.0) * 0.5)
	var final_dmg: float = _get_final_damage()

	for enemy in _get_candidate_enemies():
		if not is_instance_valid(enemy):
			continue
		var dist_from_player: float = origin.distance_to(enemy.global_position)
		var dist_from_target: float = target.global_position.distance_to(enemy.global_position)
		if dist_from_player <= effective_hit_radius or dist_from_target <= (effective_hit_radius * 0.85):
			_damage_enemy(enemy, final_dmg)

	if aim_node == null:
		return

	_is_swinging = true
	var start_pos: Vector2 = aim_node.position
	var range_bonus: float = _get_stat("range", 0.0) * 0.5
	var thrust_dist: float = clampf(dist_to_target * 0.92, 130.0, 225.0) + range_bonus
	var thrust_pos: Vector2 = start_pos + dir * thrust_dist

	var swing_start: float = base_angle - 1.35
	var swing_end: float = base_angle + 1.35

	aim_node.rotation = swing_start
	_apply_flip_for_angle(aim_node, swing_start)

	var strike_tw := create_tween().set_parallel(true)
	strike_tw.tween_property(aim_node, "position", thrust_pos, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	strike_tw.tween_property(aim_node, "rotation", swing_end, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	strike_tw.finished.connect(func():
		var return_tw := create_tween()
		return_tw.tween_property(aim_node, "position", start_pos, 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		return_tw.finished.connect(func():
			aim_node.position = start_pos
			_is_swinging = false
			var next_target := _get_closest_enemy()
			if next_target != null:
				aim_at_point(next_target.global_position)
			else:
				_apply_flip_for_angle(aim_node, base_angle)
		)
	)

func _damage_enemy(enemy: Node2D, dmg: float) -> void:
	if not is_instance_valid(enemy):
		return

	var kb_dir: Vector2 = _get_origin_position().direction_to(enemy.global_position)
	if kb_dir == Vector2.ZERO:
		kb_dir = Vector2.RIGHT

	var force: float = knockback_force
	if weapon_type == "melee":
		force *= melee_knockback_multiplier

	var kb_vec: Vector2 = kb_dir * force

	if enemy.has_method("take_damage"):
		if enemy.get_method_argument_count("take_damage") >= 2:
			enemy.take_damage(dmg, kb_vec)
		else:
			enemy.take_damage(dmg)
	elif enemy.has_method("apply_damage"):
		enemy.apply_damage(dmg)
	elif "hp" in enemy:
		enemy.hp -= dmg
		if enemy.hp <= 0.0 and enemy.has_method("die"):
			enemy.die()

	if not is_instance_valid(enemy):
		return

	var handled_kb := false
	if enemy.has_method("apply_knockback"):
		enemy.apply_knockback(kb_vec)
		handled_kb = true
	elif "knockback_velocity" in enemy:
		enemy.knockback_velocity = kb_vec
		handled_kb = true
	elif "knockback" in enemy and typeof(enemy.knockback) == TYPE_VECTOR2:
		enemy.knockback = kb_vec
		handled_kb = true

	if enemy is CharacterBody2D:
		var body := enemy as CharacterBody2D
		body.velocity = kb_vec if not handled_kb else (body.velocity + kb_vec)
		# Mic impuls fizic de recul ca să se simtă clar și dacă inamicul își rescrie velocity pe frame
		var push_dist: float = clampf(force * 0.08, 10.0, 34.0)
		body.global_position += kb_dir * push_dist
	elif not handled_kb:
		var push_dist: float = clampf(force * 0.08, 10.0, 34.0)
		enemy.global_position += kb_dir * push_dist

func _apply_flip_for_angle(aim_node: Node2D, angle: float) -> void:
	var facing_left := cos(angle) < 0.0
	if _use_custom_sprite:
		var sy := absf(_custom_sprite_scale.y)
		aim_node.scale = Vector2(_custom_sprite_scale.x, -sy if facing_left else sy)
	else:
		aim_node.scale.y = -_base_watergun_scale_y if facing_left else _base_watergun_scale_y

func aim_at_point(target_global_pos: Vector2) -> void:
	var aim_node: Node2D = sprite if (_use_custom_sprite and sprite != null) else watergun
	if aim_node == null:
		return

	var angle := aim_node.global_position.direction_to(target_global_pos).angle()
	aim_node.rotation = angle
	_apply_flip_for_angle(aim_node, angle)
