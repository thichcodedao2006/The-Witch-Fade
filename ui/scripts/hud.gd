@tool
## HUD chính – gom toàn bộ API để gameplay gọi (khung thiết kế 1920×1080).
extends CanvasLayer
class_name TWFHud

const DMG := preload("res://ui/scenes/hud/damage_number.tscn")
const ENEMY_BAR := preload("res://ui/scenes/hud/enemy_health_bar.tscn")
const REACTION := preload("res://ui/scenes/hud/reaction_text.tscn")

@onready var player: TWFPlayerFrame = $Root/PlayerFrame
@onready var minimap: TWFMinimap = $Root/Minimap
@onready var tracker: TWFQuestTracker = $Root/QuestTracker
@onready var toasts: TWFToastStack = $Root/ToastStack
@onready var skills: TWFSkillBar = $Root/SkillBar
@onready var area_banner: TWFBanner = $Root/AreaBanner
@onready var quest_banner: TWFBanner = $Root/QuestBanner
@onready var boss: TWFBossBar = $Root/BossBar
@onready var prompt: TWFInteractPrompt = $Root/InteractPrompt
@onready var whisper_box: Control = $Root/Whisper
@onready var whisper_label: Label = $Root/Whisper/Text
@onready var vignette: TextureRect = $Root/LowHPVignette
@onready var world_layer: Control = $Root/WorldLayer
@onready var owl_bubble: TWFOwlBubble = get_node_or_null("Root/WorldLayer/OwlBubble")
## Mũi tên + chân dung chỉ về NPC đang chờ. Có thể null nếu scene không gắn.
@onready var quest_guide: TWFQuestGuide = get_node_or_null("Root/WorldLayer/QuestGuide")
## Sổ phù thủy (Túi đồ / Kỹ năng / Nhiệm vụ). Có thể null nếu scene không gắn.
@onready var book: TWFWitchBook = get_node_or_null("WitchBook")
@onready var pact_gold: TWFPactGold = $Root/PactGold
@onready var fishing_ui: TWFFishingUI = get_node_or_null("Root/FishingMinigame")
@onready var fish_discovery: TWFFishDiscoveryCard = get_node_or_null("Root/FishDiscoveryCard")
## Giao diện nướng cá (chọn cá, gợi ý phím, kết quả). Có thể null nếu scene không gắn.
@onready var grill_ui: TWFGrillingUI = get_node_or_null("Root/GrillingUI")
@onready var consumable_slot: TWFConsumableSlot = get_node_or_null("Root/ConsumableSlot")
## 2 ô dùng nhanh vật phẩm (Q / E) dưới khung nhân vật.
@onready var quick_items: Control = get_node_or_null("Root/QuickItems")
@onready var quick_slots: Array[TWFQuickItemSlot] = [get_node_or_null("Root/QuickItems/Q"), get_node_or_null("Root/QuickItems/E")]
@onready var book_button: TWFHudBookButton = get_node_or_null("Root/BookButton")
## Bản đồ lớn (phím M). Có thể null nếu scene không gắn.
@onready var world_map: TWFWorldMap = get_node_or_null("Root/WorldMap")
## Giao diện cửa hàng trang bị (mở khi tương tác chủ tiệm).
@onready var shop_ui: TWFShopUI = get_node_or_null("Root/ShopUI")
@onready var shop_binder: ShopBinder = get_node_or_null("ShopBinder")
## Giao diện sạp thu mua cá (mở khi bấm vào cái cân trước sạp).
@onready var forge_ui: TWFForgeUI = get_node_or_null("Root/ForgeUI")
@onready var forge_binder: ForgeBinder = get_node_or_null("ForgeBinder")
@onready var fish_stall_ui: TWFFishStallUI = get_node_or_null("Root/FishStallUI")
@onready var fish_stall_binder: FishStallBinder = get_node_or_null("FishStallBinder")
## Panel xem / ghép tranh (câu đố cửa hang Người giữ lễ). Có thể null nếu scene không gắn.
@onready var picture_binder: PicturePanelBinder = get_node_or_null("PicturePanelBinder")
## Khi chạy game: khung Root phủ kín cửa sổ và thu phóng đồng đều sao cho vùng thiết kế
## luôn tối thiểu 1920×1080 → tỉ lệ giữa các thành phần giữ nguyên.
@export var fit_viewport := true
## Tắt tay cho từng level (ghi đè trên instance HUD) để ẩn minimap và khóa bản đồ lớn (M).
@export var map_enabled := true
## Khu dạng dungeon (tổ ong, hang…) tự tắt bản đồ: thêm đường dẫn scene vào đây,
## hoặc đặt metadata "hide_minimap" = true trên node gốc của scene.
## (Ghi ở script thay vì trong từng level vì beehive / cave được dựng lại bằng tool.)
@export var no_minimap_scenes: PackedStringArray = [
	"res://levels/level1/beehive_interior.tscn",
	"res://levels/level1/ritual_keeper_cave.tscn",
]

