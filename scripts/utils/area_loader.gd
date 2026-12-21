## Nạp scene khu vực dưới màn hình đen. Trên PC nạp ở luồng nền; trên web nạp tuần tự, vì ở đó
## luồng nền phải chờ luồng chính đẩy từng texture lên GPU, nạp map chính quá một phút vẫn chưa xong.
## Không nhắc tới autoload nào để test chạy được bằng `godot -s`.
class_name AreaLoader
extends RefCounted


## Trả PackedScene, lỗi thì trả null. `on_progress(p: float)` nhận 0..1, có thể để Callable() rỗng.
## `sequential`: nạp một lèo ở luồng chính (khung hình đứng yên trong lúc nạp).
static func load_scene(tree: SceneTree, path: String, sequential: bool, on_progress: Callable) -> PackedScene:
	if not ResourceLoader.exists(path):
		return null
	if sequential:
		_report(on_progress, 0.0)
		await tree.process_frame                 # cho chữ "Đang nạp bản đồ…" kịp hiện trước khi đứng khung
		await tree.process_frame
		var packed := ResourceLoader.load(path) as PackedScene
		if packed:
			_report(on_progress, 1.0)
		return packed

	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path)
	var prog := []
	while ResourceLoader.load_threaded_get_status(path, prog) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not prog.is_empty():
			_report(on_progress, float(prog[0]))
		await tree.process_frame
	if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_LOADED:
		return null
	var loaded := ResourceLoader.load_threaded_get(path) as PackedScene
	if loaded:
		_report(on_progress, 1.0)
	return loaded


static func _report(on_progress: Callable, value: float) -> void:
	if on_progress.is_valid():
		on_progress.call(value)
