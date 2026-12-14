class_name LeafArc
extends Projectile3D

## Lá bay vòng cung (nhịp 3 của MOC-00). Bay theo Bezier bậc hai p0 → p2 qua điểm điều khiển p1,
## XUYÊN địch (mỗi địch trúng một lần), tới p2 thì tan. Lá có setup_clash() tạo vụ chạm tại p2.
## LeafCastSkill gọi setup_arc() / setup_clash() TRƯỚC khi thêm vào thế giới.

var _p0 := Vector3.ZERO
var _p1 := Vector3.ZERO
var _p2 := Vector3.ZERO
var _u := 0.0
var _du := 1.0                       # tốc độ tham số Bezier mỗi giây
var _hit_ids: Dictionary = {}        # instance id HurtArea đã trúng

var _leader := false
var _clash_effect: PackedScene
var _clash_radius := 0.0
var _clash_power := 0.0
var _clash_statuses: Array[StatusData] = []
var _clash_mask := 0

func setup_arc(p0: Vector3, p1: Vector3, p2: Vector3, arc_speed: float) -> void:
	_p0 = p0
	_p1 = p1
	_p2 = p2
	# Độ dài xấp xỉ: trung bình dây cung và đường gãy qua điểm điều khiển.
	var length := (p0.distance_to(p2) + p0.distance_to(p1) + p1.distance_to(p2)) * 0.5
	_du = arc_speed / maxf(length, 0.01)
	direction = (p1 - p0).normalized()   # Projectile3D._ready() lấy hướng này cho hình lúc đầu

func setup_clash(effect: PackedScene, radius: float, p_power: float,
		statuses: Array[StatusData], mask: int) -> void:
	_leader = true
	_clash_effect = effect
	_clash_radius = radius
	_clash_power = p_power
	_clash_statuses = statuses
	_clash_mask = mask

func _physics_process(delta: float) -> void:
	if _done:
		return
	var prev := global_position
	_u = minf(_u + _du * delta, 1.0)
	var step := _bezier(_u) - prev
	if destroy_on_wall and _hit_wall(step):
		return
	global_position = prev + step
	if step.length_squared() > 0.000001:
		_velocity = step / delta
	_orient_visual()
	if _u >= 1.0:
		_arrive()

func _bezier(u: float) -> Vector3:
	var v := 1.0 - u
	return _p0 * (v * v) + _p1 * (2.0 * v * u) + _p2 * (u * u)

## Xuyên: mỗi HurtArea chỉ trúng một lần, trúng xong vẫn bay tiếp.
func hit(hurt_area: Area3D) -> bool:
	if _done:
		return false
	var id := hurt_area.get_instance_id()
	if _hit_ids.has(id):
		return false
	if not super.hit(hurt_area):
		return false
	_hit_ids[id] = true
	return true

## Ghi đè Projectile3D: trúng chỉ hiện hiệu ứng, không tự hủy.
func _on_hitted(area: Area3D) -> void:
	if hit_effect:
		var fx: Node3D = hit_effect.instantiate()
		Vfx.draw_on_top(fx)
		get_parent().add_child(fx)
		fx.global_position = area.global_position + Vector3.UP * hit_effect_height

func _arrive() -> void:
	_done = true
	if _leader:
		_clash(global_position)
	queue_free()

func _clash(center: Vector3) -> void:
	if _clash_effect:
		var fx: Node3D = _clash_effect.instantiate()
		get_parent().add_child(fx)
		fx.global_position = center
	if _clash_radius <= 0.0:
		return
	var b := AreaBlast.new()
	b.source = get_source()
	b.skill_id = skill_id
	b.element = element
	b.power = _clash_power
	b.radius = _clash_radius
	b.secondary_ratio = 1.0              # mọi địch trong vùng nhận đủ
	b.mask = _clash_mask
	b.statuses = _clash_statuses
	b.can_trigger_reaction = can_trigger_reaction
	b.detonate(self, center)
