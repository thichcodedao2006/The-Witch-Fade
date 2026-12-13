class_name LeafComboStep
extends Resource

## Số liệu MỘT nhịp combo của Lá Phi Đao (MOC-00). Mảng theo cấp [Lv1, Lv2].
## kind quyết định nhịp bắn kiểu gì; chỉ nhóm thông số của kind đó được dùng.

enum Kind { FAN, ARC, WHIRL }

@export var label := ""
@export var kind: Kind = Kind.FAN
@export var power: Array[float] = [9.0, 11.0]
## Số lần áp Độc mỗi lần trúng.
@export_range(0, 10) var poison_stacks := 1
## Animation riêng của nhịp. Để trống: dùng cast_anim của skill.
@export var anim: StringName = &""
## Bắn sau chừng này giây kể từ lúc bấm (khung ra đòn của anim = impact_frame / fps).
@export var fire_delay := 0.0
## true: đứng im khi đánh (state Cast). Bị đánh trước lúc bắn: mất đòn, combo về nhịp 1.
## false: vừa đi vừa đánh.
@export var roots_caster := false
## Chỉ khi roots_caster = true: đạn bay ra rồi thì được Dash để hủy phần anim còn lại.
@export var dash_cancel_after_fire := false

@export_group("Quạt lá (FAN)")
@export var projectile_count: Array[int] = [3, 4]
## Góc giữa hai lá cạnh nhau (độ).
@export var spread_degrees := 15.0

@export_group("Vòng cung (ARC)")
## Điểm hai lá gặp nhau, cách điểm bắn (m) theo hướng ngắm.
@export var arc_distance := 5.0
## Độ phình: khoảng cách từ điểm điều khiển Bezier tới đường bắn thẳng (m).
@export var arc_bulge := 2.2
@export var arc_speed := 14.0
## Bán kính nổ khi hai lá chạm nhau. 0 = chỉ hiện hiệu ứng, không gây đòn.
@export var clash_radius := 1.0
@export var clash_power: Array[float] = [12.0, 14.0]
@export_range(0, 10) var clash_poison_stacks := 2

@export_group("Lốc lá (WHIRL)")
## Tâm lốc sinh ra cách điểm bắn (m) theo hướng ngắm.
@export var whirl_offset := 1.0
@export var whirl_speed := 5.0
## Thời gian lốc chạy (giây), chưa tính anim tan.
@export var whirl_duration := 1.0
@export var whirl_radius: Array[float] = [1.2, 1.4]
## Mỗi chừng này giây gây đòn một lần lên mọi địch trong lốc.
@export var whirl_tick := 0.25
## Tốc độ cuốn địch về tâm lốc (m/s). 0 = không cuốn.
@export var whirl_pull := 1.6

func get_power(level: int) -> float:
	return _f(power, level)

func get_projectile_count(level: int) -> int:
	var v: Variant = SkillData.pick(projectile_count, level)
	return 1 if v == null else maxi(int(v), 1)

func get_clash_power(level: int) -> float:
	return _f(clash_power, level)

func get_whirl_radius(level: int) -> float:
	return _f(whirl_radius, level)

func _f(values: Array, level: int) -> float:
	var v: Variant = SkillData.pick(values, level)
	return 0.0 if v == null else float(v)
