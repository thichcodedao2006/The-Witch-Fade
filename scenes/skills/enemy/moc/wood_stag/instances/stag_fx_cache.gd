## Bộ nhớ đệm SpriteFrames của VFX MH-* (Mộc Hươu). Đủ 3 giai đoạn tốn khoảng 1 GB VRAM nên chỉ giữ VFX của
## giai đoạn đang đánh: WoodStag gọi release_phases() khi đổi giai đoạn và khi rời map.
## Không nhắc tới autoload nào để test chạy được bằng `godot -s`. Nơi khác dùng qua StagFx.
class_name StagFxCache
extends RefCounted

const DIR := "res://assets/monsters/moc/wood_stag/vfx_mh/"

static var _meta: Dictionary = {}
static var _frames: Dictionary = {}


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
		_frames[code] = load(DIR + "MH-%s_frames.tres" % code)
	return _frames[code]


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


static func _phase_of(code: String) -> int:
	for p in 3:
		if code.ends_with("_p%d" % (p + 1)):
			return p
	return -1
