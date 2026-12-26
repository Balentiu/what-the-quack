extends CanvasLayer

signal shop_closed

@export_group("Stats UI")
@export var stat_icons_sheet: Texture2D = null
@export var stat_grid_cols: int = 3
@export var stat_grid_rows: int = 4
@export var stat_icon_size: int = 28

@export var hud_path: NodePath
@export var shop_ui_group: StringName = &"shop_ui"
@export var sell_refund_ratio: float = 0.50

@export_group("Catalog Resources")
@export_dir var weapons_dir: String = "res://resources/weapons"
@export_dir var items_dir: String = "res://resources/items"
@export var weapon_resources: Array[WeaponData] = []
@export var item_resources: Array[ItemData] = []

@onready var title_label: Label = get_node_or_null("RootMargin/MainHBox/LeftVBox/TitleLabel") as Label
@onready var coins_label: Label = get_node_or_null("RootMargin/MainHBox/LeftVBox/TopBarHBox/CoinsLabel") as Label
@onready var reroll_button: Button = get_node_or_null("RootMargin/MainHBox/LeftVBox/TopBarHBox/RerollButton") as Button
@onready var go_button: Button = get_node_or_null("RootMargin/MainHBox/LeftVBox/TopBarHBox/GoButton") as Button
@onready var offers_grid: GridContainer = get_node_or_null("RootMargin/MainHBox/LeftVBox/OffersGrid") as GridContainer
@onready var weapons_header_label: Label = get_node_or_null("RootMargin/MainHBox/LeftVBox/WeaponsHeaderLabel") as Label
@onready var weapons_hbox: HBoxContainer = get_node_or_null("RootMargin/MainHBox/LeftVBox/WeaponsHBox") as HBoxContainer
@onready var stats_list_vbox: VBoxContainer = get_node_or_null("RootMargin/MainHBox/StatsPanel/StatsScroll/StatsListVBox") as VBoxContainer

var _player: Node = null
var _hud: Node = null
var _current_wave: int = 1
var _rerolls_used: int = 0
var _slots: Array[Dictionary] = []
var _owned_items: Array[Dictionary] = []
var _category_filter: String = "all"
var _rarity_filter: String = "all"
var _filter_buttons: Dictionary = {}
var _rarity_filter_buttons: Dictionary = {}
var _bottom_items_hbox: HBoxContainer = null
var _bottom_items_header: Label = null
var _filter_bar: HBoxContainer = null
var _custom_go_button: Button = null

var _inspect_backdrop: ColorRect = null
var _inspect_popup: PanelContainer = null

var _cached_weapon_catalog: Array[Dictionary] = []
var _cached_item_catalog: Array[Dictionary] = []
var _stat_icon_textures: Dictionary = {}

const STAT_ICON_SHEET_PATH := "res://assets/ui/stat_icons.png"
const STAT_SINGLE_ICONS_DIR := "res://assets/ui/stats/"

const RARITY_ORDER: Array[String] = ["common", "uncommon", "rare", "legendary"]

const RARITY_CONFIG: Dictionary = {
	"common": {
		"label": "Common",
		"roman": "I",
		"tier": 1,
		"border": Color(0.58, 0.62, 0.68, 1.0),
		"bg": Color(0.13, 0.14, 0.17, 0.96),
		"text": Color(0.86, 0.89, 0.94, 1.0),
		"stat_mult": 1.0,
		"cost_mult": 1.0
	},
	"uncommon": {
		"label": "Uncommon",
		"roman": "II",
		"tier": 2,
		"border": Color(0.28, 0.84, 0.44, 1.0),
		"bg": Color(0.11, 0.18, 0.14, 0.96),
		"text": Color(0.36, 0.92, 0.52, 1.0),
		"stat_mult": 1.50,
		"cost_mult": 1.55
	},
	"rare": {
		"label": "Rare",
		"roman": "III",
		"tier": 3,
		"border": Color(0.26, 0.62, 0.98, 1.0),
		"bg": Color(0.11, 0.15, 0.22, 0.96),
		"text": Color(0.42, 0.74, 1.0, 1.0),
		"stat_mult": 2.05,
		"cost_mult": 2.25
	},
	"legendary": {
		"label": "Legendary",
		"roman": "IV",
		"tier": 4,
		"border": Color(0.96, 0.34, 0.28, 1.0),
		"bg": Color(0.21, 0.11, 0.12, 0.96),
		"text": Color(1.0, 0.46, 0.38, 1.0),
		"stat_mult": 2.85,
		"cost_mult": 3.30
	}
}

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

const FALLBACK_ITEM_CATALOG: Array[Dictionary] = [
	{
		"id": "breadcrust_bandage",
		"kind": "item",
		"name": "Breadcrust Bandage",
		"base_cost": 13,
		"stat_mods": {"max_hp": 5.0, "hp_regen": 2.0, "damage": -2.0}
	},
	{
		"id": "lilypad_boots",
		"kind": "item",
		"name": "Lilypad Boots",
		"base_cost": 15,
		"stat_mods": {"speed": 6.0, "dodge": 3.0, "armor": -1.0}
	},
	{
		"id": "leech_drop",
		"kind": "item",
		"name": "Leech Drop",
		"base_cost": 18,
		"stat_mods": {"life_steal": 2.0, "damage": 4.0, "hp_regen": -1.0}
	},
	{
		"id": "pond_shell",
		"kind": "item",
		"name": "Pond Shell",
		"base_cost": 16,
		"stat_mods": {"armor": 2.0, "max_hp": 4.0, "speed": -3.0}
	},
	{
		"id": "sharp_reed",
		"kind": "item",
		"name": "Sharp Reed",
		"base_cost": 18,
		"stat_mods": {"crit_chance": 5.0, "damage": 5.0, "max_hp": -3.0}
	}
]

func reload_catalogs() -> void:
	_cached_weapon_catalog.clear()
	_cached_item_catalog.clear()

	var seen_weapon_ids: Dictionary = {}
	for res in _collect_resources_from_dir(weapons_dir, weapon_resources):
		if res is WeaponData:
			var d := (res as WeaponData).to_dict()
			if "icon" in res and res.icon != null:
				d["icon"] = res.icon
			var wid := str(d.get("id", ""))
			if wid != "" and not seen_weapon_ids.has(wid):
				seen_weapon_ids[wid] = true
				_cached_weapon_catalog.append(d)

	if _cached_weapon_catalog.is_empty():
		_cached_weapon_catalog = _build_fallback_weapon_catalog()

	var seen_item_ids: Dictionary = {}
	for res in _collect_resources_from_dir(items_dir, item_resources):
		if res is ItemData:
			var d := (res as ItemData).to_dict()
			if "icon" in res and res.icon != null:
				d["icon"] = res.icon
			if "wearable_slot" in res:
				d["wearable_slot"] = res.wearable_slot
			if "wearable_texture" in res and res.wearable_texture != null:
				d["wearable_texture"] = res.wearable_texture
			var iid := str(d.get("id", ""))
			if iid != "" and not seen_item_ids.has(iid):
				seen_item_ids[iid] = true
				_cached_item_catalog.append(d)

	if _cached_item_catalog.is_empty():
		for it in FALLBACK_ITEM_CATALOG:
			_cached_item_catalog.append(it.duplicate(true))

func _collect_resources_from_dir(dir_path: String, manual_list: Array) -> Array[Resource]:
	var out: Array[Resource] = []
	for entry in manual_list:
		if entry is Resource:
			out.append(entry)

	if dir_path.is_empty() or not DirAccess.dir_exists_absolute(dir_path):
		return out

	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out

	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir():
			var clean_name := file_name.trim_suffix(".remap")
			if clean_name.ends_with(".tres") or clean_name.ends_with(".res"):
				var res := load(dir_path.path_join(clean_name))
				if res is Resource:
					out.append(res)
		file_name = dir.get_next()
	dir.list_dir_end()
	return out

