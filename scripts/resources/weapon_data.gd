class_name WeaponData
extends Resource

@export var id: String = ""
@export var weapon_name: String = "New Weapon"
@export_enum("ranged", "melee") var weapon_type: String = "ranged"
@export_enum("thrust", "sweep") var melee_style: String = "thrust"
@export var role_label: String = "RANGED"
@export var base_cost: int = 15

@export_group("Combat Stats")
@export var base_damage: float = 12.0
@export var attack_cooldown: float = 0.60
@export var attack_range: float = 400.0
@export var knockback_force: float = 240.0
@export var pierce_count: int = 0

@export_group("Melee Tuning")
@export var melee_hit_radius: float = 235.0
@export var melee_width: float = 48.0
@export var melee_thrust_multiplier: float = 1.25

@export_group("Visuals & Scene")
@export var weapon_scene: PackedScene = preload("res://scenes/weapon.tscn")
@export var texture: Texture2D
@export var icon: Texture2D
@export var sprite_size: float = 74.0
@export var use_watergun_node: bool = false
@export var throw_weapon_sprite: bool = false

@export_group("Bonuses & Tags")
@export var stat_mods: Dictionary = {}
@export var tags: Array[String] = []

func to_dict() -> Dictionary:
	var resolved_id := id.strip_edges().to_lower()
	if resolved_id.is_empty():
		resolved_id = weapon_name.strip_edges().to_lower().replace(" ", "_")

	return {
		"id": resolved_id,
		"kind": "weapon",
		"name": weapon_name,
		"weapon_type": weapon_type,
		"melee_style": melee_style,
		"role_label": role_label,
		"base_cost": base_cost,
		"base_damage": base_damage,
		"attack_cooldown": attack_cooldown,
		"attack_range": attack_range,
		"knockback_force": knockback_force,
		"pierce_count": pierce_count,
		"melee_hit_radius": melee_hit_radius,
		"melee_width": melee_width,
		"melee_thrust_multiplier": melee_thrust_multiplier,
		"weapon_scene": weapon_scene,
		"texture": texture,
		"icon": icon if icon != null else texture,
		"sprite_size": sprite_size,
		"use_watergun_node": use_watergun_node,
		"throw_weapon_sprite": throw_weapon_sprite,
		"stat_mods": stat_mods.duplicate(true),
		"tags": tags.duplicate()
	}
