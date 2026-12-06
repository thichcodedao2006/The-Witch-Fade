class_name TWFConsumableSlot
extends PanelContainer

## Ô dùng nhanh vật phẩm tiêu hao trên HUD + hiển thị trạng thái buff đang bật.

signal use_requested

@onready var icon_rect: TextureRect = $HBox/Icon
@onready var title_label: Label = $HBox/Info/Title
@onready var sub_label: Label = $HBox/Info/Sub


func _ready() -> void:
	visible = false


func set_state(item_count: int, buff_active: bool, icon: Texture2D) -> void:
	if not buff_active and item_count <= 0:
		visible = false
		return

	visible = true
	if icon_rect and icon != null:
		icon_rect.texture = icon

	if buff_active:
		title_label.text = "Kháng Ong Chúa -20%"
		title_label.modulate = Color(0.54, 0.98, 0.72, 1.0)
		sub_label.text = "Đang có hiệu lực"
		modulate = Color(1.0, 1.0, 1.0, 0.96)
	else:
		title_label.text = "Thuốc Mỡ Sáp ×%d" % item_count
		title_label.modulate = Color(0.96, 0.88, 0.62, 1.0)
		sub_label.text = "[F] Thoa (-20% ST Ong Chúa)"
		modulate = Color(1.0, 1.0, 1.0, 0.92)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		use_requested.emit()
		accept_event()
