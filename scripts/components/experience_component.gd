class_name ExperienceComponent
extends Node

## Cấp độ, XP, điểm kỹ năng của Player.
## - Dữ liệu nằm trong WorldState: tự lưu cùng save, không mất khi Player bị tạo lại.
## - Nguồn XP: nghe EventBus.xp_granted (quái bị hạ, quest hoàn thành…).
## - Không biết HUD: chỉ phát signal, hud_binder nối vào.

## XP trong cấp hiện tại / XP cần để lên cấp kế tiếp (needed = 0: đã cấp tối đa).
signal xp_changed(current: int, needed: int)
signal level_changed(level: int)
## Vừa lên cấp (có thể lên nhiều cấp một lúc). points: điểm kỹ năng nhận được.
signal leveled_up(level: int, points: int)
signal skill_points_changed(points: int)

const F_LEVEL := "player.level"
const F_XP := "player.xp"
const F_POINTS := "player.skill_points"

@export var max_level := 20
## XP cần từ cấp L lên L+1 = base_xp × L^growth  (1→2: 100, 2→3: 283, 3→4: 520…)
@export var base_xp := 100.0
@export var growth := 1.5
@export var skill_points_per_level := 1
## Nhân XP khi hạ quái (XP thưởng quest / vật phá được giữ nguyên).
## Mở ulti cần cấp 10 (~11.100 XP); cả map Mộc gốc chỉ cho ~1.030 XP từ quái → ×10 để sớm thử được ulti.
@export var enemy_xp_multiplier := 10.0

func _ready() -> void:
	EventBus.xp_granted.connect(_on_xp_granted)
	_emit_all.call_deferred()            # để HUD vẽ ngay giá trị đã load

# =================== Đọc ===================

func get_level() -> int:
	return int(WorldState.get_flag(F_LEVEL, 1))

func get_xp() -> int:
	return int(WorldState.get_flag(F_XP, 0))

func get_skill_points() -> int:
	return int(WorldState.get_flag(F_POINTS, 0))

func xp_to_next(level: int = get_level()) -> int:
	if level >= max_level:
		return 0
	return roundi(base_xp * pow(level, growth))

# =================== Ghi ===================

## Cộng XP, có thể lên nhiều cấp cùng lúc.
func add_xp(amount: int) -> void:
	var level := get_level()
	if amount <= 0 or level >= max_level:
		return
	var xp := get_xp() + amount
	var gained := 0
	while level < max_level and xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		gained += 1
	if level >= max_level:
		xp = 0
	WorldState.set_flag(F_XP, xp)
	if gained > 0:
		var points := gained * skill_points_per_level
		WorldState.set_flag(F_LEVEL, level)
		WorldState.add_counter(F_POINTS, points)
		level_changed.emit(level)
		skill_points_changed.emit(get_skill_points())
		leveled_up.emit(level, points)
	xp_changed.emit(xp, xp_to_next(level))

## Tiêu điểm kỹ năng (cây kỹ năng). Không đủ thì trả về false.
func spend_skill_points(amount: int = 1) -> bool:
	if amount <= 0 or get_skill_points() < amount:
		return false
	WorldState.add_counter(F_POINTS, -amount)
	skill_points_changed.emit(get_skill_points())
	return true

# =================== Nội bộ ===================

func _on_xp_granted(amount: int, source: Object) -> void:
	if source is EnemyCharacter:
		amount = roundi(amount * enemy_xp_multiplier)
	add_xp(amount)

func _emit_all() -> void:
	level_changed.emit(get_level())
	xp_changed.emit(get_xp(), xp_to_next())
	skill_points_changed.emit(get_skill_points())
