# res://scenes/enemy/states/disabled.gd
extends EnemyState

## Bị Choáng / Ngủ: đứng im, không đi, không ra đòn, không quay mặt. Quái bay giữ độ cao tại chỗ.
## Vào: EnemyCharacter._on_status_applied() khi dính hiệu ứng blocks_actions.
## Hết hiệu ứng (hết giờ, hoặc Ngủ bị đánh thức): về Chase nếu có mục tiêu, không thì Idle.
## Anim: anim_disabled của quái, trống thì anim_idle (anim ngủ / choáng bổ sung sau).

## Ma sát làm chậm vận tốc ngang khi bị đẩy lúc đang khóa (m/s²).
@export var friction := 25.0

func _enter() -> void:
	var e := enemy()
	e.stop_moving()
	e.play_anim(e.anim_disabled if e.anim_disabled != "" else e.anim_idle)

func _update(delta: float) -> void:
	var e := enemy()
	var h := Vector2(e.velocity.x, e.velocity.z).move_toward(Vector2.ZERO, friction * delta)
	e.velocity.x = h.x
	e.velocity.z = h.y
	if e.is_stunned() or e.is_airborne():
		return
	if e.is_hostile and e.has_valid_target():
		change_state(fsm.states.chase)
	else:
		change_state(fsm.states.idle)

## Trúng đòn lúc đang bị khóa: vẫn bị đẩy (trượt rồi dừng) nhưng không thoát state.
## Ngủ bị đánh thức (HurtArea3D gỡ Ngủ trước khi tới đây): xử lý như bình thường (khựng).
func take_hit(result: DamageResult) -> void:
	var e := enemy()
	if not e.is_stunned():
		super.take_hit(result)
		return
	var kb := result.packet.knockback
	if kb.length() < 0.01 or e.is_stagger_immune():
		return
	e.velocity.x = kb.x
	e.velocity.z = kb.z
	if kb.y > 0.0 and not e.is_flying():
		e.velocity.y = kb.y
