class_name ObstacleHurtArea3D
extends HurtArea3D

## Vùng nhận sát thương dành cho chướng ngại/vật thể môi trường.
## Kế thừa HurtArea3D để tương thích trực tiếp với mọi Projectile3D, HitArea3D, AreaBlast và Flamethrower.
## Hỗ trợ lọc theo nguyên tố bắt buộc (vd. chỉ cháy bởi Hệ Hỏa).

signal hit_rejected(packet: DamagePacket)

## Nguyên tố bắt buộc để gây sát thương (NONE = nhận mọi nguyên tố).
@export var required_element: Constants.Element = Constants.Element.NONE


func receive_hit(packet: DamagePacket) -> void:
	if health == null or health.is_dead:
		return

	if required_element != Constants.Element.NONE and packet.element != required_element:
		var rejected := DamageResult.new()
		rejected.packet = packet
		rejected.amount = 0.0
		rejected.relation = ElementChart.Relation.COUNTERED
		hit_rejected.emit(packet)
		EventBus.damage_dealt.emit(owner, rejected)
		return

	super.receive_hit(packet)
