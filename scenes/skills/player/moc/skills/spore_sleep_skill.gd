# res://scenes/skills/player/moc/skills/spore_sleep_skill.gd
class_name SporeSleepSkill
extends SkillInstance

## MOC-07 Bào Tử Ru Ngủ.
## - Bấm (INSTANT): chắp tay nhắm mắt (spore_pray_start). Ở impact_time (khung 3) hai tay áp vào
##   nhau: SporeField mở quanh chân, nấm mọc, sương bốc cao.
## - Người chơi bất động stance_time giây (spore_pray_loop): không đi, không lướt, không dùng skill khác.
## - Hết giờ: vùng tan, chạy spore_pray_end, đi / lướt được ngay (đi thì bỏ anim kết).
## - Ru ngủ, chặn đạn, hình ảnh: xem SporeField. Số liệu: SporeSleepSkillData.

@export var field_scene: PackedScene

@export_group("Anim người chơi")
@export var start_anim: StringName = &"spore_pray_start"
@export var loop_anim: StringName = &"spore_pray_loop"
@export var end_anim: StringName = &"spore_pray_end"
## Lúc hai tay áp vào nhau (khung 3 của spore_pray_start, 16 fps).
@export var impact_time := 0.1875

enum Phase { IDLE, START, HOLD, END }

var _phase := Phase.IDLE
var _field: SporeField
var _start_until := 0.0
var _end_until := 0.0

## Anim do skill tự chạy theo pha (anim phủ, như HOA-07), không vào state Cast.
func get_cast_anim() -> StringName:
	return &""

func _execute(level: int, _dir: Vector3, _target: Vector3) -> void:
	var d := data as SporeSleepSkillData
	if d == null:
		push_warning("%s: cần SporeSleepSkillData" % skill_id)
		return
	if _phase == Phase.START or _phase == Phase.HOLD:
		return
	var stance := d.get_stance_time(level)
	_phase = Phase.START
	caster.stop_horizontal()
	caster.lock_movement(impact_time + stance)     # khóa đi + lướt + skill khác
	var start_len := _anim_len(start_anim)
	_play(start_anim, start_len)
	_start_until = _now() + start_len

	await get_tree().create_timer(impact_time, false, true).timeout
	if not _alive():
		return
	var feet := caster.global_position + _visual_feet_offset()
	_field = spawn_entity(field_scene, feet, level, caster.forward()) as SporeField

	await get_tree().create_timer(stance, false, true).timeout
	if not _alive():
		return
	_finish()

func _physics_process(_delta: float) -> void:
	if _phase == Phase.IDLE or not is_instance_valid(caster):
		return
	var now := _now()
	match _phase:
		Phase.START, Phase.HOLD:
			if now < _start_until:
				return
			_phase = Phase.HOLD
			# Anim lặp; bị Hurt xóa mất thì chạy lại khi về idle
			if not caster.is_overlay_active():
				_play(loop_anim, 3600.0)
		Phase.END:
			if now >= _end_until:
				_phase = Phase.IDLE
			elif _is_moving():
				caster.clear_overlay_animation()    # đi / lướt: bỏ anim kết
				_phase = Phase.IDLE

func _finish() -> void:
	if is_instance_valid(_field):
		_field.fade()
	_field = null
	caster.unlock_movement()
	_phase = Phase.END
	var t := _anim_len(end_anim)
	_play(end_anim, t)
	_end_until = _now() + t

## Người chơi còn sống. Chết giữa chừng: vùng tan, về IDLE.
func _alive() -> bool:
	if is_instance_valid(caster) and not (caster.health and caster.health.is_dead):
		return true
	if is_instance_valid(_field):
		_field.fade()
	_field = null
	_phase = Phase.IDLE
	return false

func _exit_tree() -> void:
	if is_instance_valid(_field):
		_field.fade()

func _is_moving() -> bool:
	return Vector2(caster.velocity.x, caster.velocity.z).length() > 0.1

func _play(anim: StringName, seconds: float) -> void:
	if seconds > 0.0:
		caster.play_overlay_animation(String(anim), seconds)

func _anim_len(anim: StringName) -> float:
	return caster.get_animation_length(String(anim))

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
