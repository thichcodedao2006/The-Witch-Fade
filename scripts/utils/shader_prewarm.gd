## Làm nóng shader: vẽ mọi thứ 1 lần trong lúc màn hình đang đen để driver biên dịch shader trước,
## tránh khựng khi vật thể / hiệu ứng lần đầu xuất hiện (GL Compatibility biên dịch shader lúc vẽ).
class_name ShaderPrewarm
extends RefCounted

## Thư mục chứa VFX thuần hình ảnh (không có logic gây sát thương). Thêm thư mục khác nếu cần.
const VFX_DIRS: PackedStringArray = [
	"res://scenes/effects",
	"res://scenes/skills/player/moc/effects",
	"res://scenes/skills/player/hoa/effects",
]
## Scene có script gameplay nhưng sẽ xuất hiện giữa chừng (quái triệu hồi, đạn…).
## Được tắt xử lý (PROCESS_MODE_DISABLED) nên không chạy AI / di chuyển, chỉ để vẽ.
const EXTRA_SCENES: PackedStringArray = [
	# "res://scenes/enemy/moc/bee.tscn",
	"res://scenes/skills/player/moc/instances/leaf.tscn",
	"res://scenes/skills/player/hoa/instances/ember.tscn",
]

static var _vfx_warmed := false

## Quét 6 hướng quanh `origin` bằng camera tạm. Lần gọi đầu tiên trong phiên chơi còn vẽ thêm VFX.
static func warm_area(area: Node3D, origin: Vector3) -> void:
	if area == null or not area.is_inside_tree():
		return
	var vp := area.get_viewport()
	var old_cam := vp.get_camera_3d()

	var cam := Camera3D.new()
	cam.name = "_PrewarmCamera"
	cam.fov = 100.0
	cam.near = 0.05
	cam.far = 1000.0
	if old_cam:
		cam.cull_mask = old_cam.cull_mask
		cam.environment = old_cam.environment
		cam.attributes = old_cam.attributes
	area.add_child(cam)
	cam.global_position = origin + Vector3.UP * 1.5

	var holders: Array[Node3D] = []
	if not _vfx_warmed:
		_vfx_warmed = true
		holders = _spawn_warm_scenes(area)

	cam.make_current()
	var dirs := [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3.DOWN, Vector3.UP]
	for d: Vector3 in dirs:
		var up := Vector3.FORWARD if absf(d.y) > 0.9 else Vector3.UP
		cam.look_at(cam.global_position + d, up)
		for h in holders:
			h.global_position = cam.global_position - cam.global_basis.z * 3.0
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw

	for h in holders:
		h.queue_free()
	if old_cam and is_instance_valid(old_cam):
		old_cam.make_current()
	cam.queue_free()

static func _spawn_warm_scenes(parent: Node) -> Array[Node3D]:
	var vfx := Node3D.new()
	vfx.name = "_PrewarmVFX"
	for dir in VFX_DIRS:
		for path in _list_scenes(dir):
			_add_instance(vfx, path)
	var extra := Node3D.new()
	extra.name = "_PrewarmExtra"
	extra.process_mode = Node.PROCESS_MODE_DISABLED
	for path in EXTRA_SCENES:
		_add_instance(extra, path)

	parent.add_child(vfx)
	parent.add_child(extra)
	for n in vfx.find_children("*", "GPUParticles3D", true, false):
		(n as GPUParticles3D).restart()
	for n in vfx.find_children("*", "CPUParticles3D", true, false):
		(n as CPUParticles3D).restart()
	return [vfx, extra]

static func _add_instance(holder: Node3D, path: String) -> void:
	var ps := load(path) as PackedScene
	if ps == null:
		return
	var inst := ps.instantiate()
	if not (inst is Node3D):
		inst.free()
		return
	_mute(inst)
	holder.add_child(inst)

## Tắt autoplay âm thanh để lúc làm nóng không phát tiếng.
static func _mute(n: Node) -> void:
	if n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D:
		n.set("autoplay", false)
	for c in n.get_children():
		_mute(c)

static func _list_scenes(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with("/"):
			out.append_array(_list_scenes(dir.path_join(f.trim_suffix("/"))))
		elif f.ends_with(".tscn") or f.ends_with(".scn"):
			out.append(dir.path_join(f))
	return out
