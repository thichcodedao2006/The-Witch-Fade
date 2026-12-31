## Hiệu ứng mở khoá (sprite sheet 8×6, 30 fps): khung 0..hold_frames-1 = đang giữ chuột,
## phần còn lại = bùng nổ. Gọi set_hold(0..1) mỗi frame khi giữ, play_burst() khi đủ.
## Sheet nặng 24–35 MB nên chỉ nạp lúc bắt đầu giữ, thả khi nổ xong hoặc khi đóng sổ kỹ năng.
extends Control
class_name TWFUnlockVFX

signal finished

@export_file("*.png") var sheet_path := ""
@export var hold_frames := 26
@export var total_frames := 42
@export var fps := 30.0

@onready var sprite: Sprite2D = $Sprite

var _burst := false
## Đang nạp nền sheet_path.
var _loading := false
var _t := 0.0

func _ready() -> void:
	visible = false
	sprite.position = size * 0.5
	set_process(false)
	# Đóng sổ thì nghe qua node cha: chính node này đang ẩn nên không được báo.
	var host := get_parent() as CanvasItem
	if host:
		host.visibility_changed.connect(_on_host_visibility_changed)

func set_hold(progress: float) -> void:
	_burst = false
	visible = progress > 0.0
	if visible:
		_load_sheet(false)
	sprite.frame = clampi(int(progress * (hold_frames - 1)), 0, hold_frames - 1)

func cancel() -> void:
	_burst = false
	visible = false
	set_process(false)

func play_burst() -> void:
	_burst = true
	_t = 0.0
	visible = true
	_load_sheet(true)
	sprite.frame = hold_frames
	set_process(true)

func _process(delta: float) -> void:
	if not _burst:
		return
	_t += delta
	var f := hold_frames + int(_t * fps)
	if f >= total_frames:
		cancel()
		_release_sheet()
		finished.emit()
		return
	sprite.frame = f

## Nạp nền để đang giữ chuột không khựng; wait = phải có ảnh ngay. Bản web không có luồng nạp nền: nạp thẳng.
func _load_sheet(wait: bool) -> void:
	if sprite.texture or sheet_path == "":
		return
	if not _loading and not wait and not OS.has_feature("web"):
		_loading = ResourceLoader.load_threaded_request(sheet_path) == OK
	if not _loading:
		sprite.texture = load(sheet_path)
	elif wait or ResourceLoader.load_threaded_get_status(sheet_path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_loading = false
		sprite.texture = ResourceLoader.load_threaded_get(sheet_path)

func _release_sheet() -> void:
	if _loading:                       # phải lấy ra thì engine mới buông ảnh đã nạp nền
		_loading = false
		ResourceLoader.load_threaded_get(sheet_path)
	sprite.texture = null

func _on_host_visibility_changed() -> void:
	if not _burst and not (get_parent() as CanvasItem).is_visible_in_tree():
		_release_sheet()
