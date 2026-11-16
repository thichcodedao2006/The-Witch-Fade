@tool
## HUD chính – gom toàn bộ API để gameplay gọi.
extends CanvasLayer
class_name TWFHud

const DMG := preload("res://ui/scenes/hud/Damage_Number.tscn")
const ENEMY_BAR := preload("res://ui/scenes/hud/Enemy_Health_Bar.tscn")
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
## Khi chạy game: khung Root phủ kín cửa sổ và thu phóng đồng đều sao cho vùng thiết kế
## luôn tối thiểu 1080×920 → tỉ lệ giữa các thành phần giữ nguyên, không bị ép chồng nhau.
## (Trong editor giữ cố định 1080×920.)
@export var fit_viewport := true

var _dash: DashComponent

func _ready() -> void:
	if not Engine.is_editor_hint():
		_bind_player.call_deferred()
	if not fit_viewport: return
	_fit()
	if not Engine.is_editor_hint():
		get_viewport().size_changed.connect(_fit)
		
## Tự tìm Player rồi nối thanh Thể lực và thanh kỹ năng.
func _bind_player() -> void:
	await get_tree().process_frame
	var p := get_tree().get_first_node_in_group(Constants.Groups.PLAYER) as PlayerCharacter
	if p == null:
		return
	if p.dash:
		bind_dash(p.dash)
	if p.skill_caster:
		bind_skills(p.skill_caster)
		
## Gọi lại khi Player được tạo mới (chuyển khu, hồi sinh).
func bind_skills(caster: SkillCaster) -> void:
	skills.bind(caster)

## Gọi lại khi Player được tạo mới (chuyển khu, hồi sinh).
func bind_dash(dash: DashComponent) -> void:
	if is_instance_valid(_dash):
		_dash.stamina_changed.disconnect(_on_stamina_changed)
		_dash.dash_denied.disconnect(player.flash_stamina_denied)
	_dash = dash
	dash.stamina_changed.connect(_on_stamina_changed)
	dash.dash_denied.connect(player.flash_stamina_denied)
	set_stamina(dash.stamina, dash.max_stamina, dash.stamina_cost)

func _on_stamina_changed(cur: float, max_value: float) -> void:
	set_stamina(cur, max_value, _dash.stamina_cost if _dash else 0.0)

## Thu phóng đồng đều để toàn bộ HUD nằm gọn trong khung hiển thị (cả trong editor)
func _fit() -> void:
	TWFUI.fit_control($Root, TWFUI.screen_size(self))

# ---- Nhân vật ----
func set_hp(cur: float, max_value: float) -> void:
	player.set_hp(cur, max_value)
	vignette.visible = cur <= max_value * 0.3
func set_mana(cur: float, max_value: float) -> void: player.set_mana(cur, max_value)
func set_stamina(cur: float, max_value: float, dash_cost := 0.0) -> void: player.set_stamina(cur, max_value, dash_cost)
func set_xp(percent: float) -> void: player.set_xp(percent)
func set_level(lv: int) -> void: player.set_level(lv)
func add_status(kind: String, seconds: float) -> void: player.add_status(kind, seconds)

## ---- Giao kèo / tiền ----
#func set_pact(cur: int, required: int) -> void: pact_gold.set_pact(cur, required)
#func set_gold(amount: int) -> void: pact_gold.set_gold(amount)

# ---- Thông báo ----
func toast(icon: Texture2D, text: String, sub_text := "", kind := "normal", lifetime := 3.5) -> void:
	toasts.push(icon, text, sub_text, kind, lifetime)
func show_area(sub_text: String, area_name: String, hold := -1.0) -> void:
	area_banner.show_banner(area_name, sub_text, "", hold)
	minimap.set_area_name(area_name)
## kind: new | update | done | pre
func show_quest_banner(kind: String, title: String, sub_text := "", hold := -1.0) -> void:
	quest_banner.show_banner(title, sub_text, kind, hold)
func whisper(text: String, seconds := 3.0) -> void:
	whisper_label.text = "“%s”" % text
	whisper_box.visible = true
	whisper_box.modulate.a = 1.0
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
func spawn_damage_screen(screen_pos: Vector2, amount: int, kind := "thuong", animate := true) -> void:
	var d: TWFDamageNumber = DMG.instantiate()
	d.animate = animate
	world_layer.add_child(d)
	d.position = screen_pos
	d.setup(amount, kind)
## Tạo thanh máu bám theo một quái 3D
func create_enemy_bar(target: Node3D) -> TWFEnemyHealthBar:
	var b: TWFEnemyHealthBar = ENEMY_BAR.instantiate()
	world_layer.add_child(b)
	b.target = target
	return b
