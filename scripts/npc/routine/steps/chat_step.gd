class_name ChatStep
extends RoutineStep

## Tới chỗ hẹn. Có người đứng ở partner_spot thì trò chuyện, chưa có thì đứng chờ (act_anim).

@export var partner_spot: RoutineSpot
## Mỗi lượt chọn ngẫu nhiên một animation trong đây.
@export var chat_anims: PackedStringArray = ["talk", "laugh", "idle"]
@export var turn_min := 1.5
@export var turn_max := 3.0

var _turn := 0.0

func _start_act(n: NPCCharacter) -> void:
	super._start_act(n)
	_turn = 0.0

func _act(n: NPCCharacter, delta: float) -> void:
	if partner_spot == null or not partner_spot.has_someone():
		n.play(act_anim if act_anim != "" else n.anim_idle)
		_turn = 0.0
		return
	_turn -= delta
	if _turn <= 0.0:
		_turn = randf_range(turn_min, turn_max)
		n.play(chat_anims[randi() % chat_anims.size()])
