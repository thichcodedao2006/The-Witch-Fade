class_name TWFFishingUI
extends Control

## Giao diện minigame câu cá trên HUD (1920×1080 virtual canvas):
## Circular Gauge + Mash Prompt ở tâm + thanh tiến trình bên dưới.
## Nhận dữ liệu thuần từ HudBinder qua EventBus, không tham chiếu gameplay.

@export_group("Hiệu ứng")
@export var pop_in_time: float = 0.3
@export var fade_out_time: float = 0.22
@export var prompt_idle_bounce: float = 0.06
@export var prompt_bite_bounce: float = 0.16
@export var prompt_bounce_speed: float = 7.0
## Độ lún của nút mỗi lần nhấp (tỉ lệ scale).
@export var prompt_press_depth: float = 0.2
## Sau bao lâu không nhấp thì Prompt quay lại nhấp nháy mời gọi (giây).
@export var prompt_idle_delay: float = 0.6
@export var shake_strength: float = 14.0
@export var success_color := Color(0.45, 1.0, 0.6, 1.0)
@export var fail_color := Color("#E6392E")
@export var phase_flash_color := Color(1.0, 1.0, 1.0, 1.0)

@onready var gauge: TWFFishingGauge = $Gauge
@onready var prompt: Control = $Gauge/Prompt
@onready var prompt_key: Control = $Gauge/Prompt/Key
@onready var prompt_text: Label = $Gauge/Prompt/Text
@onready var center_text: Label = $Gauge/CenterText
@onready var progress_row: Control = $ProgressRow
@onready var progress_bar: TWFFishingProgressBar = $ProgressRow/Bar
@onready var percent_label: Label = $ProgressRow/Percent
@onready var hint_row: Control = $HintRow
@onready var hint_recast: Control = $HintRow/HintPanel/Items/RecastItem
@onready var hint_sep: Control = $HintRow/HintPanel/Items/Sep
@onready var hint_cancel_label: Label = $HintRow/HintPanel/Items/CancelItem/Text
@onready var tutorial_panel: Control = get_node_or_null("TutorialPanel")
@onready var tutorial_title: Label = get_node_or_null("TutorialPanel/Content/Title")
@onready var tutorial_body: Label = get_node_or_null("TutorialPanel/Content/Body")

var _state: StringName = &"closed"
var _t: float = 0.0
var _press: float = 0.0
var _since_tap: float = 99.0
var _shake: float = 0.0
var _gauge_rest := Vector2.ZERO
var _prompt_rest := Vector2.ZERO
var _fade_tween: Tween
var _pop_tween: Tween
var _text_tween: Tween
var _tutorial_tween: Tween
var _tutorial_step: StringName = &""


func _ready() -> void:
	visible = false
	set_process(false)
	_gauge_rest = gauge.position
	_prompt_rest = prompt.position
	prompt.pivot_offset = prompt.size * 0.5
	center_text.pivot_offset = center_text.size * 0.5
	center_text.visible = false
	_refresh_key_labels()
	TWFSettings.add_keybind_listener(_refresh_key_labels)


func _interact_key_text() -> String:
	return TWFSkillSlot.key_or(&"interact", "F", "")


## "Nhấn [F]" trên bản phím chuột, "Chạm màn hình" trên bản cảm ứng.
func _tap_text(verb: String) -> String:
	if TWFTouch.is_active():
		return "Chạm màn hình" if verb == verb.capitalize() else "chạm màn hình"
	return "%s [%s]" % [verb, _interact_key_text()]


func _refresh_key_labels() -> void:
	if not is_node_ready():
		return
	var k := _interact_key_text()
	# Cảm ứng: chạm chỗ nào cũng được, nút Đóng lo việc dừng câu nên bỏ các ô phím
	var show_keys := not TWFTouch.is_active()
	prompt_key.visible = show_keys
	(hint_recast.get_node("Key") as CanvasItem).visible = show_keys
	(hint_cancel_label.get_parent().get_node("Key") as CanvasItem).visible = show_keys
	var prompt_lbl := prompt_key.get_node_or_null("Label") as Label
	if prompt_lbl:
		prompt_lbl.text = k
	var recast_lbl := hint_recast.get_node_or_null("Key/Label") as Label
	if recast_lbl:
		recast_lbl.text = k


