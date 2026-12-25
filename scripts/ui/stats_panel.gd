class_name StatsPanel
extends PanelContainer

const STAT_ICON_SHEET_PATH := "res://assets/ui/stats_icons.png"
const STAT_SINGLE_ICONS_DIR := "res://assets/ui/stats/"
const STAT_GRID_COLS: int = 3
const STAT_GRID_ROWS: int = 4

@export var stat_icons_sheet: Texture2D = null
@export var stat_icon_size: int = 28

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

var _list_vbox: VBoxContainer = null
var _icon_textures: Dictionary = {}
var _player: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(280, 0)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.12, 0.14, 0.96)
	sb.border_color = Color(0.24, 0.27, 0.32, 1.0)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	add_theme_stylebox_override("panel", sb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_vbox)

	_load_icons()
	visibility_changed.connect(func(): if is_visible_in_tree(): refresh())
	call_deferred("refresh")

func _load_icons() -> void:
	_icon_textures.clear()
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

	var cell_w := float(sheet_tex.get_width()) / float(STAT_GRID_COLS) if sheet_tex != null else 0.0
	var cell_h := float(sheet_tex.get_height()) / float(STAT_GRID_ROWS) if sheet_tex != null else 0.0

	for i in range(STAT_LABELS.size()):
		var key: String = str(STAT_LABELS[i]["key"])
		var single_path := STAT_SINGLE_ICONS_DIR + key + ".png"
		if ResourceLoader.exists(single_path):
			var single_tex := load(single_path) as Texture2D
			if single_tex != null:
				_icon_textures[key] = single_tex
				continue

		if sheet_tex != null and cell_w > 0.0 and cell_h > 0.0:
			var col := i % STAT_GRID_COLS
			var row := int(floor(float(i) / float(STAT_GRID_COLS)))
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
			_icon_textures[key] = atlas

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

func _format_num(val: float) -> String:
	if abs(val - round(val)) < 0.001:
		return str(int(round(val)))
	return "%.1f" % val

func refresh() -> void:
	if _list_vbox == null:
		return
	if _player == null or not is_instance_valid(_player):
		if get_tree() != null:
			_player = get_tree().get_first_node_in_group("player")
	if _player == null or not ("stats" in _player):
		return

	if _icon_textures.is_empty():
		_load_icons()

	for child in _list_vbox.get_children():
		child.queue_free()

	var header := Label.new()
	header.text = "Stats"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 24)
	_list_vbox.add_child(header)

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

		var icon_tex := _icon_textures.get(key, null) as Texture2D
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
		_list_vbox.add_child(row)
