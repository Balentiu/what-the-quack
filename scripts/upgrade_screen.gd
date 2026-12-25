extends CanvasLayer

signal upgrades_completed

@onready var title_label: Label = $CenterContainer/MainVBox/TitleLabel
@onready var cards_hbox: HBoxContainer = $CenterContainer/MainVBox/CardsHBox
@onready var reroll_button: Button = $CenterContainer/MainVBox/RerollButton

var _player: Node = null
var _stats_panel: StatsPanel = null
var _current_wave: int = 1
var _rerolls_used: int = 0
var _current_offers: Array[Dictionary] = []

const STAT_POOL: Array[Dictionary] = [
	{"key": "max_hp", "label": "Max HP", "unit": "", "values": [3.0, 6.0, 9.0, 12.0]},
	{"key": "hp_regen", "label": "HP Regen", "unit": "", "values": [2.0, 3.0, 4.0, 5.0]},
	{"key": "life_steal", "label": "Life Steal", "unit": "%", "values": [1.0, 2.0, 3.0, 4.0]},
	{"key": "damage", "label": "Damage", "unit": "%", "values": [5.0, 8.0, 12.0, 16.0]},
	{"key": "melee_damage", "label": "Melee Damage", "unit": "", "values": [2.0, 4.0, 6.0, 8.0]},
	{"key": "ranged_damage", "label": "Ranged Damage", "unit": "", "values": [1.0, 2.0, 3.0, 4.0]},
	{"key": "attack_speed", "label": "Attack Speed", "unit": "%", "values": [5.0, 10.0, 15.0, 20.0]},
	{"key": "crit_chance", "label": "Crit Chance", "unit": "%", "values": [3.0, 5.0, 7.0, 9.0]},
	{"key": "range", "label": "Range", "unit": "", "values": [15.0, 30.0, 45.0, 60.0]},
	{"key": "armor", "label": "Armor", "unit": "", "values": [1.0, 2.0, 3.0, 4.0]},
	{"key": "dodge", "label": "Dodge", "unit": "%", "values": [3.0, 6.0, 9.0, 12.0]},
	{"key": "speed", "label": "Speed", "unit": "%", "values": [3.0, 6.0, 9.0, 12.0]}
]

