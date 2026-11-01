# res://skills/core/trap_skill.gd
class_name TrapSkill
extends SkillInstance

## Bộ thi triển skill đặt bẫy.
## 1. (Tùy chọn) Ném vật (throw_scene, gốc là ThrowArc) từ tay tới điểm nhắm, chờ chạm đất.
## 2. Giữ tối đa max_count bẫy (TrapSkillData): vượt thì bẫy cũ nhất tàn đi.
## 3. Sinh bẫy (trap_scenes) tại điểm nhắm. Bẫy tự lo phần còn lại.

## Vật bị ném. Để trống: đặt bẫy ngay tại điểm nhắm.
@export var throw_scene: PackedScene
## Bẫy theo cấp [Lv1, Lv2]. Một phần tử: dùng cho mọi cấp.
@export var trap_scenes: Array[PackedScene] = []

## Các bẫy đang tồn tại của skill này (trạng thái của chính skill, không phải của một lần dùng).
var _traps: Array[SkillEntity] = []

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	# 1. Ném, chờ chạm đất
	if throw_scene:
		var thrown := throw_scene.instantiate() as ThrowArc
		if thrown:
			world().add_child(thrown)
			thrown.launch(get_cast_origin(dir), target)
			await thrown.landed
			if not is_inside_tree() or not is_instance_valid(caster):
				return
		else:
			push_warning("%s: gốc throw_scene không phải ThrowArc" % skill_id)

	# 2. Giữ giới hạn số bẫy
	var d := data as TrapSkillData
	var max_count: int = d.get_max_count(level) if d else 2
	_traps.assign(_traps.filter(func(t): return is_instance_valid(t) and not t.is_queued_for_deletion()))
	while _traps.size() >= max_count:
		var old: SkillEntity = _traps.pop_front()
		if old.has_method("expire"):
			old.expire()
		else:
			old.queue_free()

	# 3. Đặt bẫy tại điểm nhắm
	var trap := spawn_entity(SkillData.pick(trap_scenes, level), target, level, dir)
	if trap:
		_traps.append(trap)
