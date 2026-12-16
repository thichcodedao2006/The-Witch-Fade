class_name WolfHowlSkill
extends SkillInstance

## WOLF-03 · Tru của Sói rừng: lần đầu thấy người chơi thì ngửa cổ tru, báo động mọi con sói
## trong alert_radius (kể cả sói không cùng EnemyGroup) cùng nhắm mục tiêu đó.
## Wolf.pick_attack() chọn đòn này đúng một lần mỗi lượt đuổi; EnemyAttack đặt anim = "howl", max_range = 0.

@export var alert_radius := 16.0
## Hú ra lệnh (đầu đàn): sói nghe tiếng hú chạy nhanh hơn hệ số này trong rally_time giây. 1 = không.
@export var rally_speed_mult := 1.0
@export var rally_time := 0.0
## Hú ra lệnh: xoá hồi chiêu vồ của sói nghe tiếng hú (lao vào ngay).
@export var rally_reset_pounce := false
## Màu phủ lên VFX tiếng hú (đầu đàn tím).
@export var vfx_tint := Color.WHITE
@export var vfx_frames: SpriteFrames
@export var vfx_anim: StringName = &"howl"
@export var vfx_pixel_size := 0.03125
## Cao hơn đỉnh đầu / miệng sói (Wolf.head_top_position) chừng này (mét).
@export var vfx_height := 0.2

func _execute(_level: int, _dir: Vector3, _target: Vector3) -> void:
	var wolf := caster as Wolf
	if wolf == null:
		return
	wolf.mark_howled()
	if vfx_frames and vfx_anim != &"":
		var pos := wolf.head_top_position() + Vector3.UP * vfx_height
		var s := Vfx.spawn_once(world(), vfx_frames, vfx_anim, pos, vfx_pixel_size)
		s.modulate = vfx_tint
		Vfx.draw_on_top(s)
	if not wolf.has_valid_target():
		return
	for n in get_tree().get_nodes_in_group(Wolf.PACK_GROUP):
		var other := n as Wolf
		if other == null or other == wolf or not other.is_inside_tree():
			continue
		if other.flat_distance(wolf.global_position) <= alert_radius:
			other.alert(wolf.target)
			other.mark_howled()                  # cả đàn đã nghe tru: không tru lại
			_rally(other)

## Hú ra lệnh: tăng tốc + (tùy chọn) cho vồ ngay.
func _rally(w: Wolf) -> void:
	if rally_speed_mult != 1.0 and rally_time > 0.0 and w.stats:
		w.stats.remove_by_source(&"wolf:rally")
		w.stats.add_modifier(Constants.Stat.MOVE_SPEED, Constants.ModifierOp.MULTIPLY,
			rally_speed_mult, &"wolf:rally", rally_time)
	if rally_reset_pounce and w.skill_caster and w.data:
		for a in w.data.attacks:
			if a and a.skill and a.min_range > 0.0:
				w.skill_caster.clear_cooldown(a.skill.id)
