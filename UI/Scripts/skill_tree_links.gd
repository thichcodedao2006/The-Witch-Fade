## Vẽ đường nối dạng sơ đồ cây (gấp khúc vuông góc) giữa các TWFSkillNode cùng cha.
## Đồng: đã học · vàng nét đứt: có thể mở · xám nét đứt: khoá.
extends Control
class_name TWFSkillTreeLinks

const C_OWNED := Color("#9a6a2e")
const C_OWNED_EDGE := Color("#1a100a")
const C_AVAIL := Color("#c49a4c")
const C_LOCKED := Color(0.48, 0.42, 0.35, 0.8)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var nodes := {}
	for c in get_parent().get_children():
		if c is TWFSkillNode:
			nodes[c.node_id()] = c
	for n in nodes.values():
		for pid in n.requires:
			if nodes.has(pid):
				_link(nodes[pid], n)

func _link(a: TWFSkillNode, b: TWFSkillNode) -> void:
	var pa := a.position + Vector2(a.size.x * 0.5, a.size.y * a.scale.y)
	var pb := b.position + Vector2(b.size.x * 0.5, 0)
	var bus := pb.y - 10.0
	var pts := PackedVector2Array([pa, Vector2(pa.x, bus), Vector2(pb.x, bus), pb - Vector2(0, 3)])
	var col := C_LOCKED
	if a.state == TWFSkillNode.State.OWNED and b.state == TWFSkillNode.State.OWNED:
		draw_polyline(pts, C_OWNED_EDGE, 8.0)
		draw_polyline(pts, C_OWNED, 4.5)
		col = C_OWNED
	else:
		col = C_AVAIL if b.state == TWFSkillNode.State.AVAILABLE else C_LOCKED
		for i in pts.size() - 1:
			draw_dashed_line(pts[i], pts[i + 1], col, 3.0 if col == C_AVAIL else 2.4, 9.0 if col == C_AVAIL else 5.0)
	draw_colored_polygon(PackedVector2Array([pb + Vector2(-6, -8), pb + Vector2(6, -8), pb]), col)