func show_state(state: StringName, payload: Dictionary) -> void:
	var prev := _state
	_state = state
	match state:
		&"closed", &"discovery":
			_set_tutorial(&"")
			_fade_out()
		&"casting", &"waiting", &"recast_wait", &"discovery_closed":
			_open()
			_hide_gauge()
			_set_hints(false, "Dừng câu")
			_set_tutorial(StringName(payload.get("tutorial_step", &"")))
		&"ready":
			_open()
			_hide_gauge()
			_set_hints(true, "Dừng câu")
			_set_tutorial(StringName(payload.get("tutorial_step", &"")))
		&"biting":
			_open()
			if prev != &"biting":
				_reset_gauge(float(payload.get("needle_max", 350.0)))
				_pop_in()
			var dur: float = maxf(float(payload.get("duration", 1.0)), 0.01)
			gauge.bite_ratio = clampf(float(payload.get("remaining", 0.0)) / dur, 0.0, 1.0)
			_set_hints(false, "Hủy lượt")
			_set_tutorial(StringName(payload.get("tutorial_step", &"")))
		&"reeling":
			_open()
			if prev != &"reeling":
				gauge.bite_ratio = -1.0
				gauge.grow_zone()
				prompt_text.text = "NHẤP!"
			_set_hints(false, "Hủy lượt")
			_apply_reeling(payload)
			_set_tutorial(StringName(payload.get("tutorial_step", &"")))
		&"result":
			_set_hints(false, "Dừng câu")
			_set_tutorial(&"")
			_show_result(payload)


func _set_hints(show_recast: bool, cancel_text: String) -> void:
	hint_row.visible = true
	hint_recast.visible = show_recast
	hint_sep.visible = show_recast
	hint_cancel_label.text = cancel_text


func _set_tutorial(step: StringName) -> void:
	if tutorial_panel == null:
		return
	if step == &"":
		_tutorial_step = &""
		tutorial_panel.visible = false
		return
	var changed := step != _tutorial_step
	_tutorial_step = step
	tutorial_panel.visible = true
	if not changed:
		return

	var title := ""
	var body := ""
	match step:
		&"wait":
			title = "Bước 1/3 · Chờ cá cắn"
			body = "Quan sát mặt nước và chờ dấu [!] hiện trên phao. Đừng vội %s sớm!" % _tap_text("bấm")
		&"wait_early":
			title = "Bước 1/3 · Khoan đã!"
			body = "Chưa có cá cắn đâu! Hãy chờ phao chìm hẳn và dấu [!] bật lên rồi mới %s." % _tap_text("nhấn")
		&"bite":
			title = "Bước 2/3 · Giật cần!"
			body = "Cá cắn mồi rồi! %s ngay để giật cần (đang tạm dừng chờ bạn thao tác)." % _tap_text("Nhấn")
		&"reel":
			title = "Bước 3/3 · Kéo cá vào bờ"
			body = "%s liên tục để đẩy kim vào vùng sáng trên vòng tròn cho tới khi đầy thanh kéo." % _tap_text("Nhấp")
		&"reel_in_zone":
			title = "Bước 3/3 · Giữ vững nhịp!"
			body = "Đúng rồi! Tiếp tục %s đều tay giữ kim trong vùng sáng để kéo cá lên bờ." % _tap_text("nhấp")
		_:
			tutorial_panel.visible = false
			return

	if tutorial_title:
		tutorial_title.text = title
	if tutorial_body:
		tutorial_body.text = body
	tutorial_panel.pivot_offset = tutorial_panel.size * 0.5
	if _tutorial_tween:
		_tutorial_tween.kill()
	tutorial_panel.scale = Vector2(0.95, 0.95)
	_tutorial_tween = create_tween()
	_tutorial_tween.tween_property(tutorial_panel, "scale", Vector2.ONE, 0.16) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _apply_reeling(payload: Dictionary) -> void:
	gauge.needle = float(payload.get("needle", 0.0))
	gauge.needle_max = float(payload.get("needle_max", 350.0))
	gauge.zone_center = float(payload.get("zone_center", 180.0))
	gauge.zone_width = float(payload.get("zone_width", 60.0))
	gauge.in_zone = bool(payload.get("in_zone", false))
	gauge.warning = bool(payload.get("warning", false))

	var progress := float(payload.get("progress", 0.0))
	progress_bar.set_value(progress)
	percent_label.text = "%d%%" % roundi(progress * 100.0)
	percent_label.modulate = progress_bar.current_color()

	match StringName(payload.get("feedback", &"")):
		&"tap":
			_press = 1.0
			_since_tap = 0.0
		&"phase":
			gauge.flash(phase_flash_color)
			gauge.grow_zone()


