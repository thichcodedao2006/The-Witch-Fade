# res://scripts/skills/data/ultimate/forest_burst_skill_data.gd
class_name ForestBurstSkillData
extends AreaSkillData

## MOC-09 Rừng Gai Trỗi Dậy (tối thượng).
## Bấm: nghi thức (thế giới dừng, trời tối, linh thú hươu, hai tay áp đất, đất nứt, rễ quắn trồi).
## Hết nghi thức: giữ phím chiêu để gồng qua 3 mức. Nhả phím / bị đánh trúng (trừ khi Vững) /
## giữ quá charge_max: rừng bùng ở mức đang có. Quái trong vùng nhận sát thương + Choáng + Độc,
## quái thường văng ra ngoài mép (không có chỗ đứng thì vào state Dead), boss / mini-boss chỉ choáng.
## Tường cây chặn quái và đạn tới khi rừng tan. Người chơi kiệt sức (khụy gối, không đi được).
## Thời gian rừng tồn tại = thời gian Choáng quái thường = control_duration [Lv1, Lv2] (6 / 7 s).
## Mini-boss / boss choáng ngắn hơn theo miniboss_duration_mult / boss_duration_mult của stun_status.

@export_group("Nghi thức (giây, tính từ lúc bấm)")
@export var ritual_time := 1.6
## Khung 4 / 14 fps của ult_moc_ritual_start: hai bàn tay chạm đất, đất bắt đầu nứt.
@export var hands_down_time := 0.2857
@export var stag_in_at := 0.15
@export var stag_out_at := 1.15
@export_range(0.0, 1.0) var dim_amount := 0.72
## Hệ số follow_offset của camera (< 1 là zoom vào, > 1 là lùi ra).
@export var zoom_ritual := 0.85
@export var zoom_forest := 1.16

@export_group("Gồng")
## Lên mức 1 / 2 / 3 sau chừng này giây gồng (tính từ lúc hết nghi thức).
@export var charge_at: Array[float] = [0.0, 0.6, 1.2]
## Giữ quá chừng này giây thì tự nhả.
@export var charge_max := 3.0
## Lên mức 3 rồi thì tự bùng sau chừng này giây (đang giữ phím cũng bùng). < 0: chờ nhả phím.
@export var full_burst_delay := 0.3
## Bán kính rừng theo mức gồng (x = mức 1, y = mức 2, z = mức 3).
@export var radius_lv1 := Vector3(3.0, 4.0, 5.0)
@export var radius_lv2 := Vector3(3.0, 4.5, 6.0)
## Sát thương theo mức gồng.
@export var power_lv1 := Vector3(60.0, 90.0, 120.0)
@export var power_lv2 := Vector3(70.0, 100.0, 130.0)
## Rung camera liên tục khi gồng theo mức (m). Lên mức: một nhịp gấp 3.
@export var hold_shake := Vector3(0.05, 0.09, 0.14)

@export_group("Bùng (theo mức gồng)")
## Khung 2 / 14 fps của ult_moc_burst: người bật lên, rừng bùng.
@export var burst_impact_time := 0.1429
@export var hitstop := Vector3(0.08, 0.14, 0.22)
@export var burst_shake := Vector3(0.25, 0.4, 0.6)
@export var burst_flash := Vector3(0.35, 0.5, 0.65)
## Choáng (resources/combat/status/stun_forest.tres). duration bị ghi đè bằng control_duration.
@export var stun_status: StatusData
## Độc Mộc (resources/combat/status/poison_moc.tres).
@export var poison_status: StatusData
@export var poison_stacks: Array[int] = [10, 12]

@export_group("Văng")
## Quái thường rơi cách mép vùng trong khoảng này (m).
@export var launch_margin := Vector2(0.8, 1.2)
@export var launch_time := 0.55
@export var launch_height := 1.6
## Điểm rơi cao hơn chân quái quá chừng này (m, vd. đỉnh vách) thì coi là không có chỗ đứng.
@export var max_step_up := 1.0

@export_group("Kiệt sức")
## Tính từ lúc rừng bùng.
@export var exhausted_time: Array[float] = [2.0, 2.0]

func get_charge_level(held: float) -> int:
	var lv := 1
	for i in charge_at.size():
		if held >= charge_at[i]:
			lv = i + 1
	return clampi(lv, 1, 3)

func get_radius(level: int, charge: int) -> float:
	return pick3(radius_lv2 if level >= 2 else radius_lv1, charge)

func get_max_radius(level: int) -> float:
	return get_radius(level, 3)

func get_charge_power(level: int, charge: int) -> float:
	return pick3(power_lv2 if level >= 2 else power_lv1, charge)

func get_zone_time(level: int) -> float:
	return get_control_duration(level)

func get_exhausted_time(level: int) -> float:
	return _f(exhausted_time, level)

func get_poison_stacks(level: int) -> int:
	return _i(poison_stacks, level)

static func pick3(v: Vector3, charge: int) -> float:
	return v[clampi(charge, 1, 3) - 1]

## Hiệu ứng lúc bùng: Choáng (thời gian = rừng) + Độc × số tầng.
func get_burst_statuses(level: int) -> Array[StatusData]:
	var out: Array[StatusData] = []
	if stun_status:
		var stun: Array[StatusData] = [stun_status]
		out.append_array(apply_control_duration(stun, level))
	if poison_status:
		for i in get_poison_stacks(level):
			out.append(poison_status)
	return out
