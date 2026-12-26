extends Node2D

@export var max_hp: float = 28.0
@export var move_speed: float = 115.0
@export var contact_damage: float = 6.0
@export var contact_radius: float = 56.0
@export var damage_cooldown: float = 0.75
@export var knockback_friction: float = 900.0
@export var enemy_scale: float = 1.45

@export_group("Wave Scaling")
@export var hp_growth_per_wave: float = 0.22
@export var damage_growth_per_wave: float = 0.12
@export var speed_growth_per_wave: float = 0.08
@export var max_speed_multiplier: float = 2.35

@export_group("Horde Separation & Juice")
@export var separation_radius: float = 44.0
@export var separation_force: float = 175.0
@export var hit_squash_enabled: bool = true

@export_group("Drops")
@export var coin_scene: PackedScene = preload("res://scenes/coin.tscn")
@export_range(0.0, 1.0) var coin_drop_chance: float = 0.72
@export var min_coins: int = 1
@export var max_coins: int = 3
@export var xp_scene: PackedScene = preload("res://scenes/xp_crumb.tscn")
@export_range(0.0, 1.0) var xp_drop_chance: float = 0.80
@export var min_xp_drops: int = 1
@export var max_xp_drops: int = 2
@export var blood_scene: PackedScene = null

var hp: float = 30.0
var knockback_velocity: Vector2 = Vector2.ZERO
var _player: Node2D = null
var _contact_timer: float = 0.0
var _is_dead: bool = false
var _sprite: Node2D = null
var _base_sprite_scale: Vector2 = Vector2.ONE
var _hit_scale_tween: Tween = null

static var _cached_blood_scene: PackedScene = null
static var _searched_blood_scene: bool = false

func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	_contact_timer = 0.35
	if scale.is_equal_approx(Vector2.ONE) and not is_equal_approx(enemy_scale, 1.0):
		scale = Vector2(enemy_scale, enemy_scale)

	var self_node: Node = self
	if self_node is CharacterBody2D:
		(self_node as CharacterBody2D).motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	_sprite = _find_visual_node(self)
	if _sprite != null:
		_base_sprite_scale = _sprite.scale

	_resolve_blood_scene()
	_resolve_player()
	_apply_spawn_grace()

func _apply_spawn_grace() -> void:
	modulate.a = 0.35
	var fade_tw := create_tween()
	fade_tw.tween_property(self, "modulate:a", 1.0, 0.28)

	var self_node: Node = self
	if self_node is PhysicsBody2D and _player is PhysicsBody2D:
		var enemy_body := self_node as PhysicsBody2D
		var player_body := _player as PhysicsBody2D
		enemy_body.add_collision_exception_with(player_body)
		var grace_tw := create_tween()
		grace_tw.tween_interval(0.32)
		grace_tw.tween_callback(_restore_player_collision)
		
func _restore_player_collision() -> void:
	var self_node: Node = self
	if self_node is PhysicsBody2D and _player != null and is_instance_valid(_player) and _player is PhysicsBody2D:
		(self_node as PhysicsBody2D).remove_collision_exception_with(_player as PhysicsBody2D)

func apply_wave_scaling(wave: int) -> void:
	var w := maxi(1, wave)
	max_hp = round(max_hp * (1.0 + float(w - 1) * hp_growth_per_wave))
	hp = max_hp
	contact_damage = round(contact_damage * (1.0 + float(w - 1) * damage_growth_per_wave))
	var wave_speed_mult := minf(max_speed_multiplier, 1.0 + float(w - 1) * speed_growth_per_wave)
	var individual_variance := randf_range(0.93, 1.07)
	move_speed = move_speed * wave_speed_mult * individual_variance

func _resolve_blood_scene() -> void:
	if blood_scene != null:
		return
	if _searched_blood_scene:
		blood_scene = _cached_blood_scene
		return

	_searched_blood_scene = true
	var dir := DirAccess.open("res://scenes")
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir():
			var lower := fname.to_lower()
			if lower.ends_with(".tscn") and ("blood" in lower or "splat" in lower or "death" in lower):
				var loaded := load("res://scenes/" + fname)
				if loaded is PackedScene:
					_cached_blood_scene = loaded
					blood_scene = loaded
					break
		fname = dir.get_next()
	dir.list_dir_end()

func _find_visual_node(root: Node) -> Node2D:
	for child in root.get_children():
		if child is Sprite2D or child is AnimatedSprite2D:
			return child as Node2D
		var nested := _find_visual_node(child)
		if nested != null:
			return nested
	return null