var _fishing_hud_hidden := false
var _hud_fade_tween: Tween
var _saved_hud_alphas: Dictionary = {}
var _cutscene_hud_hidden := false
var _cutscene_hud_tween: Tween
## Có Cutscene (node) đang chiếu — kể cả cảnh hides_hud = false (vẫn giữ HUD gameplay).
var _cutscene_running := false
var _quest_panel_tween: Tween
var _map_enabled := true
## Người chơi tự ẩn HUD bằng phím toggle_hud (mặc định H). Chỉ ẩn khung Root;
## Sổ phù thủy, Cài đặt vẫn mở được; bảng cửa hàng / bản đồ / câu cá / tranh mở ra thì HUD tự hiện lại.
var _user_hud_hidden := false


func _ready() -> void:
	if fit_viewport:
		_fit()
	if not Engine.is_editor_hint():
		if fit_viewport:
			get_viewport().size_changed.connect(_fit)
		CutsceneDirector.hud_hidden_changed.connect(_on_cutscene_hud_hidden_changed)
		EventBus.cutscene_started.connect(func(_c: Node) -> void: _set_cutscene_running(true))
		EventBus.cutscene_ended.connect(func(_c: Node) -> void: _set_cutscene_running(false))
		if world_map:
			world_map.source = minimap
		set_map_enabled(map_enabled and not _area_hides_minimap())
		_cutscene_running = CutsceneDirector.is_playing()
		if CutsceneDirector.is_hud_hidden():
			_apply_cutscene_hud_hidden(true, true)
		elif _cutscene_running:
			_update_quest_panel(true)
		for panel in [shop_ui, forge_ui, fish_stall_ui, world_map, fishing_ui, fish_discovery, grill_ui,
				get_node_or_null("Root/PictureViewer"), get_node_or_null("Root/SlidingPuzzle")]:
			if panel:
				(panel as CanvasItem).visibility_changed.connect(_on_hud_panel_visibility_changed.bind(panel))


# ---------------------------------------------------------------- Ẩn HUD (phím H)
func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if InputMap.has_action(&"toggle_hud") and event.is_action_pressed(&"toggle_hud", false):
		set_user_hud_hidden(not _user_hud_hidden)
		get_viewport().set_input_as_handled()

## Ẩn / hiện toàn bộ HUD trên màn hình (chụp ảnh, quay phim...).
func set_user_hud_hidden(hidden: bool) -> void:
	_user_hud_hidden = hidden
	var root := get_node_or_null("Root") as CanvasItem
	if root:
		root.visible = not hidden

func is_user_hud_hidden() -> bool:
	return _user_hud_hidden

## Bảng cần thao tác (cửa hàng, bản đồ, câu cá…) mở ra lúc HUD đang ẩn → hiện HUD lại, kẻo bảng vô hình.
func _on_hud_panel_visibility_changed(panel: CanvasItem) -> void:
	if _user_hud_hidden and panel.visible:
		set_user_hud_hidden(false)

