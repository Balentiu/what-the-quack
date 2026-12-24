class_name DamageNumber
extends Label

static func spawn(parent: Node, world_pos: Vector2, amount: float, is_crit: bool = false) -> void:
	if parent == null or not is_instance_valid(parent):
		return

	var lbl := Label.new()
	lbl.text = str(int(round(amount)))
	lbl.z_index = 100
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var settings := LabelSettings.new()
	settings.outline_size = 4
	settings.outline_color = Color(0.06, 0.06, 0.08, 1.0)

	if is_crit:
		settings.font_size = 24
		settings.font_color = Color(1.0, 0.56, 0.14, 1.0)
	else:
		settings.font_size = 18
		settings.font_color = Color(0.97, 0.97, 0.99, 1.0)

	lbl.label_settings = settings
	parent.add_child(lbl)

	var jitter := Vector2(randf_range(-14.0, 14.0), randf_range(-26.0, -14.0))
	lbl.global_position = world_pos + jitter
	lbl.pivot_offset = Vector2(20.0, 12.0)

	var start_scale := Vector2(1.45, 1.45) if is_crit else Vector2(1.15, 1.15)
	var end_scale := Vector2(1.12, 1.12) if is_crit else Vector2(0.95, 0.95)
	lbl.scale = start_scale

	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y - 34.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", end_scale, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.25).set_delay(0.32)
	tw.chain().tween_callback(lbl.queue_free)
