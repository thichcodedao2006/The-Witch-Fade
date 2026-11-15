@tool
## Sổ phù thủy – tab Nhiệm vụ. Gọi set_quests(data) để đổ dữ liệu.
## data: Array[Dictionary] {
##   id, name, type ("main"|"side"), state ("active"|"new"|"done"|"alt"), state_text,
##   giver, location, journal, tracked (bool),
##   objectives: [{text, state ("todo"|"done"|"fail"), progress, pre (bool)}],
##   rewards: [{kind ("xp"|"gold"|"pact"|"item"), text}] }
extends Control
class_name TWFQuestJournal

signal track_toggled(quest_id: String, tracked: bool)
signal mark_on_map(quest_id: String)
signal open_documents(quest_id: String)
signal tab_changed(tab_name: String)
signal closed

const ITEM := preload("res://assets/ui/05_Godot/Scenes/Quest/QuestListItem.tscn")
const OBJ := preload("res://assets/ui/05_Godot/Scenes/Quest/ObjectiveRow.tscn")
const CHIP := preload("res://assets/ui/05_Godot/Scenes/Quest/RewardChip.tscn")
const TYPE_TEXT := {"main": "Chính", "side": "Phụ"}

@onready var tabs: HBoxContainer = $TabBar/Tabs
@onready var filters: HBoxContainer = $Left/Filter/Buttons
@onready var list: VBoxContainer = $Left/Scroll/List
@onready var d_kind: Label = $Detail/Box/Head/Info/Kind
@onready var d_title: Label = $Detail/Box/Head/Info/Title
@onready var d_giver: Label = $Detail/Box/Head/Info/Meta/Giver
@onready var d_loc: Label = $Detail/Box/Head/Info/Meta/Location
@onready var d_track: CheckBox = $Detail/Box/Head/Track
@onready var d_journal: Label = $Detail/Box/Journal
@onready var d_objs: VBoxContainer = $Detail/Box/Objectives
@onready var d_rewards: HFlowContainer = $Detail/Box/Rewards
@onready var btn_map: Button = $Detail/Box/Buttons/MarkMap
@onready var btn_docs: Button = $Detail/Box/Buttons/Docs
var _data: Array = []
var _filter := "all"
var _selected := ""

func _ready() -> void:
	# phủ kín khung hiển thị (đường xanh trong editor / cửa sổ khi chạy) và giữ tỉ lệ
	TWFUI.fit_control(self, TWFUI.screen_size(self))
	if Engine.is_editor_hint(): return
	get_viewport().size_changed.connect(func(): TWFUI.fit_control(self, TWFUI.screen_size(self)))
	for b in filters.get_children():
		b.pressed.connect(_on_filter.bind(String(b.get_meta("filter"))))
	for b in tabs.get_children():
		if b is Button: b.pressed.connect(func(): tab_changed.emit(b.text))
	d_track.toggled.connect(_set_tracked)
	btn_map.pressed.connect(func(): mark_on_map.emit(_selected))
	btn_docs.pressed.connect(func(): open_documents.emit(_selected))

func set_quests(data: Array) -> void:
	_data = data
	_rebuild_list()

func _on_filter(f: String) -> void:
	_filter = f
	_rebuild_list()

func _match(q: Dictionary) -> bool:
	match _filter:
		"main": return q.type == "main"
		"side": return q.type == "side" and q.state != "done"
		"done": return q.state == "done"
	return true

func _rebuild_list() -> void:
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	var first := ""
	var still := false
	for q in _data:
		if not _match(q): continue
		var it := ITEM.instantiate()
		list.add_child(it)
		it.setup(q, TYPE_TEXT.get(q.type, ""))
		it.pressed.connect(_select.bind(String(q.id)))
		if first == "": first = q.id
		if q.id == _selected: still = true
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
	d_kind.text = ("Nhiệm vụ %s · %s" % [TYPE_TEXT.get(q.type, "").to_lower(), q.get("state_text", "")]).to_upper()
	d_title.text = q.name
	d_giver.text = "Người giao: " + q.get("giver", "")
	d_loc.text = q.get("location", "")
	d_journal.text = q.get("journal", "")
	d_track.set_pressed_no_signal(q.get("tracked", false))
	for c in d_objs.get_children():
		d_objs.remove_child(c)
		c.queue_free()
	for o in q.get("objectives", []):
		var r := OBJ.instantiate()
		d_objs.add_child(r)
		r.setup(o)
	for c in d_rewards.get_children():
		d_rewards.remove_child(c)
		c.queue_free()
	for rw in q.get("rewards", []):
		var ch := CHIP.instantiate()
		d_rewards.add_child(ch)
		ch.setup(rw.kind, rw.text)

## Chỉ theo dõi 1 nhiệm vụ một lúc
func _set_tracked(on: bool) -> void:
	for q in _data:
		q.tracked = on and q.id == _selected
	for it in list.get_children(): it.set_tracked(_quest(it.quest_id).get("tracked", false))
	track_toggled.emit(_selected, on)

func _unhandled_input(e: InputEvent) -> void:
	if Engine.is_editor_hint(): return
	if e.is_action_pressed("ui_cancel"):
		closed.emit()
		accept_event()
