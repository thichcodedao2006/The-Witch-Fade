## Hằng số chung của bộ UI. K = tỉ lệ asset so với bản thiết kế 1920×1080 (khung màn hình 1080×920).
class_name TWFUI

const K := 0.6
const SCREEN := Vector2(1080, 920)

## Phủ kín vùng `viewport_size` bằng một Control thiết kế cho khung SCREEN:
## thu phóng đồng đều (không méo), phần dư theo chiều rộng/cao được nới cho anchor.
static func fit_control(c: Control, viewport_size: Vector2) -> void:
	var s: float = minf(viewport_size.x / SCREEN.x, viewport_size.y / SCREEN.y)
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.scale = Vector2(s, s)
	c.position = Vector2.ZERO
	c.size = viewport_size / s

## Kích thước khung hiển thị: trong editor = khung đường xanh (viewport đặt trong Project Settings),
## khi chạy game = cửa sổ thật.
static func screen_size(node: Node) -> Vector2:
	if Engine.is_editor_hint():
		return Vector2(ProjectSettings.get_setting("display/window/size/viewport_width", 1080),
			ProjectSettings.get_setting("display/window/size/viewport_height", 920))
	return node.get_viewport().get_visible_rect().size
