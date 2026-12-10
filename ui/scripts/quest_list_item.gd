## Một dòng nhiệm vụ trong cột trái của Sổ nhiệm vụ.
extends Button
class_name TWFQuestListItem

const ICON_MAIN := preload("res://assets/ui/Man_02_SoNhiemVu/QJ_Icon_Main.png")
const ICON_SIDE := preload("res://assets/ui/Man_02_SoNhiemVu/QJ_Icon_Side.png")
const INK := Color("#1a120e")
const INK2 := Color("#3a2a1c")
const FADE := Color("#6a5a48")
const BLOOD := Color("#8e1f22")

@onready var icon_rect: TextureRect = $Icon
@onready var title: Label = $Title
@onready var strike: Control = $Strike
@onready var sub: Label = $Sub
@onready var state_label: Label = $State
@onready var tag_new: Control = $TagNew
@onready var tracked_box: Control = $Tracked
@onready var divider: Control = $Divider
var quest_id := ""
## Tên dài: cuộn ngang khi đang chọn hoặc rê chuột (thay cho "…").
var _title_clip: TWFMarquee
var _done := false

func _ready() -> void:
	_title_clip = TWFMarquee.wrap(title, false)
	mouse_entered.connect(_update_marquee)
	mouse_exited.connect(_update_marquee)

func setup(q: Dictionary, type_text: String) -> void:
	quest_id = q.id
	var st: String = q.get("state", "active")
	var done := st == "done"
	icon_rect.texture = ICON_MAIN if q.get("type", "") == "main" else ICON_SIDE
	title.text = q.name
	title.add_theme_color_override("font_color", FADE if done else INK)
	sub.text = "Nhiệm vụ %s" % type_text.to_lower()
	sub.add_theme_color_override("font_color", FADE if done else INK2)
	_done = done
	tag_new.visible = st == "new"
	state_label.visible = st != "new"
	state_label.text = q.get("state_text", "")
	# Khung tên dừng trước chữ trạng thái / nhãn "Mới" để không đè lên nhau.
	var right := tag_new.position.x - 12.0
	if state_label.visible:
		var sw := state_label.get_theme_font("font").get_string_size(state_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			state_label.get_theme_font_size("font_size")).x
		right = state_label.position.x + state_label.size.x - sw - 16.0
	_title_clip.size.x = right - _title_clip.position.x
	_title_clip.refresh()
	strike.size.x = minf(title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		title.get_theme_font_size("font_size")).x + 6, _title_clip.size.x + 2)
	_update_marquee()
	state_label.add_theme_color_override("font_color", BLOOD if st == "ready" or st == "alt" else (FADE if done else INK2))
	set_tracked(q.get("tracked", false))

func set_tracked(on: bool) -> void:
	tracked_box.visible = on

func set_selected(on: bool) -> void:
	button_pressed = on
	divider.visible = not on
	_update_marquee()

func _update_marquee() -> void:
	if _title_clip == null:
		return
	_title_clip.active = button_pressed or is_hovered()
	# Đang cuộn thì ẩn gạch ngang (gạch đứng yên trông lệch với chữ đang chạy).
	strike.visible = _done and not (_title_clip.active and _title_clip.is_overflowing())
