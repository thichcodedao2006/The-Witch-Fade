## Ngăn xếp thông báo góc phải dưới: tối đa 4, mới nhất ở dưới cùng.
extends VBoxContainer
class_name TWFToastStack

const TOAST := preload("res://UI/05_Godot/Scenes/HUD/Toast.tscn")
@export var max_items := 4

func push(icon_tex: Texture2D, text: String, sub_text := "", kind := "normal", lifetime := 3.5) -> TWFToast:
	var t: TWFToast = TOAST.instantiate()
	t.lifetime = lifetime
	add_child(t)
	t.setup(icon_tex, text, sub_text, kind)
	while get_child_count() > max_items:
		var old := get_child(0)
		remove_child(old)
		old.queue_free()
	return t
