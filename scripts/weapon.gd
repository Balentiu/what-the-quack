extends Node2D

@export var projectile_scene: PackedScene = preload("res://scenes/projectile.tscn")
@export var attack_range: float = 400.0
@export var fire_interval: float = 0.6
@export var base_damage: float = 12.0
@export var weapon_type: String = "ranged" # "ranged" sau "melee"
@export var melee_style: String = "thrust" # "thrust" (liniar) sau "sweep" (arc larg)
@export var melee_hit_radius: float = 235.0
@export var melee_width: float = 52.0
@export var melee_thrust_multiplier: float = 1.25
@export var knockback_force: float = 240.0
@export var melee_knockback_multiplier: float = 1.65
@export var pierce_count: int = 0
@export var custom_sprite_max_size: float = 72.0
@export var throw_weapon_sprite: bool = false
@export var orbit_vertical_offset: float = 0.0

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

var _orbit_slot_index: int = 0
var _orbit_total_slots: int = 1
var _orbit_bob_phase: float = 0.0
var _melee_area: Area2D = null
var _melee_shape_node: CollisionShape2D = null

const ORBIT_SLOTS_BY_COUNT: Dictionary = {
	1: [Vector2(42.0, 6.0)],
	2: [Vector2(44.0, 6.0), Vector2(-44.0, 6.0)],
	3: [Vector2(44.0, 8.0), Vector2(-44.0, 8.0), Vector2(0.0, -44.0)],
	4: [Vector2(42.0, -24.0), Vector2(-42.0, -24.0), Vector2(42.0, 18.0), Vector2(-42.0, 18.0)],
	5: [Vector2(46.0, -14.0), Vector2(-46.0, -14.0), Vector2(44.0, 20.0), Vector2(-44.0, 20.0), Vector2(0.0, -46.0)],
	6: [Vector2(52.0, 2.0), Vector2(-52.0, 2.0), Vector2(38.0, -30.0), Vector2(-38.0, -30.0), Vector2(38.0, 28.0), Vector2(-38.0, 28.0)]
}

func _ready() -> void:
	add_to_group("player_weapons")
	_resolve_player()
	sprite = get_node_or_null("Sprite2D") as Sprite2D

	if watergun != null:
		_base_watergun_scale_y = absf(watergun.scale.y)
	if sprite != null and not _use_custom_sprite:
		sprite.visible = false

	_ensure_melee_hitbox_nodes()
	_refresh_orbit_slot_from_siblings()
	position = _get_orbit_slot_offset(_orbit_slot_index, _orbit_total_slots)

	var aim_node: Node2D = sprite if (_use_custom_sprite and sprite != null) else watergun
	if aim_node != null:
		aim_node.rotation = 0.0
		_apply_flip_for_angle(aim_node, 0.0)

	if timer != null:
		if not timer.timeout.is_connected(_on_timer_timeout):
			timer.timeout.connect(_on_timer_timeout)
		_apply_attack_speed_to_timer()
		timer.start()

func _resolve_player() -> void:
	if _player != null and is_instance_valid(_player):
		return
	if is_inside_tree() and get_tree() != null:
		_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		var p := get_parent()
		while p != null:
			if p.is_in_group("player"):
				_player = p
				break
			p = p.get_parent()

	if _player != null:
		if _player.has_signal("stats_changed") and not _player.stats_changed.is_connected(_apply_attack_speed_to_timer):
			_player.stats_changed.connect(_apply_attack_speed_to_timer)
		if _player.has_signal("weapons_changed") and not _player.weapons_changed.is_connected(_refresh_orbit_slot_from_siblings):
			_player.weapons_changed.connect(_refresh_orbit_slot_from_siblings)

func _ensure_melee_hitbox_nodes() -> void:
	_melee_area = get_node_or_null("MeleeHitboxArea") as Area2D
	if _melee_area == null:
		_melee_area = Area2D.new()
		_melee_area.name = "MeleeHitboxArea"
		_melee_area.monitoring = false
		_melee_area.monitorable = false
		add_child(_melee_area)

	_melee_shape_node = _melee_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _melee_shape_node == null:
		_melee_shape_node = CollisionShape2D.new()
		_melee_shape_node.name = "CollisionShape2D"
		_melee_shape_node.disabled = true
		_melee_area.add_child(_melee_shape_node)

func set_orbit_slot(slot_index: int, total_slots: int) -> void:
	_orbit_slot_index = maxi(0, slot_index)
	_orbit_total_slots = maxi(1, total_slots)
	_orbit_bob_phase = float(_orbit_slot_index) * 1.15

