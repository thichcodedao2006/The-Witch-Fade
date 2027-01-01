class_name SkillInstance
extends Node

## Nơi THỰC THI một skill: chỉ chứa logic (cách bắn, cách đặt vùng…).
## - Số liệu: SkillData, nạp từ SkillDB theo skill_id.
## - Scene cần sinh ra (đạn, vùng, hiệu ứng): @export ở lớp con, chọn trong Inspector.
## - Mana, hồi chiêu, cấp: SkillCaster kiểm tra và truyền level vào execute().
## Không lưu trạng thái của một lần dùng vào biến thành viên.

@export var skill_id: StringName = &""
## Hiệu ứng tại điểm thi triển lúc vừa bấm (tùy chọn). Hiện trước khi skill chạy.
@export var cast_effect: PackedScene

@export_group("Chân sprite người dùng")
## Đặt VFX theo chỗ chân nhân vật HIỆN trên màn hình thay vì gốc node
## (Sprite3D của player được đẩy lên trước nên hai điểm này lệch nhau). Dùng qua _visual_feet_offset().
@export var follow_sprite_feet := true
## Hàng pixel của bàn chân trong ô sprite người dùng (ô 160, chân ở hàng 136).
@export var sprite_feet_row := 136.0
## Cạnh ô của sheet gốc mà sprite_feet_row tính theo. Không đọc từ ảnh được: sheet 8-bit đã cắt viền quanh tâm ô.
const SPRITE_CELL := 160.0

var data: SkillData
var caster: BaseCharacter
## Skill AIM_RELEASE: số giây người chơi đã giữ phím trước khi thả. SkillCaster gán ngay trước
## execute() (skill INSTANT luôn là 0). Skill tụ lực (vd. Hỏa Quyền) đọc trong _execute().
var charge_time := 0.0

## p_data: truyền thẳng SkillData (đòn của quái, không nằm trong SkillDB).
## Để trống: _ready() nạp từ SkillDB theo skill_id như cũ.
func setup(p_caster: BaseCharacter, p_data: SkillData = null) -> void:
	caster = p_caster
	if p_data:
		data = p_data

func _ready() -> void:
	if data == null:
		data = SkillDB.get_skill(skill_id)
	if data == null:
		push_warning("%s: không tìm thấy skill '%s' trong SkillDB" % [name, skill_id])
	
func get_skill_data() -> SkillData:
	return data

## Lần thi triển vừa rồi có bắt người dùng đứng im không. Lớp con ghi đè (vd. combo đánh thường).
func roots_caster() -> bool:
	return true

## Animation cho lần thi triển vừa rồi (tên gốc, không kèm hướng).
func get_cast_anim() -> StringName:
	return data.cast_anim if data else &""

## Giây cộng thêm vào hồi chiêu của lần thi triển vừa rồi (vd. thời gian gồng).
## SkillCaster đọc ngay sau execute(): hồi chiêu = cooldown của data + giá trị này.
func get_cooldown_delay() -> float:
	return 0.0

## Tốc độ đánh của người dùng: đòn nền chia thời gian gồng và animation cho số này.
func attack_speed() -> float:
	if data == null or not data.is_basic() or caster == null or caster.stats == null:
		return 1.0
	return maxf(caster.stats.get_value(Constants.Stat.ATTACK_SPEED), 0.1)

## Sau chừng này giây kể từ lúc bấm thì được Dash hủy state Cast. < 0: không cho hủy.
func get_dash_cancel_delay() -> float:
	return -1.0

## Người chơi nhấn lại phím của skill. true: skill đã xử lý (vd. siết Lốc Lửa),
## SkillCaster bỏ qua lần nhấn này (không nhắm, không báo hồi chiêu).
func on_recast_pressed() -> bool:
	return false
	
## Mana cho lần thi triển kế tiếp. Lớp con ghi đè (vd. Bãi Gai: hạt ném tiếp trong combo miễn phí).
func get_mana_cost(level: int) -> float:
	return data.get_mana_cost(level) if data else 0.0

## SkillCaster có đặt hồi chiêu ngay sau lần thi triển vừa rồi không.
## false: skill tự gọi SkillCaster.start_cooldown() khi xong (vd. Bãi Gai hết combo).
func starts_cooldown_on_cast() -> bool:
	return true

## Phần còn lại của cửa sổ combo (1 → 0). > 0: HUD vẽ vòng xanh quanh ô skill.
func get_combo_ratio() -> float:
	return 0.0

