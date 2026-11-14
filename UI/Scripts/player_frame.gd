## Khung nhân vật góc trên trái: chân dung, cấp, Máu / Mana / XP, hiệu ứng trạng thái.
extends Control
class_name TWFPlayerFrame

const STATUS := {
	"giap_vo_cay": preload("res://assets/ui/01_HUD/03_HieuUng/HUD_Status_GiapVoCay.png"),
	"roi_troi": preload("res://assets/ui/01_HUD/03_HieuUng/HUD_Status_RoiTroi.png"),
	"cham": preload("res://assets/ui/01_HUD/03_HieuUng/HUD_Status_Cham.png"),
	"bong": preload("res://assets/ui/01_HUD/03_HieuUng/HUD_Status_Bong.png"),
}
@onready var hp_bar: TWFBar = $Bars/HP
@onready var hp_label: Label = $Bars/HPLabel
@onready var mp_bar: TWFBar = $Bars/Mana
@onready var mp_label: Label = $Bars/ManaLabel
@onready var xp_bar: TextureProgressBar = $Bars/XP/Fill
@onready var xp_label: Label = $Bars/XPLabel
@onready var level_label: Label = $Portrait/LevelBadge/Label
@onready var status_box: HBoxContainer = $Bars/Status

func set_hp(cur: float, max_value: float) -> void:
	hp_bar.set_value(cur, max_value)
	hp_label.text = "%d / %d" % [cur, max_value]
	hp_label.modulate = Color("#F2A79C") if cur <= max_value * 0.3 else Color.WHITE

func set_mana(cur: float, max_value: float) -> void:
	mp_bar.set_value(cur, max_value)
	mp_label.text = "%d / %d" % [cur, max_value]

func set_xp(percent: float) -> void:
	xp_bar.value = percent
	xp_label.text = "XP %d%%" % percent

func set_level(lv: int) -> void:
	level_label.text = "Cấp %d" % lv

## kind: giap_vo_cay | roi_troi | cham | bong ; seconds: thời gian còn lại
func add_status(kind: String, seconds: float) -> void:
	var box := TextureRect.new()
	box.texture = STATUS[kind]
	box.custom_minimum_size = box.texture.get_size()
	var lb := Label.new()
	lb.theme_type_variation = &"TimerLabel"
	lb.position = Vector2(14, 15)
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
