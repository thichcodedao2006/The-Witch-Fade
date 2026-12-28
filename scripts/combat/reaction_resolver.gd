# res://combat/reaction/reaction_resolver.gd
class_name ReactionResolver
extends RefCounted

## Thứ tự trong mảng = thứ tự ưu tiên (mỗi đòn chỉ kích một phản ứng).
const REACTIONS := [
	preload("res://resources/combat/reaction/fire_burn.tres"),
	preload("res://resources/combat/reaction/toxic_gas.tres"),
	preload("res://resources/combat/reaction/entangle_burn.tres"),
]

## Kiểm tra hiệu ứng ĐANG CÓ trên mục tiêu, nếu đủ điều kiện thì kích phản ứng.
## Mỗi đòn chỉ kích tối đa một phản ứng. Tác dụng cụ thể nằm ở ReactionData.execute() (lớp con ghi đè).
static func try_trigger(packet: DamagePacket, hurt: HurtArea3D, status: StatusComponent) -> void:
	if status == null or packet.is_reaction:
		return
	for r: ReactionData in REACTIONS:
		if not r.enabled or packet.element != r.trigger_element:
			continue
		if not packet.can_trigger_reaction and not r.allow_basic_trigger:
			continue
		if r.required_apply_status_tag != &"" and not _packet_applies_tag(packet, r.required_apply_status_tag):
			continue
		if not status.has_any_tag(r.primer_tags):
			continue
		if not status.is_reaction_ready(r.id):
			continue

		var stacks := status.get_stacks_with_tag(r.bonus_stack_tag) if r.bonus_stack_tag != &"" else 0
		if r.consume_primer:
			status.remove_with_tags(r.primer_tags)
		status.start_reaction_cooldown(r.id, r.cooldown_per_target)
		EventBus.reaction_triggered.emit(hurt.owner, r.id, packet.hit_position, stacks)
		r.execute(packet, hurt, status, stacks)
		return

static func _packet_applies_tag(packet: DamagePacket, tag: StringName) -> bool:
	for s: StatusData in packet.apply_statuses:
		if s != null and tag in s.tags:
			return true
	return false
