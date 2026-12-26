class_name FireSpinSkill
extends SkillInstance

## HOA-03 Lốc Lửa: giữ phím → vòng ngắm tại con trỏ; thả → đặt lốc.
## Nhấn lại khi lốc còn → kéo quái vào tâm, cột lửa giáng xuống rồi nổ (không tốn mana).
## Trong lúc còn nhấn lại được: ô skill có vòng xanh chạy theo thời gian lốc còn (như Bãi Gai),
## KHÔNG hồi chiêu. Lốc nổ hoặc tự tan thì hồi chiêu mới bắt đầu.
## Lúc siết: người chơi dang tay rồi khép lại (recast_anim), quay mặt về phía lốc.
## Khung khép tay (impact_frame 4 = 0,25 s) nên trùng squeeze_time của fire_spin.tscn.

@export var spin_scene: PackedScene
## Animation khi bấm lại để siết lốc. Để trống: không chạy animation.
@export var recast_anim: StringName = &"spin_close"

var _spin: FireSpin
var _spin_level := 1
var _waiting := false                 # lốc còn, hồi chiêu chưa chạy

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	if is_instance_valid(_spin):
		_spin.collapse(false)
	_spin = spawn_entity(spin_scene, target, level, dir) as FireSpin
	_spin_level = level
	_waiting = true
	if _spin == null:
		_start_cooldown()
		return
	_spin.finished.connect(_on_spin_over.bind(_spin))
	_spin.tree_exiting.connect(_on_spin_over.bind(_spin))   # bị gỡ giữa chừng (đổi map): vẫn phải hồi chiêu

## Tháo skill khỏi ô khi lốc còn: tính hồi chiêu luôn, không cho lắp lại để né.
func _exit_tree() -> void:
	_start_cooldown()

## Hồi chiêu do skill tự đặt khi lốc kết thúc, không phải lúc đặt lốc.
func starts_cooldown_on_cast() -> bool:
	return false

## Chỉ nghe lốc hiện tại: lốc cũ đang tắt dần không được kích hồi chiêu cho lốc mới.
func _on_spin_over(spin: FireSpin) -> void:
	if spin == _spin:
		_start_cooldown()

func _start_cooldown() -> void:
	if not _waiting:
		return
	_waiting = false
	var sc := get_parent() as SkillCaster
	if sc and data:
		sc.start_cooldown(data.id, data.get_cooldown(_spin_level))

## Vòng xanh trên ô skill (1 → 0).
func get_combo_ratio() -> float:
	return _spin.time_ratio() if _waiting and is_instance_valid(_spin) else 0.0

## Nhấn lại miễn phí: thiếu mana thì ô skill cũng không bị tô xám.
func get_mana_cost(level: int) -> float:
	return 0.0 if _waiting else super.get_mana_cost(level)

func on_recast_pressed() -> bool:
	if is_instance_valid(_spin) and not _spin.is_ending():
		_play_recast_anim(_spin.global_position)
		AudioManager.play_at(&"HOA-03_shrink", _spin.global_position)   # siết lốc lửa lại
		_spin.collapse(true)
		return true
	return false

## Animation phủ: vẫn đi được, phím đi không xoay mặt trong lúc diễn.
func _play_recast_anim(spin_pos: Vector3) -> void:
	if recast_anim == &"" or not is_instance_valid(caster):
		return
	var anim := String(recast_anim)
	var length: float = caster.get_animation_length(anim)
	if length <= 0.0:
		return
	caster.change_direction(BaseCharacter.direction_to(caster.global_position, spin_pos))
	caster.play_overlay_animation(anim, length)
