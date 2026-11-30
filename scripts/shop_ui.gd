extends CanvasLayer

signal shop_closed

@export var hud_path: NodePath
@export var shop_ui_group: StringName = &"shop_ui"

@onready var title_label: Label = $RootMargin/MainHBox/LeftVBox/TitleLabel
@onready var coins_label: Label = $RootMargin/MainHBox/LeftVBox/TopBarHBox/CoinsLabel
@onready var reroll_button: Button = $RootMargin/MainHBox/LeftVBox/TopBarHBox/RerollButton
@onready var go_button: Button = $RootMargin/MainHBox/LeftVBox/TopBarHBox/GoButton
@onready var offers_grid: GridContainer = $RootMargin/MainHBox/LeftVBox/OffersGrid
@onready var weapons_header_label: Label = $RootMargin/MainHBox/LeftVBox/WeaponsHeaderLabel
@onready var weapons_hbox: HBoxContainer = $RootMargin/MainHBox/LeftVBox/WeaponsHBox
@onready var stats_list_vbox: VBoxContainer = $RootMargin/MainHBox/StatsPanel/StatsScroll/StatsListVBox

var _player: Node = null
var _hud: Node = null
var _current_wave: int = 1
var _rerolls_used: int = 0
var _slots: Array[Dictionary] = []

const STAT_LABELS: Array[Dictionary] = [
	{"key": "max_hp", "label": "Max HP", "unit": ""},
	{"key": "hp_regen", "label": "HP Regen", "unit": ""},
	{"key": "life_steal", "label": "Life Steal", "unit": "%"},
	{"key": "damage", "label": "Damage", "unit": "%"},
	{"key": "melee_damage", "label": "Melee Damage", "unit": ""},
	{"key": "ranged_damage", "label": "Ranged Damage", "unit": ""},
	{"key": "attack_speed", "label": "Attack Speed", "unit": "%"},
	{"key": "crit_chance", "label": "Crit Chance", "unit": "%"},
	{"key": "range", "label": "Range", "unit": ""},
	{"key": "armor", "label": "Armor", "unit": ""},
	{"key": "dodge", "label": "Dodge", "unit": "%"},
	{"key": "speed", "label": "Speed", "unit": "%"}
]

const BASE_STATS: Dictionary = {
	"max_hp": 100.0,
	"hp_regen": 0.0,
	"life_steal": 0.0,
	"damage": 0.0,
	"melee_damage": 0.0,
	"ranged_damage": 0.0,
	"attack_speed": 0.0,
	"crit_chance": 0.0,
	"range": 0.0,
	"armor": 0.0,
	"dodge": 0.0,
	"speed": 0.0
}

const SHOP_CATALOG: Array[Dictionary] = [
	{
		"kind": "item",
		"name": "Breadcrust Bandage",
		"base_cost": 12,
		"stat_mods": {"max_hp": 4.0, "hp_regen": 2.0}
	},
	{
		"kind": "item",
		"name": "Lilypad Boots",
		"base_cost": 14,
		"stat_mods": {"speed": 5.0, "dodge": 3.0}
	},
	{
		"kind": "item",
		"name": "Leech Drop",
		"base_cost": 16,
		"stat_mods": {"life_steal": 2.0, "damage": 4.0}
	},
	{
		"kind": "item",
		"name": "Pond Shell",
		"base_cost": 15,
		"stat_mods": {"armor": 2.0, "max_hp": 3.0}
	},
	{
		"kind": "item",
		"name": "Sharp Reed",
		"base_cost": 17,
		"stat_mods": {"crit_chance": 4.0, "damage": 5.0}
	}
]

