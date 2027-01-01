class_name QuestIndicator
extends Label3D

## Dấu "!" lơ lửng trên đầu NPC khi NPC có thoại mới muốn nói với người chơi
## (nhận nhiệm vụ, trả nhiệm vụ, báo cáo… đều chung một dấu "!").
## Đọc NPCDialog.marker của hội thoại NPC sẽ nói tiếp theo.
## - Trên đầu NPC: một màu (marker_color), quầng sáng nhấp nháy phía sau, nhún lên xuống.
## - Trên minimap / bản đồ: chỉ hiện dấu "!" (TWFMinimap, loại "quest") khi NPC có thoại
##   thuộc nhiệm vụ đang được theo dõi (vd. đi trả nhiệm vụ, đi báo cáo).
## Vị trí: đặt cao hơn PromptPoint của NPC height_above_prompt mét, để không bị ô "F Nói chuyện" che.

@export var marker_text := "!"
## Màu dấu "!" trên đầu NPC.
@export var marker_color := Color("#FF9A1F")
## Màu viền chữ.
@export var outline_color := Color("#2A1206")
## Phóng to cả dấu lẫn quầng sáng (1 = cỡ gốc trong scene).
@export var marker_scale := 1.35

@export_group("Vị trí")
## Đặt dấu cao hơn PromptPoint của NPC bao nhiêu mét. Tắt follow_prompt_point thì giữ vị trí trong scene.
@export var follow_prompt_point := true
@export var height_above_prompt := 0.75

@export_group("Nhún")
## Độ cao mỗi lần nhún (m) và số lần nhún mỗi giây.
@export var bob_height := 0.18
@export var bob_speed := 1.4

@export_group("Quầng sáng")
@export var halo_enabled := true
## Đường kính quầng sáng (m), trước khi nhân marker_scale.
@export var halo_size := 1.0
## Độ đậm quầng (0–1) và nhịp nhấp nháy (lần / giây).
@export var halo_alpha := 0.75
@export var halo_pulse_speed := 1.2
@export_group("")
## Bao lâu kiểm tra lại cờ một lần (giây).
@export var refresh_interval := 0.25

var _npc: NPCCharacter
var _marker := NPCDialog.Marker.NONE
## Nhiệm vụ đang theo dõi mà NPC này có thoại cho nó ("" = không vẽ lên bản đồ).
var _map_quest: StringName = &""
var _base_y := 0.0
var _timer := 0.0
var _halo: Sprite3D
const _HALO_TEX_SIZE := 128

func _ready() -> void:
	# NPC ở xa ngủ (DistanceSleep) thì dấu nhiệm vụ trên minimap vẫn phải cập nhật.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_npc = get_parent() as NPCCharacter
	_base_y = position.y
	if follow_prompt_point and _npc:
		var pp := _npc.get_node_or_null("PromptPoint") as Node3D
		if pp:
			_base_y = pp.position.y + height_above_prompt
	scale = Vector3.ONE * marker_scale
	text = marker_text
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
	var talking := not (_npc and is_instance_valid(_npc) and _npc.talk_partner == null)
	# Đang nói chuyện thì ẩn dấu
	if not talking:
		d = _npc.pick_dialog()
	_marker = d.marker if d else NPCDialog.Marker.NONE
	text = marker_text
	modulate = marker_color
	visible = _marker != NPCDialog.Marker.NONE
	_map_quest = &"" if talking else _find_tracked_quest()

## Có thoại (đang dùng được, có dấu) thuộc nhiệm vụ đang theo dõi không.
## Duyệt mọi thoại chứ không chỉ thoại ưu tiên nhất, để NPC vừa giao quest khác
## vừa nhận trả quest đang theo dõi vẫn có dấu trên bản đồ.
## NPC dính cả quest chính lẫn quest phụ đang theo dõi thì hiện dấu của quest chính.
func _find_tracked_quest() -> StringName:
	if _npc == null or _npc.data == null:
		return &""
	for type: QuestData.Type in [QuestData.Type.MAIN, QuestData.Type.SIDE]:
		var tracked: QuestData = QuestManager.get_tracked(type)
		if tracked == null:
			continue
		for dlg in _npc.data.dialogs:
			if dlg and dlg.marker != NPCDialog.Marker.NONE and dlg.quest_id == tracked.id \
					and dlg.is_available():
				return tracked.id
	return &""

## HudBinder đọc để vẽ lên minimap. {} = không vẽ.
func get_minimap_marker() -> Dictionary:
	if _map_quest == &"" or not (_npc and _npc.is_visible_in_tree()):
		return {}
	return QuestTarget.marker_at(_npc.global_position, QuestDB.get_quest(_map_quest).type, _npc.data.npc_id)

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
