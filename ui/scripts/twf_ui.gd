## Hằng số chung của bộ UI.
## Khung thiết kế 1920×1080 = 4 × viewport 480×270 của dự án → Root thu về 0.25.
## Asset trong res://assets/ui/Man_* vẽ đúng kích thước khung thiết kế (K = 1).
class_name TWFUI

const K := 1.0
const SCREEN := Vector2(1920, 1080)
## Từ giữa trang sổ tới mép ngoài hai thẻ bên phải (BookFrame/Tabs), chừa vài px lề.
const PAGE_HALF_WIDTH := 864.0

## Phủ kín vùng `viewport_size` bằng một Control thiết kế cho khung SCREEN:
## thu phóng đồng đều (không méo), phần dư theo chiều rộng/cao được nới cho anchor.
static func fit_control(c: Control, viewport_size: Vector2) -> void:
	var s: float = minf(viewport_size.x / SCREEN.x, viewport_size.y / SCREEN.y)
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.scale = Vector2(s, s)
	c.position = Vector2.ZERO
	c.size = viewport_size / s
	
## Giống fit_control nhưng giữ khung SCREEN 1920×1080 ở GIỮA màn hình
## (phần dư chia đều 2 bên) — dùng cho các trang Sổ phù thủy có layout tọa độ cố định.
## Chơi bằng cảm ứng thì phóng thêm (TWFTouch.PAGE_ZOOM) cho chữ và nút đủ to.
static func fit_control_centered(c: Control, viewport_size: Vector2) -> void:
	var s := page_scale(viewport_size)
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.scale = Vector2(s, s)
	c.size = SCREEN
	c.position = ((viewport_size - SCREEN * s) * 0.5).floor()

## Tỉ lệ của một trang sổ / cài đặt trên cỡ màn hình này. Màn không đủ rộng (16:9, máy tính bảng)
## thì phóng ít lại, kẻo các thẻ bên phải lọt ra ngoài màn hình.
static func page_scale(viewport_size: Vector2) -> float:
	var s := minf(viewport_size.x / SCREEN.x, viewport_size.y / SCREEN.y) * TWFTouch.page_zoom()
	return minf(s, viewport_size.x * 0.5 / PAGE_HALF_WIDTH)

## Kích thước khung hiển thị: trong editor = khung đường xanh (viewport đặt trong Project Settings),
## khi chạy game = cửa sổ thật.
static func screen_size(node: Node) -> Vector2:
	if Engine.is_editor_hint():
		return Vector2(ProjectSettings.get_setting("display/window/size/viewport_width", 480),
			ProjectSettings.get_setting("display/window/size/viewport_height", 270))
	return node.get_viewport().get_visible_rect().size

## Đổi toạ độ màn hình (pixel viewport, vd. từ Camera3D.unproject_position)
## sang toạ độ cục bộ của `parent` (Control đã bị fit_control thu phóng).
static func screen_to_local(parent: CanvasItem, screen_pos: Vector2) -> Vector2:
	return parent.get_global_transform().affine_inverse() * screen_pos

## Định dạng số kiểu Việt Nam: 1240 → "1.240"
static func fmt_int(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