func _get_weapon_catalog() -> Array[Dictionary]:
	if _cached_weapon_catalog.is_empty():
		reload_catalogs()
	return _cached_weapon_catalog

func _get_item_catalog() -> Array[Dictionary]:
	if _cached_item_catalog.is_empty():
		reload_catalogs()
	return _cached_item_catalog

func _get_ui_icon(data: Dictionary) -> Texture2D:
	var ui_tex = data.get("icon", null)
	if ui_tex is Texture2D:
		return ui_tex as Texture2D
	var world_tex = data.get("texture", null)
	if world_tex is Texture2D:
		return world_tex as Texture2D
	return null

func _sync_player_wearables() -> void:
	if _player != null and is_instance_valid(_player) and _player.has_method("sync_wearables"):
		_player.sync_wearables(_owned_items)

func _build_fallback_weapon_catalog() -> Array[Dictionary]:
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
			"melee_style": "thrust",
			"role_label": "RANGED",
			"base_cost": 14,
			"base_damage": 10.0,
			"attack_cooldown": 0.62,
			"attack_range": 420.0,
			"knockback_force": 180.0,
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
			"melee_style": "thrust",
			"role_label": "MELEE • THRUST",
			"base_cost": 15,
			"base_damage": 16.0,
			"attack_cooldown": 0.55,
			"attack_range": 275.0,
			"sprite_size": 74.0,
			"melee_hit_radius": 235.0,
			"melee_width": 44.0,
			"knockback_force": 220.0,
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
			"melee_style": "sweep",
			"role_label": "MELEE • SWEEP",
			"base_cost": 22,
			"base_damage": 26.0,
			"attack_cooldown": 1.00,
			"attack_range": 275.0,
			"sprite_size": 74.0,
			"melee_hit_radius": 225.0,
			"melee_width": 96.0,
			"knockback_force": 360.0,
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
			"melee_style": "thrust",
			"role_label": "RANGED • PIERCE",
			"base_cost": 24,
			"base_damage": 17.0,
			"attack_cooldown": 0.88,
			"attack_range": 480.0,
			"pierce_count": 2,
			"knockback_force": 220.0,
			"sprite_size": 74.0,
			"throw_weapon_sprite": true,
			"weapon_scene": weapon_scene_res,
			"texture": harpoon_tex,
			"use_watergun_node": false,
			"stat_mods": {"ranged_damage": 1.0}
		}
	]

func _load_stat_icons() -> void:
	_stat_icon_textures.clear()
	var sheet_tex: Texture2D = stat_icons_sheet

	if sheet_tex == null and ResourceLoader.exists(STAT_ICON_SHEET_PATH):
		sheet_tex = load(STAT_ICON_SHEET_PATH) as Texture2D

	if sheet_tex == null:
		sheet_tex = _find_stat_sheet_in_assets("res://assets")

	var sheet_img: Image = null
	if sheet_tex != null:
		sheet_img = _prepare_readable_image(sheet_tex)
		if sheet_img != null:
			sheet_tex = ImageTexture.create_from_image(sheet_img)

	var cols := maxi(1, stat_grid_cols)
	var rows := maxi(1, stat_grid_rows)
	var cell_w := float(sheet_tex.get_width()) / float(cols) if sheet_tex != null else 0.0
	var cell_h := float(sheet_tex.get_height()) / float(rows) if sheet_tex != null else 0.0

	for i in range(STAT_LABELS.size()):
		var key: String = str(STAT_LABELS[i]["key"])
		var single_path := STAT_SINGLE_ICONS_DIR + key + ".png"
		if ResourceLoader.exists(single_path):
			var single_tex := load(single_path) as Texture2D
			if single_tex != null:
				_stat_icon_textures[key] = single_tex
				continue

		if sheet_tex != null and cell_w > 0.0 and cell_h > 0.0:
			var col := i % cols
			var row := int(floor(float(i) / float(cols)))
			var raw_rect := Rect2i(
				int(round(float(col) * cell_w)),
				int(round(float(row) * cell_h)),
				int(round(cell_w)),
				int(round(cell_h))
			)
			var tight_rect := _get_tight_opaque_rect(sheet_img, raw_rect) if sheet_img != null else raw_rect
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet_tex
			atlas.region = Rect2(tight_rect)
			_stat_icon_textures[key] = atlas

func _find_stat_sheet_in_assets(dir_path: String) -> Texture2D:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return null

	var subdirs: Array[String] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not fname.begins_with("."):
			if dir.current_is_dir():
				subdirs.append(dir_path.path_join(fname))
			else:
				var lower := fname.to_lower()
				if (lower.ends_with(".png") or lower.ends_with(".webp")) and ("stat" in lower or "icon" in lower):
					var tex := load(dir_path.path_join(fname)) as Texture2D
					if tex != null:
						dir.list_dir_end()
						return tex
		fname = dir.get_next()
	dir.list_dir_end()

	for sub in subdirs:
		var found := _find_stat_sheet_in_assets(sub)
		if found != null:
			return found
	return null

func _prepare_readable_image(tex: Texture2D) -> Image:
	var img := tex.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	if img.detect_alpha() == Image.ALPHA_NONE:
		img.convert(Image.FORMAT_RGBA8)
		for y in range(img.get_height()):
			for x in range(img.get_width()):
				var c := img.get_pixel(x, y)
				if c.r > 0.96 and c.g > 0.96 and c.b > 0.96:
					img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
	return img

func _get_tight_opaque_rect(img: Image, cell: Rect2i) -> Rect2i:
	var x0 := clampi(cell.position.x, 0, img.get_width())
	var y0 := clampi(cell.position.y, 0, img.get_height())
	var x1 := clampi(cell.end.x, 0, img.get_width())
	var y1 := clampi(cell.end.y, 0, img.get_height())

	var min_x := x1
	var min_y := y1
	var max_x := x0 - 1
	var max_y := y0 - 1

	for y in range(y0, y1):
		for x in range(x0, x1):
			if img.get_pixel(x, y).a > 0.1:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y

	if max_x < min_x or max_y < min_y:
		return cell
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_to_group(shop_ui_group)
	reload_catalogs()
	_load_stat_icons()
	_ensure_layout()
	_ensure_inspect_popup()

	if reroll_button and not reroll_button.pressed.is_connected(_on_reroll_pressed):
		reroll_button.pressed.connect(_on_reroll_pressed)
	if go_button and not go_button.pressed.is_connected(_on_go_pressed):
		go_button.pressed.connect(_on_go_pressed)

	_bind_nodes()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _inspect_popup != null and _inspect_popup.visible and event.is_action_pressed("ui_cancel"):
		_close_inspect_popup()
		get_viewport().set_input_as_handled()

func _make_card_style(bg_col: Color, border_col: Color, radius: int = 8, border_width: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _ensure_layout() -> void:
	var bg := get_node_or_null("Background") as ColorRect
	if bg:
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.color = Color(0.06, 0.07, 0.09, 0.92)

	var margin := get_node_or_null("RootMargin") as MarginContainer
	if margin:
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 36)
		margin.add_theme_constant_override("margin_right", 36)
		margin.add_theme_constant_override("margin_top", 22)
		margin.add_theme_constant_override("margin_bottom", 28)

	var main_hbox := get_node_or_null("RootMargin/MainHBox") as HBoxContainer
	if main_hbox:
		main_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		main_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
		main_hbox.add_theme_constant_override("separation", 22)

	var left_vbox := get_node_or_null("RootMargin/MainHBox/LeftVBox") as VBoxContainer
	if left_vbox:
		left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left_vbox.add_theme_constant_override("separation", 12)
		_build_filter_bar(left_vbox)
		_build_bottom_dock(left_vbox)

	_style_stats_panel()

	if title_label:
		title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title_label.add_theme_font_size_override("font_size", 24)

	var top_bar := get_node_or_null("RootMargin/MainHBox/LeftVBox/TopBarHBox") as HBoxContainer
	if top_bar:
		top_bar.alignment = BoxContainer.ALIGNMENT_BEGIN
		top_bar.add_theme_constant_override("separation", 14)

	if go_button:
		go_button.visible = false

	if offers_grid:
		offers_grid.columns = 4
		offers_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		offers_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		offers_grid.add_theme_constant_override("h_separation", 12)
		offers_grid.add_theme_constant_override("v_separation", 12)

