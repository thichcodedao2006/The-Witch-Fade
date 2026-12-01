## Tờ giấy theo dõi nhiệm vụ trên HUD (cạnh trái, dưới khung nhân vật).
extends Control
class_name TWFQuestTracker

<<<<<<< HEAD
const ROW := preload("res://ui/scenes/hud/Tracker_Row.tscn")
@onready var header: Label = $Panel/Box/Header/Text
@onready var title: Label = $Panel/Box/Title
@onready var rows: VBoxContainer = $Panel/Box/Rows
=======
const ROW := preload("res://ui/scenes/hud//Tracker_Row.tscn")
## Chiều cao phần đầu (đinh, loại nhiệm vụ, tên) và lề dưới, theo khung thiết kế.
const HEAD_H := 150.0
const FOOT_H := 24.0
const ROW_H := 46.0

@onready var header: Label = $Header/Text
@onready var title: Label = $Title
@onready var rows: VBoxContainer = $Rows
>>>>>>> 42ff0c9e1dfddcacfd501cb67f1b59ed21e0f3e3

## objectives: Array[Dictionary] {text, progress = "", done = false, pre = false, highlight = false}
## Dòng đầu tiên chưa xong được tô sáng nếu không có dòng nào đặt highlight.
func set_quest(header_text: String, title_text: String, objectives: Array) -> void:
	header.text = header_text.to_upper()
	title.text = title_text
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()
	var any_hl := objectives.any(func(o): return o.get("highlight", false))
	var first_open := true
	for o in objectives:
		var r: TWFTrackerRow = ROW.instantiate()
		rows.add_child(r)
		var hl: bool = o.get("highlight", false)
		if not any_hl and first_open and not o.get("done", false):
			hl = true
			first_open = false
		r.setup(o.get("text", ""), o.get("progress", ""), o.get("done", false), o.get("pre", false), hl)
	custom_minimum_size.y = HEAD_H + ROW_H * objectives.size() + FOOT_H
	size.y = custom_minimum_size.y
	visible = true
