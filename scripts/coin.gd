extends Area2D

@export var coin_value: int = 1
@export var pickup_magnet_radius: float = 90.0
@export var move_speed: float = 260.0

var player: Node2D = null

func _ready() -> void:
	player = get_tree().get_first_node_in_group("player") as Node2D
	body_entered.connect(_on_body_entered)
	add_to_group("pickups")

func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D
		return

	var dist := global_position.distance_to(player.global_position)
	if dist <= pickup_magnet_radius:
		var dir := (player.global_position - global_position).normalized()
		global_position += dir * move_speed * delta

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		if body.has_method("gain_coins"):
			body.gain_coins(coin_value)
		elif "coins" in body:
			body.coins += coin_value
		queue_free()
