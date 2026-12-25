extends CanvasLayer

signal wave_finished(wave_number: int)
signal ready_for_shop(wave_number: int)

@export var wave_duration: float = 30.0
@export var pickup_magnet_speed: float = 1100.0
@export var upgrade_screen_path: NodePath
@export var starter_weapon_select_path: NodePath

@onready var hp_bar: ProgressBar = $HUDRoot/TopLeftBox/HPBar
@onready var hp_label: Label = $HUDRoot/TopLeftBox/HPLabel
@onready var xp_bar: ProgressBar = $HUDRoot/TopLeftBox/XPBar
@onready var level_label: Label = $HUDRoot/TopLeftBox/LevelLabel
@onready var wave_label: Label = $HUDRoot/TopRightBox/WaveLabel
@onready var coins_label: Label = $HUDRoot/TopRightBox/HBoxContainer/CoinsLabel

var _player: Node = null
var _upgrade_screen: Node = null
var _starter_select: Node = null
var current_wave: int = 1
var wave_time_left: float = 20.0
var is_wave_active: bool = false
var _is_cleaning_wave: bool = false
var _waiting_for_starter_weapon: bool = false
var _active_pickups: Array[Node] = []

func _ready() -> void:
	add_to_group("hud")
	process_mode = Node.PROCESS_MODE_ALWAYS
	wave_time_left = _get_wave_duration(current_wave)
	is_wave_active = false
	_try_bind_player()
	_try_bind_upgrade_screen()
	_try_bind_starter_select()
	_update_wave_label()
	call_deferred("_begin_initial_flow")

func _get_wave_duration(wave: int) -> float:
	if wave == 1:
		return 20.0
	elif wave == 2:
		return 25.0
	return minf(45.0, wave_duration + float(maxi(0, wave - 3)) * 2.5)

func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_try_bind_player()
	if _upgrade_screen == null or not is_instance_valid(_upgrade_screen):
		_try_bind_upgrade_screen()
	if _starter_select == null or not is_instance_valid(_starter_select):
		_try_bind_starter_select()

	if _is_cleaning_wave:
		_process_pickup_magnet(delta)
		return

	if get_tree().paused or not is_wave_active or _waiting_for_starter_weapon:
		return

	wave_time_left -= delta
	if wave_time_left <= 0.0:
		wave_time_left = 0.0
		_update_wave_label()
		_end_current_wave()
		return

	_update_wave_label()

func _try_bind_player() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not is_instance_valid(player):
		return

	_player = player

	if player.has_signal("hp_changed") and not player.hp_changed.is_connected(_on_player_hp_changed):
		player.hp_changed.connect(_on_player_hp_changed)
	if player.has_signal("xp_changed") and not player.xp_changed.is_connected(_on_player_xp_changed):
		player.xp_changed.connect(_on_player_xp_changed)
	if player.has_signal("coins_changed") and not player.coins_changed.is_connected(_on_player_coins_changed):
		player.coins_changed.connect(_on_player_coins_changed)

	if "current_hp" in player and "max_hp" in player:
		_on_player_hp_changed(player.current_hp, player.max_hp)
	if "current_xp" in player and "xp_to_next_level" in player and "level" in player:
		_on_player_xp_changed(player.current_xp, player.xp_to_next_level, player.level)
	if "coins" in player:
		_on_player_coins_changed(player.coins)

func _try_bind_upgrade_screen() -> void:
	var screen: Node = null
	if upgrade_screen_path != NodePath():
		screen = get_node_or_null(upgrade_screen_path)
	if screen == null:
		screen = get_tree().get_first_node_in_group("upgrade_screen")

	if screen == null or not is_instance_valid(screen):
		return

	_upgrade_screen = screen
	if screen.has_signal("upgrades_completed") and not screen.upgrades_completed.is_connected(_on_upgrades_completed):
		screen.upgrades_completed.connect(_on_upgrades_completed)

func _try_bind_starter_select() -> void:
	var selector: Node = null
	if starter_weapon_select_path != NodePath():
		selector = get_node_or_null(starter_weapon_select_path)
	if selector == null:
		selector = get_tree().get_first_node_in_group("starter_weapon_select")
	if selector == null and get_tree().current_scene != null:
		selector = get_tree().current_scene.find_child("StarterWeaponSelect", true, false)

	if selector == null or not is_instance_valid(selector):
		return

	_starter_select = selector
	if selector.has_signal("starter_weapon_chosen") and not selector.starter_weapon_chosen.is_connected(_on_starter_weapon_chosen):
		selector.starter_weapon_chosen.connect(_on_starter_weapon_chosen)

