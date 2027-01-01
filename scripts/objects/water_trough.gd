class_name WaterTrough
extends StaticBody3D

## Máng nước cho ngựa: ngựa uống thì cạn dần, cạn hẳn thì báo needs_water để người nuôi đi lấy nước về đổ.
## Ai uống, ai đổ do TroughStep trong lịch sinh hoạt quyết định; máng chỉ giữ mực nước.

## Mực nước lúc vào map (0 = cạn, 1 = đầy).
@export_range(0.0, 1.0) var level := 1.0
## Ngựa uống bao nhiêu phần máng mỗi giây.
@export var drink_per_second := 0.06
## Đổ nước đầy bao nhiêu phần máng mỗi giây.
@export var refill_per_second := 0.25

@export_group("Mặt nước")
@export var water: MeshInstance3D
## Độ cao mặt nước lúc sắp cạn và lúc đầy (mét, so với gốc máng).
@export var low_y := 0.11
@export var full_y := 0.33
## Lòng máng hẹp dần xuống đáy: bề ngang mặt nước lúc sắp cạn so với lúc đầy.
@export var low_width := 0.75

## Bật khi cạn hẳn, chỉ tắt khi đã đổ đầy: đang đổ dở thì ngựa chưa uống, người nuôi còn đổ tiếp.
var needs_water := false

func _ready() -> void:
	assert(water != null, "WaterTrough: chưa gán 'water'")
	_set_level(level)

func drink(delta: float) -> void:
	_set_level(level - drink_per_second * delta)

func refill(delta: float) -> void:
	_set_level(level + refill_per_second * delta)

func _set_level(value: float) -> void:
	level = clampf(value, 0.0, 1.0)
	if level <= 0.0:
		needs_water = true
	elif level >= 1.0:
		needs_water = false
	water.visible = level > 0.0
	water.position.y = lerpf(low_y, full_y, level)
	water.scale.x = lerpf(low_width, 1.0, level)
