## Chạy lại: godot --headless --path <thư mục project> --script res://assets/ui/05_Godot/Tools/build_ui.gd
extends SceneTree
## Dựng toàn bộ scene UI cho khung 1080×920. Mọi số đo thiết kế gốc (1920×1080) đi qua k() = ×0.6
const A := "res://assets/ui/"
const G := "res://assets/ui/05_Godot/"
const K := 0.6
const M := 22.0   # lề màn hình
var theme: Theme
var F := {}

func k(v: float) -> float: return roundf(v * K * 2.0) / 2.0
func fs(v: float) -> int: return maxi(10, roundi(v * K))
func T(p: String) -> Texture2D: return load(A + p)
func S(p: String) -> Script: return load(G + "Scripts/" + p)
func add(parent: Node, n: Node, nm: String) -> Node:
	n.name = nm
	if parent: parent.add_child(n)
	return n
func at(c: Control, x: float, y: float, w := -1.0, h := -1.0) -> Control:
	c.position = Vector2(x, y)
	if w >= 0 and h >= 0: c.size = Vector2(w, h)
	return c
func tex(parent: Node, nm: String, path: String, x := 0.0, y := 0.0) -> TextureRect:
	var t := TextureRect.new(); t.texture = T(path); t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add(parent, t, nm); at(t, x, y, t.texture.get_width(), t.texture.get_height()); return t
func icon(parent: Node, nm: String, path: String, w: float, h: float, x := 0.0, y := 0.0, mod := Color.WHITE) -> TextureRect:
	var t := TextureRect.new(); t.texture = T(path); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.custom_minimum_size = Vector2(w, h)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE; t.modulate = mod
	add(parent, t, nm); at(t, x, y, w, h); return t
