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

func move_to_point(point: Vector3, arrive_distance := 0.3) -> bool:
	var e := enemy()
	var arrived := e.move_to_point(point, arrive_distance)
	if arrived or e.velocity.length() < 0.01:
		e.play_anim(e.anim_idle)
	else:
		e.play_anim(e.anim_run)
	return arrived

func face(dir: Vector3) -> void:
	var e := enemy()
	e.change_direction(BaseCharacter.direction_to(e.global_position, e.global_position + dir))

## Có mục tiêu để đuổi: đã bị đánh (có target) hoặc người chơi trong vùng phát hiện.
func can_see_player() -> bool:
	var e := enemy()
	if not e.is_hostile:
		return false
	if not e.has_valid_target():
		e.target = e.found_player
	return e.has_valid_target()
