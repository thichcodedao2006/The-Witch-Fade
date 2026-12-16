# res://enemies/states/dead.gd
extends EnemyState

@export var hold_time := 0.25      # giữ frame chết trước khi chìm (giây)
@export var sink_depth := 1.2      # chìm sâu bao nhiêu (mét), nên lớn hơn chiều cao sprite
@export var sink_time := 0.8       # thời gian chìm (giây)

func _enter() -> void:
	var e := enemy()
	e.stop_horizontal()
	e.velocity = Vector3.ZERO

	# Không nhận đòn, không phát hiện người chơi, không cản đường nữa
	if e.hurt_area:
		e.hurt_area.set_deferred("monitorable", false)
	e.disable_check_player_in_sight()
	var body_shape := e.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if body_shape:
		e.gravity_enabled = false                          # tắt va chạm thì phải tắt cả trọng lực
		body_shape.set_deferred("disabled", true)

	# Boss có cutscene chết riêng: không phát sớm anim_die để tránh lặp 2 lần
	if e.has_method("handles_custom_death") and e.handles_custom_death():
		e.start_custom_death()
		return

	e.play_anim(e.anim_die)

	if e.data and e.data.defeat_flag != "":
		WorldState.set_flag(e.data.defeat_flag, true)
	if e.data and e.data.xp > 0:
		EventBus.xp_granted.emit(e.data.xp, e)
	
	EventBus.entity_died.emit(e, null)
	

	var tween := e.create_tween()
	e.death_tween = tween
	if e.death_blink and e.sprite:
		# Chạy hết anim chết, giữ khung cuối, nhấp nháy nhanh dần rồi biến mất
		tween.tween_interval(_die_anim_length(e) + hold_time)
		var t := 0.0
		var step := 0.11
		while t < e.death_blink_time:
			tween.tween_callback(func() -> void:
				if is_instance_valid(e) and e.sprite:
					e.sprite.visible = not e.sprite.visible)
			tween.tween_interval(step)
			t += step
			step = maxf(step * 0.85, 0.04)
		tween.tween_callback(func() -> void:
			if is_instance_valid(e) and e.sprite:
				e.sprite.visible = false)
	else:
		# Giữ frame chết, chìm xuống đất
		tween.tween_interval(hold_time)
		if e.sprite:
			tween.tween_property(e.sprite, "position:y", e.sprite.position.y - sink_depth, sink_time) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# Xong thì trả về pool (quái không thuộc pool vẫn queue_free)
	tween.tween_callback(func() -> void:
		if is_instance_valid(e) and e.health and e.health.is_dead:
			PoolManager.release(e))

## Độ dài anim chết theo hướng hiện tại (giây). Không có anim: 0.
func _die_anim_length(e: EnemyCharacter) -> float:
	if e.anim_player == null:
		return 0.0
	var n := e.resolve_animation(e.anim_die)
	if n == "" or not e.anim_player.has_animation(n):
		return 0.0
	return e.anim_player.get_animation(n).length / maxf(e.anim_player.speed_scale, 0.01)

func take_hit(_result: DamageResult) -> void:
	pass                                                   # đã chết thì bỏ qua mọi đòn
