class_name DiscoveryZone
extends Area3D

## Vùng khám phá: người chơi bước vào LẦN ĐẦU thì
##   1. hiện băng rôn tên khu vực trên HUD,
##   2. tên khu vực được ghi lên minimap / bản đồ lớn tại vị trí vùng (trước đó không hiện).
## Mỗi lần đứng trong vùng, nhãn tên dưới minimap đổi sang tên vùng; ra khỏi vùng thì trả lại tên cũ.
## Trạng thái "đã khám phá" lưu trong WorldState (cờ "discovered.<id>") → lưu game tự giữ.
##
## Cách dùng: thêm scenes/area/discovery_zone.tscn vào level, thêm CollisionShape3D phủ khu vực,
## điền area_name và save_id.

## Tên khu vực, vd. "Vườn Hoa", "Rừng Mật Tây".
@export var area_name := ""
## Dòng phụ trên băng rôn lần đầu đến.
@export var sub_text := "Khu vực mới"
## Id lưu cố định (nên điền, vd. "moc_flower_garden"). Trống: dùng đường dẫn node — đổi tên / dời node sẽ mất trạng thái.
@export var save_id := ""

@export_group("Hiển thị")
## Ghi tên lên minimap / bản đồ lớn sau khi đã khám phá.
@export var show_on_map := true
## Vị trí nhãn tên trên bản đồ, lệch so với gốc của vùng (m). Mặc định = đúng gốc vùng.
@export var map_label_offset := Vector3.ZERO
## Đứng trong vùng thì nhãn tên dưới minimap đổi thành tên vùng.
@export var set_area_label := true
## Hiện băng rôn mỗi lần bước vào (mặc định chỉ lần đầu).
@export var banner_every_time := false

var _flag := ""

func _ready() -> void:
	_flag = "discovered." + (save_id if save_id != "" else String(get_path()).md5_text().left(12))
	add_to_group(Constants.Groups.DISCOVERY_ZONE)
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func is_discovered() -> bool:
	return WorldState.is_set(_flag)

## Toạ độ mặt đất (x, z) để ghi tên lên bản đồ.
func get_map_position() -> Vector2:
	var p := global_position + map_label_offset
	return Vector2(p.x, p.z)

func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group(Constants.Groups.PLAYER):
		return
	var first := not is_discovered()
	if first:
		WorldState.set_flag(_flag, true)
	EventBus.discovery_zone_entered.emit(self, first or banner_every_time)

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group(Constants.Groups.PLAYER):
		EventBus.discovery_zone_exited.emit(self)
