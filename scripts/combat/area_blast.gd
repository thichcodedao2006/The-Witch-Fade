class_name AreaBlast
extends RefCounted

## Vụ nổ tức thời: tìm mọi HurtArea3D trong bán kính quanh center.
## Mục tiêu chính nhận 100% power, các mục tiêu khác nhận power × secondary_ratio.
## Không truyền primary: lấy mục tiêu gần tâm nhất làm mục tiêu chính.

var source: Node
var skill_id: StringName = &""
var element: Constants.Element = Constants.Element.NONE
var power := 0.0
var radius := 1.0
var secondary_ratio := 0.6
var mask := 0
var statuses: Array[StatusData] = []
var tags: Array[StringName] = []
var knockback := 0.0
## Lực hất lên (m/s). > 0: mục tiêu bay lên rồi rơi xuống (quái bay, boss bỏ qua).
var knockup := 0.0
var can_trigger_reaction := false
## Đẩy lùi tính hướng từ điểm này (vd. vị trí người đấm). Vector3.INF: tính từ tâm nổ như cũ.
var knockback_origin := Vector3.INF
## true: vùng trên mặt đất (vũng lửa…), bỏ qua quái đang bay.
var ground_only := false

## Trả về số mục tiêu bị trúng.
func detonate(space_from: Node3D, center: Vector3, primary: HurtArea3D = null) -> int:
	var targets := find_targets(space_from, center)
	if primary and _is_target(primary) and not targets.has(primary):
		targets.push_front(primary)
	if primary == null:
		primary = _nearest(targets, center)
	for hurt in targets:
		hurt.receive_hit(_make_packet(hurt, center, hurt == primary))
	return targets.size()

func find_targets(space_from: Node3D, center: Vector3) -> Array[HurtArea3D]:
	var out: Array[HurtArea3D] = []
	if radius <= 0.0 or space_from == null or not space_from.is_inside_tree():
		return out
	var shape := SphereShape3D.new()
	shape.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, center)
	q.collision_mask = mask
	q.collide_with_areas = true
	q.collide_with_bodies = false
	for r in space_from.get_world_3d().direct_space_state.intersect_shape(q, 32):
		var hurt := r.collider as HurtArea3D
		if hurt and not out.has(hurt) and _is_target(hurt):
			out.append(hurt)
	return out

func _is_target(hurt: HurtArea3D) -> bool:
	if ground_only and hurt.is_flying():
		return false
	return hurt.owner != source and hurt.health != null and not hurt.health.is_dead

func _nearest(targets: Array[HurtArea3D], center: Vector3) -> HurtArea3D:
	var best: HurtArea3D = null
	var best_d := INF
	for h in targets:
		var d := h.global_position.distance_squared_to(center)
		if d < best_d:
			best_d = d
			best = h
	return best

func _make_packet(hurt: HurtArea3D, center: Vector3, is_primary: bool) -> DamagePacket:
	var p := DamagePacket.new()
	p.source = source
	p.skill_id = skill_id
	p.element = element
	p.power = power if is_primary else power * secondary_ratio
	p.tags = tags.duplicate()
	p.can_trigger_reaction = can_trigger_reaction
	p.apply_statuses = statuses.duplicate()
	p.hit_position = hurt.global_position
	var from := knockback_origin if knockback_origin != Vector3.INF else center
	var dir := hurt.global_position - from
	dir.y = 0.0
	if knockback > 0.0 and dir.length_squared() > 0.0001:
		p.knockback = dir.normalized() * knockback
	if knockup > 0.0:
		p.knockback += Vector3.UP * knockup
	return p