func _build_filter_bar(left_vbox: VBoxContainer) -> void:
	if _filter_bar == null or not is_instance_valid(_filter_bar):
		_filter_bar = HBoxContainer.new()
		_filter_bar.name = "FilterBar"
		_filter_bar.add_theme_constant_override("separation", 8)
		var insert_idx := 1 if left_vbox.get_child_count() > 1 else left_vbox.get_child_count()
		left_vbox.add_child(_filter_bar)
		left_vbox.move_child(_filter_bar, insert_idx)

		var cat_defs := [
			{"id": "all", "text": "All"},
			{"id": "weapon", "text": "Weapons"},
			{"id": "item", "text": "Items"}
		]
		for d in cat_defs:
			var b := Button.new()
			b.text = str(d["text"])
			b.custom_minimum_size = Vector2(90, 36)
			b.add_theme_font_size_override("font_size", 14)
			var filter_id := str(d["id"])
			b.pressed.connect(func(): _set_category_filter(filter_id))
			_filter_bar.add_child(b)
			_filter_buttons[filter_id] = b

		var sep := VSeparator.new()
		sep.custom_minimum_size = Vector2(10, 0)
		_filter_bar.add_child(sep)

		var rar_defs := [
			{"id": "all", "text": "Any Rarity"},
			{"id": "common", "text": "Common"},
			{"id": "uncommon", "text": "Uncommon"},
			{"id": "rare", "text": "Rare"},
			{"id": "legendary", "text": "Legendary"}
		]
		for r in rar_defs:
			var rb := Button.new()
			rb.text = str(r["text"])
			rb.custom_minimum_size = Vector2(96, 36)
			rb.add_theme_font_size_override("font_size", 14)
			var rar_id := str(r["id"])
			rb.pressed.connect(func(): _set_rarity_filter(rar_id))
			_filter_bar.add_child(rb)
			_rarity_filter_buttons[rar_id] = rb

	_update_filter_button_styles()

func _set_category_filter(filter_id: String) -> void:
	_category_filter = filter_id
	_update_filter_button_styles()
	_refresh_offers()

func _set_rarity_filter(rar_id: String) -> void:
	_rarity_filter = rar_id
	_update_filter_button_styles()
	_refresh_offers()

func _update_filter_button_styles() -> void:
	for k in _filter_buttons.keys():
		var btn := _filter_buttons[k] as Button
		if btn == null:
			continue
		var active := (str(k) == _category_filter)
		var bg := Color(0.92, 0.92, 0.94, 1.0) if active else Color(0.18, 0.19, 0.22, 0.95)
		var fg := Color(0.08, 0.09, 0.11, 1.0) if active else Color(0.88, 0.90, 0.93, 1.0)
		btn.add_theme_stylebox_override("normal", _make_card_style(bg, Color(0.36, 0.38, 0.43, 1.0), 6, 1))
		btn.add_theme_stylebox_override("hover", _make_card_style(bg.lightened(0.06), Color(0.55, 0.58, 0.65, 1.0), 6, 1))
		btn.add_theme_color_override("font_color", fg)

	for rk in _rarity_filter_buttons.keys():
		var rbtn := _rarity_filter_buttons[rk] as Button
		if rbtn == null:
			continue
		var r_key := str(rk)
		var active := (r_key == _rarity_filter)
		var accent: Color = RARITY_CONFIG[r_key]["border"] if RARITY_CONFIG.has(r_key) else Color(0.85, 0.87, 0.92, 1.0)
		var bg := accent if active else Color(0.16, 0.17, 0.20, 0.95)
		var fg := Color(0.07, 0.08, 0.10, 1.0) if active else accent
		rbtn.add_theme_stylebox_override("normal", _make_card_style(bg, accent, 6, 1))
		rbtn.add_theme_stylebox_override("hover", _make_card_style(bg.lightened(0.08), accent, 6, 1))
		rbtn.add_theme_color_override("font_color", fg)

func _build_bottom_dock(left_vbox: VBoxContainer) -> void:
	var dock_name := "BottomShopDock"
	var dock := left_vbox.get_node_or_null(dock_name) as HBoxContainer
	if dock == null:
		dock = HBoxContainer.new()
		dock.name = dock_name
		dock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dock.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		dock.add_theme_constant_override("separation", 20)
		left_vbox.add_child(dock)

		var left_side := VBoxContainer.new()
		left_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_side.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		left_side.add_theme_constant_override("separation", 6)

		_bottom_items_header = Label.new()
		_bottom_items_header.text = "Items"
		_bottom_items_header.add_theme_font_size_override("font_size", 20)
		left_side.add_child(_bottom_items_header)

		_bottom_items_hbox = HBoxContainer.new()
		_bottom_items_hbox.add_theme_constant_override("separation", 8)
		left_side.add_child(_bottom_items_hbox)
		dock.add_child(left_side)

		var right_side := VBoxContainer.new()
		right_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right_side.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		right_side.add_theme_constant_override("separation", 6)

		if weapons_header_label != null and weapons_header_label.get_parent() != null:
			weapons_header_label.get_parent().remove_child(weapons_header_label)
			weapons_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			weapons_header_label.add_theme_font_size_override("font_size", 20)
			right_side.add_child(weapons_header_label)

		if weapons_hbox != null and weapons_hbox.get_parent() != null:
			weapons_hbox.get_parent().remove_child(weapons_hbox)
			weapons_hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
			weapons_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			weapons_hbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			weapons_hbox.add_theme_constant_override("separation", 8)
			right_side.add_child(weapons_hbox)

		dock.add_child(right_side)

		var go_wrap := VBoxContainer.new()
		go_wrap.name = "GoWrap"
		go_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_custom_go_button = Button.new()
		_custom_go_button.text = "GO"
		_custom_go_button.pressed.connect(_on_go_pressed)
		go_wrap.add_child(_custom_go_button)
		dock.add_child(go_wrap)

	dock.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if _custom_go_button != null and is_instance_valid(_custom_go_button):
		var target_parent: Node = dock.get_node_or_null("GoWrap")
		if target_parent == null:
			target_parent = dock
		if _custom_go_button.get_parent() != target_parent:
			if _custom_go_button.get_parent() != null:
				_custom_go_button.get_parent().remove_child(_custom_go_button)
			target_parent.add_child(_custom_go_button)
		_custom_go_button.custom_minimum_size = Vector2(145, 52)
		_custom_go_button.add_theme_font_size_override("font_size", 20)

func _style_stats_panel() -> void:
	var stats_panel := get_node_or_null("RootMargin/MainHBox/StatsPanel") as PanelContainer
	if stats_panel:
		stats_panel.custom_minimum_size = Vector2(280, 0)
		stats_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stats_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.11, 0.12, 0.14, 0.96), Color(0.24, 0.27, 0.32, 1.0), 8, 1))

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
	_close_inspect_popup()
	_sync_player_wearables()

	if _slots.is_empty():
		_roll_unlocked_slots(true)
	else:
		_roll_unlocked_slots(false)

	visible = true
	_refresh_all()

