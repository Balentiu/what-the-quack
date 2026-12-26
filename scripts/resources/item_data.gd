class_name ItemData
extends Resource

@export var id: String = ""
@export var item_name: String = "New Item"
@export var base_cost: int = 12
@export var texture: Texture2D
@export var icon: Texture2D
@export var stat_mods: Dictionary = {}
@export var tags: Array[String] = []
@export_multiline var description: String = ""

func to_dict() -> Dictionary:
	var resolved_id := id.strip_edges().to_lower()
	if resolved_id.is_empty():
		resolved_id = item_name.strip_edges().to_lower().replace(" ", "_")

	return {
		"id": resolved_id,
		"kind": "item",
		"name": item_name,
		"base_cost": base_cost,
		"texture": texture,
		"icon": icon if icon != null else texture,
		"stat_mods": stat_mods.duplicate(true),
		"tags": tags.duplicate(),
		"description": description
	}
