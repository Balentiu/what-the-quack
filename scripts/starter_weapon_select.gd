extends CanvasLayer

signal starter_weapon_chosen(weapon_data: Dictionary)

@export_dir var weapons_dir: String = "res://resources/weapons"
@export var weapon_resources: Array[WeaponData] = []
@export var starter_weapon_ids: Array[String] = ["watergun", "reed_stick", "shell_hammer", "pond_harpoon"]

var title_label: Label = null
var subtitle_label: Label = null
var choices_hbox: HBoxContainer = null

var _player: Node = null
var _choices: Array[Dictionary] = []

func _load_starter_options_from_resources() -> Array[Dictionary]:
	var loaded: Array[Resource] = []
	for entry in weapon_resources:
		if entry is Resource:
			loaded.append(entry)

	if not weapons_dir.is_empty() and DirAccess.dir_exists_absolute(weapons_dir):
		var dir := DirAccess.open(weapons_dir)
		if dir != null:
			dir.list_dir_begin()
			var file_name := dir.get_next()
			while file_name != "":
				if not dir.current_is_dir():
					var clean_name := file_name.trim_suffix(".remap")
					if clean_name.ends_with(".tres") or clean_name.ends_with(".res"):
						var res := load(weapons_dir.path_join(clean_name))
						if res is Resource:
							loaded.append(res)
				file_name = dir.get_next()
			dir.list_dir_end()

	var by_id: Dictionary = {}
	var all_weapons: Array[Dictionary] = []
	for res in loaded:
		if res is WeaponData:
			var d := (res as WeaponData).to_dict()
			if "icon" in res and res.icon != null:
				d["icon"] = res.icon
			var wid := str(d.get("id", "")).strip_edges()
			if wid != "" and not by_id.has(wid):
				by_id[wid] = d
				all_weapons.append(d)

	if all_weapons.is_empty():
		return []

	var ordered: Array[Dictionary] = []
	for wanted_id in starter_weapon_ids:
		if by_id.has(wanted_id):
			ordered.append((by_id[wanted_id] as Dictionary).duplicate(true))

	return ordered if not ordered.is_empty() else all_weapons

func _get_default_starter_options() -> Array[Dictionary]:
	var from_res := _load_starter_options_from_resources()
	if not from_res.is_empty():
		return from_res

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
			"base_damage": 10.0,
			"attack_cooldown": 0.62,
			"attack_range": 420.0,
			"weapon_scene": weapon_scene_res,
			"use_watergun_node": true,
			"texture": watergun_tex,
			"stat_mods": {}
		},
		{
			"id": "reed_stick",
			"kind": "weapon",
			"name": "Reed Stick",
			"weapon_type": "melee",
			"melee_style": "thrust",
			"role_label": "MELEE • THRUST",
			"base_damage": 16.0,
			"attack_cooldown": 0.55,
			"attack_range": 275.0,
			"sprite_size": 74.0,
			"melee_hit_radius": 235.0,
			"melee_width": 44.0,
			"knockback_force": 220.0,
			"weapon_scene": weapon_scene_res,
			"use_watergun_node": false,
			"texture": reed_tex,
			"stat_mods": {"melee_damage": 1.0}
		},
		{
			"id": "shell_hammer",
			"kind": "weapon",
			"name": "Shell Hammer",
			"weapon_type": "melee",
			"melee_style": "sweep",
			"role_label": "MELEE • SWEEP",
			"base_damage": 26.0,
			"attack_cooldown": 1.00,
			"attack_range": 275.0,
			"sprite_size": 74.0,
			"melee_hit_radius": 225.0,
			"melee_width": 96.0,
			"knockback_force": 360.0,
			"weapon_scene": weapon_scene_res,
			"use_watergun_node": false,
			"texture": hammer_tex,
			"stat_mods": {"armor": 1.0}
		},
		{
			"id": "pond_harpoon",
			"kind": "weapon",
			"name": "Pond Harpoon",
			"weapon_type": "ranged",
			"role_label": "RANGED • PIERCE",
			"base_damage": 17.0,
			"attack_cooldown": 0.88,
			"attack_range": 480.0,
			"pierce_count": 2,
			"sprite_size": 74.0,
			"throw_weapon_sprite": true,
			"weapon_scene": weapon_scene_res,
			"texture": harpoon_tex,
			"stat_mods": {"ranged_damage": 1.0}
		}
	]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_ensure_layout()

func _ensure_layout() -> void:
	var bg := get_node_or_null("Background") as ColorRect
	if bg == null:
		bg = find_child("*Background*", true, false) as ColorRect
	if bg == null:
		bg = ColorRect.new()
		bg.name = "Background"
		add_child(bg)
		move_child(bg, 0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.07, 0.14, 0.90)

	var center := get_node_or_null("CenterContainer") as Control
	if center == null:
		center = find_child("*Center*", true, false) as Control
	if center == null:
		center = CenterContainer.new()
		center.name = "CenterContainer"
		add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var main_vbox := center.find_child("*VBox*", true, false) as VBoxContainer
	if main_vbox == null:
		main_vbox = VBoxContainer.new()
		main_vbox.name = "MainVBox"
		center.add_child(main_vbox)
	main_vbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	main_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main_vbox.add_theme_constant_override("separation", 14)

	if title_label == null:
		title_label = main_vbox.find_child("*Title*", true, false) as Label
	if title_label == null:
		title_label = Label.new()
		title_label.name = "TitleLabel"
		main_vbox.add_child(title_label)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	if subtitle_label == null:
		subtitle_label = main_vbox.find_child("*Subtitle*", true, false) as Label
	if subtitle_label == null:
		subtitle_label = Label.new()
		subtitle_label.name = "SubtitleLabel"
		main_vbox.add_child(subtitle_label)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	if choices_hbox == null:
		choices_hbox = main_vbox.find_child("*HBox*", true, false) as HBoxContainer
	if choices_hbox == null:
		choices_hbox = main_vbox.find_child("*Choices*", true, false) as HBoxContainer
	if choices_hbox == null:
		choices_hbox = HBoxContainer.new()
		choices_hbox.name = "ChoicesHBox"
		main_vbox.add_child(choices_hbox)
	choices_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	choices_hbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	choices_hbox.size_flags_vertical = Control.SIZE_FILL
	choices_hbox.add_theme_constant_override("separation", 18)

