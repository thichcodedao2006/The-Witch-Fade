class_name HellfireSkillData
extends SkillData

## HOA-07 Hỏa Ngục Bùng Nổ (tối thượng).
## Nhấn: thế giới dừng, tối lại, camera lùi → vòng nghi thức vẽ từ ngoài vào → đốm lửa tụ thành
## cầu lửa khổng lồ trên đầu → thế giới chạy lại. Người chơi đi chậm, cầm cầu, chuột trái ném.
## Cầu lao thẳng xuống điểm ngắm: nổ (power, bán kính area_size.x) + Cháy rồi Bùng nổ,
## để lại hố nứt cháy và bắn ra các vũng lửa. Bị đánh lúc cầm cầu: cầu vỡ, nổ yếu ngay dưới chân.
## area_shape CIRCLE: area_size.x = bán kính nổ (vòng ngắm). target_range = tầm ném.

@export_group("Nghi thức (giây)")
@export var ritual_draw := 0.5
@export var ritual_spark := 0.3
@export var ritual_gather := 0.9
@export var ritual_flare := 0.2
@export var ritual_out := 0.25
## Độ tối thế giới khi dừng (0–1).
@export_range(0.0, 1.0) var dim_amount := 0.72
## Camera lùi ra: follow_offset × hệ số này.
@export var zoom_factor := 1.22

@export_group("Cộng hưởng lửa")
## Lúc tụ cầu, mỗi stack Cháy trên quái trong bán kính này làm cầu mạnh thêm. Chỉ đếm, không xóa stack.
@export var resonance_radius := 12.0
@export var resonance_max_stacks := 30
## Power cộng thêm cho cú nổ với mỗi stack.
@export var resonance_power := 10.0

@export_group("Cầm cầu")
## Giữ quá thời gian này thì tự ném vào chỗ đang ngắm.
@export var hold_time := 6.0
## Tốc độ đi khi cầm cầu (tỉ lệ tốc độ thường).
@export_range(0.05, 1.0) var hold_speed := 0.5
## Thời gian cầu lao từ trên đầu xuống điểm ngắm.
@export var fall_time := 0.42

@export_group("Nổ")
## Cầu chạm đất: tối sầm, đứng hình bấy nhiêu giây rồi mới nổ (0 = nổ ngay).
@export var hush_time := 0.15
@export var burn_status: StatusData
## Cháy cộng cho quái dính nổ, rồi kích Bùng nổ.
@export var burn_stacks: Array[int] = [10, 10]
## Bùng nổ sau vụ nổ bao lâu (giây).
@export var burst_delay := 0.25
## Hệ số sát thương Bùng nổ do chiêu này kích.
@export var burst_mult := 1.5
@export var exhausted_time: Array[float] = [1.0, 1.0]

@export_group("Hố nứt cháy")
@export var crater_duration: Array[float] = [5.0, 5.0]
@export var crater_dps: Array[float] = [20.0, 20.0]
@export var crater_tick := 0.5
## Cứ bấy nhiêu giây trong hố thì +1 Cháy (0 = không).
@export var crater_burn_every := 1.0

@export_group("Vũng lửa")
@export var pool_count: Array[int] = [6, 8]
@export var pool_radius := 1.2
## Vũng rơi cách tâm nổ trong khoảng này (m).
@export var pool_distance := Vector2(4.5, 8.0)
@export var pool_duration := 6.0
@export var pool_dps := 25.0
@export var pool_tick := 0.5
@export var pool_burn_every := 0.5
## Thời gian cục lửa bay từ tâm nổ tới chỗ rơi (giây, ngẫu nhiên trong khoảng).
@export var pool_fly_time := Vector2(0.45, 0.65)

@export_group("Cầu vỡ (bị đánh lúc cầm)")
@export var break_power_ratio := 0.4
@export var break_radius_ratio := 0.55
@export var break_burn_stacks := 3
## Người chơi tự mất tỉ lệ máu tối đa này.
@export var break_self_damage := 0.15
@export var break_exhausted := 3.5
@export var break_crater_duration := 2.0

func get_radius(level: int) -> float:
	return get_area_size(level).x

func get_burn_stacks(level: int) -> int:
	return _i(burn_stacks, level)

func get_exhausted_time(level: int) -> float:
	return _f(exhausted_time, level)

func get_crater_duration(level: int) -> float:
	return _f(crater_duration, level)

func get_crater_dps(level: int) -> float:
	return _f(crater_dps, level)

func get_pool_count(level: int) -> int:
	return _i(pool_count, level)

func ritual_time() -> float:
	return ritual_draw + ritual_spark + ritual_gather + ritual_flare + ritual_out