func lab(parent: Node, nm: String, text: String, variation := "", x := 0.0, y := 0.0, w := -1.0, h := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new(); l.text = text; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if variation != "": l.theme_type_variation = StringName(variation)
	l.horizontal_alignment = align; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add(parent, l, nm); at(l, x, y, w, h); return l
func fsz(l: Control, v: float) -> void: l.add_theme_font_size_override("font_size", fs(v))
func sbt(path: String, m: float, cl := 0.0, ct := 0.0, cr := -1.0, cb := -1.0) -> StyleBoxTexture:
	var s := StyleBoxTexture.new(); s.texture = T(path)
	s.texture_margin_left = m; s.texture_margin_right = m; s.texture_margin_top = m; s.texture_margin_bottom = m
	s.content_margin_left = cl; s.content_margin_top = ct
	s.content_margin_right = cl if cr < 0 else cr; s.content_margin_bottom = ct if cb < 0 else cb
	return s
func tpb(parent: Node, nm: String, prog: String, x := 0.0, y := 0.0, mode := 0, value := 100.0) -> TextureProgressBar:
	var b := TextureProgressBar.new(); b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.texture_progress = T(prog); b.fill_mode = mode; b.max_value = 100; b.value = value
	add(parent, b, nm); at(b, x, y); return b
func box(parent: Node, nm: String, vertical: bool, sep := 4.0, x := 0.0, y := 0.0) -> BoxContainer:
	var b: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	b.add_theme_constant_override("separation", int(sep)); b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add(parent, b, nm); b.position = Vector2(x, y); return b
func inst(parent: Node, nm: String, scene: String) -> Node:
	var n: Node = load(G + "Scenes/" + scene).instantiate(); add(parent, n, nm); return n
func anchor(c: Control, al: float, at_: float, ar: float, ab: float, ol: float, ot: float, or_: float, ob: float) -> void:
	c.anchor_left = al; c.anchor_top = at_; c.anchor_right = ar; c.anchor_bottom = ab
	c.offset_left = ol; c.offset_top = ot; c.offset_right = or_; c.offset_bottom = ob
func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		if c.scene_file_path == "": _own(c, root)
func save(root: Node, path: String) -> void:
	_own(root, root)
	var ps := PackedScene.new(); var e := ps.pack(root)
	var r := ResourceSaver.save(ps, G + "Scenes/" + path)
	print("saved ", path, " ", e, r)
	root.free()

# ---------------- THEME ----------------
func make_theme() -> void:
	var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
	F.body = load(A + "04_Fonts/AlegreyaSans-Medium.ttf"); F.bold = load(A + "04_Fonts/AlegreyaSans-Bold.ttf"); F.reg = load(A + "04_Fonts/AlegreyaSans-Regular.ttf")
	var title := FontVariation.new(); title.base_font = load(A + "04_Fonts/CormorantGaramond[wght].ttf"); title.variation_opentype = {tag: 700}
	var ital := FontVariation.new(); ital.base_font = load(A + "04_Fonts/CormorantGaramond-Italic[wght].ttf"); ital.variation_opentype = {tag: 500}
	F.title = title; F.ital = ital
	ResourceSaver.save(title, G + "Theme/Font_Title_CormorantBold.tres"); ResourceSaver.save(ital, G + "Theme/Font_Journal_CormorantItalic.tres")
	theme = Theme.new(); theme.default_font = F.body; theme.default_font_size = fs(24)
	theme.set_color("font_color", "Label", Color("#E4D6A9"))
	var V := {
		"TitleLabel": [title, 46, "#E4D6A9"], "BannerTitle": [title, 60, "#E4D6A9"], "BossName": [title, 39, "#E4D6A9"],
		"CapsLabel": [F.bold, 18, "#EBC27A"], "MutedLabel": [F.reg, 21, "#B4AA92"], "SmallMuted": [F.reg, 18, "#B4AA92"],
		"JournalLabel": [ital, 30, "#D8CBAA"], "WhisperLabel": [ital, 33, "#F0D9E2"], "TimerLabel": [F.bold, 16, "#E4D6A9"],
		"ValueLabel": [F.bold, 20, "#E4D6A9"], "BoldLabel": [F.bold, 24, "#E4D6A9"], "HintLabel": [F.reg, 20, "#B4AA92"],
	}
	for kk in V:
		theme.set_type_variation(kk, "Label")
		theme.set_font("font", kk, V[kk][0]); theme.set_font_size("font_size", kk, fs(V[kk][1])); theme.set_color("font_color", kk, Color(V[kk][2]))
	for kk in ["BannerTitle", "BossName", "WhisperLabel", "TimerLabel", "ValueLabel"]:
		theme.set_color("font_outline_color", kk, Color(0.04, 0.03, 0.02, 0.85)); theme.set_constant("outline_size", kk, 5 if kk != "TimerLabel" else 3)
	var empty := StyleBoxEmpty.new()
	var bm := k(18); var bcx := k(30); var bcy := k(10)
	theme.set_stylebox("normal", "Button", sbt("02_Quest/04_Nut/Quest_Btn_Secondary_Normal.png", bm, bcx, bcy))
	theme.set_stylebox("hover", "Button", sbt("02_Quest/04_Nut/Quest_Btn_Secondary_Hover.png", bm, bcx, bcy))
	theme.set_stylebox("pressed", "Button", sbt("02_Quest/04_Nut/Quest_Btn_Primary_Pressed.png", bm, bcx, bcy))
	theme.set_stylebox("disabled", "Button", sbt("02_Quest/04_Nut/Quest_Btn_Primary_Disabled.png", bm, bcx, bcy))
	theme.set_stylebox("focus", "Button", empty)
	theme.set_font("font", "Button", F.bold); theme.set_font_size("font_size", "Button", fs(22))
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: theme.set_color(st, "Button", Color("#E4D6A9"))
	theme.set_color("font_disabled_color", "Button", Color("#857A64"))
	theme.set_constant("icon_max_width", "Button", int(k(26))); theme.set_constant("h_separation", "Button", int(k(10)))
	theme.set_type_variation("PrimaryButton", "Button")
	theme.set_stylebox("normal", "PrimaryButton", sbt("02_Quest/04_Nut/Quest_Btn_Primary_Normal.png", bm, bcx, bcy))
	theme.set_stylebox("hover", "PrimaryButton", sbt("02_Quest/04_Nut/Quest_Btn_Primary_Hover.png", bm, bcx, bcy))
	theme.set_stylebox("pressed", "PrimaryButton", sbt("02_Quest/04_Nut/Quest_Btn_Primary_Pressed.png", bm, bcx, bcy))
	for st in ["font_color", "font_focus_color", "font_pressed_color"]: theme.set_color(st, "PrimaryButton", Color("#EBC27A"))
	theme.set_color("font_hover_color", "PrimaryButton", Color("#F5DCA6"))
	theme.set_type_variation("TabButton", "Button")
	theme.set_stylebox("normal", "TabButton", empty); theme.set_stylebox("disabled", "TabButton", empty)
	theme.set_stylebox("hover", "TabButton", sbt("02_Quest/01_KhungSo/Quest_Tab_Hover.png", k(12), k(24), k(8)))
	theme.set_stylebox("pressed", "TabButton", sbt("02_Quest/01_KhungSo/Quest_Tab_Active.png", k(12), k(24), k(8)))
	theme.set_stylebox("hover_pressed", "TabButton", sbt("02_Quest/01_KhungSo/Quest_Tab_Active.png", k(12), k(24), k(8)))
	theme.set_font_size("font_size", "TabButton", fs(24))
	theme.set_color("font_color", "TabButton", Color("#B4AA92")); theme.set_color("font_hover_color", "TabButton", Color("#E4D6A9"))
	for st in ["font_pressed_color", "font_hover_pressed_color"]: theme.set_color(st, "TabButton", Color("#EBC27A"))
	theme.set_type_variation("FilterButton", "Button")
	theme.set_stylebox("normal", "FilterButton", empty); theme.set_stylebox("hover", "FilterButton", empty)
	theme.set_stylebox("pressed", "FilterButton", sbt("02_Quest/02_DanhSach/Quest_Filter_Active.png", k(12)))
	theme.set_stylebox("hover_pressed", "FilterButton", sbt("02_Quest/02_DanhSach/Quest_Filter_Active.png", k(12)))
	theme.set_font_size("font_size", "FilterButton", fs(21))
	theme.set_color("font_color", "FilterButton", Color("#B4AA92")); theme.set_color("font_hover_color", "FilterButton", Color("#E4D6A9"))
	for st in ["font_pressed_color", "font_hover_pressed_color"]: theme.set_color(st, "FilterButton", Color("#EBC27A"))
	theme.set_type_variation("QuestListItem", "Button")
	for st in [["normal", "Normal"], ["hover", "Hover"], ["pressed", "Selected"], ["hover_pressed", "Selected"]]:
		theme.set_stylebox(st[0], "QuestListItem", sbt("02_Quest/02_DanhSach/Quest_ListItem_%s.png" % st[1], k(18)))
	theme.set_icon("checked", "CheckBox", T("02_Quest/04_Nut/Quest_Checkbox_On.png")); theme.set_icon("unchecked", "CheckBox", T("02_Quest/04_Nut/Quest_Checkbox_Off.png"))
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]: theme.set_stylebox(st, "CheckBox", empty)
	theme.set_font_size("font_size", "CheckBox", fs(22)); theme.set_constant("h_separation", "CheckBox", int(k(12)))
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]: theme.set_color(st, "CheckBox", Color("#E4D6A9"))
	var grab := StyleBoxFlat.new(); grab.bg_color = Color("#4B3324"); grab.set_corner_radius_all(2); grab.content_margin_left = 2; grab.content_margin_right = 2
	var grab_h := grab.duplicate(); grab_h.bg_color = Color("#6F5138")
	var track := StyleBoxFlat.new(); track.bg_color = Color("#17130F"); track.set_corner_radius_all(2); track.content_margin_left = 2; track.content_margin_right = 2
	theme.set_stylebox("grabber", "VScrollBar", grab); theme.set_stylebox("grabber_highlight", "VScrollBar", grab_h); theme.set_stylebox("grabber_pressed", "VScrollBar", grab_h); theme.set_stylebox("scroll", "VScrollBar", track)
	var tip := StyleBoxFlat.new(); tip.bg_color = Color("#17130F"); tip.border_color = Color("#6F5138"); tip.set_border_width_all(1); tip.set_corner_radius_all(4); tip.set_content_margin_all(6)
	theme.set_stylebox("panel", "TooltipPanel", tip)
	print("theme ", ResourceSaver.save(theme, G + "Theme/TWF_Theme.tres"))
	theme = load(G + "Theme/TWF_Theme.tres")

# ---------------- HUD ----------------
func bar(parent: Node, nm: String, frame: String, fill: String, lag: String, x: float, y: float) -> Control:
	var c := Control.new(); c.set_script(S("twf_bar.gd")); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; add(parent, c, nm)
	var f := tex(c, "Frame", frame); at(c, x, y, f.size.x, f.size.y)
	var fill_t := T(fill); var ins := ((f.size - fill_t.get_size()) * 0.5).round()
	if lag != "":
		var lb := tpb(c, "Lag", lag, ins.x, ins.y); lb.nine_patch_stretch = true; lb.size = fill_t.get_size()
	tpb(c, "Fill", fill, ins.x, ins.y)
	return c