## Bật / tắt hệ thống bản đồ (minimap + bản đồ lớn M). Dùng để tắt trong dungeon và hang động.
func set_map_enabled(enabled: bool) -> void:
	_map_enabled = enabled
	if minimap:
		minimap.visible = enabled
	if not enabled and world_map and world_map.visible:
		world_map.close()

func is_map_enabled() -> bool:
	return _map_enabled


## HUD nằm ngay dưới node gốc của level: xét đường dẫn scene / metadata của node đó.
func _area_hides_minimap() -> bool:
	var area := get_parent()
	if area == null:
		return false
	if area.get_meta(&"hide_minimap", false):
		return true
	return area.scene_file_path != "" and area.scene_file_path in no_minimap_scenes


func _on_cutscene_hud_hidden_changed(hidden: bool) -> void:
	_apply_cutscene_hud_hidden(hidden, false)


func _apply_cutscene_hud_hidden(hidden: bool, instant: bool) -> void:
	if _cutscene_hud_hidden == hidden and not instant:
		return
	_cutscene_hud_hidden = hidden
	set_gameplay_hud_hidden(hidden, 0.0 if instant else (0.2 if hidden else 0.28))
	_update_quest_panel(instant)


func _set_cutscene_running(running: bool) -> void:
	if _cutscene_running == running:
		return
	_cutscene_running = running
	_update_quest_panel(false)


## Bảng nhiệm vụ (QuestTracker) và ToastStack ẩn suốt mọi cutscene: cảnh ẩn HUD qua
## CutsceneDirector.hide_hud() (cutscene viết bằng code, chuyển cảnh…) và mọi Cutscene đang chiếu,
## kể cả cảnh hides_hud = false — chỉ còn AreaBanner và QuestBanner hiện trong cutscene.
## Tách khỏi set_gameplay_hud_hidden() để cửa hàng / panel ghép tranh vẫn giữ bảng nhiệm vụ & toast.
func _update_quest_panel(instant: bool) -> void:
	var parts: Array[Control] = []
	for c in [tracker, toasts]:
		if c != null:
			parts.append(c)
	if parts.is_empty():
		return
	if _quest_panel_tween and _quest_panel_tween.is_valid():
		_quest_panel_tween.kill()
	_quest_panel_tween = null
	var hidden := _cutscene_hud_hidden or _cutscene_running
	if instant:
		for c in parts:
			c.modulate.a = 0.0 if hidden else _gameplay_alpha(c, false)
		return
	_quest_panel_tween = create_tween().set_parallel(true)
	for c in parts:
		var target_a := 0.0 if hidden else _gameplay_alpha(c, false)
		_quest_panel_tween.tween_property(c, "modulate:a", target_a, 0.2 if hidden else 0.28)

## Phần HUD ẩn khi gọi set_gameplay_hud_hidden(): chiến đấu / điều khiển.
## Không có trong danh sách: QuestTracker & ToastStack (ẩn riêng theo cutscene, xem _update_quest_panel),
## AreaBanner & QuestBanner (vẫn hiện trong cutscene).
func _gameplay_hud_parts() -> Array[Control]:
	var out: Array[Control] = []
	for c in [player, minimap, skills, consumable_slot, quick_items, book_button, boss, pact_gold,
			prompt, whisper_box, vignette, world_layer]:
		if c != null:
			out.append(c)
	return out

## Các phần mà minigame câu cá cũng đang ẩn — hiện lại sau cutscene thì giữ ẩn nếu vẫn đang câu.
func _gameplay_alpha(c: Control, hidden: bool) -> float:
	if hidden:
		return 0.0
	if c == minimap and not _map_enabled:
		return 0.0
	if _fishing_hud_hidden and c in [tracker, player, minimap, skills, consumable_slot, quick_items, book_button, prompt, whisper_box]:
		return 0.0
	return 1.0

