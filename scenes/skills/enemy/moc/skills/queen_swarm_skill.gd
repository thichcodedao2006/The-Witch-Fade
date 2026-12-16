class_name QueenSwarmSkill
extends QueenSkillBase

## Chiêu 1 GĐ1 · Triệu hồi đàn ong:
## bay ra xa (cách người chơi ~11 m, 12 m/s) → đứng 5 s trên vòng triệu hồi (QBEE-03 call)
## → mỗi bee_interval s 1 con Ong thật (bee.tscn, đánh được) bật ra (QBEE-03 spawn) và đuổi người chơi.
## Ong chết theo khi Ong chúa bị hạ / reset (QueenBee._kill_all_summons).

## Quái Ong đầy đủ (EnemyCharacter), không phải SkillEntity.
@export var bee_scene: PackedScene
@export var fly_distance := 11.0
@export var fly_speed := 12.0
@export var hold_time := 5.0
@export var bee_count := 6
@export var bee_interval := 0.6
## Số ong triệu hồi còn sống tối đa cùng lúc.
@export var max_alive := 8
@export var spawn_radius_min := 1.25
@export var spawn_radius_max := 2.3
@export var circle_radius := 3.3
@export var fly_max_time := 2.5

func _run(_dir: Vector3, _target: Vector3) -> void:
	var away := -_dir_to(_target_pos())
	_anim("move")
	if not await _fly_to(_target_pos() + away * fly_distance, fly_speed, fly_max_time):
		return

	_face(_target_pos())
	_anim("summon")
	AudioManager.play_follow(&"queen_summon_spell", q)
	_ground_fx(&"fx_hex_summon", q.global_position, circle_radius, hold_time, 0.4)
	var foot := _on_ground(q.global_position)
	var pillar := QueenFx.glow(world(), &"fx_honey_pillar", foot, hold_time, 1.4)
	if pillar:
		_spawned.append(pillar)
	# Tàn lửa vàng bay lên từ cột sáng.
	QueenFx.burst(world(), &"p_ember", foot + Vector3.UP * 0.5, 24, 3.0, 1.6, 1.5, 1.5,
		Color(1.0, 0.85, 0.3), 25.0, Vector3.UP, false, 1.0, hold_time)
	QueenFx.glow(world(), &"p_glow_ground", foot, hold_time, 3.0, Color(1.0, 0.75, 0.2, 0.7))
	_vfx_follow(&"call", 0.1)

	var t := 0.0
	for i in bee_count:
		if i % 5 == 0:
			_anim("summon")
		if q.get_alive_summon_count() < max_alive:
			_spawn_bee()
		if not await _wait(bee_interval):
			return
		t += bee_interval
	if t < hold_time and not await _wait(hold_time - t):
		return
	_anim(q.anim_idle)

func _spawn_bee() -> void:
	var a := randf() * TAU
	var r := randf_range(spawn_radius_min, spawn_radius_max)
	var pos := _on_ground(q.global_position + Vector3(cos(a), 0.0, sin(a)) * r)
	_vfx_once(&"spawn", pos + Vector3.UP * 1.5)
	if bee_scene == null:
		push_warning("%s: thiếu bee_scene" % skill_id)
		return
	var bee := bee_scene.instantiate() as Node3D
	add_to_world(bee, pos + Vector3.UP * 1.0)
	q.register_summon(bee)
	AudioManager.play_at(&"queen_bee_hive", pos + Vector3.UP * 1.0)