func _get_weapon_catalog() -> Array[Dictionary]:
	var weapon_scene_res: PackedScene = null
	if ResourceLoader.exists("res://scenes/weapon.tscn"):
		weapon_scene_res = load("res://scenes/weapon.tscn") as PackedScene

	var watergun_tex: Texture2D = null
	for p in ["res://assets/weapons/watergun.png", "res://assets/watergun.png"]:
		if ResourceLoader.exists(p):
			watergun_tex = load(p) as Texture2D
			break

	var reed_tex: Texture2D = load("res://assets/weapons/reed_stick.png") as Texture2D if ResourceLoader.exists("res://assets/weapons/reed_stick.png") else null
	var hammer_tex: Texture2D = load("res://assets/weapons/shell_hammer.png") as Texture2D if ResourceLoader.exists("res://assets/weapons/shell_hammer.png") else null
	var harpoon_tex: Texture2D = load("res://assets/weapons/pond_harpoon.png") as Texture2D if ResourceLoader.exists("res://assets/weapons/pond_harpoon.png") else null

	return [
		{
			"id": "watergun",
			"kind": "weapon",
			"name": "Watergun",
			"weapon_type": "ranged",
			"role_label": "RANGED",
			"tier": 1,
			"base_cost": 15,
			"base_damage": 12.0,
			"attack_cooldown": 0.55,
			"attack_range": 420.0,
			"weapon_scene": weapon_scene_res,
			"texture": watergun_tex,
			"use_watergun_node": true,
			"stat_mods": {}
		},
		{
			"id": "reed_stick",
			"kind": "weapon",
			"name": "Reed Stick",
			"weapon_type": "melee",
			"role_label": "MELEE",
			"tier": 1,
			"base_cost": 15,
			"base_damage": 15.0,
			"attack_cooldown": 0.65,
			"attack_range": 150.0,
			"sprite_size": 108.0,
			"melee_hit_radius": 115.0,
			"knockback_force": 160.0,
			"weapon_scene": weapon_scene_res,
			"texture": reed_tex,
			"use_watergun_node": false,
			"stat_mods": {"melee_damage": 1.0}
		},
		{
			"id": "shell_hammer",
			"kind": "weapon",
			"name": "Shell Hammer",
			"weapon_type": "melee",
			"role_label": "MELEE • HEAVY",
			"tier": 1,
			"base_cost": 22,
			"base_damage": 22.0,
			"attack_cooldown": 1.05,
			"attack_range": 145.0,
			"sprite_size": 108.0,
			"melee_hit_radius": 130.0,
			"knockback_force": 320.0,
			"weapon_scene": weapon_scene_res,
			"texture": hammer_tex,
			"use_watergun_node": false,
			"stat_mods": {"armor": 1.0}
		},
		{
			"id": "pond_harpoon",
			"kind": "weapon",
			"name": "Pond Harpoon",
			"weapon_type": "ranged",
			"role_label": "RANGED • PIERCE",
			"tier": 1,
			"base_cost": 25,
			"base_damage": 18.0,
			"attack_cooldown": 0.90,
			"attack_range": 480.0,
			"pierce_count": 2,
			"sprite_size": 108.0,
			"throw_weapon_sprite": true,
			"weapon_scene": weapon_scene_res,
			"texture": harpoon_tex,
			"use_watergun_node": false,
			"stat_mods": {"ranged_damage": 1.0}
		}
	]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_to_group(shop_ui_group)
	_ensure_layout()

	if reroll_button and not reroll_button.pressed.is_connected(_on_reroll_pressed):
		reroll_button.pressed.connect(_on_reroll_pressed)
	if go_button and not go_button.pressed.is_connected(_on_go_pressed):
		go_button.pressed.connect(_on_go_pressed)

	_bind_nodes()

func _ensure_layout() -> void:
	var bg := get_node_or_null("Background") as ColorRect
	if bg:
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.color = Color(0.04, 0.08, 0.16, 0.85)

	var margin := get_node_or_null("RootMargin") as MarginContainer
	if margin:
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 48)
		margin.add_theme_constant_override("margin_right", 48)
		margin.add_theme_constant_override("margin_top", 36)
		margin.add_theme_constant_override("margin_bottom", 36)

	var main_hbox := get_node_or_null("RootMargin/MainHBox") as HBoxContainer
	if main_hbox:
		main_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		main_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
		main_hbox.add_theme_constant_override("separation", 32)

	var left_vbox := get_node_or_null("RootMargin/MainHBox/LeftVBox") as VBoxContainer
	if left_vbox:
		left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left_vbox.add_theme_constant_override("separation", 16)

	_style_stats_panel()

	if title_label:
		title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var top_bar := get_node_or_null("RootMargin/MainHBox/LeftVBox/TopBarHBox") as HBoxContainer
	if top_bar:
		top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		top_bar.add_theme_constant_override("separation", 16)

	if offers_grid:
		offers_grid.columns = 2
		offers_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		offers_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		offers_grid.add_theme_constant_override("h_separation", 16)
		offers_grid.add_theme_constant_override("v_separation", 16)

	if weapons_header_label:
		weapons_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	if weapons_hbox:
		weapons_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		weapons_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		weapons_hbox.add_theme_constant_override("separation", 10)

