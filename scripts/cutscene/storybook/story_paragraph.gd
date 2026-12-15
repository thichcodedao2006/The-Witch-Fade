class_name StoryParagraph
extends Node2D

## Một đoạn văn trên trang chữ: các dòng Label hiện dần từng chữ.

var lines: Array[Label] = []
var cap: Control = null
var _tween: Tween

func total_chars() -> int:
	var n := 0
	for l in lines:
		n += l.text.length()
	return n

## Hiện chữ trong `duration` giây. Gọi finish() để hiện hết ngay.
func reveal(duration: float) -> void:
	if cap:
		create_tween().tween_property(cap, "modulate:a", 1.0, 0.6)
	_tween = create_tween()
	_tween.tween_method(_set_progress, 0.0, 1.0, maxf(duration, 0.01))
	await _tween.finished

func finish() -> void:
	if _tween and _tween.is_running():
		_tween.kill()
		_tween.finished.emit()
	_set_progress(1.0)
	if cap:
		cap.modulate.a = 1.0

func is_done() -> bool:
	return _tween == null or not _tween.is_running()

func _set_progress(t: float) -> void:
	var r := int(round(t * total_chars()))
	for l in lines:
		var n := l.text.length()
		l.visible_characters = clampi(r, 0, n)
		r -= n
