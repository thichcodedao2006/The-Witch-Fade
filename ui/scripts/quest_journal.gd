## Sổ phù thủy – trang Nhiệm vụ. Gọi set_quests(data) để đổ dữ liệu.
## data: Array[Dictionary] {
##   id, name, type ("main"|"side"), state ("active"|"new"|"ready"|"done"|"alt"), state_text,
##   giver, location, journal, tracked (bool),
##   objectives: [{text, state ("todo"|"done"|"fail"), progress, pre (bool)}],
##   rewards: [{kind ("xp"|"gold"|"item"), text}] }
extends Control
class_name TWFQuestJournal

signal track_toggled(quest_id: String, tracked: bool)
signal open_documents(quest_id: String)
signal tab_changed(tab_name: String)
signal closed

const ITEM := preload("res://ui/scenes/quest/quest_list_item.tscn")
const OBJ := preload("res://ui/scenes/quest/objective_row.tscn")
const CHIP := preload("res://ui/scenes/quest/reward_chip.tscn")
const TYPE_TEXT := {"main": "Chính", "side": "Phụ"}
## Mép phải khung tên quest (theo quest_journal.tscn: Detail/Title offset_right).
const TITLE_RIGHT := 1580.0

@onready var book: TWFBookFrame = $Book
@onready var filters: HBoxContainer = $Left/Filters
@onready var list: VBoxContainer = $Left/Scroll/List
@onready var count_label: Label = $Left/Count
@onready var empty_label: Label = $Left/Empty
@onready var detail: Control = $Detail
@onready var d_kind: Label = $Detail/Kind
@onready var d_title: Label = $Detail/Title
@onready var d_giver: Label = $Detail/Meta/Giver/Text
@onready var d_giver_box: Control = $Detail/Meta/Giver
@onready var d_loc: Label = $Detail/Meta/Location/Text
@onready var d_loc_box: Control = $Detail/Meta/Location
@onready var d_stamp: Control = $Detail/Stamp
@onready var d_scroll: ScrollContainer = $Detail/Scroll
@onready var d_journal: Label = $Detail/Scroll/Box/Journal
@onready var d_objs: VBoxContainer = $Detail/Scroll/Box/Objectives
@onready var d_rew_head: Control = $Detail/Scroll/Box/RewardHead
@onready var d_rewards: HFlowContainer = $Detail/Scroll/Box/Rewards
@onready var d_received: Label = $Detail/Scroll/Box/Rewards/Received
## Nút Theo dõi: bật = hiện trên HUD + dấu địa điểm trên minimap.
@onready var btn_track: Button = $Detail/Buttons/Track
@onready var btn_docs: Button = $Detail/Buttons/Docs
var _data: Array = []
## Tên quest dài: cuộn ngang thay vì cắt "…".
var _title_clip: TWFMarquee
var _filter := "all"
var _selected := ""

func _ready() -> void:
	# phủ kín khung hiển thị và giữ tỉ lệ
	TWFUI.fit_control_centered(self, TWFUI.screen_size(self))
	if Engine.is_editor_hint(): return
	get_viewport().size_changed.connect(func(): TWFUI.fit_control_centered(self, TWFUI.screen_size(self)))
	for b in filters.get_children():
		b.pressed.connect(_on_filter.bind(String(b.get_meta("filter"))))
	_title_clip = TWFMarquee.wrap(d_title)
	book.tab_pressed.connect(func(t: String): tab_changed.emit(t))
	btn_track.toggle_mode = true
	btn_track.toggled.connect(_set_tracked)
	btn_docs.pressed.connect(func(): open_documents.emit(_selected))
	_rebuild_list()

func set_quests(data: Array) -> void:
	_data = data
	_rebuild_list()

func _on_filter(f: String) -> void:
	_filter = f
	for b in filters.get_children():
		b.set_pressed_no_signal(String(b.get_meta("filter")) == f)
	_rebuild_list()

