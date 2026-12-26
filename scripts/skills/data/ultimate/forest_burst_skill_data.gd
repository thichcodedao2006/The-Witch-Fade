# res://scripts/skills/data/ultimate/forest_burst_skill_data.gd
class_name ForestBurstSkillData
extends AreaSkillData

## MOC-09 Rừng Gai Trỗi Dậy (tối thượng).
## Bấm: nghi thức (thế giới dừng, trời tối, linh thú hươu, hai tay áp đất, cỏ và gai lan ra).
## Hết nghi thức: giữ phím chiêu để gồng qua 3 mức. Bị đánh vẫn gồng tiếp. Nhả phím / giữ quá
## charge_max: rừng gai đâm lên ở mức đang có. Quái trong vùng nhận sát thương + Choáng + Quấn quanh + Độc,
## quái thường bị xiên và giữ tại chỗ, boss / mini-boss chỉ choáng.
## Mỗi con bị choáng có một dây hút sinh lực nối về người chơi (hồi máu). Nhấn lại phím chiêu, hoặc chờ
## hết giờ: cú siết, gai chạy từ vành vào tâm rồi đâm mọi quái trong rừng.
## Vành gai chặn quái và đạn tới khi rừng tan. Người chơi kiệt sức (quỳ một gối, không đi được).
## Thời gian rừng tồn tại = thời gian Choáng quái thường = control_duration [Lv1, Lv2] (6 / 7 s).
## Mini-boss / boss choáng ngắn hơn theo miniboss_duration_mult / boss_duration_mult của stun_status.

@export_group("Nghi thức (giây, tính từ lúc bấm)")
@export var ritual_time := 0.8
## Khung 4 / 14 fps của ult_moc_ritual_start: hai bàn tay chạm đất, đất bắt đầu nứt.
@export var hands_down_time := 0.2857
@export var stag_in_at := 0.05
@export var stag_out_at := 0.62
@export_range(0.0, 1.0) var dim_amount := 0.72
## Hệ số follow_offset của camera (< 1 là zoom vào, > 1 là lùi ra).
@export var zoom_ritual := 0.85
@export var zoom_forest := 1.16

@export_group("Gồng")
## Lên mức 1 / 2 / 3 sau chừng này giây gồng (tính từ lúc hết nghi thức).
@export var charge_at: Array[float] = [0.0, 0.35, 0.7]
## Giữ quá chừng này giây thì tự nhả.
@export var charge_max := 3.0
## Lên mức 3 rồi thì tự bùng sau chừng này giây (đang giữ phím cũng bùng). < 0: chờ nhả phím.
@export var full_burst_delay := 0.15
## Bán kính rừng theo mức gồng (x = mức 1, y = mức 2, z = mức 3).
@export var radius_lv1 := Vector3(3.0, 4.0, 5.0)
@export var radius_lv2 := Vector3(3.0, 4.5, 6.0)
## Sát thương theo mức gồng.
@export var power_lv1 := Vector3(60.0, 80.0, 100.0)
@export var power_lv2 := Vector3(70.0, 90.0, 115.0)
## Rung camera liên tục khi gồng theo mức (m). Lên mức: một nhịp gấp 3.
@export var hold_shake := Vector3(0.05, 0.09, 0.14)

@export_group("Bùng (theo mức gồng)")
## Khung thứ ba của ult_moc_burst: hai tay bung hết cỡ, gai đâm lên.
@export var burst_impact_time := 0.14
@export var hitstop := Vector3(0.08, 0.14, 0.22)
@export var burst_shake := Vector3(0.35, 0.5, 0.7)
## Choáng (resources/combat/status/stun_forest.tres). duration bị ghi đè bằng control_duration.
@export var stun_status: StatusData
## Quấn quanh (resources/combat/status/entangle.tres): mồi để đòn Hỏa kích Bùng Cháy. Thời gian = Choáng.
@export var entangle_status: StatusData
## Độc Mộc (resources/combat/status/poison_moc.tres).
@export var poison_status: StatusData
@export var poison_stacks: Array[int] = [5, 6]

@export_group("Dây hút sinh lực")
## resources/combat/status/life_drain.tres: sát thương mỗi giây, tỉ lệ hồi máu. duration bị ghi đè.
@export var drain_status: StatusData
## Sát thương mỗi giây cộng thêm cho mỗi tầng Độc trên quái lúc nối dây.
@export var drain_dps_per_poison := 1.0
## Người chơi ra ngoài mép rừng quá chừng này mét thì mọi dây đứt.
@export var drain_leash := 3.0
## Quái thường đang bị nối dây không xuống dưới 1 máu, để cú siết kết liễu. Boss / mini-boss không áp dụng.
@export var drain_keeps_alive := true

@export_group("Siết gai (nhấn lại)")
## Sát thương theo mức gồng.
@export var crush_power_lv1 := Vector3(100.0, 150.0, 200.0)
@export var crush_power_lv2 := Vector3(115.0, 170.0, 225.0)
## Sau khi bùng chừng này giây mới nhấn siết được.
@export var crush_ready_time := 0.5
## Dây giật căng, gai chạy từ vành vào tâm chừng này giây rồi mới đâm. Không còn dây: crush_windup_no_drain.
@export var crush_windup := 0.46
@export var crush_windup_no_drain := 0.15

@export_group("Kiệt sức")
## Tính từ lúc rừng bùng tới lúc bắt đầu đứng dậy. Khuỵu + thở + đứng dậy ≈ 1,3 giây.
@export var exhausted_time: Array[float] = [1.34, 1.34]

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

func get_crush_power(level: int, charge: int) -> float:
	return pick3(crush_power_lv2 if level >= 2 else crush_power_lv1, charge)

## Dây hút cho một con quái đang có poison tầng Độc.
func make_drain_status(level: int, poison: int) -> StatusData:
	var s: StatusData = drain_status.duplicate()
	s.duration = get_control_duration(level)
	s.damage_per_second += drain_dps_per_poison * poison
	return s

func get_zone_time(level: int) -> float:
	return get_control_duration(level)

func get_exhausted_time(level: int) -> float:
	return _f(exhausted_time, level)

func get_poison_stacks(level: int) -> int:
	return _i(poison_stacks, level)

static func pick3(v: Vector3, charge: int) -> float:
	return v[clampi(charge, 1, 3) - 1]

## Hiệu ứng lúc bùng: Choáng, Quấn quanh (thời gian = rừng) + Độc × số tầng.
func get_burst_statuses(level: int) -> Array[StatusData]:
	var out: Array[StatusData] = []
	if stun_status:
		var control: Array[StatusData] = [stun_status]
		out.append_array(apply_control_duration(control, level))
	if entangle_status:
		var e: StatusData = entangle_status.duplicate()
		e.duration = get_control_duration(level)
		e.vfx_frames = null                        # gai xiên đã là hình của nó, khỏi vẽ thêm vòng dây dưới chân
		out.append(e)
	if poison_status:
		for i in get_poison_stacks(level):
			out.append(poison_status)
	return out
