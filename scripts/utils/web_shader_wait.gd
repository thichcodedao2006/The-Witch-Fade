## Bản web: chờ trình duyệt dịch xong gói shader dịch trước (tools/web_export/shader_warm.js).
## Vì sao: gói được dịch dần dưới nền; Godot cần shader nào mà chưa dịch xong thì cả khung hình phải dừng chờ
## 1–3 giây, nên chơi nhanh ở lần đầu sẽ khựng (cutscene đầu game, cây cầu, xóm giao thương).
## GameManager gọi lúc màn hình nạp đang che và map mới chưa vào cây, để Godot không xin shader chen ngang.
class_name WebShaderWait
extends RefCounted

## Không chờ quá chừng này (máy quá yếu, mất khung vẽ): thà vào game hơi khựng còn hơn kẹt ở màn hình nạp.
const TIMEOUT_MS := 120000

## Đã hết giờ một lần thì trình duyệt coi như kẹt: các lần chuyển khu sau không chờ lại nữa.
static var gave_up := false


## Tên khu dùng trong gói shader: tên file scene, không đuôi.
static func zone_of(area_path: String) -> String:
	return area_path.get_file().get_basename()


## Báo cho trang biết sắp vào khu nào: máy không dịch song song được (điện thoại) chỉ dịch trước shader của khu đó.
static func js_enter(area_path: String) -> void:
	EffectKinds.stop()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.ShaderWarm && window.ShaderWarm.enter && window.ShaderWarm.enter(%s)"
			% JSON.stringify(zone_of(area_path)), true)


## Tiến độ dịch trước 0..1 do trang báo. Không chạy trên web, hay trang không có ShaderWarm: 1 (không có gì để chờ).
static func js_progress() -> float:
	if not OS.has_feature("web"):
		return 1.0
	var v: Variant = JavaScriptBridge.eval(
		"(window.ShaderWarm && window.ShaderWarm.progress) ? window.ShaderWarm.progress() : 1", true)
	return 1.0 if v == null else clampf(float(v), 0.0, 1.0)


## Chờ tới khi progress() báo 1 hoặc hết timeout_ms; on_progress(p) được gọi mỗi khung lúc còn chờ. Trả tiến độ cuối.
## Đã xong từ trước, hay đã hết giờ một lần trước đó, thì trả ngay, không chờ khung nào.
static func wait(tree: SceneTree, progress: Callable, on_progress: Callable = Callable(),
		timeout_ms: int = TIMEOUT_MS) -> float:
	var p: float = progress.call()
	var t0 := Time.get_ticks_msec()
	while p < 1.0 and not gave_up:
		if Time.get_ticks_msec() - t0 >= timeout_ms:
			gave_up = true
			break
		if on_progress.is_valid():
			on_progress.call(p)
		await tree.process_frame
		p = progress.call()
	return p
