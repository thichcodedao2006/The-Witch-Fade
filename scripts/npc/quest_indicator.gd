class_name QuestIndicator
extends Label3D

## Dấu "!" (có nhiệm vụ mới) / "?" (trả nhiệm vụ) lơ lửng trên đầu NPC.
## Đọc NPCDialog.marker của hội thoại NPC sẽ nói tiếp theo.
## - Trên đầu NPC: MỘT màu riêng (marker_color), không theo màu quest, có quầng sáng nhấp nháy
##   phía sau và nhún lên xuống cho nổi bật.
## - Trên minimap / bản đồ: vẫn theo màu quest (chính = xanh lá, phụ = vàng, không ghi quest_id = trắng ngà).
## - Địa điểm cần làm (QuestTarget) trên minimap = dấu X đỏ.
## Vị trí: đặt cao hơn PromptPoint của NPC height_above_prompt mét, để không bị ô "E Nói chuyện" che.

const MAIN_COLOR := Color("#5BE36A")
const SIDE_COLOR := Color("#FFD34D")
const DEFAULT_COLOR := Color("#F2EEE4")
const TARGET_COLOR := Color("#FF3B30")

@export var new_quest_text := "!"
@export var turn_in_text := "?"
## Màu dấu "!" / "?" trên đầu NPC (riêng, không theo màu quest).
@export var marker_color := Color("#FF9A1F")
## Màu viền chữ.
@export var outline_color := Color("#2A1206")

@export_group("Vị trí")
## Đặt dấu cao hơn PromptPoint của NPC bao nhiêu mét. Tắt follow_prompt_point thì giữ vị trí trong scene.
@export var follow_prompt_point := true
@export var height_above_prompt := 0.6

@export_group("Nhún")
## Độ cao mỗi lần nhún (m) và số lần nhún mỗi giây.
@export var bob_height := 0.16
@export var bob_speed := 1.4

@export_group("Quầng sáng")
@export var halo_enabled := true
## Đường kính quầng sáng (m).
@export var halo_size := 1.0
## Độ đậm quầng (0–1) và nhịp nhấp nháy (lần / giây).
@export var halo_alpha := 0.75
@export var halo_pulse_speed := 1.2
@export_group("")
## Bao lâu kiểm tra lại cờ một lần (giây).
@export var refresh_interval := 0.25

var _npc: NPCCharacter
var _marker := NPCDialog.Marker.NONE
var _color := DEFAULT_COLOR
var _quest_id: StringName = &""
var _base_y := 0.0
var _timer := 0.0
var _halo: Sprite3D
const _HALO_TEX_SIZE := 128

## Màu dấu của một nhiệm vụ (dùng chung cho QuestTarget và minimap).
static func color_for_quest(quest_id: StringName) -> Color:
	if quest_id == &"":
		return DEFAULT_COLOR
	var q: QuestData = QuestDB.get_quest(quest_id)
	if q == null:
		return DEFAULT_COLOR
	return MAIN_COLOR if q.type == QuestData.Type.MAIN else SIDE_COLOR

## Nhiệm vụ khám phá thì không đưa lên bản đồ.
static func is_exploration(quest_id: StringName) -> bool:
	if quest_id == &"":
		return false
	var q: QuestData = QuestDB.get_quest(quest_id)
	return q != null and q.exploration

func _ready() -> void:
	_npc = get_parent() as NPCCharacter
	_base_y = position.y
	if follow_prompt_point and _npc:
		var pp := _npc.get_node_or_null("PromptPoint") as Node3D
		if pp:
			_base_y = pp.position.y + height_above_prompt
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	render_priority = 2
	outline_render_priority = 1
	outline_modulate = outline_color
	if halo_enabled:
		_halo = _make_halo()
		add_child(_halo)
	add_to_group(Constants.Groups.QUEST_TARGET)
	_refresh()

func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = refresh_interval
		_refresh()
	if visible:
		var t := Time.get_ticks_msec() / 1000.0
		# Nhún: nảy lên rồi rơi xuống (|sin|), chạm đáy nhanh như quả bóng.
		var hop := absf(sin(t * bob_speed * PI))
		position.y = _base_y + hop * bob_height
		if _halo:
			var pulse := 0.5 + 0.5 * sin(t * halo_pulse_speed * TAU)
			_halo.pixel_size = halo_size / _HALO_TEX_SIZE * (0.9 + 0.2 * pulse)
			_halo.modulate.a = halo_alpha * (0.6 + 0.4 * pulse)

func _refresh() -> void:
	var d: NPCDialog = null
	# Đang nói chuyện thì ẩn dấu
	if _npc and is_instance_valid(_npc) and _npc.talk_partner == null:
		d = _npc.pick_dialog()
	_marker = d.marker if d else NPCDialog.Marker.NONE
	_color = color_for_quest(d.quest_id) if d else DEFAULT_COLOR
	_quest_id = d.quest_id if d else &""
	match _marker:
		NPCDialog.Marker.NEW_QUEST:
			text = new_quest_text
		NPCDialog.Marker.TURN_IN:
			text = turn_in_text
	modulate = marker_color                 # trên đầu NPC: một màu riêng; _color chỉ dùng cho minimap
	visible = _marker != NPCDialog.Marker.NONE

## HudBinder đọc để vẽ lên minimap. {} = không vẽ.
## "!" → icon hình thoi (nhận nhiệm vụ mới); "?" → chấm tròn (nơi cần đến).
func get_minimap_marker() -> Dictionary:
	if not visible or is_exploration(_quest_id):
		return {}
	var kind := "new_quest" if _marker == NPCDialog.Marker.NEW_QUEST else "goal"
	return {"kind": kind, "pos": Vector2(global_position.x, global_position.z), "color": _color}

## Quầng sáng tròn mờ dần ra ngoài, nằm sau chữ, cùng màu dấu.
func _make_halo() -> Sprite3D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = _HALO_TEX_SIZE
	tex.height = _HALO_TEX_SIZE
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var h := Sprite3D.new()
	h.name = "Halo"
	h.texture = tex
	h.pixel_size = halo_size / _HALO_TEX_SIZE
	h.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	h.no_depth_test = true
	h.shaded = false
	h.double_sided = true
	h.render_priority = 0                    # sau chữ (2) và viền chữ (1)
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.modulate = Color(marker_color, halo_alpha)
	return h