const TIER_NAMES: Array[String] = ["Tier I", "Tier II", "Tier III", "Tier IV"]
const TIER_COLORS: Array[Color] = [
	Color("9aa5b1"),
	Color("38bdf8"),
	Color("c084fc"),
	Color("f87171")
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	_stats_panel = StatsPanel.new()
	_stats_panel.name = "UpgradeStatsPanel"
	add_child(_stats_panel)

	_ensure_centered_layout()
	if reroll_button and not reroll_button.pressed.is_connected(_on_reroll_pressed):
		reroll_button.pressed.connect(_on_reroll_pressed)

func _ensure_centered_layout() -> void:
	var bg := get_node_or_null("Background") as Control
	if bg:
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	if _stats_panel != null and is_instance_valid(_stats_panel):
		_stats_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		_stats_panel.offset_left = -316.0
		_stats_panel.offset_right = -36.0
		_stats_panel.offset_top = 22.0
		_stats_panel.offset_bottom = -28.0

	var center := get_node_or_null("CenterContainer") as Control
	if center:
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.offset_left = 36.0
		center.offset_right = -338.0

	var main_vbox := get_node_or_null("CenterContainer/MainVBox") as Control
	if main_vbox:
		main_vbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		main_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	if title_label:
		title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func open_upgrades(player: Node, wave_number: int) -> void:
	_ensure_centered_layout()
	_player = player
	_current_wave = wave_number
	_rerolls_used = 0

	if _player == null or not is_instance_valid(_player):
		upgrades_completed.emit()
		return

	if _player.has_signal("stats_changed"):
		if not _player.stats_changed.is_connected(_refresh_stats_panel):
			_player.stats_changed.connect(_refresh_stats_panel)

	if not _has_pending_levels():
		upgrades_completed.emit()
		return

	visible = true
	_generate_offers()
	_refresh_ui()

func _has_pending_levels() -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	if "pending_level_ups" in _player:
		return int(_player.pending_level_ups) > 0
	return false

func _get_reroll_cost() -> int:
	var increase: int = max(1, int(floor(0.40 * float(_current_wave))))
	var first_price: int = int(floor(float(_current_wave) * 0.75)) + increase
	return first_price + (_rerolls_used * increase)

func _pick_tier_index() -> int:
	var w2: float = 20.0 + min(25.0, float(_current_wave) * 2.5)
	var w3: float = 8.0 + min(20.0, max(0.0, float(_current_wave) - 2.0) * 2.0)
	var w4: float = 2.0 + min(15.0, max(0.0, float(_current_wave) - 5.0) * 1.5)
	var w1: float = max(10.0, 100.0 - (w2 + w3 + w4))

	var total: float = w1 + w2 + w3 + w4
	var roll: float = randf() * total

	if roll < w1:
		return 0
	elif roll < w1 + w2:
		return 1
	elif roll < w1 + w2 + w3:
		return 2
	else:
		return 3

func _generate_offers() -> void:
	_current_offers.clear()

	var indices: Array[int] = []
	for i in range(STAT_POOL.size()):
		indices.append(i)
	indices.shuffle()

	var offer_count: int = min(4, indices.size())
	for slot_idx in range(offer_count):
		var stat_entry: Dictionary = STAT_POOL[indices[slot_idx]]
		var tier_idx: int = _pick_tier_index()
		var values_arr: Array = stat_entry["values"]
		var val: float = float(values_arr[tier_idx])

		_current_offers.append({
			"key": stat_entry["key"],
			"label": stat_entry["label"],
			"unit": stat_entry["unit"],
			"tier_idx": tier_idx,
			"value": val
		})

func _refresh_stats_panel() -> void:
	if _stats_panel == null or not is_instance_valid(_stats_panel):
		return
	if "_player" in _stats_panel:
		_stats_panel._player = _player
	_stats_panel.refresh()

func _refresh_ui() -> void:
	var choices_left: int = 0
	if _player != null and "pending_level_ups" in _player:
		choices_left = int(_player.pending_level_ups)

	if title_label:
		title_label.text = "LEVEL UP — Upgrades left: %d" % choices_left

	if reroll_button:
		var cost: int = _get_reroll_cost()
		var can_afford: bool = false
		if _player != null and "coins" in _player:
			can_afford = int(_player.coins) >= cost
		reroll_button.text = "Reroll (%d Coins)" % cost
		reroll_button.disabled = not can_afford

	for child in cards_hbox.get_children():
		child.queue_free()

	for i in range(_current_offers.size()):
		var offer: Dictionary = _current_offers[i]
		var card := Button.new()
		card.custom_minimum_size = Vector2(210, 170)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var tier_idx: int = int(offer["tier_idx"])
		var tier_name: String = TIER_NAMES[tier_idx]
		var tier_color: Color = TIER_COLORS[tier_idx]
		var val_str: String = _format_value(float(offer["value"]), str(offer["unit"]))

		card.text = "%s\n\n+%s %s" % [tier_name, val_str, str(offer["label"])]
		card.modulate = tier_color

		var captured_idx: int = i
		card.pressed.connect(func(): _on_card_selected(captured_idx))
		cards_hbox.add_child(card)

	_refresh_stats_panel()

func _format_value(val: float, unit: String) -> String:
	if abs(val - round(val)) < 0.001:
		return "%d%s" % [int(round(val)), unit]
	return "%.1f%s" % [val, unit]

func _on_reroll_pressed() -> void:
	if _player == null or not is_instance_valid(_player):
		return

	var cost: int = _get_reroll_cost()
	if _player.has_method("spend_coins") and _player.spend_coins(cost):
		_rerolls_used += 1
		_generate_offers()
		_refresh_ui()

func _on_card_selected(offer_index: int) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if offer_index < 0 or offer_index >= _current_offers.size():
		return

	var offer: Dictionary = _current_offers[offer_index]
	if _player.has_method("modify_stat"):
		_player.modify_stat(str(offer["key"]), float(offer["value"]))

	if "pending_level_ups" in _player:
		_player.pending_level_ups = max(0, int(_player.pending_level_ups) - 1)

	if _has_pending_levels():
		_generate_offers()
		_refresh_ui()
	else:
		visible = false
		upgrades_completed.emit()
