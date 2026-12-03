extends PlayerState

## Đứng yên thi triển skill: không đi, không dash, không dùng skill khác.
## Thoát khi hết khóa. Khóa = max(độ dài animation, cast_lock của skill,
## khóa riêng của skill như vine_whip).

var _free_frames := 0

## Player gọi ngay sau khi skill được bắn. Đang ở Cast thì chạy lại từ đầu.
func begin(data: SkillData) -> void:
	begin_anim(data.cast_anim)

func begin_anim(anim_name: StringName) -> void:
	var anim := String(anim_name)
	_free_frames = 0
	obj.clear_overlay_animation()
	obj.stop_horizontal()
	obj.lock_movement(obj.get_animation_length(anim))
	obj.change_animation(anim)
	obj.replay_animation()
	fsm.change_state(self)

func _update(_delta: float) -> void:
	obj.stop_horizontal()
	if obj.is_movement_locked():
		_free_frames = 0
		return
	# Chờ thêm 1 frame: giữ nút đánh thường thì phát bắn kế tiếp nối ngay vào Cast,
	# không bị chớp sang Idle.
	_free_frames += 1
	if _free_frames < 2:
		return
	if not obj.is_on_floor():
		change_state(fsm.states.fall)
	elif not control_moving():      # đang giữ phím hướng thì vào Walk/Sprint luôn
		change_state(fsm.states.idle)

func _exit() -> void:
	obj.unlock_movement()           # bị Hurt/Dead ngắt giữa chừng: trả lại knockback
