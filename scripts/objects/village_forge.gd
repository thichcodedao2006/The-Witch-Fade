class_name VillageForge
extends Node3D

## Nhà rèn Thôn Khởi Nguyên, có hai trạng thái trên cùng một nền:
##   - Hư hỏng (lúc đầu): mái sập, ống khói gãy, lò nguội.
##   - Đã sửa: lò đỏ lửa, có khói và ánh sáng.
## Tự đổi khi cờ repaired_flag trong WorldState bật, và giữ đúng trạng thái khi tải lại game.
##
## Nối nhiệm vụ: thêm "moc.forge.repaired" vào reward_flags của nhiệm vụ sửa nhà rèn
## (hoặc gọi WorldState.set_flag("moc.forge.repaired") từ hội thoại / cutscene). Không cần sửa script này.

## Phát khi đổi trạng thái lúc đang chơi (không phát lúc mới vào map).
signal repaired

@export var repaired_flag: String = "moc.forge.repaired"
## Bật để xem nhà đã sửa khi chạy thử mà chưa có nhiệm vụ. Nhớ tắt trước khi lưu map.
@export var preview_repaired: bool = false
## Bụi bốc lên bao lâu (giây) thì đổi hình, để không thấy nhà "nhảy" từ hỏng sang mới.
@export var swap_delay: float = 0.55

@export_group("Tham chiếu Node")
@export var damaged_body: StaticBody3D
@export var repaired_body: StaticBody3D
@export var fire_light: OmniLight3D
@export var swap_dust: GPUParticles3D

var is_repaired: bool = false

var _layer: int = 1
var _light_energy: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	_layer = repaired_body.collision_layer
	_light_energy = fire_light.light_energy
	_apply(preview_repaired or _flag_on())
	EventBus.flag_changed.connect(_on_flag_changed)


## Ánh lửa chập chờn nhẹ. Chỉ chạy khi lò đang cháy.
func _process(delta: float) -> void:
	_time += delta
	fire_light.light_energy = _light_energy * (1.0 + 0.06 * sin(_time * 9.0) + 0.06 * sin(_time * 5.3))


func _flag_on() -> bool:
	return repaired_flag != "" and WorldState.is_set(repaired_flag)


func _on_flag_changed(flag: String, _value: Variant) -> void:
	if flag != repaired_flag or preview_repaired or _flag_on() == is_repaired:
		return
	swap_dust.restart()
	await get_tree().create_timer(swap_delay).timeout
	# Đọc lại cờ sau khi chờ: có thể vừa tải lại save khác.
	if _flag_on() == is_repaired:
		return
	_apply(_flag_on())
	if is_repaired:
		repaired.emit()


func _apply(value: bool) -> void:
	is_repaired = value
	repaired_body.visible = value
	repaired_body.collision_layer = _layer if value else 0
	damaged_body.visible = not value
	damaged_body.collision_layer = 0 if value else _layer
	for p: GPUParticles3D in repaired_body.find_children("*", "GPUParticles3D"):
		p.emitting = value
	set_process(value)
