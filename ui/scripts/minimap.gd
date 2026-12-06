## Minimap tròn: ảnh bản đồ cuộn theo người chơi (người chơi luôn ở tâm), có dấu mục tiêu / NPC / điểm nghỉ / quái.
## Bản thiết kế mới bỏ nút +/−; vẫn giữ set_zoom() để code gọi (vd. con lăn chuột).
extends Control
class_name TWFMinimap

const ICONS := {
	"objective": preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Icon_Objective.png"),
	"quest_npc": preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Icon_QuestNPC.png"),
	"checkpoint": preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Icon_Checkpoint.png"),
	"enemy": preload("res://assets/ui/Man_01_HUD/02_Minimap/MM_Icon_Enemy.png"),
}
@export var map_texture: Texture2D: set = set_map_texture
## vùng thế giới (toạ độ X,Z theo mét) mà ảnh bản đồ phủ
@export var world_rect := Rect2(-64, -36, 128, 72)
@export var zoom := 1.0: set = set_zoom
@export var min_zoom := 0.5
@export var max_zoom := 3.0

@onready var _mask: Control = $Mask
@onready var _layer: Control = $Mask/MapLayer
@onready var _map: TextureRect = $Mask/MapLayer/Map
@onready var _markers_root: Control = $Mask/MapLayer/Markers
@onready var _area_label: Label = $AreaLabel/Label
@onready var _player_icon: Control = $Player

var _player := Vector2.ZERO
var _markers := {}

func _ready() -> void:
	if map_texture: set_map_texture(map_texture)
	_update()

func set_map_texture(t: Texture2D) -> void:
	map_texture = t
	if is_node_ready():
		_map.texture = t
		_map.visible = t != null
		if t: _map.size = t.get_size()
		_update()

func set_zoom(z: float) -> void:
	zoom = clamp(z, min_zoom, max_zoom)
	if is_node_ready(): _update()

func set_area_name(n: String) -> void:
	_area_label.text = n

## vị trí người chơi trên mặt đất (x, z)
func set_player_position(world_xz: Vector2) -> void:
	_player = world_xz
	_update()

## hướng mặt người chơi trên mặt đất (x, z). Icon gốc vẽ chỉ lên trên = Bắc (-Z).
func set_player_heading(forward_xz: Vector2) -> void:
	if forward_xz.length_squared() < 0.0001:
		return
	_player_icon.pivot_offset = _player_icon.size * 0.5      # xoay quanh tâm icon
	var target := atan2(forward_xz.x, -forward_xz.y)          # Bắc=0, Đông=90°, Nam=180°
	# xoay mượt thay vì giật 45° mỗi lần đổi hướng (hàm này được gọi mỗi frame)
	_player_icon.rotation = lerp_angle(_player_icon.rotation, target, 0.3)

## id: khoá tuỳ ý; kind: objective | quest_npc | checkpoint | enemy
func set_marker(id: String, kind: String, world_xz: Vector2) -> void:
	var m: TextureRect = _markers.get(id)
	if m == null:
		if not ICONS.has(kind):
			push_warning("TWFMinimap: không có loại dấu '%s'" % kind)
			return
		m = TextureRect.new()
		m.texture = ICONS[kind]
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_markers_root.add_child(m)
		_markers[id] = m
	m.set_meta("w", world_xz)
	_update()

func remove_marker(id: String) -> void:
	if _markers.has(id):
		_markers[id].queue_free()
		_markers.erase(id)

func _to_map(w: Vector2) -> Vector2:
	var t := map_texture.get_size() if map_texture else Vector2(256, 256)
	return (w - world_rect.position) / world_rect.size * t

func _update() -> void:
	if not is_node_ready(): return
	var c: Vector2 = _mask.size * 0.5
	_layer.scale = Vector2(zoom, zoom)
	_layer.position = c - _to_map(_player) * zoom
	for m in _markers.values():
		m.scale = Vector2.ONE / zoom
		m.position = _to_map(m.get_meta("w")) - m.texture.get_size() * 0.5 / zoom
