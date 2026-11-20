class_name EmberSkill
extends ProjectileSkill

## HOA-00 Tàn Lửa — đòn nền hệ Hỏa, có combo.
## Bắn liên tục trong combo_window: nhịp 1 → 2 → 3 → 1… Nhịp cuối: đạn to và mạnh hơn.
## Nhịp combo là trạng thái GIỮA các lần bắn nên được phép lưu ở biến thành viên.

## Cho HUD sau này (vd. hiện 3 chấm lửa). step tính từ 1.
signal combo_step_changed(step: int, steps: int)

var _step := 0                    # nhịp của phát đang bắn, tính từ 0
var _last_cast_time := -1000.0

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	var d := data as EmberSkillData
	if d == null:
		push_warning("%s: cần EmberSkillData" % skill_id)
		super._execute(level, dir, target)
		return

	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_cast_time > d.combo_window:
		_step = 0                                     # nghỉ quá lâu: về nhịp 1
	else:
		_step = (_step + 1) % d.combo_steps           # 1 → 2 → 3 → 1
	_last_cast_time = now
	combo_step_changed.emit(_step + 1, d.combo_steps)

	super._execute(level, dir, target)                # bắn; mỗi viên đi qua _configure_projectile

func is_empowered_step() -> bool:
	var d := data as EmberSkillData
	return d != null and _step == d.combo_steps - 1

## Chạy TRƯỚC khi viên đạn vào thế giới.
func _configure_projectile(p: Projectile3D, _index: int, _level: int) -> void:
	if not is_empowered_step():
		return
	var d := data as EmberSkillData
	p.power *= d.empowered_power_mult
	var ember := p as Ember
	if ember:
		ember.empower(d.empowered_scale)
