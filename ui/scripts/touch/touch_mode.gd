class_name TWFTouch
## Chế độ cảm ứng (UI mobile), dùng chung cho mọi màn.
## - Bản điện thoại / trình duyệt điện thoại: bật sẵn và luôn bật.
## - Máy khác (laptop có màn cảm ứng, iPad giả dạng máy tính): bật khi chạm màn hình,
##   tắt khi bấm phím hoặc chuột thật.
## Chỗ nào có nhãn phím thì hỏi is_active(); đổi chế độ sẽ gọi lại các listener của
## TWFSettings.add_keybind_listener nên nhãn tự vẽ lại, không cần nối thêm.

## Trang sổ và trang cài đặt phóng thêm chừng này lần khi chơi bằng cảm ứng.
const PAGE_ZOOM := 1.25

enum State { UNKNOWN, OFF, ON }

static var _state := State.UNKNOWN
static var _listeners: Array[Callable] = []

static func is_active() -> bool:
	if _state == State.UNKNOWN:
		_state = State.ON if is_mobile_build() else State.OFF
	return _state == State.ON

static func is_mobile_build() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

static func set_active(on: bool) -> void:
	if on == is_active():
		return
	_state = State.ON if on else State.OFF
	var alive: Array[Callable] = []
	for cb in _listeners:
		if cb.is_valid():
			alive.append(cb)
			cb.call()
	_listeners = alive
	TWFSettings.refresh_key_labels()
	# Các trang sổ tự căn lại theo size_changed; độ phóng vừa đổi nên báo chúng căn lại.
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.root.size_changed.emit()

## Gọi mỗi khi bật / tắt chế độ cảm ứng.
static func add_listener(cb: Callable) -> void:
	if not _listeners.has(cb):
		_listeners.append(cb)

static func remove_listener(cb: Callable) -> void:
	_listeners.erase(cb)

static func page_zoom() -> float:
	return PAGE_ZOOM if is_active() else 1.0

## Đổi chế độ theo thiết bị người chơi vừa dùng.
static func observe(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		set_active(true)
		return
	if is_mobile_build() or not event.is_pressed():
		return
	var real_mouse := event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION
	if event is InputEventKey or real_mouse:
		set_active(false)
