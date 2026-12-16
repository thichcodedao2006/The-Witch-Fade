class_name TWFPictureViewerUI
extends Control

## Panel xem tranh cỡ lớn (chỉ để ngắm). Đóng bằng Esc / phím tương tác / nút ✕.
## Không tự đóng: phát close_requested để PicturePanelBinder trả điều khiển cho người chơi.

signal close_requested

@export var fade_time: float = 0.2

@onready var picture: TextureRect = $Frame/Picture
@onready var close_btn: Button = $CloseBtn

var _tween: Tween


func _ready() -> void:
	add_to_group(&"esc_menu_blocker")    # đang xem tranh thì Esc không bật menu Cài đặt
	visible = false
	close_btn.pressed.connect(_request_close)


func open_panel(texture: Texture2D) -> void:
	assert(texture != null, "TWFPictureViewerUI: thiếu texture")
	picture.texture = texture
	visible = true
	_fade_to(1.0)


func close_panel() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	visible = false
	modulate.a = 1.0


func _request_close() -> void:
	close_requested.emit()


func _fade_to(alpha: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", alpha, fade_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _unhandled_input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e.is_action_pressed(&"ui_cancel") or e.is_action_pressed(&"interact"):
		_request_close()
	get_viewport().set_input_as_handled()      # đang xem tranh: nuốt mọi phím
