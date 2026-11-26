class_name NPCLeaveStep
extends CutsceneStep

## Cho một nhóm NPC lần lượt đi về exit_point và chờ tới khi tất cả đã biến mất.

@export var npcs: Array[NPCCharacter] = []
@export var exit_point: Node3D
## Khoảng cách thời gian giữa hai người bắt đầu đi, để họ đi thành hàng thay vì dồn cục.
@export var stagger := 0.4
## Quá lâu thì ép biến mất, tránh kẹt cutscene nếu NPC vướng địa hình.
@export var max_wait := 15.0
## Bật khi xong. Đặt cùng tên vào despawn_flag của các NPC để load lại không thấy họ nữa.
@export var done_flag := ""

func run() -> void:
	assert(exit_point != null, "%s: chưa gán exit_point" % name)
	for n in npcs:
		if is_instance_valid(n):
			n.leave(exit_point.global_position)
			if stagger > 0.0:
				await get_tree().create_timer(stagger).timeout

	var t := 0.0
	while t < max_wait and npcs.any(func(n): return is_instance_valid(n)):
		await get_tree().process_frame
		t += get_process_delta_time()

	for n in npcs:
		if is_instance_valid(n):
			n.finish_leave()
	if done_flag != "":
		WorldState.set_flag(done_flag, true)
