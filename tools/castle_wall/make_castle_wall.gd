extends SceneTree
## Dựng một đoạn tường thành đơn giản, kín mọi phía, cho lâu đài Mộc Thành.
## Thay cho mảnh góc TWF_Castle_Corner_2 của bộ kit, vốn có một cánh tường bị lật mặt (nhìn đâu cũng xuyên).
## Chạy: godot --headless --path . -s res://tools/castle_wall/make_castle_wall.gd -- <chiều dài m> <file .res>
##
## Trục dài là Z (như mảnh tường của bộ kit), tâm ở gốc, mặt đất ở y = 0.
## Mỗi phần là một hộp đủ 6 mặt, không hộp nào chồng lên hộp nào, nên tường kín và không có mặt trùng nhấp nháy.
## Mặt cắt: chân tường sẫm, thân đá, trụ đỡ hai mặt, gờ trên (mặt trên là lối đi), lỗ châu mai hai bên.
## Màu lấy từ các ô của bảng màu chung TWF_CastlePalette; vật liệu chép từ tháp Tower_2,
## để công cụ gộp (tools/mesh_bake) gộp tường và tháp thành một lệnh vẽ.
## Kiểm tra: scripts/tests/castle_wall_check.gd

const BAKE := preload("res://tools/mesh_bake/bake_static_meshes.gd")
const TOWER := "res://assets/meshes/village/TheWitchFade_LauDai_NhaCua/01_CastleKit_DoiMau/GLB/TWF_Castle_Tower_2.glb"

## Độ cao (m): chân tường lún xuống đất, đỉnh chân, đỉnh thân, lối đi, đỉnh lỗ châu mai.
const GROUND := -0.15
const PLINTH_TOP := 0.9
const BODY_TOP := 6.6
const WALK := 7.0
const TOP := 8.2
## Nửa bề dày (m): thân, mép ngoài (chân, gờ, trụ, lỗ châu mai), mép trong của lỗ châu mai.
const BODY_HALF := 1.45
const OUTER_HALF := 1.6
const MERLON_IN := 1.2
## Lỗ châu mai rộng 1,1 m, khoảng 2,1 m một cái; cứ 3 lỗ châu mai một trụ đỡ rộng 0,8 m.
const MERLON_W := 1.1
const MERLON_PERIOD := 2.1
const BUTTRESS_W := 0.8
const MERLONS_PER_BUTTRESS := 3
## Ô màu trong bảng màu 64×64 của bộ kit.
const STONE := Vector2(0.375, 0.375)  # thân, #5a5853
const TRIM := Vector2(0.125, 0.125)  # gờ, trụ, lỗ châu mai, #8a857b
const WALKWAY := Vector2(0.875, 0.125)  # lối đi, #9e978a
const BASE := Vector2(0.125, 0.375)  # chân tường, #45474b


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[0].is_valid_float() or float(args[0]) <= 0.0 or not args[1].ends_with(".res"):
		printerr("Cần 2 tham số: <chiều dài m> <file .res>")
		quit(2)
		return
	var length := float(args[0])
	var mesh := build(length)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args[1].get_base_dir()))
	# Giữ UID cũ khi dựng lại, để scene lâu đài đang trỏ tới file này không gãy tham chiếu.
	var uid := BAKE._file_uid(args[1])
	if uid == ResourceUID.INVALID_ID:
		uid = ResourceUID.create_id()
	var err := ResourceSaver.save(mesh, args[1])
	if err == OK:
		err = ResourceSaver.set_uid(args[1], uid)
	print("Đã dựng tường dài %.2f m: %d tam giác → %s (%s, %s)" % [length, mesh.surface_get_array_index_len(0) / 3, args[1],
		ResourceUID.id_to_text(uid), error_string(err)])
	quit(0 if err == OK else 1)


## Các hộp của đoạn tường dài `length`: mỗi phần tử [AABB, ô màu mặt bên, ô màu mặt trên].
static func boxes(length: float) -> Array:
	var h := length / 2.0
	var out := [
		[AABB(Vector3(-OUTER_HALF, GROUND, -h), Vector3(2.0 * OUTER_HALF, PLINTH_TOP - GROUND, length)), BASE, BASE],
		[AABB(Vector3(-BODY_HALF, PLINTH_TOP, -h), Vector3(2.0 * BODY_HALF, BODY_TOP - PLINTH_TOP, length)), STONE, STONE],
		[AABB(Vector3(-OUTER_HALF, BODY_TOP, -h), Vector3(2.0 * OUTER_HALF, WALK - BODY_TOP, length)), TRIM, WALKWAY],
	]
	var count := maxi(1, roundi(length / MERLON_PERIOD))
	var spacing := length / count
	for i in count:
		var z := -h + spacing * (i + 0.5) - MERLON_W / 2.0
		for x in [MERLON_IN, -OUTER_HALF]:
			out.append([AABB(Vector3(x, WALK, z), Vector3(OUTER_HALF - MERLON_IN, TOP - WALK, MERLON_W)), TRIM, TRIM])
	# Trụ đỡ nằm giữa hai lỗ châu mai, không đặt sát đầu tường (đầu tường cắm vào tháp hoặc cổng).
	var k := 1
	while -h + spacing * MERLONS_PER_BUTTRESS * k <= h - 1.5 * spacing:
		var z := -h + spacing * MERLONS_PER_BUTTRESS * k - BUTTRESS_W / 2.0
		for x in [BODY_HALF, -OUTER_HALF]:
			out.append([AABB(Vector3(x, PLINTH_TOP, z), Vector3(OUTER_HALF - BODY_HALF, BODY_TOP - PLINTH_TOP, BUTTRESS_W)), TRIM, TRIM])
		k += 1
	return out


## Lưới của đoạn tường: mỗi mặt hộp 4 đỉnh riêng, cùng hướng mặt và ô màu.
static func build(length: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for b in boxes(length):
		var box: AABB = b[0]
		for axis in 3:
			for side in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[axis] = side
				var uv: Vector2 = b[2] if axis == 1 and side > 0.0 else b[1]
				var corners := _face(box, axis, side)
				# Godot coi mặt trước là mặt có đỉnh theo chiều kim đồng hồ: đảo thứ tự nếu chiều đỉnh ngược hướng mặt.
				if BAKE.flat_normal(corners[0], corners[1], corners[2]).dot(n) < 0.0:
					corners.reverse()
				var base := verts.size()
				for c in corners:
					verts.append(c)
					normals.append(n)
					uvs.append(uv)
				indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.resource_name = "TWF_TuongMoi_%.1fm" % length
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _tower_material())
	return mesh


## 4 góc theo vòng của mặt hộp vuông góc với trục `axis`, phía `side`.
static func _face(box: AABB, axis: int, side: float) -> Array[Vector3]:
	var lo := box.position
	var hi := box.end
	var u := (axis + 1) % 3
	var w := (axis + 2) % 3
	var out: Array[Vector3] = []
	for c in [[0, 0], [1, 0], [1, 1], [0, 1]]:
		var p := Vector3.ZERO
		p[axis] = hi[axis] if side > 0.0 else lo[axis]
		p[u] = hi[u] if c[0] else lo[u]
		p[w] = hi[w] if c[1] else lo[w]
		out.append(p)
	return out


## Bản sao vật liệu của tháp Tower_2 (cùng ảnh bảng màu, cùng thông số) để gộp chung với tháp.
static func _tower_material() -> Material:
	var tower := (load(TOWER) as PackedScene).instantiate()
	var mat := (tower.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.surface_get_material(0).duplicate() as Material
	tower.free()
	return mat