## Mờ dần / hiện lại phần HUD gameplay (máu, minimap, ô skill…). Bảng nhiệm vụ không thuộc phần này:
## nó tự ẩn theo cutscene (_update_quest_panel). duration <= 0: đổi ngay.
func set_gameplay_hud_hidden(hidden: bool, duration := 0.2) -> void:
	if _cutscene_hud_tween and _cutscene_hud_tween.is_valid():
		_cutscene_hud_tween.kill()
	_cutscene_hud_tween = null
	# Bản cũ ẩn cả HUD / mờ cả Root — trả lại để phần nhiệm vụ còn hiện
	visible = true
	var root := get_node_or_null("Root") as CanvasItem
	if root:
		root.modulate.a = 1.0
	if hidden and prompt:
		prompt.visible = false
	if book_button and not hidden:
		book_button.visible = true
	var parts := _gameplay_hud_parts()
	if duration <= 0.0:
		for c in parts:
			c.modulate.a = _gameplay_alpha(c, hidden)
		if book_button and hidden:
			book_button.visible = false          # trong suốt vẫn bấm được → tắt hẳn
		return
	_cutscene_hud_tween = create_tween().set_parallel(true)
	for c in parts:
		_cutscene_hud_tween.tween_property(c, "modulate:a", _gameplay_alpha(c, hidden), duration)
	if hidden and book_button:
		_cutscene_hud_tween.chain().tween_callback(func():
			if book_button.modulate.a <= 0.01:
				book_button.visible = false)


## Mờ bảng nhiệm vụ và nút sổ lúc ngắm chiêu trên bản cảm ứng, nhường chỗ cho vòng hủy.
func set_top_blocks_dimmed(dimmed: bool, duration := 0.12) -> void:
	if not dimmed and (_cutscene_hud_hidden or _cutscene_running):
		return                               # cutscene vừa ẩn chúng, đừng bật lại
	var tw := create_tween().set_parallel(true)
	for c: Control in [tracker, book_button]:
		if c:
			tw.tween_property(c, "modulate:a", _gameplay_alpha(c, dimmed), duration)


## Gọi lại khi Player được tạo mới (chuyển khu, hồi sinh).
func bind_skills(caster: SkillCaster) -> void:
	skills.bind(caster)


func _fit() -> void:
	TWFUI.fit_control($Root, TWFUI.screen_size(self))

## Đang mở tiệm trang bị hoặc sạp cá: chặn Sổ, Bản đồ, dùng vật phẩm nhanh.
func is_shop_open() -> bool:
	return (shop_binder != null and shop_binder.is_shop_open()) \
		or (fish_stall_binder != null and fish_stall_binder.is_open()) \
		or (forge_binder != null and forge_binder.is_open())

# ---- Nhân vật ----
func set_hp(cur: float, max_value: float) -> void:
	player.set_hp(cur, max_value)
	vignette.visible = cur <= max_value * 0.3
func set_mana(cur: float, max_value: float) -> void: player.set_mana(cur, max_value)
func set_stamina(cur: float, max_value: float) -> void: player.set_stamina(cur, max_value)
func set_stamina_threshold(value: float) -> void: player.set_stamina_threshold(value)
func flash_stamina_denied() -> void: player.flash_stamina_denied()
func set_xp(current: int, needed: int) -> void: player.set_xp(current, needed)
func set_level(lv: int) -> void: player.set_level(lv)
func add_status(kind: String, seconds: float) -> void: player.add_status(kind, seconds)

# ---- Tiền ----
func set_gold(amount: int) -> void: player.set_gold(amount)

# ---- Thông báo ----
func toast(icon: Texture2D, text: String, sub_text := "", kind := "normal", lifetime := 3.5) -> void:
	toasts.push(icon, text, sub_text, kind, lifetime)