func _match(q: Dictionary) -> bool:
	# Nhiệm vụ đã xong chỉ nằm ở tab "Đã xong", không hiện ở Tất cả / Chính / Phụ.
	var done: bool = q.get("state", "") == "done"
	match _filter:
		"main": return q.type == "main" and not done
		"side": return q.type == "side" and not done
		"done": return done
	return not done

func _clear(box: Node, keep: Array = []) -> void:
	for c in box.get_children():
		if c in keep: continue
		box.remove_child(c)
		c.queue_free()

func _rebuild_list() -> void:
	_clear(list)
	var first := ""
	var still := false
	var n := 0
	for q in _data:
		if not _match(q): continue
		var it: TWFQuestListItem = ITEM.instantiate()
		list.add_child(it)
		it.setup(q, TYPE_TEXT.get(q.type, ""))
		it.pressed.connect(_select.bind(String(q.id)))
		n += 1
		if first == "": first = q.id
		if q.id == _selected: still = true
	count_label.text = "%d nhiệm vụ" % n
	empty_label.visible = n == 0
	detail.visible = n > 0
	if not still: _selected = first
	if _selected != "": _select(_selected)

func _quest(id: String) -> Dictionary:
	for q in _data:
		if q.id == id: return q
	return {}

func _select(id: String) -> void:
	_selected = id
	for it in list.get_children(): it.set_selected(it.quest_id == id)
	var q := _quest(id)
	if q.is_empty(): return
	var done: bool = q.get("state", "") == "done"
	d_kind.text = ("Nhiệm vụ %s · %s" % [TYPE_TEXT.get(q.type, "").to_lower(), q.get("state_text", "")]).to_upper()
	d_title.text = q.name
	# Quest đã xong: con dấu nằm bên phải tên → thu khung tên lại cho khỏi đè.
	_title_clip.size.x = (d_stamp.position.x - 12.0 if done else TITLE_RIGHT) - _title_clip.position.x
	_title_clip.refresh()
	d_giver.text = "Người giao: " + q.get("giver", "")
	d_giver_box.visible = q.get("giver", "") != ""
	d_loc.text = q.get("location", "")
	d_loc_box.visible = q.get("location", "") != ""
	d_journal.text = q.get("journal", "")
	d_scroll.scroll_vertical = 0
	d_stamp.visible = done
	_clear(d_objs)
	for o in q.get("objectives", []):
		var r: TWFObjectiveRow = OBJ.instantiate()
		d_objs.add_child(r)
		r.setup(o)
	_clear(d_rewards, [d_received])
	var rewards: Array = q.get("rewards", [])
	d_rew_head.visible = not rewards.is_empty()
	for rw in rewards:
		var ch: TWFRewardChip = CHIP.instantiate()
		d_rewards.add_child(ch)
		ch.setup(rw.kind, rw.text, done)
	d_rewards.move_child(d_received, -1)
	d_received.visible = done and not rewards.is_empty()
	btn_track.visible = not done
	btn_track.set_pressed_no_signal(q.get("tracked", false))
	_update_track_text()

## Mỗi loại (chính / phụ) theo dõi tối đa 1 nhiệm vụ một lúc. Theo dõi = hiện trên HUD + dấu địa điểm trên minimap.
func _set_tracked(on: bool) -> void:
	var type: String = _quest(_selected).get("type", "")
	for q in _data:
		if q.type == type:
			q.tracked = on and q.id == _selected
	for it in list.get_children(): it.set_tracked(_quest(it.quest_id).get("tracked", false))
	_update_track_text()
	track_toggled.emit(_selected, on)

func _update_track_text() -> void:
	btn_track.text = "Bỏ theo dõi" if btn_track.button_pressed else "Theo dõi"

## Esc không đóng sổ nữa (Esc dành cho Cài đặt). Đóng / mở sổ bằng phím open_book (mặc định Tab) ở TWFWitchBook.
