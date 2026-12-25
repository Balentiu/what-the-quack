extends Area2D

@export var speed: float = 650.0
@export var damage: float = 12.0
@export var knockback_force: float = 180.0
@export var lifetime: float = 2.5
@export var pierce_count: int = 0

var direction: Vector2 = Vector2.RIGHT
var is_crit: bool = false
var owner_player: Node = null
var _hit_enemy_ids: Dictionary = {}

func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not area_entered.is_connected(_on_area_entered):
		area_entered.connect(_on_area_entered)

	get_tree().create_timer(lifetime).timeout.connect(queue_free)

func _physics_process(delta: float) -> void:
	position += direction.normalized() * speed * delta

func _on_body_entered(body: Node) -> void:
	_try_hit_target(body)

func _on_area_entered(area: Area2D) -> void:
	_try_hit_target(area)

func _resolve_enemy(node: Node) -> Node2D:
	var curr: Node = node
	for _i in range(3):
		if curr == null or curr.is_in_group("player"):
			return null
		if curr is Node2D and (curr.is_in_group("enemies") or curr.has_method("take_damage") or ("hp" in curr)):
			return curr as Node2D
		curr = curr.get_parent()
	return null

func _try_hit_target(raw_target: Node) -> void:
	var enemy := _resolve_enemy(raw_target)
	if enemy == null or not is_instance_valid(enemy):
		return

	var eid := enemy.get_instance_id()
	if _hit_enemy_ids.has(eid):
		return
	_hit_enemy_ids[eid] = true

	var kb_vec := direction.normalized() * knockback_force
	if enemy.has_method("take_damage"):
		var arg_count := enemy.get_method_argument_count("take_damage")
		if arg_count >= 3:
			enemy.take_damage(damage, kb_vec, is_crit)
		elif arg_count >= 2:
			enemy.take_damage(damage, kb_vec)
		else:
			enemy.take_damage(damage)
	elif "hp" in enemy:
		enemy.hp -= damage

	if owner_player != null and is_instance_valid(owner_player) and owner_player.has_method("on_enemy_hit"):
		owner_player.on_enemy_hit()

	if pierce_count > 0:
		pierce_count -= 1
	else:
		queue_free()
