extends PlayerState

## Đứng yên thi triển skill: không đi, không dùng skill khác.
## Thoát khi hết khóa. Khóa = max(độ dài animation, cast_lock của skill,
## khóa riêng của skill như vine_whip).
## Nhịp có dash_cancel_after_fire: đạn bay ra rồi thì được Dash để hủy phần anim còn lại.

## Trễ thêm sau mốc bắn, tránh bấm Dash đúng frame bắn làm skill tưởng bị ngắt và mất đòn.
const DASH_CANCEL_MARGIN := 0.06

var _free_frames := 0
var _dash_cancel_at := INF

## Player gọi ngay sau khi skill được bắn. Đang ở Cast thì chạy lại từ đầu.
func begin(data: SkillData) -> void:
	begin_anim(data.cast_anim)

## dash_cancel_after >= 0: sau chừng ấy giây (tính từ lúc bấm) được Dash để thoát Cast.
func begin_anim(anim_name: StringName, dash_cancel_after := -1.0) -> void:
	var anim := String(anim_name)
	_free_frames = 0
	_dash_cancel_at = INF if dash_cancel_after < 0.0 else _now() + dash_cancel_after + DASH_CANCEL_MARGIN
	obj.clear_overlay_animation()
	obj.stop_horizontal()
	obj.lock_movement(obj.get_animation_length(anim) / obj.anim_player.speed_scale)
	obj.change_animation(anim)
	obj.replay_animation()
	fsm.change_state(self)

func _update(_delta: float) -> void:
	obj.stop_horizontal()
	if obj.is_movement_locked():
		_free_frames = 0
		if _now() >= _dash_cancel_at:
			control_dash(true)      # thành công → sang Dash, _exit() mở khóa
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
	_dash_cancel_at = INF
	obj.unlock_movement()           # bị Hurt/Dead ngắt giữa chừng: trả lại knockback

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
