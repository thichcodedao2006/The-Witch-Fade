## Số sát thương nổi: bay lên ~22 px và mờ trong 0,6 giây.
extends Label
class_name TWFDamageNumber

const STYLE := {
	"thuong":   {"color": "#F2E6C8", "size": 22},
	"khac_che": {"color": "#C8E79A", "size": 25},
	"chi_mang": {"color": "#F5DCA6", "size": 32},
	"bi_tru":   {"color": "#F0786A", "size": 23},
	"hoi_mau":  {"color": "#A9E07A", "size": 22},
}
@export var animate := true

func setup(amount: int, kind := "thuong") -> void:
	var st: Dictionary = STYLE.get(kind, STYLE["thuong"])
	text = ("+%d" if kind == "hoi_mau" else "−%d") % abs(amount)
	label_settings = label_settings.duplicate()
	label_settings.font_color = Color(st.color)
	label_settings.font_size = st.size
	if not animate: return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position:y", position.y - 22.0, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(self, "modulate:a", 0.0, 0.25).set_delay(0.35)
	tw.chain().tween_callback(queue_free)
