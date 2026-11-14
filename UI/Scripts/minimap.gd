## Minimap tròn: ảnh bản đồ cuộn theo người chơi (người chơi luôn ở tâm), có dấu mục tiêu / NPC / điểm nghỉ / quái.
extends Control
class_name TWFMinimap

const ICONS := {
	"objective": preload("res://assets/ui/01_HUD/11_Minimap/HUD_Minimap_Icon_Objective.png"),
	"quest_npc": preload("res://assets/ui/01_HUD/11_Minimap/HUD_Minimap_Icon_QuestNPC.png"),
	"checkpoint": preload("res://assets/ui/01_HUD/11_Minimap/HUD_Minimap_Icon_Checkpoint.png"),
	"enemy": preload("res://assets/ui/01_HUD/11_Minimap/HUD_Minimap_Icon_Enemy.png"),
}
@export var map_texture: Texture2D: set = set_map_texture
## vùng thế giới (toạ độ X,Z theo mét) mà ảnh bản đồ phủ
@export var world_rect := Rect2(-64, -36, 128, 72)
@export var zoom := 1.0: set = set_zoom
@export var min_zoom := 0.5
@export var max_zoom := 3.0
var _player := Vector2.ZERO
var _markers := {}

func _ready() -> void:
	$ZoomIn.pressed.connect(func(): set_zoom(zoom * 1.25))
	$ZoomOut.pressed.connect(func(): set_zoom(zoom / 1.25))
	if map_texture: set_map_texture(map_texture)
	_update()

func set_map_texture(t: Texture2D) -> void:
	map_texture = t
	if is_node_ready() and t:
		var map: TextureRect = $Mask/MapLayer/Map
		map.texture = t
		map.size = t.get_size()
		_update()

func set_zoom(z: float) -> void:
	zoom = clamp(z, min_zoom, max_zoom)
	if is_node_ready(): _update()

func set_area_name(n: String) -> void:
	$AreaLabel/Label.text = n

## vị trí người chơi trên mặt đất (x, z)
func set_player_position(world_xz: Vector2) -> void:
	_player = world_xz
	_update()

## id: khoá tuỳ ý; kind: objective | quest_npc | checkpoint | enemy
func set_marker(id: String, kind: String, world_xz: Vector2) -> void:
	var m: TextureRect = _markers.get(id)
	if m == null:
		m = TextureRect.new()
		m.texture = ICONS[kind]
		$Mask/MapLayer/Markers.add_child(m)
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
	var layer: Control = $Mask/MapLayer
	var c: Vector2 = $Mask.size * 0.5
	layer.scale = Vector2(zoom, zoom)
	layer.position = c - _to_map(_player) * zoom
	for m in _markers.values():
		m.scale = Vector2.ONE / zoom
		m.position = _to_map(m.get_meta("w")) - m.texture.get_size() * 0.5 / zoom
