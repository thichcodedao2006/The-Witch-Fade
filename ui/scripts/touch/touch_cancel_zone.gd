class_name TWFTouchCancelZone
extends TWFTouchButton
## Vòng X: kéo chiêu đang ngắm vào đây rồi thả thì hủy.

@export var cold_color := Color("#15110E")
@export var hot_color := Color("#8E2A22")

var hot := false:
	set(v):
		if v != hot:
			hot = v
			queue_redraw()

func _draw_content(center: Vector2, r: float) -> void:
	draw_circle(center, r, hot_color if hot else cold_color, true, -1.0, true)
