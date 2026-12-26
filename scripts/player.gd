extends CharacterBody2D

@export_group("Movement Stats")
@export var speed: float = 500.0
@export var base_speed: float = 500.0
@export var max_hp: float = 100.0
@export var invuln_time: float = 0.6
@export var xp_to_next_level: int = 30

var current_xp: int = 0
var level: int = 1
var pending_level_ups: int = 0
var coins: int = 0
var current_hp: float
var is_invulnerable: bool = false
var max_weapon_slots: int = 6
var equipped_weapons: Array[Dictionary] = []
var _spawned_weapon_nodes: Array[Node] = []

var stats: Dictionary = {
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

var _regen_timer: float = 0.0
var _shake_tween: Tween = null
var _wearable_slots: Dictionary = {}
var _base_hat_tex: Texture2D = null
var _base_acc_tex: Texture2D = null

signal hp_changed(current: float, max_val: float)
signal xp_changed(current_xp: int, xp_to_next: int, level: int)
signal coins_changed(new_coins: int)
signal stats_changed
signal weapons_changed

@export_group("Up-Down Animation")
@export var idle_bounce_speed: float = 7.0
@export var idle_squash: float = 0.15
@export var move_bounce_speed: float = 12.0
@export var move_squash: float = 0.3
@export var jump_height: float = 9.0
@export var leg_swing_amount: float = 12.0

var anim_time: float = 0.0
var current_facing: float = 1.0

@onready var visuals: Node2D = $Visuals
@onready var duck_body: Sprite2D = $Visuals/DuckBody
@onready var hat_slot: Sprite2D = $Visuals/HatSlot
@onready var accessory_slot: Sprite2D = $Visuals/AccessorySlot
@onready var water_trail: GPUParticles2D = $WaterTrail
@onready var left_foot: Sprite2D = $Visuals/LeftFoot
@onready var right_foot: Sprite2D = $Visuals/RightFoot
@onready var weapon_slots_root: Node = get_node_or_null("WeaponSlots")
var left_foot_start_x: float = 0.0
var right_foot_start_x: float = 0.0

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	stats["max_hp"] = max_hp
	current_hp = max_hp
	speed = base_speed
	if left_foot:
		left_foot_start_x = left_foot.position.x
	if right_foot:
		right_foot_start_x = right_foot.position.x
	_setup_wearable_slots()
	add_to_group("player")
	visuals.rotation = 0.0
	hp_changed.emit(current_hp, max_hp)
	xp_changed.emit(current_xp, xp_to_next_level, level)
	coins_changed.emit(coins)
	stats_changed.emit()

func _setup_wearable_slots() -> void:
	if visuals == null:
		return

	var back_slot := visuals.get_node_or_null("BackSlot") as Sprite2D
	if back_slot == null:
		back_slot = Sprite2D.new()
		back_slot.name = "BackSlot"
		visuals.add_child(back_slot)
	visuals.move_child(back_slot, 0)

	var front_slot_names := ["ShellSlot", "AccessorySlot", "EyesSlot", "HatSlot"]
	for slot_node_name in front_slot_names:
		var sp := visuals.get_node_or_null(slot_node_name) as Sprite2D
		if sp == null:
			sp = Sprite2D.new()
			sp.name = slot_node_name
			visuals.add_child(sp)
		visuals.move_child(sp, visuals.get_child_count() - 1)

	hat_slot = visuals.get_node_or_null("HatSlot") as Sprite2D
	accessory_slot = visuals.get_node_or_null("AccessorySlot") as Sprite2D

	if hat_slot != null and _base_hat_tex == null:
		_base_hat_tex = hat_slot.texture
	if accessory_slot != null and _base_acc_tex == null:
		_base_acc_tex = accessory_slot.texture

	_wearable_slots = {
		"back": back_slot,
		"shell": visuals.get_node_or_null("ShellSlot") as Sprite2D,
		"accessory": accessory_slot,
		"eyes": visuals.get_node_or_null("EyesSlot") as Sprite2D,
		"hat": hat_slot
	}

func _physics_process(delta: float) -> void:
	_process_hp_regen(delta)

	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()

	if direction.x != 0:
		current_facing = -sign(direction.x)

	if direction.length() > 0:
		water_trail.emitting = true
		anim_time += delta * move_bounce_speed

		var wave: float = abs(sin(anim_time))
		visuals.scale.y = 1.0 - (wave * move_squash)
		visuals.scale.x = current_facing * (1.0 + (wave * move_squash * 0.5))
		visuals.position.y = -wave * jump_height
		if left_foot and right_foot:
			left_foot.position.x = left_foot_start_x + (sin(anim_time) * leg_swing_amount)
			right_foot.position.x = right_foot_start_x - (sin(anim_time) * leg_swing_amount)
	else:
		water_trail.emitting = false
		anim_time += delta * idle_bounce_speed

		var wave: float = (sin(anim_time) + 1.0) * 0.5
		visuals.scale.y = 1.0 - (wave * idle_squash)
		visuals.scale.x = current_facing * (1.0 + (wave * idle_squash * 0.4))
		visuals.position.y = lerp(visuals.position.y, 0.0, delta * 15.0)
		if left_foot and right_foot:
			left_foot.position.x = lerp(left_foot.position.x, left_foot_start_x, delta * 15.0)
			right_foot.position.x = lerp(right_foot.position.x, right_foot_start_x, delta * 15.0)

func _process_hp_regen(delta: float) -> void:
	var regen: float = stats.get("hp_regen", 0.0)
	if regen <= 0.0 or current_hp >= max_hp or current_hp <= 0.0:
		return

	var hp_per_sec: float = 0.20 + max(0.0, regen - 1.0) * 0.089
	_regen_timer += delta * hp_per_sec
	if _regen_timer >= 1.0:
		var heal_amount: float = floor(_regen_timer)
		_regen_timer -= heal_amount
		current_hp = min(max_hp, current_hp + heal_amount)
		hp_changed.emit(current_hp, max_hp)

func on_enemy_hit() -> void:
	var ls: float = clampf(stats.get("life_steal", 0.0), 0.0, 80.0)
	if ls <= 0.0 or current_hp >= max_hp or current_hp <= 0.0:
		return
	if randf() * 100.0 < ls:
		current_hp = minf(max_hp, current_hp + 1.0)
		hp_changed.emit(current_hp, max_hp)

func equip_cosmetics(skin_tex: Texture2D, hat_tex: Texture2D, acc_tex: Texture2D) -> void:
	if _wearable_slots.is_empty():
		_setup_wearable_slots()
	if skin_tex and duck_body != null:
		duck_body.texture = skin_tex
	_base_hat_tex = hat_tex
	_base_acc_tex = acc_tex
	if hat_slot != null:
		hat_slot.texture = hat_tex
	if accessory_slot != null:
		accessory_slot.texture = acc_tex

func equip_wearable(slot_name: String, tex: Texture2D) -> void:
	if _wearable_slots.is_empty():
		_setup_wearable_slots()
	var key := slot_name.strip_edges().to_lower()
	if _wearable_slots.has(key) and _wearable_slots[key] is Sprite2D:
		(_wearable_slots[key] as Sprite2D).texture = tex

func sync_wearables(owned_items: Array) -> void:
	if _wearable_slots.is_empty():
		_setup_wearable_slots()

	for slot_key in _wearable_slots.keys():
		var sp := _wearable_slots[slot_key] as Sprite2D
		if sp == null:
			continue
		if slot_key == "hat":
			sp.texture = _base_hat_tex
		elif slot_key == "accessory":
			sp.texture = _base_acc_tex
		else:
			sp.texture = null

	for item in owned_items:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = item
		var slot_key := str(d.get("wearable_slot", d.get("slot", ""))).strip_edges().to_lower()
		if slot_key == "" or not _wearable_slots.has(slot_key):
			continue
		var tex = d.get("wearable_texture", d.get("texture", null))
		if tex is Texture2D:
			var target_sp := _wearable_slots[slot_key] as Sprite2D
			if target_sp != null:
				target_sp.texture = tex as Texture2D

func shake_camera(intensity: float = 3.5, duration: float = 0.10) -> void:
	if get_viewport() == null:
		return
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return

	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()

	_shake_tween = create_tween()
	_shake_tween.tween_method(func(weight: float):
		if is_instance_valid(cam):
			cam.offset = Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity)) * weight
	, 1.0, 0.0, duration)
	_shake_tween.finished.connect(func():
		if is_instance_valid(cam):
			cam.offset = Vector2.ZERO
	)

