# res://skills/core/trap_skill.gd
class_name TrapSkill
extends SkillInstance

## Bộ thi triển skill đặt bẫy.
## 1. (Tùy chọn) Chờ throw_delay (khớp lúc vật rời tay trong anim) rồi ném vật (throw_scene,
##    gốc là ThrowArc) từ tay tới điểm nhắm, chờ chạm đất.
## 2. Giữ tối đa max_count bẫy (TrapSkillData): vượt thì bẫy cũ nhất tàn đi.
## 3. Sinh bẫy (trap_scenes) tại điểm nhắm. Bẫy tự lo phần còn lại.

## Vật bị ném. Để trống: đặt bẫy ngay tại điểm nhắm.
@export var throw_scene: PackedScene
## Bẫy theo cấp [Lv1, Lv2]. Một phần tử: dùng cho mọi cấp.
@export var trap_scenes: Array[PackedScene] = []
## Chờ bao lâu (giây) sau khi bấm mới ném: lúc vật rời tay trong anim (vd. seed_flick khung 5 = 0,3125 s).
@export var throw_delay := 0.0

## Các bẫy đang tồn tại của skill này (trạng thái của chính skill, không phải của một lần dùng).
var _traps: Array[SkillEntity] = []

func _execute(level: int, dir: Vector3, target: Vector3) -> void:
	place_trap(level, dir, target)

## Ném (nếu có) rồi đặt một bẫy. Lớp con gọi lại để ném thêm (vd. Bãi Gai ném liên tiếp).
func place_trap(level: int, dir: Vector3, target: Vector3) -> void:
	if throw_delay > 0.0:
		await get_tree().create_timer(throw_delay, false).timeout
		if not is_inside_tree() or not is_instance_valid(caster):
			return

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
	get_traps()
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

## Các bẫy còn sống (bỏ bẫy đã xóa / đang xóa khỏi danh sách).
func get_traps() -> Array[SkillEntity]:
	_traps.assign(_traps.filter(func(t): return is_instance_valid(t) and not t.is_queued_for_deletion()))
	return _traps