func _get_reroll_cost() -> int:
	var increase: int = max(1, int(floor(0.35 * float(_current_wave))))
	var first_price: int = max(1, int(floor(float(_current_wave) * 0.50)))
	return first_price + (_rerolls_used * increase)

func _roll_rarity_for_wave() -> String:
	if _rarity_filter != "all" and RARITY_CONFIG.has(_rarity_filter):
		return _rarity_filter

	var w: int = max(1, _current_wave)
	var uncommon_w: float = clampf(float(w - 1) * 7.5, 4.0, 42.0)
	var rare_w: float = clampf(float(max(0, w - 2)) * 4.5, 0.0, 28.0)
	var legendary_w: float = clampf(float(max(0, w - 4)) * 2.2, 0.0, 14.0)
	var common_w: float = maxf(16.0, 100.0 - uncommon_w - rare_w - legendary_w)

	var total: float = common_w + uncommon_w + rare_w + legendary_w
	var roll: float = randf() * total

	if roll < common_w:
		return "common"
	roll -= common_w
	if roll < uncommon_w:
		return "uncommon"
	roll -= uncommon_w
	if roll < rare_w:
		return "rare"
	return "legendary"

func _apply_rarity_scaling(item: Dictionary, rarity_key: String) -> Dictionary:
	var cfg: Dictionary = RARITY_CONFIG.get(rarity_key, RARITY_CONFIG["common"])
	var stat_mult: float = float(cfg.get("stat_mult", 1.0))
	var cost_mult: float = float(cfg.get("cost_mult", 1.0))

	item["rarity"] = rarity_key
	item["tier"] = int(cfg.get("tier", 1))

	if item.has("base_damage"):
		item["base_damage"] = round(float(item["base_damage"]) * stat_mult)

	if item.has("attack_cooldown") and rarity_key != "common":
		var cd_bonus: float = 1.0 - (0.06 * float(int(cfg.get("tier", 1)) - 1))
		item["attack_cooldown"] = maxf(0.15, snappedf(float(item["attack_cooldown"]) * cd_bonus, 0.01))

	var mods: Dictionary = item.get("stat_mods", {}).duplicate(true)
	for k in mods.keys():
		var raw_v: float = float(mods[k])
		var scaled_v: float = raw_v * stat_mult
		if absf(raw_v) >= 1.0:
			scaled_v = round(scaled_v) if raw_v > 0.0 else floor(scaled_v)
		mods[k] = scaled_v
	item["stat_mods"] = mods

	var wave_mult: float = 1.0 + max(0, _current_wave - 1) * 0.10
	var base_cost: int = int(item.get("base_cost", 10))
	item["cost"] = max(1, int(round(float(base_cost) * cost_mult * wave_mult)))
	return item

func _make_random_offer(forced_kind: String = "") -> Dictionary:
	var pool: Array[Dictionary] = []
	if forced_kind == "weapon":
		for w in _get_weapon_catalog():
			pool.append(w)
	elif forced_kind == "item":
		for it in _get_item_catalog():
			pool.append(it)
	else:
		for w in _get_weapon_catalog():
			pool.append(w)
		for it in _get_item_catalog():
			pool.append(it)

	var template: Dictionary = pool[randi() % pool.size()].duplicate(true)
	var rolled_rarity: String = _roll_rarity_for_wave()
	template = _apply_rarity_scaling(template, rolled_rarity)

	return {
		"locked": false,
		"sold": false,
		"item": template
	}

func _roll_unlocked_slots(init_four: bool) -> void:
	var forced_kind := "" if _category_filter == "all" else _category_filter
	if init_four or _slots.size() != 4:
		_slots.clear()
		for _i in range(4):
			_slots.append(_make_random_offer(forced_kind))
		return

	for i in range(4):
		var slot: Dictionary = _slots[i]
		if not bool(slot.get("locked", false)):
			_slots[i] = _make_random_offer(forced_kind)

func _refresh_all() -> void:
	_ensure_layout()
	if title_label:
		title_label.text = "Shop (Wave %d)" % _current_wave

	var current_coins: int = 0
	if _player != null and "coins" in _player:
		current_coins = int(_player.coins)

	if coins_label:
		coins_label.text = "%d Coins" % current_coins

	if reroll_button:
		var r_cost: int = _get_reroll_cost()
		reroll_button.text = "Reroll (%d)" % r_cost
		reroll_button.disabled = (_player == null) or (current_coins < r_cost)

	_refresh_offers()
	_refresh_items_dock()
	_refresh_weapons()
	_refresh_stats_panel()

func _refresh_offers() -> void:
	if offers_grid == null:
		return

	for child in offers_grid.get_children():
		child.queue_free()

	offers_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var current_coins: int = 0
	if _player != null and "coins" in _player:
		current_coins = int(_player.coins)

	for i in range(_slots.size()):
		var slot: Dictionary = _slots[i]
		var item: Dictionary = slot.get("item", {})
		var kind: String = str(item.get("kind", "item"))
		var rarity_key: String = str(item.get("rarity", "common")).to_lower()
		var r_cfg: Dictionary = RARITY_CONFIG.get(rarity_key, RARITY_CONFIG["common"])

		if _category_filter != "all" and kind != _category_filter:
			continue
		if _rarity_filter != "all" and rarity_key != _rarity_filter:
			continue

		var card_col := VBoxContainer.new()
		card_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		card_col.add_theme_constant_override("separation", 6)

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(0, 225)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		panel.add_theme_stylebox_override(
			"panel",
			_make_card_style(r_cfg["bg"], r_cfg["border"], 8, 2)
		)

		var inner := VBoxContainer.new()
		inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
		inner.add_theme_constant_override("separation", 8)
		panel.add_child(inner)

		var is_sold: bool = bool(slot.get("sold", false))
		var is_locked: bool = bool(slot.get("locked", false))

		if is_sold:
			var sold_lbl := Label.new()
			sold_lbl.text = "SOLD"
			sold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sold_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			sold_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			sold_lbl.add_theme_font_size_override("font_size", 22)
			inner.add_child(sold_lbl)
		else:
			var header_row := HBoxContainer.new()
			header_row.add_theme_constant_override("separation", 10)

			var tex := _get_ui_icon(item)
			if tex != null:
				var icon_rect := TextureRect.new()
				icon_rect.texture = tex
				icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon_rect.custom_minimum_size = Vector2(88, 88)
				header_row.add_child(icon_rect)

			var title_col := VBoxContainer.new()
			title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			title_col.add_theme_constant_override("separation", 2)

			var name_lbl := Label.new()
			name_lbl.text = str(item.get("name", "Offer"))
			name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			name_lbl.add_theme_font_size_override("font_size", 20)
			name_lbl.add_theme_color_override("font_color", r_cfg["text"])
			title_col.add_child(name_lbl)

			var type_lbl := Label.new()
			var kind_txt := "Weapon" if kind == "weapon" else "Item"
			type_lbl.text = "%s • %s" % [str(r_cfg["label"]), kind_txt]
			type_lbl.add_theme_font_size_override("font_size", 15)
			type_lbl.add_theme_color_override("font_color", r_cfg["border"])
			title_col.add_child(type_lbl)

			header_row.add_child(title_col)
			inner.add_child(header_row)

			var stats_text := _format_offer_details(item)
			var stats_lbl := Label.new()
			stats_lbl.text = stats_text
			stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			stats_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			stats_lbl.add_theme_font_size_override("font_size", 17)
			stats_lbl.add_theme_color_override("font_color", Color(0.45, 0.86, 0.52, 1.0))
			inner.add_child(stats_lbl)

			var cost: int = int(item.get("cost", 10))
			var buy_btn := Button.new()
			buy_btn.custom_minimum_size = Vector2(0, 42)
			buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			buy_btn.add_theme_font_size_override("font_size", 19)

			var can_buy: bool = (_player != null) and (current_coins >= cost)
			if kind == "weapon" and _is_weapon_inventory_full():
				can_buy = false
				buy_btn.text = "%d (Full)" % cost
			else:
				buy_btn.text = "%d" % cost

			buy_btn.disabled = not can_buy
			var idx: int = i
			buy_btn.pressed.connect(func(): _on_buy_slot(idx))
			inner.add_child(buy_btn)

		var lock_btn := Button.new()
		lock_btn.custom_minimum_size = Vector2(0, 34)
		lock_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lock_btn.add_theme_font_size_override("font_size", 15)
		if is_sold:
			lock_btn.text = "Locked" if is_locked else "Lock"
			lock_btn.disabled = true
		else:
			lock_btn.text = "Unlock" if is_locked else "Lock"
			lock_btn.disabled = false
			var idx: int = i
			lock_btn.pressed.connect(func(): _on_toggle_lock(idx))

		card_col.add_child(panel)
		card_col.add_child(lock_btn)
		offers_grid.add_child(card_col)

