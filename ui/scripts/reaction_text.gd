## Chữ phản ứng nổi (BÙNG NỔ!, BÙNG CHÁY!…): bật to rồi thu về, bay lên chậm, mờ dần.
extends Label
class_name TWFReactionText

@export var animate := true
## Quãng bay lên (px, khung thiết kế 1920×1080).
@export var rise := 50.0
## Tổng thời gian hiện (giây).
@export var life := 0.9

func setup(p_text: String, color: Color, font_size := 46) -> void:
	text = p_text
	label_settings = label_settings.duplicate()
	label_settings.font_color = color
	label_settings.font_size = font_size
	reset_size()
	position -= size * 0.5               # canh giữa chữ vào điểm neo
	pivot_offset = size * 0.5            # phóng to từ giữa
	if not animate:
		return
	var pop := create_tween()
	pop.tween_property(self, "scale", Vector2(1.3, 1.3), 0.1).from(Vector2(0.3, 0.3)) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(self, "scale", Vector2.ONE, 0.08)
	var mv := create_tween().set_parallel(true)
	mv.tween_property(self, "position:y", position.y - rise, life) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	mv.tween_property(self, "modulate:a", 0.0, 0.3).set_delay(life - 0.3)
	mv.chain().tween_callback(queue_free)
