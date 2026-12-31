extends SceneTree
## Chọn những thẻ lá thật sự nhìn thấy của các cây lá dày, ghi vào scripts/utils/mobile_leaves.gd (khối KEEP).
## Chạy: godot --headless --path . -s res://tools/mesh_bake/pick_visible_leaves.gd
## Chạy lại mỗi khi thay model cây trong các thư viện dưới đây (scripts/tests/mobile_leaves_check.gd báo nếu quên).
##
## Vì sao: một cây có 400–1.350 thẻ lá chồng 20–30 lớp. Lá cắt hình nên GPU điện thoại phải tô mọi lớp, kể cả lớp bị che:
## trên Samsung A51 lá chiếm hơn nửa thời gian vẽ khu rừng, còn thân và bóng của cây chỉ khoảng 5%.
## Cách làm: chiếu cây theo các hướng camera game nhìn thấy nó (cúi 45°), rồi lần lượt giữ thẻ lá che được nhiều chỗ còn hở nhất, ưu tiên
## thẻ nằm ngoài cùng, tới khi tán kín như cũ.

const LIBRARIES := ["res://assets/meshes/map_object_library.meshlib", "res://assets/meshes/object_library.meshlib"]
const OUTPUT := "res://scripts/utils/mobile_leaves.gd"
## Camera game không xoay, cây trong GridMap chỉ xoay từng 90°; ở mép màn hình hướng nhìn lệch chừng 12°.
const YAWS: Array[float] = [0.0, 12.0, 78.0, 90.0, 102.0, 168.0, 180.0, 192.0, 258.0, 270.0, 282.0, 348.0]
const PITCH := 45.0
const SIZE := 160             # điểm ảnh mỗi cạnh của khung chiếu
const COVER := 0.94           # phần tán cũ phải còn được che, tính trên mọi hướng (0,985 phải giữ gấp đôi số lá)
const DENSE_LAYERS := 3.0     # dưới ngần này lớp lá thì bỏ bớt không đáng
const OUTER_WEIGHT := 0.35    # điểm cộng cho mỗi điểm ảnh mà thẻ lá đang nằm ngoài cùng


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var trees := {}
	for path: String in LIBRARIES:
		var library: MeshLibrary = load(path)
		for id in library.get_item_list():
			var mesh := library.get_item_mesh(id) as ArrayMesh
			var model := model_of(library.get_item_name(id))
			if mesh != null and is_dense(mesh) and not trees.has(model):
				var last := mesh.get_surface_count() - 1
				var material := mesh.surface_get_material(last)
				trees[model] = {"arrays": mesh.surface_get_arrays(last), "image": leaf_image(material),
					"cut": material.get_shader_parameter("alpha_scissor"), "box": mesh.get_aabb()}
	var models := trees.keys()
	models.sort()
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void: _pick(trees[models[i]]), models.size())
	WorkerThreadPool.wait_for_group_task_completion(job)
	var lines := PackedStringArray()
	for model: String in models:
		var t: Dictionary = trees[model]
		print("%s: giữ %d / %d thẻ lá, kín %.1f%%" % [model, t.kept, t.cards, t.cover * 100.0])
		lines.append('\t"%s": [%d, "%s"],' % [model, t.cards, Marshalls.raw_to_base64(t.bits)])
	var text := FileAccess.get_file_as_string(OUTPUT)
	var block := RegEx.create_from_string("(?s)const KEEP := \\{\\n.*?\\n?\\}")
	if block.search(text) == null:
		printerr("Không thấy khối KEEP trong ", OUTPUT)
		quit(1)
		return
	var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
	file.store_string(block.sub(text, "const KEEP := {\n" + "\n".join(lines) + "\n}"))
	file.close()
	quit(0)


## Tên model của một món trong thư viện: "CommonTree_1_green_210" → "CommonTree_1".
static func model_of(item: String) -> String:
	var parts := item.split("_")
	return item if parts.size() < 2 else parts[0] + "_" + parts[1]


## Cây có mặt vẽ cuối là các thẻ lá cắt hình, chồng nhiều lớp.
static func is_dense(mesh: ArrayMesh) -> bool:
	var last := mesh.get_surface_count() - 1
	var material := mesh.surface_get_material(last) as ShaderMaterial
	if last < 1 or material == null or not material.get_shader_parameter("alpha_scissor"):
		return false
	var arrays := mesh.surface_get_arrays(last)
	if arrays[Mesh.ARRAY_INDEX] == null:
		return false
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if ix.size() % 6 != 0 or ix.size() / 6 * 4 != v.size():
		return false                          # không phải thẻ 4 đỉnh
	var area := 0.0
	for k in range(0, ix.size(), 3):
		area += (v[ix[k + 1]] - v[ix[k]]).cross(v[ix[k + 2]] - v[ix[k]]).length() / 2.0
	var box := mesh.get_aabb().size
	return area / 2.0 / (box.x * box.y) > DENSE_LAYERS


