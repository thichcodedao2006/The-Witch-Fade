extends SceneTree
## Nén lại gói web sau khi xuất, KHÔNG đổi nội dung: itch.io chỉ nhận file dưới 200.000.000 byte.
## Riêng gói điện thoại (mobile): ảnh trong mobile_half.txt còn một nửa mỗi chiều cho vừa bộ nhớ điện thoại.
## Chạy: godot --headless --path . -s res://tools/web_export/pck_shrinker.gd -- <thư mục build> [index|mobile]
## Ghi đè index.pck (hoặc mobile.pck) và cập nhật dung lượng trong trang cùng tên (thanh tiến độ tải).
##  - Mesh, scene, animation… (RSRC) được Godot xuất ra không nén → nén zstd, Godot tự đọc được (RSCC).
##  - Ảnh "Lossless" (WebP) → nén lại ở mức kỹ hơn, từng điểm ảnh được so lại với bản cũ.
## Kết quả được giữ trong user://web_shrink_cache nên lần xuất sau chỉ nén lại file đã đổi.

const MobileTextures := preload("res://tools/web_export/mobile_textures.gd")
const ITCH_LIMIT := 200_000_000
const PACK_REL_FILEBASE := 2
## Khối lớn thường nén tốt hơn mức 4 KB mặc định mà vẫn nhảy tới chỗ cần đọc được; mesh nhỏ thì có khi ngược lại.
const BLOCKS: Array[int] = [4096, 65536]
## Tiết kiệm ít hơn mức này thì giữ bản cũ, khỏi tốn công giải nén lúc chơi.
const MIN_GAIN := 0.03
const CACHE := "user://web_shrink_cache"
## Đổi cách nén thì tăng số này để bỏ kết quả cũ.
const CACHE_VERSION := "v2-"
const CTEX_HEADER := 36
const CTEX_WEBP := 2


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args.size() > 2:
		return
	var pack_name := args[1] if args.size() == 2 else "index"   # gói điện thoại tên là mobile
	var pck := args[0].path_join(pack_name + ".pck")
	var t := Time.get_ticks_msec()
	var before := FileAccess.get_size(pck)
	var err := shrink_pack(pck, pck + ".tmp", args[0].path_join(pack_name + ".html"),
		MobileTextures.read_list() if pack_name == "mobile" else PackedStringArray())
	if err == OK:
		err = DirAccess.rename_absolute(pck + ".tmp", pck)
	var after := FileAccess.get_size(pck)
	if err == OK:
		print("Gói: %d → %d byte, %.0f giây, %s giới hạn itch.io" % [before, after, (Time.get_ticks_msec() - t) / 1000.0,
			"DƯỚI" if after < ITCH_LIMIT else "VƯỢT"])
	else:
		push_error("Không nén được gói: " + error_string(err))
	quit(0 if err == OK and after < ITCH_LIMIT else 1)


## Mức nén ảnh cao hơn mặc định (4 / 75 nén được 93,3%; chậm hơn nữa cũng chỉ 92,3%), chỉ trong lần chạy này; thiết lập của project không đổi.
static func use_best_webp() -> void:
	ProjectSettings.set_setting("rendering/textures/webp_compression/compression_method", 4)
	ProjectSettings.set_setting("rendering/textures/webp_compression/lossless_compression_factor", 75.0)


## Trả về bản nhỏ hơn của một file trong gói, hoặc đúng bản cũ nếu không có gì để giảm.
static func shrink(data: PackedByteArray) -> PackedByteArray:
	var out := data
	match data.slice(0, 4).get_string_from_ascii():
		"RSRC":
			out = _compress_stream(_without_magic(data))
		"GST2":
			out = _recompress_texture(data)
	return out if not out.is_empty() and out.size() < data.size() * (1.0 - MIN_GAIN) else data


