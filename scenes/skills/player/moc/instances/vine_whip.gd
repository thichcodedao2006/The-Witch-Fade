# res://skills/moc/MOC-01_vine_whip/vine_whip.gd
class_name VineWhip
extends SkillEntity

## MOC-01 Roi Dây Leo — một sợi roi.
## Luồng: hiệu ứng thi triển → dây vươn dần (lash), vùng va chạm dài theo dây, đâm xuyên:
##        ai nằm trên đường thì trúng ngay lúc đầu roi chạm tới (sát thương + Làm chậm)
##        → lash chạy hết → rút dây về.
##        Lv2 (pull_distance > 0): mọi mục tiêu sợi này đã trúng bị kéo về cùng lúc với dây.
## Nhiều sợi trong một lần thi triển (LineSkill): mỗi sợi gây đòn độc lập;
## chỉ sợi chính (is_main) khóa / mở khóa di chuyển người dùng.

@export var slow_status: StatusData
## Hiệu ứng khi đầu roi trúng mục tiêu (tùy chọn).
@export var hit_effect: PackedScene

@export_group("Khớp animation")
## Chờ sau khi hiệu ứng thi triển bắt đầu rồi dây mới hiện ra. 0 = chờ hiệu ứng chạy hết.
@export var cast_delay := 0.0
## Thời gian animation lash vươn hết dây (số frame ÷ FPS).
@export var extend_time := 0.15
## Khoảng cách pixel từ gốc dây tới đầu roi lúc vươn hết (đo trên sheet).
@export var vine_px := 102.0
## Chiều cao vùng va chạm (mét), đủ bao thân quái.
@export var hit_height := 1.6
## Đẩy hình về phía camera (mét) để gốc dây không bị thân người dùng che.
@export var toward_camera := 0.2

@export_group("Tên animation")
@export var anim_lash: StringName = &"lash"
@export var anim_retract: StringName = &"retract"
@export var anim_pull: StringName = &"pull"

@export_group("Cảm giác trúng đòn")
## Dừng hình khi trúng (giây thật). 0 = không dừng.
@export var hitstop_time := 0.06
@export var shake_strength := 0.06
@export var shake_time := 0.08

@onready var _pivot: Node3D = $Pivot
@onready var _area: HitArea3D = $Pivot/HitArea3D
@onready var _shape: CollisionShape3D = $Pivot/HitArea3D/CollisionShape3D
@onready var _visual: Node3D = $Visual
@onready var _vine: AnimatedSprite3D = $Visual/Vine
@onready var _cast_fx: AnimatedSprite3D = get_node_or_null("Visual/CastEffect") as AnimatedSprite3D

## Sợi chính: khóa / mở khóa di chuyển người dùng. LineSkill gán.
var is_main := true

var _length := 6.0
var _width := 1.2
var _box: BoxShape3D
var _hit: Dictionary = {}                     # vùng sợi này đã xét (mỗi mục tiêu một lần mỗi sợi)
var _hit_targets: Array[Node3D] = []          # mục tiêu sợi này đánh trúng (để giật ở Lv2)

func _ready() -> void:
	if is_main:
		caster.lock_movement(3.0)             # giới hạn an toàn; mở khóa trong _exit_tree()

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
	_vine.play(anim_lash)
	await _extend()
	if not still_valid():
		return
	await _finish_lash()                      # chờ lash chạy hết
	if not still_valid():
		return

	# 3. Rút dây về. Lv2: kéo mọi mục tiêu sợi này đã trúng về cùng lúc với dây.
	var anim := anim_retract
	var pull: float = line.get_pull_distance(level) if line else 0.0
	if pull > 0.0 and not _hit_targets.is_empty():
		if _vine.sprite_frames.has_animation(anim_pull):
			anim = anim_pull
		var duration := maxf(SkillEntity.anim_length(_vine, anim), 0.1)
		for t in _hit_targets:
			_pull(t, pull, line.pull_min_distance, duration)
	await _play_and_wait(anim)
	queue_free()

func _exit_tree() -> void:
	if is_main and is_instance_valid(caster):
		caster.unlock_movement()

# =================== Vươn dây ===================

## Kéo dài vùng va chạm theo thời gian, gây đòn mục tiêu mới lọt vào mỗi frame.
func _extend() -> void:
	var t := 0.0
	while t < extend_time:
		t += get_physics_process_delta_time()
		_set_reach(minf(t / extend_time, 1.0) * _length)
		await get_tree().physics_frame          # chờ engine cập nhật vùng chồng lên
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
	var hit_any := false
	for a in _area.get_overlapping_areas():
		if _hit.has(a):
			continue                               # sợi này đã xét vùng này rồi
		_hit[a] = true
		if _area.hit(a):
			hit_any = true
			var target := a.owner as Node3D
			if target:
				_hit_targets.append(target)
			if hit_effect:
				var fx: Node3D = hit_effect.instantiate()
				get_parent().add_child(fx)
				fx.global_position = a.global_position + Vector3.UP * 0.8

	if hit_any:
		shake_camera(shake_strength, shake_time)
		if hitstop_time > 0.0:
			ScreenFX.hitstop(hitstop_time)
# =================== Animation ===================

## Chờ animation lash chạy hết (dây đứng yên ở frame cuối).
func _finish_lash() -> void:
	if _vine.animation == anim_lash and _vine.is_playing():
		await _vine.animation_finished

func _play_and_wait(anim: StringName) -> void:
	if _vine.sprite_frames and _vine.sprite_frames.has_animation(anim):
		_vine.play(anim)
		await _vine.animation_finished

# =================== Giật địch ===================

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
