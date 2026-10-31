# res://skills/moc/MOC-01_vine_whip/vine_whip.gd
class_name VineWhip
extends SkillEntity

## MOC-01 Roi Dây Leo.
## Dây vươn dần (animation lash), vùng va chạm dài theo dây, mỗi mục tiêu trúng một lần.
## Trúng: gây Làm chậm + hiệu ứng trúng. Chờ pull_delay rồi:
##   Lv2 (pull_distance > 0): chạy pull, giật mục tiêu về phía người dùng.
##   Lv1: chạy retract, thu dây.

@export var slow_status: StatusData
@export var hit_effect: PackedScene

@export_group("Khớp animation")
## Chờ sau hiệu ứng thi triển rồi dây roi mới hiện ra (khớp độ dài hiệu ứng).
@export var cast_delay := 0.15
## Thời gian animation lash vươn hết dây (số frame ÷ FPS).
@export var extend_time := 0.15
## Khoảng cách pixel từ gốc dây tới đầu roi lúc vươn hết.
@export var vine_px := 102.0
@export var hit_height := 1.6
@export var toward_camera := 0.5

@onready var _pivot: Node3D = $Pivot
@onready var _area: HitArea3D = $Pivot/HitArea3D
@onready var _shape: CollisionShape3D = $Pivot/HitArea3D/CollisionShape3D
@onready var _visual: Node3D = $Visual
@onready var _vine: AnimatedSprite3D = $Visual/Vine
@onready var _cast_fx: AnimatedSprite3D = $Visual/CastEffect
var _length := 6.0
var _width := 1.2
var _box: BoxShape3D
var _hit: Dictionary = {}
var _hit_targets: Array[Node3D] = []

func _ready() -> void:
	var line := data as LineSkillData
	var size := area_size()
	_length = size.x
	_width = size.y

	# Hướng: va chạm nằm trên mặt đất, hình ảnh nằm dọc mặt đất và lật về camera
	Orient.face_ground(_pivot, aim_dir)
	Orient.face_along_ground(_visual, global_position, aim_dir, toward_camera)
	_vine.pixel_size = _length / vine_px

	# Vùng va chạm bắt đầu từ độ dài 0
	_box = BoxShape3D.new()
	_shape.shape = _box
	_set_reach(0.0)

	var statuses: Array[StatusData] = []
	if slow_status:
		statuses.append(slow_status)
	if line:
		statuses = line.apply_control_duration(statuses, level)
	setup_hit_area(_area, data.get_power(level), statuses)

		# 1. Hiệu ứng thi triển chạy trước, dây roi chưa hiện
	_vine.visible = false
	_vine.stop()
	if _cast_fx:
		_cast_fx.visible = true
		_cast_fx.play()
		_cast_fx.animation_finished.connect(func(): _cast_fx.visible = false, CONNECT_ONE_SHOT)
		if cast_delay > 0.0:
			await wait(cast_delay)
		else:
			await _cast_fx.animation_finished
	else:
		await wait(cast_delay)
	if not still_valid():
		return

	# 2. Dây vươn ra, đâm xuyên: ai nằm trên đường thì trúng ngay lúc đầu roi chạm tới
	_vine.visible = true
	_vine.play(&"lash")
	await _extend()
	if not still_valid():
		return
	await _finish_lash()                      # chờ animation lash chạy hết
	if not still_valid():
		return

	# 3. Rút dây về. Lv2: kéo mọi mục tiêu đã trúng về cùng lúc với dây.
	var anim := &"retract"
	var pull := line.get_pull_distance(level) if line else 0.0
	if pull > 0.0 and not _hit_targets.is_empty():
		if _vine.sprite_frames.has_animation(&"pull"):
			anim = &"pull"
		var duration := _anim_length(anim)
		for t in _hit_targets:
			_pull(t, pull, line.pull_min_distance, duration)
	await _play_and_wait(anim)
	queue_free()

# ---------- Vươn dây ----------

func _extend() -> void:
	var t := 0.0
	while t < extend_time:
		t += get_physics_process_delta_time()
		_set_reach(minf(t / extend_time, 1.0) * _length)
		await get_tree().physics_frame
		if not still_valid():
			return
		_hit_new_targets()
	_set_reach(_length)
	await get_tree().physics_frame
	if still_valid():
		_hit_new_targets()

## Vùng va chạm từ gốc dây, dài reach mét về phía +X của Pivot.
func _set_reach(reach: float) -> void:
	reach = maxf(reach, 0.05)
	_box.size = Vector3(reach, hit_height, _width)
	_shape.position = Vector3(reach * 0.5, 0.0, 0.0)

func _hit_new_targets() -> void:
	for a in _area.get_overlapping_areas():
		if _hit.has(a):
			continue
		_hit[a] = true
		if _area.hit(a):
			var target := a.owner as Node3D
			if target:
				_hit_targets.append(target)
			shake_camera(0.05, 0.06)
			if hit_effect:
				var fx: Node3D = hit_effect.instantiate()
				get_parent().add_child(fx)
				fx.global_position = a.global_position + Vector3.UP * 0.8

# ---------- Animation ----------

## Chờ animation lash chạy hết (dây đứng yên ở frame cuối).
func _finish_lash() -> void:
	if _vine.animation == &"lash" and _vine.is_playing():
		await _vine.animation_finished

func _play_and_wait(anim: StringName) -> void:
	if _vine.sprite_frames and _vine.sprite_frames.has_animation(anim):
		_vine.play(anim)
		await _vine.animation_finished

# ---------- Giật địch ----------
## Độ dài (giây) của một animation trên dây roi.
func _anim_length(anim: StringName) -> float:
	var sf := _vine.sprite_frames
	if sf == null or not sf.has_animation(anim):
		return 0.15
	var fps := sf.get_animation_speed(anim)
	if fps <= 0.0:
		return 0.15
	var units := 0.0
	for i in sf.get_frame_count(anim):
		units += sf.get_frame_duration(anim, i)
	return units / fps

func _pull(target: Node3D, distance: float, min_distance: float, duration: float) -> void:
	if not is_instance_valid(target) or not is_instance_valid(caster):
		return
	var to_target := target.global_position - caster.global_position
	to_target.y = 0.0
	var dist := to_target.length()
	var new_dist := maxf(dist - distance, min_distance)
	if new_dist >= dist:
		return
	var dest := caster.global_position + to_target.normalized() * new_dist
	dest.y = target.global_position.y
	target.create_tween().tween_property(target, "global_position", dest, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
