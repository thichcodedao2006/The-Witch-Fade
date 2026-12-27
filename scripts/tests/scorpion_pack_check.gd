extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/scorpion_pack_check.gd
# Kiểm tra bầy bọ cạp trong map test: độc trói rồi húc lần lượt, né được độc thì không húc,
# đi lẻ thì độc không trói, một con dưới 40% máu thì cả bầy nổi điên và húc hai lần.

const RADIUS := 6.0

var _fails := 0
var _level: Node
var _player: CharacterBody3D
var _group: Node
var _log: Array[String] = []
var _t0 := 0
var _charges := 0
var _was_driving := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	print("PASS " if ok else "FAIL ", msg)
	if not ok:
		_fails += 1


func _scorpions() -> Array:
	return get_nodes_in_group(&"scorpion").filter(func(s: Node) -> bool: return s.is_inside_tree() and not s.health.is_dead)


## Đặt lại bầy và người chơi, chạy tới khi until trả true hoặc hết giờ. each: gọi mỗi khung.
func _round(seconds: float, each := Callable()) -> void:
	_group.reset_group()
	for s in _scorpions():
		s.skill_caster.clear_cooldown(&"ENM-SCORP-VENOM")
	_player.get_node("StatusComponent").clear()
	_player.get_node("HealthComponent").reset()
	_player.velocity = Vector3.ZERO
	# Ra khỏi vùng phát hiện rồi mới vào lại: đang đứng sẵn trong vùng thì body_entered không phát
	_player.global_position = _group.global_position + Vector3(20, 0.3, 0)
	for i in 5:
		await physics_frame
	_player.global_position = _group.global_position + Vector3(RADIUS, 0.3, 0)
	_log.clear()
	_charges = 0
	_was_driving.clear()
	_t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - _t0 < seconds * 1000.0:
		await physics_frame
		for s in _scorpions():
			var on: bool = s._drive_velocity != Vector2.ZERO
			if on and not _was_driving.get(s, false):
				_charges += 1
				var from: Vector3 = s.global_position - _player.global_position
				_note("%s húc từ %d°" % [s.name, roundi(rad_to_deg(atan2(from.x, from.z)))])
			_was_driving[s] = on
		if each.is_valid() and each.call():
			return


func _note(msg: String) -> void:
	_log.append("%.2f %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, msg])


func _run() -> void:
	_level = (load("res://levels/test/wolf_test.tscn") as PackedScene).instantiate()
	root.add_child(_level)
	current_scene = _level
	_level.get_node("Enemies/WolfPack").queue_free()
	_level.get_node("Enemies/LoneWolf").queue_free()
	_group = _level.get_node("Enemies/Scorpions")
	_player = _level.get_node("Player")
	_player.get_node("Direction/HurtArea3D").hit_received.connect(
		func(r: Object, dealt: float) -> void: _note("trúng %s -%.1f" % [r.packet.skill_id, dealt]))
	var status: Node = _player.get_node("StatusComponent")
	for i in 30:
		await physics_frame
	_check(_scorpions().size() == 3, "map test có 3 bọ cạp")

	# 1. Đứng yên: bị trói, cả bầy lần lượt húc
	var snared := [false]
	await _round(9.0, func() -> bool:
		snared[0] = snared[0] or status.has_status(&"scorpion_snare")
		return _charges >= 3)
	print("  ", " | ".join(_log))
	_check(snared[0], "đứng yên trong vòng: bị trói")
	_check(_charges == 3, "cả 3 con húc (%d)" % _charges)
	_check(_log.any(func(l: String) -> bool: return "CHARGE" in l), "cú húc gây sát thương")

	# 2. Ra khỏi vòng trước khi độc rơi: không trói, không húc
	await _round(4.0, func() -> bool:
		if get_nodes_in_group(&"scorpion").any(func(s: Node) -> bool: return s._volley_left > 0.0):
			_player.global_position = _group.global_position + Vector3(RADIUS, 0.3, 5.0)
		return false)
	print("  ", " | ".join(_log))
	_check(not status.has_status(&"scorpion_snare") and _charges == 0, "né được độc: bầy không húc")

	# 3. Một con dưới 40%: cả bầy nổi điên
	_group.reset_group()
	await physics_frame
	var one: Node = _scorpions()[0]
	one.health.take_damage(one.health.max_health * 0.5)
	_check(_scorpions().all(func(s: Node) -> bool: return s.phase == 0), "còn 50% máu: chưa nổi điên")
	one.health.take_damage(one.health.max_health * 0.11)
	_check(_scorpions().all(func(s: Node) -> bool:
		return s.phase == 1 and s.sprite.material_override.get_shader_parameter("palette_row") == 1
	), "một con 39% máu: cả 3 con nổi điên, đổi bảng màu")
	_check(is_equal_approx(one.stats.get_value(Constants.Stat.DAMAGE_DEALT), 1.3), "sát thương x1,3")
	_check(is_equal_approx(one.get_move_speed(), 3.2 * 1.35), "tốc độ x1,35")

	# 4. Nổi điên: mỗi con húc hai lần
	var raged := [false]
	await _round(13.0, func() -> bool:
		if not raged[0]:
			raged[0] = true
			var s: Node = _scorpions()[0]
			_check(s.phase == 0 and s.sprite.material_override.get_shader_parameter("palette_row") == 0, "hồi sinh: hết điên")
			s.health.take_damage(s.health.max_health * 0.61)
		_player.get_node("HealthComponent").reset()        # đứng yên ăn đủ 6 cú là chết trước khi đếm xong
		return _charges >= 6)
	print("  ", " | ".join(_log))
	_check(_charges == 6, "nổi điên: 3 con húc 6 lần (%d)" % _charges)

	# 5. Còn một con: độc không trói
	var killed := [false]
	snared[0] = false
	await _round(5.0, func() -> bool:
		if not killed[0]:
			killed[0] = true
			for s in _scorpions().slice(1):
				s.kill()
		snared[0] = snared[0] or status.has_status(&"scorpion_snare")
		return false)
	print("  ", " | ".join(_log))
	_check(not snared[0] and _charges == 0, "đi lẻ: độc không trói, không húc")
	_check(_log.any(func(l: String) -> bool: return "VENOM" in l), "đi lẻ: vẫn phóng độc")

	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)
