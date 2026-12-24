extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/equipment_shop_check.gd
# Kiểm tra Tiệm Trang Bị ở Xóm Giao Thương: quầy ở dãy phía bắc, quay mặt về phía camera, chừa lối đi quanh đài phun nước,
# chủ tiệm / biển hiệu / góc máy mua hàng / dấu bản đồ đi cùng quầy.
const MAIN := "res://levels/level1/wood.tscn"
const SIGN := "res://scenes/village/equipment_shop_sign.tscn"
const STALL_ITEM := "Shop_Equipment_Support"
## Quầy sọc đỏ trắng, đã đổi chỗ với tiệm.
const COUNTER_ITEM := "TradingPost_Counter"
## Nửa bề ngang quầy và khoảng đất phía sau bị quầy che khi nhìn từ camera (cao 3,4 m, camera chúc 30°).
const HALF_WIDTH := 2.8
const HIDDEN_BEHIND := 7.5
## Mép bắc bệ đài phun nước; giữa nó và chủ tiệm phải còn lối đi.
const FOUNTAIN_NORTH_Z := 173.2
const MIN_PASSAGE := 4.0
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


## Phần thuộc tính của từng node trong file .tscn, khóa là "cha/tên". Đọc dạng chữ vì script trong scene cần autoload.
func _nodes(path: String) -> Dictionary:
	var out := {}
	var head := RegEx.create_from_string('^\\[node name="([^"]+)"[^\\n]*? parent="([^"]+)"')
	for part in FileAccess.get_file_as_string(path).replace("\r\n", "\n").split("\n[node "):
		var m := head.search("[node " + part)
		if m:
			var parent := m.get_string(2)
			out[m.get_string(1) if parent == "." else parent + "/" + m.get_string(1)] = part.get_slice("\n[", 0)
	return out


func _xform(body: String) -> Transform3D:
	var m := RegEx.create_from_string("(?m)^transform = (.*)$").search(body)
	return str_to_var(m.get_string(1)) if m else Transform3D.IDENTITY


## Các ô chứa một loại quầy trong GridMap "MapObjects": [{pos, orientation}].
func _stalls(body: String, item_name := STALL_ITEM) -> Array:
	var lib := load("res://assets/meshes/map_object_library.meshlib") as MeshLibrary
	var item := lib.find_item_by_name(item_name)
	var m := RegEx.create_from_string('"cells": (PackedInt32Array\\([^)]*\\))').search(body)
	var cells: PackedInt32Array = str_to_var(m.get_string(1))
	var out := []
	for i in range(0, cells.size(), 3):
		if cells[i + 2] & 0xffff == item:
			out.append({"pos": Vector3((cells[i] & 0xffff) * 2 + 1, 1, (cells[i + 1] & 0xffff) * 2 + 1),
				"orientation": (cells[i + 2] >> 16) & 0x1f})
	return out


## Bản web bỏ qua các file khớp exclude_filter: scene hoặc tài nguyên dính bộ lọc thì mất trên web mà không báo lỗi.
func _check_web(path: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load("res://export_presets.cfg")
	var filters: PackedStringArray = []
	for s in cfg.get_sections():
		if cfg.get_value(s, "name", "") == "Web":
			filters = String(cfg.get_value(s, "exclude_filter", "")).split(",")
	_check(filters.size() > 1, "đọc được bộ lọc của bản web")
	var files := [path]
	for d in ResourceLoader.get_dependencies(path):
		files.append(d.get_slice("::", 2) if d.contains("::") else d)
	var lost := files.filter(func(f: String) -> bool:
		for flt in filters:
			if f.trim_prefix("res://").matchn(flt.strip_edges()) or f.get_file().matchn(flt.strip_edges()):
				return true
		return false)
	_check(lost.is_empty(), "biển hiệu có đủ file trên bản web %s" % [lost])


func _run() -> void:
	var n := _nodes(MAIN)
	var stalls := _stalls(n["GridMap/MapObjects"])
	_check(stalls.size() == 1, "map có đúng một quầy trang bị (%d)" % stalls.size())
	if stalls.is_empty():
		print("RESULT fails=%d" % _fails)
		quit(_fails)
		return
	var stall: Vector3 = stalls[0]["pos"]

	_check(stalls[0]["orientation"] == 0, "quầy quay mặt về nam, phía camera nhìn tới")
	var board := _xform(n["VillageNoticeBoard"]).origin
	_check(stall.z < 167.0 and stall.distance_to(board) < 20.0, "quầy ở dãy phía bắc, cùng phía với bảng tin (cách %.1f m)" % stall.distance_to(board))
	_check(absf(stall.x - board.x) > HALF_WIDTH + 2.0, "quầy không che bảng tin")
	var counters := _stalls(n["GridMap/MapObjects"], COUNTER_ITEM)
	_check(counters.size() == 1 and counters[0]["pos"].distance_to(Vector3(197, 1, 197)) < 0.1, "quầy sọc đỏ trắng đã sang chỗ cũ của tiệm")

	var keeper := _xform(n["NPCs/EquipmentShopkeeper"]).origin - stall
	_check(absf(keeper.x) < 1.5 and keeper.z > 1.9 and keeper.z < 3.5, "chủ tiệm đứng trước quầy (lệch %s)" % keeper)
	_check(FOUNTAIN_NORTH_Z - (stall.z + keeper.z) > MIN_PASSAGE, "còn lối đi trước tiệm (%.1f m)" % (FOUNTAIN_NORTH_Z - stall.z - keeper.z))
	for path: String in n:
		if not path.begins_with("NPCs/") or path.count("/") != 1 or path == "NPCs/EquipmentShopkeeper":
			continue
		var d := _xform(n[path]).origin - stall
		if absf(d.x) < HALF_WIDTH + 1.2 and d.z > -HIDDEN_BEHIND and d.z < 4.0:
			_check(false, "%s đứng sát hoặc khuất sau quầy (lệch %s)" % [path, d])

	var cam := _xform(n["PhantomCamera/EquipmentShopCam"])
	var to_stall := stall + Vector3.UP * 1.7 - cam.origin
	_check(cam.origin.z > stall.z + 5.0 and to_stall.length() < 12.0, "góc máy mua hàng đứng phía trước quầy")
	_check(rad_to_deg((-cam.basis.z).angle_to(to_stall)) < 18.0, "góc máy mua hàng nhìn vào quầy")

	_check(n.has("EquipmentShopSign"), "map có biển hiệu của tiệm")
	if n.has("EquipmentShopSign"):
		_check(_xform(n["EquipmentShopSign"]).origin.distance_to(stall) < 0.01, "biển hiệu nằm đúng trên quầy")
	_check(ResourceLoader.exists(SIGN), "có scene biển hiệu")
	if ResourceLoader.exists(SIGN):
		var text := FileAccess.get_file_as_string(SIGN)
		_check(text.contains('[node name="Crest"') and text.count("equipment_banner.tres") == 1, "biển hiệu có khiên vàng và cờ vải")
		_check(not text.contains("Label3D"), "biển hiệu không ghi chữ")
		_check_web(SIGN)
		_check(text.contains("res://scripts/shop/shop_map_marker.gd"), "biển hiệu kèm dấu shop trên bản đồ")
	_check(TWFMinimap.get_icon("shop") != null, "minimap có biểu tượng shop")

	print("RESULT fails=%d" % _fails)
	quit(_fails)
