extends SceneTree
# Vẽ minimap của rừng Mộc Linh. Chạy: godot --headless --path . -s res://tools/wood_map/paint_moc_linh_minimap.gd
# Phần rừng cũ lấy nguyên từ tranh của Mộc Quốc (MM_Map_Wood_Painted), phần đất mới phía nam vẽ theo ô GridMap
# với cùng bảng màu. Chạy lại sau mỗi lần đổi đất bằng extend_moc_linh_south.py.
const FOREST := "res://levels/level1/moc_linh_forest.tscn"
const SOURCE := "res://assets/ui/Man_01_HUD/02_Minimap/MM_Map_Wood_Painted.png"
const OUT := "res://assets/ui/Man_01_HUD/02_Minimap/MM_Map_MocLinh_Painted.png"
const PX := 4                                       # điểm ảnh mỗi mét, bằng tranh gốc
const ORIGIN := Vector2(7, -3)                      # góc trên trái của cả hai tranh (x, z)
const SIZE_M := Vector2i(338, 176)
const FENCE_Z := 148.0

const SHORE := Color("7cc3d3")
const ROAD := Color("8a5f3e")
const SAND := Color("cdbb8f")
const OUTLINE := Color("41382a")
const TREE := Color("3f6130")
const ROCK := Color("8c8b84")
const MIST := Color("cfdad6")

const PATH_ITEM := 53
## Màu biển, đầm, cỏ thấp, cỏ trên gò: lấy trung bình từ các mảng trơn của tranh gốc (điểm ảnh).
const SEA_AT := Rect2i(20, 540, 80, 60)
const GRASS_AT := Rect2i(870, 250, 60, 30)
const POND_AT := Rect2i(780, 180, 40, 40)
const HIGH_AT := Rect2i(780, 70, 60, 30)

var _sea: Color
var _pond: Color
var _grass: Color
var _grass_high: Color
var _top := {}            # ô → [tầng, item]
var _noise := FastNoiseLite.new()
var _grain := FastNoiseLite.new()


func _initialize() -> void:
	_noise.frequency = 0.09
	_grain.frequency = 0.25
	var text := FileAccess.get_file_as_string(FOREST).replace("\r\n", "\n")
	for grid: String in ["World", "World_exp"]:
		for c in _cells(text, grid):
			var key := Vector2i(c[0].x, c[0].z)
			if not _top.has(key) or _top[key][0] < c[0].y:
				_top[key] = [c[0].y, c[1]]
	var art := Image.load_from_file(ProjectSettings.globalize_path(SOURCE))
	art.convert(Image.FORMAT_RGBA8)
	_sea = _average(art, SEA_AT)
	_pond = _average(art, POND_AT)
	_grass = _average(art, GRASS_AT)
	_grass_high = _average(art, HIGH_AT)
	var out := Image.create(SIZE_M.x * PX, SIZE_M.y * PX, false, Image.FORMAT_RGBA8)
	var land := _land_mask(out.get_size())
	var near := land.duplicate() as Image                                    # khoảng cách mềm tới bờ
	near.resize(out.get_width() / 12, out.get_height() / 12, Image.INTERPOLATE_TRILINEAR)
	near.resize(out.get_width(), out.get_height(), Image.INTERPOLATE_CUBIC)
	var keep := _keep_mask(art, out.get_size())
	for y in out.get_height():
		for x in out.get_width():
			var k := keep.get_pixel(x, y).r
			var c := art.get_pixel(x, y) if k > 0.0 else Color.BLACK
			if k < 1.0:
				c = _paint(x, y, land, near).lerp(c, k)
			var p := _world(x, y)                                # đất Mộc Quốc bên kia sông cũng chìm trong sương
			c = c.lerp(MIST, smoothstep(299.0, 313.0, p.x) * smoothstep(40.0, 62.0, p.y) * 0.93)
			c.a = 1.0
			out.set_pixel(x, y, c)
	for c in _cells(text, "Objects"):
		_stamp(out, keep, c[0], c[1] >= 16 and c[1] <= 18, 2.1)
	for c in _cells(text, "MapObjects"):
		if c[1] < 21:
			_stamp(out, keep, c[0], false, 2.9)
	_fence(out)
	print("Đã vẽ ", OUT, " ", out.get_size(), " lỗi=", out.save_png(ProjectSettings.globalize_path(OUT)))
	quit()


