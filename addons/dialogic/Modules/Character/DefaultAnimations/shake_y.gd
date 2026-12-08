extends DialogicAnimation

func animate() -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		finished_once.emit.call_deferred()
		return
	var tween := (node.create_tween() as Tween)
	tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

	var strength: float = get_viewport_size().y/40
	tween.tween_property(node, 'position:y', base_position.y + strength, time * 0.2)
	tween.tween_property(node, 'position:y', base_position.y - strength, time * 0.1)
	tween.tween_property(node, 'position:y', base_position.y + strength, time * 0.1)
	tween.tween_property(node, 'position:y', base_position.y - strength, time * 0.1)
	tween.tween_property(node, 'position:y', base_position.y + strength, time * 0.1)
	tween.tween_property(node, 'position:y', base_position.y - strength, time * 0.1)
	tween.tween_property(node, 'position:y', base_position.y + strength, time * 0.1)
	tween.tween_property(node, 'position:y', base_position.y, time * 0.2)

	tween.finished.connect(emit_signal.bind('finished_once'))


func _get_named_variations() -> Dictionary:
	return {
		"shake y": {"type": AnimationType.ACTION},
	}