func build_player_frame() -> void:
	var r := Control.new(); r.set_script(S("player_frame.gd")); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.name = "PlayerFrame"; at(r, 0, 0, k(680), k(150))
	var p := Control.new(); add(r, p, "Portrait"); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; at(p, 0, 0, k(126), k(145))
	tex(p, "Frame", "01_HUD/01_KhungNhanVat/HUD_Portrait_Frame.png")
	icon(p, "Image", "03_Icons/PNG_72px/Icon_ChanDung.png", k(66), k(66), k(30), k(30), Color("#9A7B58"))
	var lb := tex(p, "LevelBadge", "01_HUD/01_KhungNhanVat/HUD_Level_Badge.png", k(19.5), k(112))
	fsz(lab(lb, "Label", "Cấp 4", "ValueLabel", 0, 0, lb.size.x, lb.size.y, HORIZONTAL_ALIGNMENT_CENTER), 18)
	var b := Control.new(); add(r, b, "Bars"); b.mouse_filter = Control.MOUSE_FILTER_IGNORE; at(b, k(150), 0, k(490), k(150))
	bar(b, "HP", "01_HUD/02_ThanhChiSo/HUD_Bar_HP_Frame.png", "01_HUD/02_ThanhChiSo/HUD_Bar_HP_Fill.png", "01_HUD/02_ThanhChiSo/HUD_Bar_Lag_Fill.png", 0, k(9))
	lab(b, "HPLabel", "82 / 120", "ValueLabel", k(417), k(4), k(110), k(34))
	bar(b, "Mana", "01_HUD/02_ThanhChiSo/HUD_Bar_Mana_Frame.png", "01_HUD/02_ThanhChiSo/HUD_Bar_Mana_Fill.png", "", 0, k(45))
	lab(b, "ManaLabel", "46 / 80", "ValueLabel", k(357), k(37), k(110), k(34)).add_theme_color_override("font_color", Color("#A9C8F2"))
	bar(b, "XP", "01_HUD/02_ThanhChiSo/HUD_Bar_XP_Frame.png", "01_HUD/02_ThanhChiSo/HUD_Bar_XP_Fill.png", "", 0, k(75))
	lab(b, "XPLabel", "XP 68%", "SmallMuted", k(357), k(64), k(110), k(30))
	box(b, "Status", false, k(12), 0, k(98)).size = Vector2(k(300), k(45))
	save(r, "HUD/PlayerFrame.tscn")

func build_skill_slot() -> void:
	var W := k(93); var H := k(142)
	var r := Control.new(); r.set_script(S("skill_slot.gd")); r.name = "SkillSlot"; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.custom_minimum_size = Vector2(W, H); at(r, 0, 0, W, H)
	r.frame_ready = T("01_HUD/04_ThanhKyNang/HUD_Slot_Skill_Ready.png"); r.frame_active = T("01_HUD/04_ThanhKyNang/HUD_Slot_Skill_Active.png")
	r.frame_nomana = T("01_HUD/04_ThanhKyNang/HUD_Slot_Skill_NoMana.png"); r.icon_ready = T("01_HUD/04_ThanhKyNang/HUD_Icon_Skill_RoiTroi.png")
	tex(r, "Frame", "01_HUD/04_ThanhKyNang/HUD_Slot_Skill_Ready.png")
	icon(r, "Icon", "01_HUD/04_ThanhKyNang/HUD_Icon_Skill_RoiTroi.png", k(54), k(54), k(19.5), k(19.5))
	var ov := T("01_HUD/04_ThanhKyNang/HUD_Slot_Cooldown_Overlay.png")
	tpb(r, "Cooldown", "01_HUD/04_ThanhKyNang/HUD_Slot_Cooldown_Overlay.png", (W - ov.get_width()) * 0.5, (W - ov.get_height()) * 0.5, TextureProgressBar.FILL_COUNTER_CLOCKWISE, 0)
	fsz(lab(r, "CooldownLabel", "", "ValueLabel", 0, 0, W, W, HORIZONTAL_ALIGNMENT_CENTER), 28)
	var kb := tex(r, "Key", "01_HUD/04_ThanhKyNang/HUD_KeyBadge.png", k(-9), k(-12))
	fsz(lab(kb, "Label", "1", "ValueLabel", 0, 0, kb.size.x, kb.size.y, HORIZONTAL_ALIGNMENT_CENTER), 18)
	icon(kb, "Icon", "03_Icons/PNG_72px/Icon_ChuotTrai.png", k(22), k(22), k(5.5), k(4)).visible = false
	var c := lab(r, "Cost", "15", "ValueLabel", 0, k(100), W, k(28), HORIZONTAL_ALIGNMENT_CENTER); c.add_theme_color_override("font_color", Color("#A9C8F2")); fsz(c, 18)
	save(r, "HUD/SkillSlot.tscn")

func build_ult_slot() -> void:
	var W := k(114); var H := k(142)
	var r := Control.new(); r.set_script(S("ult_slot.gd")); r.name = "UltSlot"; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.custom_minimum_size = Vector2(W, H); at(r, 0, 0, W, H)
	r.frame_charging = T("01_HUD/04_ThanhKyNang/HUD_Slot_Ult_Charging.png"); r.frame_full = T("01_HUD/04_ThanhKyNang/HUD_Slot_Ult_Full.png")
	tex(r, "Frame", "01_HUD/04_ThanhKyNang/HUD_Slot_Ult_Charging.png")
	tpb(r, "ChargeRing", "01_HUD/04_ThanhKyNang/HUD_Ult_ChargeRing.png", 0, 0, TextureProgressBar.FILL_CLOCKWISE, 55)
	icon(r, "Icon", "01_HUD/04_ThanhKyNang/HUD_Icon_Skill_TuyetKy.png", k(60), k(60), k(27), k(27))
	var kb := tex(r, "Key", "01_HUD/04_ThanhKyNang/HUD_KeyBadge.png", 0, k(-10))
	fsz(lab(kb, "Label", "R", "ValueLabel", 0, 0, kb.size.x, kb.size.y, HORIZONTAL_ALIGNMENT_CENTER), 18)
	save(r, "HUD/UltSlot.tscn")

func sep(parent: Node, nm: String) -> void:
	var s := ColorRect.new(); s.color = Color("#4B3324"); s.custom_minimum_size = Vector2(1, k(75)); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE; add(parent, s, nm)

