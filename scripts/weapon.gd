extends Node2D

@export var projectile_scene: PackedScene
@export var attack_range: float = 400.0
@export var fire_interval: float = 0.35

@onready var sprite: Sprite2D = $Sprite2D
@onready var watergun: Node2D = $Watergun
@onready var muzzle: Marker2D = $Watergun/Muzzle
@onready var timer: Timer = $Timer

@onready var _base_watergun_scale_y: float = absf(watergun.scale.y)

func _ready() -> void:
	timer.timeout.connect(_shoot)
	timer.wait_time = fire_interval
	timer.start()
	
func set_fire_interval(new_interval: float) -> void:
	fire_interval = maxf(0.05, new_interval)
	if timer != null:
		timer.wait_time = fire_interval

func _physics_process(_delta: float) -> void:
	var closest_enemy := _get_closest_enemy()
	if closest_enemy != null:
		aim_at_point(closest_enemy.global_position)

func _get_closest_enemy() -> Node2D:
	var enemies := get_tree().get_nodes_in_group("enemies")
	var closest: Node2D = null
	var min_dist := attack_range

	for enemy in enemies:
		var dist := global_position.distance_to(enemy.global_position)
		if dist < min_dist:
			min_dist = dist
			closest = enemy

	return closest

func _shoot() -> void:
	var closest_enemy := _get_closest_enemy()
	if closest_enemy != null and projectile_scene != null:
		aim_at_point(closest_enemy.global_position)
		var proj := projectile_scene.instantiate()
		get_tree().current_scene.add_child(proj)
		proj.global_transform = muzzle.global_transform

func aim_at_point(target_global_pos: Vector2) -> void:
	var angle := watergun.global_position.direction_to(target_global_pos).angle()
	watergun.rotation = angle

	var facing_left := cos(angle) < 0.0
	watergun.scale.y = -_base_watergun_scale_y if facing_left else _base_watergun_scale_y