static func leaf_image(material: ShaderMaterial) -> Image:
	var image := (material.get_shader_parameter("albedo_texture") as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image


## Hướng nhìn: quay yaw độ quanh trục đứng, cúi pitch độ.
static func view(yaw: float, pitch: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(-pitch))


## 1 ở mỗi điểm ảnh có lá che, 0 ở chỗ hở. half = nửa bề rộng khung chiếu (m).
static func silhouette(arrays: Array, image: Image, cut: float, look: Basis, size: int, center: Vector3, half: float) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(size * size)
	for card: Array in cards(arrays, image, cut, look, size, center, half):
		for p: int in card[0]:
			out[p] = 1
	return out


## Mỗi thẻ lá: [các điểm ảnh nó che, độ gần camera ở từng điểm đó]
static func cards(arrays: Array, image: Image, cut: float, look: Basis, size: int, center: Vector3, half: float) -> Array:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var texels := image.get_data()
	var w := image.get_width()
	var h := image.get_height()
	var limit := int(cut * 255.0)
	var to_view := look.inverse()
	var scale := size / (2.0 * half)
	var out := []
	for first in range(0, ix.size(), 6):
		var pixels := PackedInt32Array()
		var nearness := PackedFloat32Array()
		for t in [first, first + 3]:
			var a := to_view * (v[ix[t]] - center)
			var b := to_view * (v[ix[t + 1]] - center)
			var c := to_view * (v[ix[t + 2]] - center)
			var pa := Vector2(a.x + half, half - a.y) * scale
			var pb := Vector2(b.x + half, half - b.y) * scale
			var pc := Vector2(c.x + half, half - c.y) * scale
			var twice := (pb - pa).cross(pc - pa)
			if absf(twice) < 0.0001:
				continue
			var low := pa.min(pb).min(pc).floor().max(Vector2.ZERO)
			var high := pa.max(pb).max(pc).ceil().min(Vector2(size, size))
			for y in range(int(low.y), int(high.y)):
				for x in range(int(low.x), int(high.x)):
					var p := Vector2(x + 0.5, y + 0.5)
					var kb := (p - pa).cross(pc - pa) / twice
					var kc := (pb - pa).cross(p - pa) / twice
					if kb < 0.0 or kc < 0.0 or kb + kc > 1.0:
						continue
					var at := uv[ix[t]] * (1.0 - kb - kc) + uv[ix[t + 1]] * kb + uv[ix[t + 2]] * kc
					if texels[(posmod(int(at.y * h), h) * w + posmod(int(at.x * w), w)) * 4 + 3] <= limit:
						continue
					pixels.append(y * size + x)
					nearness.append(a.z * (1.0 - kb - kc) + b.z * kb + c.z * kc)
		out.append([pixels, nearness])
	return out


static func _pick(tree: Dictionary) -> void:
	var box: AABB = tree.box
	var count: int = tree.arrays[Mesh.ARRAY_INDEX].size() / 6
	var area := SIZE * SIZE
	var covers := []                    # thẻ → mọi điểm ảnh nó che, trên mọi hướng
	covers.resize(count)
	var outer := PackedInt32Array()     # thẻ → số điểm ảnh nó nằm ngoài cùng
	outer.resize(count)
	for i in count:
		covers[i] = PackedInt32Array()
	var filled := PackedByteArray()
	filled.resize(area * YAWS.size())
	for d in YAWS.size():
		var front := PackedInt32Array()
		front.resize(area)
		front.fill(-1)
		var depth := PackedFloat32Array()
		depth.resize(area)
		var all := cards(tree.arrays, tree.image, tree.cut, view(YAWS[d], PITCH), SIZE, box.get_center(), box.size.length() / 2.0)
		for i in count:
			var pixels: PackedInt32Array = all[i][0]
			for k in pixels.size():
				var p := pixels[k]
				covers[i].append(d * area + p)
				filled[d * area + p] = 1
				if front[p] < 0 or all[i][1][k] > depth[p]:
					front[p] = i
					depth[p] = all[i][1][k]
		for i in front:
			if i >= 0:
				outer[i] += 1
	var total := filled.count(1)
	var bits := PackedByteArray()
	bits.resize((count + 7) / 8)
	# Tham lam có trì hoãn: lợi của một thẻ chỉ giảm dần, nên chỉ tính lại thẻ đang đứng đầu.
	# 64 bit: cùng một điểm số mà cất bằng 32 bit thì lớn hơn chính nó một chút, hai thẻ bằng điểm nhường nhau mãi không dừng.
	var gain := PackedFloat64Array()
	gain.resize(count)
	for i in count:
		gain[i] = covers[i].size() + OUTER_WEIGHT * outer[i]
	var order := Array(range(count))
	order.sort_custom(func(x: int, y: int) -> bool: return gain[x] > gain[y])
	var closed := 0
	var kept := 0
	while closed < total * COVER and not order.is_empty():
		var i: int = order.pop_front()
		var now := OUTER_WEIGHT * outer[i]
		for p: int in covers[i]:
			now += filled[p]                 # 1 = còn hở, 0 = đã có thẻ khác che
		gain[i] = now
		if not order.is_empty() and now < gain[order[0]]:
			order.insert(order.bsearch_custom(i, func(x: int, y: int) -> bool: return gain[x] > gain[y]), i)
			continue
		for p: int in covers[i]:
			closed += filled[p]
			filled[p] = 0
		bits[i / 8] |= 1 << (i % 8)
		kept += 1
	tree.cards = count
	tree.kept = kept
	tree.cover = float(closed) / total
	tree.bits = bits