func build_skill_bar() -> void:
	var W := k(800); var H := k(186)
	var r := Control.new(); r.set_script(S("skill_bar.gd")); r.name = "SkillBar"; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; at(r, 0, 0, W, H)
	var plate := PanelContainer.new(); plate.add_theme_stylebox_override("panel", sbt("01_HUD/04_ThanhKyNang/HUD_SkillBar_Plate.png", k(24), k(30), k(30), k(30), k(18)))
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE; add(r, plate, "Plate"); plate.set_anchors_preset(Control.PRESET_FULL_RECT)
	var row := box(plate, "Row", false, k(15)); row.alignment = BoxContainer.ALIGNMENT_CENTER
	var el := box(row, "Element", true, 1); el.size_flags_vertical = Control.SIZE_SHRINK_END
	icon(el, "Icon", "01_HUD/04_ThanhKyNang/HUD_Element_Moc.png", k(57), k(57))
	var ml := lab(el, "Label", "Mộc", "ValueLabel", 0, 0, -1, -1, HORIZONTAL_ALIGNMENT_CENTER); ml.add_theme_color_override("font_color", Color("#8ECA3C")); fsz(ml, 18)
	var pad := Control.new(); pad.custom_minimum_size = Vector2(0, k(14)); add(el, pad, "Pad")
	var basic := inst(row, "Basic", "HUD/SkillSlot.tscn"); basic.size_flags_vertical = Control.SIZE_SHRINK_END
	basic.frame_ready = T("01_HUD/04_ThanhKyNang/HUD_Slot_Basic.png"); basic.frame_active = null; basic.frame_nomana = null
	basic.icon_ready = T("01_HUD/04_ThanhKyNang/HUD_Icon_Skill_DanhThuong.png"); basic.key_text = ""; basic.key_icon = T("03_Icons/PNG_72px/Icon_ChuotTrai.png"); basic.cost_text = ""
	sep(row, "Sep1")
	var names := ["RoiTroi", "BaiGai", "GiapVoCay"]; var costs := ["15", "20", "25"]
	for i in 3:
		var s := inst(row, "Skill%d" % (i + 1), "HUD/SkillSlot.tscn"); s.size_flags_vertical = Control.SIZE_SHRINK_END
		s.icon_ready = T("01_HUD/04_ThanhKyNang/HUD_Icon_Skill_%s.png" % names[i]); s.key_text = str(i + 1); s.cost_text = costs[i]
	sep(row, "Sep2")
	var u := inst(row, "Ult", "HUD/UltSlot.tscn"); u.size_flags_vertical = Control.SIZE_SHRINK_END
	var d := box(row, "Dash", true, 2); d.size_flags_vertical = Control.SIZE_SHRINK_END
	var df := tex(d, "Frame", "01_HUD/04_ThanhKyNang/HUD_Dash_Frame.png"); df.custom_minimum_size = df.size
	icon(df, "Icon", "01_HUD/04_ThanhKyNang/HUD_Icon_Dash.png", k(36), k(36), k(15), k(15))
	lab(d, "Key", "Space", "SmallMuted", 0, 0, -1, -1, HORIZONTAL_ALIGNMENT_CENTER)
	var sp := Control.new(); sp.custom_minimum_size = Vector2(0, k(20)); add(d, sp, "Pad")
	save(r, "HUD/SkillBar.tscn")

func build_pact_gold() -> void:
	var r := Control.new(); r.set_script(S("pact_gold.gd")); r.name = "PactGold"; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; at(r, 0, 0, k(360), k(150))
	r.sigil_base = T("01_HUD/05_GiaoKeo_Tien/HUD_Pact_Sigil_Base.png"); r.sigil_full = T("01_HUD/05_GiaoKeo_Tien/HUD_Pact_Sigil_Full.png")
	var p := Control.new(); add(r, p, "Pact"); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; at(p, 0, 0, k(126), k(150))
	tex(p, "Sigil", "01_HUD/05_GiaoKeo_Tien/HUD_Pact_Sigil_Base.png")
	tpb(p, "Ring", "01_HUD/05_GiaoKeo_Tien/HUD_Pact_Ring_Fill.png", 0, 0, TextureProgressBar.FILL_CLOCKWISE, 58)
	var c := tex(p, "Counter", "01_HUD/05_GiaoKeo_Tien/HUD_Pact_Counter_Pill.png", k(24), k(112))
	var cl := lab(c, "Label", "35/60", "ValueLabel", 0, 0, c.size.x, c.size.y, HORIZONTAL_ALIGNMENT_CENTER); cl.add_theme_color_override("font_color", Color("#F0A6BF")); fsz(cl, 18)
	var g := PanelContainer.new(); g.add_theme_stylebox_override("panel", sbt("01_HUD/05_GiaoKeo_Tien/HUD_Gold_Plate.png", k(24), k(24), k(15))); g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add(r, g, "Gold"); at(g, k(147), k(72))
	var row := box(g, "Row", false, k(10))
	icon(row, "Icon", "01_HUD/05_GiaoKeo_Tien/HUD_Icon_Gold.png", k(27), k(27))
	lab(row, "Amount", "1.240", "BoldLabel")
	save(r, "HUD/PactGold.tscn")

func build_minimap() -> void:
	var mt := T("01_HUD/11_Minimap/HUD_Minimap_Frame.png"); var W := mt.get_width(); var H := mt.get_height()
	var r := Control.new(); r.set_script(S("minimap.gd")); r.name = "Minimap"; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; at(r, 0, 0, W, k(340))
	r.zoom = 0.3
	tex(r, "Background", "01_HUD/11_Minimap/HUD_Minimap_Background.png")
	var m := tex(r, "Mask", "01_HUD/11_Minimap/HUD_Minimap_Mask.png"); m.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var layer := Control.new(); add(m, layer, "MapLayer"); layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var map := TextureRect.new(); add(layer, map, "Map"); map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mk := Control.new(); add(layer, mk, "Markers"); mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex(r, "Frame", "01_HUD/11_Minimap/HUD_Minimap_Frame.png")
	var pl := tex(r, "PlayerIcon", "01_HUD/11_Minimap/HUD_Minimap_Icon_Player.png"); pl.position = (Vector2(W, H) * 0.5 - pl.size * 0.5).round()
	var nb := tex(r, "North", "01_HUD/11_Minimap/HUD_Minimap_North_Badge.png"); nb.position = Vector2(roundf((W - nb.size.x) * 0.5), k(-6))
	var nl := lab(nb, "Label", "B", "ValueLabel", 0, 0, nb.size.x, nb.size.y, HORIZONTAL_ALIGNMENT_CENTER); nl.add_theme_color_override("font_color", Color("#EBC27A")); fsz(nl, 20)
	for z in [["ZoomIn", "HUD_Minimap_Btn_ZoomIn.png", k(196), "Phóng to", "+"], ["ZoomOut", "HUD_Minimap_Btn_ZoomOut.png", k(234), "Thu nhỏ", "−"]]:
		var b := TextureButton.new(); b.texture_normal = T("01_HUD/11_Minimap/" + z[1]); b.tooltip_text = z[3]; add(r, b, z[0])
		var bt: Texture2D = b.texture_normal; at(b, W - bt.get_width() + k(3), z[2], bt.get_width(), bt.get_height())
		lab(b, "Label", z[4], "BoldLabel", 0, -1, bt.get_width(), bt.get_height(), HORIZONTAL_ALIGNMENT_CENTER)
	var hint := PanelContainer.new(); var sf := StyleBoxFlat.new(); sf.bg_color = Color("#1E1913"); sf.border_color = Color("#6F5138"); sf.set_border_width_all(1); sf.set_corner_radius_all(4)
	sf.content_margin_left = k(9); sf.content_margin_right = k(9); sf.content_margin_top = 1; sf.content_margin_bottom = 1
	hint.add_theme_stylebox_override("panel", sf); hint.mouse_filter = Control.MOUSE_FILTER_IGNORE; add(r, hint, "MapHint"); at(hint, k(-3), k(250))
	var hr := box(hint, "Row", false, k(6)); lab(hr, "Key", "M", "ValueLabel"); lab(hr, "Text", "Bản đồ", "SmallMuted")
	var al := tex(r, "AreaLabel", "01_HUD/11_Minimap/HUD_Minimap_AreaLabel_Plate.png"); al.position = Vector2(roundf((W - al.size.x) * 0.5), k(300))
	lab(al, "Label", "Làng Hệ Mộc", "ValueLabel", 0, 0, al.size.x, al.size.y, HORIZONTAL_ALIGNMENT_CENTER)
	save(r, "HUD/Minimap.tscn")

