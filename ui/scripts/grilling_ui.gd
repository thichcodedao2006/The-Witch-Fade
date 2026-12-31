class_name TWFGrillingUI
extends Control

## Giao diện nướng cá trên HUD (khung 1920×1080): hàng chọn cá, gợi ý phím, câu nhắc, bảng kết quả.
## Nhận dữ liệu thuần từ HudBinder, gửi thao tác chuột qua signal action. Không tham chiếu gameplay.

## select (int): chọn cá · turn (-1..1): giữ nút xoay · confirm: nút F · back: nút Esc.
signal action(name: StringName, value: Variant)

@export var card_style: StyleBox
@export var card_selected_style: StyleBox
@export var good_color := Color(1, 0.866667, 0.490196)
@export var burnt_color := Color(0.93, 0.56, 0.42)
@export var fade_time := 0.2
@export var message_time := 1.8

@onready var picker: Control = $Bottom/Picker
@onready var cards: Array[Node] = $Bottom/Picker/Rows/Cards.get_children()
@onready var result: Control = $Bottom/Result
@onready var result_icon: TextureRect = $Bottom/Result/Row/Icon
@onready var result_name: Label = $Bottom/Result/Row/Text/Name
@onready var result_text: Label = $Bottom/Result/Row/Text/Effect
@onready var result_detail: Label = $Bottom/Result/Row/Text/Detail
@onready var turn_left: Button = $Bottom/Hints/Items/TurnLeft
@onready var turn_right: Button = $Bottom/Hints/Items/TurnRight
@onready var turn_text: Label = $Bottom/Hints/Items/TurnText
@onready var confirm: Button = $Bottom/Hints/Items/Confirm
@onready var confirm_text: Label = $Bottom/Hints/Items/ConfirmText
@onready var back: Button = $Bottom/Hints/Items/Back
@onready var back_text: Label = $Bottom/Hints/Items/BackText
@onready var tutorial: Control = $Tutorial
@onready var message: Control = $Message
@onready var message_label: Label = $Message/Label

var _state: StringName = &"closed"
var _message_left := 0.0
var _fade: Tween


func _ready() -> void:
	visible = false
	set_process(false)
	for i in cards.size():
		(cards[i] as Button).pressed.connect(func() -> void: action.emit(&"select", i))
	turn_left.button_down.connect(_on_turn.bind(-1))
	turn_right.button_down.connect(_on_turn.bind(1))
	for b: Button in [turn_left, turn_right]:
		b.button_up.connect(_on_turn.bind(0))
	confirm.pressed.connect(func() -> void: action.emit(&"confirm", null))
	back.pressed.connect(func() -> void: action.emit(&"back", null))
	_refresh_key_labels()
	TWFSettings.add_keybind_listener(_refresh_key_labels)


func show_state(state: StringName, payload: Dictionary) -> void:
	if state == &"message":
		_show_message(String(payload.get("text", "")))
		return
	_state = state
	_message_left = 0.0
	message.visible = false
	picker.visible = state == &"picking"
	result.visible = state == &"result"
	tutorial.visible = state == &"cooking" and bool(payload.get("first", false))
	match state:
		&"picking":
			_fill_cards(payload.get("fish", []), int(payload.get("index", 0)))
			_set_hints("Chọn cá", "Nướng", "Rời bếp")
			_open()
		&"cooking":
			_set_hints("Giữ để xoay, hoặc kéo %s" % ["ngón tay" if TWFTouch.is_active() else "chuột"], "Nhấc cá", "Bỏ ngang")
			_open()
		&"result":
			_fill_result(payload)
			_set_hints("", "Nướng con nữa" if payload.get("again", false) else "",
				"Chọn cá khác" if payload.get("can_pick", false) else "Rời bếp")
			_open()
		_:
			_close()


func _process(delta: float) -> void:
	if _message_left <= 0.0:
		return
	_message_left -= delta
	message.modulate.a = clampf(_message_left / 0.3, 0.0, 1.0)
	message.visible = _message_left > 0.0


func _fill_cards(list: Array, index: int) -> void:
	for i in cards.size():
		var card := cards[i] as Button
		card.visible = i < list.size()
		if not card.visible:
			continue
		var d: Dictionary = list[i]
		var free := int(d.get("free", 0))
		var have := int(d.get("have", 0))
		(card.get_node("Icon") as TextureRect).texture = d.get("icon")
		(card.get_node("Name") as Label).text = String(d.get("name", ""))
		var note := card.get_node("Note") as Label
		note.text = String(d.get("hint", ""))
		if free <= 0:
			note.text = "Để dành cho nhiệm vụ" if have > 0 else "Chưa có"
		(card.get_node("Count") as Label).text = "×%d" % free if free > 0 else ""
		var style := card_selected_style if i == index else card_style
		for s: StringName in [&"normal", &"hover", &"pressed"]:
			card.add_theme_stylebox_override(s, style)
		card.modulate = Color.WHITE if free > 0 else Color(0.62, 0.6, 0.58)


func _fill_result(d: Dictionary) -> void:
	var burnt := bool(d.get("burnt", false))
	result_icon.texture = d.get("icon")
	result_name.text = String(d.get("name", ""))
	result_name.add_theme_color_override(&"font_color", burnt_color if burnt else good_color)
	result_text.text = String(d.get("text", ""))
	result_detail.text = "Nướng %s giây, vàng %d%%" % [("%.1f" % float(d.get("seconds", 0.0))).replace(".", ","), roundi(float(d.get("golden", 0.0)) * 100.0)]
	var charred := roundi(float(d.get("charred", 0.0)) * 100.0)
	if charred > 0:
		result_detail.text += ", cháy %d%%" % charred


## Chữ rỗng thì ẩn luôn phím đó.
func _set_hints(turning: String, confirming: String, leaving: String) -> void:
	for n: Control in [turn_left, turn_right, turn_text]:
		n.visible = turning != ""
	for n: Control in [confirm, confirm_text]:
		n.visible = confirming != ""
	turn_text.text = turning
	confirm_text.text = confirming
	back_text.text = leaving


func _show_message(text: String) -> void:
	message_label.text = text
	message.modulate.a = 1.0
	message.visible = true
	_message_left = message_time


## Lúc chọn cá, nút trái / phải đổi loài cá; lúc nướng thì giữ để xoay gậy.
func _on_turn(way: int) -> void:
	if _state == &"picking":
		if way != 0:
			var now := 0
			for i in cards.size():
				if (cards[i] as Button).get_theme_stylebox(&"normal") == card_selected_style:
					now = i
			action.emit(&"select", now + way)
		return
	action.emit(&"turn", way)


func _open() -> void:
	set_process(true)
	if visible and modulate.a >= 1.0:
		return
	_fade_to(1.0)


func _close() -> void:
	if visible:
		_fade_to(0.0)


func _fade_to(alpha: float) -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	if not visible:
		modulate.a = 0.0
		visible = true
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", alpha, fade_time)
	if alpha <= 0.0:
		_fade.tween_callback(func() -> void:
			visible = false
			set_process(false))


func _refresh_key_labels() -> void:
	if not is_node_ready():
		return
	_set_key(turn_left, &"left", "A", "<")
	_set_key(turn_right, &"right", "D", ">")
	_set_key(confirm, &"interact", "F", "OK")
	(back.get_node("Label") as Label).text = "X" if TWFTouch.is_active() else "Esc"


func _set_key(button: Button, input_action: StringName, fallback: String, touch_text: String) -> void:
	(button.get_node("Label") as Label).text = TWFSkillSlot.key_or(input_action, fallback, touch_text)