## Skill AIM_RELEASE: SkillCaster gọi lúc bắt đầu giữ phím, mỗi frame khi đang giữ (held = số giây
## đã giữ), và khi thả / hủy (casted = đã thi triển chưa). Lớp con ghi đè để làm hiệu ứng tụ lực.
func charge_begin() -> void:
	pass

func charge_update(_held: float) -> void:
	pass

func charge_end(_casted: bool) -> void:
	pass

## Skill AIM_RELEASE: true = tự thi triển ngay dù người chơi chưa thả phím (vd. tụ lực đã đầy).
## SkillCaster hỏi mỗi frame khi đang giữ, sau charge_update().
func should_auto_release(_held: float) -> bool:
	return false

## Skill AIM_RELEASE: người chơi bấm đánh thường trong lúc đang giữ phím. true = thi triển ngay
## (vd. Hỏa Quyền: nắm đấm bay). false = bỏ qua, vẫn đang nhắm.
func on_attack_while_aiming() -> bool:
	return false

## Gốc của vùng chỉ báo khi nhắm (SkillCaster tự hạ xuống mặt đất). Mặc định: điểm thi triển.
func get_aim_origin(dir: Vector3) -> Vector3:
	return get_cast_origin(dir)

func execute(level: int, dir: Vector3, target: Vector3) -> void:
	if data == null or caster == null:
		return
	spawn_effect(cast_effect, get_cast_origin(dir))
	_execute(level, dir, target)

## Lớp con ghi đè: cách thi triển.
func _execute(_level: int, _dir: Vector3, _target: Vector3) -> void:
	pass

# =================== Helper ===================

func get_cast_origin(dir: Vector3, point_name: StringName = &"") -> Vector3:
	return caster.get_cast_origin(point_name if point_name != &"" else data.cast_point, dir)

func world() -> Node:
	return caster.get_parent() if caster.get_parent() else get_tree().current_scene

func add_to_world(node: Node3D, pos: Vector3) -> void:
	node.position = pos              # World nằm ở gốc toạ độ nên position = global_position
	world().add_child(node)
	node.global_position = pos       # đảm bảo đúng cả khi World không ở gốc
	
func spawn_effect(scene: PackedScene, pos: Vector3) -> Node3D:
	if scene == null:
		return null
	var fx: Node3D = scene.instantiate()
	add_to_world(fx, pos)
	return fx

## Sinh một SkillEntity: cấu hình TRƯỚC khi thêm vào thế giới.
## before_add (tùy chọn): hàm nhận thực thể, chạy sau configure() và trước add_child(),
## dùng để gán thêm thuộc tính mà _ready() của thực thể cần.
func spawn_entity(scene: PackedScene, pos: Vector3, level: int, dir: Vector3,
		before_add := Callable()) -> SkillEntity:
	if scene == null:
		push_warning("%s: thiếu scene thực thể" % skill_id)
		return null
	var e := scene.instantiate() as SkillEntity
	if e == null:
		push_warning("%s: gốc scene thực thể không phải SkillEntity" % skill_id)
		return null
	e.configure(caster, data, level, dir, pos)
	if before_add.is_valid():
		before_add.call(e)
	world().add_child(e)
	return e

## Điểm trên mặt đất mà camera thấy trùng với bàn chân trong sprite người dùng, tính từ gốc nhân vật.
## Sprite3D billboard: chân nằm dưới tâm hình theo trục "lên" của camera; chiếu điểm đó dọc
## hướng nhìn của camera xuống mặt đất. Không có Sprite3D / camera thì trả về 0.
## Dùng chung cho Rễ Trói (vòng xanh), Hỏa Ngục (vòng, cầu), Bãi Gai (vòng Vững).
func _visual_feet_offset() -> Vector3:
	if not follow_sprite_feet or not is_instance_valid(caster):
		return Vector3.ZERO
	var spr := caster.get_node_or_null(^"Sprite3D") as Sprite3D
	var cam := get_viewport().get_camera_3d()
	if spr == null or cam == null:
		return Vector3.ZERO
	var below_px := sprite_feet_row - SPRITE_CELL * 0.5 - spr.offset.y
	var cb := cam.global_transform.basis
	var feet := spr.global_position - cb.y.normalized() * below_px * spr.pixel_size
	var view := -cb.z.normalized()
	var ground_y := caster.global_position.y
	if absf(view.y) < 0.01:
		return Vector3.ZERO
	var hit := feet + view * ((ground_y - feet.y) / view.y)
	var off := hit - caster.global_position
	off.y = 0.0
	return off