func _refresh_orbit_slot_from_siblings() -> void:
	var slot_node := get_parent()
	if slot_node == null:
		return

	var slots_root := slot_node.get_parent()
	if slots_root != null and slots_root.name == "WeaponSlots":
		var active_weapons: Array[Node] = []
		for s_child in slots_root.get_children():
			for w_child in s_child.get_children():
				if is_instance_valid(w_child) and not w_child.is_queued_for_deletion():
					if w_child.is_in_group("player_weapons") or w_child.has_method("setup_weapon"):
						active_weapons.append(w_child)
		var total := active_weapons.size()
		if total > 0:
			for i in range(total):
				if active_weapons[i] == self:
					set_orbit_slot(i, total)
					return

	var sibling_weapons: Array[Node] = []
	for child in slot_node.get_children():
		if is_instance_valid(child) and not child.is_queued_for_deletion():
			if child.is_in_group("player_weapons") or child.has_method("setup_weapon"):
				sibling_weapons.append(child)

	var sib_total := sibling_weapons.size()
	if sib_total > 0:
		for i in range(sib_total):
			if sibling_weapons[i] == self:
				set_orbit_slot(i, sib_total)
				break

func _get_orbit_slot_offset(slot_idx: int, total: int) -> Vector2:
	var clamped_total := clampi(total, 1, 6)
	if total <= 6 and ORBIT_SLOTS_BY_COUNT.has(clamped_total):
		var presets: Array = ORBIT_SLOTS_BY_COUNT[clamped_total]
		var base_pt: Vector2 = presets[slot_idx % presets.size()]
		return Vector2(base_pt.x, base_pt.y + orbit_vertical_offset)

	var angle := (TAU / float(maxi(1, total))) * float(slot_idx)
	return Vector2(cos(angle) * 46.0, sin(angle) * 32.0 + orbit_vertical_offset)

func setup_weapon(data: Dictionary) -> void:
	weapon_data = data.duplicate(true)
	_resolve_player()

	if sprite == null:
		sprite = get_node_or_null("Sprite2D") as Sprite2D
	if watergun != null:
		_base_watergun_scale_y = absf(watergun.scale.y)

	weapon_type = str(weapon_data.get("weapon_type", "ranged")).to_lower()
	base_damage = float(weapon_data.get("base_damage", 12.0))
	pierce_count = int(weapon_data.get("pierce_count", 0))
	throw_weapon_sprite = bool(weapon_data.get("throw_weapon_sprite", false))

	if weapon_data.has("melee_style"):
		melee_style = str(weapon_data["melee_style"]).to_lower()
	else:
		var role_txt := str(weapon_data.get("role_label", "")).to_lower()
		var id_txt := str(weapon_data.get("id", "")).to_lower()
		melee_style = "sweep" if ("heavy" in role_txt or "sweep" in role_txt or "hammer" in id_txt) else "thrust"

	if weapon_data.has("sprite_size"):
		custom_sprite_max_size = float(weapon_data["sprite_size"])
	if weapon_data.has("knockback_force"):
		knockback_force = float(weapon_data["knockback_force"])
	if weapon_data.has("melee_hit_radius"):
		melee_hit_radius = float(weapon_data["melee_hit_radius"])
	if weapon_data.has("melee_width"):
		melee_width = float(weapon_data["melee_width"])
	if weapon_data.has("melee_thrust_multiplier"):
		melee_thrust_multiplier = float(weapon_data["melee_thrust_multiplier"])

	if weapon_data.has("attack_range"):
		attack_range = float(weapon_data["attack_range"])
	elif weapon_type == "melee":
		attack_range = 275.0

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

	_refresh_orbit_slot_from_siblings()
	position = _get_orbit_slot_offset(_orbit_slot_index, _orbit_total_slots)

	var aim_node: Node2D = sprite if (_use_custom_sprite and sprite != null) else watergun
	if aim_node != null:
		aim_node.rotation = 0.0
		_apply_flip_for_angle(aim_node, 0.0)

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
	_resolve_player()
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
		base_r = maxf(base_r, melee_hit_radius + 55.0)
	return maxf(60.0, base_r + _get_stat("range", 0.0))

func _get_final_damage() -> Dictionary:
	var dmg_pct: float = _get_stat("damage", 0.0)
	var specific_bonus: float = 0.0

	if weapon_type == "melee":
		specific_bonus = _get_stat("melee_damage", 0.0)
	else:
		specific_bonus = _get_stat("ranged_damage", 0.0)

	var total_dmg: float = (base_damage + specific_bonus) * maxf(0.1, 1.0 + (dmg_pct / 100.0))
	var crit_chance: float = clampf(_get_stat("crit_chance", 0.0), 0.0, 100.0)
	var is_crit: bool = false
	if crit_chance > 0.0 and randf() * 100.0 < crit_chance:
		total_dmg *= 1.5
		is_crit = true

	return {
		"damage": maxf(1.0, total_dmg),
		"is_crit": is_crit
	}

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

