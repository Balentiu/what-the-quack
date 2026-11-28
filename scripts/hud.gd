extends CanvasLayer

@export var wave_duration: float = 20.0

@onready var hp_bar: ProgressBar = $HUDRoot/TopLeftBox/HPBar
@onready var hp_label: Label = $HUDRoot/TopLeftBox/HPLabel
@onready var xp_bar: ProgressBar = $HUDRoot/TopLeftBox/XPBar
@onready var level_label: Label = $HUDRoot/TopLeftBox/LevelLabel
@onready var wave_label: Label = $HUDRoot/TopRightBox/WaveLabel

var current_wave: int = 1
var wave_time_left: float = 20.0

func _ready() -> void:
	wave_time_left = wave_duration
	var player = get_tree().get_first_node_in_group("player")
	if player:
		if player.has_signal("hp_changed"):
			player.hp_changed.connect(_on_player_hp_changed)
		if player.has_signal("xp_changed"):
			player.xp_changed.connect(_on_player_xp_changed)
		if "current_hp" in player and "max_hp" in player:
			_on_player_hp_changed(player.current_hp, player.max_hp)
		if "current_xp" in player and "xp_to_next_level" in player and "level" in player:
			_on_player_xp_changed(player.current_xp, player.xp_to_next_level, player.level)
	_update_wave_label()

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	wave_time_left -= delta
	if wave_time_left <= 0.0:
		current_wave += 1
		wave_time_left = wave_duration
	_update_wave_label()

func _on_player_hp_changed(current: float, max_val: float) -> void:
	hp_bar.max_value = max_val
	hp_bar.value = current
	hp_label.text = "HP: %d / %d" % [int(ceil(current)), int(ceil(max_val))]

func _on_player_xp_changed(current_xp: int, xp_to_next: int, level: int) -> void:
	xp_bar.max_value = xp_to_next
	xp_bar.value = current_xp
	level_label.text = "Lv. %d" % level

func _update_wave_label() -> void:
	wave_label.text = "Wave %d | %ds" % [current_wave, max(0, int(ceil(wave_time_left)))]
