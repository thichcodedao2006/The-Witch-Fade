class_name SkillEmpower
extends Node

## Buff "đòn kế tiếp mạnh hơn" (HOA-02 Hỏa Tốc). Gắn làm con của Player, tên node "SkillEmpower".
## - grant(): buff chờ tối đa wait_time giây, hiện biểu tượng trên đầu.
## - Lần ra đòn kế tiếp (skill hay đòn nền) nhận buff: mọi đòn mang skill_id đó được nhân
##   (1 + ratio) trong tối đa carry_time giây. Ra đòn mới thì phần cộng của đòn trước dừng.
## - DamageCalculator gọi get_multiplier(packet.skill_id).

signal empower_changed(pending: bool)

## Thời gian tối đa đòn được buff còn nhận cộng thêm (đủ cho Phóng Hỏa phun 5 s).
@export var carry_time := 5.5

@export_group("VFX")
## HOA-02_frames.tres
@export var frames: SpriteFrames
@export var anim: StringName = &"empower"
@export var pixel_size := 0.03125
@export var icon_height := 2.0

var _from_id: StringName = &""
var _ratio := 0.0
var _pending_until := 0.0
var _active_id: StringName = &""
var _active_ratio := 0.0
var _active_until := 0.0
var _icon: AnimatedSprite3D

@onready var _caster: SkillCaster = get_parent().get_node_or_null("SkillCaster")

func _ready() -> void:
	if _caster:
		_caster.skill_cast.connect(_on_skill_cast)
	set_process(false)

## from_id: skill trao buff (lần thi triển của chính nó không ăn buff).
func grant(from_id: StringName, ratio: float, wait_time: float) -> void:
	if ratio <= 0.0:
		return
	_from_id = from_id
	_ratio = ratio
	_pending_until = _now() + wait_time
	_show_icon(true)
	set_process(true)
	empower_changed.emit(true)

func is_pending() -> bool:
	return _ratio > 0.0 and _now() < _pending_until

func get_multiplier(skill_id: StringName) -> float:
	if skill_id == &"" or skill_id != _active_id or _now() >= _active_until:
		return 1.0
	return 1.0 + _active_ratio

func _process(_delta: float) -> void:
	if not is_pending():
		_clear_pending()

func _on_skill_cast(data: SkillData, _level: int) -> void:
	_active_id = &""                               # ra đòn mới: phần cộng của đòn trước dừng
	if data == null or not is_pending() or data.id == _from_id:
		return
	_active_id = data.id
	_active_ratio = _ratio
	_active_until = _now() + carry_time
	_clear_pending()

func _clear_pending() -> void:
	var was := _ratio > 0.0
	_ratio = 0.0
	_pending_until = 0.0
	_show_icon(false)
	set_process(false)
	if was:
		empower_changed.emit(false)

func _show_icon(on: bool) -> void:
	if on and _icon == null and frames and frames.has_animation(anim):
		_icon = Vfx.make_sprite(frames, anim, pixel_size, Vector2.ZERO, true)
		get_parent().add_child(_icon)
		_icon.position = Vector3.UP * icon_height
	if _icon:
		_icon.visible = on
		if on:
			_icon.play(anim)
		else:
			_icon.stop()

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
