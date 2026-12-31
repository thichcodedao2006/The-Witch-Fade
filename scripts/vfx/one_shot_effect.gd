class_name OneShotEffect
extends Node3D

## Gốc của scene hiệu ứng chạy một lần: tự chạy mọi AnimatedSprite3D và GPUParticles3D con,
## rồi sau lifetime giây tự xóa, hoặc về kho nếu lấy ra bằng hit().

@export var lifetime := 0.6

var _sprites: Array[Node] = []
var _particles: Array[Node] = []


## Hiệu ứng trúng đòn: vẽ đè lên mục tiêu, dùng lại từ kho (tạo mới mất khoảng 1 ms mỗi cái trên Samsung A51, đánh cả đàn quái là
## chục cái mỗi giây). scene không có script này thì tự lo việc xóa mình, như khi instantiate().
static func hit(scene: PackedScene, parent: Node, pos: Vector3) -> Node3D:
	return PoolManager.acquire(scene, parent, pos, Vfx.draw_on_top) as Node3D


func _ready() -> void:
	_sprites = find_children("*", "AnimatedSprite3D", true, false)
	_particles = find_children("*", "GPUParticles3D", true, false)
	if not has_meta(PoolManager.META_KEY):
		_play()


func _on_pool_acquire() -> void:
	_play()


func _play() -> void:
	for s: AnimatedSprite3D in _sprites:
		s.stop()                             # về khung đầu
		s.play()
	for p: GPUParticles3D in _particles:
		p.restart()
	get_tree().create_timer(lifetime, false).timeout.connect(_end)      # hàm của mình: đổi map giữa chừng thì tự ngắt


func _end() -> void:
	PoolManager.release(self)
