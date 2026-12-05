# res://skills/moc/MOC-04_spike_trap/spike_trap.gd
class_name SpikeTrap
extends SkillEntity

## MOC-04 Bãi Gai.
## Nền bãi (SpikeArea) tự xuất hiện → idle. Xong thì bãi bắt đầu chờ quái.
## Quái giẫm lên: gai đâm lên (Spikes), gây đòn mọi quái trong bãi → hồi rearm_time → chờ tiếp.
## Hết lifetime, hoặc bộ thi triển gọi expire() khi vượt số bãi tối đa: nền bãi mờ dần rồi biến mất.

@export var slow_status: StatusData
## Lv2: mỗi lần đâm cắm thêm Gai.
@export var thorn_status: StatusData
@export var thorn_stacks_lv2 := 2
## Hiệu ứng mỗi lần đâm (tùy chọn).
@export var trigger_effect: PackedScene

@export_group("Tên animation")
## Animation gai đâm lên trên Spikes.
@export var anim_trigger: StringName = &"trigger"

@export_group("Node trong scene")
@export var hit_area: HitArea3D
## Nền bãi nằm phẳng (tự xuất hiện rồi idle, mờ dần khi bãi tàn).
@export var area: SpikeArea
## Gai đâm lên (billboard). Ẩn khi không đâm.
@export var spikes: AnimatedSprite3D

var _armed := false
var _expired := false
var _rearm_time := 1.0

func _ready() -> void:
	var d := data as TrapSkillData
	_rearm_time = d.rearm_time if d else 1.0

	# Hiệu ứng mỗi lần đâm: Làm chậm, Lv2 thêm Gai
	var statuses: Array[StatusData] = []
	if slow_status:
		statuses.append(slow_status)
	if level >= 2 and thorn_status:
		for i in thorn_stacks_lv2:
			statuses.append(thorn_status)
	if d:
		statuses = d.apply_control_duration(statuses, level)
	setup_hit_area(hit_area, data.get_power(level), statuses)
	hit_area.ground_only = true                  # quái bay bay qua không kích gai
	hit_area.area_entered.connect(_on_area_entered)

	spikes.visible = false

	# Tự tàn khi hết thời gian tồn tại
	var lifetime: float = d.get_lifetime(level) if d else 10.0
	get_tree().create_timer(lifetime, false).timeout.connect(expire)

	# Chờ nền bãi xuất hiện xong rồi mới bắt đầu chờ quái
	if not area.is_idle:
		await area.appeared
	if _expired:
		return
	_arm()

# =================== Đâm ===================

## Sẵn sàng đâm. Có quái (dưới đất) đang đứng sẵn trong bãi thì đâm ngay.
func _arm() -> void:
	if _expired:
		return
	_armed = true
	for a in hit_area.get_overlapping_areas():
		if hit_area.can_reach(a):
			_trigger()
			return

func _on_area_entered(area: Area3D) -> void:
	if hit_area.can_reach(area):
		_trigger()

func _trigger() -> void:
	if not _armed or _expired:
		return
	_armed = false

	if trigger_effect:
		var fx: Node3D = trigger_effect.instantiate()
		get_parent().add_child(fx)
		fx.global_position = global_position
	if hit_area.hit_once() > 0:
		shake_camera(0.05, 0.08)

	# Gai đâm lên rồi ẩn đi; nền bãi vẫn ở idle
	spikes.visible = true
	for p in find_children("*", "GPUParticles3D", true, false):
		(p as GPUParticles3D).restart()
	if spikes.sprite_frames and spikes.sprite_frames.has_animation(anim_trigger):
		spikes.play(anim_trigger)
		await spikes.animation_finished
	spikes.visible = false
	if _expired:
		return

	# Hồi rồi sẵn sàng đâm lại
	await get_tree().create_timer(_rearm_time, false).timeout
	_arm()

# =================== Tàn ===================

## Tàn đi: hết thời gian, hoặc bộ thi triển gọi khi vượt số bãi tối đa.
func expire() -> void:
	if _expired:
		return
	_expired = true
	_armed = false
	hit_area.set_deferred("monitoring", false)
	spikes.visible = false
	await area.fade_out()
	queue_free()
