extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/quest_tracking_check.gd
# Theo dõi: quest chính và quest phụ mỗi loại một ô riêng, quest phụ mới không giành ô, xong thì sang quest phụ kế.
const MAIN := 0
const SIDE := 1

var _fails := 0
var _qm: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	print("PASS " if ok else "FAIL ", msg)
	if not ok:
		_fails += 1


func _id(type: int) -> String:
	var q: Resource = _qm.get_tracked(type)
	return String(q.id) if q else ""


func _run() -> void:
	await process_frame
	_qm = root.get_node("QuestManager")
	var ws := root.get_node("WorldState")
	_check(_id(MAIN) == "" and _id(SIDE) == "", "chưa có quest → hai ô trống")
	ws.set_flag("quest.mq_moc_01.done", true)
	ws.set_flag("moc.trial.unlocked", true)
	_qm.start(&"mq_moc_02")
	_qm.start(&"sq_moc_04")
	_check(_id(MAIN) == "mq_moc_02" and _id(SIDE) == "sq_moc_04", "nhận quest phụ không làm mất quest chính")
	_qm.start(&"sq_moc_05")
	_check(_id(SIDE) == "sq_moc_04", "nhận quest phụ thứ hai → giữ quest đang theo dõi")
	_qm.track(&"sq_moc_05")
	_check(_id(MAIN) == "mq_moc_02" and _id(SIDE) == "sq_moc_05", "đổi quest phụ → quest chính giữ nguyên")

	ws.set_flag("moc.trial.obstacles_cleared", 2)
	_check(_qm.complete(&"sq_moc_05") and _id(SIDE) == "sq_moc_04", "xong quest phụ → sang quest phụ còn lại")

	_qm.untrack(MAIN)
	_check(_id(MAIN) == "" and _id(SIDE) == "sq_moc_04", "bỏ theo dõi quest chính, quest phụ giữ nguyên")
	_qm.untrack(SIDE)
	ws.set_flag("moc.trial.bees_killed", 1)
	_check(_id(SIDE) == "", "đã bỏ theo dõi thì có tiến độ cũng không tự hiện lại")
	_qm.start(&"sq_moc_03")
	_check(_id(SIDE) == "sq_moc_03", "ô trống → quest phụ mới được theo dõi")

	# Save cũ: chỉ có cờ "quest.tracked", chưa có cờ từng ô
	var old: Dictionary = ws.to_dict()
	old.erase("quest.tracked.main")
	old.erase("quest.tracked.side")
	old["quest.tracked"] = "sq_moc_03"
	ws.from_dict(old)
	_check(_id(MAIN) == "mq_moc_02" and _id(SIDE) == "sq_moc_04", "save cũ → mỗi ô lấy quest nhận sớm nhất")
	ws.set_flag("moc.trial.bees_killed", 5)
	_check(_qm.complete(&"sq_moc_04") and _id(SIDE) == "sq_moc_03", "save cũ: xong quest phụ → sang quest kế")

	var tracker: Control = load("res://ui/scenes/hud/quest_tracker.tscn").instantiate()
	root.add_child(tracker)
	var data := {"title": "A", "objectives": [{"text": "x"}, {"text": "y"}]}
	tracker.set_quests(data, data)
	var both := tracker.size.y
	tracker.set_quests({}, data)
	_check(tracker.visible and not tracker.main.visible and not tracker.divider.visible
		and tracker.size.y < both, "chỉ có quest phụ → tờ giấy co lại, không có đường ngăn")
	tracker.set_quests({}, {})
	_check(not tracker.visible, "không theo dõi gì → ẩn tờ giấy")
	print("--- %d lỗi" % _fails)
	quit(1 if _fails else 0)
