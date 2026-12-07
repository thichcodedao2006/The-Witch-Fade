class_name ActorFxStep
extends CutsceneStep

## Hiệu ứng xuất hiện / biến mất cho Player hoặc thực thể.
## Thực thể không đặt sẵn trong map: APPEAR tự tạo, VANISH + free_after xoá hẳn.
enum Actor { PLAYER, COMPANION }
enum Mode { HIDE_INSTANT, APPEAR, VANISH }

const BASE_SCALE_META := &"_actor_fx_base_scale"
const COMPANION_GROUP := &"companion"
const COMPANION_NODE_NAME := "Companion"

@export var actor := Actor.PLAYER
@export var mode := Mode.APPEAR
@export var duration := 0.45
@export_range(0.0, 1.0, 0.05) var flash_strength := 0.0
## (Tùy chọn) OneShotEffect sinh tại vị trí nhân vật.
@export var effect: PackedScene
@export var wait := true
## > 0: APPEAR phủ trắng sprite (flash_amount của shader hit_flash) rồi tan dần trong chừng ấy giây.
@export var white_fade := 0.0

@export_group("Companion")
@export var companion_scene: PackedScene = preload("res://scenes/npc/moc/companion.tscn")
@export var free_after := true

func run() -> void:
	var node := _actor_node()
	if node == null and actor == Actor.COMPANION and mode == Mode.APPEAR:
		node = _spawn_companion()
	if node == null:
		if mode != Mode.HIDE_INSTANT:
			push_warning("%s: không tìm thấy %s" % [name, Actor.keys()[actor]])
		return
	var sprite := node.get_node_or_null("Sprite3D") as Node3D
	if sprite == null:
		return
	if not sprite.has_meta(BASE_SCALE_META):
		sprite.set_meta(BASE_SCALE_META, sprite.scale)
	match mode:
		Mode.HIDE_INSTANT:
			sprite.visible = false
		Mode.APPEAR:
			if wait: await _appear(node, sprite)
			else: _appear(node, sprite)
		Mode.VANISH:
			if wait: await _vanish(node, sprite)
			else: _vanish(node, sprite)

func _appear(node: Node3D, sprite: Node3D) -> void:
	var base: Vector3 = sprite.get_meta(BASE_SCALE_META)
	var mat := _flash_material(sprite)
	if mat:
		mat.set_shader_parameter("flash_amount", 1.0)
	_play_fx(node)
	sprite.scale = Vector3(base.x * 0.05, base.y * 1.6, base.z)
	sprite.visible = true
	var tw := sprite.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(sprite, "scale", base, duration)
	await tw.finished
	if mat:
		var fade := sprite.create_tween()
		fade.tween_method(func(v: float): mat.set_shader_parameter("flash_amount", v), 1.0, 0.0, white_fade)
		await fade.finished

## Material có uniform flash_amount (shader hit_flash). Không có thì bỏ qua lớp trắng.
func _flash_material(sprite: Node3D) -> ShaderMaterial:
	if white_fade <= 0.0 or not (sprite is GeometryInstance3D):
		return null
	var mat := (sprite as GeometryInstance3D).material_override as ShaderMaterial
	if mat == null or mat.shader == null:
		return null
	for u in mat.shader.get_shader_uniform_list():
		if u.name == "flash_amount":
			return mat
	return null

func _vanish(node: Node3D, sprite: Node3D) -> void:
	var base: Vector3 = sprite.get_meta(BASE_SCALE_META)
	_play_fx(node)
	var tw := sprite.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(sprite, "scale", Vector3(base.x * 0.05, base.y * 1.6, base.z), duration)
	await tw.finished
	if actor == Actor.COMPANION and free_after:
		node.queue_free()
		return
	sprite.visible = false
	sprite.scale = base

func _spawn_companion() -> Node3D:
	if companion_scene == null:
		return null
	var c := companion_scene.instantiate() as Node3D
	c.name = COMPANION_NODE_NAME
	get_tree().current_scene.add_child(c)
	return c

func _play_fx(node: Node3D) -> void:
	if flash_strength > 0.0:
		ScreenFX.flash(flash_strength, 0.4, Color(0.85, 0.75, 1.0))
	if effect:
		var fx := effect.instantiate() as Node3D
		get_tree().current_scene.add_child(fx)
		fx.global_position = node.global_position

func _actor_node() -> Node3D:
	var group: StringName = Constants.Groups.PLAYER if actor == Actor.PLAYER else COMPANION_GROUP
	return get_tree().get_first_node_in_group(group) as Node3D
