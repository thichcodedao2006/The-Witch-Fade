## Bụi bước chân: đọc animation đang chạy, đến mốc chân chạm đất thì tạo một đốm bụi.
## Đặt node này ở chân nhân vật (con của Player). Bụi nằm lại trong thế giới, không chạy theo.
class_name FootstepDust
extends Node3D

## Để trống: tự lấy node cha.
@export var body: CharacterBody3D
## Để trống: tự lấy AnimationPlayer của body.
@export var anim_player: AnimationPlayer
## Scene đốm bụi (GPUParticles3D, One Shot).
@export var puff_scene: PackedScene
## Vòng bụi khi tiếp đất (dust_ring.tscn). Dùng cho mức "land" mặc định.
@export var ring_scene: PackedScene
## Các kiểu bụi. Mỗi đốm chọn ngẫu nhiên 1 texture. Để trống: dùng texture có sẵn trong puff_scene.
@export var textures: Array[Texture2D] = []
## Các mức bụi. Để trống: dùng mặc định walk / sprint / dash_roll.
@export var tiers: Array[DustTier] = []
## Lệch ngẫu nhiên vị trí mỗi đốm (mét).
@export var jitter := 0.12
## Lùi đốm bụi về phía sau theo hướng di chuyển (mét).
@export var trail_back := 0.15
## Số đốm bụi / vòng bụi dựng sẵn trong pool.
@export var prewarm_puffs := 12
@export var prewarm_rings := 2

@export_group("Tiếng bước chân")
## Bật để kêu tiếng bước chân theo mặt đất (cue "step_<loại>" trong SoundLibrary). Chỉ Player bật.
@export var step_sounds := false
## Chỉ các mức này kêu tiếng (lộn / tiếp đất có tiếng riêng).
@export var sound_tiers: PackedStringArray = ["walk", "sprint"]
## Lớp va chạm của mặt đất (mặc định lớp 1 "world").
@export_flags_3d_physics var ground_mask := 1

var _last_anim := &""
var _last_u := 0.0
var _tier_cache: Dictionary = {}          # tên anim đầy đủ → DustTier hoặc null
var _materials: Array[Material] = []      # mỗi texture một material (nhân bản từ puff_scene)


func _ready() -> void:
	if tiers.is_empty():
		tiers = _default_tiers()
	if body == null:
		body = get_parent() as CharacterBody3D
	if anim_player == null and body:
		anim_player = body.get_node_or_null("AnimationPlayer") as AnimationPlayer
	_build_materials()
	if puff_scene:
		PoolManager.prewarm(puff_scene, prewarm_puffs)
	for t in tiers:
		if t and t.scene:
			PoolManager.prewarm(t.scene, prewarm_rings)

func _physics_process(_delta: float) -> void:
	if anim_player == null or puff_scene == null:
		return
	var anim := anim_player.current_animation
	var length := anim_player.current_animation_length
	if anim == &"" or not anim_player.is_playing() or length <= 0.0:
		_last_anim = &""
		return
	var u := anim_player.current_animation_position / length

	if anim != _last_anim:
		_last_anim = anim
		# Anim mới chạy từ đầu: cho bắn mốc 0. Đổi hướng / walk↔sprint giữ vị trí: không bắn bù.
		_last_u = -0.001 if u < 0.05 else u

	var tier := _tier_for(anim)
	if tier != null and (body == null or body.is_on_floor()):
		for p in tier.phases:
			if _crossed(p, _last_u, u):
				_spawn(tier)
				if step_sounds and sound_tiers.has(tier.anim):
					_play_step()
	_last_u = u

## Mốc p nằm trong đoạn (a, b]. b < a nghĩa là anim vừa lặp lại vòng mới.
func _crossed(p: float, a: float, b: float) -> bool:
	if b >= a:
		return p > a and p <= b
	return p > a or p <= b

func _tier_for(anim: StringName) -> DustTier:
	if _tier_cache.has(anim):
		return _tier_cache[anim]
	var found: DustTier = null
	var s := String(anim)
	for t in tiers:
		if t and (s == t.anim or s.begins_with(t.anim + "_")):
			found = t
			break
	_tier_cache[anim] = found
	return found

## Lấy material của QuadMesh trong puff_scene, nhân bản cho từng texture.
## Giữ nguyên mọi thiết lập (billboard hạt, H Frames, trong suốt…), chỉ đổi ảnh.
func _build_materials() -> void:
	_materials.clear()
	if textures.is_empty() or puff_scene == null:
		return
	var probe := puff_scene.instantiate() as GPUParticles3D
	if probe == null:
		return
	var mesh := probe.draw_pass_1 as PrimitiveMesh
	var base := mesh.material as StandardMaterial3D if mesh else null
	probe.free()
	if base == null:
		push_warning("FootstepDust: QuadMesh của dust_puff chưa có StandardMaterial3D")
		return
	for tex in textures:
		if tex == null:
			continue
		var m := base.duplicate() as StandardMaterial3D
		m.albedo_texture = tex
		_materials.append(m)

func _spawn(tier: DustTier) -> void:
	var scene := tier.scene if tier.scene else puff_scene
	var j := 0.0 if tier.scene else jitter
	var pos := global_position + Vector3(
		randf_range(-j, j), 0.0, randf_range(-j, j))
	if body:
		var v := Vector3(body.velocity.x, 0.0, body.velocity.z)
		if v.length() > 0.1:
			pos -= v.normalized() * trail_back

	var puff := PoolManager.acquire(scene, get_tree().current_scene, pos) as GPUParticles3D
	if puff == null:
		return
	if not _materials.is_empty():
		puff.material_override = _materials.pick_random()
	puff.scale = Vector3.ONE * tier.size
	puff.amount_ratio = tier.amount
	puff.speed_scale = tier.speed
	puff.one_shot = true
	PoolManager.release_on(puff, &"finished")
	puff.restart()

func _play_step() -> void:
	var surface := FootstepSurface.detect(self, ground_mask)
	AudioManager.play_at(StringName("step_" + String(surface)), global_position, &"step_dirt")

func _default_tiers() -> Array[DustTier]:
	var list: Array[DustTier] = []
	list.append(DustTier.make("walk", PackedFloat32Array([0.0, 0.5]), 0.7, 0.35))
	list.append(DustTier.make("sprint", PackedFloat32Array([0.0, 0.5]), 1.0, 0.6, 1.1))
	# Lộn: lao xuống (khung 2), lăn trên đất (khung 5), đứng dậy (khung 8) / 12 khung
	list.append(DustTier.make("dash_roll", PackedFloat32Array([0.15, 0.42, 0.68]), 1.35, 1.0))
		# Tiếp đất: gối chạm đất ở khung 2 / 12 → một vòng bụi toả ra
	if ring_scene:
		var land := DustTier.make("land", PackedFloat32Array([0.17]), 1.0, 1.0)
		land.scene = ring_scene
		list.append(land)
	return list
