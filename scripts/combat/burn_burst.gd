class_name BurnBurst
extends RefCounted

## Kích Bùng nổ. Skill nào cần thì gọi:
##   BurnBurst.detonate(hurt, caster, data.id)                       # 1 mục tiêu
##   BurnBurst.detonate_area(self, center, r, caster, mask, data.id)  # mọi mục tiêu trong r

const DEFAULT: BurstData = preload("res://resources/combat/reaction/burst.tres")

## Nổ 1 mục tiêu. Trả về số stack đã tiêu (0 = không có Cháy, không nổ).
static func detonate(hurt: HurtArea3D, source: Node, skill_id: StringName,
		mult := 1.0, cfg: BurstData = DEFAULT) -> int:
	if hurt == null or hurt.status == null or hurt.health == null or hurt.health.is_dead:
		return 0
	var st := hurt.status
	var stacks := st.get_stacks_with_tag(cfg.burn_tag)
	if stacks < cfg.min_stacks:
		return 0

	var power := stacks * cfg.power_per_stack * mult
	if not cfg.bonus_tags.is_empty() and st.has_any_tag(cfg.bonus_tags):
		power *= cfg.bonus_mult
	st.remove_with_tags([cfg.burn_tag])          # xóa trước: DoT không tick thêm

	var p := DamagePacket.new()
	p.source = source if is_instance_valid(source) else null
	p.skill_id = skill_id
	p.element = Constants.Element.HOA
	p.power = power
	p.tags = [&"burst"]
	p.is_reaction = true                         # không kích phản ứng khác, không áp hiệu ứng
	p.can_trigger_reaction = false
	p.apply_element_relation = false
	p.hit_position = hurt.global_position
	hurt.receive_hit(p)
	if st.has_status(cfg.consumed_status):       # sau khi nổ mới xóa Quấn quanh và cộng Cháy mới
		st.remove(cfg.consumed_status)
		if not hurt.health.is_dead and cfg.reburn_status and not st.resists(cfg.reburn_status.id):
			st.apply(cfg.reburn_status, p.source, cfg.reburn_stacks)

	EventBus.reaction_triggered.emit(hurt.owner, cfg.id, p.hit_position, stacks)
	ReactionFx.burst(hurt.owner as Node3D, stacks, cfg)
	return stacks

## Nổ mọi mục tiêu đang Cháy trong bán kính. radius <= 0: dùng cfg.default_radius.
## Trả về số mục tiêu đã nổ.
static func detonate_area(space_from: Node3D, center: Vector3, radius: float, source: Node,
		mask: int, skill_id: StringName, mult := 1.0, cfg: BurstData = DEFAULT) -> int:
	var finder := AreaBlast.new()                # chỉ mượn find_targets
	finder.source = source
	finder.radius = radius if radius > 0.0 else cfg.default_radius
	finder.mask = mask
	var seen := {}                               # 1 quái có thể có nhiều HurtArea (điểm yếu)
	var count := 0
	for hurt in finder.find_targets(space_from, center):
		if seen.has(hurt.owner):
			continue
		seen[hurt.owner] = true
		if detonate(hurt, source, skill_id, mult, cfg) > 0:
			count += 1
	return count
