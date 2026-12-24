extends Node2D

@export var max_hp: float = 30.0
@export var move_speed: float = 115.0
@export var contact_damage: float = 10.0
@export var contact_radius: float = 46.0
@export var damage_cooldown: float = 0.75
@export var knockback_friction: float = 900.0
@export var enemy_scale: float = 1.45
@export var coin_scene: PackedScene = preload("res://scenes/coin.tscn")
@export var xp_scene: PackedScene = preload("res://scenes/xp_crumb.tscn")
@export var blood_scene: PackedScene = null

var hp: float = 30.0
var knockback_velocity: Vector2 = Vector2.ZERO
var _player: Node2D = null
var _contact_timer: float = 0.0
var _is_dead: bool = false
var _sprite: Node2D = null

static var _cached_blood_scene: PackedScene = null
static var _searched_blood_scene: bool = false

func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	if scale.is_equal_approx(Vector2.ONE) and not is_equal_approx(enemy_scale, 1.0):
		scale = Vector2(enemy_scale, enemy_scale)
	_sprite = _find_visual_node(self)
	_resolve_blood_scene()
	_resolve_player()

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

		if dist <= contact_radius and _contact_timer <= 0.0:
			_deal_contact_damage()

	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
	var total_vel := chase_vel + knockback_velocity

	var self_node: Node = self
	if self_node is CharacterBody2D:
		var body := self_node as CharacterBody2D
		body.velocity = total_vel
		body.move_and_slide()
	else:
		global_position += total_vel * delta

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
	elif "hp" in _player:
		_player.hp = maxf(0.0, float(_player.hp) - contact_damage)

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

	var lbl := Label.new()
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

	if coin_scene != null:
		var coin := coin_scene.instantiate()
		parent_node.add_child(coin)
		if coin is Node2D:
			(coin as Node2D).global_position = global_position + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))

	if xp_scene != null:
		var xp := xp_scene.instantiate()
		parent_node.add_child(xp)
		if xp is Node2D:
			(xp as Node2D).global_position = global_position + Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