func _style_stats_panel() -> void:
	var stats_panel := get_node_or_null("RootMargin/MainHBox/StatsPanel") as PanelContainer
	if stats_panel:
		stats_panel.custom_minimum_size = Vector2(300, 0)
		stats_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

		var panel_style := StyleBoxFlat.new()
		panel_style.bg_color = Color(0.11, 0.12, 0.14, 0.94)
		panel_style.border_color = Color(0.24, 0.27, 0.32, 1.0)
		panel_style.set_border_width_all(1)
		panel_style.set_corner_radius_all(10)
		panel_style.content_margin_left = 16
		panel_style.content_margin_right = 16
		panel_style.content_margin_top = 14
		panel_style.content_margin_bottom = 14
		stats_panel.add_theme_stylebox_override("panel", panel_style)

	var stats_scroll := get_node_or_null("RootMargin/MainHBox/StatsPanel/StatsScroll") as ScrollContainer
	if stats_scroll:
		stats_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

func _bind_nodes() -> void:
	_player = get_tree().get_first_node_in_group("player")

	if hud_path != NodePath():
		_hud = get_node_or_null(hud_path)
	if _hud == null:
		_hud = get_tree().get_first_node_in_group("hud")

	if _hud != null and _hud.has_signal("ready_for_shop"):
		if not _hud.ready_for_shop.is_connected(open_shop):
			_hud.ready_for_shop.connect(open_shop)

	if _player != null and _player.has_signal("coins_changed"):
		if not _player.coins_changed.is_connected(_on_player_coins_changed):
			_player.coins_changed.connect(_on_player_coins_changed)

	if _player != null and _player.has_signal("stats_changed"):
		if not _player.stats_changed.is_connected(_refresh_stats_panel):
			_player.stats_changed.connect(_refresh_stats_panel)

	if _player != null and _player.has_signal("weapons_changed"):
		if not _player.weapons_changed.is_connected(_refresh_weapons):
			_player.weapons_changed.connect(_refresh_weapons)

func open_shop(wave_number: int = 1) -> void:
	_bind_nodes()
	_current_wave = wave_number
	_rerolls_used = 0
	_ensure_layout()

	if _slots.is_empty():
		_roll_unlocked_slots(true)
	else:
		_roll_unlocked_slots(false)

	visible = true
	_refresh_all()

func _get_reroll_cost() -> int:
	var increase: int = max(1, int(floor(0.40 * float(_current_wave))))
	var first_price: int = int(floor(float(_current_wave) * 0.75)) + increase
	return first_price + (_rerolls_used * increase)

func _get_scaled_price(base_cost: int) -> int:
	var wave_mult: float = 1.0 + max(0, _current_wave - 1) * 0.15
	return max(1, int(round(float(base_cost) * wave_mult)))

func _make_random_offer() -> Dictionary:
	var combined_pool: Array[Dictionary] = []
	for w in _get_weapon_catalog():
		combined_pool.append(w)
	for it in SHOP_CATALOG:
		combined_pool.append(it)

	var template: Dictionary = combined_pool[randi() % combined_pool.size()].duplicate(true)
	template["cost"] = _get_scaled_price(int(template.get("base_cost", 10)))
	return {
		"locked": false,
		"sold": false,
		"item": template
	}

func _roll_unlocked_slots(init_four: bool) -> void:
	if init_four or _slots.size() != 4:
		_slots.clear()
		for i in range(4):
			_slots.append(_make_random_offer())
		return

	for i in range(4):
		var slot: Dictionary = _slots[i]
		if not bool(slot.get("locked", false)):
			_slots[i] = _make_random_offer()

