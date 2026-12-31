class_name TWFTouchGuide
extends Control
## Trang Điều khiển của bản cảm ứng: mỗi nút một dòng, hình nút y như trên màn hình chơi.
## Thay cho bảng phím tắt, vì điện thoại không có phím để đổi.

## Phần giấy viết được của hai trang (khung thiết kế 1920×1080).
const LEFT_PAGE := Rect2(306, 160, 540, 620)
const RIGHT_PAGE := Rect2(958, 160, 540, 620)
const HEADER_HEIGHT := 122.0
const ICON_SIZE := 64.0

const RULE := preload("res://assets/ui/Man_00_SoPhuThuy_Chung/BK_Ink_Rule.png")
const SLOT := preload("res://assets/ui/Man_01_HUD/03_ThanhKyNang/SS_Frame.png")
const POTION := preload("res://assets/sprites/items/icon_binh_hoi_mau_nho.png")
const BOOK := preload("res://assets/ui/01_HUD/06_TuongTac/HUD_WitchBook_Closed.png")
const MAP := preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Background.png")
const MAP_MASK := preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Mask.png")
const MAP_FRAME := preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Frame_Blank.png")
const SCROLL := preload("res://assets/ui/03_Icons/PNG_72px/Icon_NhiemVu.png")
const TALK := preload("res://assets/ui/03_Icons/PNG_72px/Icon_NPC.png")
const ORB := preload("res://ui/scenes/hud/element_orb.tscn")
const SKILL_BUTTON := preload("res://ui/scenes/hud/touch/touch_skill_button.tscn")
const SAMPLE_SKILL := &"HOA-03"

const NAME_COLOR := Color(0.102, 0.0706, 0.0549)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_page(LEFT_PAGE, "Đ", "i và đánh", [
		[_stick(), "Cần bên trái", "Đẩy để đi, đẩy sát viền để chạy nhanh."],
		[_button(TWFTouchGlyph.Shape.DASH, Vector2(50, 42)), "Hai mũi tên", "Lướt né theo hướng đang đi. Tốn thể lực."],
		[_orb(false), "Quả cầu lớn", "Đánh thường, tự nhắm kẻ địch gần nhất. Giữ để đánh liên tục."],
		[_skill(), "Bốn nút phép", "Chạm để tự ngắm. Giữ rồi kéo để ngắm tay, thả ra thì phóng."],
		[_button(TWFTouchGlyph.Shape.CROSS, Vector2(38, 38)), "Vòng X", "Hiện lúc đang ngắm. Kéo phép vào đó rồi thả để hủy."],
		[_orb(true), "Quả cầu nhỏ", "Chạm để đổi sang hệ kế tiếp. Giữ để mở vòng Ngũ hành."],
	])
	_add_page(RIGHT_PAGE, "M", "ở và dùng", [
		[_picture([SLOT, TALK]), "Dòng chữ nổi lên", "Hiện khi lại gần người hay vật. Chạm vào để nói chuyện, nhặt, mở."],
		[_picture([SLOT, POTION]), "Hai ô giữa cạnh dưới", "Chạm để dùng thuốc. Kéo thuốc vào ô ở trang Túi đồ."],
		[_picture([BOOK]), "Cuốn sách", "Mở Sổ phù thủy: túi đồ, kỹ năng, nhiệm vụ."],
		[_map(), "Bản đồ nhỏ", "Mở bản đồ lớn. Kéo để xem chỗ khác, nút + và − để phóng to, thu nhỏ."],
		[_picture([SLOT, SCROLL]), "Bảng nhiệm vụ", "Chạm để đọc nhiệm vụ đang theo dõi."],
		[_menu(), "Ba gạch", "Tạm dừng và mở trang Cài đặt này."],
	])

