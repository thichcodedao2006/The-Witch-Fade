## Vật liệu dùng chung của các hiệu ứng tạo bằng code (vệt đạn, khói, tia lửa…).
## Mỗi viên đạn một vật liệu riêng thì khi viên cuối tan, Godot xóa luôn shader của loại vật liệu ấy; đợt bắn sau phải dựng lại từ
## đầu, trên điện thoại là khựng 0,2–0,6 giây. Giữ một bản ở đây thì shader còn mãi.
## File này không được nhắc tới autoload để test chạy được ở chế độ -s.
class_name MaterialBank
extends RefCounted

static var _bank := {}


## Vật liệu ứng với key, lần đầu thì gọi make để tạo. Nơi nào đổi màu riêng từng vật thì .duplicate() bản này (vẫn chung shader).
static func shared(key: Variant, make: Callable) -> StandardMaterial3D:
	if not _bank.has(key):
		_bank[key] = make.call()
		if MobileWeb.active():           # làm gọn ngay: để tới lúc vào cảnh mới sửa thì shader phải dựng hai lần
			MobileMaterials.simplify(_bank[key])
		# Godot chỉ giữ shader khi có vật trong cảnh dùng vật liệu, kể cả vật ẩn. Bản mẫu chỉ để nhân bản thì không vật nào dùng, nên
		# để một vật ẩn dùng nó (đếm trên web: từ 5 shader dựng lại ở mỗi lần dùng còn 5 shader một lần duy nhất).
		var holder := MeshInstance3D.new()
		holder.name = "GiuShader"
		holder.visible = false
		holder.material_override = _bank[key]
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(holder, true)
	return _bank[key]
