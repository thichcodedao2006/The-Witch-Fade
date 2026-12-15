## Thanh tiến trình của màn hình Loading, tách thành scene riêng để dùng lại (loading, lưu game, tải dữ liệu...).
## Khung vàng 3-slice, phần đã nạp màu cam lửa, tia sáng chạy theo đầu thanh, chữ phần trăm bên phải.
##
## set_target(0..1) đặt giá trị thật; thanh hiển thị đuổi theo mượt. snap_to() nhảy ngay không chạy mượt.
extends Control
class_name TWFLoadingBar

## Phát ra khi phần hiển thị chạm 100%.
signal filled

## Tốc độ đuổi theo giá trị thật (càng lớn càng nhanh).
@export var smoothing := 4.0
@export var show_percent := true:
	set(v):
		show_percent = v
		if is_node_ready():
			percent_label.visible = v
## Tia sáng nhấp nháy nhẹ.
@export var spark_pulse := 0.12

@onready var fill: TextureProgressBar = %Fill
@onready var spark: Node2D = %Spark
@onready var percent_label: Label = %Percent

var _target := 0.0
var _shown := 0.0
var _t := 0.0
var _filled_sent := false

func _ready() -> void:
	percent_label.visible = show_percent
	_apply(_shown)

func set_target(value: float) -> void:
	_target = clampf(value, 0.0, 1.0)
	if _target < 1.0:
		_filled_sent = false

func snap_to(value: float) -> void:
	set_target(value)
	_shown = _target
	_apply(_shown)

func get_shown() -> float:
	return _shown

func _process(delta: float) -> void:
	_t += delta
	if _target < _shown:
		_shown = _target
	else:
		_shown = lerpf(_shown, _target, 1.0 - exp(-smoothing * delta))
		if _target - _shown < 0.002:
			_shown = _target
	_apply(_shown)
	var s := 1.0 + sin(_t * 7.0) * spark_pulse
	spark.scale = Vector2(s, s)
	if _shown >= 1.0 and not _filled_sent:
		_filled_sent = true
		filled.emit()

func _apply(v: float) -> void:
	fill.value = v * fill.max_value
	percent_label.text = "%d%%" % int(round(v * 100.0))
	spark.position = Vector2(fill.size.x * v, fill.size.y * 0.5)
	spark.visible = v > 0.005
