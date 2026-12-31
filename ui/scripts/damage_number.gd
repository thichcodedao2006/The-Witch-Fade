## Số sát thương nổi: bay lên ~70 px (khung thiết kế) và mờ trong 0,6 giây.
extends Label
class_name TWFDamageNumber

const STYLE := {
	"thuong":   {"color": "#F2E6C8", "size": 30},
	"khac_che": {"color": "#C8E79A", "size": 34},
	"chi_mang": {"color": "#F5DCA6", "size": 44},
	"bi_tru":   {"color": "#F0786A", "size": 32},
	"hoi_mau":  {"color": "#A9E07A", "size": 30},
}
## Bay hết. Có nơi nghe (HUD) thì số chỉ ẩn đi để dùng lại, không thì tự xóa.
signal done(number: TWFDamageNumber)

@export var animate := true

## Loại số → kiểu chữ, mọi số cùng loại dùng chung. Chép kiểu chữ cho từng số thì trên điện thoại mỗi số mất khoảng 2 ms.
static var _looks := {}

func setup(amount: int, kind := "thuong") -> void:
	var st: Dictionary = STYLE.get(kind, STYLE["thuong"])
	text = ("+%d" if kind == "hoi_mau" else "−%d") % abs(amount)
	if not _looks.has(kind):
		var look: LabelSettings = label_settings.duplicate()
		look.font_color = Color(st.color)
		look.font_size = st.size
		_looks[kind] = look
	label_settings = _looks[kind]
	if not animate: return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position:y", position.y - 70.0, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(self, "modulate:a", 0.0, 0.25).set_delay(0.35)
	tw.chain().tween_callback(_end)

func _end() -> void:
	if done.get_connections().is_empty():
		queue_free()
		return
	hide()
	done.emit(self)
