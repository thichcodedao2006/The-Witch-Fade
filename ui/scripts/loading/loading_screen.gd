## Màn hình Loading (hoàng hôn, lâu đài, làng): tên chương + tên vùng góc trái dưới, mẹo ở giữa,
## thanh tiến trình có tia sáng chạy theo đầu thanh, huy hiệu "ĐANG TẢI" với ngôi sao xoay ở góc phải,
## logo The Witch Fade góc trên phải. Thế giới phía sau chuyển động nhờ TWFLoadingWorld.
##
## Cấu trúc: LoadingScreen (Control phủ cửa sổ, không scale)
##   └─ Screen (khung thiết kế 1920×1080, TWFUI.fit_control thu về viewport 480×270)
##        ├─ Background  (World = tranh nền tách lớp + hiệu ứng, xem loading_world.gd)
##        ├─ Vignette    (tối dần phía dưới để chữ dễ đọc)
##        └─ UI          (Logo, Chapter, Tip, ProgressBar = loading_progress_bar.tscn, Badge)
##
## Cách dùng:
##   var ls: TWFLoadingScreen = LOADING_SCENE.instantiate()
##   add_child(ls)
##   ls.set_info("CHƯƠNG I", "Vùng đất Mộc")
##   var packed := await ls.load_scene_threaded("res://levels/level1/wood.tscn")
##   await ls.close()
extends Control
class_name TWFLoadingScreen

signal closed

@export_group("Nội dung")
@export var chapter_text := "CHƯƠNG I"
@export var title_text := "Vùng đất Mộc"
## Danh sách mẹo, đổi lần lượt mỗi tip_interval giây. Trống: giữ chữ đang có trong Tip/Label.
@export_multiline var tips: Array[String] = [
	"Mẹo: Hãy khám phá mọi ngóc ngách,\nbiết đâu bạn sẽ tìm thấy điều bất ngờ.",
	"Mẹo: Kết hợp hai nguyên tố khác nhau\nđể tạo ra phản ứng mạnh hơn.",
	"Mẹo: Trò chuyện với dân làng để nhận\nthêm nhiệm vụ và phần thưởng.",
]
@export var tip_interval := 6.0

@export_group("Tiến trình")
## Thời gian hiển thị tối thiểu (giây) để màn hình không loé lên rồi tắt.
@export var min_display_time := 1.2
@export var fade_time := 0.35
## Chạy thử: khi mở scene này trực tiếp (F6) thanh tự chạy 0→100% lặp lại.
@export var demo_when_main_scene := true

@export_group("Hiệu ứng UI")
@export var star_spin_speed := 40.0
@export var star_pulse := 0.06

@onready var screen: Control = $Screen
@onready var chapter_label: Label = %ChapterLabel
@onready var title_label: Label = %TitleLabel
@onready var tip_label: Label = %TipLabel
@onready var progress_bar: TWFLoadingBar = %ProgressBar
@onready var star: Node2D = %Star

var _t := 0.0
var _tip_idx := 0
var _tip_t := 0.0
var _closing := false
var _fade_in: Tween

func _ready() -> void:
	TWFUI.fit_control(screen, TWFUI.screen_size(self))
	get_viewport().size_changed.connect(func(): TWFUI.fit_control(screen, TWFUI.screen_size(self)))
	chapter_label.text = chapter_text
	title_label.text = title_text
	if not tips.is_empty():
		tip_label.text = tips[0]
	progress_bar.snap_to(0.0)
	modulate.a = 0.0
	_fade_in = create_tween()
	_fade_in.tween_property(self, "modulate:a", 1.0, fade_time)

func set_info(chapter: String, title: String) -> void:
	chapter_text = chapter
	title_text = title
	if is_node_ready():
		chapter_label.text = chapter
		title_label.text = title

## Giá trị thật 0..1. Thanh hiển thị (TWFLoadingBar) sẽ đuổi theo mượt mà.
func set_progress(value: float) -> void:
	progress_bar.set_target(value)

## Nạp scene ở luồng nền, cập nhật thanh theo tiến độ thật. Trả về PackedScene (null nếu lỗi).
func load_scene_threaded(path: String) -> PackedScene:
	var err := ResourceLoader.load_threaded_request(path)
	if err != OK:
		push_error("TWFLoadingScreen: không gửi được yêu cầu nạp '%s' (%d)" % [path, err])
		return null
	var progress: Array = []
	while true:
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				set_progress(float(progress[0]) * 0.95)
			ResourceLoader.THREAD_LOAD_LOADED:
				break
			_:
				push_error("TWFLoadingScreen: nạp '%s' thất bại (status %d)" % [path, status])
				return null
		await get_tree().process_frame
		if _closing:
			return null # close() gọi giữa chừng: dừng trước khi node bị free
	if not await finish():
		return null # close() gọi giữa chừng
	return ResourceLoader.load_threaded_get(path) as PackedScene

## Đặt 100%, chờ thanh chạy tới nơi và đủ min_display_time. Trả false nếu close() được gọi giữa chừng.
func finish() -> bool:
	set_progress(1.0)
	while progress_bar.get_shown() < 0.995 or _t < min_display_time:
		await get_tree().process_frame
		if _closing:
			return false # dừng trước khi node bị free
	return true

## Mờ dần rồi tự giải phóng.
func close() -> void:
	if _closing:
		return
	_closing = true
	if _fade_in:
		_fade_in.kill()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, fade_time)
	await tw.finished
	closed.emit()
	queue_free()

func _process(delta: float) -> void:
	_t += delta
	if demo_when_main_scene and get_tree().current_scene == self:
		progress_bar.set_target(minf(fmod(_t * 0.18, 1.15), 1.0))
	_update_star(delta)
	_update_tip(delta)

func _update_star(delta: float) -> void:
	star.rotation_degrees += star_spin_speed * delta
	var s := 1.0 + sin(_t * 3.0) * star_pulse
	star.scale = Vector2(s, s)

func _update_tip(delta: float) -> void:
	if tips.size() < 2:
		return
	_tip_t += delta
	if _tip_t < tip_interval:
		return
	_tip_t = 0.0
	_tip_idx = (_tip_idx + 1) % tips.size()
	var tw := create_tween()
	tw.tween_property(tip_label, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func(): tip_label.text = tips[_tip_idx])
	tw.tween_property(tip_label, "modulate:a", 1.0, 0.25)
