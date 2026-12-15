class_name StoryArt
extends Node2D

## Tranh minh hoạ (khung 1000×920) của Sổ chuyện. Đặt các lớp nền, rối, hiệu ứng làm con,
## và một AnimationPlayer tên "Anim" chứa các hành động (StoryArtStep gọi theo tên).

## Chạy ngay khi trang hiện ra (để trống nếu không cần).
@export var autoplay := &""
## Các node bị "ánh nến" làm chập chờn sáng tối.
@export var flicker_nodes: Array[NodePath] = []
@export var flicker_strength := 0.08

@onready var anim: AnimationPlayer = get_node_or_null(^"Anim")

var _t := 0.0
var _flick: Array[CanvasItem] = []

func _ready() -> void:
	for p in flicker_nodes:
		var n := get_node_or_null(p) as CanvasItem
		if n:
			_flick.append(n)

func on_shown() -> void:
	if autoplay != &"" and anim and anim.has_animation(autoplay):
		anim.play(autoplay)

func play(name: StringName, wait := true) -> void:
	if anim == null or not anim.has_animation(name):
		push_warning("%s: không có animation '%s'" % [self.name, name])
		return
	anim.play(name)
	if wait:
		await anim.animation_finished

func _process(dt: float) -> void:
	_t += dt
	if _flick.is_empty():
		return
	var f := 0.82 + 0.1 * sin(_t * 8.3) + 0.08 * sin(_t * 21.7)
	var v := 1.0 - flicker_strength + flicker_strength * (f - 0.64) / 0.36
	for n in _flick:
		n.self_modulate = Color(v, v, v)
