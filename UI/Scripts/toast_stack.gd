## Ngăn xếp thông báo góc phải dưới: tối đa 4, mới nhất ở dưới cùng.
extends VBoxContainer
class_name TWFToastStack

<<<<<<< HEAD
const TOAST := preload("res://ui/scenes/hud/Toast.tscn")
=======
const TOAST := preload("res://ui/scenes/hud//Toast.tscn")
>>>>>>> 42ff0c9e1dfddcacfd501cb67f1b59ed21e0f3e3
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