func _format_stat_label(stat_key: String) -> String:
	var key := stat_key.strip_edges().to_lower()
	const CUSTOM_NAMES: Dictionary = {
		"max_hp": "Max HP",
		"hp_regen": "HP Regen",
		"life_steal": "Life Steal",
		"damage": "Damage",
		"melee_damage": "Melee Damage",
		"ranged_damage": "Ranged Damage",
		"attack_speed": "Attack Speed",
		"crit_chance": "Crit Chance",
		"range": "Range",
		"armor": "Armor",
		"dodge": "Dodge",
		"speed": "Speed"
	}
	if CUSTOM_NAMES.has(key):
		return str(CUSTOM_NAMES[key])

	var parts := key.split("_", false)
	var formatted: Array[String] = []
	for part in parts:
		if part.is_empty():
			continue
		formatted.append(part.left(1).to_upper() + part.substr(1))
	return " ".join(formatted)

func _format_offer_details(item: Dictionary) -> String:
	var lines: Array[String] = []
	if str(item.get("kind", "")) == "weapon":
		var dmg: float = float(item.get("base_damage", 10.0))
		var cd: float = float(item.get("attack_cooldown", 0.6))
		lines.append("DMG %s • %.2fs" % [_format_num(dmg), cd])

	var mods: Dictionary = item.get("stat_mods", {})
	for stat_key in mods.keys():
		var val: float = float(mods[stat_key])
		var sign_str: String = "+" if val >= 0.0 else ""
		lines.append("%s%s %s" % [sign_str, _format_num(val), _format_stat_label(str(stat_key))])

	return "\n".join(lines)

func _is_weapon_inventory_full() -> bool:
	if _player == null:
		return true
	var max_slots: int = int(_player.max_weapon_slots) if "max_weapon_slots" in _player else 6
	var current_count: int = _player.equipped_weapons.size() if "equipped_weapons" in _player else 0
	return current_count >= max_slots

func _format_num(val: float) -> String:
	if abs(val - round(val)) < 0.001:
		return str(int(round(val)))
	return "%.1f" % val

func _refresh_items_dock() -> void:
	if _bottom_items_hbox == null:
		return
	for child in _bottom_items_hbox.get_children():
		child.queue_free()

	if _bottom_items_header != null:
		_bottom_items_header.text = "Items (%d)" % _owned_items.size()
		_bottom_items_header.add_theme_font_size_override("font_size", 20)

	for i in range(_owned_items.size()):
		var it: Dictionary = _owned_items[i]
		var r_key := str(it.get("rarity", "common")).to_lower()
		var r_cfg: Dictionary = RARITY_CONFIG.get(r_key, RARITY_CONFIG["common"])
		var merge_partner := _find_item_merge_partner_index(i)
		var next_rar := _get_next_rarity(r_key)

		var item_btn := Button.new()
		item_btn.custom_minimum_size = Vector2(80, 80)
		item_btn.add_theme_stylebox_override("normal", _make_card_style(r_cfg["bg"], r_cfg["border"], 6, 2))
		item_btn.add_theme_stylebox_override("hover", _make_card_style(r_cfg["bg"].lightened(0.08), r_cfg["border"], 6, 2))
		item_btn.tooltip_text = "%s (%s) — Right-click for details" % [str(it.get("name", "Item")), str(r_cfg["label"])]

		var tex := _get_ui_icon(it)
		if tex != null:
			var center_wrap := CenterContainer.new()
			center_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var icon_rect := TextureRect.new()
			icon_rect.texture = tex
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.custom_minimum_size = Vector2(60, 60)
			icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			center_wrap.add_child(icon_rect)
			item_btn.add_child(center_wrap)
		else:
			item_btn.text = str(it.get("name", "?")).left(3)
			item_btn.add_theme_font_size_override("font_size", 16)

		if merge_partner >= 0 and next_rar != "":
			var merge_badge := Label.new()
			merge_badge.text = "MERGE"
			merge_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			merge_badge.add_theme_font_size_override("font_size", 10)
			merge_badge.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35, 1.0))
			merge_badge.position = Vector2(5, 3)
			item_btn.add_child(merge_badge)

		var idx: int = i
		var captured_btn := item_btn
		item_btn.gui_input.connect(func(ev: InputEvent): _on_item_slot_gui_input(ev, idx, captured_btn))
		_bottom_items_hbox.add_child(item_btn)

func _get_sell_refund(entry: Variant) -> int:
	var base_val: int = 12
	if typeof(entry) == TYPE_DICTIONARY:
		var d: Dictionary = entry
		if d.has("cost"):
			base_val = int(d["cost"])
		elif d.has("base_cost"):
			base_val = int(d["base_cost"])
	return max(3, int(round(float(base_val) * sell_refund_ratio)))

func _get_next_rarity(rarity_key: String) -> String:
	var idx := RARITY_ORDER.find(rarity_key.to_lower())
	if idx >= 0 and idx + 1 < RARITY_ORDER.size():
		return RARITY_ORDER[idx + 1]
	return ""

func _get_entry_match_key(entry: Variant) -> String:
	if typeof(entry) == TYPE_DICTIONARY:
		var d: Dictionary = entry
		var e_id := str(d.get("id", "")).strip_edges().to_lower()
		if e_id != "":
			return e_id
		return str(d.get("name", "")).strip_edges().to_lower()
	elif entry != null and "weapon_name" in entry:
		return str(entry.weapon_name).strip_edges().to_lower()
	return ""

func _get_entry_rarity_key(entry: Variant) -> String:
	if typeof(entry) == TYPE_DICTIONARY:
		return str(entry.get("rarity", "common")).to_lower()
	return "common"

func _find_merge_partner_index(slot_index: int) -> int:
	if _player == null or not ("equipped_weapons" in _player):
		return -1
	var equipped: Array = _player.equipped_weapons
	if slot_index < 0 or slot_index >= equipped.size():
		return -1

	var target_w: Variant = equipped[slot_index]
	var target_key := _get_entry_match_key(target_w)
	var target_rar := _get_entry_rarity_key(target_w)
	if target_key == "" or _get_next_rarity(target_rar) == "":
		return -1

	for i in range(equipped.size()):
		if i == slot_index:
			continue
		var other_w: Variant = equipped[i]
		if _get_entry_match_key(other_w) == target_key and _get_entry_rarity_key(other_w) == target_rar:
			return i
	return -1