func _refresh_all() -> void:
	_ensure_layout()
	if title_label:
		title_label.text = "SHOP — Wave %d" % _current_wave

	var current_coins: int = 0
	if _player != null and "coins" in _player:
		current_coins = int(_player.coins)

	if coins_label:
		coins_label.text = "Coins: %d" % current_coins

	if reroll_button:
		var r_cost: int = _get_reroll_cost()
		reroll_button.text = "Reroll (%d)" % r_cost
		reroll_button.disabled = (_player == null) or (current_coins < r_cost)

	_refresh_offers()
	_refresh_weapons()
	_refresh_stats_panel()

func _refresh_offers() -> void:
	if offers_grid == null:
		return

	for child in offers_grid.get_children():
		child.queue_free()

	var current_coins: int = 0
	if _player != null and "coins" in _player:
		current_coins = int(_player.coins)

	for i in range(_slots.size()):
		var slot: Dictionary = _slots[i]
		var card := VBoxContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_constant_override("separation", 6)

		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(200, 115)
		buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buy_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		buy_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		buy_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		var lock_btn := Button.new()
		lock_btn.custom_minimum_size = Vector2(0, 34)
		lock_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var is_sold: bool = bool(slot.get("sold", false))
		var is_locked: bool = bool(slot.get("locked", false))
		var item: Dictionary = slot.get("item", {})

		if is_sold:
			buy_btn.text = "SOLD"
			buy_btn.disabled = true
			lock_btn.text = "Locked" if is_locked else "Lock"
			lock_btn.disabled = true
		else:
			var cost: int = int(item.get("cost", 10))
			var mods_text: String = _format_mods(item.get("stat_mods", {}))
			var kind_tag: String = "[Weapon]" if str(item.get("kind", "")) == "weapon" else "[Item]"
			buy_btn.text = "%s %s\nCost: %d\n%s" % [kind_tag, str(item.get("name", "Offer")), cost, mods_text]

			var tex = item.get("texture", null)
			if tex is Texture2D:
				buy_btn.icon = tex
				buy_btn.expand_icon = true

			var can_buy: bool = (_player != null) and (current_coins >= cost)
			if str(item.get("kind", "")) == "weapon" and _is_weapon_inventory_full():
				can_buy = false
				buy_btn.text += "\n(Slots Full)"

			buy_btn.disabled = not can_buy
			lock_btn.text = "Unlock" if is_locked else "Lock"
			lock_btn.disabled = false

		var idx: int = i
		buy_btn.pressed.connect(func(): _on_buy_slot(idx))
		lock_btn.pressed.connect(func(): _on_toggle_lock(idx))

		card.add_child(buy_btn)
		card.add_child(lock_btn)
		offers_grid.add_child(card)

func _is_weapon_inventory_full() -> bool:
	if _player == null:
		return true
	var max_slots: int = int(_player.max_weapon_slots) if "max_weapon_slots" in _player else 6
	var current_count: int = _player.equipped_weapons.size() if "equipped_weapons" in _player else 0
	return current_count >= max_slots

func _format_mods(mods: Dictionary) -> String:
	if mods.is_empty():
		return ""
	var lines: Array[String] = []
	for stat_key in mods.keys():
		var val: float = float(mods[stat_key])
		var sign_str: String = "+" if val >= 0.0 else ""
		lines.append("%s%s %s" % [sign_str, _format_num(val), str(stat_key)])
	return "\n".join(lines)

func _format_num(val: float) -> String:
	if abs(val - round(val)) < 0.001:
		return str(int(round(val)))
	return "%.1f" % val

func _refresh_weapons() -> void:
	if weapons_hbox == null:
		return

	for child in weapons_hbox.get_children():
		child.queue_free()

	var max_slots: int = 6
	var equipped: Array = []
	if _player != null:
		if "max_weapon_slots" in _player:
			max_slots = int(_player.max_weapon_slots)
		if "equipped_weapons" in _player:
			equipped = _player.equipped_weapons

	if weapons_header_label:
		weapons_header_label.text = "Weapons (%d / %d)" % [equipped.size(), max_slots]

	for i in range(max_slots):
		var slot_btn := Button.new()
		slot_btn.custom_minimum_size = Vector2(96, 54)
		slot_btn.disabled = true
		if i < equipped.size():
			var w = equipped[i]
			if typeof(w) == TYPE_DICTIONARY:
				slot_btn.text = str(w.get("name", "Weapon"))
			elif w != null and "weapon_name" in w:
				slot_btn.text = str(w.weapon_name)
			else:
				slot_btn.text = "Weapon %d" % (i + 1)
		else:
			slot_btn.text = "Empty"
		weapons_hbox.add_child(slot_btn)