func _add_page(page: Rect2, initial: String, title: String, rows: Array) -> void:
	_label(initial, &"DropCap", Rect2(page.position - Vector2(6, 0), Vector2(70, 100)))
	_label(title, &"InkTitle", Rect2(page.position + Vector2(50, 20), Vector2(page.size.x - 50, 64)))
	var rule := TextureRect.new()
	rule.texture = RULE
	rule.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rule.position = page.position + Vector2(0, 85)
	rule.size = Vector2(page.size.x, 14)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)
	var step := (page.size.y - HEADER_HEIGHT) / rows.size()
	var text_x := ICON_SIZE + 18.0
	for i in rows.size():
		var top := page.position + Vector2(0, HEADER_HEIGHT + step * i)
		var icon: Control = rows[i][0]
		icon.position = top + Vector2(0, (step - ICON_SIZE) * 0.5)
		add_child(icon)
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", -2)
		box.position = top + Vector2(text_x, 0)
		box.size = Vector2(page.size.x - text_x, step)
		add_child(box)
		var head := Label.new()
		head.theme_type_variation = &"InkLabel"
		head.text = rows[i][1]
		head.add_theme_color_override("font_color", NAME_COLOR)
		box.add_child(head)
		var desc := Label.new()
		desc.theme_type_variation = &"InkLabelFaded"
		desc.text = rows[i][2]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_constant_override("line_spacing", -2)
		box.add_child(desc)

func _label(text: String, style: StringName, rect: Rect2) -> void:
	var l := Label.new()
	l.theme_type_variation = style
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = rect.position
	l.size = rect.size
	add_child(l)

# =================== Hình nút: dựng bằng chính các nút của HUD cảm ứng, thu nhỏ lại ===================

## Khung vuông ICON_SIZE chứa một control được thu cho vừa.
func _fit(c: Control, real_size: Vector2) -> Control:
	var holder := Control.new()
	holder.size = Vector2.ONE * ICON_SIZE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = real_size
	c.scale = Vector2.ONE * ICON_SIZE / maxf(real_size.x, real_size.y)
	holder.add_child(c)
	# Nút tự đặt pivot ở tâm khi vào cây (cho lúc bấm); ở đây cần thu từ góc.
	c.ready.connect(func() -> void: c.pivot_offset = Vector2.ZERO)
	return holder

func _stick() -> Control:
	return _fit(TWFTouchJoystick.new(), Vector2(361, 361))

func _button(shape: TWFTouchGlyph.Shape, glyph_size: Vector2) -> Control:
	var button := TWFTouchButton.new()
	button.add_child(_glyph(shape, glyph_size, Vector2(133, 133)))
	return _fit(button, Vector2(133, 133))

func _glyph(shape: TWFTouchGlyph.Shape, glyph_size: Vector2, inside: Vector2) -> Control:
	var glyph := TWFTouchGlyph.new()
	glyph.shape = shape
	glyph.size = glyph_size
	glyph.position = (inside - glyph_size) * 0.5
	return glyph

func _skill() -> Control:
	var button := SKILL_BUTTON.instantiate() as TWFTouchSkillButton
	var data := SkillData.new()                  # chỉ cần id để lấy icon, khỏi nạp cả hiệu ứng của chiêu
	data.id = SAMPLE_SKILL
	button.ready.connect(button.bind.bind(null, data))
	return _fit(button, Vector2(150, 150))

func _orb(moc: bool) -> Control:
	var orb := ORB.instantiate() as TWFElementOrb
	if moc:
		orb.ready.connect(func() -> void:
			orb.core.texture = orb.core_moc
			orb.ring.texture_progress = orb.fill_moc)
	return _fit(orb, Vector2(172, 172))

func _menu() -> Control:
	var frame := _layer(SLOT)
	frame.add_child(_glyph(TWFTouchGlyph.Shape.MENU, Vector2(46, 32), Vector2(133, 133)))
	return _fit(frame, Vector2(133, 133))

## Bản đồ nhỏ của HUD: nền cắt tròn theo mặt nạ, vòng khung ở trên.
func _map() -> Control:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mask := _layer(MAP_MASK)
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.position = Vector2(34, 34)
	mask.size = Vector2(248, 248)
	var ground := _layer(MAP)
	ground.size = mask.size
	mask.add_child(ground)
	root.add_child(mask)
	var frame := _layer(MAP_FRAME)
	frame.size = Vector2(316, 316)
	root.add_child(frame)
	return _fit(root, Vector2(316, 316))

## Chồng các hình lên nhau, hình sau lọt trong hình trước.
func _picture(layers: Array[Texture2D]) -> Control:
	var root := _layer(layers[0])
	for i in range(1, layers.size()):
		var top := _layer(layers[i])
		top.position = Vector2(24, 24)
		top.size = Vector2(80, 80)
		root.add_child(top)
	return _fit(root, Vector2(128, 128))

func _layer(tex: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