func _physics_process(delta: float) -> void:
	_refresh_orbit_slot_from_siblings()
	_orbit_bob_phase += delta * 3.2

	var target_anchor := _get_orbit_slot_offset(_orbit_slot_index, _orbit_total_slots)
	var bob_vec := Vector2(0.0, sin(_orbit_bob_phase) * 2.0)
	position = position.lerp(target_anchor + bob_vec, minf(1.0, delta * 14.0))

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
		_orient_idle_for_slot(target_anchor)

func _orient_idle_for_slot(_slot_offset: Vector2) -> void:
	var aim_node: Node2D = sprite if (_use_custom_sprite and sprite != null) else watergun
	if aim_node == null:
		return
	aim_node.rotation = lerp_angle(aim_node.rotation, 0.0, 0.2)
	_apply_flip_for_angle(aim_node, aim_node.rotation)

func _on_timer_timeout() -> void:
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
	var dmg_info := _get_final_damage()
	var dmg: float = float(dmg_info["damage"])
	var is_crit: bool = bool(dmg_info["is_crit"])

	if "damage" in proj:
		proj.damage = dmg
	elif proj.has_method("set_damage"):
		proj.set_damage(dmg)
	if "is_crit" in proj:
		proj.is_crit = is_crit
	if "owner_player" in proj:
		proj.owner_player = _player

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

	if "speed" in proj and "lifetime" in proj:
		var spd: float = maxf(100.0, float(proj.speed))
		proj.lifetime = clampf((_get_effective_range() * 1.15) / spd, 0.35, 3.5)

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

func _resolve_enemy_from_collider(collider: Object) -> Node2D:
	if collider == null or collider == self or collider == _player:
		return null
	var curr: Node = collider as Node
	for _depth in range(3):
		if curr == null or curr == _player:
			break
		if curr is Node2D and (curr.is_in_group("enemies") or curr.has_method("take_damage") or ("hp" in curr)):
			return curr as Node2D
		curr = curr.get_parent()
	return null

func _query_directional_melee_enemies(slot_origin: Vector2, dir: Vector2, reach: float, is_sweep: bool) -> Array[Node2D]:
	var hit_map: Dictionary = {}
	var result: Array[Node2D] = []
	var base_angle := dir.angle()

	var capsule := CapsuleShape2D.new()
	var shape_transform: Transform2D

	if is_sweep:
		var arc_span := reach * 1.35
		capsule.radius = maxf(38.0, reach * 0.45)
		capsule.height = maxf(capsule.radius * 2.0 + 10.0, arc_span)
		var center_pos := slot_origin + dir * (reach * 0.54)
		shape_transform = Transform2D(base_angle, center_pos)
	else:
		capsule.radius = maxf(18.0, melee_width * 0.5)
		capsule.height = maxf(capsule.radius * 2.0 + 10.0, reach)
		var center_pos := slot_origin + dir * (reach * 0.52)
		shape_transform = Transform2D(base_angle + PI * 0.5, center_pos)

	if _melee_area != null and _melee_shape_node != null:
		_melee_shape_node.shape = capsule
		_melee_area.global_transform = shape_transform
		_melee_shape_node.disabled = false

	var space_state := get_world_2d().direct_space_state
	if space_state != null:
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = capsule
		query.transform = shape_transform
		query.collide_with_bodies = true
		query.collide_with_areas = true

		var raw_hits := space_state.intersect_shape(query, 64)
		for h in raw_hits:
			var enemy := _resolve_enemy_from_collider(h.get("collider", null))
			if enemy != null and is_instance_valid(enemy):
				var eid := enemy.get_instance_id()
				if not hit_map.has(eid):
					if is_sweep:
						var ang_diff := absf(angle_difference(base_angle, slot_origin.direction_to(enemy.global_position).angle()))
						if ang_diff > deg_to_rad(88.0):
							continue
					hit_map[eid] = true
					result.append(enemy)

	var max_cone_deg := 80.0 if is_sweep else 24.0
	var max_cone_rad := deg_to_rad(max_cone_deg)
	for enemy in _get_candidate_enemies():
		if not is_instance_valid(enemy):
			continue
		var eid := enemy.get_instance_id()
		if hit_map.has(eid):
			continue
		var to_enemy := enemy.global_position - slot_origin
		var d := to_enemy.length()
		if d <= reach:
			var ang_diff := absf(angle_difference(base_angle, to_enemy.angle())) if d > 1.0 else 0.0
			if ang_diff <= max_cone_rad:
				hit_map[eid] = true
				result.append(enemy)

	return result