func _refresh_stats_panel() -> void:
	_style_stats_panel()
	if stats_list_vbox == null or _player == null or not ("stats" in _player):
		return

	stats_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_list_vbox.add_theme_constant_override("separation", 6)

	for child in stats_list_vbox.get_children():
		child.queue_free()

	var header := Label.new()
	header.text = "Stats"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 22)
	stats_list_vbox.add_child(header)

	var p_stats: Dictionary = _player.stats
	for entry in STAT_LABELS:
		var key: String = str(entry["key"])
		var label_txt: String = str(entry["label"])
		var unit_txt: String = str(entry["unit"])
		var raw_val: float = float(p_stats.get(key, 0.0))
		var base_val: float = float(BASE_STATS.get(key, 0.0))

		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var name_lbl := Label.new()
		name_lbl.text = "%s%s" % ["% " if unit_txt == "%" else "", label_txt]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var val_lbl := Label.new()
		val_lbl.text = _format_num(raw_val)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

		var row_color := Color(0.72, 0.75, 0.80, 1.0)
		if raw_val > base_val + 0.001:
			row_color = Color(0.32, 0.90, 0.38, 1.0)
		elif raw_val < base_val - 0.001:
			row_color = Color(0.95, 0.35, 0.35, 1.0)

		name_lbl.add_theme_color_override("font_color", row_color)
		val_lbl.add_theme_color_override("font_color", row_color)

		row.add_child(name_lbl)
		row.add_child(val_lbl)
		stats_list_vbox.add_child(row)

func _on_toggle_lock(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= _slots.size():
		return
	var current_lock: bool = bool(_slots[slot_index].get("locked", false))
	_slots[slot_index]["locked"] = not current_lock
	_refresh_offers()

func _on_buy_slot(slot_index: int) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if slot_index < 0 or slot_index >= _slots.size():
		return

	var slot: Dictionary = _slots[slot_index]
	if bool(slot.get("sold", false)):
		return

	var item: Dictionary = slot.get("item", {})
	var cost: int = int(item.get("cost", 10))
	var kind: String = str(item.get("kind", "item"))

	if kind == "weapon" and _is_weapon_inventory_full():
		return

	if not (_player.has_method("spend_coins") and _player.spend_coins(cost)):
		return

	if kind == "weapon":
		if _player.has_method("equip_weapon"):
			if not _player.equip_weapon(item):
				if _player.has_method("gain_coins"):
					_player.gain_coins(cost)
				return
		elif "equipped_weapons" in _player:
			_player.equipped_weapons.append(item.duplicate(true))
	else:
		var mods: Dictionary = item.get("stat_mods", {})
		if _player.has_method("modify_stat"):
			for stat_key in mods.keys():
				_player.modify_stat(str(stat_key), float(mods[stat_key]))

	_slots[slot_index]["sold"] = true
	_slots[slot_index]["locked"] = false
	_refresh_all()

func _on_reroll_pressed() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var r_cost: int = _get_reroll_cost()
	if _player.has_method("spend_coins") and _player.spend_coins(r_cost):
		_rerolls_used += 1
		_roll_unlocked_slots(false)
		_refresh_all()

func _on_player_coins_changed(_new_coins: int) -> void:
	if visible:
		_refresh_all()

func _on_go_pressed() -> void:
	for i in range(_slots.size()):
		if bool(_slots[i].get("sold", false)):
			_slots[i] = _make_random_offer()

	visible = false
	shop_closed.emit()

	if _hud == null or not is_instance_valid(_hud):
		_bind_nodes()
	if _hud != null and _hud.has_method("start_next_wave"):
		_hud.start_next_wave()
	else:
		get_tree().paused = false