func _begin_initial_flow() -> void:
	_try_bind_player()
	_try_bind_starter_select()

	var needs_starter: bool = false
	if _player != null and "equipped_weapons" in _player:
		needs_starter = _player.equipped_weapons.is_empty()
	else:
		needs_starter = true

	if needs_starter and _starter_select != null and _starter_select.has_method("open_starter_selection"):
		_waiting_for_starter_weapon = true
		is_wave_active = false
		_starter_select.open_starter_selection(_player)
	else:
		_start_first_wave_now()

func _on_starter_weapon_chosen(_weapon_data: Dictionary) -> void:
	_waiting_for_starter_weapon = false
	_start_first_wave_now()

func _start_first_wave_now() -> void:
	current_wave = 1
	wave_time_left = _get_wave_duration(current_wave)
	is_wave_active = true
	_is_cleaning_wave = false
	get_tree().paused = false
	_update_wave_label()

func _end_current_wave() -> void:
	is_wave_active = false
	get_tree().paused = true

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			if "drop_loot" in enemy:
				enemy.drop_loot = false
			if enemy.has_method("die_without_loot"):
				enemy.die_without_loot()
			elif enemy.has_method("die"):
				enemy.die()
			else:
				enemy.queue_free()

	_active_pickups.clear()
	for pickup in get_tree().get_nodes_in_group("pickups"):
		if is_instance_valid(pickup):
			_active_pickups.append(pickup)

	if _active_pickups.is_empty() or _player == null or not is_instance_valid(_player):
		_finish_wave_cleanup()
	else:
		_is_cleaning_wave = true

func _process_pickup_magnet(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_finish_wave_cleanup()
		return

	var remaining: Array[Node] = []
	for pickup in _active_pickups:
		if not is_instance_valid(pickup):
			continue

		if "global_position" in pickup and "global_position" in _player:
			var to_player: Vector2 = _player.global_position - pickup.global_position
			var dist: float = to_player.length()
			if dist <= 28.0:
				_apply_pickup_to_player(pickup)
				pickup.queue_free()
			else:
				pickup.global_position += to_player.normalized() * pickup_magnet_speed * delta
				remaining.append(pickup)
		else:
			_apply_pickup_to_player(pickup)
			pickup.queue_free()

	_active_pickups = remaining
	if _active_pickups.is_empty():
		_finish_wave_cleanup()

func _apply_pickup_to_player(pickup: Node) -> void:
	if _player == null or not is_instance_valid(_player):
		return

	if pickup.has_method("collect_by_player"):
		pickup.collect_by_player(_player)
		return

	if "xp_value" in pickup and _player.has_method("gain_xp"):
		_player.gain_xp(int(pickup.xp_value))
	if "coin_value" in pickup and _player.has_method("gain_coins"):
		_player.gain_coins(int(pickup.coin_value))
	elif "coins_value" in pickup and _player.has_method("gain_coins"):
		_player.gain_coins(int(pickup.coins_value))

func _finish_wave_cleanup() -> void:
	_is_cleaning_wave = false
	wave_finished.emit(current_wave)

	if _upgrade_screen == null or not is_instance_valid(_upgrade_screen):
		_try_bind_upgrade_screen()

	var has_upgrades: bool = false
	if _player != null and is_instance_valid(_player) and "pending_level_ups" in _player:
		has_upgrades = int(_player.pending_level_ups) > 0

	if has_upgrades and _upgrade_screen != null and _upgrade_screen.has_method("open_upgrades"):
		_upgrade_screen.open_upgrades(_player, current_wave)
	else:
		ready_for_shop.emit(current_wave)

func _on_upgrades_completed() -> void:
	ready_for_shop.emit(current_wave)

func start_next_wave() -> void:
	current_wave += 1
	wave_time_left = _get_wave_duration(current_wave)
	is_wave_active = true
	_is_cleaning_wave = false
	get_tree().paused = false
	_update_wave_label()

func _on_player_hp_changed(current: float, max_val: float) -> void:
	hp_bar.max_value = max_val
	hp_bar.value = current
	hp_label.text = "HP: %d / %d" % [int(ceil(current)), int(ceil(max_val))]

func _on_player_xp_changed(current_xp: int, xp_to_next: int, level: int) -> void:
	xp_bar.max_value = xp_to_next
	xp_bar.value = current_xp
	level_label.text = "Lv. %d" % level

func _on_player_coins_changed(new_coins: int) -> void:
	if coins_label != null:
		coins_label.text = str(new_coins)

func _update_wave_label() -> void:
	wave_label.text = "Wave %d | %ds" % [current_wave, max(0, int(ceil(wave_time_left)))]
