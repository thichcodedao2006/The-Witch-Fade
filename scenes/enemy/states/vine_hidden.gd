extends EnemyState

## State Idle của Dây leo ký sinh (Vine): ẩn mình phục kích.
## Thấy người chơi (hoặc bị đàn báo động): vòng cảnh báo dưới gốc → chờ emerge_delay → trồi lên (emerge)
## → Chase. Bị đánh trúng lúc đang ẩn: trồi lên ngay. Đã bắt đầu cảnh báo thì luôn trồi lên hết.

enum Step { WAIT, WARN, EMERGE }

var _step := Step.WAIT
var _time := 0.0

func vine() -> Vine:
	return obj as Vine

func _enter() -> void:
	var v := vine()
	v.stop_moving()
	v.hiding = true
	v.hit_while_hidden = false
	v.play_anim(v.anim_hidden)
	_step = Step.WAIT
	_time = 0.0

func _update(delta: float) -> void:
	var v := vine()
	v.stop_moving()
	_time += delta
	match _step:
		Step.WAIT:
			if not can_see_player():
				return
			if v.hit_while_hidden:
				_emerge(v)
				return
			_step = Step.WARN
			_time = 0.0
			_face_target(v)
			v.spawn_telegraph()
		Step.WARN:
			if v.hit_while_hidden or _time >= v.emerge_delay:
				_emerge(v)
		Step.EMERGE:
			if _time >= v.get_animation_length(v.anim_emerge):
				v.hiding = false
				if v.has_valid_target():
					change_state(fsm.states.chase)
				else:
					change_state(fsm.states.returnhome)   # mục tiêu mất giữa chừng: thu về lại

func _emerge(v: Vine) -> void:
	_step = Step.EMERGE
	_time = 0.0
	_face_target(v)
	v.play_anim(v.anim_emerge)
	v.replay_animation()
	v.spawn_dust()

func _face_target(v: Vine) -> void:
	if not v.has_valid_target():
		return
	var d := v.target.global_position - v.global_position
	d.y = 0.0
	if d.length() > 0.01:
		face(d.normalized())