func _average(art: Image, area: Rect2i) -> Color:
	var sum := Color(0, 0, 0, 0)
	for y in area.size.y:
		for x in area.size.x:
			sum += art.get_pixel(area.position.x + x, area.position.y + y)
	return sum / float(area.get_area())


## [ô, item] của một GridMap, đọc thẳng từ chữ trong scene để không phải nạp cả màn chơi.
func _cells(text: String, grid: String) -> Array:
	var out := []
	var head := text.find('[node name="%s" type="GridMap"' % grid)
	var from := text.find("PackedInt32Array(", head) + 17
	var v := text.substr(from, text.find(")", from) - from).split(",")
	for i in range(0, v.size() - 2, 3):
		var a := v[i].to_int()
		var pos := Vector3i(_s16(a), _s16(a >> 16), _s16(v[i + 1].to_int()))
		out.append([pos, v[i + 2].to_int() & 0xFFFF])
	return out


func _s16(n: int) -> int:
	n &= 0xFFFF
	return n - 0x10000 if n > 0x7FFF else n


func _world(x: float, y: float) -> Vector2:
	return Vector2(x, y) / PX + ORIGIN


func _cell(p: Vector2) -> Array:
	return _top.get(Vector2i(floori(p.x / 2.0), floori(p.y / 2.0)), [-99, -1])


## Lệch nhẹ theo noise để mép ô vuông thành nét vẽ tay.
func _wobble(p: Vector2) -> Vector2:
	return p + Vector2(_noise.get_noise_2d(p.x * 1.6, p.y * 1.6), _noise.get_noise_2d(p.y * 1.6 + 90.0, p.x * 1.6)) * 2.6


func _land_mask(size: Vector2i) -> Image:
	var m := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			m.set_pixel(x, y, Color.WHITE if _cell(_wobble(_world(x, y)))[0] >= 0 else Color.BLACK)
	return m


## 1 = giữ tranh gốc. Tranh gốc đúng ở trong ranh giới rừng cũ và mặt biển phía bắc; đổi dần sang phần vẽ mới.
func _keep_mask(art: Image, size: Vector2i) -> Image:
	var small := Image.create(SIZE_M.x, SIZE_M.y, false, Image.FORMAT_RGBA8)
	for z in SIZE_M.y:
		for x in SIZE_M.x:
			var p := Vector2(x, z) + ORIGIN
			var inside := Geometry2D.is_point_in_polygon(p, MocLinhRegion.POLYGON) and _from_cut(p) > 13.0
			var c := art.get_pixel(mini(x * PX, art.get_width() - 1), mini(z * PX, art.get_height() - 1))
			var sea: bool = c.b > c.r + 0.12 and _cell(p)[0] < 0 and p.y < 60.0
			var falls := p.x > 276.0 and p.y < 82.0          # núi thác và con sông ở mép đông
			small.set_pixel(x, z, Color.WHITE if inside or sea or falls else Color.BLACK)
	small.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	return small


## Cách ranh giới cũ với Mộc Quốc bao xa. Hàng cây ranh giới cũ nằm trong dải này và đã bị thay bằng đất mới.
func _from_cut(p: Vector2) -> float:
	var best := INF
	var poly := MocLinhRegion.POLYGON
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		if minf(a.y, b.y) > 80.0 and minf(a.x, b.x) > 90.0:
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best


