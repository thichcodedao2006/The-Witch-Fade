# res://combat/hit_area_3d.gd
class_name HitArea3D
extends Area3D

## Vùng GÂY sát thương. Quan hệ một chiều: Hit tìm Hurt, Hurt không bao giờ tìm Hit.
## Ai đánh được ai do collision mask quyết định.

## Phát SAU KHI đã gây sát thương, để code bên ngoài xử lý tiếp
## (vd. viên đạn tự hủy sau khi trúng).
signal hitted(area: Area3D)

@export_group("Đòn đánh")
@export var power: float = 32.0
@export var element: Constants.Element = Constants.Element.NONE
@export var tags: Array[StringName] = []
@export var knockback_force: float = 0.0
## Lực hất lên (m/s). > 0: mục tiêu bị hất bay lên rồi rơi xuống.
@export var knockup_force: float = 0.0
@export var statuses_on_hit: Array[StatusData] = []
## Đòn nền đặt false: không kích hoạt phản ứng (Bùng Cháy).
@export var can_trigger_reaction := true

@export_group("Cách kích hoạt")
## true: tự gây đòn khi có HurtArea đi vào vùng (đạn, thân quái).
## false: chỉ gây đòn khi gọi hit_once() (đòn bấm phím).
@export var auto_hit_on_enter := true
## true: vùng nằm trên mặt đất (bãi gai, rễ…), không trúng quái đang bay.
@export var ground_only := false

## Người gây đòn. Để trống thì lấy owner (hitbox gắn sẵn trong scene nhân vật).
## Skill/đạn sinh ra lúc chạy phải gán biến này vì owner của chúng không phải nhân vật.
var source: Node = null
var skill_id: StringName = &""
var knockback_origin := Vector3.INF

func get_source() -> Node:
	return source if source != null else owner

func _ready() -> void:
	monitoring = true
	monitorable = true
	if auto_hit_on_enter:
		area_entered.connect(_on_area_entered)

## Gây đòn lên mọi HurtArea đang nằm trong vùng ngay lúc gọi.
## Trả về số mục tiêu bị trúng.
func hit_once() -> int:
	var count := 0
	for area in get_overlapping_areas():
		if hit(area):
			count += 1
	return count

## Vùng này có đánh được vùng nhận đòn kia không (không tính chính mình, quái bay khi ground_only).
func can_reach(hurt_area: Area3D) -> bool:
	if hurt_area.owner == get_source():
		return false                         # không tự đánh vào chính mình
	if not hurt_area.has_method("receive_hit"):
		return false
	if ground_only and hurt_area.has_method(&"is_flying") and hurt_area.call(&"is_flying"):
		return false                         # vùng trên đất: quái bay không giẫm lên
	return true

## Gây đòn lên một vùng cụ thể. Trả về true nếu thật sự trúng.
func hit(hurt_area: Area3D) -> bool:
	if not can_reach(hurt_area):
		return false
	hurt_area.receive_hit(_build_packet(hurt_area))
	hitted.emit(hurt_area)
	return true

func _on_area_entered(area: Area3D) -> void:
	hit(area)

func _build_packet(hurt_area: Area3D) -> DamagePacket:
	var p := DamagePacket.new()
	p.source = source if source != null else owner
	p.skill_id = skill_id
	p.can_trigger_reaction = can_trigger_reaction
	p.power = power
	p.element = element
	p.tags = tags.duplicate()
	p.hit_position = hurt_area.global_position
	p.knockback = _get_hit_direction(hurt_area) * knockback_force + Vector3.UP * knockup_force
	p.apply_statuses = statuses_on_hit.duplicate()
	return p

## Hướng đẩy lùi: từ tâm vùng đánh tới tâm vùng nhận, ÉP PHẲNG lên mặt XZ.
## Đòn topdown không bao giờ hất nhân vật lên trời; nếu cần bật lên,
## state bị đánh tự đặt velocity.y.
func _get_hit_direction(hurt_area: Area3D) -> Vector3:
	var from := knockback_origin if knockback_origin != Vector3.INF else global_position
	var dir: Vector3 = hurt_area.global_position - from
	dir.y = 0.0
	# Hai tâm trùng nhau (quái đứng chồng lên nhân vật): normalized() sẽ ra vector 0.
	# Khi đó lấy hướng mặt của chính vùng đánh: local +Z (Vector3.MODEL_FRONT).
	if dir.length_squared() < 0.0001:
		dir = global_transform.basis.z
		dir.y = 0.0
	return dir.normalized()
