extends RefCounted
## Thu nhỏ ảnh hiệu ứng lớn còn một nửa mỗi chiều, CHỈ trong gói web cho điện thoại (pck_shrinker.gd gọi).
## File gốc trong project và gói máy tính không đổi. Ảnh vẫn khai kích thước cũ nên AtlasTexture, pixel_size, get_size()
## trong game tính như trước. Danh sách ảnh: mobile_half.txt.

const LIST := "res://tools/web_export/mobile_half.txt"
## Ảnh nhỏ hơn 1 triệu điểm (4 MB) giữ nguyên độ nét: cả nhóm đó chỉ vài chục MB. Bảng màu cũng nhờ vậy không bị đụng tới.
const MIN_PIXELS := 1_000_000
const HEADER := 36
const WEBP := 2


## Các mẫu đường dẫn trong mobile_half.txt (bỏ dòng trống và dòng ghi chú #).
static func read_list() -> PackedStringArray:
	var out := PackedStringArray()
	for line in FileAccess.get_file_as_string(LIST).split("\n", false):
		if not line.begins_with("#") and not line.strip_edges().is_empty():
			out.append(line.strip_edges())
	return out


## data = nội dung một file .ctex. Trả về bản thu nhỏ, hoặc đúng data nếu không phải ảnh màu không nén đủ lớn.
static func half(data: PackedByteArray) -> PackedByteArray:
	if data.size() < HEADER + 20 or data.slice(0, 4).get_string_from_ascii() != "GST2" or data.decode_u32(HEADER) != WEBP \
			or data.decode_u32(HEADER + 8) != 0 or data.decode_u32(8) * data.decode_u32(12) < MIN_PIXELS:
		return data
	var format := data.decode_u32(HEADER + 12)
	if format != Image.FORMAT_RGBA8 and format != Image.FORMAT_RGB8:   # ảnh chỉ số màu: trộn hai số thứ tự ra màu rác
		return data
	var img := Image.new()
	if img.load_webp_from_buffer(data.slice(HEADER + 20, HEADER + 20 + data.decode_u32(HEADER + 16))) != OK:
		return data
	img.convert(Image.FORMAT_RGBA8)
	img.crop(img.get_width() + img.get_width() % 2, img.get_height() + img.get_height() % 2)
	img.fix_alpha_edges()                                  # chỗ trong suốt mang màu của mép hình, để mép không bị tối đi
	img.shrink_x2()
	img.convert(format)
	var webp := img.save_webp_to_buffer(false)
	var out := data.slice(0, HEADER + 20)
	out.encode_u16(HEADER + 4, img.get_width())
	out.encode_u16(HEADER + 6, img.get_height())
	out.encode_u32(HEADER + 16, webp.size())
	out.append_array(webp)
	return out
