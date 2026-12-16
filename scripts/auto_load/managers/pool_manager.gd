## Kho tái sử dụng node (object pooling).
## - Node rảnh được giữ NGOÀI cây scene: không xử lý, không vẽ, không va chạm, không nằm trong group.
## - Kho tra theo scene + tag: cùng scene nhưng cấu hình khác (vd. ong triệu hồi xp = 0) thì dùng tag riêng.
## - acquire(): lấy ra (hoặc instantiate nếu hết) → add_child vào parent → gọi _on_pool_acquire() nếu có.
## - release(): gọi _on_pool_release() nếu có → ẩn → cuối frame tháo khỏi cây, cất lại vào kho.
##   Node không thuộc pool thì release() = queue_free().
extends Node

const META_KEY := &"_pool_key"
const META_ACTIVE := &"_pool_active"
const META_MODE := &"_pool_mode"

## Số node rảnh tối đa giữ lại cho mỗi kho (scene + tag). Thừa thì free.
@export var max_free_per_key := 32

var _free: Dictionary = {}          # String key -> Array[Node]
var _limits: Dictionary = {}        # String key -> số node rảnh tối đa riêng (mặc định max_free_per_key)
var _created := 0
var _reused := 0

func _ready() -> void:
	Performance.add_custom_monitor(&"Pool/Created", func() -> int: return _created)
	Performance.add_custom_monitor(&"Pool/Reused", func() -> int: return _reused)
	Performance.add_custom_monitor(&"Pool/Free nodes", _count_free)

static func key_of(scene: PackedScene, tag: StringName = &"") -> String:
	return scene.resource_path + "#" + String(tag)

## Dựng sẵn count node. init (tùy chọn): chạy 1 lần cho mỗi node MỚI, trước _ready().
func prewarm(scene: PackedScene, count: int, init := Callable(), tag: StringName = &"") -> void:
	if scene == null:
		return
	var list := _list(key_of(scene, tag))
	while list.size() < count:
		list.append(_create(scene, init, tag))

## Lấy một node ra, gắn vào parent tại global_pos.
func acquire(scene: PackedScene, parent: Node, global_pos: Vector3,
		init := Callable(), tag: StringName = &"") -> Node:
	if scene == null or parent == null:
		return null
	var list := _list(key_of(scene, tag))
	var node: Node = null
	while node == null and not list.is_empty():
		var n: Node = list.pop_back()
		if is_instance_valid(n):
			node = n
			_reused += 1
	if node == null:
		node = _create(scene, init, tag)
	return _activate(node, parent, global_pos)

## Như acquire() nhưng cho node dựng bằng code (không có PackedScene): kho tra theo key,
## create() (Callable trả về Node) tạo node mới khi kho trống.
func acquire_custom(key: String, create: Callable, parent: Node, global_pos: Vector3) -> Node:
	if parent == null or not create.is_valid():
		return null
	var list := _list(key)
	var node: Node = null
	while node == null and not list.is_empty():
		var n: Node = list.pop_back()
		if is_instance_valid(n):
			node = n
			_reused += 1
	if node == null:
		node = create.call()
		if node == null:
			return null
		node.set_meta(META_KEY, key)
		_created += 1
	return _activate(node, parent, global_pos)

## Giới hạn số node rảnh giữ lại riêng cho một kho (vd. hiệu ứng ra hàng trăm cái một lúc).
func set_limit(key: String, count: int) -> void:
	_limits[key] = count

func _activate(node: Node, parent: Node, global_pos: Vector3) -> Node:
	node.set_meta(META_ACTIVE, true)
	if node.has_meta(META_MODE):
		node.process_mode = node.get_meta(META_MODE)
		node.remove_meta(META_MODE)
	var n3 := node as Node3D
	if n3:
		n3.position = global_pos           # để _ready() (lần đầu) thấy đúng chỗ
	parent.add_child(node)
	if n3:
		n3.global_position = global_pos
		n3.visible = true
	if node.has_method(&"_on_pool_acquire"):
		node.call(&"_on_pool_acquire")
	return node

## Nhận một node có sẵn (đặt trong map) vào pool: chết / release xong sẽ về kho thay vì bị free.
func adopt(node: Node, scene: PackedScene, tag: StringName = &"") -> void:
	if node == null or scene == null:
		return
	node.set_meta(META_KEY, key_of(scene, tag))
	node.set_meta(META_ACTIVE, true)

## Trả node về kho. Gọi nhiều lần chỉ tính 1 lần. Node không thuộc pool thì queue_free().
func release(node: Node) -> void:
	if node == null or not is_instance_valid(node) or node.is_queued_for_deletion():
		return
	if not node.has_meta(META_KEY):
		node.queue_free()
		return
	if not node.get_meta(META_ACTIVE, false):
		return
	node.set_meta(META_ACTIVE, false)
	if node.has_method(&"_on_pool_release"):
		node.call(&"_on_pool_release")
	node.set_meta(META_MODE, node.process_mode)
	node.process_mode = Node.PROCESS_MODE_DISABLED
	if node is Node3D:
		(node as Node3D).visible = false
	_detach.call_deferred(node)

## Tự trả node về kho khi nó phát signal sig (vd. GPUParticles3D.finished). Chỉ nối 1 lần.
func release_on(node: Node, sig: StringName) -> void:
	var key := StringName("_pool_hook_" + String(sig))
	if node.has_meta(key):
		return
	node.set_meta(key, true)
	node.connect(sig, release.bind(node))

## Bỏ node rảnh của một kho (scene null = mọi kho).
func clear(scene: PackedScene = null, tag: StringName = &"") -> void:
	var keys := _free.keys() if scene == null else [key_of(scene, tag)]
	for k in keys:
		for n in _free.get(k, []):
			if is_instance_valid(n):
				n.free()
		_free.erase(k)

func _exit_tree() -> void:
	clear()

# =================== Nội bộ ===================

func _create(scene: PackedScene, init: Callable, tag: StringName) -> Node:
	var node := scene.instantiate()
	node.set_meta(META_KEY, key_of(scene, tag))
	if init.is_valid():
		init.call(node)
	_created += 1
	return node

func _detach(node: Node) -> void:
	if not is_instance_valid(node) or node.get_meta(META_ACTIVE, false):
		return
	var parent := node.get_parent()
	if parent:
		parent.remove_child(node)
	var key: String = node.get_meta(META_KEY)
	var list := _list(key)
	if list.size() >= int(_limits.get(key, max_free_per_key)):
		node.free()
		return
	list.append(node)

func _list(key: String) -> Array:
	if not _free.has(key):
		_free[key] = []
	return _free[key]

func _count_free() -> int:
	var c := 0
	for l in _free.values():
		c += l.size()
	return c
