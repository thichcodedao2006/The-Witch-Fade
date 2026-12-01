## Khung nhân vật góc trên trái: chân dung tròn + vòng kinh nghiệm, khiên cấp,
## Máu / Mana / Thể lực, thẻ tiền và hiệu ứng trạng thái.
extends Control
class_name TWFPlayerFrame

const STATUS := {
	"giap_vo_cay": preload("res://assets/ui/Man_01_HUD/01_KhungNhanVat/HUD_Status_GiapVoCay.png"),
	"roi_troi": preload("res://assets/ui/Man_01_HUD/01_KhungNhanVat/HUD_Status_RoiTroi.png"),
	"cham": preload("res://assets/ui/Man_01_HUD/01_KhungNhanVat/HUD_Status_Cham.png"),
	"bong": preload("res://assets/ui/Man_01_HUD/01_KhungNhanVat/HUD_Status_Bong.png"),
}
const ST_READY := Color(1, 1, 1, 1)
const ST_LOW := Color(0.55, 0.5, 0.45, 0.85)      # dưới mốc: xám mờ
const ST_DENIED := Color(1.6, 0.45, 0.4, 1)       # bị từ chối: nháy đỏ
const HP_LOW_COLOR := Color("#F2A79C")

@onready var hp_bar: TWFBar = $Bars/HP
@onready var hp_label: Label = $Bars/HPLabel
@onready var mp_bar: TWFBar = $Bars/Mana
@onready var mp_label: Label = $Bars/ManaLabel
@onready var st_bar: TWFBar = $Bars/Stamina
@onready var st_label: Label = $Bars/StaminaLabel
@onready var st_fill: TextureProgressBar = $Bars/Stamina/Fill
@onready var xp_ring: TextureProgressBar = $XPRing
@onready var level_label: Label = $LevelShield/Level
@onready var status_box: HBoxContainer = $Status
@onready var gold_label: Label = $GoldTag/Amount
@onready var portrait: TextureRect = $Portrait/Image

var _st_tw: Tween
var _st_threshold := 0.0
var _st_cur := 0.0

func set_hp(cur: float, max_value: float) -> void:
	hp_bar.set_value(cur, max_value)
	hp_label.text = "%d / %d" % [cur, max_value]
	hp_label.modulate = HP_LOW_COLOR if cur <= max_value * 0.3 else Color.WHITE

func set_mana(cur: float, max_value: float) -> void:
	mp_bar.set_value(cur, max_value)
	mp_label.text = "%d / %d" % [cur, max_value]

## Mốc thể lực: dưới mốc thì thanh xám mờ (vd. đủ cho 1 lần dash). 0 = không dùng mốc.
func set_stamina_threshold(value: float) -> void:
	_st_threshold = value
	_update_stamina_tint()

func set_stamina(cur: float, max_value: float) -> void:
	_st_cur = cur
	st_bar.set_value(cur, max_value)
	st_label.text = "%d / %d" % [cur, max_value]
	_update_stamina_tint()
	
func set_gold(amount: int) -> void:
	# định dạng 1.240 kiểu Việt Nam
	var s := str(amount)
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(s.length() - 3)
	gold_label.text = s + out

func flash_stamina_denied() -> void:
	if _st_tw: _st_tw.kill()
	_st_tw = create_tween()
	st_fill.modulate = ST_DENIED
	var x0 := st_bar.position.x
	for dx in [5.0, -5.0, 3.0, -3.0, 0.0]:
		_st_tw.tween_property(st_bar, "position:x", x0 + dx, 0.04)
	_st_tw.tween_property(st_fill, "modulate", _stamina_tint(), 0.2)

func _update_stamina_tint() -> void:
	if _st_tw and _st_tw.is_running(): return
	st_fill.modulate = _stamina_tint()

func _stamina_tint() -> Color:
	return ST_READY if _st_cur >= _st_threshold else ST_LOW

## Vòng kinh nghiệm quanh chân dung. needed = 0: cấp tối đa, vòng đầy.
func set_xp(current: int, needed: int) -> void:
	xp_ring.value = xp_ring.max_value if needed <= 0 else xp_ring.max_value * current / needed
	xp_ring.tooltip_text = "Kinh nghiệm: tối đa" if needed <= 0 else "Kinh nghiệm: %s / %s" % [TWFUI.fmt_int(current), TWFUI.fmt_int(needed)]

func set_level(lv: int) -> void:
	level_label.text = str(lv)

func set_gold(amount: int) -> void:
	gold_label.text = TWFUI.fmt_int(amount)

## Đổi ảnh chân dung (ảnh vuông, được cắt tròn bằng mặt nạ).
func set_portrait(tex: Texture2D) -> void:
	portrait.texture = tex

## kind: giap_vo_cay | roi_troi | cham | bong ; seconds: thời gian còn lại
func add_status(kind: String, seconds: float) -> void:
	if not STATUS.has(kind):
		push_warning("TWFPlayerFrame: không có icon trạng thái '%s'" % kind)
		return
	var box := TextureRect.new()
	box.texture = STATUS[kind]
	box.custom_minimum_size = box.texture.get_size()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lb := Label.new()
	lb.theme_type_variation = &"TimerLabel"
	lb.position = Vector2(30, 34)
	box.add_child(lb)
	status_box.add_child(box)
	var t := seconds
	while t > 0 and is_instance_valid(box):
		lb.text = "%ds" % ceil(t)
		await get_tree().create_timer(0.25).timeout
		t -= 0.25
	if is_instance_valid(box): box.queue_free()

func clear_status() -> void:
	for c in status_box.get_children(): c.queue_free()