func _find_item_merge_partner_index(item_index: int) -> int:
	if item_index < 0 or item_index >= _owned_items.size():
		return -1
	var target_it: Dictionary = _owned_items[item_index]
	var target_key := _get_entry_match_key(target_it)
	var target_rar := _get_entry_rarity_key(target_it)
	if target_key == "" or _get_next_rarity(target_rar) == "":
		return -1

	for i in range(_owned_items.size()):
		if i == item_index:
			continue
		var other_it: Dictionary = _owned_items[i]
		if _get_entry_match_key(other_it) == target_key and _get_entry_rarity_key(other_it) == target_rar:
			return i
	return -1

func _find_catalog_weapon_template(weapon_entry: Variant) -> Dictionary:
	var target_key := _get_entry_match_key(weapon_entry)
	for tpl in _get_weapon_catalog():
		if _get_entry_match_key(tpl) == target_key:
			return tpl.duplicate(true)
	if typeof(weapon_entry) == TYPE_DICTIONARY:
		return (weapon_entry as Dictionary).duplicate(true)
	return {}

func _find_catalog_item_template(item_entry: Dictionary) -> Dictionary:
	var target_key := _get_entry_match_key(item_entry)
	for tpl in _get_item_catalog():
		if _get_entry_match_key(tpl) == target_key:
			return tpl.duplicate(true)
	return item_entry.duplicate(true)

func _merge_weapon_at_index(slot_index: int) -> bool:
	if _player == null or not is_instance_valid(_player) or not ("equipped_weapons" in _player):
		return false
	var equipped: Array = _player.equipped_weapons
	if slot_index < 0 or slot_index >= equipped.size():
		return false

	var partner_idx := _find_merge_partner_index(slot_index)
	if partner_idx < 0:
		return false

	var current_w: Variant = equipped[slot_index]
	var partner_w: Variant = equipped[partner_idx]
	var current_rar := _get_entry_rarity_key(current_w)
	var next_rar := _get_next_rarity(current_rar)
	if next_rar == "":
		return false

	var tpl := _find_catalog_weapon_template(current_w)
	if tpl.is_empty():
		return false

	if _player.has_method("modify_stat"):
		for w_old in [current_w, partner_w]:
			if typeof(w_old) == TYPE_DICTIONARY:
				var old_mods: Dictionary = (w_old as Dictionary).get("stat_mods", {})
				for sk in old_mods.keys():
					_player.modify_stat(str(sk), -float(old_mods[sk]))

	var upgraded := _apply_rarity_scaling(tpl, next_rar)

	if _player.has_method("modify_stat"):
		var new_mods: Dictionary = upgraded.get("stat_mods", {})
		for sk in new_mods.keys():
			_player.modify_stat(str(sk), float(new_mods[sk]))

	var first_remove := maxi(slot_index, partner_idx)
	var second_remove := mini(slot_index, partner_idx)
	equipped.remove_at(first_remove)
	equipped[second_remove] = upgraded

	if _player.has_method("refresh_equipped_weapons"):
		_player.refresh_equipped_weapons()
	if _player.has_signal("weapons_changed"):
		_player.weapons_changed.emit()

	_refresh_all()
	return true

func _merge_item_at_index(item_index: int) -> bool:
	if _player == null or not is_instance_valid(_player):
		return false
	if item_index < 0 or item_index >= _owned_items.size():
		return false

	var partner_idx := _find_item_merge_partner_index(item_index)
	if partner_idx < 0:
		return false

	var current_it: Dictionary = _owned_items[item_index]
	var partner_it: Dictionary = _owned_items[partner_idx]
	var current_rar := _get_entry_rarity_key(current_it)
	var next_rar := _get_next_rarity(current_rar)
	if next_rar == "":
		return false

	var tpl := _find_catalog_item_template(current_it)
	var upgraded := _apply_rarity_scaling(tpl, next_rar)

	if _player.has_method("modify_stat"):
		for old_it in [current_it, partner_it]:
			var old_mods: Dictionary = old_it.get("stat_mods", {})
			for sk in old_mods.keys():
				_player.modify_stat(str(sk), -float(old_mods[sk]))

		var new_mods: Dictionary = upgraded.get("stat_mods", {})
		for sk in new_mods.keys():
			_player.modify_stat(str(sk), float(new_mods[sk]))

	var first_remove := maxi(item_index, partner_idx)
	var second_remove := mini(item_index, partner_idx)
	_owned_items.remove_at(first_remove)
	_owned_items[second_remove] = upgraded
	_sync_player_wearables()

	_refresh_all()
	return true

func _on_weapon_slot_gui_input(event: InputEvent, slot_index: int, anchor_ctrl: Control) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed:
		return

	if mb.button_index == MOUSE_BUTTON_RIGHT:
		_open_inspect_popup("weapon", slot_index, anchor_ctrl)

func _on_item_slot_gui_input(event: InputEvent, item_index: int, anchor_ctrl: Control) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed:
		return

	if mb.button_index == MOUSE_BUTTON_RIGHT:
		_open_inspect_popup("item", item_index, anchor_ctrl)

func _sell_weapon_at_index(slot_index: int) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if not ("equipped_weapons" in _player):
		return
	var equipped: Array = _player.equipped_weapons
	if slot_index < 0 or slot_index >= equipped.size():
		return

	var removed_entry: Variant = equipped[slot_index]
	var refund: int = _get_sell_refund(removed_entry)

	if _player.has_method("unequip_weapon"):
		_player.unequip_weapon(slot_index)
	else:
		equipped.remove_at(slot_index)
		if _player.has_method("refresh_equipped_weapons"):
			_player.refresh_equipped_weapons()
		if _player.has_signal("weapons_changed"):
			_player.weapons_changed.emit()

	if _player.has_method("gain_coins"):
		_player.gain_coins(refund)
	elif "coins" in _player:
		_player.coins = int(_player.coins) + refund
		if _player.has_signal("coins_changed"):
			_player.coins_changed.emit(_player.coins)

	_refresh_all()

func _sell_item_at_index(item_index: int) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if item_index < 0 or item_index >= _owned_items.size():
		return

	var removed_item: Dictionary = _owned_items[item_index]
	var refund: int = _get_sell_refund(removed_item)

	var mods: Dictionary = removed_item.get("stat_mods", {})
	if _player.has_method("modify_stat"):
		for stat_key in mods.keys():
			_player.modify_stat(str(stat_key), -float(mods[stat_key]))

	_owned_items.remove_at(item_index)
	_sync_player_wearables()

	if _player.has_method("gain_coins"):
		_player.gain_coins(refund)
	elif "coins" in _player:
		_player.coins = int(_player.coins) + refund
		if _player.has_signal("coins_changed"):
			_player.coins_changed.emit(_player.coins)

	_refresh_all()

func _ensure_inspect_popup() -> void:
	if _inspect_backdrop == null or not is_instance_valid(_inspect_backdrop):
		_inspect_backdrop = ColorRect.new()
		_inspect_backdrop.name = "InspectBackdrop"
		_inspect_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_inspect_backdrop.color = Color(0.0, 0.0, 0.0, 0.25)
		_inspect_backdrop.visible = false
		_inspect_backdrop.z_index = 40
		_inspect_backdrop.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
				_close_inspect_popup()
		)
		add_child(_inspect_backdrop)

	if _inspect_popup == null or not is_instance_valid(_inspect_popup):
		_inspect_popup = PanelContainer.new()
		_inspect_popup.name = "InspectPopup"
		_inspect_popup.visible = false
		_inspect_popup.z_index = 41
		_inspect_popup.custom_minimum_size = Vector2(310, 0)
		add_child(_inspect_popup)

func _close_inspect_popup() -> void:
	if _inspect_popup != null and is_instance_valid(_inspect_popup):
		_inspect_popup.visible = false
	if _inspect_backdrop != null and is_instance_valid(_inspect_backdrop):
		_inspect_backdrop.visible = false