func _resolve_player() -> void:
	if _player != null and is_instance_valid(_player):
		return
	if get_tree() != null:
		_player = get_tree().get_first_node_in_group("player") as Node2D

func _compute_separation_velocity() -> Vector2:
	if separation_radius <= 1.0 or separation_force <= 0.0 or get_tree() == null:
		return Vector2.ZERO

	var push := Vector2.ZERO
	var rad_sq := separation_radius * separation_radius
	var neighbors_checked := 0

	for other in get_tree().get_nodes_in_group("enemies"):
		if other == self or not is_instance_valid(other) or not (other is Node2D):
			continue
		var diff := global_position - (other as Node2D).global_position
		var dist_sq := diff.length_squared()
		if dist_sq < rad_sq:
			var dist := sqrt(dist_sq)
			var away := (diff / dist) if dist > 0.05 else Vector2.from_angle(randf() * TAU)
			var strength := 1.0 - (dist / separation_radius)
			push += away * (strength * separation_force)
			neighbors_checked += 1
			if neighbors_checked >= 10:
				break

	return push

func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_resolve_player()
	if _contact_timer > 0.0:
		_contact_timer -= delta

	var chase_vel := Vector2.ZERO
	if _player != null and is_instance_valid(_player):
		var to_player := _player.global_position - global_position
		var dist := to_player.length()
		if dist > 4.0:
			var dir := to_player / dist
			chase_vel = dir * move_speed
			_update_facing(dir.x)

	var sep_vel := _compute_separation_velocity()
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
	var total_vel := chase_vel + sep_vel + knockback_velocity

	var hit_player_physically := false
	var self_node: Node = self
	if self_node is CharacterBody2D:
		var body := self_node as CharacterBody2D
		body.velocity = total_vel
		body.move_and_slide()
		hit_player_physically = _check_slide_player_collision(body)
	else:
		global_position += total_vel * delta

	if _player != null and is_instance_valid(_player) and _contact_timer <= 0.0:
		var current_dist := global_position.distance_to(_player.global_position)
		var effective_radius := contact_radius * maxf(1.0, absf(scale.x))
		if hit_player_physically or current_dist <= effective_radius or _check_area_player_overlap():
			_deal_contact_damage()

func _check_slide_player_collision(body: CharacterBody2D) -> bool:
	for i in range(body.get_slide_collision_count()):
		var col := body.get_slide_collision(i)
		if col == null:
			continue
		var collider := col.get_collider()
		if collider != null and (collider == _player or (collider is Node and (collider as Node).is_in_group("player"))):
			return true
	return false

func _check_area_player_overlap() -> bool:
	for child in get_children():
		if child is Area2D:
			var area := child as Area2D
			for body in area.get_overlapping_bodies():
				if body == _player or body.is_in_group("player"):
					return true
			for other_area in area.get_overlapping_areas():
				if other_area == _player or other_area.is_in_group("player"):
					return true
				var p := other_area.get_parent()
				if p != null and (p == _player or p.is_in_group("player")):
					return true
	return false

func _update_facing(dir_x: float) -> void:
	if _sprite == null or absf(dir_x) < 0.05:
		return
	if _sprite is Sprite2D:
		(_sprite as Sprite2D).flip_h = dir_x < 0.0
	elif _sprite is AnimatedSprite2D:
		(_sprite as AnimatedSprite2D).flip_h = dir_x < 0.0

func _deal_contact_damage() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_contact_timer = damage_cooldown

	if _player.has_method("take_damage"):
		_player.take_damage(contact_damage)
	elif _player.has_method("hurt"):
		_player.hurt(contact_damage)
	elif _player.has_method("apply_damage"):
		_player.apply_damage(contact_damage)
	elif "current_hp" in _player:
		_player.current_hp = maxf(0.0, float(_player.current_hp) - contact_damage)
	elif "hp" in _player:
		_player.hp = maxf(0.0, float(_player.hp) - contact_damage)
	else:
		push_warning("EnemyChaser: Player nu are metoda take_damage() sau proprietatea hp/current_hp!")

func take_damage(amount: float, knockback_dir: Vector2 = Vector2.ZERO, is_crit: bool = false) -> void:
	if _is_dead:
		return

	_spawn_damage_popup(amount, is_crit)

	hp -= amount
	if knockback_dir != Vector2.ZERO:
		knockback_velocity = knockback_dir

	_flash_hit()

	if hp <= 0.0:
		die()

