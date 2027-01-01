## Một dòng nguyên liệu ở bảng bên phải của lò rèn: icon, tên, đang có / cần.
extends Control
class_name TWFForgeMaterialRow

const ENOUGH := Color("#2f5a22")
const LACKING := Color("#b3261a")

func setup(m: Dictionary) -> void:
	($Icon as TextureRect).texture = m.icon
	($Name as Label).text = m.name
	($Have/Label as Label).text = str(m.have)
	($Have/Label as Label).add_theme_color_override("font_color", ENOUGH if m.have >= m.need else LACKING)
	($Need as Label).text = "/ %d" % m.need
