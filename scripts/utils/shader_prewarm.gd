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
	"res://scenes/skills/player/hoa/instances/ember_sun.tscn",
	"res://scenes/skills/player/moc/instances/spike_trap.tscn",
	"res://scenes/skills/player/moc/instances/forest_field.tscn",
]

static var _vfx_warmed := false
## Tiến độ của lần warm_area đang chạy (0..1), cho màn hình loading đọc.
static var progress := 0.0
## Số mẫu vẽ mỗi đợt khi làm nóng. Shader chưa có cache thì mỗi mẫu mới tốn thời gian biên dịch;
## dồn hết vào 1 khung có thể làm khung đó kéo dài vài giây (Windows báo "Not Responding").
## Chia đợt để mỗi khung chỉ biên dịch ít shader, cửa sổ vẫn phản hồi.
const BATCH_SIZE := 16

## Quét 6 hướng quanh `origin` bằng camera tạm. Lần gọi đầu tiên trong phiên chơi còn vẽ thêm VFX.
## `budget_ms` > 0: quá thời gian thì thôi không vẽ thêm đợt nào. Phần VFX chưa kịp vẽ để lần vào khu sau làm tiếp.
## `samples_too` = false (điện thoại): chỉ quét cảnh thật cùng những hiệu ứng đã biết là khu này dùng (EffectKinds), không vẽ mẫu
## vật rời và mọi hiệu ứng ẩn, và quét đủ 6 hướng dù quá giờ.
static func warm_area(area: Node3D, origin: Vector3, budget_ms: int = 0, samples_too: bool = true) -> void:
	var deadline := Time.get_ticks_msec() + budget_ms if budget_ms > 0 else 0
	progress = 0.0
	if area == null or not area.is_inside_tree():
		progress = 1.0
		return
	var vp := area.get_viewport()
	var old_cam: Camera3D = vp.get_camera_3d()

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

	var holders: Array = [_spawn_area_samples(area)] if samples_too else []
	var effects: Array[Node3D] = []
	var with_vfx := samples_too and not _vfx_warmed
	if with_vfx:
		holders.append_array(_spawn_warm_scenes(area))

	cam.make_current()
	if not samples_too:
		effects = await EffectKinds.hold(area, cam)
		if not is_instance_valid(area) or not is_instance_valid(cam):
			_cleanup(cam, holders, old_cam, effects)
			return
	# 1) Từng đợt nhỏ: chỉ hiện BATCH_SIZE mẫu trước camera, vẽ 2 khung rồi ẩn đi.
	# Lưu ý: mẫu (hoặc cả khu) có thể bị free trong lúc await (VFX tự queue_free, đổi map…),
	# nên biến lặp KHÔNG khai kiểu (gán instance đã free vào biến có kiểu sẽ báo lỗi) và kiểm tra trước khi dùng.
	cam.look_at(cam.global_position + Vector3.FORWARD, Vector3.UP)
	var samples: Array = []
	for h in holders:
		h.global_position = cam.global_position - cam.global_basis.z * 3.0
		for c in h.get_children():
			if c is Node3D:
				(c as Node3D).visible = false
				samples.append(c)
	var i := 0
	while i < samples.size() and not _out_of_time(deadline):
		var batch := samples.slice(i, i + BATCH_SIZE)
		for n in batch:
			if is_instance_valid(n):
				(n as Node3D).visible = true
				_restart_particles(n)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_instance_valid(area) or not is_instance_valid(cam):
			_cleanup(cam, holders, old_cam)
			return
		for n in batch:
			if is_instance_valid(n):
				(n as Node3D).visible = false
		i += BATCH_SIZE
		progress = 0.85 * minf(1.0, float(i) / samples.size())
	if with_vfx and i >= samples.size():
		_vfx_warmed = true
	for n in samples:
		if is_instance_valid(n):
			(n as Node3D).visible = true
	# 2) Quét 6 hướng như cũ (shader đã có sẵn nên nhanh): bắt nốt vật thể thật của khu, môi trường.
	var dirs := [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3.DOWN, Vector3.UP]
	for d: Vector3 in dirs:
		if samples_too and _out_of_time(deadline):
			break
		var up := Vector3.FORWARD if absf(d.y) > 0.9 else Vector3.UP
		cam.look_at(cam.global_position + d, up)
		for h in holders:
			if is_instance_valid(h):
				(h as Node3D).global_position = cam.global_position - cam.global_basis.z * 3.0
		for k in effects.size():
			if is_instance_valid(effects[k]):
				effects[k].global_position = EffectKinds.in_front(cam, k)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_instance_valid(area) or not is_instance_valid(cam):
			_cleanup(cam, holders, old_cam, effects)
			return
		progress = minf(1.0, progress + 0.15 / dirs.size())

	_cleanup(cam, holders, old_cam, effects)
	progress = 1.0
	if not samples_too and EffectKinds.learning():
		EffectKinds.watch(area.get_tree(), WebShaderWait.zone_of(area.scene_file_path))

