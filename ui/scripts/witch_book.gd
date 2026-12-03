## Bộ điều khiển "Sổ phù thủy": mở / đóng sổ, chuyển giữa các trang, tạm dừng game khi sổ mở.
## Phím mặc định không dùng Input Map (không sửa project.godot): đổi trong Inspector.
extends Control
class_name TWFWitchBook

signal opened(page_name: String)
signal closed

@export var key_inventory: Key = KEY_I
@export var key_skills: Key = KEY_K
@export var key_journal: Key = KEY_J
@export var key_prev: Key = KEY_Q
@export var key_next: Key = KEY_E
## Tạm dừng game (GameManager → MENU) khi sổ mở.
@export var pause_game := true

## Tên tab → node trang. Thứ tự = thứ tự tab trên sổ.
@onready var pages := {
	"Túi đồ": $Inventory,
	"Kỹ năng": $Skills,
	"Nhiệm vụ": $Journal,
}
var current := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for page_name in pages:
		var page: Control = pages[page_name]
		page.visible = false
		if page.has_signal("tab_changed"):
			page.tab_changed.connect(_on_tab_changed)
		if page.has_signal("closed"):
			page.closed.connect(close)

func is_open() -> bool:
	return visible

func open(page_name: String) -> void:
	if not pages.has(page_name):
		push_warning("TWFWitchBook: không có trang '%s'" % page_name)
		return
	if not visible and pause_game:
		GameManager.set_state(Constants.GameState.MENU)
	visible = true
	_show(page_name)
	opened.emit(page_name)

func close() -> void:
	if not visible:
		return
	for p in pages.values(): p.visible = false
	visible = false
	current = ""
	if pause_game and GameManager.state == Constants.GameState.MENU:
		GameManager.set_state(Constants.GameState.PLAYING)
	closed.emit()

func toggle(page_name: String) -> void:
	if visible and current == page_name:
		close()
	else:
		open(page_name)

func _show(page_name: String) -> void:
	for n in pages:
		pages[n].visible = n == page_name
	current = page_name

func _step(dir: int) -> void:
	var names: Array = pages.keys()
	var i := names.find(current)
	_show(names[wrapi(i + dir, 0, names.size())])

func _on_tab_changed(tab_name: String) -> void:
	if pages.has(tab_name):
		_show(tab_name)

func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
	var handled := true
	if code == key_inventory:
		toggle("Túi đồ")
	elif code == key_skills:
		toggle("Kỹ năng")
	elif code == key_journal:
		toggle("Nhiệm vụ")
	elif visible and code == key_prev:
		_step(-1)
	elif visible and code == key_next:
		_step(1)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
