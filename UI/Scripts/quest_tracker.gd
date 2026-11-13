## Bảng theo dõi nhiệm vụ trên HUD (cạnh trái, giữa màn hình).
extends Control
class_name TWFQuestTracker

const ROW := preload("res://UI/05_Godot/Scenes/HUD/TrackerRow.tscn")
@onready var header: Label = $Panel/Box/Header/Text
@onready var title: Label = $Panel/Box/Title
@onready var rows: VBoxContainer = $Panel/Box/Rows

## objectives: Array[Dictionary] {text, progress = "", done = false, pre = false, highlight = false}
func set_quest(header_text: String, title_text: String, objectives: Array) -> void:
	header.text = header_text.to_upper()
	title.text = title_text
	for c in rows.get_children(): c.queue_free()
	for o in objectives:
		var r := ROW.instantiate()
		rows.add_child(r)
		r.setup(o.get("text", ""), o.get("progress", ""), o.get("done", false), o.get("pre", false), o.get("highlight", false))
	visible = true