func _perform_melee_swing(target: Node2D) -> void:
	var aim_node: Node2D = sprite if (_use_custom_sprite and sprite != null) else watergun
	var slot_origin := global_position
	var dir: Vector2 = slot_origin.direction_to(target.global_position)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT

	var dist_to_target: float = slot_origin.distance_to(target.global_position)
	var base_angle: float = dir.angle()
	var range_bonus: float = _get_stat("range", 0.0)
	var is_sweep: bool = (melee_style == "sweep")

	var reach: float = (maxf(melee_hit_radius, dist_to_target + 55.0) + (range_bonus * 0.7)) * melee_thrust_multiplier
	var dmg_info := _get_final_damage()
	var final_dmg: float = float(dmg_info["damage"])
	var is_crit: bool = bool(dmg_info["is_crit"])

	var hit_enemies := _query_directional_melee_enemies(slot_origin, dir, reach, is_sweep)
	for enemy in hit_enemies:
		_damage_enemy(enemy, final_dmg, is_crit)

	if aim_node == null:
		_disable_melee_debug_area()
		return

	_is_swinging = true
	var start_pos: Vector2 = Vector2.ZERO
	var thrust_dist: float = (clampf(dist_to_target * 1.05, 165.0, 285.0) + (range_bonus * 0.55)) * melee_thrust_multiplier

	if is_sweep:
		var thrust_pos: Vector2 = start_pos + dir * (thrust_dist * 0.82)
		var swing_start: float = base_angle - 1.55
		var swing_end: float = base_angle + 1.45

		aim_node.rotation = swing_start
		_apply_flip_for_angle(aim_node, swing_start)

		var sweep_tw := create_tween().set_parallel(true)
		sweep_tw.tween_property(aim_node, "position", thrust_pos, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		sweep_tw.tween_property(aim_node, "rotation", swing_end, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

		sweep_tw.finished.connect(func():
			_disable_melee_debug_area()
			var return_tw := create_tween()
			return_tw.tween_property(aim_node, "position", start_pos, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			return_tw.finished.connect(func():
				aim_node.position = start_pos
				_is_swinging = false
				_post_swing_retarget(aim_node, base_angle)
			)
		)
	else:
		var windup_pos: Vector2 = start_pos - dir * 16.0
		var thrust_pos: Vector2 = start_pos + dir * thrust_dist

		aim_node.rotation = base_angle
		_apply_flip_for_angle(aim_node, base_angle)

		var thrust_tw := create_tween()
		thrust_tw.tween_property(aim_node, "position", windup_pos, 0.035).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		thrust_tw.tween_property(aim_node, "position", thrust_pos, 0.095).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

		thrust_tw.finished.connect(func():
			_disable_melee_debug_area()
			var return_tw := create_tween()
			return_tw.tween_property(aim_node, "position", start_pos, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			return_tw.finished.connect(func():
				aim_node.position = start_pos
				_is_swinging = false
				_post_swing_retarget(aim_node, base_angle)
			)
		)

func _disable_melee_debug_area() -> void:
	if _melee_shape_node != null and is_instance_valid(_melee_shape_node):
		_melee_shape_node.set_deferred("disabled", true)

func _post_swing_retarget(aim_node: Node2D, fallback_angle: float) -> void:
	var next_target := _get_closest_enemy()
	if next_target != null:
		aim_at_point(next_target.global_position)
	else:
		_apply_flip_for_angle(aim_node, fallback_angle)

func _damage_enemy(enemy: Node2D, dmg: float, is_crit: bool = false) -> void:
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
		var arg_count := enemy.get_method_argument_count("take_damage")
		if arg_count >= 3:
			enemy.take_damage(dmg, kb_vec, is_crit)
		elif arg_count >= 2:
			enemy.take_damage(dmg, kb_vec)
		else:
			enemy.take_damage(dmg)
	elif enemy.has_method("apply_damage"):
		enemy.apply_damage(dmg)
	elif "hp" in enemy:
		enemy.hp -= dmg
		if enemy.hp <= 0.0 and enemy.has_method("die"):
			enemy.die()

	if _player != null and is_instance_valid(_player):
		if _player.has_method("on_enemy_hit"):
			_player.on_enemy_hit()
		if _player.has_method("shake_camera"):
			if is_crit:
				_player.shake_camera(2.8, 0.08)
			elif weapon_type == "melee" and melee_style == "sweep":
				_player.shake_camera(3.2, 0.09)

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
