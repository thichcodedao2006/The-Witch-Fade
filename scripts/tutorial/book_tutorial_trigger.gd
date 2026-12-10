class_name BookTutorialTrigger
extends Node

## Đặt làm con của HUD: lần đầu một trang của Sổ phù thủy hiện ra (mở bằng phím tắt I / K / J,
## nút sổ trên HUD, bấm thẻ bên sổ hay lật Q / E đều tính) thì chiếu chuỗi hướng dẫn của trang đó.
## Chờ sổ mở / lật trang xong hẳn rồi mới chiếu. Mỗi chuỗi chỉ chiếu một lần (done_flag).

@export var inventory_sequence: TutorialSequence
@export var skills_sequence: TutorialSequence
@export var journal_sequence: TutorialSequence
## Trang phải đứng yên bao lâu (giây) trước khi chiếu.
@export var settle_time := 0.25

var _book: TWFWitchBook
var _page := ""
var _still := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS          # sổ mở thì game tạm dừng
	var hud := get_parent() as TWFHud
	if hud:
		_book = hud.get_node_or_null("WitchBook") as TWFWitchBook
	if _book == null:
		push_warning("BookTutorialTrigger: không thấy WitchBook trong HUD")
		set_process(false)

func _process(delta: float) -> void:
	if _book == null or not _book.visible or _book._opening or _book._flipping or _book._closing \
			or TutorialOverlay.active != null:
		_still = 0.0
		return
	if _book.current != _page:
		_page = _book.current
		_still = 0.0
		return
	_still += delta
	if _still < settle_time:
		return
	var seq := _sequence_for(_page)
	if seq == null or (seq.done_flag != "" and WorldState.is_set(seq.done_flag)):
		return
	var o := TutorialOverlay.new()
	o.sequence = seq
	get_tree().root.add_child(o)

func _sequence_for(page: String) -> TutorialSequence:
	match page:
		"Túi đồ": return inventory_sequence
		"Kỹ năng": return skills_sequence
		"Nhiệm vụ": return journal_sequence
	return null
