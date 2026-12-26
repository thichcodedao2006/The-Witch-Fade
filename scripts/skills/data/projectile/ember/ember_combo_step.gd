class_name EmberComboStep
extends Resource

## Số liệu MỘT nhịp combo của Tàn Lửa. Mảng power theo cấp [Lv1, Lv2].

@export var label := ""
@export var power: Array[float] = [24.0, 28.0]
@export_range(1, 5) var projectile_count := 1
## Góc giữa hai viên cạnh nhau (độ).
@export var spread_degrees := 0.0
## Bán kính nổ (m). 0 = không nổ, chỉ trúng một mục tiêu.
@export var explode_radius := 1.0
## Bay hết tầm hoặc chạm tường cũng nổ (đòn heavy).
@export var explode_at_end := false
@export_range(0, 30) var burn_stacks := 1
## Gồng trước khi bắn (giây). Bị đánh trong lúc gồng: mất đòn, combo về đầu.
@export var windup := 0.0
## true: đứng im khi đánh (vào state Cast). false: vừa đi vừa đánh.
@export var roots_caster := false
## Chỉ khi roots_caster = true: đạn bay ra rồi thì được Dash để hủy phần anim còn lại.
@export var dash_cancel_after_fire := false
## Animation riêng của nhịp. Để trống: dùng cast_anim của skill.
@export var anim: StringName = &""
## Đạn riêng của nhịp (gốc: Ember). Để trống: dùng projectile_scenes của skill.
@export var projectile_scene: PackedScene
## Hình lớn dần trong tay lúc gồng (windup > 0). Để trống: không có.
@export var charge_scene: PackedScene
## Hệ số kích thước viên đạn (> 1: đạn to, dùng hiệu ứng nổ lớn).
@export var visual_scale := 1.0

@export_group("Âm thanh")
## Hệ số cao độ cho tiếng bắn và tiếng nổ của nhịp này (< 1: trầm, nặng; > 1: cao, mỏng).
@export_range(0.5, 2.0) var sound_pitch := 1.0
## Cộng thêm âm lượng (dB) cho tiếng bắn và tiếng nổ của nhịp này.
@export_range(-12.0, 12.0) var sound_volume_db := 0.0

func get_power(level: int) -> float:
	var v: Variant = SkillData.pick(power, level)
	return 0.0 if v == null else float(v)
