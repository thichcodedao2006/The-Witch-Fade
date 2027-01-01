## Gói web dành cho điện thoại (preset "Web Mobile", đặc tính "web_mobile"). Mọi thay đổi chỉ dành cho điện thoại đều hỏi
## active(), để bản máy tính không bị ảnh hưởng.
## File này không được nhắc tới autoload để test chạy được ở chế độ -s.
class_name MobileWeb
extends RefCounted

const MAX_FPS := 30
## Máy chậm thì game chậm lại một chút, thay vì dồn 8 bước vật lý vào một khung rồi tụt xuống vài FPS. Từ 15 FPS trở lên 2 bước là
## đủ để game chạy đúng tốc độ. Để 3 thì một khung lỡ dài kéo khung sau dài hơn nữa: đàn ong trên Samsung A51 từ 30 FPS xuống dưới 10.
const MAX_PHYSICS_STEPS := 2
## Vật lý bằng một nửa máy tính. Game bật nội suy vật lý nên hình vẫn mượt; quãng né, nhảy, húc như cũ (physics_rate_check).
const PHYSICS_TICKS := 30

## Cho kiểm thử: coi như đang chạy gói điện thoại.
static var forced := false
## Hỏi trang web (JavaScriptBridge.eval). Thay được khi kiểm thử; trống = không có trang nào.
static var page: Callable = _eval if OS.has_feature("web") else Callable()


static func active() -> bool:
	return forced or OS.has_feature("web_mobile")


## Gọi một lần lúc khởi động.
static func apply() -> void:
	if not active():
		return
	limit_fps(Engine.max_fps)
	Engine.max_physics_steps_per_frame = MAX_PHYSICS_STEPS
	Engine.physics_ticks_per_second = PHYSICS_TICKS


## Đặt mức FPS (0 = không giới hạn). Bản điện thoại nhờ trang bỏ bớt nhịp màn hình (tools/web_export/frame_patch.py): vòng chờ của
## Godot hỏi giờ liên tục, tốn 25% CPU của Samsung A51 chỉ để đợi, máy nóng rồi tự giảm tốc.
static func limit_fps(limit: int) -> void:
	var fps := cap_fps(limit)
	if active() and page.is_valid() and str(page.call(
			"window.gameFramePacing ? (window.gameFpsLimit=%d, 'co') : 'khong'" % fps)) == "co":
		fps = 0
	Engine.max_fps = fps


static func _eval(js: String) -> Variant:
	return JavaScriptBridge.eval(js, true)


## Mức FPS được dùng thật khi Cài đặt muốn limit (0 = không giới hạn).
static func cap_fps(limit: int) -> int:
	if not active():
		return limit
	return MAX_FPS if limit <= 0 else mini(limit, MAX_FPS)
