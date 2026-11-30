extends CharacterBody2D

@export var speed: float = 180.0
@export var max_hp: float = 30.0
@export var contact_damage: float = 10.0
@export var xp_crumb_scene: PackedScene
@export var coin_scene: PackedScene
@export_range(0.0, 1.0, 0.05) var xp_drop_chance: float = 0.80
@export var xp_min_count: int = 1
@export var xp_max_count: int = 3
@export_range(0.0, 1.0, 0.05) var coin_drop_chance: float = 0.35
@export var coin_min_count: int = 1
@export var coin_max_count: int = 2
@export var drop_min_radius: float = 14.0
@export var drop_max_radius: float = 34.0
@onready var death_particles: CPUParticles2D = $DeathParticles

var current_hp: float
var player: Node2D = null
var wobble_time: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO

@onready var visuals: Node2D = $Visuals

func _ready() -> void:
	current_hp = max_hp
	add_to_group("enemies") 
	player = get_tree().get_first_node_in_group("player")

func _physics_process(delta: float) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
	var direction := global_position.direction_to(player.global_position)
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, delta * 800.0)
	velocity = (direction * speed) + knockback_velocity
	move_and_slide()
	
	for i in range(get_slide_collision_count()):
		var collision = get_slide_collision(i)
		var collider = collision.get_collider()
		if collider and collider.is_in_group("player") and collider.has_method("take_damage"):
			collider.take_damage(contact_damage)
	if direction.x != 0:
		visuals.scale.x = sign(direction.x) * 0.870
	wobble_time += delta * 20.0
	visuals.scale.y = 0.870 - (abs(cos(wobble_time)) * 0.04)
	visuals.position.y = -abs(sin(wobble_time)) * 4.00

var _hit_tween: Tween

func _flash_red() -> void:
	if visuals == null:
		return
	if _hit_tween and _hit_tween.is_valid():
		_hit_tween.kill()
	visuals.modulate = Color(1.8, 0.249, 0.249, 1.0)
	_hit_tween = create_tween()
	_hit_tween.tween_property(visuals, "modulate", Color.WHITE, 0.12)

func take_damage(amount: float, knockback_dir: Vector2 = Vector2.ZERO) -> void:
	current_hp -= amount
	knockback_velocity = knockback_dir * 350.0
	_flash_red()
	if current_hp <= 0:
		if _hit_tween and _hit_tween.is_valid():
			_hit_tween.kill()
		_spawn_death_particles()
		_spawn_drops()
		queue_free()

func _spawn_death_particles() -> void:
	if death_particles == null:
		return
	var parent := get_tree().current_scene
	var pos := death_particles.global_position
	if parent != null:
		death_particles.reparent(parent)
	death_particles.global_position = pos
	death_particles.one_shot = true
	death_particles.emitting = true
	if not death_particles.finished.is_connected(death_particles.queue_free):
		death_particles.finished.connect(death_particles.queue_free)

func _spawn_drops() -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var spawned_items: Array[Node2D] = []
	if xp_crumb_scene != null and randf() <= xp_drop_chance:
		var xp_count := randi_range(xp_min_count, xp_max_count)
		for i in range(xp_count):
			var item := _spawn_single_drop(xp_crumb_scene, parent, spawned_items)
			if item != null:
				spawned_items.append(item)
	if coin_scene != null and randf() <= coin_drop_chance:
		var coin_count := randi_range(coin_min_count, coin_max_count)
		for i in range(coin_count):
			var item := _spawn_single_drop(coin_scene, parent, spawned_items)
			if item != null:
				spawned_items.append(item)

func _spawn_single_drop(scene: PackedScene, parent: Node, existing_items: Array[Node2D]) -> Node2D:
	var item := scene.instantiate() as Node2D
	if item == null:
		return null
	var best_pos := global_position
	var best_min_dist := -1.0
	for attempt in range(8):
		var angle := randf_range(0.0, TAU)
		var radius := randf_range(drop_min_radius, drop_max_radius)
		var candidate := global_position + Vector2(cos(angle), sin(angle)) * radius
		var min_dist := INF
		for other in existing_items:
			if is_instance_valid(other):
				min_dist = min(min_dist, candidate.distance_to(other.global_position))
		if existing_items.is_empty():
			best_pos = candidate
			break
		if min_dist > best_min_dist:
			best_min_dist = min_dist
			best_pos = candidate
	item.global_position = best_pos
	parent.call_deferred("add_child", item)
	return item