func _show_result(payload: Dictionary) -> void:
	var ok := bool(payload.get("success", false))
	var msg := str(payload.get("message", ""))
	gauge.bite_ratio = -1.0
	gauge.warning = false
	if msg == "":
		_fade_out()  # hủy chủ động: không cần thông báo
		return

	_open()
	if not gauge.visible:
		_reset_gauge(gauge.needle_max)
		_pop_in()
	prompt.visible = false
	if ok:
		progress_bar.set_value(1.0)
		percent_label.text = "100%"
		percent_label.modulate = progress_bar.current_color()
	gauge.flash(success_color if ok else fail_color)
	if not ok:
		_shake = 1.0

	center_text.text = msg
	center_text.add_theme_color_override("font_color", success_color if ok else fail_color)
	center_text.modulate = Color.WHITE
	center_text.visible = true
	center_text.scale = Vector2.ZERO
	if _text_tween:
		_text_tween.kill()
	_text_tween = create_tween()
	_text_tween.tween_property(center_text, "scale", Vector2(1.2, 1.2), 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_text_tween.tween_property(center_text, "scale", Vector2.ONE, 0.1)
	_text_tween.tween_interval(0.35)
	_text_tween.tween_property(center_text, "scale", Vector2(0.4, 0.4), 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_text_tween.parallel().tween_property(center_text, "modulate:a", 0.0, 0.2)


func _process(delta: float) -> void:
	_t += delta
	_since_tap += delta
	_press = move_toward(_press, 0.0, delta * 6.0)

	# Mash Prompt: nảy + nhấp nháy khi chưa nhấp, lún + sáng lên khi nhấp
	if prompt.visible:
		var biting := _state == &"biting"
		var idle := biting or _since_tap > prompt_idle_delay
		var amp := prompt_bite_bounce if biting else prompt_idle_bounce
		var speed := prompt_bounce_speed * (1.6 if biting else 1.0)
		var bounce := absf(sin(_t * speed)) if idle else 0.0
		var s := 1.0 + bounce * amp - _press * prompt_press_depth
		prompt.scale = Vector2(s, s)
		prompt.position = _prompt_rest - Vector2(0.0, bounce * 14.0 * (2.0 if biting else 1.0))
		prompt_text.modulate.a = (0.55 + 0.45 * absf(sin(_t * 5.0))) if idle else 1.0
		var glow := 1.0 + _press * 0.6
		prompt_key.modulate = Color(glow, glow, glow, 1.0)

	if _shake > 0.0:
		_shake = move_toward(_shake, 0.0, delta * 2.5)
		gauge.position = _gauge_rest + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_strength * _shake
	else:
		gauge.position = _gauge_rest


func _open() -> void:
	if _fade_tween:
		_fade_tween.kill()
		_fade_tween = null
	modulate.a = 1.0
	visible = true
	set_process(true)


func _hide_gauge() -> void:
	if _pop_tween:
		_pop_tween.kill()
		_pop_tween = null
	if _text_tween:
		_text_tween.kill()
		_text_tween = null
	_shake = 0.0
	gauge.position = _gauge_rest
	gauge.visible = false
	progress_row.visible = false
	center_text.visible = false


func _reset_gauge(needle_max: float) -> void:
	gauge.needle = 0.0
	gauge.needle_max = needle_max
	gauge.zone_width = 0.0
	gauge.in_zone = false
	gauge.warning = false
	prompt.visible = true
	prompt_text.text = "NHẤP!"
	center_text.visible = false
	progress_bar.set_value(0.0, true)
	percent_label.text = "0%"
	percent_label.modulate = progress_bar.current_color()
	_press = 0.0
	_since_tap = 99.0


func _pop_in() -> void:
	gauge.visible = true
	progress_row.visible = true
	gauge.scale = Vector2(0.6, 0.6)
	gauge.modulate.a = 0.0
	progress_row.modulate.a = 0.0
	if _pop_tween:
		_pop_tween.kill()
	_pop_tween = create_tween().set_parallel(true)
	_pop_tween.tween_property(gauge, "scale", Vector2.ONE, pop_in_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_property(gauge, "modulate:a", 1.0, pop_in_time * 0.6)
	_pop_tween.tween_property(progress_row, "modulate:a", 1.0, pop_in_time).set_delay(pop_in_time * 0.4)


func _fade_out() -> void:
	if not visible or _fade_tween:
		return
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 0.0, fade_out_time)
	_fade_tween.tween_callback(func() -> void:
		visible = false
		modulate.a = 1.0
		gauge.visible = false
		progress_row.visible = false
		center_text.visible = false
		set_process(false)
		_fade_tween = null
	)
