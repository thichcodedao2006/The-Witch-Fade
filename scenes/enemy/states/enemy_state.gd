# res://enemies/states/enemy_state.gd
class_name EnemyState
extends FSMState

## State gốc của mọi quái. Nơi DUY NHẤT quyết định "trúng đòn thì làm gì",
## trừ Dead ghi đè để bỏ qua. Sát thương đã được HurtArea3D trừ trước khi tới đây.

func enemy() -> EnemyCharacter:
	return obj as EnemyCharacter

## Mặc định khi trúng đòn ở mọi state: bị đẩy lùi (và hất lên nếu có) rồi khựng (Hurt).
## State nào không muốn bị khựng (Dead…) thì ghi đè.
func take_hit(result: DamageResult) -> void:
	var e := enemy()
	var kb := result.packet.knockback
	if kb.length() < 0.01 or e.is_stagger_immune() or not e.can_move():
		return
	e.velocity.x = kb.x
	e.velocity.z = kb.z
	if kb.y > 0.0:
		e.velocity.y = kb.y
	if fsm.states.has("hurt"):
		change_state(fsm.states.hurt)

## Di chuyển và tự chọn animation: đang di chuyển thì move_anim, đứng yên thì still_anim.
## Để trống thì dùng anim_run / anim_idle của quái.
func move_to_point(point: Vector3, arrive_distance := 0.3,
		move_anim := "", still_anim := "") -> bool:
	var e := enemy()
	var arrived := e.move_to_point(point, arrive_distance)
	# Chỉ xét vận tốc ngang: quái bay luôn có velocity.y do giữ độ cao
	var moving := Vector2(e.velocity.x, e.velocity.z).length() > 0.1
	if arrived or not moving:
		e.play_anim(still_anim if still_anim != "" else e.anim_idle)
	else:
		e.play_anim(move_anim if move_anim != "" else e.anim_run)
	return arrived

func face(dir: Vector3) -> void:
	var e := enemy()
	e.change_direction(BaseCharacter.direction_to(e.global_position, e.global_position + dir))

## Có mục tiêu để đuổi: đã bị đánh (có target) hoặc người chơi trong vùng phát hiện.
func can_see_player() -> bool:
	var e := enemy()
	if not e.is_hostile:
		return false
	if not e.has_valid_target() and e.can_target_player():
		e.target = e.found_player
	return e.has_valid_target()
