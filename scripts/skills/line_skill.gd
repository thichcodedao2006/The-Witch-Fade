# res://skills/core/line_skill.gd
class_name LineSkill
extends SkillInstance

## Sinh một hoặc nhiều thực thể dạng đường tại điểm thi triển, tỏa ra quanh hướng nhắm.
## Số đường và góc tỏa đọc từ LineSkillData. Các đường của cùng một lần thi triển
## dùng chung sổ hit_registry để mỗi mục tiêu chỉ trúng một lần.

## Scene thực thể theo cấp [Lv1, Lv2]. Một phần tử: dùng cho mọi cấp.
@export var line_scenes: Array[PackedScene] = []

func _execute(level: int, dir: Vector3, _target: Vector3) -> void:
	var d := data as LineSkillData
	var count: int = d.get_line_count(level) if d else 1
	var spread: float = d.spread_degrees if d else 0.0
	var scene: PackedScene = SkillData.pick(line_scenes, level)
	var origin := get_cast_origin(dir)
	var registry := {}                         # sổ chung của lần thi triển này
	var middle := (count - 1) * 0.5

	for i in count:
		var angle := deg_to_rad(spread * (i - middle))
		var is_main := absf(i - middle) < 0.51  # sợi giữa (hoặc một trong hai sợi giữa)
		spawn_entity(scene, origin, level, dir.rotated(Vector3.UP, angle),
			func(e: SkillEntity) -> void:
				e.set(&"hit_registry", registry)
				e.set(&"is_main", is_main))
