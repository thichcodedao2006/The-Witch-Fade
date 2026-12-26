extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/quest_report_check.gd
# Bước về báo cáo: xác định đúng NPC, NPC nào cũng có tên + chân dung, cú nhắc đúng một lần, dấu ở cửa hang (MQ-06A).
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	print("PASS " if ok else "FAIL ", msg)
	if not ok:
		_fails += 1


func _run() -> void:
	await process_frame
	var qm := root.get_node("QuestManager")
	var ws := root.get_node("WorldState")
	var db := root.get_node("QuestDB")
	var dm := root.get_node("DialogManager")
	for id in qm.REPORT_NPC:
		var npc: StringName = qm.REPORT_NPC[id]
		_check(db.get_quest(id) != null and dm.npc_name(npc) != "" and dm.npc_portrait(npc) != null,
			"%s → %s có tên và chân dung" % [id, npc])

	var said: Array[String] = []
	root.get_node("EventBus").owl_hint_requested.connect(func(t: String) -> void: said.append(t))
	var chatter: Node = load("res://scripts/npc/owl_chatter.gd").new()
	root.add_child(chatter)
	var target: Node3D = load("res://scripts/quests/quest_target.gd").new()
	target.quest_id = &"mq_moc_06a"
	target.show_on_turn_in = true
	root.add_child(target)

	# Quest báo cáo bằng cờ ready (auto_complete = false)
	var q: Resource = db.get_quest(&"mq_moc_06a")
	ws.set_flag("quest.mq_moc_06a.active", true)
	qm.track(&"mq_moc_06a")
	ws.set_flag("moc.cave.keeper_met", true)
	_check(qm.get_report_npc(q) == &"" and target.get_minimap_marker().is_empty(), "06A: chưa đánh heo thì chưa về báo cáo")
	ws.set_flag("moc.cave.boars_killed", 5)
	_check(qm.get_report_npc(q) == &"ritual_keeper", "06A: xong việc → Người giữ lễ")
	_check(target.get_minimap_marker().get("npc_id") == &"ritual_keeper", "06A: cửa hang có dấu kèm chân dung")
	ws.set_flag("moc.cave.boars_killed", 6)          # tiến độ phát lại nhiều lần
	chatter._check_report()
	chatter._on_quest_progress(q)
	_check(not chatter._check_report() and said.size() == 1 and "Người giữ lễ" in said[0], "cú nhắc đúng một lần: %s" % [said])

	# Quest có mục tiêu cuối chính là bước báo cáo (auto_complete = true)
	var q1: Resource = db.get_quest(&"mq_moc_01")
	ws.set_flag("quest.mq_moc_01.active", true)
	ws.set_flag("moc.gate.killed", 6)
	_check(qm.get_report_npc(q1) == &"", "01: còn ong trong làng thì chưa báo cáo")
	ws.set_flag("moc.village.killed", 10)
	_check(qm.get_report_npc(q1) == &"old_hag", "01: dọn xong → Trưởng lão")
	print("--- %d lỗi" % _fails)
	quit(1 if _fails else 0)
