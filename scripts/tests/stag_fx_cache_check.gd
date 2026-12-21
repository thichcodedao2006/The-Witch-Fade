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
	print("RESULT fails=", _fails)
	quit(1 if _fails > 0 else 0)