## Ẩn/hiện các thành phần HUD không cần thiết khi đang câu cá
## (giữ LowHPVignette, BossBar và ToastStack để báo cá đã câu ngay trong phiên).
func set_fishing_hud_hidden(hidden: bool, fade_time := 0.25) -> void:
	if _fishing_hud_hidden == hidden:
		return
	_fishing_hud_hidden = hidden
	if _hud_fade_tween:
		_hud_fade_tween.kill()
		_hud_fade_tween = null

	var targets: Array[Control] = []
	for c in [tracker, player, minimap, skills, consumable_slot, quick_items, book_button, prompt, whisper_box]:
		if c != null:
			targets.append(c)

	if targets.is_empty():
		if not hidden:
			_saved_hud_alphas.clear()
		return

	if hidden:
		_saved_hud_alphas.clear()
		for c in targets:
			_saved_hud_alphas[c] = c.modulate.a

	_hud_fade_tween = create_tween().set_parallel(true)
	for c in targets:
		var target_a: float = 0.0 if hidden else float(_saved_hud_alphas.get(c, 1.0))
		_hud_fade_tween.tween_property(c, "modulate:a", target_a, fade_time)

	if not hidden:
		_saved_hud_alphas.clear()


func show_area(sub_text: String, area_name: String, hold := -1.0) -> void:
	area_banner.show_banner(area_name, sub_text, "", hold)   # nhãn dưới minimap do DiscoveryZone quyết định
## kind: new | update | done | pre
func show_quest_banner(kind: String, title: String, sub_text := "", hold := -1.0) -> void:
	quest_banner.show_banner(title, sub_text, kind, hold)
func whisper(text: String, seconds := 3.0) -> void:
	whisper_label.text = "“%s”" % text
	whisper_box.visible = true
	whisper_box.modulate.a = 0.0 if _fishing_hud_hidden else 1.0
	if seconds <= 0.0: return
	var tw := create_tween()
	tw.tween_interval(seconds)
	tw.tween_property(whisper_box, "modulate:a", 0.0, 0.6)
	tw.tween_callback(whisper_box.hide)

# ---- Chiến đấu ----
## Số sát thương tại vị trí 3D (cần Camera3D). kind: thuong | khac_che | chi_mang | bi_tru | hoi_mau
func spawn_damage(world_pos: Vector3, amount: int, kind := "thuong") -> void:
	var cam := get_viewport().get_camera_3d()
	if cam: spawn_damage_screen(cam.unproject_position(world_pos), amount, kind)

## Số sát thương đã bay hết, chờ dùng lại: tạo mới mỗi số mất khoảng 2 ms trên điện thoại, chiêu lan đánh cả đàn là chục số một lúc.
var _idle_numbers: Array[TWFDamageNumber] = []

## screen_pos: pixel viewport (480×270) → đổi sang toạ độ thiết kế của WorldLayer.
func spawn_damage_screen(screen_pos: Vector2, amount: int, kind := "thuong", animate := true) -> void:
	var d: TWFDamageNumber = _idle_numbers.pop_back()
	if d == null:
		d = DMG.instantiate()
		world_layer.add_child(d)
		d.done.connect(func(n: TWFDamageNumber) -> void: _idle_numbers.append(n))
	else:
		d.show()
		d.modulate.a = 1.0
		d.move_to_front()
	d.animate = animate
	d.position = TWFUI.screen_to_local(world_layer, screen_pos)
	d.setup(amount, kind)
	
## Chữ phản ứng nổi tại vị trí 3D (BÙNG NỔ!, BÙNG CHÁY!…).
func spawn_reaction_text(world_pos: Vector3, text: String, color := Color("#FF8A3D"),
		font_size := 46) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(world_pos):
		return
	var r: TWFReactionText = REACTION.instantiate()
	world_layer.add_child(r)
	r.position = TWFUI.screen_to_local(world_layer, cam.unproject_position(world_pos))
	r.setup(text, color, font_size)

## Tạo thanh máu bám theo một quái 3D
func create_enemy_bar(target: Node3D) -> TWFEnemyHealthBar:
	var b: TWFEnemyHealthBar = ENEMY_BAR.instantiate()
	world_layer.add_child(b)
	b.target = target
	return b
