class_name Vine
extends EnemyCharacter

## Dây leo ký sinh (Enemy_Design §3.1): quái HUNG HĂNG, phục kích và khống chế.
## Mọc cố định một chỗ: không đi (data.move_speed = 0), không bị đẩy lùi (data.stagger_immune).
##
## - Ẩn (state Idle, script vine_hidden.gd): anim hidden giữa bụi cỏ. Người chơi vào DetectPlayerArea3D
##   (~5 m) → VINE-02 telegraph dưới gốc telegraph_time giây, sau emerge_delay giây thì trồi lên (emerge)
##   rồi sang Chase. Bị đánh trúng lúc đang ẩn: trồi lên ngay, không chờ.
## - Chase: đứng tại chỗ, quay mặt theo mục tiêu, chọn đòn trong EnemyData.attacks:
##   quất dây (VineWhipSkill, tầm gần) / quấn chân làm chậm (VineBindSkill, tầm xa).
## - Mục tiêu ở ngoài lose_range quá retract_delay giây (hoặc mục tiêu chết): ReturnHome
##   (script vine_retract.gd) chạy anim retract rồi về Idle = ẩn lại, chờ phục kích lần sau.
## - Bị đánh khi đã trồi lên: chớp anim hurt ngắn (không khựng, không bị đẩy).

@export_group("Phục kích")
@export var anim_hidden := "hidden"
@export var anim_emerge := "emerge"
@export var anim_retract := "retract"
## VINE-02: vòng cảnh báo dưới gốc lúc sắp trồi lên.
@export var telegraph_frames: SpriteFrames
@export var telegraph_anim: StringName = &"telegraph"
## Vòng cảnh báo hiện chừng này giây.
@export var telegraph_time := 0.9
## Thấy người chơi được chừng này giây thì bắt đầu trồi lên.
@export var emerge_delay := 0.4
@export var vfx_pixel_size := 0.03125
## Mục tiêu ra ngoài lose_range liên tục chừng này giây thì thu về ẩn lại.
@export var retract_delay := 2.0

@export_group("Bị đánh")
## Thời gian chớp anim hurt khi trúng đòn (lúc đang đứng, không ra đòn).
@export var hurt_flash_time := 0.25

@export_group("Bụi đất")
## Đất tung lên lúc trồi lên / thu về (GPUParticles3D one-shot như Lợn cây, Sói). Trống = tắt.
@export var dust_scene: PackedScene = preload("res://scenes/effects/dust_puff.tscn")
@export var dust_size := 0.9

## Đang ẩn (Idle) hoặc đang trồi lên dở.
var hiding := true
## Bị đánh trúng lúc đang ẩn: state ẩn bỏ qua cảnh báo, trồi lên ngay.
var hit_while_hidden := false
var _out_of_range_time := 0.0

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if has_valid_target() and data and distance_to_target() > data.lose_range:
		_out_of_range_time += delta
	else:
		_out_of_range_time = 0.0

# =================== Mục tiêu ===================

## Chỉ bỏ cuộc khi mục tiêu đã ở ngoài lose_range đủ retract_delay giây.
func has_lost_target() -> bool:
	return _out_of_range_time >= retract_delay

## Mọc tại chỗ: không bao giờ "đi quá xa nhà".
func is_too_far_from_home() -> bool:
	return false

func reset_at_home() -> void:
	super.reset_at_home()
	_out_of_range_time = 0.0

# =================== Nhận đòn ===================

func _on_hit_received(result: DamageResult, dealt: float) -> void:
	var dead_before := health != null and health.is_dead
	if hiding and not dead_before:
		hit_while_hidden = true
	super._on_hit_received(result, dealt)
	if not hiding and health and not health.is_dead and anim_hurt != "":
		play_overlay_animation(anim_hurt, hurt_flash_time)

## Anim hurt chỉ phủ lên khi đang đứng (Chase), không cắt ngang đòn quất / quấn.
func _can_show_overlay() -> bool:
	return fsm != null and fsm.current_state == fsm.states.get("chase")

# =================== Hiệu ứng ===================

## Vòng cảnh báo VINE-02 dưới gốc, tự mất sau telegraph_time.
func spawn_telegraph() -> void:
	if telegraph_frames == null or not is_inside_tree():
		return
	var s := Vfx.spawn(get_parent(), telegraph_frames, telegraph_anim,
		global_position + Vector3.UP * 0.03, vfx_pixel_size, Vector2(0, 1))
	get_tree().create_timer(telegraph_time, false).timeout.connect(func() -> void:
		if is_instance_valid(s):
			s.queue_free())

## Một đám đất tung lên quanh gốc (lấy từ PoolManager, tự trả khi xong).
func spawn_dust(scale_mult := 1.0) -> void:
	if dust_scene == null or not is_inside_tree():
		return
	var puff := PoolManager.acquire(dust_scene, get_tree().current_scene,
		global_position + Vector3.UP * 0.05) as GPUParticles3D
	if puff == null:
		return
	puff.scale = Vector3.ONE * dust_size * scale_mult
	puff.amount_ratio = 0.7
	puff.speed_scale = 1.0
	puff.one_shot = true
	PoolManager.release_on(puff, &"finished")
	puff.restart()

## Đang ở state Attack (bị choáng / chết thì đòn đang dở phải dừng).
func is_attacking() -> bool:
	return fsm != null and fsm.current_state == fsm.states.get("attack") \
		and not (health and health.is_dead)

# =================== Sinh lại ===================

func reset_for_spawn() -> void:
	hiding = true
	hit_while_hidden = false
	_out_of_range_time = 0.0
	super.reset_for_spawn()
