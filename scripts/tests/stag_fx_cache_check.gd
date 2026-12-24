extends SceneTree
# Chạy: godot --headless --path . -s res://scripts/tests/stag_fx_cache_check.gd
# Kiểm tra bộ nhớ đệm VFX của Mộc Hươu: sang giai đoạn khác thì thả VFX giai đoạn cũ, hết trận thì thả hết.
var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS ", msg)
	else:
		_fails += 1
		print("FAIL ", msg)


func _path(code: String) -> String:
	return StagFxCache.DIR + "MH-%s_frames.tres" % code


func _run() -> void:
	var first: Array[String] = []
	for p in 3:
		var codes := StagFxCache.codes_for_phase(p)
		_check(codes.size() > 20 and Array(codes).all(func(c: String) -> bool: return c.ends_with("_p%d" % (p + 1))),
			"GĐ%d có %d mã VFX, đúng hậu tố" % [p + 1, codes.size()])
		first.append(codes[0])
		_check(StagFxCache.frames(codes[0]) != null, "nạp được %s" % codes[0])
	_check(StagFxCache.frames("SLEEP") != null, "mã không có hậu tố vẫn nạp được")
	StagFxCache.release_phases(1)
	_check(StagFxCache.cached_codes() == PackedStringArray([first[1], "SLEEP"]), "giữ GĐ2 và mã dùng chung: %s" % [StagFxCache.cached_codes()])
	_check(not ResourceLoader.has_cached(_path(first[0])) and ResourceLoader.has_cached(_path(first[1])), "VFX GĐ1 rời bộ nhớ thật")
	StagFxCache.release_phases(-1)
	_check(StagFxCache.cached_codes().is_empty() and not ResourceLoader.has_cached(_path(first[1])), "bỏ hết")
	_check(StagFxCache.frames(first[0]) != null, "bỏ rồi vẫn nạp lại được")
	StagFxCache.release_phases(-1)
	_check_preload(first)
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)


## Nạp nền trước giai đoạn: chiêu lấy đúng ảnh, đổi giai đoạn không làm mất phần đang nạp cho giai đoạn sau.
func _check_preload(first: Array[String]) -> void:
	StagFxCache.preload_phase(-1)
	StagFxCache.preload_phase(3)
	_check(StagFxCache.pending_codes().is_empty(), "giai đoạn không có thật thì bỏ qua")
	StagFxCache.preload_phase(1)
	var pending := StagFxCache.pending_codes()
	_check(pending.has(first[1]) and pending.has("SLEEP") and not pending.has(first[0]) and not pending.has(first[2]),
		"nạp nền GĐ2 và mã dùng chung (%d mã)" % pending.size())
	StagFxCache.release_phases(0)
	_check(StagFxCache.pending_codes().has(first[1]), "đang ở GĐ1: vẫn giữ phần nạp nền của GĐ2")
	_check(StagFxCache.frames(first[1]) != null and not StagFxCache.pending_codes().has(first[1]), "lấy được ảnh nạp nền")
	StagFxCache.release_phases(2)
	_check(not StagFxCache.pending_codes().has(StagFxCache.codes_for_phase(1)[1]), "sang GĐ3: bỏ phần nạp nền của GĐ2")
	StagFxCache.release_phases(-1)
	_check(StagFxCache.pending_codes().is_empty() and StagFxCache.cached_codes().is_empty()
		and not ResourceLoader.has_cached(_path(first[1])), "rời map giữa lúc nạp nền: bỏ hết")