func take_damage(amount: float) -> void:
	if is_invulnerable or current_hp <= 0.0:
		return

	var dodge_chance: float = clamp(stats.get("dodge", 0.0), 0.0, 60.0)
	if dodge_chance > 0.0 and randf() * 100.0 < dodge_chance:
		return

	var armor_val: float = stats.get("armor", 0.0)
	var mult: float = max(0.1, 1.0 - (armor_val * 0.01))
	var final_damage: float = max(1.0, amount * mult)

	current_hp = max(current_hp - final_damage, 0.0)
	hp_changed.emit(current_hp, max_hp)
	is_invulnerable = true
	shake_camera(5.0, 0.14)

	modulate = Color(1.0, 0.4, 0.4, 1.0)
	var flash_tween = create_tween()
	flash_tween.tween_property(self, "modulate", Color.WHITE, 0.2)

	var timer = get_tree().create_timer(invuln_time)
	timer.timeout.connect(func(): is_invulnerable = false)

	if current_hp <= 0.0:
		_die()

func _die() -> void:
	var game_over_ui = get_tree().get_first_node_in_group("game_over_ui")
	if game_over_ui and game_over_ui.has_method("show_game_over"):
		game_over_ui.show_game_over()
	else:
		get_tree().reload_current_scene()

func gain_xp(amount: int) -> void:
	current_xp += amount
	while current_xp >= xp_to_next_level:
		current_xp -= xp_to_next_level
		level += 1
		pending_level_ups += 1
		xp_to_next_level = int(round(xp_to_next_level * 1.25))
	xp_changed.emit(current_xp, xp_to_next_level, level)