## Bản nén không có 4 byte "RSRC" ở đầu, nên mọi vị trí tuyệt đối ghi trong file phải lùi 4.
## Trả về mảng rỗng nếu file không đúng cấu trúc đã biết (khi đó giữ nguyên file gốc).
static func _without_magic(data: PackedByteArray) -> PackedByteArray:
	var f := StreamPeerBuffer.new()
	f.data_array = data
	f.seek(4)
	if f.get_u32() != 0:  # big endian
		return PackedByteArray()
	f.seek(20)
	if f.get_u32() < 5:  # đời định dạng
		return PackedByteArray()
	var fixes: Array[int] = []
	_skip_string(f)
	fixes.append(f.get_position())  # vị trí thông tin import, thường là 0
	f.get_u64()
	var flags := f.get_u32()
	f.get_u64()  # uid
	if flags & 8:  # có tên lớp script
		_skip_string(f)
	f.seek(f.get_position() + 11 * 4)
	for i in f.get_u32():  # bảng tên
		_skip_string(f)
	for i in f.get_u32():  # tài nguyên ngoài: loại, đường dẫn, uid
		_skip_string(f)
		_skip_string(f)
		if flags & 2:
			f.get_u64()
	var first := -1
	for i in f.get_u32():  # tài nguyên trong: đường dẫn, vị trí
		_skip_string(f)
		fixes.append(f.get_position())
		var at := f.get_u64()
		first = at if first < 0 else first
	# Tài nguyên đầu tiên nằm ngay sau bảng: đúng thì ta đã đọc bảng đúng.
	if first != f.get_position():
		return PackedByteArray()
	var out := data.duplicate()
	for at in fixes:
		if out.decode_u64(at) != 0:
			out.encode_u64(at, out.decode_u64(at) - 4)
	return out.slice(4)


static func _skip_string(f: StreamPeerBuffer) -> void:
	f.seek(f.get_position() + f.get_u32() + 4)


static func _compress_stream(data: PackedByteArray) -> PackedByteArray:
	var best := PackedByteArray()
	for block in BLOCKS if not data.is_empty() else []:
		# Godot luôn chờ một khối cuối không trọn. Kích thước chia hết thì khối cuối rỗng, đổi cỡ khối để tránh.
		var out := _compress_blocks(data, block if data.size() % block != 0 else block - 1)
		if best.is_empty() or out.size() < best.size():
			best = out
	return best


static func _compress_blocks(data: PackedByteArray, block: int) -> PackedByteArray:
	var sizes := StreamPeerBuffer.new()
	var body := PackedByteArray()
	for at in range(0, data.size(), block):
		var packed := data.slice(at, mini(at + block, data.size())).compress(FileAccess.COMPRESSION_ZSTD)
		sizes.put_u32(packed.size())
		body.append_array(packed)
	var out := StreamPeerBuffer.new()
	out.put_data("RSCC".to_ascii_buffer())
	out.put_u32(FileAccess.COMPRESSION_ZSTD)
	out.put_u32(block)
	out.put_u32(data.size())
	out.put_data(sizes.data_array)
	out.put_data(body)
	out.put_data("RSCC".to_ascii_buffer())
	return out.data_array


static func _recompress_texture(data: PackedByteArray) -> PackedByteArray:
	if data.size() < CTEX_HEADER + 16 or data.decode_u32(CTEX_HEADER) != CTEX_WEBP:
		return data
	var out := data.slice(0, CTEX_HEADER + 16)
	var at := CTEX_HEADER + 16
	for i in data.decode_u32(CTEX_HEADER + 8) + 1:
		var size := data.decode_u32(at)
		var webp := data.slice(at + 4, at + 4 + size)
		at += 4 + size
		# "VP8L" là WebP không mất dữ liệu. Ảnh nén mất dữ liệu ("VP8 ") mà nén lại thì chỉ to ra.
		if webp.slice(12, 16).get_string_from_ascii() != "VP8L":
			return data
		var image := Image.new()
		if image.load_webp_from_buffer(webp) != OK:
			return data
		var smaller := image.save_webp_to_buffer(false)
		var check := Image.new()
		if smaller.size() < size and check.load_webp_from_buffer(smaller) == OK:
			check.convert(image.get_format())
			if check.get_data() == image.get_data():
				webp = smaller
		var head := PackedByteArray([0, 0, 0, 0])
		head.encode_u32(0, webp.size())
		out.append_array(head)
		out.append_array(webp)
	return out if at == data.size() else data


