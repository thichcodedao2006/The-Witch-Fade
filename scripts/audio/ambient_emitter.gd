## Âm môi trường tại một chỗ trong map (ếch ở hồ, dân làng nói chuyện…): phát lặp, nhỏ dần theo
## khoảng cách tới Player (tai nghe đặt ở Player). Stream phải bật lặp trong tab Import.
## Có thể chỉ phát sau / trước khi một cờ cốt truyện bật (vd. làng hết bị ong tấn công mới có tiếng chợ).
class_name AmbientEmitter
extends AudioStreamPlayer3D

## Âm lượng khi phát đầy (dB).
@export_range(-40.0, 12.0) var loud_db := 0.0
## Chỉ phát khi cờ này đã bật (trống = luôn phát).
@export var play_after_flag := ""
## Thôi phát khi cờ này bật (trống = không bao giờ thôi).
@export var stop_after_flag := ""
@export var fade_time := 2.0

var _tween: Tween

func _ready() -> void:
	autoplay = false
	if bus == &"Master":
		bus = &"SFX"                            # chịu thanh trượt Hiệu ứng trong Cài đặt
	EventBus.flag_changed.connect(_on_flag_changed)
	_refresh()

func _should_play() -> bool:
	if stream == null:
		return false
	if play_after_flag != "" and not WorldState.is_set(play_after_flag):
		return false
	if stop_after_flag != "" and WorldState.is_set(stop_after_flag):
		return false
	return true

func _on_flag_changed(flag: String, _value: Variant) -> void:
	if flag == play_after_flag or flag == stop_after_flag:
		_refresh()

func _refresh() -> void:
	var on := _should_play()
	if on == playing:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if on:
		volume_db = -60.0
		# Bắt đầu ở chỗ ngẫu nhiên để nhiều nguồn cùng file không kêu đồng thanh.
		play(randf() * maxf(stream.get_length() - 1.0, 0.0))
		_tween.tween_property(self, "volume_db", loud_db, fade_time)
	else:
		_tween.tween_property(self, "volume_db", -60.0, fade_time)
		_tween.tween_callback(stop)
