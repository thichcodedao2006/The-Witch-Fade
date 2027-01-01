extends SceneTree
## Tính sẵn ánh sáng của 8 đèn đứng yên trong hang ong vào từng đỉnh của các khối dựng, cho gói điện thoại.
## Chạy: godot --headless --path . -s res://tools/mesh_bake/bake_hive_light.gd
## Chạy lại mỗi khi đổi đèn hoặc khối dựng trong beehive_interior.tscn (scripts/tests/mobile_baked_light_check.gd báo nếu quên).
##
## Vì sao: đèn chiếu xa 28–52 m nên chồng lên nhau, mà sàn, tường mỗi thứ là một khối lớn, nên mỗi điểm ảnh phải tính cả 8 đèn.
## Trên Samsung A51 hang chạy 14 FPS, tắt đèn thì 27.

const SCENE := "res://levels/level1/beehive_interior.tscn"
## Từ vật nhìn về camera. Camera game không bao giờ xoay (follow_offset trong game_camera.tscn), nên vệt sáng của mật cũng tính sẵn được.
const VIEW := Vector3(0.0, 0.499963, 0.866047)
const OUTPUT := "res://assets/meshes/beehive/interior/baked_light.res"


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var scene := (load(SCENE) as PackedScene).instantiate()
	var data := bake(scene)
	scene.free()
	var err := ResourceSaver.save(data, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print("Lưu %s: %s, %d khối, %.0f KB" % [OUTPUT, error_string(err), data.light.size(), FileAccess.get_file_as_bytes(OUTPUT).size() / 1024.0])
	quit(0 if err == OK else 1)


static func bake(scene: Node) -> BakedLight:
	var data := BakedLight.new()
	var lights := static_lights(scene)
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, true):
		if node.mesh is not ArrayMesh or node.mesh.get_surface_count() != 1 or not BakedLight.can_bake(node.mesh.surface_get_material(0)):
			continue
		var material := node.mesh.surface_get_material(0)
		var arrays := node.mesh.surface_get_arrays(0)
		var place := to_root(node, scene)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var look := BakedLight.look_of(material)
		var sums := PackedVector3Array()
		sums.resize(points.size())
		var top := 0.0001
		for i in points.size():
			sums[i] = light_at(place * points[i], (place.basis * normals[i]).normalized(), lights, look)
			top = maxf(top, maxf(sums[i].x, maxf(sums[i].y, sums[i].z)))
		var bytes := PackedByteArray()
		bytes.resize(points.size() * 4)
		for i in points.size():
			for c in 3:
				bytes[i * 4 + c] = roundi(sqrt(sums[i][c] / top) * 255.0)      # căn bậc hai: chỗ tối cần nhiều nấc hơn chỗ sáng
		data.light[node.mesh.resource_path] = bytes
		data.scale[node.mesh.resource_path] = top
	return data


## [vị trí, màu nhân độ sáng, tầm, độ tắt] của các đèn đứng yên: đèn đặt thẳng trong scene, không thuộc scene con nào.
static func static_lights(scene: Node) -> Array:
	var out := []
	for light: OmniLight3D in scene.find_children("*", "OmniLight3D", true, true):
		if light.owner != scene:
			continue
		var c := light.light_color.srgb_to_linear() * light.light_energy
		out.append([to_root(light, scene).origin, Vector3(c.r, c.g, c.b), light.omni_range, light.omni_attenuation])
	return out


## Ánh sáng chiếu tới một điểm, đúng công thức đèn tròn của Godot (drivers/gles3/shaders/scene.glsl). Bỏ vệt bóng loáng của vật
## liệu thường: đã thử, chỉ lệch chưa tới 1/255.
static func light_at(point: Vector3, normal: Vector3, lights: Array, look := {"toon": false, "rough": 1.0}) -> Vector3:
	var sum := Vector3.ZERO
	var rough: float = look.rough
	for light: Array in lights:
		var away: Vector3 = light[0] - point
		var distance := away.length()
		if distance >= light[2]:
			continue
		var to_light := away / maxf(distance, 0.0001)
		var facing := normal.dot(to_light)
		var amount := maxf(facing, 0.0)
		if look.toon:      # specular_toon của Godot cộng thẳng vào phần khuếch tán
			var mid := (1.0 - rough) * (1.0 - rough)
			var mirror := (2.0 * facing * normal - to_light).dot(VIEW)
			amount = smoothstep(-rough, maxf(rough, 0.01), facing) + smoothstep(mid - rough * 0.5, mid + rough * 0.5, mirror) * mid * PI
		var edge := maxf(1.0 - pow(distance / light[2], 4.0), 0.0)
		sum += light[1] * (amount * edge * edge * pow(maxf(distance, 0.0001), -light[3]))
	return sum


static func to_root(node: Node3D, scene: Node) -> Transform3D:
	var out := node.transform
	var up := node.get_parent()
	while up != null and up != scene:
		if up is Node3D:
			out = up.transform * out
		up = up.get_parent()
	return out