static func _out_of_time(deadline: int) -> bool:
	return deadline > 0 and Time.get_ticks_msec() >= deadline

## Dọn camera tạm + các node mẫu, trả lại camera cũ. An toàn khi một phần đã bị free.
## Tham số không khai kiểu: camera có thể đã bị free, gán vào tham số có kiểu sẽ báo lỗi.
## effects: hiệu ứng dựng sẵn của khu, chỉ ẩn chứ không xóa (xóa thì Godot bỏ luôn shader).
static func _cleanup(cam, holders: Array, old_cam, effects: Array = []) -> void:
	for n in effects:
		if is_instance_valid(n):
			(n as Node3D).visible = false
	for h in holders:
		if is_instance_valid(h):
			(h as Node).queue_free()
	if is_instance_valid(old_cam) and (old_cam as Camera3D).is_inside_tree():
		(old_cam as Camera3D).make_current()
	if is_instance_valid(cam):
		(cam as Node).queue_free()

static func _restart_particles(n: Node) -> void:
	if n is GPUParticles3D:
		(n as GPUParticles3D).restart()
	elif n is CPUParticles3D:
		(n as CPUParticles3D).restart()
	for c in n.get_children():
		_restart_particles(c)

## Mỗi khu: 1 bản sao cho từng mesh trong GridMap / MeshInstance3D và từng kiểu Sprite3D,
## đặt trước camera làm nóng → shader của cả chỗ ở xa (làng, lâu đài…) cũng được biên dịch.
static func _spawn_area_samples(area: Node3D) -> Node3D:
	var holder := Node3D.new()
	holder.name = "_PrewarmArea"
	holder.scale = Vector3.ONE * 0.1             # thu nhỏ cho lọt khung hình (không ảnh hưởng shader)
	var seen := {}
	for gm: GridMap in area.find_children("*", "GridMap", true, false):
		if gm.mesh_library == null:
			continue
		for id in gm.mesh_library.get_item_list():
			var mesh := gm.mesh_library.get_item_mesh(id)
			if mesh == null or seen.has(mesh):
				continue
			seen[mesh] = true
			var gmi := MeshInstance3D.new()
			gmi.mesh = mesh
			holder.add_child(gmi)
	for src: MeshInstance3D in area.find_children("*", "MeshInstance3D", true, false):
		if src.mesh == null:
			continue
		var key := [src.mesh, src.material_override, src.material_overlay]
		if seen.has(key):
			continue
		seen[key] = true
		var mi := MeshInstance3D.new()
		mi.mesh = src.mesh
		mi.material_override = src.material_override
		mi.material_overlay = src.material_overlay
		mi.cast_shadow = src.cast_shadow
		for i in src.get_surface_override_material_count():
			mi.set_surface_override_material(i, src.get_surface_override_material(i))
		holder.add_child(mi)
	for src: SpriteBase3D in area.find_children("*", "SpriteBase3D", true, false):
		var skey := "sprite"
		for p in EffectKinds.SPRITE_PROPS:
			skey += "|" + str(src.get(p))
		if seen.has(skey):
			continue
		var tex: Texture2D = null
		if src is Sprite3D:
			tex = (src as Sprite3D).texture
		elif src is AnimatedSprite3D and (src as AnimatedSprite3D).sprite_frames:
			var a := src as AnimatedSprite3D
			if a.sprite_frames.has_animation(a.animation) and a.sprite_frames.get_frame_count(a.animation) > 0:
				tex = a.sprite_frames.get_frame_texture(a.animation, 0)
		if tex == null:
			continue
		seen[skey] = true
		var s := Sprite3D.new()
		s.texture = tex
		for p in EffectKinds.SPRITE_PROPS:
			s.set(p, src.get(p))
		holder.add_child(s)
	for src: GPUParticles3D in area.find_children("*", "GPUParticles3D", true, false):
		var pkey := ["particles", src.process_material, src.draw_pass_1, src.material_override,
			src.transform_align, src.local_coords]
		if seen.has(pkey) or src.process_material == null:
			continue
		seen[pkey] = true
		var gp := GPUParticles3D.new()
		gp.process_material = src.process_material
		gp.material_override = src.material_override
		gp.draw_passes = src.draw_passes
		for k in src.draw_passes:
			gp.set_draw_pass_mesh(k, src.get_draw_pass_mesh(k))
		gp.transform_align = src.transform_align
		gp.local_coords = src.local_coords
		gp.amount = mini(src.amount, 8)
		gp.lifetime = src.lifetime
		gp.one_shot = false
		gp.emitting = true
		holder.add_child(gp)
	area.add_child(holder)
	return holder

static func _spawn_warm_scenes(parent: Node) -> Array[Node3D]:
	var vfx := Node3D.new()
	vfx.name = "_PrewarmVFX"
	for dir in VFX_DIRS:
		for path in _list_scenes(dir):
			_add_instance(vfx, path)
	ReactionFx.add_prewarm_samples(vfx)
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