## Đọc gói src, ghi gói đã nén ra dst. html khác rỗng thì sửa dung lượng ghi trong đó.
## half: mẫu đường dẫn của những ảnh thu nhỏ còn một nửa mỗi chiều.
static func shrink_pack(src: String, dst: String, html: String, half := PackedStringArray()) -> Error:
	use_best_webp()
	DirAccess.make_dir_recursive_absolute(CACHE)
	var f := FileAccess.open(src, FileAccess.READ)
	if f == null:
		return FileAccess.get_open_error()
	if f.get_length() < 112 or f.get_buffer(4) != "GDPC".to_ascii_buffer() or f.get_32() < 3:
		return ERR_FILE_UNRECOGNIZED
	f.seek(20)
	if f.get_32() != PACK_REL_FILEBASE:
		return ERR_FILE_UNRECOGNIZED  # gói mã hóa hoặc kiểu lạ: không đụng vào
	var base := f.get_64()
	var dir_at := f.get_64()
	f.seek(0)
	var header := f.get_buffer(base)

	f.seek(dir_at)
	var entries: Array[Dictionary] = []
	for i in f.get_32():
		var name := f.get_buffer(f.get_32())
		entries.append({"name": name, "at": f.get_64(), "size": f.get_64(), "md5": f.get_buffer(16), "flags": f.get_32()})
	for e in entries:
		f.seek(base + e.at)
		e.data = f.get_buffer(e.size)
	f.close()
	var halved := _halved(entries, half)

	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var small := _shrink_cached(entries[i].data, entries[i].md5.hex_encode(), halved.has(_res_path(entries[i].name)))
		if small.size() != entries[i].size:
			var md5 := HashingContext.new()
			md5.start(HashingContext.HASH_MD5)
			md5.update(small)
			entries[i].data = small
			entries[i].md5 = md5.finish(), entries.size())
	WorkerThreadPool.wait_for_group_task_completion(task)

	var out := FileAccess.open(dst, FileAccess.WRITE)
	if out == null:
		return FileAccess.get_open_error()
	out.store_buffer(header)
	for e in entries:
		_align(out)
		e.at = out.get_position() - base
		out.store_buffer(e.data)
	_align(out)
	dir_at = out.get_position()
	out.store_32(entries.size())
	for e in entries:
		out.store_32(e.name.size())
		out.store_buffer(e.name)
		out.store_64(e.at)
		out.store_64(e.data.size())
		out.store_buffer(e.md5)
		out.store_32(e.flags)
	var total := out.get_position()
	out.seek(32)
	out.store_64(dir_at)
	var err := out.get_error()
	out.close()
	if err != OK or html.is_empty():
		return err
	return _patch_html(html, total)


static func _res_path(name: PackedByteArray) -> String:
	return "res://" + name.get_string_from_utf8().trim_prefix("res://")


## Tập các file .ctex phải thu nhỏ, tra qua file .import của những ảnh khớp mẫu.
static func _halved(entries: Array[Dictionary], patterns: PackedStringArray) -> Dictionary:
	var out := {}
	for e in entries:
		var path := _res_path(e.name)
		for pattern in patterns:
			if path.ends_with(".import") and path.trim_suffix(".import").match(pattern):
				var config := ConfigFile.new()
				config.parse(e.data.get_string_from_utf8())
				out[config.get_value("remap", "path", "")] = true
	return out


static func _shrink_cached(data: PackedByteArray, md5: String, half := false) -> PackedByteArray:
	if not data.slice(0, 4).get_string_from_ascii() in ["RSRC", "GST2"]:
		return data
	var path := CACHE.path_join(CACHE_VERSION + md5 + ("-half" if half else ""))
	var known := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	if known.size() >= 4:
		return known
	if known.size() == 1:  # lần trước đã biết là không giảm được
		return data
	var small := shrink(MobileTextures.half(data) if half else data)
	# Ghi ra file tạm rồi đổi tên: bị ngắt giữa chừng cũng không để lại file dở.
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f:
		f.store_buffer(small if small.size() < data.size() else PackedByteArray([0]))
		f.close()
		DirAccess.rename_absolute(path + ".tmp", path)
	return small


static func _align(f: FileAccess) -> void:
	while f.get_position() % 32 != 0:
		f.store_8(0)


static func _patch_html(path: String, pck_size: int) -> Error:
	var text := FileAccess.get_file_as_string(path)
	var re := RegEx.create_from_string("(\"[^\"]*\\.pck\":)\\d+")
	if re.search(text) == null:
		return ERR_INVALID_DATA
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(re.sub(text, "${1}" + str(pck_size)))
	f.close()
	return OK
