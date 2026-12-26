class_name ForestBurstPreview
extends SkillPreview

## Xem trước MOC-09 Rừng Gai Trỗi Dậy: cỏ và gai lan ra qua ba mức gồng, rừng bùng lên, hóa cây,
## héo rồi rút xuống. Dùng thẳng ForestField để vẽ, nhưng tắt phần vật lý (tường gai, giữ quái, chặn đạn)
## và không gọi ForestField.burst() vì hàm đó gây đòn.

## Rừng đứng bao lâu trước khi héo (giây). Trong game lâu hơn nhiều.
@export var stand_time := 2.4

var _field: ForestField

func _build() -> float:
	var d := data as ForestBurstSkillData
	var src := _source as ForestBurstSkill
	if d == null or src == null or src.field_scene == null:
		push_warning("ForestBurstPreview: cần ForestBurstSkillData và field_scene")
		return 1.0
	_field = src.field_scene.instantiate() as ForestField
	_field.data = data
	_field.level = level
	add_child(_field)
	_field.set_physics_process(false)            # phần này dò và đẩy quái thật trong map
	_field._next_fade_check = ForestField.NEVER  # không cần vẽ thưa cây che người
	_field._shed = true                          # lá rụng do _wilt() gọi, theo nhịp của preview
	var n := ceili((d.get_max_radius(level) + 1.0) / 0.8)
	for x in range(-n, n + 1):                   # đất phẳng: khỏi dò tia tìm mặt đất
		for z in range(-n, n + 1):
			_field._heights[Vector2i(x, z)] = 0.0
	at(0.0, _field.begin)

	var t := maxf(d.ritual_time - d.hands_down_time, 0.0)
	for i in d.charge_at.size():
		at(t + d.charge_at[i], _field.set_charge.bind(i + 1))
	if not d.charge_at.is_empty():
		t += d.charge_at.back()
	t += maxf(d.full_burst_delay, 0.0) + d.burst_impact_time
	# ForestField tự tan ở zone_time, phải héo xong trước đó.
	var stand := minf(stand_time, d.get_zone_time(level) - _field.wither_time - _field.sink_time - 0.1)
	at(t, _burst.bind(d, stand))
	at(t + stand, _field._shed_leaves)
	at(t + stand + _field.wither_time, func() -> void: _field._set_all(&"end_at", _field._now))
	return t + stand + _field.wither_time + _field.sink_time

## Phần hình của ForestField.burst().
func _burst(d: ForestBurstSkillData, stand: float) -> void:
	var f := _field
	f._burst = true
	f._r = d.get_radius(level, 3)
	f._impact = f._now
	f._reach = f._r
	f._sprout()
	for it in f._pending:
		it.top = 0.0
		f._write(it)
	f._pending.clear()
	f._set_all(&"impact", f._impact)
	f._set_all(&"wilt_at", f._impact + stand)
	f._set_ground(&"radius", f._r)
	var none: Array[HurtArea3D] = []
	f._grow_trees(none)
	f._throw_dirt()