func _open_inspect_popup(kind: String, index: int, anchor_ctrl: Control) -> void:
	_ensure_inspect_popup()

	var entry: Dictionary = {}
	var can_combine: bool = false
	var next_rar: String = ""

	if kind == "weapon":
		if _player == null or not ("equipped_weapons" in _player):
			return
		var equipped: Array = _player.equipped_weapons
		if index < 0 or index >= equipped.size():
			return
		var raw = equipped[index]
		entry = raw if typeof(raw) == TYPE_DICTIONARY else {"name": str(raw)}
		can_combine = _find_merge_partner_index(index) >= 0
		next_rar = _get_next_rarity(_get_entry_rarity_key(entry))
	else:
		if index < 0 or index >= _owned_items.size():
			return
		entry = _owned_items[index]
		can_combine = _find_item_merge_partner_index(index) >= 0
		next_rar = _get_next_rarity(_get_entry_rarity_key(entry))

	for child in _inspect_popup.get_children():
		child.queue_free()

	var r_key := _get_entry_rarity_key(entry)
	var r_cfg: Dictionary = RARITY_CONFIG.get(r_key, RARITY_CONFIG["common"])
	var border_col: Color = r_cfg.get("border", Color(0.32, 0.62, 0.92, 1.0))
	var popup_bg := Color(0.08, 0.11, 0.15, 0.98)

	var sb := _make_card_style(popup_bg, border_col, 10, 2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	_inspect_popup.add_theme_stylebox_override("panel", sb)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	_inspect_popup.add_child(root_vbox)

	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header_hbox)

	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(68, 68)
	icon_box.add_theme_stylebox_override("panel", _make_card_style(r_cfg["bg"], border_col, 8, 2))
	var tex := _get_ui_icon(entry)
	if tex != null:
		var icon_rect := TextureRect.new()
		icon_rect.texture = tex
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.custom_minimum_size = Vector2(52, 52)
		icon_box.add_child(icon_rect)
	header_hbox.add_child(icon_box)

	var title_vbox := VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	title_vbox.add_theme_constant_override("separation", 2)

	var roman_str: String = str(r_cfg.get("roman", "I"))
	var display_name: String = str(entry.get("name", "Unknown"))
	if roman_str != "I":
		display_name = "%s %s" % [display_name, roman_str]

	var name_lbl := Label.new()
	name_lbl.text = display_name
	name_lbl.add_theme_font_size_override("font_size", 20)
	name_lbl.add_theme_color_override("font_color", r_cfg["text"])
	title_vbox.add_child(name_lbl)

	var sub_lbl := Label.new()
	var sub_kind := "Weapon" if kind == "weapon" else "Item"
	var role_extra := str(entry.get("role_label", ""))
	if role_extra != "":
		sub_lbl.text = "%s • %s" % [str(r_cfg["label"]), role_extra.capitalize()]
	else:
		sub_lbl.text = "%s • %s" % [str(r_cfg["label"]), sub_kind]
	sub_lbl.add_theme_font_size_override("font_size", 14)
	sub_lbl.add_theme_color_override("font_color", Color(0.82, 0.78, 0.56, 1.0))
	title_vbox.add_child(sub_lbl)

	header_hbox.add_child(title_vbox)

	var stats_vbox := VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 4)
	root_vbox.add_child(stats_vbox)

	if kind == "weapon":
		var base_dmg: float = float(entry.get("base_damage", 10.0))
		var w_type: String = str(entry.get("weapon_type", "ranged")).to_lower()
		var p_stats: Dictionary = _player.stats if (_player != null and "stats" in _player) else {}
		var dmg_pct: float = float(p_stats.get("damage", 0.0))
		var spec_bonus: float = float(p_stats.get("melee_damage" if w_type == "melee" else "ranged_damage", 0.0))
		var eff_dmg: float = maxf(1.0, (base_dmg + spec_bonus) * maxf(0.1, 1.0 + dmg_pct / 100.0))

		var crit_ch: float = clampf(float(p_stats.get("crit_chance", 0.0)), 0.0, 100.0)
		var base_cd: float = float(entry.get("attack_cooldown", 0.6))
		var atk_spd: float = float(p_stats.get("attack_speed", 0.0))
		var eff_cd: float = maxf(0.05, base_cd / maxf(0.25, 1.0 + atk_spd / 100.0))

		var base_rng: float = float(entry.get("attack_range", 250.0))
		var eff_rng: float = maxf(60.0, base_rng + float(p_stats.get("range", 0.0)))
		var kb_val: float = float(entry.get("knockback_force", 180.0))
		var pierce_val: int = int(entry.get("pierce_count", 0))

		_add_popup_stat_line(stats_vbox, "Damage:", "%s | %s" % [_format_num(eff_dmg), _format_num(base_dmg)],
			Color(0.35, 0.90, 0.45, 1.0) if eff_dmg > base_dmg + 0.05 else Color(0.92, 0.94, 0.96, 1.0))
		_add_popup_stat_line(stats_vbox, "Critical:", "x1.5 (%s%% chance)" % _format_num(crit_ch), Color(0.92, 0.94, 0.96, 1.0))
		_add_popup_stat_line(stats_vbox, "Cooldown:", "%.2fs" % eff_cd,
			Color(0.35, 0.90, 0.45, 1.0) if eff_cd < base_cd - 0.005 else Color(0.92, 0.94, 0.96, 1.0))
		_add_popup_stat_line(stats_vbox, "Knockback:", _format_num(kb_val), Color(0.92, 0.94, 0.96, 1.0))
		_add_popup_stat_line(stats_vbox, "Range:", "%s | %s (%s)" % [_format_num(eff_rng), _format_num(base_rng), w_type.capitalize()],
			Color(0.35, 0.90, 0.45, 1.0) if eff_rng > base_rng + 0.5 else Color(0.92, 0.94, 0.96, 1.0))
		if pierce_val > 0:
			_add_popup_stat_line(stats_vbox, "Piercing:", "+%d" % pierce_val, Color(0.45, 0.82, 1.0, 1.0))

	var mods: Dictionary = entry.get("stat_mods", {})
	for stat_key in mods.keys():
		var val: float = float(mods[stat_key])
		var sign_str: String = "+" if val >= 0.0 else ""
		var col := Color(0.35, 0.90, 0.45, 1.0) if val >= 0.0 else Color(0.95, 0.38, 0.38, 1.0)
		_add_popup_stat_line(stats_vbox, "%s%s" % [sign_str, _format_num(val)], _format_stat_label(str(stat_key)), col, true)

	var btns_vbox := VBoxContainer.new()
	btns_vbox.add_theme_constant_override("separation", 6)
	root_vbox.add_child(btns_vbox)

	var combine_btn := Button.new()
	combine_btn.custom_minimum_size = Vector2(0, 38)
	combine_btn.add_theme_font_size_override("font_size", 17)
	if can_combine and next_rar != "":
		var next_lbl: String = str(RARITY_CONFIG.get(next_rar, {}).get("label", next_rar.capitalize()))
		combine_btn.text = "Combine (→ %s)" % next_lbl
		combine_btn.disabled = false
	else:
		combine_btn.text = "Combine"
		combine_btn.disabled = true

	var captured_kind := kind
	var captured_idx := index
	combine_btn.pressed.connect(func():
		_close_inspect_popup()
		if captured_kind == "weapon":
			_merge_weapon_at_index(captured_idx)
		else:
			_merge_item_at_index(captured_idx)
	)
	btns_vbox.add_child(combine_btn)

	var refund: int = _get_sell_refund(entry)
	var sell_btn := Button.new()
	sell_btn.custom_minimum_size = Vector2(0, 38)
	sell_btn.add_theme_font_size_override("font_size", 17)
	sell_btn.text = "Sell (+%d)" % refund
	sell_btn.pressed.connect(func():
		_close_inspect_popup()
		if captured_kind == "weapon":
			_sell_weapon_at_index(captured_idx)
		else:
			_sell_item_at_index(captured_idx)
	)
	btns_vbox.add_child(sell_btn)

	var cancel_btn := Button.new()
	cancel_btn.custom_minimum_size = Vector2(0, 38)
	cancel_btn.add_theme_font_size_override("font_size", 17)
	cancel_btn.text = "Cancel"
	cancel_btn.pressed.connect(_close_inspect_popup)
	btns_vbox.add_child(cancel_btn)

	_inspect_backdrop.visible = true
	_inspect_popup.visible = true
	_inspect_popup.reset_size()
	call_deferred("_position_inspect_popup", anchor_ctrl)

