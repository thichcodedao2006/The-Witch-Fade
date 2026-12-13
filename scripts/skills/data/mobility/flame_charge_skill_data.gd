class_name FlameChargeSkillData
extends SkillData

## HOA-02 Hỏa Tốc: đạp nứt đất rồi lướt theo phím di chuyển (như lướt thường), bất tử khi lướt.
## Đường lướt để lại vệt lửa gây đòn theo nhịp. Chạm quái phía trước thì dừng ngay và nổ tại đó;
## không chạm gì thì nổ ở cuối đường. Lúc dừng: húc vai, nổ ngay phía trước người chơi:
## power sát thương + burn_stacks Cháy + Choáng nhẹ, rồi kích Bùng nổ quái đang Cháy trong vùng.
## Xong: đòn kế tiếp (skill hay đòn nền) mạnh hơn empower_ratio, buff chờ tối đa empower_wait giây.
## area_shape LINE: area_size x = quãng lướt (m), y = bề rộng vệt lửa (m).

@export_group("Lướt")
## m/s. 25 → 5 m mất 0,2 s (bằng lướt thường).
@export var dash_speed := 25.0

@export_group("Nổ cuối đường")
## Bán kính vùng nổ (m) theo cấp.
@export var blast_radius: Array[float] = [2.0, 2.5]
## Tâm vùng nổ cách người chơi bấy nhiêu mét về phía trước.
@export var blast_forward := 1.0
@export var burn_status: StatusData
## Số stack Cháy vụ nổ áp lên (áp xong mới kích Bùng nổ).
@export var burn_stacks: Array[int] = [2, 2]
## Choáng nhẹ (resources/combat/status/stun_charge.tres).
@export var stun_status: StatusData
## true: kích Bùng nổ quái đang Cháy trong vùng ngay sau vụ nổ.
@export var detonate_burn := true
## Đẩy lùi (m/s) ra xa người chơi. 0 = không đẩy.
@export var blast_knockback := 0.0

@export_group("Vệt lửa")
@export var trail_duration: Array[float] = [3.0, 3.0]
@export var trail_dps: Array[float] = [10.0, 10.0]
## Giây giữa hai nhịp gây đòn của vệt lửa.
@export var trail_tick := 0.5

@export_group("Tăng lực đòn kế tiếp")
@export var empower_ratio: Array[float] = [0.15, 0.2]
@export var empower_wait := 5.0

func get_distance(level: int) -> float:
	return get_area_size(level).x

func get_width(level: int) -> float:
	return get_area_size(level).y

func get_blast_radius(level: int) -> float:
	return _f(blast_radius, level)

func get_burn_stacks(level: int) -> int:
	return _i(burn_stacks, level)

func get_trail_duration(level: int) -> float:
	return _f(trail_duration, level)

func get_trail_dps(level: int) -> float:
	return _f(trail_dps, level)

func get_empower_ratio(level: int) -> float:
	return _f(empower_ratio, level)
