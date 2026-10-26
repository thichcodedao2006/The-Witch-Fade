# res://combat/reaction/reaction_resolver.gd
class_name ReactionResolver
extends RefCounted

const REACTIONS := [
	preload("res://resources/combat/reaction/fire_burn.tres"),
]

## Kiểm tra hiệu ứng ĐANG CÓ trên mục tiêu, nếu đủ điều kiện thì kích phản ứng.
## Mỗi đòn chỉ kích tối đa một phản ứng.
static func try_trigger(packet: DamagePacket, hurt: HurtArea3D, status: StatusComponent) -> void:
	if status == null or packet.is_reaction or not packet.can_trigger_reaction:
		return
	for r: ReactionData in REACTIONS:
		if not r.enabled or packet.element != r.trigger_element:
			continue
		if not status.has_any_tag(r.primer_tags):
			continue
		if not status.is_reaction_ready(r.id):
			continue

		var stacks := status.get_stacks_with_tag(r.bonus_stack_tag) if r.bonus_stack_tag != &"" else 0
		var rp := DamagePacket.new()
		rp.source = packet.source
		rp.skill_id = r.id
		rp.power = r.base_power + r.bonus_power_per_stack * stacks
		rp.element = r.trigger_element
		rp.is_reaction = true
		rp.can_trigger_reaction = false
		rp.apply_element_relation = false      # không nhân hệ số khắc: đây là sát thương "lên hiệu ứng"
		rp.hit_position = packet.hit_position

		if r.consume_primer:
			status.remove_with_tags(r.primer_tags)
		status.start_reaction_cooldown(r.id, r.cooldown_per_target)
		EventBus.reaction_triggered.emit(hurt.owner, r.id, packet.hit_position)
		hurt.receive_hit(rp)
		return