func open_starter_selection(player: Node, custom_options: Array[Dictionary] = []) -> void:
	_player = player
	_ensure_layout()

	_choices.clear()
	var source_list: Array[Dictionary] = custom_options if not custom_options.is_empty() else _get_default_starter_options()
	for opt in source_list:
		_choices.append(opt.duplicate(true))

	if title_label:
		title_label.text = "CHOOSE YOUR STARTING WEAPON"
	if subtitle_label:
		subtitle_label.text = "Free starter slot (1 / 6) — Pick your playstyle"

	_rebuild_buttons()
	get_tree().paused = true
	visible = true

func _format_weapon_stats(opt: Dictionary) -> String:
	var lines: Array[String] = []
	var dmg: float = float(opt.get("base_damage", 10.0))
	var cd: float = float(opt.get("attack_cooldown", 0.6))
	var rng: float = float(opt.get("attack_range", 200.0))

	lines.append("DMG: %s" % str(int(round(dmg))))
	lines.append("CD: %.2fs" % cd)
	lines.append("Range: %d" % int(round(rng)))

	var pierce: int = int(opt.get("pierce_count", 0))
	if pierce > 0:
		lines.append("Pierce: +%d" % pierce)

	var kb: float = float(opt.get("knockback_force", 0.0))
	if kb >= 250.0:
		lines.append("Heavy Knockback")

	var mods: Dictionary = opt.get("stat_mods", {})
	for stat_key in mods.keys():
		var val: float = float(mods[stat_key])
		var sign_str: String = "+" if val >= 0.0 else ""
		var num_str: String = str(int(round(val))) if absf(val - round(val)) < 0.001 else ("%.1f" % val)
		lines.append("%s%s %s" % [sign_str, num_str, _format_stat_label(str(stat_key))])

	return "\n".join(lines)

func _rebuild_buttons() -> void:
	if choices_hbox == null:
		return

	for child in choices_hbox.get_children():
		child.queue_free()

	for i in range(_choices.size()):
		var opt: Dictionary = _choices[i]
		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(180, 0)
		card.size_flags_horizontal = Control.SIZE_FILL
		card.size_flags_vertical = Control.SIZE_FILL
		card.add_theme_constant_override("separation", 6)

		var role_txt := str(opt.get("role_label", "")).strip_edges()
		if role_txt == "":
			var w_type := str(opt.get("weapon_type", "WEAPON")).to_upper()
			var m_style := str(opt.get("melee_style", "")).to_upper()
			role_txt = ("%s • %s" % [w_type, m_style]) if (w_type == "MELEE" and m_style != "") else w_type

		var role_lbl := Label.new()
		role_lbl.text = role_txt
		role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		role_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		role_lbl.custom_minimum_size = Vector2(0, 22)
		role_lbl.add_theme_font_size_override("font_size", 12)
		card.add_child(role_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180, 145)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		var w_name: String = str(opt.get("name", "Weapon"))
		var tex = opt.get("icon", null)
		if not (tex is Texture2D):
			tex = opt.get("texture", null)
		if tex is Texture2D:
			var icon_rect := TextureRect.new()
			icon_rect.texture = tex
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.custom_minimum_size = Vector2(76, 76)
			icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

			var inner := VBoxContainer.new()
			inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inner.alignment = BoxContainer.ALIGNMENT_CENTER
			inner.add_theme_constant_override("separation", 4)

			var name_in_btn := Label.new()
			name_in_btn.text = w_name
			name_in_btn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			name_in_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE

			inner.add_child(icon_rect)
			inner.add_child(name_in_btn)

			var center_in_btn := CenterContainer.new()
			center_in_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			center_in_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			center_in_btn.add_child(inner)
			btn.add_child(center_in_btn)
		else:
			btn.text = "%s\n(FREE)" % w_name

		var idx: int = i
		btn.pressed.connect(func(): _on_choice_pressed(idx))
		card.add_child(btn)

		var stats_lbl := Label.new()
		stats_lbl.text = _format_weapon_stats(opt)
		stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stats_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		stats_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stats_lbl.add_theme_font_size_override("font_size", 13)
		card.add_child(stats_lbl)

		choices_hbox.add_child(card)

func _on_choice_pressed(index: int) -> void:
	if index < 0 or index >= _choices.size():
		return

	var chosen: Dictionary = _choices[index].duplicate(true)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")

	if _player != null and _player.has_method("equip_weapon"):
		_player.equip_weapon(chosen)

	visible = false
	get_tree().paused = false
	starter_weapon_chosen.emit(chosen)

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
