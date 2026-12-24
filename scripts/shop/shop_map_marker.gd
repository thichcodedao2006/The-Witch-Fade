class_name ShopMapMarker
extends Marker3D

## Dấu cửa hàng trên minimap / bản đồ lớn, đặt tại quầy.
## Khác dấu nhiệm vụ: luôn hiện khi đã biết khu vực, không dính ở mép minimap khi ở xa.

const MARKER_KIND := "shop"

## Chỉ hiện khi đủ các cờ này, vd. "discovered.moc_trade_hamlet" (đã tới Xóm Giao Thương).
@export var require_flags: Array[String] = []

func _ready() -> void:
	add_to_group(Constants.Groups.QUEST_TARGET)

## HudBinder đọc để vẽ lên minimap. {} = không vẽ.
func get_minimap_marker() -> Dictionary:
	for f in require_flags:
		if not WorldState.is_set(f):
			return {}
	return {"kind": MARKER_KIND, "pos": Vector2(global_position.x, global_position.z), "pinned": false}
