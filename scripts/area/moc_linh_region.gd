## Ranh giới Rừng Mộc Linh (vùng đất xanh), tách khỏi wood.tscn thành scene riêng. Hai scene dùng chung hệ tọa độ
## thế giới nên một điểm bất kỳ chỉ thuộc một trong hai.
## NGUỒN DUY NHẤT của đường ranh: tools/wood_map/split_moc_linh_forest.py và việc đổi save cũ đều đọc POLYGON.
class_name MocLinhRegion
extends RefCounted

const SCENE := "res://levels/level1/moc_linh_forest.tscn"
## Map chứa cả vùng rừng trước khi tách: save cũ ghi điểm hồi sinh trong rừng bằng đường dẫn này.
const MAIN_SCENE := "res://levels/level1/wood.tscn"

## Đa giác (x, z) theo mét. Đoạn giữa chạy dọc hàng rào ForestFence.
## Đây là ranh giới lúc tách map, dùng để đổi save cũ: KHÔNG sửa theo đất mới. Rừng nay kéo dài hơn về phía nam,
## mép đi lại hiện tại nằm ở FOREST_WALLS trong tools/wood_map/extend_moc_linh_south.py.
const POLYGON: PackedVector2Array = [
	Vector2(-20, -20), Vector2(298, -20), Vector2(298, 84), Vector2(222, 84), Vector2(214.4, 94.3),
	Vector2(162.5, 94), Vector2(153.7, 96), Vector2(145, 101.3), Vector2(137.1, 108.5), Vector2(131.5, 117),
	Vector2(125.7, 125.7), Vector2(115.1, 127.7), Vector2(97.7, 138.1), Vector2(97.7, 150), Vector2(-20, 150),
]


static func contains(pos: Vector3) -> bool:
	return Geometry2D.is_point_in_polygon(Vector2(pos.x, pos.z), POLYGON)


## Khu thật sự chứa điểm hồi sinh. Save tạo trước khi tách map ghi area = wood.tscn cho cả điểm trong rừng.
static func resolve_area(area: String, pos: Variant) -> String:
	return SCENE if area == MAIN_SCENE and pos is Vector3 and contains(pos) else area
