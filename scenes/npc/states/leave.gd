extends NPCState

## Đi về leave_point. Biến mất khi đã ra khỏi khung hình, tới nơi, hoặc đi quá lâu.
## Không nói chuyện được trong lúc rời đi.

@export var max_time := 12.0
@export var use_run_speed := false
## Kiểm tra cả chân và đầu: chỉ coi là "khuất" khi cả hai đều ngoài khung hình.
@export var visible_height := 1.8

var _time := 0.0

func _enter() -> void:
	_time = 0.0
	var n := npc()
	if n.interactable:
		n.interactable.enabled = false
		n.interactable.hide_interact()
	n.play(n.anim_run if use_run_speed else n.anim_walk)

func _update(delta: float) -> void:
	var n := npc()
	_time += delta
	var speed := 1.5
	if n.data:
		speed = n.data.run_speed if use_run_speed else n.data.walk_speed
	var arrived := n.move_to_point(n.leave_point, speed, 0.5)
	if arrived or _time > max_time or _is_off_screen(n):
		n.finish_leave()

func _is_off_screen(n: NPCCharacter) -> bool:
	var cam := n.get_viewport().get_camera_3d()
	if cam == null:
		return false
	var feet := n.global_position
	return not cam.is_position_in_frustum(feet) \
		and not cam.is_position_in_frustum(feet + Vector3.UP * visible_height)
