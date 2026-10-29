# res://enemies/states/enemy_state.gd
class_name EnemyState
extends FSMState

## State gốc của mọi quái. Nơi DUY NHẤT quyết định "trúng đòn thì làm gì",
## trừ Dead ghi đè để bỏ qua. Sát thương đã được HurtArea3D trừ trước khi tới đây.

func enemy() -> EnemyCharacter:
	return obj as EnemyCharacter

## Đòn có lực đẩy thì bị đẩy lùi và khựng. Đòn không có lực đẩy thì đánh tiếp.
func take_hit(result: DamageResult) -> void:
	var kb := result.packet.knockback
	kb.y = 0.0
	if kb.length() < 0.01 or enemy().is_stagger_immune():
		return
	obj.velocity.x = kb.x                       # chỉ gán trục ngang, giữ velocity.y
	obj.velocity.z = kb.z
	change_state(fsm.states.hurt)

## Đi về phía một điểm. Trả về true khi đã tới. Bị Trói thì đứng yên.
func move_to_point(point: Vector3, arrive_distance := 0.3) -> bool:
	var e := enemy()
	var d := point - e.global_position
	d.y = 0.0
	if d.length() <= arrive_distance:
		e.stop_horizontal()
		return true
	var dir := d.normalized()
	face(dir)
	if e.is_rooted():
		e.stop_horizontal()
		return false
	var speed := e.get_move_speed()
	e.velocity.x = dir.x * speed
	e.velocity.z = dir.z * speed
	return false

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
