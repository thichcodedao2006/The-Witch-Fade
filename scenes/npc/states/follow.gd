extends NPCState

## Bay mượt tới điểm neo (CompanionAnchor trên đầu Player), có nhấp nhô.
## Ra khỏi màn hình quá lâu hoặc quá xa → Companion dịch chuyển về điểm neo.

## Hệ số bám: càng lớn càng sát, nhỏ thì trễ và "trôi" hơn.
@export var smoothing := 6.0
@export var max_speed := 14.0
## Gần hơn khoảng này (mặt phẳng ngang) thì coi như đã tới: quay mặt theo Player, chơi anim idle.
@export var arrive_distance := 0.3
@export var bob_height := 0.12
@export var bob_speed := 2.5

var _t := 0.0

func _update(delta: float) -> void:
	var c := obj as Companion
	if not c.is_following():
		change_state(fsm.states.idle)
		return

	_t += delta
	var goal := c.follow_target.global_position + Vector3.UP * sin(_t * bob_speed) * bob_height

	if c.should_teleport(goal):
		c.teleport_to(goal)
		return

	var to_goal := goal - c.global_position
	c.velocity = (to_goal * smoothing).limit_length(max_speed)   # bay cả 3 trục, không cần _keep_height

	if Vector2(to_goal.x, to_goal.z).length() > arrive_distance:
		c.face_direction(to_goal)
		c.play(c.anim_walk)
	else:
		c.face_like_owner()
		c.play(c.anim_idle)
