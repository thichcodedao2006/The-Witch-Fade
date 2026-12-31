## Gói web dành cho điện thoại (preset "Web Mobile", đặc tính "web_mobile"). Mọi thay đổi chỉ dành cho điện thoại đều hỏi
## active(), để bản máy tính không bị ảnh hưởng.
## File này không được nhắc tới autoload để test chạy được ở chế độ -s.
class_name MobileWeb
extends RefCounted

const MAX_FPS := 30
## Máy chậm thì game chậm lại một chút, thay vì dồn 8 bước vật lý vào một khung rồi tụt xuống vài FPS.
const MAX_PHYSICS_STEPS := 3
## Vật lý bằng một nửa máy tính. Game bật nội suy vật lý nên hình vẫn mượt; quãng né, nhảy, húc như cũ (physics_rate_check).
const PHYSICS_TICKS := 30

## Cho kiểm thử: coi như đang chạy gói điện thoại.
static var forced := false


static func active() -> bool:
	return forced or OS.has_feature("web_mobile")


## Gọi một lần lúc khởi động.
static func apply() -> void:
	if not active():
		return
	Engine.max_fps = cap_fps(Engine.max_fps)
	Engine.max_physics_steps_per_frame = MAX_PHYSICS_STEPS
	Engine.physics_ticks_per_second = PHYSICS_TICKS


## Mức FPS được dùng thật khi Cài đặt muốn limit (0 = không giới hạn).
static func cap_fps(limit: int) -> int:
	if not active():
		return limit
	return MAX_FPS if limit <= 0 else mini(limit, MAX_FPS)
