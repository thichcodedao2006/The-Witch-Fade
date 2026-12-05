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

	EventBus.reaction_triggered.emit(hurt.owner, cfg.id, p.hit_position)
	_spawn_vfx(hurt, cfg)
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
	if count > 0 and cfg.shake_strength > 0.0 and space_from.is_inside_tree():
		space_from.get_tree().call_group(Constants.Groups.CAMERA_RIG, &"shake",
			cfg.shake_strength, 0.15)
	return count

static func _spawn_vfx(hurt: HurtArea3D, cfg: BurstData) -> void:
	if cfg.vfx_frames == null or not cfg.vfx_frames.has_animation(cfg.vfx_anim):
		return
	var target := hurt.owner as Node3D
	if target == null or target.get_parent() == null:
		return
	Vfx.spawn_once(target.get_parent(), cfg.vfx_frames, cfg.vfx_anim,
		target.global_position + Vector3.UP * cfg.vfx_height, cfg.vfx_pixel_size)
