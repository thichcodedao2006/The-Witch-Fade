## Tờ giấy theo dõi nhiệm vụ trên HUD (cạnh trái, dưới khung nhân vật).
extends Control
class_name TWFQuestTracker


const ROW := preload("res://ui/scenes/hud/tracker_row.tscn")
## Lề trên (đinh), phần đầu mỗi mục (loại nhiệm vụ, tên, gạch), khoảng chứa đường ngăn, lề dưới — theo khung thiết kế.
const TOP_H := 46.0
const HEAD_H := 104.0
const GAP_H := 34.0
const FOOT_H := 24.0
const ROW_H := 46.0

@onready var main: Control = $Main
@onready var side: Control = $Side
@onready var divider: Control = $Divider

## Mỗi mục: {title, objectives}; {} = không theo dõi, ẩn mục đó. Cả hai trống thì ẩn tờ giấy.
## objectives: Array[Dictionary] {text, progress = "", done = false, pre = false, highlight = false}
## Dòng đầu tiên chưa xong của mỗi mục được tô sáng nếu không có dòng nào đặt highlight.
func set_quests(main_quest: Dictionary, side_quest: Dictionary) -> void:
	visible = not (main_quest.is_empty() and side_quest.is_empty())
	divider.visible = not (main_quest.is_empty() or side_quest.is_empty())
	var y := TOP_H + _fill(main, main_quest)
	if divider.visible:
		divider.position.y = y + (GAP_H - divider.size.y) * 0.5
		y += GAP_H
	side.position.y = y
	size.y = y + _fill(side, side_quest) + FOOT_H

## Đổ dữ liệu vào một mục, trả về chiều cao của nó.
func _fill(section: Control, quest: Dictionary) -> float:
	section.visible = not quest.is_empty()
	if quest.is_empty():
		return 0.0
	section.get_node("Title").text = quest["title"]
	var rows: VBoxContainer = section.get_node("Rows")
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()
	var objectives: Array = quest["objectives"]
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
	return HEAD_H + ROW_H * objectives.size()