func _spawn_damage_popup(amount: float, is_crit: bool) -> void:
	if get_tree() == null or get_tree().current_scene == null:
		return
	if not is_crit and get_tree().get_nodes_in_group("damage_popups").size() >= 35:
		return

	var lbl := Label.new()
	lbl.add_to_group("damage_popups")
	lbl.text = str(int(round(amount)))
	lbl.z_index = 100
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var settings := LabelSettings.new()
	settings.outline_size = 4
	settings.outline_color = Color(0.06, 0.06, 0.08, 1.0)
	if is_crit:
		settings.font_size = 24
		settings.font_color = Color(1.0, 0.56, 0.14, 1.0)
	else:
		settings.font_size = 18
		settings.font_color = Color(0.97, 0.97, 0.99, 1.0)

	lbl.label_settings = settings
	get_tree().current_scene.add_child(lbl)

	var jitter := Vector2(randf_range(-14.0, 14.0), randf_range(-26.0, -14.0))
	lbl.global_position = global_position + jitter
	lbl.pivot_offset = Vector2(20.0, 12.0)

	var start_scale := Vector2(1.45, 1.45) if is_crit else Vector2(1.15, 1.15)
	var end_scale := Vector2(1.12, 1.12) if is_crit else Vector2(0.95, 0.95)
	lbl.scale = start_scale

	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y - 34.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", end_scale, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.25).set_delay(0.32)
	tw.chain().tween_callback(lbl.queue_free)

func _flash_hit() -> void:
	if _sprite == null:
		return
	_sprite.modulate = Color(1.0, 0.25, 0.25, 1.0)
	var tw := create_tween()
	tw.tween_property(_sprite, "modulate", Color.WHITE, 0.12)

	if hit_squash_enabled:
		if _hit_scale_tween != null and _hit_scale_tween.is_valid():
			_hit_scale_tween.kill()
		_sprite.scale = Vector2(_base_sprite_scale.x * 1.24, _base_sprite_scale.y * 0.78)
		_hit_scale_tween = create_tween()
		_hit_scale_tween.tween_property(_sprite, "scale", _base_sprite_scale, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func die_without_loot() -> void:
	if _is_dead:
		return
	_is_dead = true
	remove_from_group("enemies")
	queue_free()

func die() -> void:
	if _is_dead:
		return
	_is_dead = true
	remove_from_group("enemies")
	_trigger_death_particles()
	_spawn_drops()
	queue_free()

func _trigger_death_particles() -> void:
	var particles := get_node_or_null("DeathParticles") as CPUParticles2D
	if particles == null:
		return

	var parent_node := get_parent() if get_parent() != null else get_tree().current_scene
	if parent_node == null:
		return

	var saved_pos := particles.global_position
	var saved_scale := particles.global_scale
	remove_child(particles)
	parent_node.add_child(particles)
	particles.global_position = saved_pos
	particles.global_scale = saved_scale
	particles.restart()
	particles.emitting = true
	particles.finished.connect(particles.queue_free)

func _spawn_drops() -> void:
	var parent_node := get_parent() if get_parent() != null else get_tree().current_scene
	if parent_node == null:
		return

	var coin_count := _roll_drop_count(coin_drop_chance, min_coins, max_coins)
	for _i in range(coin_count):
		_spawn_single_pickup(coin_scene, parent_node)

	var xp_count := _roll_drop_count(xp_drop_chance, min_xp_drops, max_xp_drops)
	for _i in range(xp_count):
		_spawn_single_pickup(xp_scene, parent_node)

func _roll_drop_count(chance: float, min_count: int, max_count: int) -> int:
	if randf() > chance or max_count <= 0:
		return 0
	var low := maxi(1, min_count)
	var high := maxi(low, max_count)
	if low == high:
		return low
	var t := pow(randf(), 1.8)
	return clampi(low + int(floor(t * float(high - low + 1))), low, high)

func _spawn_single_pickup(scene: PackedScene, parent_node: Node) -> void:
	if scene == null or parent_node == null:
		return
	var pickup := scene.instantiate()
	if pickup is Node2D:
		var angle := randf() * TAU
		var radius := randf_range(6.0, 22.0)
		var spawn_pos := global_position + Vector2.from_angle(angle) * radius
		(pickup as Node2D).position = (parent_node as Node2D).to_local(spawn_pos) if parent_node is Node2D else spawn_pos
	parent_node.add_child.call_deferred(pickup)
