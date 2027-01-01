## Bộ nhớ đệm SpriteFrames của VFX MH-* (Mộc Hươu). Đủ 3 giai đoạn tốn khoảng 1 GB VRAM nên chỉ giữ VFX của
## giai đoạn đang đánh: WoodStag gọi release_phases() khi đổi giai đoạn và khi rời map.
## Không nhắc tới autoload nào để test chạy được bằng `godot -s`. Nơi khác dùng qua StagFx.
class_name StagFxCache
extends RefCounted

const DIR := "res://assets/monsters/moc/wood_stag/vfx_mh/"

static var _meta: Dictionary = {}
static var _frames: Dictionary = {}
## Mã đang nạp nền (mã → đường dẫn), xem preload_phase().
static var _pending: Dictionary = {}


static func all_meta() -> Dictionary:
	if _meta.is_empty():
		var f := FileAccess.open(DIR + "vfx_mh.json", FileAccess.READ)
		if f == null:
			push_warning("StagFxCache: thiếu %svfx_mh.json" % DIR)
			return _meta
		var d: Variant = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			_meta = d
	return _meta


static func frames(code: String) -> SpriteFrames:
	if code == "":
		return null
	if not _frames.has(code):
		# Nạp nền xong thì lấy ngay; chưa xong thì chỉ chờ phần còn lại.
		_frames[code] = _take_pending(code) if _pending.has(code) else load(_path(code))
	return _frames[code]


## Nạp nền (thread) VFX của một giai đoạn (0..2) và các mã dùng chung. Atlas rất lớn (tới ~3000×4700) nên
## load() đồng bộ lúc chiêu dùng lần đầu làm khựng khung hình. Bản web không có thread và ít bộ nhớ: bỏ qua.
static func preload_phase(phase: int) -> void:
	if phase < 0 or phase > 2 or OS.has_feature("web"):
		return
	for code: String in all_meta():
		if _phase_of(code) in [phase, -1] and not _frames.has(code) and not _pending.has(code):
			var path := _path(code)
			if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
				_pending[code] = path


## Cho gói điện thoại, nơi preload_phase() không chạy được: nạp ngay một mã còn thiếu của giai đoạn. false = đã đủ.
## Gọi rải rác trong cảnh chuyển giai đoạn; để tới lúc tung chiêu mới nạp thì mỗi chiêu đầu tiên khựng 0,1–0,3 giây.
static func warm_next(phase: int) -> bool:
	for code in codes_for_phase(phase):
		if not _frames.has(code) and ResourceLoader.exists(_path(code)):     # gói web bỏ những ảnh không chiêu nào dùng
			return frames(code) != null
	return false


static func pending_codes() -> PackedStringArray:
	return PackedStringArray(_pending.keys())


## Mã VFX vẽ riêng cho một giai đoạn (0..2), vd. "SLASH-B_p2".
static func codes_for_phase(phase: int) -> PackedStringArray:
	var out := PackedStringArray()
	for code: String in all_meta():
		if _phase_of(code) == phase:
			out.append(code)
	return out


static func cached_codes() -> PackedStringArray:
	return PackedStringArray(_frames.keys())


## Thả VFX không thuộc giai đoạn keep_phase (0..2), giữ mã dùng chung không có hậu tố. -1 = thả hết.
## Hiệu ứng đang hiện vẫn giữ ảnh của nó tới khi tự hủy; cần lại mã đã thả thì frames() nạp lại.
static func release_phases(keep_phase: int) -> void:
	for code: String in _frames.keys():
		if keep_phase < 0 or not _phase_of(code) in [keep_phase, -1]:
			_frames.erase(code)
	# Phần nạp nền của giai đoạn sau thì giữ: nó được yêu cầu trước khi giai đoạn đó bắt đầu.
	for code: String in _pending.keys():
		var p := _phase_of(code)
		if keep_phase < 0 or (p >= 0 and p < keep_phase):
			_take_pending(code)


static func _path(code: String) -> String:
	return DIR + "MH-%s_frames.tres" % code


## Phải gọi load_threaded_get thì engine mới buông tài nguyên đã nạp nền.
static func _take_pending(code: String) -> SpriteFrames:
	var fr := ResourceLoader.load_threaded_get(_pending[code]) as SpriteFrames
	_pending.erase(code)
	return fr


static func _phase_of(code: String) -> int:
	for p in 3:
		if code.ends_with("_p%d" % (p + 1)):
			return p
	return -1
