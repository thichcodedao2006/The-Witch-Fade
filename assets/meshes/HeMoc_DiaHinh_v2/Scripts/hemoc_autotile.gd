## Tự chọn khối địa hình Hệ Mộc cho GridMap (bộ 47 ô bo cong + vách đồi bo tròn).
## Dùng: HemocAutotile.paint_path(gridmap, cells, "CoDat", y)  /  paint_hill(gridmap, cells, y)
class_name HemocAutotile

const DIR := {"N": Vector2i(0, -1), "E": Vector2i(1, 0), "S": Vector2i(0, 1), "W": Vector2i(-1, 0)}
const SIDES := ["N", "E", "S", "W"]
const CORNERS := ["NW", "NE", "SE", "SW"]

## Tên khối lối đi cho ô c. pre = "CoDat" (cỏ–đất) hoặc "CoDa" (cỏ–đường đá cuội).
## path: Dictionary chứa các ô Vector2i là lối đi (đất và đá chung một tập để nối liền nhau).
static func path_tile_name(pre: String, c: Vector2i, path: Dictionary) -> String:
	var g := []
	for d in SIDES:
		if not path.has(c + DIR[d]): g.append(d)
	var lom := []
	for cn in CORNERS:
		if g.has(cn[0]) or g.has(cn[1]): continue
		if not path.has(c + DIR[cn[0]] + DIR[cn[1]]): lom.append(cn)
	var n := "San_%s_%s" % [pre, "".join(g) if g.size() > 0 else "O"]
	if lom.size() > 0: n += "_L" + "-".join(lom)
	return n

## Tô lối đi: cells = Array[Vector2i]; others = các ô lối đi khác (để nối liền, vd đường đá cạnh đường đất)
static func paint_path(gm: GridMap, cells: Array, pre: String, y := 0, others: Array = []) -> void:
	var path := {}
	for c in cells + others: path[c] = true
	for c in cells:
		gm.set_cell_item(Vector3i(c.x, y, c.y), gm.mesh_library.find_item_by_name(path_tile_name(pre, c, path)))

## Tô đồi cỏ nổi cao 1 ô (2 m) ở tầng y: vách thẳng, góc lồi bo tròn, góc lõm bo tròn.
## Đồi cần rộng tối thiểu 2 ô ở mọi chỗ. tier = "Tren" (vách có viền cỏ) | "Duoi" (tầng dưới khi xếp chồng)
static func paint_hill(gm: GridMap, cells: Array, y := 1, tier := "Tren", top := "San_Co_01") -> void:
	var lib := gm.mesh_library
	var hill := {}
	for c in cells: hill[c] = true
	for c in cells:
		var low := []
		for d in SIDES:
			if not hill.has(c + DIR[d]): low.append(d)
		var n := top
		if low.size() == 1: n = "Vach%s_Canh_%s" % [tier, low[0]]
		elif low.size() == 2: n = "Vach%s_GocLoi_%s%s" % [tier, "N" if low.has("N") else "S", "E" if low.has("E") else "W"]
		elif low.size() > 2: push_warning("HemocAutotile: đồi quá hẹp tại %s (cần rộng ≥ 2 ô)" % c)
		gm.set_cell_item(Vector3i(c.x, y, c.y), lib.find_item_by_name(n))
	# góc lõm: đặt ở ô thấp nằm giữa 2 cạnh đồi
	var seen := {}
	for c in cells:
		for d in SIDES:
			var q: Vector2i = c + DIR[d]
			if hill.has(q) or seen.has(q): continue
			seen[q] = true
			for cn in CORNERS:
				var a: Vector2i = q + DIR[cn[0]]; var b: Vector2i = q + DIR[cn[1]]
				if hill.has(a) and hill.has(b) and hill.has(a + DIR[cn[1]]):
					gm.set_cell_item(Vector3i(q.x, y, q.y), lib.find_item_by_name("Vach%s_GocLom_%s" % [tier, cn]))
