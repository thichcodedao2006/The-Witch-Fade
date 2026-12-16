class_name QueenVenomPuddle
extends SkillEntity

## Vũng độc của QBEE-02 (Phóng độc):
## 1. Khi vừa rơi: nổ VFX splash và gây sát thương tức thời 1 lần (power 16 + áp poison.tres).
## 2. Chuyển sang puddle_start → puddle_loop (~2.5 s): ai đứng trong vùng bị làm mới poison.tres
##    trực tiếp qua StatusComponent (gây DoT + chậm 20%, không cấp i-frame miễn phí cho Player).
## 3. Hết giờ: chạy puddle_end rồi tự xóa.

@export var poison_status: StatusData
@export var vfx_frames: SpriteFrames
@export var puddle_duration := 2.5
@export var poison_refresh_interval := 0.5
@export var splash_pixel_size := 0.03125
## Tên animation của sprite (QueenFx.use_pool_sprite đổi sang sprite artifact). Không có anim_end: mờ dần.
@export var anim_start := &"puddle_start"
@export var anim_loop := &"puddle_loop"
@export var anim_end := &"puddle_end"
## Giây cuối: nhấp nháy alpha 0,85 ↔ 0,35 mỗi 90 ms (vũng độc). 0 = tắt.
@export var blink_last := 0.0
## Không có anim_end: mờ dần trong bao lâu sau khi hết giờ.
@export var end_fade := 0.4
## Tốc độ phát anim_start (vũng mật loang nhanh 0,18 s).
@export var start_speed_scale := 1.0
## Tiếng âm ỉ của vùng độc (SoundLibrary id): lặp suốt lúc vũng còn trên đất, nhỏ dần khi tan.
## Để trống = im (vd. vũng mật của Thiên thạch).
@export var loop_sound: StringName = &"queen_poison_region"
## Đánh dấu đã được QueenFx.use_pool_sprite căn trục & tỉ lệ sẵn (không bị _ready ghi đè).
var custom_sprite_layout := false
var _loop_sfx: AudioStreamPlayer3D
var _loop_sfx_t := 0

@export_group("Node trong scene")
@export var hit_area: HitArea3D
@export var sprite: AnimatedSprite3D

func _ready() -> void:
	assert(hit_area != null, "QueenVenomPuddle: chưa gán hit_area")
	assert(sprite != null, "QueenVenomPuddle: chưa gán sprite")

	var statuses: Array[StatusData] = []
	if poison_status:
		statuses.append(poison_status)
	setup_hit_area(hit_area, data.get_power(level), statuses)
	fit_hit_area(hit_area)

	# Đồng bộ kích thước vũng độc nằm phẳng trên mặt đất với bán kính area_size thực tế (1.9 m = gốc Ong Chúa)
	if not custom_sprite_layout:
		lay_flat(sprite, 0.08)
		var area_sz := data.get_area_size(level)
		if area_sz.x > 0.0:
			var ratio := area_sz.x / 1.9
			sprite.scale = Vector3(ratio, 1.0, 2.0 * ratio)

	_spawn_splash()
	_start_loop_sound()
	if sprite.sprite_frames and sprite.sprite_frames.has_animation(anim_start):
		sprite.play(anim_start, start_speed_scale)

	# Chờ 2 frame vật lý để Area3D cập nhật overlap rồi mới nổ sát thương va chạm 1 lần
	await wait_physics(2)
	if not is_inside_tree():
		return
	hit_area.hit_once()

	if sprite.animation == anim_start and sprite.is_playing():
		await sprite.animation_finished
	if not is_inside_tree():
		return

	if sprite.sprite_frames and sprite.sprite_frames.has_animation(anim_loop):
		sprite.play(anim_loop, 1.0)

	var elapsed := 0.0
	var next_tick := 0.0
	while elapsed < puddle_duration:
		if elapsed >= next_tick:
			_apply_puddle_poison()
			next_tick += poison_refresh_interval
		if blink_last > 0.0 and puddle_duration - elapsed <= blink_last:
			sprite.modulate.a = 0.85 if int(elapsed / 0.09) % 2 == 0 else 0.35
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		elapsed += get_physics_process_delta_time()

	hit_area.set_deferred("monitoring", false)
	_stop_loop_sound(0.6)
	if sprite.sprite_frames and sprite.sprite_frames.has_animation(anim_end):
		sprite.play(anim_end)
		await sprite.animation_finished
	else:
		var tw := create_tween()
		tw.tween_property(sprite, "modulate:a", 0.0, end_fade)
		await tw.finished
	queue_free()

func _exit_tree() -> void:
	_stop_loop_sound(0.15)

func _start_loop_sound() -> void:
	if loop_sound == &"":
		return
	_loop_sfx = AudioManager.play_at(loop_sound, global_position)
	if _loop_sfx == null:
		return
	_loop_sfx_t = int(_loop_sfx.get_meta(&"t", 0))
	# Vũng sống lâu hơn file: bật lặp trên bản sao stream (không đổi file gốc).
	var s := _loop_sfx.stream
	if s is AudioStreamMP3 and not (s as AudioStreamMP3).loop:
		var dup := s.duplicate() as AudioStreamMP3
		dup.loop = true
		var pos := _loop_sfx.get_playback_position()
		_loop_sfx.stream = dup
		_loop_sfx.play(pos)

func _stop_loop_sound(fade: float) -> void:
	var p := _loop_sfx
	_loop_sfx = null
	# Player trong pool có thể đã được tái dùng cho tiếng khác → chỉ tắt khi vẫn là tiếng của vũng này.
	if p == null or not is_instance_valid(p) or not p.playing or int(p.get_meta(&"t", 0)) != _loop_sfx_t:
		return
	var tw := p.create_tween()
	tw.tween_property(p, "volume_db", -60.0, maxf(fade, 0.05))
	tw.tween_callback(p.stop)
	p.set_meta(&"fade", tw)          # AudioManager tái dùng player thì tự hủy tween này

func _spawn_splash() -> void:
	if vfx_frames == null:
		return
	var s := Vfx.spawn_once(get_parent(), vfx_frames, &"splash", global_position,
		splash_pixel_size, Vector2(0, 10), true)
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	s.sorting_offset = 1.0

func _apply_puddle_poison() -> void:
	if poison_status == null or hit_area == null:
		return
	for area in hit_area.get_overlapping_areas():
		var hurt := area as HurtArea3D
		if hurt == null or hurt.status == null or hurt.health == null or hurt.health.is_dead:
			continue
		if is_instance_valid(caster) and hurt.owner == caster:
			continue
		if hurt.owner and hurt.owner.is_in_group(Constants.Groups.PLAYER) \
				and CutsceneDirector.is_player_protected():
			continue
		if hurt.status.resists(poison_status.id):
			continue
		var src: Node = caster if is_instance_valid(caster) else null
		hurt.status.apply(poison_status, src)