func build_tracker() -> void:
	var row := Control.new(); row.set_script(S("tracker_row.gd")); row.name = "TrackerRow"; row.custom_minimum_size = Vector2(k(402), k(36)); row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := NinePatchRect.new(); h.texture = T("02_Quest/05_TheoDoiHUD/Quest_Tracker_Highlight.png"); h.patch_margin_left = 5; h.patch_margin_right = 5; h.patch_margin_top = 5; h.patch_margin_bottom = 5
	add(row, h, "Highlight"); anchor(h, 0, 0, 1, 1, k(-6), 0, k(6), 0); h.visible = false; h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := box(row, "Row", false, k(10)); hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon(hb, "Bullet", "02_Quest/05_TheoDoiHUD/Quest_Tracker_Bullet.png", k(20), k(20)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t := lab(hb, "Text", "Mục tiêu", ""); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; fsz(t, 21)
	var tag := PanelContainer.new(); tag.add_theme_stylebox_override("panel", sbt("02_Quest/03_ChiTiet/Quest_Tag_DaGhiNhanTruoc.png", k(14), k(12), k(2))); tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add(hb, tag, "Tag"); var tl := lab(tag, "Label", "Đã ghi nhận trước", "ValueLabel"); fsz(tl, 16); tl.add_theme_color_override("font_color", Color("#A9D46A")); tl.add_theme_constant_override("outline_size", 0)
	tag.visible = false
	lab(hb, "Progress", "", "ValueLabel")
	save(row, "HUD/TrackerRow.tscn")
	var r := Control.new(); r.set_script(S("quest_tracker.gd")); r.name = "QuestTracker"; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; at(r, 0, 0, k(450), k(180))
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", sbt("02_Quest/05_TheoDoiHUD/Quest_Tracker_Panel.png", k(24), k(24), k(18))); p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add(r, p, "Panel"); p.custom_minimum_size = Vector2(k(450), 0)
	var b := box(p, "Box", true, k(4))
	var hd := box(b, "Header", false, k(8)); icon(hd, "Icon", "02_Quest/05_TheoDoiHUD/Quest_Icon_Scroll.png", k(21), k(24)); lab(hd, "Text", "NHIỆM VỤ CHÍNH", "CapsLabel")
	fsz(lab(b, "Title", "Tên nhiệm vụ", "TitleLabel"), 31)
	box(b, "Rows", true, k(2))
	save(r, "HUD/QuestTracker.tscn")

func build_toast() -> void:
	var r := PanelContainer.new(); r.set_script(S("toast.gd")); r.name = "Toast"; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.style_normal = sbt("01_HUD/08_ThongBao/HUD_Toast_Panel.png", k(24), k(21), k(15))
	r.style_pact = sbt("01_HUD/08_ThongBao/HUD_Toast_Pact_Panel.png", k(24), k(21), k(15))
	r.add_theme_stylebox_override("panel", r.style_normal); r.custom_minimum_size = Vector2(k(408), 0); r.size_flags_horizontal = Control.SIZE_SHRINK_END
	var row := box(r, "Row", false, k(14))
	var f := tex(row, "IconFrame", "01_HUD/08_ThongBao/HUD_Toast_IconFrame.png"); f.custom_minimum_size = f.size; f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon(f, "Icon", "03_Icons/PNG_72px/Icon_VatPham.png", k(30), k(30), k(9), k(9))
	var t := box(row, "Text", true, 0); t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fsz(lab(t, "Title", "Vật phẩm", "BoldLabel"), 21); lab(t, "Sub", "", "SmallMuted")
	save(r, "HUD/Toast.tscn")

func build_banners() -> void:
	var orn := T("01_HUD/08_ThongBao/HUD_Banner_Area_Ornament.png"); var W := orn.get_width()
	var r := Control.new(); r.set_script(S("banner.gd")); r.name = "AreaBanner"; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; at(r, 0, 0, W, k(120))
	tex(r, "Ornament", "01_HUD/08_ThongBao/HUD_Banner_Area_Ornament.png", 0, k(62))
	lab(r, "Sub", "KHU VỰC MỚI", "CapsLabel", 0, 0, W, k(26), HORIZONTAL_ALIGNMENT_CENTER).add_theme_color_override("font_color", Color("#B4AA92"))
	lab(r, "Title", "Tên khu vực", "BannerTitle", 0, k(22), W, k(86), HORIZONTAL_ALIGNMENT_CENTER)
	r.visible = false
	save(r, "HUD/AreaBanner.tscn")
	var bgt := T("02_Quest/06_ThongBao/Quest_Banner_NhiemVuMoi.png")
	var q := Control.new(); q.set_script(S("banner.gd")); q.name = "QuestBanner"; q.mouse_filter = Control.MOUSE_FILTER_IGNORE; at(q, 0, 0, bgt.get_width(), bgt.get_height())
	q.hold_time = 3.0
	q.tex_new = bgt; q.tex_update = T("02_Quest/06_ThongBao/Quest_Banner_CapNhat.png"); q.tex_done = T("02_Quest/06_ThongBao/Quest_Banner_HoanThanh.png"); q.tex_pre = T("02_Quest/06_ThongBao/Quest_Banner_DaGhiNhanTruoc.png")
	tex(q, "Bg", "02_Quest/06_ThongBao/Quest_Banner_NhiemVuMoi.png")
	lab(q, "Kind", "NHIỆM VỤ MỚI", "CapsLabel", k(120), k(26), k(640), k(24))
	fsz(lab(q, "Title", "Tên nhiệm vụ", "TitleLabel", k(120), k(46), k(650), k(50)), 39)
	lab(q, "Sub", "", "MutedLabel", k(120), k(94), k(640), k(28))
	q.visible = false
	save(q, "HUD/QuestBanner.tscn")

func build_boss() -> void:
	var fr := T("01_HUD/09_Boss/HUD_Boss_Bar_Frame.png"); var W := fr.get_width()
	var r := Control.new(); r.set_script(S("boss_bar.gd")); r.name = "BossBar"; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; at(r, 0, 0, W, k(118))
	lab(r, "Name", "Tên boss", "BossName", 0, 0, W, k(52), HORIZONTAL_ALIGNMENT_CENTER)
	var hp := bar(r, "HP", "01_HUD/09_Boss/HUD_Boss_Bar_Frame.png", "01_HUD/09_Boss/HUD_Boss_Bar_Fill.png", "01_HUD/02_ThanhChiSo/HUD_Bar_Lag_Fill.png", 0, k(52))
	var fill: TextureProgressBar = hp.get_node("Fill")
	var mk := Control.new(); add(hp, mk, "Markers"); mk.mouse_filter = Control.MOUSE_FILTER_IGNORE; at(mk, fill.position.x, fill.position.y, fill.texture_progress.get_width(), fill.texture_progress.get_height())
	var af := T("01_HUD/09_Boss/HUD_Boss_Armor_Frame.png")
	bar(r, "Armor", "01_HUD/09_Boss/HUD_Boss_Armor_Frame.png", "01_HUD/09_Boss/HUD_Boss_Armor_Fill.png", "", roundf((W - af.get_width()) * 0.5), k(104))
	r.get_node("Armor").set_script(null); (r.get_node("Armor/Fill") as TextureProgressBar).value = 60
	r.visible = false
	save(r, "HUD/BossBar.tscn")

func build_prompt() -> void:
	var r := Control.new(); r.set_script(S("interact_prompt.gd")); r.name = "InteractPrompt"; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; at(r, 0, 0, k(270), k(110))
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", sbt("01_HUD/06_TuongTac/HUD_Prompt_Panel.png", k(24), k(21), k(16))); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; add(r, p, "Panel")
	var row := box(p, "Row", false, k(14))
	var kc := tex(row, "Key", "01_HUD/06_TuongTac/HUD_Keycap.png"); kc.custom_minimum_size = kc.size; kc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lab(kc, "Label", "E", "BoldLabel", 0, -1, kc.size.x, kc.size.y - 3, HORIZONTAL_ALIGNMENT_CENTER)
	var t := box(row, "Text", true, -2); t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lab(t, "Action", "Nói chuyện", "BoldLabel"); lab(t, "Target", "Tên NPC", "SmallMuted")
	r.visible = false
	save(r, "HUD/InteractPrompt.tscn")

func build_enemy_bar() -> void:
	var fr := T("01_HUD/07_KeDich/HUD_Enemy_Bar_Frame.png")
	var r := Control.new(); r.set_script(S("enemy_health_bar.gd")); r.name = "EnemyHealthBar"; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; at(r, 0, 0, fr.get_width(), fr.get_height())
	bar(r, "Bar", "01_HUD/07_KeDich/HUD_Enemy_Bar_Frame.png", "01_HUD/07_KeDich/HUD_Enemy_Bar_Fill.png", "01_HUD/07_KeDich/HUD_Enemy_Bar_Lag.png", 0, 0)
	save(r, "HUD/EnemyHealthBar.tscn")

func build_damage() -> void:
	var l := Label.new(); l.set_script(S("damage_number.gd")); l.name = "DamageNumber"; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ls := LabelSettings.new(); ls.font = F.bold; ls.font_size = fs(36); ls.outline_size = 5; ls.outline_color = Color("#0B0907"); ls.font_color = Color("#F2E6C8")
	l.label_settings = ls; l.text = "−48"
	save(l, "HUD/DamageNumber.tscn")

func build_hud() -> void:
	var cl := CanvasLayer.new(); cl.set_script(S("hud.gd")); cl.name = "HUD"
	var r := Control.new(); add(cl, r, "Root"); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.theme = theme
	# khung cố định 1080×920 để editor luôn hiện đúng bố cục; khi chạy game hud.gd tự kéo theo cửa sổ
	r.position = Vector2.ZERO; r.size = Vector2(1080, 920)
	var v := TextureRect.new(); v.texture = T("01_HUD/10_HieuUngManHinh/HUD_Vignette_LowHP.png"); v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; v.stretch_mode = TextureRect.STRETCH_SCALE
	add(r, v, "LowHPVignette"); v.set_anchors_preset(Control.PRESET_FULL_RECT); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.visible = false
	var w := Control.new(); add(r, w, "WorldLayer"); w.set_anchors_preset(Control.PRESET_FULL_RECT); w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# góc trên trái
	var pf: Control = inst(r, "PlayerFrame", "HUD/PlayerFrame.tscn"); anchor(pf, 0, 0, 0, 0, M, M, M + pf.size.x, M + pf.size.y)
	# góc trên phải
	var mm: Control = inst(r, "Minimap", "HUD/Minimap.tscn"); anchor(mm, 1, 0, 1, 0, -M - mm.size.x, M, -M, M + mm.size.y)
	# cạnh trái, giữa
	var qt: Control = inst(r, "QuestTracker", "HUD/QuestTracker.tscn"); anchor(qt, 0, 0.5, 0, 0.5, M, -k(120), M + qt.size.x, -k(120) + qt.size.y)
	# trên giữa
	var ab: Control = inst(r, "AreaBanner", "HUD/AreaBanner.tscn"); anchor(ab, 0.5, 0, 0.5, 0, -ab.size.x / 2, 118, ab.size.x / 2, 118 + ab.size.y)
	var qb: Control = inst(r, "QuestBanner", "HUD/QuestBanner.tscn"); anchor(qb, 0.5, 0, 0.5, 0, -qb.size.x / 2, 200, qb.size.x / 2, 200 + qb.size.y)
	var bb: Control = inst(r, "BossBar", "HUD/BossBar.tscn"); anchor(bb, 0.5, 0, 0.5, 0, -bb.size.x / 2, 118, bb.size.x / 2, 118 + bb.size.y)
	# dưới giữa
	var sb: Control = inst(r, "SkillBar", "HUD/SkillBar.tscn"); anchor(sb, 0.5, 1, 0.5, 1, -sb.size.x / 2, -18 - sb.size.y, sb.size.x / 2, -18)
	var wh := box(r, "Whisper", true, 0); anchor(wh, 0.5, 1, 0.5, 1, -k(700), -18 - sb.size.y - k(110), k(700), -18 - sb.size.y - k(20))
	wh.alignment = BoxContainer.ALIGNMENT_END
	var whh := box(wh, "Header", false, k(8)); whh.alignment = BoxContainer.ALIGNMENT_CENTER
	icon(whh, "Sigil", "01_HUD/08_ThongBao/HUD_Whisper_Sigil.png", k(20), k(24)); lab(whh, "Label", "THỰC THỂ", "CapsLabel").add_theme_color_override("font_color", Color("#E07FA0"))
	lab(wh, "Text", "“Lời thì thầm”", "WhisperLabel", 0, 0, -1, -1, HORIZONTAL_ALIGNMENT_CENTER)
	wh.visible = false
	# góc dưới trái
	var pg: Control = inst(r, "PactGold", "HUD/PactGold.tscn"); anchor(pg, 0, 1, 0, 1, M, -M - pg.size.y, M + pg.size.x, -M)
	# góc dưới phải: thông báo xếp từ dưới lên
	var ts := VBoxContainer.new(); ts.set_script(S("toast_stack.gd")); add(r, ts, "ToastStack"); ts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor(ts, 1, 1, 1, 1, -M - k(408), -M - k(400), -M, -M)
	ts.alignment = BoxContainer.ALIGNMENT_END; ts.add_theme_constant_override("separation", int(k(10))); ts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	inst(r, "InteractPrompt", "HUD/InteractPrompt.tscn")
	save(cl, "HUD/HUD.tscn")

# ---------------- QUEST ----------------
func build_quest_parts() -> void:
	var li := T("02_Quest/02_DanhSach/Quest_ListItem_Normal.png")
	var it := Button.new(); it.set_script(S("quest_list_item.gd")); it.name = "QuestListItem"; it.toggle_mode = true; it.theme_type_variation = &"QuestListItem"
	it.custom_minimum_size = li.get_size(); it.focus_mode = Control.FOCUS_NONE
	it.style_warning = sbt("02_Quest/02_DanhSach/Quest_ListItem_Warning.png", k(18)); it.style_done = sbt("02_Quest/02_DanhSach/Quest_ListItem_Done.png", k(18))
	var b := box(it, "Box", true, -1, k(27), k(14)); b.size = Vector2(li.get_width() - k(80), k(60))
	lab(b, "Title", "Tên nhiệm vụ", "BoldLabel"); lab(b, "Sub", "Chính · Đang làm", "SmallMuted")
	var pin := icon(it, "Pin", "02_Quest/02_DanhSach/Quest_Icon_Tracked.png", k(27), k(33)); anchor(pin, 1, 0.5, 1, 0.5, -k(57), -k(16.5), -k(30), k(16.5))
	save(it, "Quest/QuestListItem.tscn")
	var o := VBoxContainer.new(); o.set_script(S("objective_row.gd")); o.name = "ObjectiveRow"; o.add_theme_constant_override("separation", 0); o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := box(o, "Row", false, k(18)); row.custom_minimum_size = Vector2(0, k(56))
	icon(row, "Icon", "02_Quest/03_ChiTiet/Quest_Obj_Todo.png", k(30), k(30)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tx := lab(row, "Text", "Mục tiêu", ""); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tag := PanelContainer.new(); tag.add_theme_stylebox_override("panel", sbt("02_Quest/03_ChiTiet/Quest_Tag_DaGhiNhanTruoc.png", k(14), k(14), k(3))); tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add(row, tag, "Tag"); var tl := lab(tag, "Label", "Đã ghi nhận trước", "ValueLabel"); fsz(tl, 17); tl.add_theme_color_override("font_color", Color("#A9D46A")); tl.add_theme_constant_override("outline_size", 0)
	tag.visible = false
	lab(row, "Progress", "", "BoldLabel")
	var dv := TextureRect.new(); dv.texture = T("02_Quest/03_ChiTiet/Quest_Divider.png"); dv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; dv.stretch_mode = TextureRect.STRETCH_SCALE
	dv.custom_minimum_size = Vector2(0, 1); add(o, dv, "Divider")
	save(o, "Quest/ObjectiveRow.tscn")
	var ch := PanelContainer.new(); ch.set_script(S("reward_chip.gd")); ch.name = "RewardChip"; ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ch.add_theme_stylebox_override("panel", sbt("02_Quest/03_ChiTiet/Quest_Chip_XP.png", k(18), k(48), k(8)))
	fsz(lab(ch, "Label", "+120 XP", "BoldLabel"), 21)
	save(ch, "Quest/RewardChip.tscn")

func build_journal() -> void:
	var r := Control.new(); r.set_script(S("quest_journal.gd")); r.name = "QuestJournal"; r.theme = theme; r.position = Vector2.ZERO; r.size = Vector2(1080, 920)
	var bg := TextureRect.new(); bg.texture = T("02_Quest/01_KhungSo/Quest_Book_Background.png"); bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bg.stretch_mode = TextureRect.STRETCH_SCALE
	add(r, bg, "Background"); bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var tbt := T("02_Quest/01_KhungSo/Quest_TabBar.png")
	var tb := TextureRect.new(); tb.texture = tbt; tb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tb.stretch_mode = TextureRect.STRETCH_SCALE
	add(r, tb, "TabBar"); anchor(tb, 0, 0, 1, 0, 0, 0, 0, tbt.get_height())
	var tabs := box(tb, "Tabs", false, k(6)); anchor(tabs, 0, 0, 0, 0, k(48), k(24), k(48) + k(1250), tbt.get_height())
	var kq := tex(tabs, "KeyQ", "02_Quest/01_KhungSo/Quest_Keycap_Small.png"); kq.custom_minimum_size = kq.size; kq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lab(kq, "Label", "Q", "ValueLabel", 0, -1, kq.size.x, kq.size.y - 3, HORIZONTAL_ALIGNMENT_CENTER)
	var grp := ButtonGroup.new()
	for t in ["Túi đồ", "Kỹ năng", "Nhiệm vụ", "Bản đồ", "Tài liệu", "Giao kèo"]:
		var b := Button.new(); b.text = t; b.toggle_mode = true; b.button_group = grp; b.theme_type_variation = &"TabButton"; b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(k(150), tbt.get_height() - k(24)); b.button_pressed = t == "Nhiệm vụ"; add(tabs, b, "Tab_" + t.replace(" ", ""))
	var ke := tex(tabs, "KeyE", "02_Quest/01_KhungSo/Quest_Keycap_Small.png"); ke.custom_minimum_size = ke.size; ke.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lab(ke, "Label", "E", "ValueLabel", 0, -1, ke.size.x, ke.size.y - 3, HORIZONTAL_ALIGNMENT_CENTER)
	var ttl := lab(tb, "BookTitle", "Sổ phù thủy", "TitleLabel", 0, 0, -1, -1, HORIZONTAL_ALIGNMENT_RIGHT); anchor(ttl, 1, 0, 1, 0, -k(420), k(8), -k(48), tbt.get_height() - k(8))
	ttl.add_theme_color_override("font_color", Color("#9A7B58")); fsz(ttl, 36)
	var top := tbt.get_height() + k(48); var bot := k(72)
	var ft := T("02_Quest/02_DanhSach/Quest_Filter_Track.png")
	var left := Control.new(); add(r, left, "Left"); anchor(left, 0, 0, 0, 1, k(48), top, k(48) + ft.get_width(), -bot)
	var fl := tex(left, "Filter", "02_Quest/02_DanhSach/Quest_Filter_Track.png")
	var fb := box(fl, "Buttons", false, k(6), k(7.5), k(7.5)); var fg := ButtonGroup.new()
	for f in [["Tất cả", "all"], ["Chính", "main"], ["Phụ", "side"], ["Đã xong", "done"]]:
		var b := Button.new(); b.text = f[0]; b.toggle_mode = true; b.button_group = fg; b.theme_type_variation = &"FilterButton"; b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(k(138), ft.get_height() - k(15)); b.set_meta("filter", f[1]); b.button_pressed = f[1] == "all"; add(fb, b, "F_" + f[1])
	var sc := ScrollContainer.new(); add(left, sc, "Scroll"); anchor(sc, 0, 0, 1, 1, 0, ft.get_height() + k(24), k(14), 0); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box(sc, "List", true, k(10))
	var d := PanelContainer.new(); d.add_theme_stylebox_override("panel", sbt("02_Quest/03_ChiTiet/Quest_Detail_Panel.png", k(24), k(48), k(36))); add(r, d, "Detail")
	anchor(d, 0, 0, 1, 1, k(48) + ft.get_width() + k(39), top, -k(48), -bot)
	var bx := box(d, "Box", true, k(14))
	var head := box(bx, "Head", false, k(20))
	var info := box(head, "Info", true, 0); info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab(info, "Kind", "NHIỆM VỤ CHÍNH · ĐANG LÀM", "CapsLabel")
	var tt := lab(info, "Title", "Tên nhiệm vụ", "TitleLabel"); fsz(tt, 54); tt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var meta := HFlowContainer.new(); add(info, meta, "Meta"); meta.add_theme_constant_override("h_separation", int(k(8)))
	icon(meta, "GiverIcon", "03_Icons/PNG_72px/Icon_NPC.png", k(21), k(21), 0, 0, Color("#B4AA92")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lab(meta, "Giver", "Người giao:", "MutedLabel")
	var gap := Control.new(); gap.custom_minimum_size = Vector2(k(16), 0); add(meta, gap, "Gap")
	icon(meta, "LocIcon", "03_Icons/PNG_72px/Icon_DanhDau.png", k(21), k(21), 0, 0, Color("#B4AA92")).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lab(meta, "Location", "Khu vực", "MutedLabel")
	var tr := CheckBox.new(); tr.text = "Theo dõi trên HUD"; tr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; tr.focus_mode = Control.FOCUS_NONE; add(head, tr, "Track")
	var jr := lab(bx, "Journal", "Nhật ký…", "JournalLabel"); jr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab(bx, "ObjHeader", "MỤC TIÊU", "CapsLabel").add_theme_color_override("font_color", Color("#B4AA92"))
	box(bx, "Objectives", true, 0)
	lab(bx, "RewardHeader", "PHẦN THƯỞNG", "CapsLabel").add_theme_color_override("font_color", Color("#B4AA92"))
	var rw := HFlowContainer.new(); add(bx, rw, "Rewards"); rw.add_theme_constant_override("h_separation", int(k(14))); rw.add_theme_constant_override("v_separation", int(k(10)))
	var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; add(bx, sp, "Spacer")
	var btns := box(bx, "Buttons", false, k(18))
	var bt := T("02_Quest/04_Nut/Quest_Btn_Primary_Normal.png")
	var m := Button.new(); m.text = "Đánh dấu trên bản đồ"; m.theme_type_variation = &"PrimaryButton"; m.icon = T("03_Icons/PNG_72px/Icon_DanhDau.png"); m.custom_minimum_size = bt.get_size(); m.focus_mode = Control.FOCUS_NONE; add(btns, m, "MarkMap")
	m.add_theme_color_override("icon_normal_color", Color("#EBC27A")); m.add_theme_color_override("icon_hover_color", Color("#F5DCA6"))
	var dc := Button.new(); dc.text = "Xem tài liệu liên quan"; dc.custom_minimum_size = bt.get_size(); dc.focus_mode = Control.FOCUS_NONE; add(btns, dc, "Docs")
	var fo := box(r, "Footer", false, k(36)); anchor(fo, 0, 1, 1, 1, k(48), -k(60), -k(48), -k(14))
	for h in [["Q / E", "Chuyển tab"], ["W / S", "Chọn nhiệm vụ"], ["T", "Theo dõi"], ["M", "Đánh dấu bản đồ"]]:
		var hb := box(fo, "Hint_" + h[0].replace(" / ", "").replace(" ", ""), false, k(8)); lab(hb, "Key", h[0], "ValueLabel"); lab(hb, "Text", h[1], "HintLabel")
	var fsp := Control.new(); fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; add(fo, fsp, "Spacer")
	var esc := box(fo, "Hint_Esc", false, k(8)); lab(esc, "Key", "Esc", "ValueLabel"); lab(esc, "Text", "Đóng sổ", "HintLabel")
	save(r, "Quest/QuestJournal.tscn")

# ---------------- DEMO ----------------
func build_demos() -> void:
	for mode in ["KhamPha", "ChienDau"]:
		var n := Node.new(); n.name = "Demo_HUD_" + mode; n.set_script(load(G + "Scenes/Demo/demo_hud.gd")); n.set("mode", mode)
		var bg := TextureRect.new(); bg.texture = load(G + "Demo_Assets/Demo_Canh_%s.png" % mode); bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add(n, bg, "BackgroundMinhHoa"); bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		inst(n, "HUD", "HUD/HUD.tscn")
		save(n, "Demo/Demo_HUD_%s.tscn" % mode)
	var q := Node.new(); q.name = "Demo_QuestJournal"; q.set_script(load(G + "Scenes/Demo/demo_quest.gd"))
	inst(q, "QuestJournal", "Quest/QuestJournal.tscn")
	save(q, "Demo/Demo_QuestJournal.tscn")

func _init() -> void:
	make_theme()
	build_player_frame(); build_skill_slot(); build_ult_slot(); build_skill_bar(); build_pact_gold(); build_minimap()
	build_tracker(); build_toast(); build_banners(); build_boss(); build_prompt(); build_enemy_bar(); build_damage()
	build_hud(); build_quest_parts(); build_journal(); build_demos()
	quit()