func _paint(x: int, y: int, land: Image, near: Image) -> Color:
	var p := _world(x, y)
	var w := _wobble(p)
	var cell := _cell(w)
	var shade := _noise.get_noise_2d(p.x, p.y) * 0.10 + _grain.get_noise_2d(p.x * 6.0 + p.y * 2.0, p.y * 6.0 - p.x * 2.0) * 0.05
	var c: Color
	if land.get_pixel(x, y).r < 0.5:
		var shore := clampf(near.get_pixel(x, y).r * 2.2, 0.0, 1.0)
		var inner: bool = cell[0] != -99 and p.x > 230.0 and p.x < 266.0 and p.y > 98.0
		c = (_pond if inner else _sea).lerp(SHORE, shore * (0.55 if inner else 0.9))
	else:
		var item: int = cell[1]
		if item == PATH_ITEM or item >= 4 and item <= 8:
			c = ROAD
		elif item >= 32 and item <= 40:
			c = SAND
		else:
			c = _grass_high if cell[0] > 0 else _grass
		var edge := 0.0
		for d: Vector2i in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
			var q := Vector2i(clampi(x + d.x, 0, land.get_width() - 1), clampi(y + d.y, 0, land.get_height() - 1))
			if land.get_pixelv(q).r < 0.5:
				edge = 1.0
			elif _cell(_wobble(_world(q.x, q.y)))[0] < cell[0]:
				edge = maxf(edge, 0.6)
		c = c.lerp(OUTLINE, edge * 0.75)
	c = c.lightened(shade) if shade > 0.0 else c.darkened(-shade)
	# Bên kia hàng rào là Mộc Quốc: màn sương che gần hết.
	return c.lerp(MIST, smoothstep(FENCE_Z - 1.0, FENCE_Z + 7.0, p.y + _noise.get_noise_2d(p.x, p.y) * 5.0) * 0.93)


func _stamp(out: Image, keep: Image, cell: Vector3i, rock: bool, radius_m: float) -> void:
	var at := (Vector2(cell.x * 2 + 1, cell.z * 2 + 1) - ORIGIN) * PX
	if not Rect2(Vector2.ZERO, out.get_size()).grow(-16).has_point(at) or keep.get_pixelv(Vector2i(at)).r > 0.5 or cell.z * 2 > FENCE_Z:
		return
	var r := radius_m * PX * (0.75 if rock else 1.0)
	var base := ROCK if rock else TREE
	for dy in range(-ceili(r) - 3, ceili(r) + 5):
		for dx in range(-ceili(r) - 3, ceili(r) + 5):
			var q := Vector2i(at) + Vector2i(dx, dy)
			var d := Vector2(dx, dy)
			var rr := r * (1.0 + 0.16 * _noise.get_noise_2d(at.x + d.angle() * 20.0, at.y))
			if d.length() < rr:
				var lit := clampf(0.5 - (d.x + d.y) / (r * 3.0), 0.0, 1.0)
				var c := base.darkened(0.25).lerp(base.lightened(0.2), lit)
				out.set_pixelv(q, c.lerp(OUTLINE, smoothstep(rr - 2.0, rr, d.length()) * 0.7))
			elif (d - Vector2(3, 3)).length() < rr:
				out.set_pixelv(q, out.get_pixelv(q).darkened(0.3))


func _fence(out: Image) -> void:
	var y := roundi((FENCE_Z - ORIGIN.y) * PX)
	for x in range(roundi((84.0 - ORIGIN.x) * PX), roundi((290.0 - ORIGIN.x) * PX)):
		var wx := x / float(PX) + ORIGIN.x
		if absf(wx - 158.1) < 4.0 or _cell(Vector2(wx, FENCE_Z - 1.0))[0] < 0:
			continue
		for d in range(-2, 3):
			out.set_pixel(x, y + d, ROAD.darkened(0.45 if absi(d) == 2 or x % 18 < 3 else 0.1))