func _add_popup_stat_line(parent: VBoxContainer, left_txt: String, right_txt: String, val_color: Color, swap_accent: bool = false) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var l1 := Label.new()
	l1.text = left_txt
	l1.add_theme_font_size_override("font_size", 15)
	l1.add_theme_color_override("font_color", val_color if swap_accent else Color(0.84, 0.80, 0.62, 1.0))
	row.add_child(l1)

	var l2 := Label.new()
	l2.text = right_txt
	l2.add_theme_font_size_override("font_size", 15)
	l2.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96, 1.0) if swap_accent else val_color)
	row.add_child(l2)

	parent.add_child(row)

func _position_inspect_popup(anchor_ctrl: Control) -> void:
	if _inspect_popup == null or not is_instance_valid(_inspect_popup) or not _inspect_popup.visible:
		return
	var vp_size := get_viewport().get_visible_rect().size
	var pop_size := _inspect_popup.size
	if pop_size.x < 10.0:
		pop_size = _inspect_popup.get_combined_minimum_size()

	var target_pos := (vp_size - pop_size) * 0.5
	if anchor_ctrl != null and is_instance_valid(anchor_ctrl):
		var rect := anchor_ctrl.get_global_rect()
		target_pos.x = rect.position.x + (rect.size.x - pop_size.x) * 0.5
		target_pos.y = rect.position.y - pop_size.y - 10.0

	target_pos.x = clampf(target_pos.x, 16.0, maxf(16.0, vp_size.x - pop_size.x - 16.0))
	target_pos.y = clampf(target_pos.y, 16.0, maxf(16.0, vp_size.y - pop_size.y - 16.0))
	_inspect_popup.position = target_pos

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
		weapons_header_label.add_theme_font_size_override("font_size", 20)

	for i in range(max_slots):
		var slot_btn := Button.new()
		slot_btn.custom_minimum_size = Vector2(88, 88)
		if i < equipped.size():
			slot_btn.disabled = false
			var w = equipped[i]
			var w_name: String = "Weapon %d" % (i + 1)
			var r_key: String = _get_entry_rarity_key(w)
			var tex: Texture2D = null
			if typeof(w) == TYPE_DICTIONARY:
				w_name = str(w.get("name", "Weapon"))
				tex = _get_ui_icon(w)
			elif w != null and "weapon_name" in w:
				w_name = str(w.weapon_name)

			var r_cfg: Dictionary = RARITY_CONFIG.get(r_key, RARITY_CONFIG["common"])
			var merge_partner := _find_merge_partner_index(i)
			var next_rar := _get_next_rarity(r_key)

			slot_btn.add_theme_stylebox_override("normal", _make_card_style(r_cfg["bg"], r_cfg["border"], 6, 2))
			slot_btn.add_theme_stylebox_override("hover", _make_card_style(r_cfg["bg"].lightened(0.08), r_cfg["border"], 6, 2))
			slot_btn.tooltip_text = "%s (%s) — Right-click for options" % [w_name, str(r_cfg["label"])]

			if tex != null:
				var center_wrap := CenterContainer.new()
				center_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var icon_rect := TextureRect.new()
				icon_rect.texture = tex
				icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon_rect.custom_minimum_size = Vector2(68, 68)
				icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
				center_wrap.add_child(icon_rect)
				slot_btn.add_child(center_wrap)
			else:
				slot_btn.text = w_name.left(3)
				slot_btn.add_theme_font_size_override("font_size", 16)

			if merge_partner >= 0 and next_rar != "":
				var merge_badge := Label.new()
				merge_badge.text = "MERGE"
				merge_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
				merge_badge.add_theme_font_size_override("font_size", 11)
				merge_badge.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35, 1.0))
				merge_badge.position = Vector2(5, 3)
				slot_btn.add_child(merge_badge)

			var idx: int = i
			var captured_slot := slot_btn
			slot_btn.gui_input.connect(func(ev: InputEvent): _on_weapon_slot_gui_input(ev, idx, captured_slot))
		else:
			slot_btn.disabled = true
			slot_btn.text = ""
		weapons_hbox.add_child(slot_btn)

func _refresh_stats_panel() -> void:
	_style_stats_panel()
	if stats_list_vbox == null or _player == null or not ("stats" in _player):
		return

	if _stat_icon_textures.is_empty():
		_load_stat_icons()

	stats_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_list_vbox.add_theme_constant_override("separation", 8)

	for child in stats_list_vbox.get_children():
		child.queue_free()

	var header := Label.new()
	header.text = "Stats"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 24)
	stats_list_vbox.add_child(header)

	var icon_px := float(maxi(16, stat_icon_size))
	var p_stats: Dictionary = _player.stats
	for entry in STAT_LABELS:
		var key: String = str(entry["key"])
		var label_txt: String = str(entry["label"])
		var unit_txt: String = str(entry["unit"])
		var raw_val: float = float(p_stats.get(key, 0.0))
		var base_val: float = float(BASE_STATS.get(key, 0.0))

		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)

		var icon_tex := _stat_icon_textures.get(key, null) as Texture2D
		if icon_tex != null:
			var icon_rect := TextureRect.new()
			icon_rect.texture = icon_tex
			icon_rect.custom_minimum_size = Vector2(icon_px, icon_px)
			icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			row.add_child(icon_rect)

		var name_lbl := Label.new()
		name_lbl.text = "%s%s" % ["% " if unit_txt == "%" else "", label_txt]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 16)

		var val_lbl := Label.new()
		val_lbl.text = _format_num(raw_val)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val_lbl.add_theme_font_size_override("font_size", 16)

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
		_owned_items.append(item.duplicate(true))
		var mods: Dictionary = item.get("stat_mods", {})
		if _player.has_method("modify_stat"):
			for stat_key in mods.keys():
				_player.modify_stat(str(stat_key), float(mods[stat_key]))
		_sync_player_wearables()

	_slots[slot_index]["sold"] = true
	_slots[slot_index]["locked"] = false
	_refresh_all()

func _on_reroll_pressed() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_close_inspect_popup()
	var r_cost: int = _get_reroll_cost()
	if _player.has_method("spend_coins") and _player.spend_coins(r_cost):
		_rerolls_used += 1
		_roll_unlocked_slots(false)
		_refresh_all()

func _on_player_coins_changed(_new_coins: int) -> void:
	if visible:
		_refresh_all()

func _on_go_pressed() -> void:
	_close_inspect_popup()
	for i in range(_slots.size()):
		if bool(_slots[i].get("sold", false)):
			_slots[i] = _make_random_offer("" if _category_filter == "all" else _category_filter)

	visible = false
	shop_closed.emit()

	if _hud == null or not is_instance_valid(_hud):
		_bind_nodes()
	if _hud != null and _hud.has_method("start_next_wave"):
		_hud.start_next_wave()
	else:
		get_tree().paused = false