func gain_coins(amount: int) -> void:
	coins += amount
	coins_changed.emit(coins)

func spend_coins(amount: int) -> bool:
	if amount <= 0:
		return true
	if coins < amount:
		return false
	coins -= amount
	coins_changed.emit(coins)
	return true

func modify_stat(stat_key: String, delta_value: float) -> void:
	if not stats.has(stat_key):
		return

	stats[stat_key] = float(stats[stat_key]) + delta_value

	match stat_key:
		"max_hp":
			var effective_max: float = max(1.0, stats["max_hp"])
			var diff: float = effective_max - max_hp
			max_hp = effective_max
			if diff > 0.0:
				current_hp = min(max_hp, current_hp + diff)
			else:
				current_hp = min(max_hp, current_hp)
			hp_changed.emit(current_hp, max_hp)
		"speed":
			var speed_mult: float = max(0.0, 1.0 + (stats["speed"] / 100.0))
			speed = base_speed * speed_mult

	stats_changed.emit()

func get_effective_dodge() -> float:
	return clamp(stats.get("dodge", 0.0), 0.0, 60.0)

func equip_weapon(weapon_data: Dictionary) -> bool:
	if equipped_weapons.size() >= max_weapon_slots:
		return false
	var entry: Dictionary = weapon_data.duplicate(true)
	if not entry.has("kind"):
		entry["kind"] = "weapon"
	var mods: Dictionary = entry.get("stat_mods", {})
	if has_method("modify_stat"):
		for stat_key in mods.keys():
			modify_stat(str(stat_key), float(mods[stat_key]))
	equipped_weapons.append(entry)
	refresh_equipped_weapons()
	weapons_changed.emit()
	return true

func unequip_weapon(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= equipped_weapons.size():
		return
	var removed: Dictionary = equipped_weapons[slot_index]
	var mods: Dictionary = removed.get("stat_mods", {})
	for stat_key in mods.keys():
		modify_stat(str(stat_key), -float(mods[stat_key]))
	equipped_weapons.remove_at(slot_index)
	refresh_equipped_weapons()
	weapons_changed.emit()

func refresh_equipped_weapons() -> void:
	if weapon_slots_root == null:
		weapon_slots_root = get_node_or_null("WeaponSlots")
	if weapon_slots_root == null:
		return

	for slot_child in weapon_slots_root.get_children():
		if slot_child is Node2D:
			(slot_child as Node2D).position = Vector2.ZERO
		for w_child in slot_child.get_children():
			w_child.queue_free()
	_spawned_weapon_nodes.clear()

	var count: int = min(equipped_weapons.size(), weapon_slots_root.get_child_count())
	for i in range(count):
		var target_slot: Node = weapon_slots_root.get_child(i)
		var w_data: Dictionary = equipped_weapons[i]
		var w_instance: Node = null

		var scene_res = w_data.get("weapon_scene", null)
		if scene_res is PackedScene:
			w_instance = (scene_res as PackedScene).instantiate()
		else:
			var holder := Node2D.new()
			var sprite := Sprite2D.new()
			var tex = w_data.get("texture", null)
			if tex is Texture2D:
				sprite.texture = tex
				var max_dim: float = max(float(tex.get_width()), float(tex.get_height()))
				if max_dim > 0.0:
					var target_px: float = 28.0
					var s: float = target_px / max_dim
					sprite.scale = Vector2(s, s)
			holder.add_child(sprite)
			w_instance = holder

		if w_instance is Node2D:
			(w_instance as Node2D).position = Vector2.ZERO

		target_slot.add_child(w_instance)
		_spawned_weapon_nodes.append(w_instance)

		if w_instance.has_method("setup_weapon"):
			w_instance.setup_weapon(w_data)
		elif "weapon_data" in w_instance:
			w_instance.weapon_data = w_data

		if w_instance.has_method("set_orbit_slot"):
			w_instance.set_orbit_slot(i, count)
