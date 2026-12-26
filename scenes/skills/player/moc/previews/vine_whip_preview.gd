class_name VineWhipPreview
extends SkillPreview

## Xem trước MOC-01 Roi Dây Leo: lá tụ lại, dây phóng ra, bám vào điểm cuối, rút người dùng tới
## (đầu dây phía tay chạy theo), rồi nổ lá ở chỗ đá. Hình lấy từ vine_grapple.tscn.

## Độ cao tay phóng dây (m).
@export var hand_height := 0.9
## Dây trong game bay rất nhanh, ở đây chậm lại chừng này lần cho kịp nhìn.
@export var slow := 2.0
## Dây căng thêm trước khi rút (giây).
@export var taut_time := 0.35

var _g: VineGrapple
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _hand := 0.0                             # vị trí hai đầu dây trên đoạn _from → _to
var _tip := 0.0
var _rope: Node3D
var _ring: AnimatedSprite3D
var _tiles: Array[Sprite3D] = []

func _build() -> float:
	_tiles.clear()
	var d := data as GrappleSkillData
	var src := _source as VineWhipSkill
	_g = borrow(SkillData.pick(src.line_scenes, level)) as VineGrapple if src else null
	if d == null or _g == null or _g.rope_texture == null:
		push_warning("VineWhipPreview: cần GrappleSkillData và VineGrapple có rope_texture")
		return 1.0
	var reach := d.get_area_size(level).x
	_from = Vector3(-reach * 0.5, hand_height, 0.0)
	_to = Vector3(reach * 0.5, hand_height, 0.0)
	_hand = 0.0
	_tip = 0.0
	var gather := VineGrapple.THROW_RELEASE_FRAME * VineGrapple.FRAME * slow
	var extend := _g.extend_time * slow
	var pull := reach / maxf(d.fly_speed, 1.0) * slow
	at(0.0, _gather.bind(gather))
	at(gather, _shoot.bind(extend))
	at(gather + extend, func() -> void: spawn_effect(_g.hit_effect, _to, 0.4))
	at(gather + extend + taut_time, _pull.bind(pull))
	at(gather + extend + taut_time + pull, _kick)
	return gather + extend + taut_time + pull + 0.6

func _gather(time: float) -> void:
	var s := _g.get_node(^"Gather") as AnimatedSprite3D
	adopt(s)
	s.position = _from
	s.visible = true
	s.speed_scale = Vfx.anim_length(s.sprite_frames, s.animation) / time
	s.play_backwards(s.animation)
	s.create_tween().tween_callback(s.queue_free).set_delay(time)

func _shoot(time: float) -> void:
	spawn_effect(_g.cast_effect, _from, 0.45)
	_rope = Node3D.new()
	add_child(_rope)
	_ring = _g.get_node(^"Ring") as AnimatedSprite3D
	adopt(_ring)
	_ring.visible = true
	_ring.play()
	animate(_rope, time, func(k: float) -> void:
		_tip = k
		_draw())

func _pull(time: float) -> void:
	animate(_rope, time, func(k: float) -> void:
		_hand = 0.55 * k + 0.45 * k * k          # nhanh dần như VineGrapple._fly()
		_draw())

func _kick() -> void:
	_rope.hide()
	_ring.hide()
	spawn_effect(_g.kick_effect, _to, 0.5)
	if _g.leaf_texture:
		for i in 4:
			Vfx.burst(self, _g.leaf_texture, _from.lerp(_to, (i + 0.5) / 4.0), 3, 1.6, 0.5, 0.3)

## Nối các đoạn dây từ tay tới đầu dây, mặt hình quay về camera (như VineGrapple._draw_rope).
func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var a := _from.lerp(_to, _hand)
	var length := (_from.lerp(_to, _tip) - a).length()
	Orient.face_along_ground(_rope, a, _to - _from, 0.1)
	var y := Vector3.RIGHT                       # dây chạy ngang màn hình
	var z := cam.global_basis.z.normalized()
	var opened := lerpf(0.3, 1.0, _tip)
	_ring.global_transform = Transform3D(Basis(y.cross(z), y, z).scaled(Vector3.ONE * opened), a)

	var region := _g.rope_region
	var tile := region.size.x * _g.rope_pixel_size
	while _tiles.size() < ceili(length / tile):
		_tiles.append(_make_tile(_tiles.size() * tile))
	for i in _tiles.size():
		var left := clampf(length - i * tile, 0.0, tile)
		_tiles[i].visible = left > 0.0
		var part := region
		part.size.x = maxf(roundf(left / _g.rope_pixel_size), 1.0)
		_tiles[i].region_rect = part

func _make_tile(x: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = _g.rope_texture
	s.region_enabled = true
	s.region_rect = _g.rope_region
	s.centered = false
	s.offset = Vector2(0.0, -_g.rope_region.size.y * 0.5)
	s.pixel_size = _g.rope_pixel_size
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.position.x = x
	_rope.add_child(s)
	return s
