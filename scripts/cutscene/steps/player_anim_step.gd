class_name PlayerAnimStep
extends CutsceneStep

## Cho Player chạy một animation trong cutscene ("exhausted", "idle"…).
@export var anim := "exhausted"
## Hướng mặt (down, down_left…). Trống = giữ nguyên.
@export var face := ""
## Chờ bao lâu (giây). -1 = chờ hết một lượt animation.
@export var wait_time := 0.0

func run() -> void:
	var p := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	if p == null:
		push_warning("%s: không tìm thấy Player" % name)
		return
	if face != "":
		p.change_direction(face)
	p.play_anim(anim)
	var t := wait_time
	if t < 0.0:
		await get_tree().physics_frame
		t = p.get_animation_length(anim)
	if t > 0.0:
		await get_tree().create_timer(t).timeout
